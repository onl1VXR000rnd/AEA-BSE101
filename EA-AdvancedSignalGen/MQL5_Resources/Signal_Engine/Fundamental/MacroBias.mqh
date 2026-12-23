//+------------------------------------------------------------------+
//| MacroBias.mqh                                                     |
//| Calendar-based macro score per currency and pair modifier         |
//+------------------------------------------------------------------+
#ifndef ASG_MACRO_BIAS_MQH
#define ASG_MACRO_BIAS_MQH

#include "../Core/Types.mqh"
#include "CalendarSource.mqh"

class CMacroBias
  {
private:
   static double     HalfLifeHours(const ENUM_ASG_STYLE style)
     {
      if(style == ASG_STYLE_SCALPING)
         return 12.0;
      if(style == ASG_STYLE_DAY)
         return 48.0;
      if(style == ASG_STYLE_SWING)
         return 120.0;
      return 336.0;
     }

   static double     CurrencyScore(const CCalendarSource &source, const string currency,
                                   const datetime utc_now, const double half_life_hours)
     {
      const SCalendarEvent *events = source.Events();
      int count = source.EventCount();
      double score = 0.0;
      for(int i = 0; i < count; i++)
        {
         if(events[i].currency != currency || events[i].impact == 0)
            continue;
         long age_seconds = (long)utc_now - (long)events[i].utc_time;
         if(age_seconds < 0)
            continue;
         double age_hours = (double)age_seconds / 3600.0;
         if(age_hours > 24.0 * 14.0)
            continue;
         double weight = MathPow(0.5, age_hours / half_life_hours);
         score += (double)events[i].impact * weight;
        }
      return score;
     }

public:
   static double     Modifier(const CCalendarSource &source, const ENUM_ASG_DIRECTION direction,
                              const ENUM_ASG_STYLE style, const string canonical,
                              const ENUM_ASG_SYMBOL_CLASS symbol_class, const datetime utc_now)
     {
      if(!source.Available() || direction == ASG_DIRECTION_NONE)
         return 0.0;
      string clean = canonical;
      StringToUpper(clean);
      string base = (symbol_class == ASG_CLASS_METAL || symbol_class == ASG_CLASS_INDEX ||
                     symbol_class == ASG_CLASS_CRYPTO) ? "XAU" : StringSubstr(clean, 0, 3);
      string quote = (symbol_class == ASG_CLASS_METAL || symbol_class == ASG_CLASS_INDEX ||
                      symbol_class == ASG_CLASS_CRYPTO) ? "USD" : StringSubstr(clean, 3, 3);
      if(StringLen(base) < 3 || StringLen(quote) < 3)
         return 0.0;
      double half_life = HalfLifeHours(style);
      double base_score = CurrencyScore(source, base, utc_now, half_life);
      double quote_score = CurrencyScore(source, quote, utc_now, half_life);
      double pair_score = (base_score - quote_score) / 3.0;
      if(pair_score > 1.0)
         pair_score = 1.0;
      if(pair_score < -1.0)
         pair_score = -1.0;
      double sign = (direction == ASG_DIRECTION_BUY) ? 1.0 : -1.0;
      double points = sign * pair_score * 6.0;
      if(points > 6.0)
         points = 6.0;
      if(points < -6.0)
         points = -6.0;
      return MathRound(points);
     }
  };

#endif // ASG_MACRO_BIAS_MQH
