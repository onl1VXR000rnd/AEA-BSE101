//+------------------------------------------------------------------+
//| StrategyPresets.mqh                                               |
//| Numeric rules for S1 Trend Pullback and shared score weights      |
//+------------------------------------------------------------------+
#ifndef ASG_STRATEGY_PRESETS_MQH
#define ASG_STRATEGY_PRESETS_MQH

#include "../Core/Types.mqh"
#include "ProfilePresets.mqh"
#include "StylePresets.mqh"

struct SS1Rules
  {
   double            adx_min;
   int               adx_lookback;
   int               pullback_lookback;
   int               full_close_bars;
   double            zone_atr;
   double            invalidation_atr;
   double            sl_buffer_atr;
   int               strict_in_trend;
   int               strict_in_other;
   int               early_in_trend;
   int               early_in_other;
   int               max_signal_per_pullback;
   int               max_bars_from_pullback;
   double            max_chase_atr;
  };

struct SS2Rules
  {
   int               channel_bars;
   double            atr_min;
   double            body_min;
   double            chase_max;
  };

struct SS3Rules
  {
   double            adx_sig;
   double            adx_bias;
   double            widen_max;
   double            rsi_max;
   bool              wick_mode;
  };

struct SS4Rules
  {
   int               window_end_london_hour;
   int               ustec_window_end_hour;
   double            buffer_atr;
   double            range_min_ratio;
   double            range_max_ratio;
   double            ustec_min_ratio;
   double            ustec_max_ratio;
   int               max_day;
  };

struct SS5Rules
  {
   double            near_atr;
   bool              loose_mode;
  };

struct SScoreWeights
  {
   int               bias;
   int               regime;
   int               trigger;
   int               location;
   int               volatility;
   int               session;
   int               max_modifier;
   int               grade_a;
   int               grade_b;
   int               grade_c;
  };

class CStrategyPresets
  {
public:
   static SS1Rules S1(const ENUM_ASG_PROFILE profile)
     {
      SS1Rules rules;
      rules.adx_min               = 20.0;
      rules.adx_lookback          = 10;
      rules.pullback_lookback     = 5;
      rules.full_close_bars       = 3;
      rules.zone_atr              = 0.0;
      rules.invalidation_atr      = 0.25;
      rules.sl_buffer_atr         = 0.20;
      rules.strict_in_trend       = 1;
      rules.strict_in_other       = 1;
      rules.early_in_trend        = 0;
      rules.early_in_other        = 0;
      rules.max_signal_per_pullback = 1;
      rules.max_bars_from_pullback = 5;
      rules.max_chase_atr         = 0.50;

      if(profile == ASG_PROFILE_ADAPTIVE)
        {
         rules.adx_min              = 18.0;
         rules.zone_atr             = 0.10;
         rules.strict_in_trend      = 0;
         rules.strict_in_other      = 1;
         rules.early_in_trend       = 1;
         rules.early_in_other       = 0;
         rules.max_signal_per_pullback = 2;
         rules.max_bars_from_pullback = 6;
         rules.max_chase_atr        = 0.60;
        }
      else if(profile == ASG_PROFILE_AGGRESSIVE)
        {
         rules.adx_min              = 15.0;
         rules.zone_atr             = 0.25;
         rules.strict_in_trend      = 0;
         rules.strict_in_other      = 0;
         rules.early_in_trend       = 1;
         rules.early_in_other       = 1;
         rules.max_signal_per_pullback = 3;
         rules.max_bars_from_pullback = 7;
         rules.max_chase_atr        = 0.80;
        }
      return rules;
     }

   static bool UseStrictTrigger(const ENUM_ASG_PROFILE profile, const ENUM_ASG_REGIME regime)
     {
      SS1Rules rules = S1(profile);
      if(regime == ASG_REGIME_TREND)
         return rules.strict_in_trend != 0;
      return rules.strict_in_other != 0;
     }

   static bool UseEarlyTrigger(const ENUM_ASG_PROFILE profile, const ENUM_ASG_REGIME regime)
     {
      SS1Rules rules = S1(profile);
      if(regime == ASG_REGIME_TREND)
         return rules.early_in_trend != 0;
      return rules.early_in_other != 0;
     }

   static int MinScore(const ENUM_ASG_PROFILE profile, const ENUM_ASG_STYLE style,
                       const ENUM_ASG_REGIME regime)
     {
      SProfileRules rules = CProfilePresets::Get(profile);
      int regime_index = (int)regime;
      if(regime_index < 0 || regime_index >= ASG_REGIME_COUNT)
         return rules.min_score;
      int minimum = rules.min_score_by_regime[regime_index];
      if(style == ASG_STYLE_SCALPING && rules.min_score_scalping > minimum)
         minimum = rules.min_score_scalping;
      return minimum;
     }

   static int GradeBScore(const ENUM_ASG_PROFILE profile, const ENUM_ASG_STYLE style,
                          const ENUM_ASG_REGIME regime)
     {
      SScoreWeights weights = Weights();
      int threshold = weights.grade_b;
      if(profile == ASG_PROFILE_STANDARD && style == ASG_STYLE_SCALPING)
         threshold = 65;
      if(profile == ASG_PROFILE_ADAPTIVE && regime == ASG_REGIME_TRANSITION)
         threshold = 65;
      return threshold;
     }

   static SScoreWeights Weights(void)
     {
      SScoreWeights weights;
      weights.bias         = 25;
      weights.regime       = 20;
      weights.trigger      = 20;
      weights.location     = 15;
      weights.volatility   = 10;
      weights.session      = 10;
      weights.max_modifier = 15;
      weights.grade_a      = 75;
      weights.grade_b      = 60;
      weights.grade_c      = 45;
      return weights;
     }

   static string S1Name(void) { return "Trend Pullback"; }
   static string S2Name(void) { return "Donchian Breakout"; }
   static string S3Name(void) { return "Mean Reversion"; }
   static string S4Name(void) { return "Session Breakout"; }
   static string S5Name(void) { return "Price Action S/R"; }

   static string StrategyName(const ENUM_ASG_STRATEGY strategy)
     {
      if(strategy == ASG_STRATEGY_AUTO)
         return "Auto";
      if(strategy == ASG_STRATEGY_DONCHIAN)
         return S2Name();
      if(strategy == ASG_STRATEGY_MEAN_REVERSION)
         return S3Name();
      if(strategy == ASG_STRATEGY_SESSION_BREAK)
         return S4Name();
      if(strategy == ASG_STRATEGY_PRICE_ACTION)
         return S5Name();
      return S1Name();
     }

   static SS2Rules S2(const ENUM_ASG_PROFILE profile)
     {
      SS2Rules rules;
      rules.channel_bars = 20;
      rules.atr_min = 1.0;
      rules.body_min = 0.50;
      rules.chase_max = 1.0;
      if(profile == ASG_PROFILE_ADAPTIVE)
        {
         rules.atr_min = 0.9;
         rules.body_min = 0.40;
         rules.chase_max = 1.25;
        }
      else if(profile == ASG_PROFILE_AGGRESSIVE)
        {
         rules.channel_bars = 10;
         rules.atr_min = 0.0;
         rules.body_min = 0.30;
         rules.chase_max = 1.5;
        }
      return rules;
     }

   static SS3Rules S3(const ENUM_ASG_PROFILE profile)
     {
      SS3Rules rules;
      rules.adx_sig = 20.0;
      rules.adx_bias = 25.0;
      rules.widen_max = 1.2;
      rules.rsi_max = 30.0;
      rules.wick_mode = false;
      if(profile == ASG_PROFILE_ADAPTIVE)
        {
         rules.adx_sig = 23.0;
         rules.adx_bias = 28.0;
         rules.widen_max = 1.3;
         rules.rsi_max = 33.0;
        }
      else if(profile == ASG_PROFILE_AGGRESSIVE)
        {
         rules.adx_sig = 25.0;
         rules.adx_bias = 30.0;
         rules.widen_max = 1.5;
         rules.rsi_max = 35.0;
         rules.wick_mode = true;
        }
      return rules;
     }

   static SS4Rules S4(const ENUM_ASG_PROFILE profile)
     {
      SS4Rules rules;
      rules.window_end_london_hour = 11;
      rules.ustec_window_end_hour = 12;
      rules.buffer_atr = 0.10;
      rules.range_min_ratio = 0.15;
      rules.range_max_ratio = 0.60;
      rules.ustec_min_ratio = 0.05;
      rules.ustec_max_ratio = 0.40;
      rules.max_day = 1;
      if(profile == ASG_PROFILE_ADAPTIVE)
        {
         rules.window_end_london_hour = 12;
         rules.ustec_window_end_hour = 12;
         rules.buffer_atr = 0.05;
         rules.range_min_ratio = 0.12;
         rules.range_max_ratio = 0.70;
         rules.ustec_min_ratio = 0.04;
         rules.ustec_max_ratio = 0.50;
        }
      else if(profile == ASG_PROFILE_AGGRESSIVE)
        {
         rules.window_end_london_hour = 13;
         rules.ustec_window_end_hour = 13;
         rules.buffer_atr = 0.0;
         rules.range_min_ratio = 0.10;
         rules.range_max_ratio = 0.80;
         rules.ustec_min_ratio = 0.03;
         rules.ustec_max_ratio = 0.60;
         rules.max_day = 2;
        }
      return rules;
     }

   static SS5Rules S5(const ENUM_ASG_PROFILE profile)
     {
      SS5Rules rules;
      rules.near_atr = 0.25;
      rules.loose_mode = false;
      if(profile == ASG_PROFILE_ADAPTIVE)
         rules.near_atr = 0.35;
      else if(profile == ASG_PROFILE_AGGRESSIVE)
        {
         rules.near_atr = 0.50;
         rules.loose_mode = true;
        }
      return rules;
     }

   static string RegimeName(const ENUM_ASG_REGIME regime)
     {
      if(regime == ASG_REGIME_TREND)
         return "TREND";
      if(regime == ASG_REGIME_EXPANSION)
         return "EXPANSION";
      if(regime == ASG_REGIME_RANGE)
         return "RANGE";
      if(regime == ASG_REGIME_TRANSITION)
         return "TRANSITION";
      return "SHOCK";
     }
  };

#endif // ASG_STRATEGY_PRESETS_MQH
