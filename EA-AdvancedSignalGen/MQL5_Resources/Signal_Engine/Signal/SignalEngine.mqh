//+------------------------------------------------------------------+
//| SignalEngine.mqh                                                  |
//| Signal pipeline: context, profiles, strategies, filters, score    |
//+------------------------------------------------------------------+
#ifndef ASG_SIGNAL_ENGINE_MQH
#define ASG_SIGNAL_ENGINE_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "../Core/Logger.mqh"
#include "../Config/ProfilePresets.mqh"
#include "../Config/StylePresets.mqh"
#include "../Config/StrategyPresets.mqh"
#include "../Config/GateRegistry.mqh"
#include "../Market/MarketLayer.mqh"
#include "../Strategy/RegimeDetector.mqh"
#include "../Strategy/TrendPullback.mqh"
#include "../Strategy/DonchianBreakout.mqh"
#include "../Strategy/MeanReversion.mqh"
#include "../Strategy/SessionBreakout.mqh"
#include "../Strategy/PriceActionSR.mqh"
#include "../Strategy/AutoRouter.mqh"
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

struct SEvaluatedCandidate
  {
   bool                    raw_valid;
   bool                    pipeline_ok;
   ENUM_ASG_STRATEGY       strategy;
   SSignalCandidate        candidate;
   STradePlan              plan;
   SCostEstimate           cost;
   double                  cost_r;
   bool                    cost_ok;
   bool                    cost_passes;
   SFilterDecision         decision;
   bool                    news_risk;
   double                  macro_modifier;
   int                     smc_modifier;
   SResolvedSymbol         resolved;
   SSymbolContext          symbol_context;
   SScoreResult            score;
   ENUM_ASG_REJECT_REASON  reject_reason;
   string                  reject_text;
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
   CGateRegistry           m_gate;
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
                                    CStrategyPresets::StrategyName(shadow.strategy), text));
     }

   void                    ResetEvaluation(SEvaluatedCandidate &evaluated,
                                           const ENUM_ASG_STRATEGY strategy)
     {
      evaluated.raw_valid = false;
      evaluated.pipeline_ok = false;
      evaluated.strategy = strategy;
      evaluated.cost_r = 0.0;
      evaluated.cost_ok = false;
      evaluated.cost_passes = false;
      evaluated.news_risk = false;
      evaluated.macro_modifier = 0.0;
      evaluated.smc_modifier = 0;
      evaluated.reject_reason = ASG_REJECT_NONE;
      evaluated.reject_text = "";
     }

   bool                    EvaluateRawCandidate(const ENUM_ASG_PROFILE profile,
                                                const ENUM_ASG_REGIME regime,
                                                const ENUM_ASG_STRATEGY strategy,
                                                const SProfileRules &rules, const SS1Rules &s1,
                                                const bool news_blocked, const bool news_risk,
                                                SEvaluatedCandidate &evaluated)
     {
      ResetEvaluation(evaluated, strategy);
      if(strategy == ASG_STRATEGY_AUTO || strategy < ASG_STRATEGY_TREND_PULLBACK ||
         strategy >= ASG_STRATEGY_COUNT)
        {
         evaluated.reject_reason = ASG_REJECT_UNSUPPORTED;
         evaluated.reject_text = "Invalid strategy for evaluation";
         return false;
        }

      SSignalCandidate candidate;
      candidate.style = m_style;
      bool candidate_ok = false;
      if(strategy == ASG_STRATEGY_DONCHIAN)
         candidate_ok = m_s2.Evaluate(m_context, profile, regime, candidate);
      else if(strategy == ASG_STRATEGY_MEAN_REVERSION)
         candidate_ok = m_s3.Evaluate(m_context, profile, regime, candidate);
      else if(strategy == ASG_STRATEGY_SESSION_BREAK)
         candidate_ok = m_s4.Evaluate(m_context, profile, regime, candidate);
      else if(strategy == ASG_STRATEGY_PRICE_ACTION)
         candidate_ok = m_s5.Evaluate(m_context, profile, regime, candidate);
      else
         candidate_ok = m_strategy.Evaluate(m_context, profile, regime, candidate);
      if(!candidate_ok)
        {
         evaluated.reject_reason = candidate.reject_reason;
         evaluated.reject_text = candidate.reject_text;
         return false;
        }
      evaluated.raw_valid = true;
      evaluated.candidate = candidate;

      STradePlan plan;
      double buffer_atr = (strategy == ASG_STRATEGY_TREND_PULLBACK) ? s1.sl_buffer_atr :
                                                                      candidate.sl_buffer_atr;
      bool plan_ok = candidate.custom_plan ?
                     CTradePlan::BuildCustom(candidate.direction, candidate.entry,
                                             candidate.custom_sl, candidate.custom_tp1,
                                             candidate.custom_tp2, m_context.spread_price,
                                             m_context.atr, m_style, m_context.digits,
                                             candidate.rescale_custom_tp, plan) :
                     CTradePlan::Build(candidate.direction, candidate.entry, candidate.anchor,
                                       m_context.spread_price, m_context.atr, m_style,
                                       buffer_atr, m_context.digits, plan);
      if(!plan_ok)
        {
         evaluated.reject_reason = ASG_REJECT_SL_RANGE;
         evaluated.reject_text = plan.reason;
         return true;
        }
      evaluated.plan = plan;

      m_market.GetResolved(evaluated.resolved);
      m_market.GetContext(evaluated.symbol_context);
      evaluated.macro_modifier = CMacroBias::Modifier(*Cal(), candidate.direction, m_style,
                                                      evaluated.resolved.canonical,
                                                      evaluated.symbol_context.symbol_class,
                                                      m_context.utc_time);
      evaluated.smc_modifier = m_smc_enabled ?
                               CSmcAnalyzer::Modifier(m_smc_last, candidate.direction,
                                                      plan.entry, plan.sl) : 0;

      SCostEstimate cost;
      bool cost_ok = m_market.EstimateCost(plan.risk_distance, profile, m_style, cost);
      double cost_r = cost_ok ? cost.total_cost_r : 0.0;
      double max_cost_r = rules.max_cost_r[m_style];
      bool cost_passes = (cost_ok && cost.passes);
      evaluated.cost = cost;
      evaluated.cost_r = cost_r;
      evaluated.cost_ok = cost_ok;
      evaluated.cost_passes = cost_passes;

      SFilterRequest request;
      request.profile = profile;
      request.style = m_style;
      request.strategy = strategy;
      request.direction = candidate.direction;
      request.bias = m_context.bias;
      request.session = m_context.session;
      request.regime = regime;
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
         evaluated.decision = decision;
         evaluated.reject_reason = decision.reason;
         evaluated.reject_text = decision.text;
         return true;
        }
      evaluated.decision = decision;
      evaluated.news_risk = decision.news_risk;
      if(!cost_passes && (m_filter_flags & ASG_FILTER_COST) != 0)
        {
         evaluated.reject_reason = ASG_REJECT_COST;
         evaluated.reject_text = "Transaction cost exceeds the profile limit";
         return true;
        }

      evaluated.pipeline_ok = true;
      return true;
     }

   void                    EmitShadowCandidate(const ENUM_ASG_PROFILE profile,
                                               SProfileEvaluation &state,
                                               SEvaluatedCandidate &evaluated,
                                               const int bonus_auto)
     {
      if(!evaluated.raw_valid || evaluated.pipeline_ok ||
         evaluated.reject_reason == ASG_REJECT_SL_RANGE)
         return;
      SScoreResult score;
      ComputeCandidateScore(profile, state.regime, evaluated, bonus_auto, score);
      evaluated.score = score;
      state.score = score;
      SStyleRules style_rules = CStylePresets::Get(m_style);
      bool tf_mismatch = (style_rules.default_tf != m_context.signal_tf);
      bool late = evaluated.candidate.chase;
      int opposite_signal = m_registry.HasActiveOpposite(m_context.symbol,
                                                         evaluated.candidate.direction,
                                                         m_last_bar_time,
                                                         PeriodSeconds(m_context.signal_tf),
                                                         2);
      int tags = CRiskTags::Build(profile, evaluated.candidate.direction, m_context.bias,
                                  m_context.atr_ratio, m_context.rollover_risk,
                                  m_context.bias_short_history, tf_mismatch, opposite_signal,
                                  late, false, evaluated.decision.news_risk);
      if(m_smc_enabled)
         tags = tags | ASG_TAG_EXPERIMENTAL;
      SSignal signal = BuildBaseSignal(profile, evaluated.strategy, evaluated.candidate,
                                       evaluated.plan, evaluated.cost, score, state.regime, tags,
                                       ASG_ORIGIN_SHADOW);
      EmitShadow(signal, evaluated.reject_reason, evaluated.reject_text);
     }

   void                    ComputeCandidateScore(const ENUM_ASG_PROFILE profile,
                                                 const ENUM_ASG_REGIME regime,
                                                 const SEvaluatedCandidate &evaluated,
                                                 const int bonus_auto, SScoreResult &score)
     {
      CScoreEngine::Compute(profile, m_style, evaluated.strategy, evaluated.candidate.direction,
                            m_context.bias, m_context.adx_bias, regime,
                            evaluated.candidate.body_ratio, evaluated.candidate.close_position,
                            evaluated.candidate.ema20_location_atr, m_context.atr_ratio,
                            m_context.session, evaluated.symbol_context.symbol_class,
                            evaluated.resolved.canonical, (int)evaluated.macro_modifier,
                            evaluated.smc_modifier, bonus_auto, score);
     }

   SSignal                 BuildBaseSignal(const ENUM_ASG_PROFILE profile,
                                           const ENUM_ASG_STRATEGY strategy,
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
      signal.strategy = strategy;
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

   void                    NotifyStrategyEmitted(const ENUM_ASG_STRATEGY strategy,
                                                 const ENUM_ASG_PROFILE profile,
                                                 const ENUM_ASG_DIRECTION direction)
     {
      if(strategy == ASG_STRATEGY_DONCHIAN)
         m_s2.OnSignalEmitted(profile, direction);
      else if(strategy == ASG_STRATEGY_SESSION_BREAK)
         m_s4.OnSignalEmitted(profile, direction);
     }

   bool                    FinalizeCandidate(const ENUM_ASG_PROFILE profile,
                                             SProfileEvaluation &state,
                                             const SProfileRules &rules, const SS1Rules &s1,
                                             SEvaluatedCandidate &evaluated,
                                             const int bonus_auto, const bool require_grade_a)
     {
      SScoreResult score;
      ComputeCandidateScore(profile, state.regime, evaluated, bonus_auto, score);
      evaluated.score = score;
      state.score = score;

      SStyleRules style_rules = CStylePresets::Get(m_style);
      bool tf_mismatch = (style_rules.default_tf != m_context.signal_tf);
      bool short_history = m_context.bias_short_history;
      bool late = evaluated.candidate.chase;
      int bars_window = 2;
      int opposite_signal = m_registry.HasActiveOpposite(m_context.symbol,
                                                         evaluated.candidate.direction,
                                                         m_last_bar_time,
                                                         PeriodSeconds(m_context.signal_tf),
                                                         bars_window);
      int tags = CRiskTags::Build(profile, evaluated.candidate.direction, m_context.bias,
                                  m_context.atr_ratio, m_context.rollover_risk, short_history,
                                  tf_mismatch, opposite_signal, late, false, evaluated.news_risk);
      if(m_smc_enabled)
         tags = tags | ASG_TAG_EXPERIMENTAL;

      ENUM_ASG_ORIGIN origin = (profile == m_active_profile) ? ASG_ORIGIN_LIVE :
                                                                 ASG_ORIGIN_PARALLEL;
      SSignal signal = BuildBaseSignal(profile, evaluated.strategy, evaluated.candidate,
                                       evaluated.plan, evaluated.cost, score, state.regime, tags,
                                       origin);

      int minimum = CStrategyPresets::MinScore(profile, m_style, state.regime);
      if(score.score < minimum || score.grade == ASG_GRADE_NONE)
        {
         string reason_text = (score.score < minimum) ?
                              StringFormat("Score %d below minimum %d", score.score, minimum) :
                              "Grade below the minimum";
         SetReject(state, ASG_REJECT_SCORE, reason_text);
         EmitShadow(signal, ASG_REJECT_SCORE, reason_text);
         return false;
        }
      if(require_grade_a && score.grade != ASG_GRADE_A)
        {
         string grade_text = "Grade A required for Auto Standard TRANSITION";
         SetReject(state, ASG_REJECT_SCORE, grade_text);
         EmitShadow(signal, ASG_REJECT_SCORE, grade_text);
         return false;
        }

      string symbol = m_context.symbol;
      int tf_seconds = PeriodSeconds(m_context.signal_tf);
      if(m_registry.HasDuplicate(symbol, profile, m_last_bar_time, evaluated.candidate.direction))
        {
         SetReject(state, ASG_REJECT_DUPLICATE, "Duplicate signal on the same bar");
         return false;
        }
      int per_pullback = s1.max_signal_per_pullback;
      if(rules.max_signals_per_pullback < per_pullback)
         per_pullback = rules.max_signals_per_pullback;
      if(m_registry.CountInPullback(symbol, profile, evaluated.candidate.pullback_token) >=
         per_pullback)
        {
         SetReject(state, ASG_REJECT_DUPLICATE, "Pullback signal limit reached");
         EmitShadow(signal, ASG_REJECT_DUPLICATE, "Pullback signal limit reached");
         return false;
        }
      if(rules.min_bars_between_same_direction > 0)
        {
         int bars_since = m_registry.BarsSinceSameDirection(symbol, profile,
                                                            evaluated.candidate.direction,
                                                            m_last_bar_time, tf_seconds);
         if(bars_since < rules.min_bars_between_same_direction)
           {
            SetReject(state, ASG_REJECT_DUPLICATE, "Same-direction cooldown is active");
            EmitShadow(signal, ASG_REJECT_DUPLICATE, "Same-direction cooldown is active");
            return false;
           }
        }

      int index = m_registry.Add(signal);
      if(index < 0)
        {
         SetReject(state, ASG_REJECT_DATA, "Signal registry is full");
         return false;
        }
      SSignal stored;
      if(m_registry.Get(index, stored))
         signal = stored;

      NotifyStrategyEmitted(evaluated.strategy, profile, evaluated.candidate.direction);

      state.has_signal = true;
      state.signal = signal;
      state.reject_reason = ASG_REJECT_NONE;
      state.reject_text = "";
      m_emitted_signals++;
      AddPending(signal);
      if(m_logger != NULL)
        {
         string direction_text = (signal.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL";
         string strategy_label = CStrategyPresets::StrategyName(signal.strategy);
         if(m_strategy_id == ASG_STRATEGY_AUTO)
            strategy_label = "AUTO/" + strategy_label;
         m_logger.Signal(StringFormat("%s #%s %s %s | score %d %s | entry %s SL %s TP1 %s TP2 %s",
                                      direction_text, m_registry.FormatId(signal.id),
                                      CProfilePresets::Name(profile), strategy_label, signal.score,
                                      CScoreEngine::GradeText(signal.grade),
                                      DoubleToString(signal.entry, m_context.digits),
                                      DoubleToString(signal.sl, m_context.digits),
                                      DoubleToString(signal.tp1, m_context.digits),
                                      DoubleToString(signal.tp2, m_context.digits)));
        }
      return true;
     }

   void                    EvaluateAutoProfile(const ENUM_ASG_PROFILE profile,
                                               SProfileEvaluation &state,
                                               const SProfileRules &rules, const SS1Rules &s1,
                                               const bool news_blocked, const bool news_risk)
     {
      bool s4_window = m_s4.IsWindowActive(m_context, profile);
      bool bypass_gate = AutoGateBypassActive();
      SAutoRoute route;
      CAutoRouter::Build(profile, state.regime, s4_window, m_style, m_context.symbol_class,
                         GetPointer(m_gate), route, bypass_gate);
      if(route.count == 0)
        {
         if(state.regime == ASG_REGIME_SHOCK)
           {
            SetReject(state, ASG_REJECT_REGIME, "Shock regime blocks new entries");
            return;
           }
         SetReject(state, ASG_REJECT_GATE, "AUTO: NO APPROVED STRATEGY");
         return;
        }

      SEvaluatedCandidate evaluated[ASG_AUTO_MAX_ROUTE];
      int evaluated_count = 0;
      bool primary_raw = false;
      for(int i = 0; i < route.count; i++)
        {
         if(route.entries[i].fallback)
            continue;
         EvaluateRawCandidate(profile, state.regime, route.entries[i].strategy, rules, s1,
                              news_blocked, news_risk, evaluated[evaluated_count]);
         if(evaluated[evaluated_count].raw_valid)
            primary_raw = true;
         evaluated_count++;
        }
      if(!primary_raw)
        {
         for(int i = 0; i < route.count; i++)
           {
            if(!route.entries[i].fallback)
               continue;
            EvaluateRawCandidate(profile, state.regime, route.entries[i].strategy, rules, s1,
                                 news_blocked, news_risk, evaluated[evaluated_count]);
            bool raw = evaluated[evaluated_count].raw_valid;
            evaluated_count++;
            if(raw)
               break;
           }
        }

      int valid_indices[ASG_AUTO_MAX_ROUTE];
      int valid_count = 0;
      int buy_count = 0;
      int sell_count = 0;
      for(int i = 0; i < evaluated_count; i++)
        {
         if(!evaluated[i].raw_valid || !evaluated[i].pipeline_ok)
            continue;
         valid_indices[valid_count++] = i;
         if(evaluated[i].candidate.direction == ASG_DIRECTION_BUY)
            buy_count++;
         else
            sell_count++;
        }

      if(valid_count == 0)
        {
         int reject_index = -1;
         for(int i = 0; i < evaluated_count; i++)
           {
            if(evaluated[i].raw_valid)
              {
               reject_index = i;
               break;
              }
           }
         if(reject_index < 0 && evaluated_count > 0)
            reject_index = 0;
         if(reject_index >= 0)
            SetReject(state, evaluated[reject_index].reject_reason,
                      evaluated[reject_index].reject_text);
         else
            SetReject(state, ASG_REJECT_STRUCTURE, "No Auto strategy produced a setup");
         for(int i = 0; i < evaluated_count; i++)
            EmitShadowCandidate(profile, state, evaluated[i], 0);
         return;
        }
      if(buy_count > 0 && sell_count > 0)
        {
         SetReject(state, ASG_REJECT_CONFLICT, "Auto strategies disagree on direction");
         return;
        }

      int best_index = -1;
      SScoreResult best_score;
      ZeroMemory(best_score);
      for(int i = 0; i < valid_count; i++)
        {
         int idx = valid_indices[i];
         SScoreResult score;
         ComputeCandidateScore(profile, state.regime, evaluated[idx], 0, score);
         evaluated[idx].score = score;
         if(best_index < 0 || score.score > best_score.score)
           {
            best_index = idx;
            best_score = score;
           }
        }
      int bonus_auto = (valid_count >= 2) ? ASG_AUTO_MERGE_BONUS : 0;
      FinalizeCandidate(profile, state, rules, s1, evaluated[best_index], bonus_auto,
                        route.require_grade_a);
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
      bool news_blocked = Cal().IsBlocked(profile, m_style, m_context.utc_time, news_risk);

      if(state.regime == ASG_REGIME_SHOCK)
        {
         SetReject(state, ASG_REJECT_REGIME, "SHOCK regime blocks new signals");
         return;
        }

      if(m_strategy_id == ASG_STRATEGY_AUTO)
        {
         EvaluateAutoProfile(profile, state, rules, s1, news_blocked, news_risk);
         return;
        }

      SEvaluatedCandidate evaluated;
      EvaluateRawCandidate(profile, state.regime, m_strategy_id, rules, s1, news_blocked, news_risk,
                           evaluated);
      if(!evaluated.raw_valid || !evaluated.pipeline_ok)
        {
         EmitShadowCandidate(profile, state, evaluated, 0);
         SetReject(state, evaluated.reject_reason, evaluated.reject_text);
         return;
        }
      FinalizeCandidate(profile, state, rules, s1, evaluated, 0, false);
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
     }

   bool                    Init(CMarketLayer *market, CLogger *logger, const SAsgConfig &config)
     {
      m_market = market;
      m_logger = logger;
      m_config = config;
      m_style = (market != NULL) ? market.Style() : config.default_style;
      m_active_profile = (market != NULL) ? market.Profile() : config.default_profile;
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
      string gate_file = (StringLen(config.auto_gate_file) > 0) ? config.auto_gate_file :
                                                                  ASG_AUTO_GATE_FILE_DEFAULT;
      m_gate.Init(m_logger);
      m_gate.Load(gate_file, m_logger);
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

   bool                    AutoGateBypassActive(void) const
     {
      return (m_config.auto_allow_unapproved_tester && MQLInfoInteger(MQL_TESTER) != 0);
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
      if(m_strategy_id == ASG_STRATEGY_AUTO)
         m_gate.RefreshIfChanged();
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
         m_market.GetResolved(resolved);
         m_market.GetContext(symbol_context);
         int offset_seconds = (int)((long)TimeTradeServer() - (long)TimeGMT());
         m_news_available = Cal().Refresh(resolved.canonical, symbol_context.symbol_class,
                                               m_context.utc_time, offset_seconds, false);
        }
      m_last_bar_time = bar_time;
      m_evaluated_bars++;
      if(m_strategy_id == ASG_STRATEGY_AUTO)
         m_gate.RefreshIfChanged();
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
         string auto_prefix = "";
         if(m_strategy_id == ASG_STRATEGY_AUTO)
            auto_prefix = "AUTO/" + CStrategyPresets::StrategyName(state.signal.strategy) + " | ";
         return StringFormat("%s%s #%s | score %d %s | %s", auto_prefix, direction,
                             m_registry.FormatId(state.signal.id), state.signal.score,
                             CScoreEngine::GradeText(state.signal.grade),
                             CStrategyPresets::RegimeName(state.regime));
        }
      if(StringLen(state.reject_text) > 0)
        {
         if(m_strategy_id == ASG_STRATEGY_AUTO && state.reject_reason == ASG_REJECT_GATE)
            return state.reject_text;
         return "WAIT - " + state.reject_text;
        }
      return "WAIT";
     }
  };

#endif // ASG_SIGNAL_ENGINE_MQH
