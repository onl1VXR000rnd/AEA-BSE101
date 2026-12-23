//+------------------------------------------------------------------+
//| SmcRenderer.mqh                                                   |
//| SMC overlay: order blocks, FVG, BOS/CHoCH lines, sweep markers    |
//| Visible only while the SMC switch is ON (blueprint 12.6 / 16.10)  |
//+------------------------------------------------------------------+
#ifndef ASG_SMC_RENDERER_MQH
#define ASG_SMC_RENDERER_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "../UI/Theme.mqh"
#include "../Smc/SmcAnalyzer.mqh"

#define ASG_SMC_DRAW_LIMIT            5

class CSmcRenderer
  {
private:
   long                    m_chart_id;
   string                  m_prefix;
   bool                    m_enabled;
   string                  m_names[];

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
      ObjectSetInteger(m_chart_id, name, OBJPROP_BACK, true);
      ObjectSetInteger(m_chart_id, name, OBJPROP_ZORDER, zorder);
      ObjectSetInteger(m_chart_id, name, OBJPROP_COLOR, clr);
     }

   void                    DrawZone(const string name, const datetime from_time, const datetime to_time,
                                    const double high, const double low)
     {
      if(ObjectFind(m_chart_id, name) >= 0)
         ObjectDelete(m_chart_id, name);
      if(!ObjectCreate(m_chart_id, name, OBJ_RECTANGLE, 0, from_time, high, to_time, low))
         return;
      ObjectSetInteger(m_chart_id, name, OBJPROP_TIME, 0, from_time);
      ObjectSetDouble(m_chart_id, name, OBJPROP_PRICE, 0, high);
      ObjectSetInteger(m_chart_id, name, OBJPROP_TIME, 1, to_time);
      ObjectSetDouble(m_chart_id, name, OBJPROP_PRICE, 1, low);
      ObjectSetInteger(m_chart_id, name, OBJPROP_FILL, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(m_chart_id, name, OBJPROP_WIDTH, 1);
      ApplyCommon(name, 0, CTheme::Smc());
      Track(name);
     }

   void                    DrawLine(const string name, const datetime from_time, const datetime to_time,
                                    const double price, const ENUM_LINE_STYLE style)
     {
      if(ObjectFind(m_chart_id, name) >= 0)
         ObjectDelete(m_chart_id, name);
      if(!ObjectCreate(m_chart_id, name, OBJ_TREND, 0, from_time, price, to_time, price))
         return;
      ObjectSetInteger(m_chart_id, name, OBJPROP_TIME, 0, from_time);
      ObjectSetDouble(m_chart_id, name, OBJPROP_PRICE, 0, price);
      ObjectSetInteger(m_chart_id, name, OBJPROP_TIME, 1, to_time);
      ObjectSetDouble(m_chart_id, name, OBJPROP_PRICE, 1, price);
      ObjectSetInteger(m_chart_id, name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(m_chart_id, name, OBJPROP_STYLE, style);
      ObjectSetInteger(m_chart_id, name, OBJPROP_WIDTH, 1);
      ApplyCommon(name, 1, CTheme::Smc());
      Track(name);
     }

   void                    DrawMarker(const string name, const datetime bar_time, const double price,
                                      const int code, const color clr)
     {
      if(ObjectFind(m_chart_id, name) >= 0)
         ObjectDelete(m_chart_id, name);
      if(!ObjectCreate(m_chart_id, name, OBJ_ARROW, 0, bar_time, price))
         return;
      ObjectSetInteger(m_chart_id, name, OBJPROP_ARROWCODE, code);
      ObjectSetInteger(m_chart_id, name, OBJPROP_ANCHOR, ANCHOR_CENTER);
      ObjectSetInteger(m_chart_id, name, OBJPROP_WIDTH, 1);
      ApplyCommon(name, 2, clr);
      Track(name);
     }

public:
                        CSmcRenderer(void)
     {
      m_chart_id = 0;
      m_prefix = "";
      m_enabled = false;
      ArrayResize(m_names, 0);
     }

   void                    Init(const long chart_id, const bool enabled)
     {
      m_chart_id = chart_id;
      m_prefix = ASG_OBJECT_PREFIX_BASE + "SMC_" + IntegerToString((long)chart_id) + "_";
      m_enabled = enabled;
      ArrayResize(m_names, 0);
      Clear();
     }

   void                    Deinit(void)
     {
      Clear();
      m_chart_id = 0;
      m_enabled = false;
     }

   void                    SetEnabled(const bool enabled)
     {
      m_enabled = enabled;
      if(!enabled)
         Clear();
     }

   bool                    Enabled(void) const { return m_enabled; }

   void                    Clear(void)
     {
      int count = ArraySize(m_names);
      for(int i = 0; i < count; i++)
        {
         if(ObjectFind(m_chart_id, m_names[i]) >= 0)
            ObjectDelete(m_chart_id, m_names[i]);
        }
      ArrayResize(m_names, 0);
     }

   void                    Render(const SSmcAnalysis &analysis, const datetime end_time)
     {
      Clear();
      if(!m_enabled || m_chart_id <= 0 || !analysis.valid)
         return;

      // Nearest active order blocks (max 5)
      int drawn = 0;
      for(int i = analysis.ob_count - 1; i >= 0 && drawn < ASG_SMC_DRAW_LIMIT; i--)
        {
         string name = m_prefix + "OB_" + IntegerToString(i);
         DrawZone(name, analysis.obs[i].time, end_time,
                  analysis.obs[i].high, analysis.obs[i].low);
         drawn++;
        }
      // Nearest open/partial fair value gaps (max 5)
      drawn = 0;
      for(int i = analysis.fvg_count - 1; i >= 0 && drawn < ASG_SMC_DRAW_LIMIT; i--)
        {
         string name = m_prefix + "FVG_" + IntegerToString(i);
         DrawZone(name, analysis.fvgs[i].time, end_time,
                  analysis.fvgs[i].high, analysis.fvgs[i].low);
         drawn++;
        }
      // Structure lines
      if(analysis.bos && analysis.bos_time > 0)
         DrawLine(m_prefix + "BOS", analysis.bos_time, end_time, analysis.bos_level, STYLE_DASH);
      if(analysis.choch_time > 0)
         DrawLine(m_prefix + "CHOCH", analysis.choch_time, end_time, analysis.choch_level, STYLE_DOT);
      // Sweep markers
      if(analysis.sweep_found && analysis.sweep_time > 0)
        {
         color clr = analysis.sweep_bullish ? CTheme::Bull() : CTheme::Bear();
         int code = analysis.sweep_bullish ? 233 : 234;
         DrawMarker(m_prefix + "SWEEP", analysis.sweep_time,
                    analysis.sweep_level, code, clr);
        }
     }
  };

#endif // ASG_SMC_RENDERER_MQH
