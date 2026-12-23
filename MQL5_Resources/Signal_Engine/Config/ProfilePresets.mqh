//+------------------------------------------------------------------+
//| ProfilePresets.mqh                                                |
//| Numeric entry and cost-gate rules for each HUD profile            |
//+------------------------------------------------------------------+
#ifndef ASG_PROFILE_PRESETS_MQH
#define ASG_PROFILE_PRESETS_MQH

#include "../Core/Types.mqh"

class CProfilePresets
  {
public:
   static SProfileRules Get(const ENUM_ASG_PROFILE profile)
     {
      SProfileRules rules;
      rules.name                           = "STANDARD";
      rules.min_score                      = 60;
      rules.min_score_scalping             = 65;
      rules.max_signals_per_pullback       = 1;
      rules.min_bars_between_same_direction = 0;
      rules.allow_bias_uncertain           = false;
      rules.allow_counter_trend            = false;
      rules.atr_min_ratio                  = 0.6;
      rules.atr_max_ratio                  = 2.5;
      rules.high_vol_ratio                 = 0.0;
      rules.shock_ratio                    = 2.5;
      rules.news_guard_before_min          = 30;
      rules.news_guard_after_min           = 60;
      rules.news_risk_before_min           = 30;
      rules.news_risk_after_min            = 60;
      rules.min_score_by_regime[ASG_REGIME_TREND]      = 60;
      rules.min_score_by_regime[ASG_REGIME_EXPANSION]  = 60;
      rules.min_score_by_regime[ASG_REGIME_RANGE]      = 60;
      rules.min_score_by_regime[ASG_REGIME_TRANSITION] = 70;
      rules.min_score_by_regime[ASG_REGIME_SHOCK]      = 1000;
      rules.max_cost_r[ASG_STYLE_SCALPING] = 0.15;
      rules.max_cost_r[ASG_STYLE_DAY]      = 0.10;
      rules.max_cost_r[ASG_STYLE_SWING]    = 0.05;
      rules.max_cost_r[ASG_STYLE_POSITION] = 0.03;

      if(profile == ASG_PROFILE_ADAPTIVE)
        {
         rules.name                           = "ADAPTIVE";
         rules.min_score                      = 55;
         rules.min_score_scalping             = 55;
         rules.max_signals_per_pullback       = 2;
         rules.min_bars_between_same_direction = 3;
         rules.allow_bias_uncertain           = true;
         rules.allow_counter_trend            = false;
         rules.atr_min_ratio                  = 0.5;
         rules.atr_max_ratio                  = 3.0;
         rules.high_vol_ratio                 = 2.5;
         rules.shock_ratio                    = 3.0;
         rules.news_guard_before_min          = 15;
         rules.news_guard_after_min           = 30;
         rules.news_risk_before_min           = 30;
         rules.news_risk_after_min            = 60;
         rules.min_score_by_regime[ASG_REGIME_TREND]      = 50;
         rules.min_score_by_regime[ASG_REGIME_EXPANSION]  = 55;
         rules.min_score_by_regime[ASG_REGIME_RANGE]      = 55;
         rules.min_score_by_regime[ASG_REGIME_TRANSITION] = 65;
         rules.min_score_by_regime[ASG_REGIME_SHOCK]      = 1000;
         rules.max_cost_r[ASG_STYLE_SCALPING] = 0.20;
         rules.max_cost_r[ASG_STYLE_DAY]      = 0.15;
         rules.max_cost_r[ASG_STYLE_SWING]    = 0.08;
         rules.max_cost_r[ASG_STYLE_POSITION] = 0.05;
        }
      else if(profile == ASG_PROFILE_AGGRESSIVE)
        {
         rules.name                           = "AGGRESSIVE";
         rules.min_score                      = 45;
         rules.min_score_scalping             = 45;
         rules.max_signals_per_pullback       = 3;
         rules.min_bars_between_same_direction = 3;
         rules.allow_bias_uncertain           = true;
         rules.allow_counter_trend            = true;
         rules.atr_min_ratio                  = 0.4;
         rules.atr_max_ratio                  = 4.0;
         rules.high_vol_ratio                 = 2.5;
         rules.shock_ratio                    = 4.0;
         rules.news_guard_before_min          = 10;
         rules.news_guard_after_min           = 15;
         rules.news_risk_before_min           = 30;
         rules.news_risk_after_min            = 60;
         rules.min_score_by_regime[ASG_REGIME_TREND]      = 45;
         rules.min_score_by_regime[ASG_REGIME_EXPANSION]  = 45;
         rules.min_score_by_regime[ASG_REGIME_RANGE]      = 45;
         rules.min_score_by_regime[ASG_REGIME_TRANSITION] = 45;
         rules.min_score_by_regime[ASG_REGIME_SHOCK]      = 45;
         rules.max_cost_r[ASG_STYLE_SCALPING] = 0.30;
         rules.max_cost_r[ASG_STYLE_DAY]      = 0.20;
         rules.max_cost_r[ASG_STYLE_SWING]    = 0.10;
         rules.max_cost_r[ASG_STYLE_POSITION] = 0.06;
        }

      return rules;
     }

   static string Name(const ENUM_ASG_PROFILE profile)
     {
      if(profile == ASG_PROFILE_ADAPTIVE)
         return "ADAPTIVE";
      if(profile == ASG_PROFILE_AGGRESSIVE)
         return "AGGRESSIVE";
      return "STANDARD";
     }

   static string FullName(const ENUM_ASG_PROFILE profile)
     {
      if(profile == ASG_PROFILE_ADAPTIVE)
         return "Medium Profile (Adaptive)";
      if(profile == ASG_PROFILE_AGGRESSIVE)
         return "Aggressive Profile (Non Conservative Trading)";
      return "Standard Profile (Default)";
     }

   static ENUM_ASG_PROFILE FromIndex(const int index)
     {
      if(index == 1)
         return ASG_PROFILE_ADAPTIVE;
      if(index == 2)
         return ASG_PROFILE_AGGRESSIVE;
      return ASG_PROFILE_STANDARD;
     }

   static int ToIndex(const ENUM_ASG_PROFILE profile)
     {
      if(profile == ASG_PROFILE_ADAPTIVE)
         return 1;
      if(profile == ASG_PROFILE_AGGRESSIVE)
         return 2;
      return 0;
     }
  };

#endif // ASG_PROFILE_PRESETS_MQH
