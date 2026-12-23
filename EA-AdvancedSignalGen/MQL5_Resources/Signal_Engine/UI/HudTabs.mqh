//+------------------------------------------------------------------+
//| HudTabs.mqh                                                       |
//| Tab metadata, layout measurements and text formatting helpers     |
//+------------------------------------------------------------------+
#ifndef ASG_HUD_TABS_MQH
#define ASG_HUD_TABS_MQH

#include "../Core/Defines.mqh"
#include "../Core/Enums.mqh"

class CHudTabs
  {
public:
   static string           TabName(const int index)
     {
      if(index == ASG_TAB_SCANNER)
         return "SCANNER";
      if(index == ASG_TAB_STATS)
         return "STATS";
      if(index == ASG_TAB_NEWS)
         return "NEWS";
      return "SIGNAL";
     }

   static int              CheckboxBlockHeight(void)
     {
      return ASG_HUD_CHECKBLOCK_H;
     }

   static int              LogBlockBaseHeight(void)
     {
      return 4 + ASG_HUD_LOG_LABEL_H + 2 + ASG_HUD_LOG_LINES * ASG_HUD_LOG_LINE_H + 4;
     }

   static int              CollapsedBaseHeight(void)
     {
      return ASG_HUD_CONTENT_PAD + ASG_HUD_PROFILE_H + ASG_HUD_ROW_GAP +
             ASG_HUD_HEADER_H + ASG_HUD_CONTENT_PAD;
     }

   static int              ContentBaseHeight(const ENUM_ASG_TAB tab, const bool has_mismatch)
     {
      if(tab == ASG_TAB_SCANNER)
         return ASG_HUD_CONTENT_PAD * 2 +
                (ASG_HUD_ROW_HEIGHT + ASG_HUD_ROW_GAP) * 2 +
                ASG_SCANNER_MAX_ROWS * (ASG_HUD_ROW_HEIGHT + ASG_HUD_ROW_GAP);
      if(tab == ASG_TAB_STATS)
         return 136;
      if(tab == ASG_TAB_NEWS)
         return ASG_HUD_CONTENT_PAD * 2 + ASG_HUD_MARKET_LINE_H * 3 +
                ASG_HUD_ROW_GAP * 2 + 16 + 15 * ASG_NEWS_HUD_LINES +
                ASG_HUD_ROW_HEIGHT + ASG_HUD_ROW_GAP + ASG_HUD_ROW_GAP;

      int height = ASG_HUD_CONTENT_PAD;
      height += (ASG_HUD_ROW_HEIGHT + ASG_HUD_ROW_GAP) * 6;
      height += ASG_HUD_RISK_HINT_H + ASG_HUD_ROW_GAP;
      height += ASG_HUD_CHECKBLOCK_H + ASG_HUD_ROW_GAP;
      height += ASG_HUD_PRIMARY_BUTTON_H + ASG_HUD_ROW_GAP;
      height += ASG_HUD_ROW_GAP + ASG_HUD_MARKET_LINE_H * 4 + ASG_HUD_ROW_GAP;
      if(has_mismatch)
         height += ASG_HUD_ROW_HEIGHT + ASG_HUD_ROW_GAP;
      height += ASG_HUD_STATUS_CARD_H;
      height += ASG_HUD_CONTENT_PAD;
      return height;
     }

   static int              ExpandedBaseHeight(const bool with_log, const ENUM_ASG_TAB tab,
                                              const bool has_mismatch, const bool collapsed)
     {
      if(collapsed)
         return CollapsedBaseHeight();
      int height = ASG_HUD_CONTENT_PAD + ASG_HUD_PROFILE_H + ASG_HUD_ROW_GAP +
                   ASG_HUD_HEADER_H + ASG_HUD_ROW_GAP + ASG_HUD_TAB_H + ASG_HUD_ROW_GAP;
      height += ContentBaseHeight(tab, has_mismatch);
      if(with_log)
         height += ASG_HUD_ROW_GAP + LogBlockBaseHeight();
      height += ASG_HUD_CONTENT_PAD;
      return height;
     }

   static string           FitText(const string text, const int max_chars)
     {
      if(max_chars <= 0)
         return "";
      if(StringLen(text) <= max_chars)
         return text;
      if(max_chars <= 3)
         return StringSubstr(text, 0, max_chars);
      return StringSubstr(text, 0, max_chars - 3) + "...";
     }

   static string           Countdown(const long seconds)
     {
      long total = (seconds > 0) ? seconds : 0;
      long days = total / ASG_SECONDS_DAY;
      long remainder = total % ASG_SECONDS_DAY;
      long hours = remainder / ASG_SECONDS_HOUR;
      remainder = remainder % ASG_SECONDS_HOUR;
      long minutes = remainder / ASG_SECONDS_MINUTE;
      long secs = remainder % ASG_SECONDS_MINUTE;
      if(days > 0)
         return StringFormat("%dD %02d:%02d", (int)days, (int)hours, (int)minutes);
      return StringFormat("%02d:%02d:%02d", (int)hours, (int)minutes, (int)secs);
     }

   static string           HHMM(const datetime value)
     {
      MqlDateTime parts;
      TimeToStruct(value, parts);
      return StringFormat("%02d:%02d", parts.hour, parts.min);
     }

   static string           TimeframeText(const ENUM_TIMEFRAMES timeframe)
     {
      string text = EnumToString(timeframe);
      if(timeframe == PERIOD_CURRENT)
         return "CHART";
      if(StringFind(text, "PERIOD_") == 0)
         return StringSubstr(text, 7);
      return text;
     }

   static string           PercentText(const double value)
     {
      return DoubleToString(value, 2) + "%";
     }

   static void             BuildSymbolLines(const string csv, string &line_one, string &line_two,
                                            int &count)
     {
      line_one = "";
      line_two = "";
      count = 0;
      string parts[];
      int total = StringSplit(csv, ',', parts);
      for(int index = 0; index < total; index++)
        {
         string symbol = parts[index];
         StringTrimLeft(symbol);
         StringTrimRight(symbol);
         if(symbol == "")
            continue;
         count++;
         string separator = (line_one == "" || line_two != "") ? "" : ", ";
         if(line_two == "" && StringLen(line_one) + StringLen(separator) + StringLen(symbol) <= 52)
            line_one += separator + symbol;
         else if(line_two == "" || StringLen(line_two) + 2 + StringLen(symbol) <= 56)
           {
            string second_separator = (line_two == "") ? "" : ", ";
            line_two += second_separator + symbol;
           }
        }
     }
  };

#endif // ASG_HUD_TABS_MQH
