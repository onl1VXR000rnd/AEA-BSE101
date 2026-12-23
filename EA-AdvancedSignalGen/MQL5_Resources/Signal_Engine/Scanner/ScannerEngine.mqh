//+------------------------------------------------------------------+
//| ScannerEngine.mqh                                                 |
//| Multi-symbol watchlist: one shared pipeline per symbol, active    |
//| profile only, chart-parity results, single terminal owner (ch10)  |
//+------------------------------------------------------------------+
#ifndef ASG_SCANNER_ENGINE_MQH
#define ASG_SCANNER_ENGINE_MQH

#include "../Market/MarketLayer.mqh"
#include "../Signal/SignalEngine.mqh"
#include "../Fundamental/CalendarSource.mqh"
#include "../Fundamental/MacroBias.mqh"
#include "../Core/Logger.mqh"
#include "../UI/HudTabs.mqh"

struct SScannerRowView
  {
   string                  requested;
   string                  broker;
   string                  status;
   string                  bias;
   string                  momentum;
   int                     score;
   bool                    has_signal;
   bool                    ready;
   string                  line;
  };

class CScannerEngine
  {
private:
   SAsgConfig              m_config;
   CLogger                *m_logger;
   ENUM_TIMEFRAMES         m_tf;
   CCalendarSource         m_calendar;
   datetime                m_calendar_refresh;
   bool                    m_enabled;
   bool                    m_owner;
   int                     m_count;
   int                     m_cursor;
   string                  m_requested[];
   string                  m_broker[];
   bool                    m_resolved_ok[];
   CMarketLayer           *m_markets[];
   CSignalEngine          *m_engines[];
   SScannerRowView         m_rows[];
   SSignal                 m_alert_queue[];
   int                     m_alert_count;
   string                  m_exposure;
   string                  m_meta;
   ENUM_ASG_STYLE          m_style;
   ENUM_ASG_PROFILE        m_profile;
   ENUM_ASG_STRATEGY       m_strategy;
   bool                    m_smc_enabled;
   int                     m_filter_flags;
   bool                    m_synced;

   string                  ResolveBroker(const string canonical) const
     {
      string mapped = CSymbolResolver::MapOverrideForCanonical(m_config.symbol_override, canonical);
      if(StringLen(mapped) > 0)
         return mapped;
      int total = SymbolsTotal(false);
      for(int i = 0; i < total; i++)
        {
         string candidate = SymbolName(i, false);
         SResolvedSymbol probe = CSymbolResolver::Resolve(candidate, "", NULL);
         if(!probe.valid)
            continue;
         if(probe.canonical == canonical)
            return candidate;
        }
      return "";
     }

   void                    ReleaseSlots(void)
     {
      for(int i = 0; i < m_count; i++)
        {
         if(m_engines[i] != NULL)
           {
            delete m_engines[i];
            m_engines[i] = NULL;
           }
         if(m_markets[i] != NULL)
           {
            m_markets[i]->Deinit();
            delete m_markets[i];
            m_markets[i] = NULL;
           }
         m_resolved_ok[i] = false;
        }
     }

   bool                    ClaimOwnership(void)
     {
      long me = ChartID();
      if(GlobalVariableCheck(ASG_SCANNER_OWNER_GLOBAL))
        {
         long owner = (long)GlobalVariableGet(ASG_SCANNER_OWNER_GLOBAL);
         double stamp = 0.0;
         if(GlobalVariableCheck(ASG_SCANNER_OWNER_TS_GLOBAL))
            stamp = GlobalVariableGet(ASG_SCANNER_OWNER_TS_GLOBAL);
         bool alive = (TimeLocal() - (datetime)stamp) <= ASG_SCANNER_OWNER_TTL_SEC;
         if(owner != me && alive)
           {
            m_owner = false;
            if(m_logger != NULL)
               m_logger->Warn("Scanner: another chart owns the scanner; " +
                              IntegerToString(owner) + " is active");
            return false;
           }
        }
      GlobalVariableSet(ASG_SCANNER_OWNER_GLOBAL, (double)me);
      GlobalVariableSet(ASG_SCANNER_OWNER_TS_GLOBAL, (double)TimeLocal());
      m_owner = true;
      return true;
     }

   void                    ReleaseOwnership(void)
     {
      if(!m_owner)
         return;
      if(GlobalVariableCheck(ASG_SCANNER_OWNER_GLOBAL) &&
         (long)GlobalVariableGet(ASG_SCANNER_OWNER_GLOBAL) == ChartID())
        {
         GlobalVariableDel(ASG_SCANNER_OWNER_GLOBAL);
         if(GlobalVariableCheck(ASG_SCANNER_OWNER_TS_GLOBAL))
            GlobalVariableDel(ASG_SCANNER_OWNER_TS_GLOBAL);
        }
      m_owner = false;
     }

   void                    Heartbeat(void)
     {
      if(!m_owner)
         return;
      GlobalVariableSet(ASG_SCANNER_OWNER_TS_GLOBAL, (double)TimeLocal());
     }

   bool                    InitSlot(const int index)
     {
      if(index < 0 || index >= m_count)
         return false;
      if(m_resolved_ok[index] && m_markets[index] != NULL && m_engines[index] != NULL)
         return true;
      string requested = m_requested[index];
      string broker = ResolveBroker(requested);
      if(StringLen(broker) == 0)
        {
         m_rows[index].status = "N/A";
         m_rows[index].ready = false;
         m_rows[index].line = requested + "  N/A  SYMBOL NOT AVAILABLE";
         return false;
        }
      m_broker[index] = broker;
      SAsgConfig slot_config = m_config;
      slot_config.symbol_override = "";
      slot_config.default_style = m_style;
      slot_config.default_profile = m_profile;
      CMarketLayer *market = new CMarketLayer();
      if(!market.Init(broker, m_tf, slot_config, m_logger))
        {
         m_rows[index].status = "ERROR";
         m_rows[index].ready = false;
         m_rows[index].line = requested + "  ERROR  " + market.InitError();
         delete market;
         return false;
        }
      CSignalEngine *engine = new CSignalEngine();
      engine.SetCalendar(&m_calendar);
      if(!engine.Init(market, m_logger, slot_config))
        {
         m_rows[index].status = "ERROR";
         m_rows[index].ready = false;
         market.Deinit();
         delete engine;
         delete market;
         return false;
        }
      engine.SetStyle(m_style);
      engine.SetProfile(m_profile);
      engine.SetStrategy(m_strategy);
      engine.SetSmcEnabled(m_smc_enabled);
      engine.SetFilterFlags(m_filter_flags);
      m_markets[index] = market;
      m_engines[index] = engine;
      m_resolved_ok[index] = true;
      Heartbeat();
      return true;
     }

   void                    UpdateRow(const int index)
     {
      SScannerRowView row;
      row.requested = m_requested[index];
      row.broker = m_broker[index];
      row.status = "SYNC";
      row.bias = "--";
      row.momentum = "--";
      row.score = 0;
      row.has_signal = false;
      row.ready = false;
      if(!m_resolved_ok[index] || m_engines[index] == NULL || m_markets[index] == NULL)
        {
         m_rows[index] = row;
         return;
        }
      const CSignalContext *ctx = m_engines[index]->Context();
      string bias_text = "UNCERTAIN";
      if(ctx != NULL)
        {
         if(ctx.bias == ASG_BIAS_BULLISH)
            bias_text = "BULLISH";
         else if(ctx.bias == ASG_BIAS_BEARISH)
            bias_text = "BEARISH";
        }
      string momentum_text = "FLAT";
      if(ctx != NULL)
        {
         if(ctx.adx_bias > 0.0)
            momentum_text = "UP";
         else if(ctx.adx_bias < 0.0)
            momentum_text = "DOWN";
        }
      row.bias = bias_text;
      row.momentum = momentum_text;
      SDataReadiness readiness = m_markets[index]->CheckReadiness();
      row.ready = readiness.ready;
      SProfileEvaluation evaluation;
      if(m_engines[index]->LatestActive(evaluation))
        {
         row.score = evaluation.score.score;
         if(evaluation.has_signal)
           {
            row.has_signal = true;
            row.status = (evaluation.signal.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL";
           }
         else
           {
            ENUM_ASG_REJECT_REASON reason = evaluation.reject_reason;
            if(reason == ASG_REJECT_SCORE || reason == ASG_REJECT_STRUCTURE ||
               reason == ASG_REJECT_SL_RANGE || reason == ASG_REJECT_COOLDOWN)
               row.status = "SETUP";
            else if(readiness.ready)
               row.status = "WAIT";
            else
               row.status = "SYNC";
           }
        }
      else if(!readiness.ready)
         row.status = "SYNC";
      else
         row.status = "WAIT";
      if(!row.ready)
         row.status = "SYNC";
      string status_text = row.status;
      if(StringLen(status_text) < 4)
         status_text = status_text + "     ";
      row.line = StringFormat("%-8s %-6s %-8s %-5s %3d  %s",
                              row.requested, status_text, row.bias, row.momentum, row.score,
                              (row.has_signal ? "SIGNAL" : (row.ready ? "ok" : "warming")));
      m_rows[index] = row;
     }

   void                    UpdateExposure(void)
     {
      string currencies[8] = {"USD", "EUR", "GBP", "JPY", "AUD", "NZD", "CAD", "CHF"};
      int net[8];
      ArrayInitialize(net, 0);
      for(int i = 0; i < m_count; i++)
        {
         if(!m_rows[i].has_signal)
            continue;
         int dir = (m_rows[i].status == "BUY") ? 1 : -1;
         string pair = m_rows[i].requested;
         StringToUpper(pair);
         if(StringLen(pair) < 6)
            continue;
         string base = StringSubstr(pair, 0, 3);
         string quote = StringSubstr(pair, 3, 3);
         if(quote != "USD" && IsFiat(quote) == false)
            continue;
         for(int c = 0; c < 8; c++)
           {
            if(currencies[c] == base)
               net[c] += dir;
            if(currencies[c] == quote)
               net[c] -= dir;
           }
        }
      int worst_index = -1;
      int worst_value = 1;
      for(int c = 0; c < 8; c++)
        {
         if(MathAbs(net[c]) > MathAbs(worst_value))
           {
            worst_value = net[c];
            worst_index = c;
           }
        }
      if(worst_index < 0)
         m_exposure = "";
      else
         m_exposure = StringFormat("%s %s x%d", currencies[worst_index],
                                   (worst_value > 0 ? "LONG" : "SHORT"), MathAbs(worst_value));
     }

   bool                    IsFiat(const string code) const
     {
      const string list = "|USD|EUR|GBP|JPY|CHF|AUD|NZD|CAD|CNY|HKD|SGD|";
      return (StringFind(list, "|" + code + "|") >= 0);
     }

public:
                        CScannerEngine(void)
     {
      m_logger = NULL;
      m_tf = PERIOD_M15;
      m_calendar_refresh = 0;
      m_enabled = false;
      m_owner = false;
      m_count = 0;
      m_cursor = 0;
      m_alert_count = 0;
      m_exposure = "";
      m_meta = "";
      m_style = ASG_STYLE_DAY;
      m_profile = ASG_PROFILE_STANDARD;
      m_strategy = ASG_STRATEGY_TREND_PULLBACK;
      m_smc_enabled = false;
      m_filter_flags = ASG_FILTER_DEFAULT_MASK;
      m_synced = false;
     }

   bool                    Init(const SAsgConfig &config, CLogger *logger, const ENUM_TIMEFRAMES tf)
     {
      m_config = config;
      m_logger = logger;
      m_tf = tf;
      string list = config.scanner_symbols;
      if(StringLen(list) == 0)
         list = ASG_DEFAULT_SCANNER_SYMBOLS;
      string parts[];
      int total = StringSplit(list, ',', parts);
      m_count = 0;
      for(int i = 0; i < total && m_count < ASG_SCANNER_MAX_ROWS; i++)
        {
         string symbol = parts[i];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         StringToUpper(symbol);
         if(StringLen(symbol) == 0)
            continue;
         bool duplicate = false;
         for(int j = 0; j < m_count; j++)
            if(m_requested[j] == symbol)
               duplicate = true;
         if(duplicate)
            continue;
         m_count++;
         ArrayResize(m_requested, m_count);
         ArrayResize(m_broker, m_count);
         ArrayResize(m_resolved_ok, m_count);
         ArrayResize(m_markets, m_count);
         ArrayResize(m_engines, m_count);
         ArrayResize(m_rows, m_count);
         m_requested[m_count - 1] = symbol;
         m_broker[m_count - 1] = "";
         m_resolved_ok[m_count - 1] = false;
         m_markets[m_count - 1] = NULL;
         m_engines[m_count - 1] = NULL;
         m_rows[m_count - 1].requested = symbol;
         m_rows[m_count - 1].status = "OFF";
         m_rows[m_count - 1].line = symbol + "  OFF";
        }
      m_alert_count = 0;
      ArrayResize(m_alert_queue, 0);
      return m_count > 0;
     }

   void                    Deinit(void)
     {
      ReleaseSlots();
      ReleaseOwnership();
      m_calendar.Reset();
      m_enabled = false;
     }

   void                    Sync(const SAsgState &state)
     {
      m_style = state.style;
      m_profile = state.profile;
      m_strategy = state.strategy;
      m_smc_enabled = state.smc_enabled;
      m_filter_flags = state.filter_flags;
      m_meta = StringFormat("%s  %s  %s", CHudTabs::TimeframeText(m_tf),
                            CStylePresets::Name(m_style), ProfileName(m_profile));
      m_synced = true;
      for(int i = 0; i < m_count; i++)
        {
         if(m_markets[i] != NULL)
            m_markets[i]->SetStyle(m_style, m_profile);
         if(m_engines[i] != NULL)
           {
            m_engines[i]->SetStyle(m_style);
            m_engines[i]->SetProfile(m_profile);
            m_engines[i]->SetStrategy(m_strategy);
            m_engines[i]->SetSmcEnabled(m_smc_enabled);
            m_engines[i]->SetFilterFlags(m_filter_flags);
           }
        }
      if(m_enabled && m_owner)
         UpdateExposure();
     }

   string                  ProfileName(const ENUM_ASG_PROFILE profile) const
     {
      if(profile == ASG_PROFILE_CONSERVATIVE)
         return "Conservative";
      if(profile == ASG_PROFILE_AGGRESSIVE)
         return "Aggressive";
      return "Standard";
     }

   bool                    SetEnabled(const bool enabled)
     {
      if(enabled == m_enabled)
         return true;
      if(!enabled)
        {
         m_enabled = false;
         ReleaseSlots();
         ReleaseOwnership();
         for(int i = 0; i < m_count; i++)
           {
            m_rows[i].status = "OFF";
            m_rows[i].has_signal = false;
            m_rows[i].line = m_requested[i] + "  OFF";
           }
         m_exposure = "";
         return true;
        }
      if(!ClaimOwnership())
         return false;
      m_enabled = true;
      for(int i = 0; i < m_count; i++)
         InitSlot(i);
      return true;
     }

   bool                    Enabled(void) const { return m_enabled; }
   bool                    IsOwner(void) const { return m_owner; }
   string                  Exposure(void) const { return m_exposure; }
   string                  Meta(void) const { return m_meta; }
   int                     RowCount(void) const { return m_count; }
   CCalendarSource        *Calendar(void) { return &m_calendar; }

   bool                    Row(const int index, SScannerRowView &row) const
     {
      if(index < 0 || index >= m_count)
         return false;
      row = m_rows[index];
      return true;
     }

   void                    Step(void)
     {
      if(!m_enabled || !m_owner || m_count == 0)
         return;
      Heartbeat();
      int index = m_cursor % m_count;
      m_cursor++;
      if(!InitSlot(index))
        {
         UpdateRow(index);
         UpdateExposure();
         return;
        }
      CMarketLayer *market = m_markets[index];
      CSignalEngine *engine = m_engines[index];
      market.SetStyle(m_style, m_profile);
      market.OnTick();
      if(market.IsNewBar())
        {
         market.ConsumeNewBar();
         if(market.WarmIndicators())
           {
            SDataReadiness readiness = market.CheckReadiness();
            if(readiness.ready)
              {
               SSymbolContext symbol_context;
               market.GetContext(symbol_context);
               STimeSnapshot time_snapshot;
               market.GetTimeSnapshot(time_snapshot);
               m_calendar.Refresh(StringLen(engine->Context()->symbol) > 0 ?
                                  engine->Context()->symbol : m_requested[index],
                                  symbol_context.symbol_class, time_snapshot.utc_time,
                                  time_snapshot.offset_seconds_now, false);
               engine.OnClosedBar();
               for(int p = 0; p < engine.PendingCount(); p++)
                 {
                  SSignal signal;
                  if(!engine.PendingAt(p, signal))
                     continue;
                  ArrayResize(m_alert_queue, m_alert_count + 1);
                  m_alert_queue[m_alert_count] = signal;
                  m_alert_count++;
                 }
               engine.ClearPending();
              }
           }
        }
      UpdateRow(index);
      UpdateExposure();
     }

   bool                    TakeAlert(SSignal &signal, string &broker)
     {
      if(m_alert_count <= 0)
         return false;
      m_alert_count--;
      signal = m_alert_queue[0];
      for(int i = 1; i <= m_alert_count; i++)
         m_alert_queue[i - 1] = m_alert_queue[i];
      ArrayResize(m_alert_queue, m_alert_count);
      broker = signal.symbol;
      return true;
     }
  };

#endif // ASG_SCANNER_ENGINE_MQH
