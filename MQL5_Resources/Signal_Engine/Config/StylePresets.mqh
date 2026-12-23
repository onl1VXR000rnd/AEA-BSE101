//+------------------------------------------------------------------+
//| StylePresets.mqh                                                  |
//| Timeframe, risk and holding rules for each trading style          |
//+------------------------------------------------------------------+
#ifndef ASG_STYLE_PRESETS_MQH
#define ASG_STYLE_PRESETS_MQH

#include "../Core/Types.mqh"

class CStylePresets
  {
public:
   static SStyleRules Get(const ENUM_ASG_STYLE style)
     {
      SStyleRules rules;
      rules.name                  = "Day Trading";
      rules.default_tf            = PERIOD_M15;
      rules.bias_tf               = PERIOD_H4;
      rules.sl_min_atr            = 1.0;
      rules.sl_max_atr            = 2.0;
      rules.tp1_r                 = 1.0;
      rules.tp2_r                 = 2.0;
      rules.time_stop_bars        = 32;
      rules.news_holds_signals    = true;
      rules.macro_weight          = 0.30;
      rules.default_risk_percent  = 1.0;

      if(style == ASG_STYLE_SCALPING)
        {
         rules.name                 = "Scalping";
         rules.default_tf           = PERIOD_M5;
         rules.bias_tf              = PERIOD_H1;
         rules.sl_min_atr           = 1.0;
         rules.sl_max_atr           = 1.5;
         rules.tp1_r                = 1.0;
         rules.tp2_r                = 1.5;
         rules.time_stop_bars       = 24;
         rules.news_holds_signals   = true;
         rules.macro_weight         = 0.0;
         rules.default_risk_percent = 0.5;
        }
      else if(style == ASG_STYLE_SWING)
        {
         rules.name                 = "Swing";
         rules.default_tf           = PERIOD_H4;
         rules.bias_tf              = PERIOD_D1;
         rules.sl_min_atr           = 1.5;
         rules.sl_max_atr           = 2.5;
         rules.tp1_r                = 1.5;
         rules.tp2_r                = 3.0;
         rules.time_stop_bars       = 60;
         rules.news_holds_signals   = false;
         rules.macro_weight         = 0.70;
         rules.default_risk_percent = 1.0;
        }
      else if(style == ASG_STYLE_POSITION)
        {
         rules.name                 = "Position";
         rules.default_tf           = PERIOD_D1;
         rules.bias_tf              = PERIOD_W1;
         rules.sl_min_atr           = 2.0;
         rules.sl_max_atr           = 3.5;
         rules.tp1_r                = 2.0;
         rules.tp2_r                = 4.0;
         rules.time_stop_bars       = 40;
         rules.news_holds_signals   = false;
         rules.macro_weight         = 1.0;
         rules.default_risk_percent = 1.0;
        }

      return rules;
     }

   static string Name(const ENUM_ASG_STYLE style)
     {
      if(style == ASG_STYLE_SCALPING)
         return "Scalping";
      if(style == ASG_STYLE_SWING)
         return "Swing";
      if(style == ASG_STYLE_POSITION)
         return "Position";
      return "Day Trading";
     }

   static string ShortName(const ENUM_ASG_STYLE style)
     {
      if(style == ASG_STYLE_SCALPING)
         return "SCALP";
      if(style == ASG_STYLE_SWING)
         return "SWING";
      if(style == ASG_STYLE_POSITION)
         return "POSITION";
      return "DAY";
     }

   static ENUM_ASG_STYLE FromIndex(const int index)
     {
      if(index == 0)
         return ASG_STYLE_SCALPING;
      if(index == 2)
         return ASG_STYLE_SWING;
      if(index == 3)
         return ASG_STYLE_POSITION;
      return ASG_STYLE_DAY;
     }

   static int ToIndex(const ENUM_ASG_STYLE style)
     {
      if(style == ASG_STYLE_SCALPING)
         return 0;
      if(style == ASG_STYLE_SWING)
         return 2;
      if(style == ASG_STYLE_POSITION)
         return 3;
      return 1;
     }

   static bool SupportsTimeframe(const ENUM_ASG_STYLE style, const ENUM_TIMEFRAMES tf)
     {
      if(style == ASG_STYLE_SCALPING)
         return (tf >= PERIOD_M1 && tf <= PERIOD_M5);
      if(style == ASG_STYLE_DAY)
        {
         return (tf == PERIOD_M6 || tf == PERIOD_M10 || tf == PERIOD_M12 ||
                 tf == PERIOD_M15 || tf == PERIOD_M20 || tf == PERIOD_M30 ||
                 tf == PERIOD_H1);
        }
      if(style == ASG_STYLE_SWING)
        {
         return (tf == PERIOD_H2 || tf == PERIOD_H3 || tf == PERIOD_H4 ||
                 tf == PERIOD_H6 || tf == PERIOD_H8 || tf == PERIOD_H12);
        }
      return (tf == PERIOD_D1 || tf == PERIOD_W1 || tf == PERIOD_MN1);
     }

   static ENUM_ASG_STYLE ForTimeframe(const ENUM_TIMEFRAMES tf)
     {
      if(tf <= PERIOD_M5)
         return ASG_STYLE_SCALPING;
      if(tf == PERIOD_M6 || tf == PERIOD_M10 || tf == PERIOD_M12 ||
         tf == PERIOD_M15 || tf == PERIOD_M20 || tf == PERIOD_M30 ||
         tf == PERIOD_H1)
         return ASG_STYLE_DAY;
      if(tf == PERIOD_H2 || tf == PERIOD_H3 || tf == PERIOD_H4 ||
         tf == PERIOD_H6 || tf == PERIOD_H8 || tf == PERIOD_H12)
         return ASG_STYLE_SWING;
      return ASG_STYLE_POSITION;
     }

   static ENUM_TIMEFRAMES BiasTimeframe(const ENUM_ASG_STYLE style, const ENUM_TIMEFRAMES chart_tf)
     {
      if(style == ASG_STYLE_SCALPING)
         return PERIOD_H1;
      if(style == ASG_STYLE_DAY)
         return PERIOD_H4;
      if(style == ASG_STYLE_SWING)
         return PERIOD_D1;
      if(chart_tf == PERIOD_D1)
         return PERIOD_W1;
      if(chart_tf == PERIOD_W1 || chart_tf == PERIOD_MN1)
         return PERIOD_MN1;
      return PERIOD_W1;
     }

   static string StrategyName(const ENUM_ASG_STRATEGY strategy)
     {
      if(strategy == ASG_STRATEGY_DONCHIAN)
         return "Donchian Breakout";
      if(strategy == ASG_STRATEGY_MEAN_REVERSION)
         return "Mean Reversion";
      if(strategy == ASG_STRATEGY_SESSION_BREAK)
         return "Session Breakout";
      if(strategy == ASG_STRATEGY_PRICE_ACTION)
         return "Price Action S/R";
      if(strategy == ASG_STRATEGY_AUTO)
         return "Auto";
      return "Trend Pullback";
     }

   static ENUM_ASG_STRATEGY StrategyFromIndex(const int index)
     {
      if(index == 1)
         return ASG_STRATEGY_DONCHIAN;
      if(index == 2)
         return ASG_STRATEGY_MEAN_REVERSION;
      if(index == 3)
         return ASG_STRATEGY_SESSION_BREAK;
      if(index == 4)
         return ASG_STRATEGY_PRICE_ACTION;
      if(index == 5)
         return ASG_STRATEGY_AUTO;
      return ASG_STRATEGY_TREND_PULLBACK;
     }

   static int StrategyToIndex(const ENUM_ASG_STRATEGY strategy)
     {
      if(strategy == ASG_STRATEGY_DONCHIAN)
         return 1;
      if(strategy == ASG_STRATEGY_MEAN_REVERSION)
         return 2;
      if(strategy == ASG_STRATEGY_SESSION_BREAK)
         return 3;
      if(strategy == ASG_STRATEGY_PRICE_ACTION)
         return 4;
      if(strategy == ASG_STRATEGY_AUTO)
         return 5;
      return 0;
     }
  };

#endif // ASG_STYLE_PRESETS_MQH
