//+------------------------------------------------------------------+
//| ScoreEngine.mqh                                                   |
//| Deterministic 0-100 signal score with explicit component split    |
//+------------------------------------------------------------------+
#ifndef ASG_SCORE_ENGINE_MQH
#define ASG_SCORE_ENGINE_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "../Config/StrategyPresets.mqh"
#include "../Strategy/RegimeDetector.mqh"
#include "SignalContext.mqh"

struct SScoreResult
  {
   int               bias_points;
   int               regime_points;
   int               trigger_points;
   int               location_points;
   int               volatility_points;
   int               session_points;
   int               score_base;
   int               mod_macro;
   int               mod_smc;
   int               bonus_auto;
   int               score;
   ENUM_ASG_GRADE    grade;
  };

class CScoreEngine
  {
private:
   static int        SessionPoints(const ENUM_ASG_SESSION session,
                                   const ENUM_ASG_SYMBOL_CLASS symbol_class,
                                   const string canonical)
     {
      int group = 0;
      if(symbol_class == ASG_CLASS_INDEX)
         group = 2;
      else
        {
         string upper = canonical;
         StringToUpper(upper);
         int length = StringLen(upper);
         if(length >= 3)
           {
            string quote = StringSubstr(upper, length - 3);
            if(quote == "JPY" || quote == "AUD" || quote == "NZD")
               group = 1;
           }
        }
      if(session == ASG_SESSION_ROLLOVER)
         return 0;
      if(session == ASG_SESSION_OVERLAP)
         return 10;
      if(session == ASG_SESSION_LONDON)
         return (group == 2) ? 4 : 7;
      if(session == ASG_SESSION_NEW_YORK)
         return (group == 2) ? 10 : 7;
      if(session == ASG_SESSION_ASIA)
        {
         if(group == 1)
            return 7;
         if(group == 2)
            return 0;
         return 4;
        }
      return 0;
     }

   static int        BiasPoints(const ENUM_ASG_STRATEGY strategy, const ENUM_ASG_DIRECTION direction,
                                const ENUM_ASG_BIAS bias, const double adx_bias)
     {
      if(strategy == ASG_STRATEGY_MEAN_REVERSION)
         return (adx_bias < 20.0) ? 25 : 10;
      if(bias == ASG_BIAS_UNCERTAIN)
         return 10;
      bool aligned = (direction == ASG_DIRECTION_BUY && bias == ASG_BIAS_BULLISH) ||
                     (direction == ASG_DIRECTION_SELL && bias == ASG_BIAS_BEARISH);
      return aligned ? 25 : 0;
     }

public:
   static void       Compute(const ENUM_ASG_PROFILE profile, const ENUM_ASG_STYLE style,
                             const ENUM_ASG_STRATEGY strategy,
                             const ENUM_ASG_DIRECTION direction, const ENUM_ASG_BIAS bias,
                             const double adx_bias, const ENUM_ASG_REGIME regime,
                             const double body_ratio, const double close_position,
                             const double ema20_location_atr, const double atr_ratio,
                             const ENUM_ASG_SESSION session, const ENUM_ASG_SYMBOL_CLASS symbol_class,
                             const string canonical, const int mod_macro, const int mod_smc,
                             const int bonus_auto, SScoreResult &result)
     {
      SScoreWeights weights = CStrategyPresets::Weights();
      result.bias_points = BiasPoints(strategy, direction, bias, adx_bias);
      result.regime_points = CRegimeDetector::RegimeFitScore(strategy, regime);

      double body = MathMax(0.0, MathMin(1.0, body_ratio));
      double position = MathMax(0.0, MathMin(1.0, close_position));
      if(direction == ASG_DIRECTION_SELL)
         position = 1.0 - position;
      result.trigger_points = (int)MathRound(body * 10.0 + MathMax(0.0, position) * 10.0);

      if(ema20_location_atr <= 0.25)
         result.location_points = 15;
      else if(ema20_location_atr <= 0.50)
         result.location_points = 8;
      else
         result.location_points = 0;

      result.volatility_points = (atr_ratio >= 0.8 && atr_ratio <= 1.8) ? 10 : 5;
      result.session_points = SessionPoints(session, symbol_class, canonical);

      result.score_base = result.bias_points + result.regime_points + result.trigger_points +
                          result.location_points + result.volatility_points +
                          result.session_points;

      int single_cap = 10;
      int max_modifier = weights.max_modifier;
      result.mod_macro = MathMax(-single_cap, MathMin(single_cap, mod_macro));
      result.mod_smc = MathMax(-single_cap, MathMin(single_cap, mod_smc));
      result.bonus_auto = MathMax(0, MathMin(5, bonus_auto));

      int combined_modifier = result.mod_macro + result.mod_smc;
      int combined_cap = max_modifier;
      if(combined_modifier > combined_cap)
         combined_modifier = combined_cap;
      else if(combined_modifier < -combined_cap)
         combined_modifier = -combined_cap;
      int total = result.score_base + combined_modifier + result.bonus_auto;
      result.score = MathMax(0, MathMin(100, total));

      int grade_b = CStrategyPresets::GradeBScore(profile, style, regime);
      if(result.score >= weights.grade_a)
         result.grade = ASG_GRADE_A;
      else if(result.score >= grade_b)
         result.grade = ASG_GRADE_B;
      else if(result.score >= weights.grade_c)
         result.grade = ASG_GRADE_C;
      else
         result.grade = ASG_GRADE_NONE;
     }

   static string     GradeText(const ENUM_ASG_GRADE grade)
     {
      if(grade == ASG_GRADE_A)
         return "A";
      if(grade == ASG_GRADE_B)
         return "B";
      if(grade == ASG_GRADE_C)
         return "C";
      return "-";
     }
  };

#endif // ASG_SCORE_ENGINE_MQH
