//+------------------------------------------------------------------+
//| TradePlan.mqh                                                     |
//| Entry, stop-loss and target construction from the style rules     |
//+------------------------------------------------------------------+
#ifndef ASG_TRADE_PLAN_MQH
#define ASG_TRADE_PLAN_MQH

#include "../Core/Types.mqh"
#include "../Config/StylePresets.mqh"

class CTradePlan
  {
private:
   static double     NormalizePrice(const double price, const int digits)
     {
      if(digits <= 0)
         return price;
      return NormalizeDouble(price, digits);
     }

public:
   static bool       Build(const ENUM_ASG_DIRECTION direction, const double entry,
                           const double anchor, const double spread_price, const double atr,
                           const ENUM_ASG_STYLE style, const double sl_buffer_atr,
                           const int digits, STradePlan &plan)
     {
      plan.valid = false;
      plan.direction = direction;
      plan.entry = entry;
      plan.sl = 0.0;
      plan.tp1 = 0.0;
      plan.tp2 = 0.0;
      plan.risk_distance = 0.0;
      plan.reward_tp1_r = 0.0;
      plan.reward_tp2_r = 0.0;
      plan.reason = "";

      if(direction == ASG_DIRECTION_NONE || entry <= 0.0 || atr <= 0.0)
        {
         plan.reason = "Invalid plan inputs";
         return false;
        }

      SStyleRules rules = CStylePresets::Get(style);
      double buffer = atr * sl_buffer_atr;
      double spread_correction = (direction == ASG_DIRECTION_SELL) ? spread_price : 0.0;

      if(direction == ASG_DIRECTION_BUY)
        {
         plan.sl = anchor - buffer;
         if(plan.sl >= entry)
           {
            plan.reason = "Stop-loss is above entry";
            return false;
           }
         plan.risk_distance = entry - plan.sl;
        }
      else
        {
         plan.sl = anchor + buffer + spread_correction;
         if(plan.sl <= entry)
           {
            plan.reason = "Stop-loss is below entry";
            return false;
           }
         plan.risk_distance = plan.sl - entry;
        }

      double min_distance = atr * rules.sl_min_atr;
      double max_distance = atr * rules.sl_max_atr;
      if(plan.risk_distance < min_distance)
        {
         double adjustment = min_distance - plan.risk_distance;
         if(direction == ASG_DIRECTION_BUY)
            plan.sl -= adjustment;
         else
            plan.sl += adjustment;
         plan.risk_distance = MathAbs(entry - plan.sl);
        }
      if(plan.risk_distance > max_distance)
        {
         plan.reason = "Stop-loss is wider than the style limit";
         return false;
        }
      if(plan.risk_distance <= 0.0)
        {
         plan.reason = "Stop-loss distance is zero";
         return false;
        }

      double reward_tp1 = plan.risk_distance * rules.tp1_r;
      double reward_tp2 = plan.risk_distance * rules.tp2_r;
      if(direction == ASG_DIRECTION_BUY)
        {
         plan.tp1 = entry + reward_tp1;
         plan.tp2 = entry + reward_tp2;
        }
      else
        {
         plan.tp1 = entry - reward_tp1;
         plan.tp2 = entry - reward_tp2;
        }

      plan.entry = NormalizePrice(plan.entry, digits);
      plan.sl = NormalizePrice(plan.sl, digits);
      plan.tp1 = NormalizePrice(plan.tp1, digits);
      plan.tp2 = NormalizePrice(plan.tp2, digits);
      plan.reward_tp1_r = rules.tp1_r;
      plan.reward_tp2_r = rules.tp2_r;
      plan.valid = true;
      plan.reason = "";
      return true;
     }

   static bool       BuildCustom(const ENUM_ASG_DIRECTION direction, const double entry,
                                 const double sl_input, const double tp1_input, const double tp2_input,
                                 const double spread_price, const double atr,
                                 const ENUM_ASG_STYLE style, const int digits,
                                 const bool rescale_tps, STradePlan &plan)
     {
      plan.valid = false;
      plan.direction = direction;
      plan.entry = entry;
      plan.sl = 0.0;
      plan.tp1 = 0.0;
      plan.tp2 = 0.0;
      plan.risk_distance = 0.0;
      plan.reward_tp1_r = 0.0;
      plan.reward_tp2_r = 0.0;
      plan.reason = "";

      if(direction == ASG_DIRECTION_NONE || entry <= 0.0 || atr <= 0.0)
        {
         plan.reason = "Invalid plan inputs";
         return false;
        }
      SStyleRules rules = CStylePresets::Get(style);
      double spread_correction = (direction == ASG_DIRECTION_SELL) ? spread_price : 0.0;

      if(direction == ASG_DIRECTION_BUY)
        {
         plan.sl = sl_input;
         if(plan.sl >= entry)
           {
            plan.reason = "Stop-loss is above entry";
            return false;
           }
         plan.risk_distance = entry - plan.sl;
        }
      else
        {
         plan.sl = sl_input + spread_correction;
         if(plan.sl <= entry)
           {
            plan.reason = "Stop-loss is below entry";
            return false;
           }
         plan.risk_distance = plan.sl - entry;
        }

      double min_distance = atr * rules.sl_min_atr;
      double max_distance = atr * rules.sl_max_atr;
      bool clamped = false;
      if(plan.risk_distance < min_distance)
        {
         double adjustment = min_distance - plan.risk_distance;
         if(direction == ASG_DIRECTION_BUY)
            plan.sl -= adjustment;
         else
            plan.sl += adjustment;
         plan.risk_distance = MathAbs(entry - plan.sl);
         clamped = true;
        }
      if(plan.risk_distance > max_distance)
        {
         plan.reason = "Stop-loss is wider than the style limit";
         return false;
        }
      if(plan.risk_distance <= 0.0)
        {
         plan.reason = "Stop-loss distance is zero";
         return false;
        }

      double tp1_distance = (direction == ASG_DIRECTION_BUY) ? tp1_input - entry : entry - tp1_input;
      double tp2_distance = (direction == ASG_DIRECTION_BUY) ? tp2_input - entry : entry - tp2_input;
      if(tp1_distance <= 0.0 || tp2_distance <= 0.0)
        {
         plan.reason = "Take-profit is on the wrong side of entry";
         return false;
        }
      if(rescale_tps && clamped)
        {
         tp1_distance = plan.risk_distance * rules.tp1_r;
         tp2_distance = plan.risk_distance * rules.tp2_r;
        }
      plan.tp1 = (direction == ASG_DIRECTION_BUY) ? entry + tp1_distance : entry - tp1_distance;
      plan.tp2 = (direction == ASG_DIRECTION_BUY) ? entry + tp2_distance : entry - tp2_distance;
      plan.entry = NormalizePrice(plan.entry, digits);
      plan.sl = NormalizePrice(plan.sl, digits);
      plan.tp1 = NormalizePrice(plan.tp1, digits);
      plan.tp2 = NormalizePrice(plan.tp2, digits);
      plan.reward_tp1_r = tp1_distance / plan.risk_distance;
      plan.reward_tp2_r = tp2_distance / plan.risk_distance;
      plan.valid = true;
      plan.reason = "";
      return true;
     }

   static double     RMultiple(const ENUM_ASG_DIRECTION direction, const double entry,
                               const double sl, const double price)
     {
      double risk = (direction == ASG_DIRECTION_BUY) ? entry - sl : sl - entry;
      if(risk <= 0.0)
         return 0.0;
      double move = (direction == ASG_DIRECTION_BUY) ? price - entry : entry - price;
      return move / risk;
     }
  };

#endif // ASG_TRADE_PLAN_MQH
