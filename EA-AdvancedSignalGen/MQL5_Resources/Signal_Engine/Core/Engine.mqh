//+------------------------------------------------------------------+
//| Engine.mqh                                                        |
//| Application controller: lifecycle, state machine, HUD hosting     |
//+------------------------------------------------------------------+
#ifndef ASG_ENGINE_MQH
#define ASG_ENGINE_MQH

#include "Defines.mqh"
#include "Enums.mqh"
#include "Types.mqh"
#include "Logger.mqh"
#include "PerfMonitor.mqh"
#include "StateStore.mqh"
#include "../Config/Inputs.mqh"
#include "../Config/ProfilePresets.mqh"
#include "../Config/StylePresets.mqh"
#include "../Market/MarketLayer.mqh"
#include "../Market/SymbolResolver.mqh"
#include "../UI/Theme.mqh"
#include "../UI/UiScaler.mqh"
#include "../UI/HudPanel.mqh"
#include "../Signal/SignalEngine.mqh"
#include "../Presentation/ChartRenderer.mqh"
#include "../Presentation/SmcRenderer.mqh"
#include "../Tracking/VirtualTracker.mqh"
#include "../Tracking/Scorecard.mqh"
#include "../Tracking/ReportExporter.mqh"
#include "../Fundamental/CalendarExporter.mqh"
#include "../UI/IndicatorOverlay.mqh"
#include "../Risk/LotCalculator.mqh"
#include "../Alert/AlertManager.mqh"
#include "../Scanner/ScannerEngine.mqh"
#include "../Test/SelfTest.mqh"

class CEngine : public IHudHost
  {
private:
   SAsgConfig              m_config;
   SAsgState               m_state;
   SAsgState               m_defaults;
   CLogger                 m_logger;
   CPerfMonitor            m_perf;
   CScannerEngine          m_scanner;
   datetime                m_hud_calendar_refresh;
   bool                    m_scanner_inited;
   CMarketLayer            m_market;
   CHudPanel               m_hud;
   CSignalEngine           m_signal_engine;
   CChartRenderer          m_chart_renderer;
   CSmcRenderer            m_smc_renderer;
   CVirtualTracker         m_tracker;
   CScorecard              m_scorecard;
   CIndicatorOverlay       m_overlay;
   CAlertManager           m_alerts;
   bool                    m_data_problem_alerted;

   bool                    m_initialized;
   bool                    m_market_ok;
   bool                    m_tester;
   bool                    m_visual;
   bool                    m_hud_enabled;
   bool                    m_warned_not_visual;

   ENUM_ASG_ENGINE_STATE   m_engine_state;
   string                  m_status_headline;
   string                  m_status_detail;
   string                  m_error_message;
   datetime                m_warmup_start;
   uint                    m_last_hud_ms;

   void                    BuildDefaults(void)
     {
      m_defaults.profile = m_config.default_profile;
      m_defaults.strategy = m_config.default_strategy;
      m_defaults.style = m_config.default_style;
      m_defaults.smc_enabled = m_config.smc_enabled;
      m_defaults.scanner_enabled = m_config.scanner_enabled;
      m_defaults.filter_flags = ASG_FILTER_DEFAULT_MASK;
      m_defaults.overlay_flags = ASG_OVERLAY_DEFAULT_MASK;
      m_defaults.alert_sound = true;
      m_defaults.alert_push = true;
      m_defaults.zoom_index = CUiScaler::NearestIndexForPercent(m_config.hud_zoom);
      m_defaults.collapsed = false;
      m_defaults.active_tab = ASG_TAB_SIGNAL;
      if(m_config.risk_percent > 0.0)
        {
         double risk = m_config.risk_percent;
         if(risk < ASG_RISK_MIN_PERCENT)
            risk = ASG_RISK_MIN_PERCENT;
         if(risk > ASG_RISK_MAX_PERCENT)
            risk = ASG_RISK_MAX_PERCENT;
         m_defaults.risk_percent = NormalizeDouble(risk, 2);
         m_defaults.risk_custom = true;
        }
      else
        {
         m_defaults.risk_percent = CStylePresets::Get(m_defaults.style).default_risk_percent;
         m_defaults.risk_custom = false;
        }
      m_defaults.engine_was_running = false;
     }

   void                    NormalizeState(void)
     {
      if(!m_state.risk_custom)
        {
         m_state.risk_percent = CStylePresets::Get(m_state.style).default_risk_percent;
         return;
        }
      if(m_state.risk_percent < ASG_RISK_MIN_PERCENT)
         m_state.risk_percent = ASG_RISK_MIN_PERCENT;
      if(m_state.risk_percent > ASG_RISK_MAX_PERCENT)
         m_state.risk_percent = ASG_RISK_MAX_PERCENT;
     }

   string                  StateShortLabel(const ENUM_ASG_ENGINE_STATE state) const
     {
      if(state == ASG_ENGINE_STOPPED)
         return "STOPPED";
      if(state == ASG_ENGINE_WARMING_UP)
         return "WARMING";
      if(state == ASG_ENGINE_RUNNING)
         return "RUNNING";
      if(state == ASG_ENGINE_DATA_WAIT)
         return "DATA WAIT";
      if(state == ASG_ENGINE_NEWS_PAUSE)
         return "NEWS PAUSE";
      if(state == ASG_ENGINE_ERROR)
         return "ERROR";
      return "STOPPED";
     }

   void                    SetStatusForState(const ENUM_ASG_ENGINE_STATE state, const string detail)
     {
      if(state == ASG_ENGINE_STOPPED)
        {
         m_status_headline = "ENGINE STOPPED";
         m_status_detail = "Press START ALGO ENGINE to warm up market data.";
        }
      else if(state == ASG_ENGINE_WARMING_UP)
        {
         m_status_headline = "WARMING UP MARKET DATA";
         m_status_detail = (StringLen(detail) > 0) ? detail : "Loading price history and indicators.";
        }
      else if(state == ASG_ENGINE_RUNNING)
        {
         m_status_headline = "SIGNAL ENGINE LIVE";
         m_status_detail = CStylePresets::StrategyName(m_state.strategy) +
                           " | STANDARD / ADAPTIVE / AGGRESSIVE";
        }
      else if(state == ASG_ENGINE_DATA_WAIT)
        {
         m_status_headline = "DATA WAIT";
         m_status_detail = "History is not synchronized. Engine resumes when data returns.";
        }
      else if(state == ASG_ENGINE_NEWS_PAUSE)
        {
         m_status_headline = "NEWS PAUSE";
         m_status_detail = (StringLen(detail) > 0) ? detail :
                           "High-impact news window active; signals paused until it closes.";
        }
      else
        {
         m_status_headline = "ENGINE ERROR";
         m_status_detail = (StringLen(detail) > 0) ? detail : "Engine stopped with an error.";
        }
     }

   void                    SetEngineState(const ENUM_ASG_ENGINE_STATE state, const string detail)
     {
      if(state == m_engine_state)
        {
         if(StringLen(detail) > 0)
            SetStatusForState(state, detail);
         return;
        }
      ENUM_ASG_ENGINE_STATE previous = m_engine_state;
      m_engine_state = state;
      SetStatusForState(state, detail);
      if(state == ASG_ENGINE_STOPPED)
         m_logger.Info("Engine state: STOPPED");
      else if(state == ASG_ENGINE_WARMING_UP)
         m_logger.Info("Engine state: WARMING_UP");
      else if(state == ASG_ENGINE_RUNNING && (previous == ASG_ENGINE_NEWS_PAUSE || previous == ASG_ENGINE_DATA_WAIT))
         m_logger.Info("Engine resumed after " + StateShortLabel(previous));
      else if(state == ASG_ENGINE_RUNNING)
         m_logger.Info("Engine started, profile " + CProfilePresets::Name(m_state.profile) + " on " +
                       _Symbol + " " + CHudTabs::TimeframeText(_Period));
      else if(state == ASG_ENGINE_DATA_WAIT)
         m_logger.Warn("Engine state: DATA_WAIT - " + detail);
      else if(state == ASG_ENGINE_NEWS_PAUSE)
         m_logger.Warn("Engine state: NEWS_PAUSE");
      else
         m_logger.Error("Engine state: ERROR - " + m_status_detail);
     }

   bool                    ShouldAutoStart(void) const
     {
      if(m_tester)
         return true;
      if(!m_state.engine_was_running)
         return false;
      if(m_config.auto_resume)
         return true;
      int reason = UninitializeReason();
      return (reason == REASON_CHARTCHANGE || reason == REASON_PARAMETERS ||
              reason == REASON_RECOMPILE || reason == REASON_TEMPLATE ||
              reason == REASON_ACCOUNT);
     }

   void                    RequestStart(void)
     {
      if(!m_market_ok)
        {
         m_error_message = (StringLen(m_market.InitError()) > 0) ? m_market.InitError() :
                           "Market layer unavailable";
         SetEngineState(ASG_ENGINE_ERROR, m_error_message);
         return;
        }
      m_warmup_start = TimeCurrent();
      m_error_message = "";
      SetEngineState(ASG_ENGINE_WARMING_UP, "");
      CheckWarmup();
     }

   void                    RequestStop(void)
     {
      if(m_engine_state == ASG_ENGINE_STOPPED)
         return;
      SetEngineState(ASG_ENGINE_STOPPED, "");
     }

   void                    UpdateEngineActiveFlag(void)
     {
      m_state.engine_was_running = (m_engine_state != ASG_ENGINE_STOPPED &&
                                    m_engine_state != ASG_ENGINE_ERROR);
     }

   void                    CheckWarmup(void)
     {
      if(m_engine_state != ASG_ENGINE_WARMING_UP)
         return;
      if(!m_market_ok)
        {
         m_error_message = (StringLen(m_market.InitError()) > 0) ? m_market.InitError() :
                           "Market layer unavailable";
         SetEngineState(ASG_ENGINE_ERROR, m_error_message);
         return;
        }

      SDataReadiness readiness = m_market.CheckReadiness();
      if(!readiness.ready)
        {
         m_status_detail = readiness.progress_text;
         datetime now = TimeCurrent();
         if(m_warmup_start > 0 && now - m_warmup_start >= ASG_WARMUP_TIMEOUT_SECONDS)
           {
            m_error_message = "Market data warm-up timed out: " + readiness.blocking_reason;
            m_logger.Error(m_error_message);
            SetEngineState(ASG_ENGINE_ERROR, m_error_message);
           }
         return;
        }

      if(!m_market.WarmIndicators())
        {
         m_error_message = "Indicator initialization failed";
         SetEngineState(ASG_ENGINE_ERROR, m_error_message);
         return;
        }
      SetEngineState(ASG_ENGINE_RUNNING, "");
     }

   void                    UpdateDataWaitState(void)
     {
      if(m_engine_state != ASG_ENGINE_RUNNING && m_engine_state != ASG_ENGINE_DATA_WAIT)
         return;
      SSymbolContext context;
      m_market.GetContext(context);
      bool data_ok = (context.valid && !context.stale);
      bool market_open = m_market.IsMarketOpen();

      if(m_engine_state == ASG_ENGINE_RUNNING && market_open && !data_ok)
        {
         string reason = (StringLen(context.error) > 0) ? context.error : "Market data is stale";
         SetEngineState(ASG_ENGINE_DATA_WAIT, reason);
        }
      else if(m_engine_state == ASG_ENGINE_DATA_WAIT && market_open && data_ok)
        {
         SetEngineState(ASG_ENGINE_RUNNING, "");
        }
     }

   void                    UpdateNewsPauseState(void)
     {
      if(m_engine_state != ASG_ENGINE_RUNNING && m_engine_state != ASG_ENGINE_NEWS_PAUSE)
         return;
      bool blocked = false;
      CCalendarSource *calendar = m_signal_engine.Calendar();
      if(calendar != NULL && calendar.Available())
        {
         STimeSnapshot time_snapshot;
         m_market.GetTimeSnapshot(time_snapshot);
         bool news_risk = false;
         blocked = calendar.IsBlocked(m_state.profile, m_state.style, time_snapshot.utc_time, news_risk);
        }
      if(m_engine_state == ASG_ENGINE_RUNNING && blocked)
        {
         SetEngineState(ASG_ENGINE_NEWS_PAUSE, "News window active for this symbol; signals paused until it closes.");
        }
      else if(m_engine_state == ASG_ENGINE_NEWS_PAUSE && !blocked)
        {
         SetEngineState(ASG_ENGINE_RUNNING, "");
        }
     }

   void                    UpdateHudThrottled(const bool force)
     {
      if(!m_hud_enabled)
         return;
      uint now = GetTickCount();
      if(!force && m_last_hud_ms != 0 && (now - m_last_hud_ms) < ASG_HUD_REFRESH_MS)
         return;
      m_last_hud_ms = now;
      ulong perf_start = m_perf.Begin();
      m_hud.UpdateDynamic();
      m_perf.RecordHud(perf_start);
     }

public:
                        CEngine(void)
     {
      m_initialized = false;
      m_scanner_inited = false;
      m_hud_calendar_refresh = 0;
      m_market_ok = false;
      m_tester = false;
      m_visual = false;
      m_hud_enabled = false;
      m_warned_not_visual = false;
      m_engine_state = ASG_ENGINE_STOPPED;
      m_status_headline = "";
      m_status_detail = "";
      m_error_message = "";
      m_warmup_start = 0;
      m_last_hud_ms = 0;
      m_data_problem_alerted = false;
     }

   int                     OnInit(void)
     {
      m_config = BuildRuntimeConfig();
      m_logger.Init(m_config.debug_log);
      m_tester = (MQLInfoInteger(MQL_TESTER) != 0);
      m_visual = (MQLInfoInteger(MQL_VISUAL_MODE) != 0);
      if(m_config.run_self_test)
        {
         int failures = CSelfTest::Run(GetPointer(m_logger));
         if(failures > 0)
           {
            m_logger.Error(StringFormat("Self test failed with %d failure(s); initialization aborted", failures));
            return INIT_FAILED;
           }
         m_logger.Info("Self test passed");
        }

      BuildDefaults();
      m_tracker.Reset();
      m_scorecard.Reset();
      m_state = m_defaults;
      CStateStore::Load(ChartID(), m_state, m_defaults, true, GetPointer(m_logger));
      NormalizeState();

      m_market_ok = m_market.Init(_Symbol, _Period, m_config, GetPointer(m_logger));
      if(m_market_ok)
         m_market.SetStyle(m_state.style, m_state.profile);
      else
        {
         m_error_message = (StringLen(m_market.InitError()) > 0) ? m_market.InitError() :
                           "Market layer initialization failed";
         m_logger.Error("Market layer initialization failed: " + m_error_message);
        }

      m_engine_state = ASG_ENGINE_STOPPED;
      SetStatusForState(ASG_ENGINE_STOPPED, "");
      if(!m_market_ok)
         SetEngineState(ASG_ENGINE_ERROR, m_error_message);

      m_signal_engine.Init(GetPointer(m_market), GetPointer(m_logger), m_config);
      m_signal_engine.SetStyle(m_state.style);
      m_signal_engine.SetProfile(m_state.profile);
      m_signal_engine.SetStrategy(m_state.strategy);
      m_signal_engine.SetFilterFlags(m_state.filter_flags);
      m_scanner_inited = m_scanner.Init(m_config, GetPointer(m_logger), _Period);
      m_scanner.Sync(m_state);
      if(!m_tester && m_state.scanner_enabled)
         m_scanner.SetEnabled(true);
      m_alerts.Init(GetPointer(m_logger), m_config);
      m_alerts.SetSound(m_state.alert_sound);
      m_alerts.SetPush(m_state.alert_push);
      m_chart_renderer.Init(ChartID(), (!m_tester || m_visual));
      m_chart_renderer.SetDensity(m_config.label_density);
      m_signal_engine.SetSmcEnabled(m_state.smc_enabled);
      m_smc_renderer.Init(ChartID(), m_state.smc_enabled && (!m_tester || m_visual));
      m_overlay.Init((!m_tester || m_visual) ? ChartID() : 0);
      m_overlay.Sync(_Symbol, _Period, m_state.overlay_flags);
      CReportExporter::EnsureFolders();

      m_hud_enabled = (!m_tester || m_visual);
      if(m_hud_enabled)
        {
         if(!m_hud.Init(ChartID(), GetPointer(this), m_state, GetPointer(m_logger)))
            m_logger.Error("HUD initialization failed; panel will not be displayed");
        }

      m_logger.Info(ASG_PROGRAM_NAME + " " + ASG_VERSION + " initialized on " + _Symbol + " " +
                    CHudTabs::TimeframeText(_Period) + ", profile " +
                    CProfilePresets::Name(m_state.profile));

      m_initialized = true;

      if(m_market_ok && ShouldAutoStart())
         RequestStart();

      if(!m_tester)
         EventSetMillisecondTimer(ASG_HUD_REFRESH_MS);

      return INIT_SUCCEEDED;
     }

   void                    OnDeinit(const int reason)
     {
      if(!m_initialized)
         return;
      UpdateEngineActiveFlag();
      CStateStore::Save(ChartID(), m_state, GetPointer(m_logger));
      CReportExporter::ExportMetrics(m_scorecard, _Symbol, _Period);
      m_alerts.Flush();
      m_logger.Info("Engine stopped (reason " + IntegerToString(reason) + ")");
      if(m_hud_enabled)
         m_hud.Deinit();
      m_overlay.Deinit();
      m_smc_renderer.Deinit();
      m_chart_renderer.Deinit();
      m_scanner.Deinit();
      m_signal_engine.Deinit();
      m_market.Deinit();
      m_perf.Log(GetPointer(m_logger), ChartID());
      EventKillTimer();
      m_logger.Deinit();
      m_initialized = false;
     }

   double                  OnTester(void)
     {
      return CReportExporter::TesterValue(m_scorecard, m_state.profile);
     }

   void                    AlertSignal(const SSignal &signal)
     {
      string dir = (signal.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL";
      string id_text = m_signal_engine.Registry().FormatId(signal.id);
      string message = StringFormat("%s #%s %s %s %s %d | E %s SL %s TP1 %s TP2 %s",
                                    dir, id_text, signal.symbol,
                                    CHudTabs::TimeframeText(signal.timeframe),
                                    CScoreEngine::GradeText(signal.grade), signal.score,
                                    DoubleToString(signal.entry, _Digits),
                                    DoubleToString(signal.sl, _Digits),
                                    DoubleToString(signal.tp1, _Digits),
                                    DoubleToString(signal.tp2, _Digits));
      m_alerts.Notify(ASG_ALERT_KIND_SIGNAL, signal.grade, "sig_" + id_text, "SIGNAL", message, true);
     }

   void                    DrainScannerAlerts(void)
     {
      SSignal signal;
      string broker = "";
      while(m_scanner.TakeAlert(signal, broker))
        {
         string dir = (signal.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL";
         string message = StringFormat("[SCANNER] %s %s %s %s %d | E %s SL %s TP1 %s TP2 %s",
                                       dir, signal.symbol,
                                       CHudTabs::TimeframeText(signal.timeframe),
                                       CScoreEngine::GradeText(signal.grade), signal.score,
                                       DoubleToString(signal.entry, _Digits),
                                       DoubleToString(signal.sl, _Digits),
                                       DoubleToString(signal.tp1, _Digits),
                                       DoubleToString(signal.tp2, _Digits));
         m_alerts.Notify(ASG_ALERT_KIND_SIGNAL, signal.grade,
                         "scan_" + signal.symbol + "_" + IntegerToString((int)signal.id),
                         "SCANNER", message, true);
        }
     }

   void                    RefreshHudCalendar(void)
     {
      if(m_tester || !m_initialized)
         return;
      datetime now_local = TimeLocal();
      if(m_hud_calendar_refresh != 0 && (now_local - m_hud_calendar_refresh) < 300)
         return;
      SSymbolContext context;
      m_market.GetContext(context);
      if(!context.valid)
         return;
      SResolvedSymbol resolved;
      m_market.GetResolved(resolved);
      STimeSnapshot time_snapshot;
      m_market.GetTimeSnapshot(time_snapshot);
      CCalendarSource *calendar = m_signal_engine.Calendar();
      calendar.Refresh((StringLen(resolved.canonical) > 0) ? resolved.canonical : _Symbol,
                        context.symbol_class, time_snapshot.utc_time,
                        time_snapshot.offset_seconds_now, false);
      m_hud_calendar_refresh = now_local;
     }

   void                    FillScannerSnapshot(SHudSnapshot &snapshot)
     {
      snapshot.scanner_enabled = m_scanner.Enabled();
      snapshot.scanner_owner = m_scanner.IsOwner();
      snapshot.scanner_meta = m_scanner.Meta();
      snapshot.scanner_exposure = m_scanner.Exposure();
      snapshot.scanner_row_count = 0;
      int total = m_scanner.RowCount();
      for(int i = 0; i < total && i < ASG_SCANNER_MAX_ROWS; i++)
        {
         SScannerRowView row;
         if(!m_scanner.Row(i, row))
            continue;
         snapshot.scanner_symbols[snapshot.scanner_row_count] = row.broker;
         snapshot.scanner_lines[snapshot.scanner_row_count] = row.line;
         snapshot.scanner_row_count++;
        }
     }

   void                    FillNewsSnapshot(SHudSnapshot &snapshot, const SResolvedSymbol &resolved,
                                           const SSymbolContext &context,
                                           const STimeSnapshot &time_snapshot)
     {
      snapshot.news_line_count = 0;
      snapshot.macro_line_count = 0;
      CCalendarSource *calendar = m_signal_engine.Calendar();
      if(!calendar.Available())
        {
         snapshot.macro_lines[0] = "MACRO: calendar unavailable";
         snapshot.macro_line_count = 1;
         snapshot.news_lines[0] = "CALENDAR: unavailable (live API or tester CSV required)";
         snapshot.news_line_count = 1;
         return;
        }
      string canonical = (StringLen(resolved.canonical) > 0) ? resolved.canonical : _Symbol;
      snapshot.macro_lines[0] = CMacroBias::Describe(*calendar, m_state.style, canonical,
                                                     context.symbol_class, time_snapshot.utc_time);
      snapshot.macro_lines[1] = CMacroBias::CurrencyTable(*calendar, m_state.style,
                                                          time_snapshot.utc_time);
      int mod_buy = CMacroBias::Modifier(*calendar, 1, m_state.style, canonical,
                                         context.symbol_class, time_snapshot.utc_time);
      int mod_sell = CMacroBias::Modifier(*calendar, -1, m_state.style, canonical,
                                          context.symbol_class, time_snapshot.utc_time);
      snapshot.macro_lines[2] = StringFormat("MODIFIER BUY %+d  SELL %+d  (%s)",
                                             mod_buy, mod_sell,
                                             CStylePresets::Name(m_state.style));
      snapshot.macro_line_count = 3;

      SCalendarEvent events[];
      int total = calendar.CopyEvents(events);
      bool used[];
      ArrayResize(used, total);
      ArrayInitialize(used, 0);
      datetime horizon = time_snapshot.utc_time + 3 * 86400;
      for(int slot = 0; slot < ASG_NEWS_HUD_LINES; slot++)
        {
         int best = -1;
         for(int i = 0; i < total; i++)
           {
            if(used[i])
               continue;
            if(events[i].impact == 0)
               continue;
            if(events[i].importance < 3)
               continue;
            if(events[i].utc_time < time_snapshot.utc_time || events[i].utc_time > horizon)
               continue;
            if(best < 0 || events[i].utc_time < events[best].utc_time)
               best = i;
           }
         if(best < 0)
            break;
         used[best] = 1;
         int minutes = (int)((events[best].utc_time - time_snapshot.utc_time) / 60);
         string when = (minutes < 60) ? StringFormat("in %dm", minutes)
                                      : StringFormat("in %dh%02dm", minutes / 60, minutes % 60);
         snapshot.news_lines[snapshot.news_line_count] =
            StringFormat("%s %s  %s  %s", TimeToString(events[best].utc_time, TIME_DATE | TIME_MINUTES),
                         events[best].currency, when, events[best].name);
         snapshot.news_line_count++;
        }
      if(snapshot.news_line_count == 0)
        {
         snapshot.news_lines[0] = "No high-impact events in the next 72 hours";
         snapshot.news_line_count = 1;
        }
     }

   void                    AlertExit(const STrackRecord &record)
     {
      if(record.origin != ASG_ORIGIN_LIVE)
         return;
      string status = "CLOSED";
      if(record.close_status == ASG_SIGNAL_TP2_HIT)
         status = "TP2 HIT";
      else if(record.close_status == ASG_SIGNAL_TP1_HIT)
         status = "TP1 HIT";
      else if(record.close_status == ASG_SIGNAL_SL_HIT)
         status = "SL HIT";
      else if(record.close_status == ASG_SIGNAL_TIME_STOP)
         status = "TIME STOP";
      string dir = (record.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL";
      string id_text = m_signal_engine.Registry().FormatId(record.id);
      string message = StringFormat("%s %s #%s %s %s | TP1 %+.2fR TP2 %+.2fR",
                                    status, dir, id_text, record.symbol,
                                    CHudTabs::TimeframeText(record.timeframe),
                                    record.result_tp1_r, record.result_tp2_r);
      m_alerts.Notify(ASG_ALERT_KIND_EXIT, ASG_GRADE_NONE,
                      "exit_" + id_text + "_" + IntegerToString((int)record.close_status),
                      "EXIT", message, false);
     }

   void                    AlertsOnTick(void)
     {
      if(m_engine_state != ASG_ENGINE_RUNNING)
         return;
      SSymbolContext context;
      m_market.GetContext(context);
      if(!context.valid && !m_data_problem_alerted)
        {
         m_data_problem_alerted = true;
         string reason = (StringLen(context.error) > 0) ? context.error : "Market snapshot unavailable";
         m_alerts.Notify(ASG_ALERT_KIND_DATA, ASG_GRADE_NONE,
                         "data_" + IntegerToString((long)TimeLocal() / 60), "DATA PROBLEM",
                         _Symbol + " " + CHudTabs::TimeframeText(_Period) + ": " + reason, false);
        }
      else if(context.valid)
         m_data_problem_alerted = false;

      STimeSnapshot time_snapshot;
      m_market.GetTimeSnapshot(time_snapshot);
      SCalendarEvent event;
      int seconds_until = 0;
      if(m_signal_engine.Calendar().NextEvent(time_snapshot.utc_time, event, seconds_until) &&
         seconds_until > 0 && seconds_until <= ASG_ALERT_NEWS_LEAD_SEC && event.importance >= 3)
        {
         string key = "news_" + event.currency + "_" + IntegerToString((long)event.utc_time);
         string message = StringFormat("%s HIGH IMPACT %s in %s", event.currency, event.name,
                                       CHudTabs::Countdown(seconds_until));
         m_alerts.Notify(ASG_ALERT_KIND_NEWS, ASG_GRADE_NONE, key, "NEWS", message, false);
        }
      if(time_snapshot.seconds_to_rollover > 0 &&
         time_snapshot.seconds_to_rollover <= ASG_ALERT_ROLLOVER_LEAD_SEC &&
         m_tracker.ActiveCount() > 0)
        {
         string key = "rollover_" + IntegerToString((long)time_snapshot.server_time / 3600);
         string message = StringFormat("Broker rollover in %s with %d active signal(s)",
                                       CHudTabs::Countdown((long)time_snapshot.seconds_to_rollover),
                                       m_tracker.ActiveCount());
         m_alerts.Notify(ASG_ALERT_KIND_ROLLOVER, ASG_GRADE_NONE, key,
                         "ROLLOVER", message, false);
        }
     }

   void                    ProcessSignalBar(void)
     {
      if(!m_market.IsNewBar())
         return;
      ulong perf_start = m_perf.Begin();
      m_market.ConsumeNewBar();
      if(m_engine_state != ASG_ENGINE_RUNNING)
        {
         m_perf.RecordBar(perf_start);
         return;
        }
      int emitted = m_signal_engine.OnClosedBar();
      for(int i = 0; i < m_signal_engine.PendingCount(); i++)
        {
         SSignal pending_signal;
         if(!m_signal_engine.PendingAt(i, pending_signal))
            continue;
         m_tracker.Add(pending_signal);
         if(pending_signal.origin == ASG_ORIGIN_LIVE)
            AlertSignal(pending_signal);
        }
      m_signal_engine.ClearPending();
      SProfileEvaluation state;
      for(int p = 0; p < ASG_PROFILE_COUNT; p++)
        {
         ENUM_ASG_PROFILE profile = (ENUM_ASG_PROFILE)p;
         if(!m_signal_engine.Latest(profile, state))
            continue;
         if(profile != m_state.profile || state.signal.origin != ASG_ORIGIN_LIVE)
            continue;
         m_chart_renderer.DrawSignal(state.signal, state.signal.atr);
        }
      SSmcAnalysis smc_now;
      m_signal_engine.SmcCopy(smc_now);
      m_smc_renderer.Render(smc_now, TimeCurrent() + (datetime)PeriodSeconds(_Period) * 10);
      if(emitted > 0)
         m_logger.Info(StringFormat("Signal bar complete: %d new signal(s)", emitted));
      m_status_detail = m_signal_engine.LatestSummary(m_state.profile);
      m_perf.RecordBar(perf_start);
     }

   void                    TrackerOnTick(void)
     {
      if(m_tracker.ActiveCount() == 0)
         return;
      SSymbolContext context;
      m_market.GetContext(context);
      double bid = (context.valid && context.bid > 0.0) ? context.bid : SymbolInfoDouble(_Symbol, SYMBOL_BID);
      double ask = (context.valid && context.ask > 0.0) ? context.ask : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      if(bid <= 0.0 || ask <= 0.0)
         return;
      datetime bar_open = iTime(_Symbol, _Period, 0);
      STrackRecord closed[];
      int closed_count = m_tracker.Update(_Symbol, bar_open, bid, ask, _Period, closed);
      for(int i = 0; i < closed_count; i++)
        {
         m_scorecard.Add(closed[i]);
         CReportExporter::AppendClosed(closed[i]);
         if(closed[i].id != 0 &&
            (closed[i].origin == ASG_ORIGIN_LIVE || closed[i].origin == ASG_ORIGIN_PARALLEL))
            m_signal_engine.Registry().MarkResult(closed[i].id, closed[i].close_status,
                                                   closed[i].result_tp1_r, closed[i].result_tp2_r,
                                                   closed[i].mfe_r, closed[i].mae_r);
         AlertExit(closed[i]);
        }
     }

   void                    OnTick(void)
     {
      if(!m_initialized)
         return;
      if(!m_tester && !m_visual && !m_warned_not_visual)
        {
         m_warned_not_visual = true;
         m_logger.Info("Visual mode is off; HUD updates are suspended until visual mode is enabled.");
        }
      ulong tick_start = m_perf.Begin();
      m_market.OnTick();
      if(m_engine_state == ASG_ENGINE_WARMING_UP)
         CheckWarmup();
      UpdateDataWaitState();
      UpdateNewsPauseState();
      ProcessSignalBar();
      TrackerOnTick();
      m_alerts.OnTick();
      AlertsOnTick();
      UpdateHudThrottled(false);
      m_perf.RecordTick(tick_start);
     }

   void                    OnTimer(void)
     {
      if(!m_initialized)
         return;
      m_market.Refresh();
      if(m_engine_state == ASG_ENGINE_WARMING_UP)
         CheckWarmup();
      UpdateDataWaitState();
      UpdateNewsPauseState();
      ProcessSignalBar();
      m_alerts.OnTick();
      AlertsOnTick();
      RefreshHudCalendar();
      if(m_scanner_inited)
        {
         m_scanner.Step();
         DrainScannerAlerts();
        }
      UpdateHudThrottled(false);
     }

   void                    OnChartEvent(const int id, const long &lparam, const double &dparam,
                                       const string &sparam)
     {
      if(!m_initialized || !m_hud_enabled)
         return;
      if(id == CHARTEVENT_OBJECT_CLICK)
        {
         m_hud.OnObjectClick(sparam);
         return;
        }
      if(id == CHARTEVENT_OBJECT_ENDEDIT)
        {
         m_hud.OnEditEnd(sparam);
         return;
        }
      if(id == CHARTEVENT_KEYDOWN)
        {
         m_hud.OnKeyDown(lparam);
         return;
        }
      if(id == CHARTEVENT_CHART_CHANGE)
        {
         m_hud.OnChartResize();
         return;
        }
      if(id == CHARTEVENT_CLICK)
        {
         m_hud.OnChartClick();
         return;
        }
     }

   //--- IHudHost implementation
   virtual void            HostToggleEngine(void)
     {
      if(m_engine_state == ASG_ENGINE_STOPPED || m_engine_state == ASG_ENGINE_ERROR)
         RequestStart();
      else
         RequestStop();
      UpdateEngineActiveFlag();
      CStateStore::Save(ChartID(), m_state, GetPointer(m_logger));
     }

   virtual void            HostStateChanged(const SAsgState &state)
     {
      m_state = state;
      NormalizeState();
      m_market.SetStyle(m_state.style, m_state.profile);
      m_signal_engine.SetStyle(m_state.style);
      m_signal_engine.SetProfile(m_state.profile);
      m_signal_engine.SetStrategy(m_state.strategy);
      m_signal_engine.SetFilterFlags(m_state.filter_flags);
      m_signal_engine.SetSmcEnabled(m_state.smc_enabled);
      m_smc_renderer.SetEnabled(m_state.smc_enabled && (!m_tester || m_visual));
      if(m_smc_renderer.Enabled() && m_engine_state == ASG_ENGINE_RUNNING)
        {
         SSmcAnalysis smc_sync;
         m_signal_engine.SmcCopy(smc_sync);
         m_smc_renderer.Render(smc_sync, TimeCurrent() + (datetime)PeriodSeconds(_Period) * 10);
        }
      m_overlay.Sync(_Symbol, _Period, m_state.overlay_flags);
      m_alerts.SetSound(m_state.alert_sound);
      m_alerts.SetPush(m_state.alert_push);
      if(m_scanner_inited)
        {
         m_scanner.Sync(m_state);
         if(m_tester)
            m_state.scanner_enabled = false;
         else if(m_state.scanner_enabled != m_scanner.Enabled())
           {
            if(!m_scanner.SetEnabled(m_state.scanner_enabled))
              {
               m_state.scanner_enabled = false;
               if(m_hud_enabled)
                  m_hud.SyncState(m_state);
              }
           }
        }
      if(m_hud_enabled)
         m_hud.SyncState(m_state);
      CStateStore::Save(ChartID(), m_state, GetPointer(m_logger));
     }

   virtual void            HostToggleScanner(void)
     {
      m_state.scanner_enabled = !m_state.scanner_enabled;
      HostStateChanged(m_state);
     }

   virtual void            HostSwitchSymbol(const string symbol)
     {
      if(StringLen(symbol) == 0)
         return;
      if(symbol == _Symbol)
         return;
      if(!ChartSetSymbolPeriod(0, symbol, _Period))
         m_logger.Warn("Chart symbol switch to " + symbol + " failed, code " +
                       IntegerToString(GetLastError()));
     }

   virtual void            HostCheckboxChanged(const int index, const bool enabled)
     {
      if(index < 0)
         return;
      if(index < ASG_CHECKBOX_FILTER_COUNT)
        {
         int bit = (1 << index);
         if(enabled)
            m_state.filter_flags |= bit;
         else
            m_state.filter_flags &= (~bit);
         m_signal_engine.SetFilterFlags(m_state.filter_flags);
        }
      else if(index < ASG_CHECKBOX_TOTAL_COUNT)
        {
         int bit = (1 << (index - ASG_CHECKBOX_FILTER_COUNT));
         if(enabled)
            m_state.overlay_flags |= bit;
         else
            m_state.overlay_flags &= (~bit);
         m_overlay.Sync(_Symbol, _Period, m_state.overlay_flags);
        }
      if(m_hud_enabled)
         m_hud.SyncState(m_state);
      CStateStore::Save(ChartID(), m_state, GetPointer(m_logger));
     }

   virtual void            HostExportCalendar(void)
     {
      int offset_seconds = (int)(TimeTradeServer() - TimeGMT());
      int exported = CCalendarExporter::Export("USD,EUR,GBP,JPY,AUD,NZD,CAD,CHF", 7,
                                               offset_seconds, GetPointer(m_logger));
      if(exported > 0)
         m_logger.Info(StringFormat("Calendar exported: %d events", exported));
      else
         m_logger.Warn("Calendar export: no events");
     }

   virtual void            HostSwitchTimeframe(const ENUM_TIMEFRAMES timeframe)
     {
      m_logger.Info("Chart timeframe switch requested: " + CHudTabs::TimeframeText(_Period) +
                    " -> " + CHudTabs::TimeframeText(timeframe));
      if(!ChartSetSymbolPeriod(0, _Symbol, timeframe))
         m_logger.Warn("Chart timeframe switch failed, code " + IntegerToString(GetLastError()));
     }

   virtual void            HostGetSnapshot(SHudSnapshot &snapshot)
     {
      SResolvedSymbol resolved;
      m_market.GetResolved(resolved);
      SSymbolContext context;
      m_market.GetContext(context);
      STimeSnapshot time_snapshot;
      m_market.GetTimeSnapshot(time_snapshot);
      SDataReadiness readiness = m_market.CheckReadiness();

      snapshot.engine_state = m_engine_state;
      snapshot.engine_active = (m_engine_state != ASG_ENGINE_STOPPED &&
                                m_engine_state != ASG_ENGINE_ERROR);
      snapshot.state_label = StateShortLabel(m_engine_state);
      snapshot.status_headline = m_status_headline;
      snapshot.status_detail = m_status_detail;

      snapshot.chart_symbol = _Symbol;
      snapshot.symbol = (StringLen(resolved.broker_symbol) > 0) ? resolved.broker_symbol : _Symbol;
      snapshot.timeframe_text = CHudTabs::TimeframeText(_Period);
      snapshot.class_text = m_market_ok ? CSymbolResolver::ClassName(context.symbol_class) : "UNKNOWN";
      snapshot.market_valid = context.valid;
      if(!context.valid)
        {
         if(StringLen(context.error) > 0)
            snapshot.market_error = context.error;
         else if(!m_market_ok)
            snapshot.market_error = m_error_message;
         else
            snapshot.market_error = "Waiting for first tick";
        }
      else
         snapshot.market_error = "";

      snapshot.market_open = time_snapshot.market_open;
      snapshot.session_text = CTimeService::SessionName(time_snapshot.session);
      snapshot.rollover_text = CHudTabs::Countdown(time_snapshot.seconds_to_rollover);
      snapshot.server_time_text = CHudTabs::HHMM(time_snapshot.server_time);
      snapshot.utc_time_text = CHudTabs::HHMM(time_snapshot.utc_time);
      snapshot.local_time_text = CHudTabs::HHMM(time_snapshot.local_time);
      snapshot.server_offset_text = m_market.TimeOffsetText();
      snapshot.time_rule_text = m_market.TimeRuleName();
      snapshot.time_warning = m_market.TimeWarning();

      snapshot.bid = context.bid;
      snapshot.ask = context.ask;
      snapshot.spread_points = context.spread_points;
      snapshot.atr = m_market.Atr();
      snapshot.atr_valid = m_market.AtrValid();
      snapshot.adx = m_market.Adx();
      snapshot.adx_valid = m_market.AdxValid();

      double max_cost_r = m_market.MaxCostR(m_state.profile, m_state.style);
      snapshot.max_cost_r = max_cost_r;
      snapshot.commission_known = m_market.CommissionKnown();
      snapshot.commission_per_lot = m_market.CommissionPerLot();
      snapshot.cost_valid = (m_market_ok && m_market.CommissionKnown());
      snapshot.cost_gate_passed = snapshot.cost_valid;
      if(snapshot.cost_valid)
        {
         snapshot.cost_text = "COST GATE " + DoubleToString(max_cost_r, 2) + "R  COMM " +
                              DoubleToString(snapshot.commission_per_lot, 2) + "/LOT";
        }
      else
        {
         snapshot.cost_text = "COST N/A";
        }

      snapshot.data_ready = readiness.ready;
      snapshot.data_progress = readiness.progress_text;

      SStyleRules style_rules = CStylePresets::Get(m_state.style);
      snapshot.tf_mismatch = !CStylePresets::SupportsTimeframe(m_state.style, _Period);
      snapshot.suggested_timeframe = style_rules.default_tf;
      snapshot.suggested_timeframe_text = CHudTabs::TimeframeText(style_rules.default_tf);

      string line_one = "";
      string line_two = "";
      int symbol_count = 0;
      CHudTabs::BuildSymbolLines(m_config.scanner_symbols, line_one, line_two, symbol_count);
      snapshot.configured_symbols = (line_two != "") ? (line_one + " | " + line_two) : line_one;
      snapshot.configured_symbol_count = symbol_count;

      snapshot.lot_text = "LOT N/A";
      snapshot.lot_valid = false;
      snapshot.lot_below_min = false;
      SProfileEvaluation evaluation;
      if(m_engine_state == ASG_ENGINE_RUNNING && m_signal_engine.Latest(m_state.profile, evaluation) &&
         evaluation.has_signal && evaluation.signal.direction != ASG_DIRECTION_NONE &&
         evaluation.signal.entry > 0.0 && evaluation.signal.sl > 0.0)
        {
         SLotResult lot = CLotCalculator::Calculate(_Symbol, evaluation.signal.direction,
                                                    evaluation.signal.entry, evaluation.signal.sl,
                                                    AccountInfoDouble(ACCOUNT_EQUITY),
                                                    m_state.risk_percent,
                                                    m_market.CommissionPerLot());
         snapshot.lot_text = lot.text;
         snapshot.lot_valid = lot.valid;
         snapshot.lot_below_min = lot.below_min;
        }
      FillScannerSnapshot(snapshot);
      FillNewsSnapshot(snapshot, resolved, context, time_snapshot);
     }

   bool                    IsHudEnabled(void) const { return m_hud_enabled; }
   ENUM_ASG_ENGINE_STATE   EngineState(void) const { return m_engine_state; }
  };

#endif // ASG_ENGINE_MQH
