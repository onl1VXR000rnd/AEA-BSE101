//+------------------------------------------------------------------+
//| MacroBias.mqh                                                     |
//| Calendar-based macro score per currency and pair modifier         |
//| Blueprint chapter 14.3: time-decayed event imbalance per currency |
//+------------------------------------------------------------------+
#ifndef ASG_MACRO_BIAS_MQH
#define ASG_MACRO_BIAS_MQH

#include "CalendarSource.mqh"
#include "../Config/StylePresets.mqh"

class CMacroBias
  {
public:
   static double           HalfLifeHours(const ENUM_ASG_STYLE style)
     {
      if(style == ASG_STYLE_SWING)
         return 120.0;
      if(style == ASG_STYLE_POSITION)
         return 480.0;
      return 24.0;
     }

   static double           EventWeight(const int importance)
     {
      if(importance >= 3)
         return 1.0;
      if(importance == 2)
         return 0.4;
      return 0.0;
     }

   static double           CurrencyScore(const CCalendarSource &source, const string currency,
                                         const double half_life_hours, const datetime utc_now)
     {
      if(half_life_hours <= 0.0 || !source.Available())
         return 0.0;
      const SCalendarEvent *events = source.Events();
      int total = ArraySize(events);
      double score = 0.0;
      for(int i = 0; i < total; i++)
        {
         if(events[i].currency != currency)
            continue;
         if(events[i].impact == 0)
            continue;
         if(events[i].utc_time > utc_now)
            continue;
         double weight = EventWeight(events[i].importance);
         if(weight <= 0.0)
            continue;
         double age_hours = (double)(utc_now - events[i].utc_time) / 3600.0;
         double decay = MathPow(0.5, age_hours / half_life_hours);
         score += weight * (double)events[i].impact * decay;
        }
      return score;
     }

   static double           NormalizedScore(const CCalendarSource &source, const string currency,
                                           const double half_life_hours, const datetime utc_now)
     {
      double raw = CurrencyScore(source, currency, half_life_hours, utc_now);
      return MathMax(-1.0, MathMin(1.0, raw / 3.0));
     }

   static double           PairBias(const CCalendarSource &source, const string canonical,
                                    const ENUM_ASG_SYMBOL_CLASS symbol_class,
                                    const double half_life_hours, const datetime utc_now)
     {
      if(!source.Available())
         return 0.0;
      if(symbol_class == ASG_CLASS_INDEX)
         return 0.0;
      if(symbol_class == ASG_CLASS_METAL || symbol_class == ASG_CLASS_CRYPTO)
         return -NormalizedScore(source, "USD", half_life_hours, utc_now);
      string clean = canonical;
      StringToUpper(clean);
      if(StringLen(clean) < 6)
         return 0.0;
      string base = StringSubstr(clean, 0, 3);
      string quote = StringSubstr(clean, 3, 3);
      double base_score = NormalizedScore(source, base, half_life_hours, utc_now);
      double quote_score = NormalizedScore(source, quote, half_life_hours, utc_now);
      return MathMax(-1.0, MathMin(1.0, base_score - quote_score));
     }

   static int              Modifier(const CCalendarSource &source, const int direction,
                                    const ENUM_ASG_STYLE style, const string canonical,
                                    const ENUM_ASG_SYMBOL_CLASS symbol_class, const datetime utc_now)
     {
      SStyleRules rules = CStylePresets::Get(style);
      if(rules.macro_weight <= 0.0 || direction == 0)
         return 0;
      double half_life = HalfLifeHours(style);
      double pair_bias = PairBias(source, canonical, symbol_class, half_life, utc_now);
      double dir_sign = (direction > 0) ? 1.0 : -1.0;
      int cap = (int)MathRound(10.0 * rules.macro_weight);
      int value = (int)MathRound(10.0 * pair_bias * dir_sign * rules.macro_weight);
      if(value > cap)
         value = cap;
      if(value < -cap)
         value = -cap;
      return value;
     }

   static string           Describe(const CCalendarSource &source, const ENUM_ASG_STYLE style,
                                    const string canonical, const ENUM_ASG_SYMBOL_CLASS symbol_class,
                                    const datetime utc_now)
     {
      if(!source.Available())
         return "MACRO: calendar unavailable";
      double half_life = HalfLifeHours(style);
      double bias = PairBias(source, canonical, symbol_class, half_life, utc_now);
      string label = (bias > 0.05) ? "BULLISH" : ((bias < -0.05) ? "BEARISH" : "NEUTRAL");
      return StringFormat("MACRO %s: %s %+.2f (score %+.2f)", canonical, label, bias,
                          CurrencyScore(source, "USD", half_life, utc_now));
     }

   static string           CurrencyTable(const CCalendarSource &source, const ENUM_ASG_STYLE style,
                                         const datetime utc_now)
     {
      if(!source.Available())
         return "USD --  EUR --  GBP --  JPY --  AUD --  NZD --  CAD --  CHF --";
      double half_life = HalfLifeHours(style);
      string majors[];
      int count = StringSplit(ASG_MACRO_MAJORS, ',', majors);
      string text = "";
      for(int i = 0; i < count; i++)
        {
         string currency = majors[i];
         StringTrimLeft(currency);
         StringTrimRight(currency);
         double normalized = NormalizedScore(source, currency, half_life, utc_now);
         if(StringLen(text) > 0)
            text += "  ";
         text += StringFormat("%s %+.2f", currency, normalized);
        }
      return text;
     }
  };

#endif // ASG_MACRO_BIAS_MQH
