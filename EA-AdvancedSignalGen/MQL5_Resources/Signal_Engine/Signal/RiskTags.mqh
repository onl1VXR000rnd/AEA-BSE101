//+------------------------------------------------------------------+
//| RiskTags.mqh                                                      |
//| Risk tag bitmask and label text in display priority order         |
//+------------------------------------------------------------------+
#ifndef ASG_RISK_TAGS_MQH
#define ASG_RISK_TAGS_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "../Config/ProfilePresets.mqh"

class CRiskTags
  {
private:
   static bool       Has(const int tags, const int flag) { return (tags & flag) == flag; }

public:
   static int        Build(const ENUM_ASG_PROFILE profile, const ENUM_ASG_DIRECTION direction,
                           const ENUM_ASG_BIAS bias, const double atr_ratio,
                           const bool rollover_risk, const bool short_history,
                           const bool tf_mismatch, const bool opposite_signal,
                           const bool late, const bool spread_stop,
                           const bool news_risk)
     {
      int tags = 0;
      SProfileRules rules = CProfilePresets::Get(profile);
      bool counter = (direction == ASG_DIRECTION_BUY && bias == ASG_BIAS_BEARISH) ||
                     (direction == ASG_DIRECTION_SELL && bias == ASG_BIAS_BULLISH);
      if(rollover_risk)
         tags |= ASG_TAG_ROLLOVER_RISK;
      if(news_risk)
         tags |= ASG_TAG_NEWS_RISK;
      if(counter)
         tags |= ASG_TAG_COUNTER_TREND;
      if(rules.high_vol_ratio > 0.0 && atr_ratio > rules.high_vol_ratio)
         tags |= ASG_TAG_HIGH_VOLATILITY;
      if(short_history)
         tags |= ASG_TAG_SHORT_HISTORY;
      if(tf_mismatch)
         tags |= ASG_TAG_TF_MISMATCH;
      if(spread_stop)
         tags |= ASG_TAG_SPREAD_STOP;
      if(opposite_signal)
         tags |= ASG_TAG_OPPOSITE_SIGNAL;
      if(late)
         tags |= ASG_TAG_LATE;
      return tags;
     }

   static bool       HasTag(const int tags, const int flag) { return Has(tags, flag); }

   static string     Text(const int tags, const int max_tags)
     {
      string parts = "";
      int count = 0;
      if(Has(tags, ASG_TAG_NEWS_RISK))
        {
         parts = Append(parts, "NEWS RISK");
         count++;
        }
      if(Has(tags, ASG_TAG_COUNTER_TREND) && count < max_tags)
        {
         parts = Append(parts, "COUNTER-TREND");
         count++;
        }
      if(Has(tags, ASG_TAG_ROLLOVER_RISK) && count < max_tags)
        {
         parts = Append(parts, "ROLLOVER RISK");
         count++;
        }
      if(Has(tags, ASG_TAG_HIGH_VOLATILITY) && count < max_tags)
        {
         parts = Append(parts, "HIGH VOLATILITY");
         count++;
        }
      if(Has(tags, ASG_TAG_OPPOSITE_SIGNAL) && count < max_tags)
        {
         parts = Append(parts, "OPPOSITE SIGNAL");
         count++;
        }
      if(Has(tags, ASG_TAG_TF_MISMATCH) && count < max_tags)
        {
         parts = Append(parts, "TF MISMATCH");
         count++;
        }
      if(Has(tags, ASG_TAG_SHORT_HISTORY) && count < max_tags)
        {
         parts = Append(parts, "SHORT HISTORY");
         count++;
        }
      if(Has(tags, ASG_TAG_SPREAD_STOP) && count < max_tags)
        {
         parts = Append(parts, "SPREAD STOP");
         count++;
        }
      if(Has(tags, ASG_TAG_LATE) && count < max_tags)
        {
         parts = Append(parts, "LATE");
         count++;
        }
      if(Has(tags, ASG_TAG_EXPERIMENTAL) && count < max_tags)
        {
         parts = Append(parts, "EXPERIMENTAL");
         count++;
        }
      return parts;
     }

private:
   static string     Append(const string current, const string item)
     {
      if(StringLen(current) == 0)
         return item;
      return current + " | " + item;
     }
  };

#endif // ASG_RISK_TAGS_MQH
