//+------------------------------------------------------------------+
//| CandlePatterns.mqh                                                |
//| Closed-bar candlestick patterns and trigger quality measures      |
//+------------------------------------------------------------------+
#ifndef ASG_CANDLE_PATTERNS_MQH
#define ASG_CANDLE_PATTERNS_MQH

#include "../Core/Enums.mqh"

struct STriggerQuality
  {
   double            body_ratio;
   double            close_position;
   double            upper_wick_ratio;
   double            lower_wick_ratio;
   double            range_atr;
  };

class CCandlePatterns
  {
private:
   static double     Body(const MqlRates &bar)      { return MathAbs(bar.close - bar.open); }
   static double     Range(const MqlRates &bar)     { return bar.high - bar.low; }
   static bool       IsBull(const MqlRates &bar)    { return bar.close > bar.open; }
   static bool       IsBear(const MqlRates &bar)    { return bar.close < bar.open; }

   static double     UpperWick(const MqlRates &bar)
     {
      return bar.high - MathMax(bar.open, bar.close);
     }

   static double     LowerWick(const MqlRates &bar)
     {
      return MathMin(bar.open, bar.close) - bar.low;
     }

public:
   static ENUM_ASG_PATTERN Detect(const MqlRates &rates[], const int count,
                                  const ENUM_ASG_DIRECTION direction)
     {
      if(count < 4 || direction == ASG_DIRECTION_NONE)
         return ASG_PATTERN_NONE;
      MqlRates bar1 = rates[count - 2];
      MqlRates bar2 = rates[count - 3];
      MqlRates bar3 = rates[count - 4];
      double range1 = Range(bar1);
      if(range1 <= 0.0)
         return ASG_PATTERN_NONE;

      if(direction == ASG_DIRECTION_BUY)
        {
         if(IsBull(bar1) && IsBear(bar2) && bar1.close >= bar2.open &&
            bar1.open <= bar2.close && Body(bar1) > Body(bar2))
            return ASG_PATTERN_BULL_ENGULFING;
         if(Body(bar1) > 0.0 && LowerWick(bar1) >= Body(bar1) * 2.0 &&
            UpperWick(bar1) <= range1 * 0.25 && bar1.close >= bar1.open)
            return ASG_PATTERN_PINBAR;
         if(IsBear(bar3) && Body(bar2) <= range1 * 0.35 &&
            IsBull(bar1) && bar1.close >= (bar3.open + bar3.close) * 0.5)
            return ASG_PATTERN_MORNING_STAR;
         if(LowerWick(bar1) >= range1 * 0.55 && bar1.close >= bar1.low + range1 * 0.6)
            return ASG_PATTERN_REJECTION;
        }
      else
        {
         if(IsBear(bar1) && IsBull(bar2) && bar1.close <= bar2.open &&
            bar1.open >= bar2.close && Body(bar1) > Body(bar2))
            return ASG_PATTERN_BEAR_ENGULFING;
         if(Body(bar1) > 0.0 && UpperWick(bar1) >= Body(bar1) * 2.0 &&
            LowerWick(bar1) <= range1 * 0.25 && bar1.close <= bar1.open)
            return ASG_PATTERN_PINBAR;
         if(IsBull(bar3) && Body(bar2) <= range1 * 0.35 &&
            IsBear(bar1) && bar1.close <= (bar3.open + bar3.close) * 0.5)
            return ASG_PATTERN_EVENING_STAR;
         if(UpperWick(bar1) >= range1 * 0.55 && bar1.close <= bar1.high - range1 * 0.6)
            return ASG_PATTERN_REJECTION;
        }
      return ASG_PATTERN_NONE;
     }

   static ENUM_ASG_PATTERN DetectLevel(const MqlRates &rates[], const int count,
                                       const ENUM_ASG_DIRECTION direction, const double atr,
                                       const bool allow_loose)
     {
      if(count < 4 || direction == ASG_DIRECTION_NONE || atr <= 0.0)
         return ASG_PATTERN_NONE;
      MqlRates bar1 = rates[count - 2];
      MqlRates bar2 = rates[count - 3];
      MqlRates bar3 = rates[count - 4];
      double range1 = Range(bar1);
      if(range1 <= 0.0)
         return ASG_PATTERN_NONE;
      double body1 = Body(bar1);
      double body2 = Body(bar2);
      double body3 = Body(bar3);

      if(direction == ASG_DIRECTION_BUY)
        {
         if(IsBear(bar2) && IsBull(bar1) && body1 >= body2 &&
            bar1.open <= bar2.close + 0.05 * atr && bar1.close >= bar2.open - 0.05 * atr &&
            body1 >= 0.5 * atr)
            return ASG_PATTERN_BULL_ENGULFING;
         if(range1 >= 0.7 * atr && LowerWick(bar1) >= range1 * 0.6 &&
            LowerWick(bar1) >= body1 * 2.0 && UpperWick(bar1) <= range1 * 0.2 &&
            bar1.close >= bar1.open)
            return ASG_PATTERN_PINBAR;
         if(IsBear(bar3) && body3 >= 0.5 * atr && body2 <= 0.3 * atr && IsBull(bar1) &&
            bar1.close >= (bar3.open + bar3.close) * 0.5)
            return ASG_PATTERN_MORNING_STAR;
         if(allow_loose && range1 >= 0.5 * atr && LowerWick(bar1) >= range1 * 0.4 &&
            bar1.close >= bar1.low + range1 * 0.5)
            return ASG_PATTERN_REJECTION;
        }
      else
        {
         if(IsBull(bar2) && IsBear(bar1) && body1 >= body2 &&
            bar1.open >= bar2.close - 0.05 * atr && bar1.close <= bar2.open + 0.05 * atr &&
            body1 >= 0.5 * atr)
            return ASG_PATTERN_BEAR_ENGULFING;
         if(range1 >= 0.7 * atr && UpperWick(bar1) >= range1 * 0.6 &&
            UpperWick(bar1) >= body1 * 2.0 && LowerWick(bar1) <= range1 * 0.2 &&
            bar1.close <= bar1.open)
            return ASG_PATTERN_PINBAR;
         if(IsBull(bar3) && body3 >= 0.5 * atr && body2 <= 0.3 * atr && IsBear(bar1) &&
            bar1.close <= (bar3.open + bar3.close) * 0.5)
            return ASG_PATTERN_EVENING_STAR;
         if(allow_loose && range1 >= 0.5 * atr && UpperWick(bar1) >= range1 * 0.4 &&
            bar1.close <= bar1.low + range1 * 0.5)
            return ASG_PATTERN_REJECTION;
        }
      return ASG_PATTERN_NONE;
     }

   static bool       IsReversalPattern(const ENUM_ASG_PATTERN pattern,
                                       const ENUM_ASG_DIRECTION direction)
     {
      if(pattern == ASG_PATTERN_NONE)
         return false;
      if(direction == ASG_DIRECTION_BUY)
         return pattern == ASG_PATTERN_BULL_ENGULFING || pattern == ASG_PATTERN_PINBAR ||
                pattern == ASG_PATTERN_MORNING_STAR || pattern == ASG_PATTERN_REJECTION;
      return pattern == ASG_PATTERN_BEAR_ENGULFING || pattern == ASG_PATTERN_PINBAR ||
             pattern == ASG_PATTERN_EVENING_STAR || pattern == ASG_PATTERN_REJECTION;
     }

   static STriggerQuality Quality(const MqlRates &rates[], const int count)
     {
      STriggerQuality quality;
      quality.body_ratio       = 0.0;
      quality.close_position   = 0.5;
      quality.upper_wick_ratio = 0.0;
      quality.lower_wick_ratio = 0.0;
      quality.range_atr        = 0.0;
      if(count < 2)
         return quality;
      MqlRates bar = rates[count - 2];
      double range = Range(bar);
      if(range <= 0.0)
         return quality;
      quality.body_ratio = Body(bar) / range;
      quality.close_position = (bar.close - bar.low) / range;
      quality.upper_wick_ratio = UpperWick(bar) / range;
      quality.lower_wick_ratio = LowerWick(bar) / range;
      return quality;
     }

   static string     Name(const ENUM_ASG_PATTERN pattern)
     {
      if(pattern == ASG_PATTERN_PINBAR)
         return "Pinbar";
      if(pattern == ASG_PATTERN_BULL_ENGULFING)
         return "Bullish Engulfing";
      if(pattern == ASG_PATTERN_BEAR_ENGULFING)
         return "Bearish Engulfing";
      if(pattern == ASG_PATTERN_MORNING_STAR)
         return "Morning Star";
      if(pattern == ASG_PATTERN_EVENING_STAR)
         return "Evening Star";
      if(pattern == ASG_PATTERN_REJECTION)
         return "Rejection";
      return "None";
     }
  };

#endif // ASG_CANDLE_PATTERNS_MQH
