//+------------------------------------------------------------------+
//| MarketLayer.mqh                                                   |
//| Facade for symbol, time, cost, indicator and bar services         |
//+------------------------------------------------------------------+
#ifndef ASG_MARKET_LAYER_MQH
#define ASG_MARKET_LAYER_MQH

#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"
#include "../Config/StylePresets.mqh"
#include "SymbolResolver.mqh"
#include "SymbolContext.mqh"
#include "TimeService.mqh"
#include "CostModel.mqh"
#include "IndicatorPool.mqh"
#include "BarDetector.mqh"

class CMarketLayer
  {
private:
   CLogger                 *m_logger;
   SAsgConfig              m_config;
   SResolvedSymbol         m_resolved;
   CSymbolContext          m_context;
   CTimeService            m_time_service;
   CCostModel              m_cost_model;
   CIndicatorPool          m_indicator_pool;
   CBarDetector            m_bar_detector;
   ENUM_TIMEFRAMES         m_chart_tf;
   ENUM_ASG_STYLE          m_style;
   ENUM_ASG_PROFILE        m_profile;
   bool                    m_initialized;
   bool                    m_indicators_ready;
   bool                    m_new_bar;
   bool                    m_atr_valid;
   bool                    m_adx_valid;
   double                  m_atr;
   double                  m_adx;
   string                  m_init_error;
   string                  m_last_tick_error;
   STimeSnapshot           m_time_snapshot;

   void                    RefreshMarket(void)
     {
      datetime server_now = TimeTradeServer();
      datetime utc_now = m_time_service.ServerToUtc(server_now);
      m_time_service.FillSnapshot(server_now, m_time_snapshot);
      long offset = (long)server_now - (long)utc_now;
      m_context.Refresh(server_now, utc_now, offset, m_time_snapshot.market_open);

      SSymbolContext context;
      m_context.CopyTo(context);
      m_cost_model.Refresh(context);

      if(!context.valid)
        {
         if(context.error != m_last_tick_error)
           {
            if(m_logger != NULL)
               m_logger->Warn(StringFormat("Market data warning: %s", context.error));
            m_last_tick_error = context.error;
           }
        }
      else if(m_last_tick_error != "")
         m_last_tick_error = "";
     }

   void                    UpdateIndicatorValues(void)
     {
      if(!m_indicators_ready || !m_resolved.valid)
         return;
      double atr_value = 0.0;
      bool atr_ok = m_indicator_pool.ReadAtr(m_resolved.broker_symbol, m_chart_tf, 14, 1, atr_value);
      m_atr_valid = (atr_ok && atr_value > 0.0);
      if(m_atr_valid)
         m_atr = atr_value;

      double adx_value = 0.0;
      bool adx_ok = m_indicator_pool.ReadAdx(m_resolved.broker_symbol, m_chart_tf, 14, 1, adx_value);
      m_adx_valid = (adx_ok && adx_value >= 0.0);
      if(m_adx_valid)
         m_adx = adx_value;
     }

public:
                        CMarketLayer(void)
     {
      m_logger = NULL;
      m_chart_tf = PERIOD_M15;
      m_style = ASG_STYLE_DAY;
      m_profile = ASG_PROFILE_STANDARD;
      m_initialized = false;
      m_indicators_ready = false;
      m_atr_valid = false;
      m_adx_valid = false;
      m_atr = 0.0;
      m_adx = 0.0;
      m_init_error = "";
      m_last_tick_error = "";
     }

   bool                    Init(const string chart_symbol, const ENUM_TIMEFRAMES chart_tf,
                               const SAsgConfig &config, CLogger *logger)
     {
      m_logger = logger;
      m_config = config;
      m_chart_tf = chart_tf;
      m_style = config.default_style;
      m_profile = config.default_profile;
      m_initialized = false;
      m_indicators_ready = false;
      m_atr_valid = false;
      m_adx_valid = false;
      m_atr = 0.0;
      m_adx = 0.0;
      m_init_error = "";
      m_last_tick_error = "";

      m_resolved = CSymbolResolver::Resolve(chart_symbol, config.symbol_override, logger);
      if(!m_resolved.valid)
        {
         m_init_error = m_resolved.error;
         if(m_logger != NULL)
            m_logger->Error("Market layer failed to resolve symbol: " + m_init_error);
         return false;
        }

      m_context.Init(m_resolved);
      m_indicator_pool.Init(logger);

      string reference_symbol = CSymbolResolver::FindReferenceForexSymbol(m_resolved);
      m_time_service.Init(config.server_time_rule, config.server_base_offset_hours,
                          reference_symbol, logger);

      m_cost_model.Init(m_resolved, config.commission_per_lot, config.slippage_points, logger);
      if(StringLen(m_cost_model.Warning()) > 0 && m_logger != NULL)
         m_logger->Debug("Cost model warning: " + m_cost_model.Warning());

      m_initialized = true;
      m_new_bar = false;
      RefreshMarket();
      return true;
     }

   void                    Deinit(void)
     {
      m_indicator_pool.ReleaseAll();
      m_bar_detector.Clear();
      m_initialized = false;
      m_indicators_ready = false;
     }

   void                    SetStyle(const ENUM_ASG_STYLE style, const ENUM_ASG_PROFILE profile)
     {
      m_style = style;
      m_profile = profile;
     }

   ENUM_ASG_STYLE          Style(void) const       { return m_style; }
   ENUM_ASG_PROFILE        Profile(void) const     { return m_profile; }
   ENUM_TIMEFRAMES         ChartTimeframe(void) const { return m_chart_tf; }

   ENUM_TIMEFRAMES         BiasTimeframe(void) const
     {
      return CStylePresets::BiasTimeframe(m_style, m_chart_tf);
     }

   bool                    IsInitialized(void) const { return m_initialized; }
   bool                    IsIndicatorsReady(void) const { return m_indicators_ready; }
   string                  InitError(void) const     { return m_init_error; }
   int                     IndicatorHandleCount(void) const { return m_indicator_pool.HandleCount(); }
   int                     IndicatorFailureCount(void) const { return m_indicator_pool.FailureCount(); }
   bool                    AtrValid(void) const      { return m_atr_valid; }
   bool                    AdxValid(void) const      { return m_adx_valid; }
   double                  Atr(void) const           { return m_atr; }
   double                  Adx(void) const           { return m_adx; }
   bool                    IsNewBar(void) const      { return m_new_bar; }
   void                    ConsumeNewBar(void)       { m_new_bar = false; }
   string                  BrokerSymbol(void) const  { return m_resolved.broker_symbol; }
   CIndicatorPool         *Indicators(void)          { return &m_indicator_pool; }

   bool                    EstimateCost(const double sl_distance_price, const ENUM_ASG_PROFILE profile,
                                        const ENUM_ASG_STYLE style, SCostEstimate &estimate) const
     {
      if(!m_initialized || !m_cost_model.IsInitialized())
         return false;
      return m_cost_model.Estimate(sl_distance_price, profile, style, estimate);
     }

   void                    GetResolved(SResolvedSymbol &resolved) const
     {
      resolved = m_resolved;
     }

   void                    GetContext(SSymbolContext &context) const
     {
      m_context.CopyTo(context);
     }

   void                    GetTimeSnapshot(STimeSnapshot &snapshot) const
     {
      snapshot = m_time_snapshot;
     }

   string                  TimeRuleName(void) const
     {
      return m_time_service.RuleName();
     }

   string                  TimeOffsetText(void) const
     {
      return m_time_service.OffsetTextAtUtc(m_time_snapshot.utc_time);
     }

   string                  TimeWarning(void) const
     {
      return m_time_service.Warning();
     }

   bool                    TimeUnsure(void) const
     {
      return m_time_service.IsUnsure();
     }

   bool                    IsMarketOpen(void) const
     {
      return m_time_snapshot.market_open;
     }

   double                  MaxCostR(const ENUM_ASG_PROFILE profile, const ENUM_ASG_STYLE style) const
     {
      return m_cost_model.MaxCostR(profile, style);
     }

   bool                    CommissionKnown(void) const
     {
      return m_cost_model.IsCommissionKnown();
     }

   double                  CommissionPerLot(void) const
     {
      return m_cost_model.CommissionPerLot();
     }

   string                  CostWarning(void) const
     {
      return m_cost_model.Warning();
     }

   void                    Refresh(void)
     {
      if(!m_initialized)
         return;
      RefreshMarket();
     }

   void                    OnTick(void)
     {
      if(!m_initialized)
         return;
      RefreshMarket();
      if(m_resolved.valid)
        {
         bool new_bar = m_bar_detector.IsNewBar(m_resolved.broker_symbol, m_chart_tf);
         if(new_bar)
           {
            m_new_bar = true;
            if(m_logger != NULL)
               m_logger->Debug("New bar on " + m_resolved.broker_symbol + " " +
                               EnumToString(m_chart_tf));
            UpdateIndicatorValues();
           }
         else if(m_indicators_ready && (!m_atr_valid || !m_adx_valid))
            UpdateIndicatorValues();
        }
     }

   SDataReadiness          CheckReadiness(void)
     {
      SDataReadiness readiness;
      readiness.ready = false;
      readiness.signal_bars = 0;
      readiness.signal_required = ASG_BARS_SIGNAL_REQUIRED;
      readiness.bias_bars = 0;
      readiness.bias_required = ASG_BARS_BIAS_MIN;
      readiness.momentum_bars = 0;
      readiness.momentum_required = ASG_BARS_MOMENTUM_MIN;
      readiness.progress_text = "WARMING UP";
      readiness.blocking_reason = "Market layer is not initialized";

      if(!m_initialized || !m_resolved.valid)
         return readiness;

      ENUM_TIMEFRAMES bias_tf = BiasTimeframe();
      readiness.signal_bars = Bars(m_resolved.broker_symbol, m_chart_tf);
      readiness.bias_bars = Bars(m_resolved.broker_symbol, bias_tf);
      readiness.momentum_bars = Bars(m_resolved.broker_symbol, m_chart_tf);

      if(readiness.signal_bars < readiness.signal_required)
        {
         readiness.progress_text = StringFormat("WARMING UP %d/%d",
                                                 readiness.signal_bars, readiness.signal_required);
         readiness.blocking_reason = "Signal timeframe history is still loading";
         return readiness;
        }
      if(readiness.bias_bars < readiness.bias_required)
        {
         readiness.progress_text = StringFormat("WARMING UP BIAS %d/%d",
                                                 readiness.bias_bars, readiness.bias_required);
         readiness.blocking_reason = "Bias timeframe history is still loading";
         return readiness;
        }
      if(readiness.momentum_bars < readiness.momentum_required)
        {
         readiness.progress_text = StringFormat("WARMING UP MOMENTUM %d/%d",
                                                 readiness.momentum_bars, readiness.momentum_required);
         readiness.blocking_reason = "Momentum timeframe history is still loading";
         return readiness;
        }

      readiness.ready = true;
      readiness.progress_text = "DATA READY";
      readiness.blocking_reason = "";
      return readiness;
     }

   bool                    WarmIndicators(void)
     {
      if(!m_initialized || !m_resolved.valid)
         return false;
      bool ok = m_indicator_pool.Prepare(m_resolved.broker_symbol, m_chart_tf, BiasTimeframe());
      m_indicators_ready = ok;
      if(ok)
         UpdateIndicatorValues();
      return ok;
     }
  };

#endif // ASG_MARKET_LAYER_MQH
