//+------------------------------------------------------------------+
//| SignalEngine.mqh                                                  |
//| Part 04 pipeline: context, three profiles, S1, plan, score, tags  |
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
   ENUM_ASG_STYLE          m_style;
   ENUM_ASG_PROFILE        m_active_profile;
   datetime                m_last_bar_time;
   bool                    m_initialized;
   int                     m_evaluated_bars;
   int                     m_emitted_signals;
   SProfileEvaluation      m_latest[ASG_PROFILE_COUNT];

   void                    SetReject(SProfileEvaluation &state, const ENUM_ASG_REJECT_REASON reason,
                                     const string text)
     {
      state.has_signal = false;
      state.reject_reason = reason;
      state.reject_text = text;
     }

   bool                    BiasAllows(const ENUM_ASG_PROFILE profile, const ENUM_ASG_DIRECTION direction,
                                      const ENUM_ASG_BIAS bias) const
     {
      SProfileRules rules = CProfilePresets::Get(profile);
      if(bias == ASG_BIAS_UNCERTAIN)
         return rules.allow_bias_uncertain;
      bool aligned = (direction == ASG_DIRECTION_BUY && bias == ASG_BIAS_BULLISH) ||
                     (direction == ASG_DIRECTION_SELL && bias == ASG_BIAS_BEARISH);
      if(aligned)
         return true;
      return rules.allow_counter_trend;
     }

   void                    EvaluateProfile(const ENUM_ASG_PROFILE profile, SProfileEvaluation &state)
     {
      state.has_signal = false;
      state.reject_reason = ASG_REJECT_NONE;
      state.reject_text = "";
      state.evaluated_bar = m_last_bar_time;
      state.regime = m_regime.Current(profile);

      SProfileRules rules = CProfilePresets::Get(profile);
      if(rules.name != CProfilePresets::Name(profile))
        {
         SetReject(state, ASG_REJECT_DATA, "Profile rules mismatch");
         return;
        }
      if(m_context.atr_ratio < rules.atr_min_ratio || m_context.atr_ratio > rules.atr_max_ratio)
        {
         SetReject(state, ASG_REJECT_VOLATILITY, "ATR ratio outside the profile range");
         return;
        }
      if(state.regime == ASG_REGIME_SHOCK)
        {
         SetReject(state, ASG_REJECT_REGIME, "SHOCK regime blocks new signals");
         return;
        }

      SSignalCandidate candidate;
      if(!m_strategy.Evaluate(m_context, profile, state.regime, candidate))
        {
         SetReject(state, candidate.reject_reason, candidate.reject_text);
         return;
        }
      if(!BiasAllows(profile, candidate.direction, m_context.bias))
        {
         SetReject(state, ASG_REJECT_BIAS, "Bias does not allow this direction for the profile");
         return;
        }

      SS1Rules s1 = CStrategyPresets::S1(profile);
      STradePlan plan;
      if(!CTradePlan::Build(candidate.direction, candidate.entry, candidate.anchor,
                            m_context.spread_price, m_context.atr, m_style,
                            s1.sl_buffer_atr, m_context.digits, plan))
        {
         SetReject(state, ASG_REJECT_SL_RANGE, plan.reason);
         return;
        }

      SCostEstimate cost;
      if(!m_market->EstimateCost(plan.risk_distance, profile, m_style, cost) || !cost.valid)
        {
         SetReject(state, ASG_REJECT_DATA, "Cost estimate unavailable");
         return;
        }
      if(!cost.passes)
        {
         SetReject(state, ASG_REJECT_COST, "Transaction cost exceeds the profile limit");
         return;
        }

      SResolvedSymbol resolved;
      SSymbolContext symbol_context;
      m_market->GetResolved(resolved);
      m_market->GetContext(symbol_context);

      SScoreResult score;
      CScoreEngine::Compute(profile, m_style, candidate.direction, m_context.bias, state.regime,
                            candidate.body_ratio, candidate.close_position,
                            candidate.ema20_location_atr, m_context.atr_ratio, m_context.session,
                            symbol_context.symbol_class, resolved.canonical, 0, 0, 0, score);
      state.score = score;

      int minimum = CStrategyPresets::MinScore(profile, m_style, state.regime);
      if(score.score < minimum)
        {
         SetReject(state, ASG_REJECT_SCORE, StringFormat("Score %d below minimum %d",
                                                         score.score, minimum));
         return;
        }
      if(score.grade == ASG_GRADE_NONE)
        {
         SetReject(state, ASG_REJECT_SCORE, "Grade below the minimum");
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
         return;
        }
      if(rules.min_bars_between_same_direction > 0)
        {
         int bars_since = m_registry.BarsSinceSameDirection(symbol, profile, candidate.direction,
                                                            m_last_bar_time, tf_seconds);
         if(bars_since < rules.min_bars_between_same_direction)
           {
            SetReject(state, ASG_REJECT_DUPLICATE, "Same-direction cooldown is active");
            return;
           }
        }

      bool opposite_signal = m_registry.HasActiveOpposite(symbol, candidate.direction,
                                                          m_last_bar_time, tf_seconds, 2);
      SStyleRules style_rules = CStylePresets::Get(m_style);
      bool tf_mismatch = (style_rules.default_tf != m_context.signal_tf);
      bool short_history = m_context.bias_short_history;
      bool late = candidate.chase;
      int tags = CRiskTags::Build(profile, candidate.direction, m_context.bias,
                                  m_context.atr_ratio, m_context.rollover_risk, short_history,
                                  tf_mismatch, opposite_signal, late, false, false);

      SSignal signal;
      signal.id = 0;
      signal.symbol = symbol;
      signal.timeframe = m_context.signal_tf;
      signal.bar_time = m_last_bar_time;
      signal.bar_time_utc = m_context.utc_time;
      signal.profile = profile;
      signal.strategy = ASG_STRATEGY_TREND_PULLBACK;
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
      signal.smc_enabled = m_config.smc_enabled;
      signal.bias = m_context.bias;
      signal.momentum = m_context.momentum;
      signal.regime = state.regime;
      signal.session = m_context.session;
      signal.tags = tags;
      signal.pullback_token = candidate.pullback_token;
      signal.entry_state = late ? ASG_ENTRY_CHASE : ASG_ENTRY_VALID;
      signal.origin = ASG_ORIGIN_LIVE;
      signal.reject_reason = ASG_REJECT_NONE;
      signal.status = ASG_SIGNAL_ACTIVE;
      signal.spread_stop = false;
      signal.result_tp1_r = 0.0;
      signal.result_tp2_r = 0.0;
      signal.mfe_r = 0.0;
      signal.mae_r = 0.0;
      signal.ea_version = ASG_VERSION;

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
      if(m_logger != NULL)
        {
         string direction_text = (signal.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL";
         m_logger.Signal(StringFormat("%s #%s %s %s | score %d %s | entry %s SL %s TP1 %s TP2 %s",
                                      direction_text, m_registry.FormatId(signal.id),
                                      CProfilePresets::Name(profile),
                                      CStrategyPresets::S1Name(), signal.score,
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
      m_style = ASG_STYLE_DAY;
      m_active_profile = ASG_PROFILE_STANDARD;
      m_last_bar_time = 0;
      m_initialized = false;
      m_evaluated_bars = 0;
      m_emitted_signals = 0;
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
      m_last_bar_time = 0;
      m_evaluated_bars = 0;
      m_emitted_signals = 0;
      m_initialized = (m_market != NULL);
      return m_initialized;
     }

   void                    Deinit(void)
     {
      m_initialized = false;
      m_market = NULL;
      m_context.Clear();
     }

   void                    SetStyle(const ENUM_ASG_STYLE style) { m_style = style; }
   void                    SetProfile(const ENUM_ASG_PROFILE profile) { m_active_profile = profile; }

   bool                    IsInitialized(void) const { return m_initialized; }
   int                     EvaluatedBars(void) const { return m_evaluated_bars; }
   int                     EmittedSignals(void) const { return m_emitted_signals; }
   int                     SignalCount(void) const { return m_registry.Count(); }
   const CSignalContext   *Context(void) const { return &m_context; }
   CSignalRegistry        *Registry(void) { return &m_registry; }

   int                     OnClosedBar(void)
     {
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
      m_last_bar_time = bar_time;
      m_evaluated_bars++;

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
