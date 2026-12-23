//+------------------------------------------------------------------+
//| SignalEngine.mqh                                                  |
//| Signal pipeline: context, profiles, S1, filters, plan, score      |
//+------------------------------------------------------------------+
#ifndef ASG_SIGNAL_ENGINE_MQH
#define ASG_SIGNAL_ENGINE_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "../Core/Logger.mqh"
#include "../Config/ProfilePresets.mqh"
#include "../Config/StylePresets.mqh"
#include "../Config/StrategyPresets.mqh"
#include "../Market/MarketLayer.mqh"
#include "../Strategy/RegimeDetector.mqh"
#include "../Strategy/TrendPullback.mqh"
#include "../Strategy/DonchianBreakout.mqh"
#include "../Strategy/MeanReversion.mqh"
#include "../Strategy/SessionBreakout.mqh"
#include "../Strategy/PriceActionSR.mqh"
#include "../Smc/SmcAnalyzer.mqh"
#include "../Filter/FilterChain.mqh"
#include "../Fundamental/CalendarSource.mqh"
#include "../Fundamental/MacroBias.mqh"
#include "SignalContext.mqh"
#include "TradePlan.mqh"
#include "ScoreEngine.mqh"
#include "RiskTags.mqh"
#include "SignalRegistry.mqh"

struct SProfileEvaluation
  {
   bool                    has_signal;
   SSignal                 signal;
   SScoreResult            score;
   ENUM_ASG_REGIME         regime;
   ENUM_ASG_REJECT_REASON  reject_reason;
   string                  reject_text;
   datetime                evaluated_bar;
  };

class CSignalEngine
  {
private:
   CMarketLayer            *m_market;
   CLogger                 *m_logger;
   SAsgConfig              m_config;
   CSignalContext          m_context;
   CRegimeDetector         m_regime;
   CSignalRegistry         m_registry;
   CTrendPullback          m_strategy;
   CDonchianBreakout       m_s2;
   CMeanReversion          m_s3;
   CSessionBreakout        m_s4;
   CPriceActionSR          m_s5;
   CSmcAnalyzer            m_smc;
   SSmcAnalysis            m_smc_last;
   bool                    m_smc_enabled;
   ENUM_ASG_STRATEGY       m_strategy_id;
   CFilterChain            m_filters;
   CCalendarSource         m_calendar;
   CCalendarSource        *m_external_calendar;
   ENUM_ASG_STYLE          m_style;
   ENUM_ASG_PROFILE        m_active_profile;
   int                     m_filter_flags;
   datetime                m_last_bar_time;
   bool                    m_initialized;
   int                     m_evaluated_bars;
   int                     m_emitted_signals;
   int                     m_shadow_signals;
   SProfileEvaluation      m_latest[ASG_PROFILE_COUNT];
   SSignal                 m_pending[];
   int                     m_pending_count;
   bool                    m_news_available;

   void                    SetReject(SProfileEvaluation &state, const ENUM_ASG_REJECT_REASON reason,
                                     const string text)
     {
      state.has_signal = false;
      state.reject_reason = reason;
      state.reject_text = text;
     }

   void                    AddPending(const SSignal &signal)
     {
      if(m_pending_count >= ArraySize(m_pending))
         ArrayResize(m_pending, m_pending_count + 8);
      m_pending[m_pending_count] = signal;
      m_pending_count++;
     }

   void                    EmitShadow(const SSignal &base, const ENUM_ASG_REJECT_REASON reason,
                                     const string text)
     {
      SSignal shadow = base;
      shadow.id = 0;
      shadow.origin = ASG_ORIGIN_SHADOW;
      shadow.status = ASG_SIGNAL_CANCELLED;
      shadow.reject_reason = reason;
      shadow.tags = shadow.tags | ASG_TAG_SHADOW;
      m_shadow_signals++;
      AddPending(shadow);
      if(m_logger != NULL)
         m_logger.Info(StringFormat("SHADOW %s %s: %s", CProfilePresets::Name(shadow.profile),
                                    CStrategyPresets::StrategyName(m_strategy_id), text));
     }

   SSignal                 BuildBaseSignal(const ENUM_ASG_PROFILE profile,
                                           const SSignalCandidate &candidate,
                                           const STradePlan &plan, const SCostEstimate &cost,
                                           const SScoreResult &score, const ENUM_ASG_REGIME regime,
                                           const int tags, const ENUM_ASG_ORIGIN origin)
     {
      SSignal signal;
      signal.id = 0;
      signal.symbol = m_context.symbol;
      signal.timeframe = m_context.signal_tf;
      signal.bar_time = m_last_bar_time;
      signal.bar_time_utc = m_context.utc_time;
      signal.profile = profile;
      signal.strategy = m_strategy_id;
      signal.style = m_style;
      signal.direction = candidate.direction;
      signal.pattern = candidate.pattern;
      signal.entry = plan.entry;
      signal.sl = plan.sl;
      signal.tp1 = plan.tp1;
      signal.tp2 = plan.tp2;
      signal.rr_tp1 = plan.reward_tp1_r;
      signal.rr_tp2 = plan.reward_tp2_r;
      signal.atr = m_context.atr;
      signal.spread = m_context.spread_price;
      signal.cost_r = cost.total_cost_r;
      signal.score_base = score.score_base;
      signal.mod_macro = score.mod_macro;
      signal.mod_smc = score.mod_smc;
      signal.bonus_auto = score.bonus_auto;
      signal.score = score.score;
      signal.grade = score.grade;
      signal.smc_enabled = m_smc_enabled;
      signal.smc_summary = m_smc_last.summary;
      signal.bias = m_context.bias;
      signal.momentum = m_context.momentum;
      signal.regime = regime;
      signal.session = m_context.session;
      signal.tags = tags;
      signal.pullback_token = candidate.pullback_token;
      signal.entry_state = candidate.chase ? ASG_ENTRY_CHASE : ASG_ENTRY_VALID;
      signal.origin = origin;
      signal.reject_reason = ASG_REJECT_NONE;
      signal.status = ASG_SIGNAL_ACTIVE;
      signal.spread_stop = false;
      signal.result_tp1_r = 0.0;
      signal.result_tp2_r = 0.0;
      signal.mfe_r = 0.0;
      signal.mae_r = 0.0;
      signal.ea_version = ASG_VERSION;
      return signal;
     }

   void                    EvaluateProfile(const ENUM_ASG_PROFILE profile, SProfileEvaluation &state)
     {
      state.has_signal = false;
      state.reject_reason = ASG_REJECT_NONE;
      state.reject_text = "";
      state.evaluated_bar = m_last_bar_time;
      state.regime = m_regime.Current(profile);

      SProfileRules rules = CProfilePresets::Get(profile);
      SS1Rules s1 = CStrategyPresets::S1(profile);

      bool news_risk = false;
      bool news_blocked = Cal()->IsBlocked(profile, m_style, m_context.utc_time, news_risk);

      if(state.regime == ASG_REGIME_SHOCK)
        {
         SetReject(state, ASG_REJECT_REGIME, "SHOCK regime blocks new signals");
         return;
        }

      SSignalCandidate candidate;
      candidate.style = m_style;
      bool candidate_ok = false;
      if(m_strategy_id == ASG_STRATEGY_DONCHIAN)
         candidate_ok = m_s2.Evaluate(m_context, profile, state.regime, candidate);
      else if(m_strategy_id == ASG_STRATEGY_MEAN_REVERSION)
         candidate_ok = m_s3.Evaluate(m_context, profile, state.regime, candidate);
      else if(m_strategy_id == ASG_STRATEGY_SESSION_BREAK)
         candidate_ok = m_s4.Evaluate(m_context, profile, state.regime, candidate);
      else if(m_strategy_id == ASG_STRATEGY_PRICE_ACTION)
         candidate_ok = m_s5.Evaluate(m_context, profile, state.regime, candidate);
      else
         candidate_ok = m_strategy.Evaluate(m_context, profile, state.regime, candidate);
      if(!candidate_ok)
        {
         SetReject(state, candidate.reject_reason, candidate.reject_text);
         return;
        }

      STradePlan plan;
      double buffer_atr = (m_strategy_id == ASG_STRATEGY_TREND_PULLBACK) ? s1.sl_buffer_atr :
                                                                           candidate.sl_buffer_atr;
      bool plan_ok = candidate.custom_plan ?
                     CTradePlan::BuildCustom(candidate.direction, candidate.entry,
                                             candidate.custom_sl, candidate.custom_tp1,
                                             candidate.custom_tp2, m_context.spread_price,
                                             m_context.atr, m_style, m_context.digits, plan) :
                     CTradePlan::Build(candidate.direction, candidate.entry, candidate.anchor,
                                       m_context.spread_price, m_context.atr, m_style,
                                       buffer_atr, m_context.digits, plan);
      if(!plan_ok)
        {
         SetReject(state, ASG_REJECT_SL_RANGE, plan.reason);
         return;
        }

      SCostEstimate cost;
      bool cost_ok = m_market->EstimateCost(plan.risk_distance, profile, m_style, cost);
      double cost_r = cost_ok ? cost.total_cost_r : 0.0;
      double max_cost_r = rules.max_cost_r[m_style];
      bool cost_passes = (cost_ok && cost.passes);

      SFilterRequest request;
      request.profile = profile;
      request.style = m_style;
      request.direction = candidate.direction;
      request.bias = m_context.bias;
      request.session = m_context.session;
      request.regime = state.regime;
      request.atr_ratio = m_context.atr_ratio;
      request.adx_max_10 = m_context.adx_max_10;
      request.adx_min = s1.adx_min;
      request.cost_r = cost_r;
      request.max_cost_r = max_cost_r;
      request.cost_valid = cost_ok;
      request.news_blocked = news_blocked;
      request.news_risk = news_risk;
      request.flags = m_filter_flags;

      SFilterDecision decision;
      int failed_filter = -1;
      if(!m_filters.Evaluate(request, decision, failed_filter))
        {
         SetReject(state, decision.reason, decision.text);
         return;
        }
      if(!cost_passes && (m_filter_flags & ASG_FILTER_COST) != 0)
        {
         SetReject(state, ASG_REJECT_COST, "Transaction cost exceeds the profile limit");
         return;
        }
      news_risk = decision.news_risk;

      SResolvedSymbol resolved;
      SSymbolContext symbol_context;
      m_market->GetResolved(resolved);
      m_market->GetContext(symbol_context);

      double macro_modifier = CMacroBias::Modifier(*Cal(), candidate.direction, m_style,
                                                   resolved.canonical, symbol_context.symbol_class,
                                                   m_context.utc_time);
      SScoreResult score;
      int smc_modifier = m_smc_enabled ? CSmcAnalyzer::Modifier(m_smc_last, candidate.direction,
                                                                plan.entry, plan.sl) : 0;
      CScoreEngine::Compute(profile, m_style, m_strategy_id, candidate.direction, m_context.bias,
                            m_context.adx_bias, state.regime, candidate.body_ratio,
                            candidate.close_position, candidate.ema20_location_atr,
                            m_context.atr_ratio, m_context.session, symbol_context.symbol_class,
                            resolved.canonical, (int)macro_modifier, smc_modifier, 0, score);
      state.score = score;

      SStyleRules style_rules = CStylePresets::Get(m_style);
      bool tf_mismatch = (style_rules.default_tf != m_context.signal_tf);
      bool short_history = m_context.bias_short_history;
      bool late = candidate.chase;
      int bars_window = 2;
      int opposite_signal = m_registry.HasActiveOpposite(m_context.symbol, candidate.direction,
                                                         m_last_bar_time,
                                                         PeriodSeconds(m_context.signal_tf),
                                                         bars_window);
      int tags = CRiskTags::Build(profile, candidate.direction, m_context.bias,
                                  m_context.atr_ratio, m_context.rollover_risk, short_history,
                                  tf_mismatch, opposite_signal, late, false, news_risk);
      if(m_smc_enabled)
         tags = tags | ASG_TAG_EXPERIMENTAL;

      ENUM_ASG_ORIGIN origin = (profile == m_active_profile) ? ASG_ORIGIN_LIVE :
                                                                 ASG_ORIGIN_PARALLEL;
      SSignal signal = BuildBaseSignal(profile, candidate, plan, cost, score, state.regime, tags,
                                       origin);

      int minimum = CStrategyPresets::MinScore(profile, m_style, state.regime);
      if(score.score < minimum || score.grade == ASG_GRADE_NONE)
        {
         string reason_text = (score.score < minimum) ?
                              StringFormat("Score %d below minimum %d", score.score, minimum) :
                              "Grade below the minimum";
         SetReject(state, ASG_REJECT_SCORE, reason_text);
         EmitShadow(signal, ASG_REJECT_SCORE, reason_text);
         return;
        }

      string symbol = m_context.symbol;
      int tf_seconds = PeriodSeconds(m_context.signal_tf);
      if(m_registry.HasDuplicate(symbol, profile, m_last_bar_time, candidate.direction))
        {
         SetReject(state, ASG_REJECT_DUPLICATE, "Duplicate signal on the same bar");
         return;
        }
      int per_pullback = s1.max_signal_per_pullback;
      if(rules.max_signals_per_pullback < per_pullback)
         per_pullback = rules.max_signals_per_pullback;
      if(m_registry.CountInPullback(symbol, profile, candidate.pullback_token) >= per_pullback)
        {
         SetReject(state, ASG_REJECT_DUPLICATE, "Pullback signal limit reached");
         EmitShadow(signal, ASG_REJECT_DUPLICATE, "Pullback signal limit reached");
         return;
        }
      if(rules.min_bars_between_same_direction > 0)
        {
         int bars_since = m_registry.BarsSinceSameDirection(symbol, profile, candidate.direction,
                                                            m_last_bar_time, tf_seconds);
         if(bars_since < rules.min_bars_between_same_direction)
           {
            SetReject(state, ASG_REJECT_DUPLICATE, "Same-direction cooldown is active");
            EmitShadow(signal, ASG_REJECT_DUPLICATE, "Same-direction cooldown is active");
            return;
           }
        }

      int index = m_registry.Add(signal);
      if(index < 0)
        {
         SetReject(state, ASG_REJECT_DATA, "Signal registry is full");
         return;
        }
      SSignal stored;
      if(m_registry.Get(index, stored))
         signal = stored;

      state.has_signal = true;
      state.signal = signal;
      state.reject_reason = ASG_REJECT_NONE;
      state.reject_text = "";
      m_emitted_signals++;
      AddPending(signal);
      if(m_logger != NULL)
        {
         string direction_text = (signal.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL";
         m_logger.Signal(StringFormat("%s #%s %s %s | score %d %s | entry %s SL %s TP1 %s TP2 %s",
                                      direction_text, m_registry.FormatId(signal.id),
                                      CProfilePresets::Name(profile),
                                      CStrategyPresets::StrategyName(m_strategy_id), signal.score,
                                      CScoreEngine::GradeText(signal.grade),
                                      DoubleToString(signal.entry, m_context.digits),
                                      DoubleToString(signal.sl, m_context.digits),
                                      DoubleToString(signal.tp1, m_context.digits),
                                      DoubleToString(signal.tp2, m_context.digits)));
        }
     }

public:
                        CSignalEngine(void)
     {
      m_market = NULL;
      m_logger = NULL;
      m_external_calendar = NULL;
      m_style = ASG_STYLE_DAY;
      m_strategy_id = ASG_STRATEGY_TREND_PULLBACK;
      m_smc_enabled = false;
      ResetSmcAnalysis();
      m_active_profile = ASG_PROFILE_STANDARD;
      m_filter_flags = ASG_FILTER_DEFAULT_MASK;
      m_last_bar_time = 0;
      m_initialized = false;
      m_evaluated_bars = 0;
      m_emitted_signals = 0;
      m_shadow_signals = 0;
      m_pending_count = 0;
      m_news_available = false;
      ArrayResize(m_pending, 0);
     }

   bool                    Init(CMarketLayer *market, CLogger *logger, const SAsgConfig &config)
     {
      m_market = market;
      m_logger = logger;
      m_config = config;
      m_style = (market != NULL) ? market->Style() : config.default_style;
      m_active_profile = (market != NULL) ? market->Profile() : config.default_profile;
      m_registry.Init(ASG_SIGNAL_HISTORY_LIMIT);
      m_regime.Reset();
      if(m_external_calendar == NULL)
         m_calendar.Reset();
      m_filters.ResetCounters();
      m_strategy.SetFilterFlags(m_filter_flags);
      m_strategy_id = config.default_strategy;
      m_smc_enabled = config.smc_enabled;
      m_s2.Reset();
      m_s4.Reset();
      ResetSmcAnalysis();
      m_last_bar_time = 0;
      m_evaluated_bars = 0;
      m_emitted_signals = 0;
      m_shadow_signals = 0;
      m_pending_count = 0;
      m_initialized = (m_market != NULL);
      return m_initialized;
     }

   void                    Deinit(void)
     {
      m_initialized = false;
      m_market = NULL;
      m_context.Clear();
      if(m_external_calendar == NULL)
         m_calendar.Reset();
     }

   void                    ResetSmcAnalysis(void)
     {
      ZeroMemory(m_smc_last);
      m_smc_last.summary = "NONE";
     }

   void                    SetStyle(const ENUM_ASG_STYLE style) { m_style = style; }
   void                    SetProfile(const ENUM_ASG_PROFILE profile) { m_active_profile = profile; }

   void                    SetStrategy(const ENUM_ASG_STRATEGY strategy)
     {
      if(strategy < ASG_STRATEGY_TREND_PULLBACK || strategy >= ASG_STRATEGY_COUNT)
         return;
      if(m_strategy_id == strategy)
         return;
      m_strategy_id = strategy;
      m_regime.Reset();
      m_s2.Reset();
      m_s4.Reset();
     }

   ENUM_ASG_STRATEGY       Strategy(void) const { return m_strategy_id; }

   void                    SetSmcEnabled(const bool enabled)
     {
      m_smc_enabled = enabled;
      if(!enabled)
         m_smc_last.mod_smc = 0;
     }

   bool                    SmcEnabled(void) const { return m_smc_enabled; }
   void                    SmcCopy(SSmcAnalysis &out) const { out = m_smc_last; }

   void                    SetFilterFlags(const int flags)
     {
      m_filter_flags = flags;
      m_strategy.SetFilterFlags(flags);
     }

   int                     FilterFlags(void) const { return m_filter_flags; }
   bool                    NewsAvailable(void) const { return m_news_available; }
   int                     EvaluatedBars(void) const { return m_evaluated_bars; }
   int                     EmittedSignals(void) const { return m_emitted_signals; }
   int                     ShadowSignals(void) const { return m_shadow_signals; }
   int                     SignalCount(void) const { return m_registry.Count(); }
   void                    SetCalendar(CCalendarSource *source) { m_external_calendar = source; }
   CCalendarSource        *Cal(void) { return (m_external_calendar != NULL) ? m_external_calendar : &m_calendar; }
   CCalendarSource        *Calendar(void) { return Cal(); }
   const CSignalContext   *Context(void) const { return &m_context; }
   CSignalRegistry        *Registry(void) { return &m_registry; }

   int                     PendingCount(void) const { return m_pending_count; }

   bool                    PendingAt(const int index, SSignal &signal) const
     {
      if(index < 0 || index >= m_pending_count)
         return false;
      signal = m_pending[index];
      return true;
     }

   void                    ClearPending(void) { m_pending_count = 0; }

   int                     OnClosedBar(void)
     {
      m_pending_count = 0;
      if(!m_initialized || m_market == NULL)
         return 0;
      if(!m_context.Build(m_market))
        {
         if(m_logger != NULL && StringLen(m_context.error) > 0)
            m_logger.Warn("Signal context: " + m_context.error);
         for(int p = 0; p < ASG_PROFILE_COUNT; p++)
           {
            ENUM_ASG_PROFILE profile = (ENUM_ASG_PROFILE)p;
            SetReject(m_latest[p], ASG_REJECT_DATA, m_context.error);
            m_latest[p].regime = m_regime.Current(profile);
            m_latest[p].evaluated_bar = m_last_bar_time;
           }
         return 0;
        }

      datetime bar_time = m_context.Bar(1).time;
      if(bar_time == 0 || bar_time == m_last_bar_time)
         return 0;
      if(!m_context.bias_short_history)
        {
         SResolvedSymbol resolved;
         SSymbolContext symbol_context;
         m_market->GetResolved(resolved);
         m_market->GetContext(symbol_context);
         int offset_seconds = (int)((long)TimeTradeServer() - (long)TimeGMT());
         m_news_available = Cal()->Refresh(resolved.canonical, symbol_context.symbol_class,
                                               m_context.utc_time, offset_seconds, false);
        }
      m_last_bar_time = bar_time;
      m_evaluated_bars++;
      CSmcAnalyzer::Analyze(m_context.rates, ArraySize(m_context.rates), m_context.atr,
                            m_smc_last);

      int emitted = 0;
      for(int p = 0; p < ASG_PROFILE_COUNT; p++)
        {
         ENUM_ASG_PROFILE profile = (ENUM_ASG_PROFILE)p;
         ENUM_ASG_REGIME candidate = m_regime.Classify(profile, m_context.bias, m_context.adx,
                                                       m_context.adx_prev_3, m_context.atr_ratio);
         m_regime.Update(profile, candidate);
         EvaluateProfile(profile, m_latest[p]);
         if(m_latest[p].has_signal)
            emitted++;
        }
      return emitted;
     }

   bool                    Latest(const ENUM_ASG_PROFILE profile, SProfileEvaluation &state) const
     {
      int index = (int)profile;
      if(index < 0 || index >= ASG_PROFILE_COUNT)
         return false;
      state = m_latest[index];
      return state.has_signal;
     }

   bool                    LatestActive(SProfileEvaluation &state) const
     {
      return Latest(m_active_profile, state);
     }

   string                  LatestSummary(const ENUM_ASG_PROFILE profile) const
     {
      int index = (int)profile;
      if(index < 0 || index >= ASG_PROFILE_COUNT)
         return "No data";
      SProfileEvaluation state = m_latest[index];
      if(state.has_signal)
        {
         string direction = (state.signal.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL";
         return StringFormat("%s #%s | score %d %s | %s", direction,
                             m_registry.FormatId(state.signal.id), state.signal.score,
                             CScoreEngine::GradeText(state.signal.grade),
                             CStrategyPresets::RegimeName(state.regime));
        }
      if(StringLen(state.reject_text) > 0)
         return "WAIT - " + state.reject_text;
      return "WAIT";
     }
  };

#endif // ASG_SIGNAL_ENGINE_MQH
