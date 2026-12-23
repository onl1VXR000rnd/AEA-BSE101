//+------------------------------------------------------------------+
//| ChartRenderer.mqh                                                 |
//| Signal labels, direction arrows and SL/TP levels on the chart     |
//+------------------------------------------------------------------+
#ifndef ASG_CHART_RENDERER_MQH
#define ASG_CHART_RENDERER_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "../Config/ProfilePresets.mqh"
#include "../Signal/ScoreEngine.mqh"
#include "../Signal/RiskTags.mqh"
#include "../UI/Theme.mqh"

class CChartRenderer
  {
private:
   long                    m_chart_id;
   string                  m_prefix;
   bool                    m_enabled;
   string                  m_names[];
   int                     m_line_bars;
   int                     m_max_labels;

   string                  ObjectName(const ulong id, const string suffix) const
     {
      return m_prefix + IntegerToString((long)id) + "_" + suffix;
     }

   void                    Track(const string name)
     {
      int count = ArraySize(m_names);
      ArrayResize(m_names, count + 1);
      m_names[count] = name;
     }

   void                    ApplyCommon(const string name, const int zorder, const color clr)
     {
      ObjectSetInteger(m_chart_id, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(m_chart_id, name, OBJPROP_BACK, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_ZORDER, zorder);
      ObjectSetInteger(m_chart_id, name, OBJPROP_COLOR, clr);
     }

   void                    DrawLevel(const string name, const datetime bar_time,
                                     const datetime end_time, const double price, const color clr,
                                     const ENUM_LINE_STYLE style)
     {
      if(ObjectFind(m_chart_id, name) >= 0)
         ObjectDelete(m_chart_id, name);
      if(!ObjectCreate(m_chart_id, name, OBJ_TREND, 0, bar_time, price, end_time, price))
         return;
      ObjectSetInteger(m_chart_id, name, OBJPROP_TIME, 0, bar_time);
      ObjectSetDouble(m_chart_id, name, OBJPROP_PRICE, 0, price);
      ObjectSetInteger(m_chart_id, name, OBJPROP_TIME, 1, end_time);
      ObjectSetDouble(m_chart_id, name, OBJPROP_PRICE, 1, price);
      ObjectSetInteger(m_chart_id, name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_STYLE, style);
      ObjectSetInteger(m_chart_id, name, OBJPROP_WIDTH, 1);
      ApplyCommon(name, 1, clr);
      Track(name);
     }

   string                  BuildLabel(const SSignal &signal) const
     {
      int digits = (int)SymbolInfoInteger(signal.symbol, SYMBOL_DIGITS);
      if(digits <= 0)
         digits = 5;
      string direction = (signal.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL";
      string profile = CProfilePresets::Name(signal.profile);
      string header = StringFormat("%s #%s   %s %d   %s", direction, FormatId(signal.id),
                                   CScoreEngine::GradeText(signal.grade), signal.score, profile);
      string strategy_line = StringFormat("Trend Pullback | %s", PatternLabel(signal));
      string entry_line = StringFormat("Entry %s   SL %s",
                                       DoubleToString(signal.entry, digits),
                                       DoubleToString(signal.sl, digits));
      string target_line = StringFormat("TP1 %s   TP2 %s   R:R 1:%.1f",
                                        DoubleToString(signal.tp1, digits),
                                        DoubleToString(signal.tp2, digits),
                                        signal.rr_tp2);
      string tags_text = CRiskTags::Text(signal.tags, 3);
      string text = header + "\n" + strategy_line + "\n" + entry_line + "\n" + target_line;
      if(StringLen(tags_text) > 0)
         text = text + "\n" + tags_text;
      return text;
     }

   string                  FormatId(const ulong id) const
     {
      string text = IntegerToString((long)id);
      while(StringLen(text) < 4)
         text = "0" + text;
      return text;
     }

   string                  PatternLabel(const SSignal &signal) const
     {
      if(signal.pattern == ASG_PATTERN_NONE)
         return "Trend Pullback";
      if(signal.pattern == ASG_PATTERN_BULL_ENGULFING)
         return "Bullish Engulfing";
      if(signal.pattern == ASG_PATTERN_BEAR_ENGULFING)
         return "Bearish Engulfing";
      if(signal.pattern == ASG_PATTERN_PINBAR)
         return "Pinbar";
      if(signal.pattern == ASG_PATTERN_MORNING_STAR)
         return "Morning Star";
      if(signal.pattern == ASG_PATTERN_EVENING_STAR)
         return "Evening Star";
      if(signal.pattern == ASG_PATTERN_REJECTION)
         return "Rejection";
      return "Trend Pullback";
     }

public:
                        CChartRenderer(void)
     {
      m_chart_id = 0;
      m_prefix = "";
      m_enabled = true;
      m_line_bars = 24;
      m_max_labels = 24;
      ArrayResize(m_names, 0);
     }

   void                    Init(const long chart_id, const bool enabled)
     {
      m_chart_id = chart_id;
      m_enabled = enabled;
      m_prefix = ASG_OBJECT_PREFIX_BASE + "SIG_" + IntegerToString((long)chart_id) + "_";
      ArrayResize(m_names, 0);
     }

   void                    SetEnabled(const bool enabled) { m_enabled = enabled; }
   bool                    IsEnabled(void) const { return m_enabled; }

   void                    SetDensity(const ENUM_ASG_LABEL_DENSITY density)
     {
      if(density == ASG_DENSITY_MINIMAL)
         m_max_labels = 8;
      else if(density == ASG_DENSITY_FULL)
         m_max_labels = 48;
      else
         m_max_labels = 24;
     }

   void                    Deinit(void)
     {
      Clear();
      m_enabled = false;
     }

   void                    Clear(void)
     {
      for(int i = 0; i < ArraySize(m_names); i++)
        {
         if(ObjectFind(m_chart_id, m_names[i]) >= 0)
            ObjectDelete(m_chart_id, m_names[i]);
        }
      ArrayResize(m_names, 0);
      ObjectsDeleteAll(m_chart_id, m_prefix);
     }

   bool                    DrawSignal(const SSignal &signal, const double atr)
     {
      if(!m_enabled || m_chart_id <= 0)
         return false;
      if(ArraySize(m_names) >= m_max_labels * 5)
         Clear();

      bool bull = (signal.direction == ASG_DIRECTION_BUY);
      color direction_color = bull ? CTheme::Bull() : CTheme::Bear();
      ENUM_TIMEFRAMES tf = signal.timeframe;
      int seconds = PeriodSeconds(tf);
      if(seconds <= 0)
         seconds = PeriodSeconds(_Period);
      datetime end_time = signal.bar_time + (datetime)(seconds * m_line_bars);

      string arrow_name = ObjectName(signal.id, "arrow");
      if(ObjectFind(m_chart_id, arrow_name) >= 0)
         ObjectDelete(m_chart_id, arrow_name);
      double arrow_price = bull ? (signal.entry - atr * 0.25) : (signal.entry + atr * 0.25);
      if(ObjectCreate(m_chart_id, arrow_name, OBJ_ARROW, 0, signal.bar_time, arrow_price))
        {
         ObjectSetInteger(m_chart_id, arrow_name, OBJPROP_ARROWCODE, bull ? 233 : 234);
         ObjectSetInteger(m_chart_id, arrow_name, OBJPROP_WIDTH, 2);
         ObjectSetInteger(m_chart_id, arrow_name, OBJPROP_ANCHOR,
                          bull ? ANCHOR_TOP : ANCHOR_BOTTOM);
         ApplyCommon(arrow_name, 3, direction_color);
         Track(arrow_name);
        }

      string label_name = ObjectName(signal.id, "label");
      if(ObjectFind(m_chart_id, label_name) >= 0)
         ObjectDelete(m_chart_id, label_name);
      double label_price = bull ? (signal.entry - atr * 0.8) : (signal.entry + atr * 0.8);
      if(ObjectCreate(m_chart_id, label_name, OBJ_TEXT, 0, signal.bar_time, label_price))
        {
         ObjectSetString(m_chart_id, label_name, OBJPROP_TEXT, BuildLabel(signal));
         ObjectSetString(m_chart_id, label_name, OBJPROP_FONT, CTheme::FontUi());
         ObjectSetInteger(m_chart_id, label_name, OBJPROP_FONTSIZE, CTheme::FontSmall());
         ObjectSetInteger(m_chart_id, label_name, OBJPROP_ANCHOR,
                          bull ? ANCHOR_LOWER : ANCHOR_UPPER);
         ApplyCommon(label_name, 4, direction_color);
         Track(label_name);
        }

      DrawLevel(ObjectName(signal.id, "sl"), signal.bar_time, end_time, signal.sl,
                CTheme::Risk(), STYLE_DASH);
      DrawLevel(ObjectName(signal.id, "tp1"), signal.bar_time, end_time, signal.tp1,
                CTheme::Accent(), STYLE_DOT);
      DrawLevel(ObjectName(signal.id, "tp2"), signal.bar_time, end_time, signal.tp2,
                CTheme::Accent(), STYLE_DOT);
      return true;
     }
  };

#endif // ASG_CHART_RENDERER_MQH
