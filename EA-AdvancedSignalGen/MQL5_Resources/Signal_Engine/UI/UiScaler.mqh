//+------------------------------------------------------------------+
//| UiScaler.mqh                                                      |
//| Zoom steps, DPI scaling and chart pixel geometry helpers          |
//+------------------------------------------------------------------+
#ifndef ASG_UI_SCALER_MQH
#define ASG_UI_SCALER_MQH

#include "../Core/Defines.mqh"

class CUiScaler
  {
private:
   long                    m_chart_id;
   int                     m_zoom_index;
   double                  m_dpi;

public:
                        CUiScaler(void)
     {
      m_chart_id = 0;
      m_zoom_index = 3;
      m_dpi = 96.0;
     }

   void                    Init(const long chart_id, const int zoom_index)
     {
      m_chart_id = chart_id;
      m_zoom_index = ClampIndex(zoom_index);
      int dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI);
      if(dpi < 72 || dpi > 480)
         dpi = 96;
      m_dpi = (double)dpi;
     }

   static int              ClampIndex(const int index)
     {
      if(index < 0)
         return 0;
      if(index >= ASG_ZOOM_COUNT)
         return ASG_ZOOM_COUNT - 1;
      return index;
     }

   static int              ZoomPercentForIndex(const int index)
     {
      switch(ClampIndex(index))
        {
         case 0: return 70;
         case 1: return 80;
         case 2: return 90;
         case 3: return 100;
         case 4: return 110;
         case 5: return 125;
         case 6: return 150;
         case 7: return 175;
         default: return 200;
        }
     }

   static int              NearestIndexForPercent(const int percent)
     {
      int best_index = 3;
      int best_distance = 10000;
      for(int index = 0; index < ASG_ZOOM_COUNT; index++)
        {
         int distance = MathAbs(ZoomPercentForIndex(index) - percent);
         if(distance < best_distance)
           {
            best_distance = distance;
            best_index = index;
           }
        }
      return best_index;
     }

   int                     ZoomIndex(void) const       { return m_zoom_index; }
   int                     ZoomPercent(void) const     { return ZoomPercentForIndex(m_zoom_index); }
   double                  ZoomFactor(void) const      { return (double)ZoomPercent() / 100.0; }
   double                  DpiFactor(void) const       { return m_dpi / 96.0; }
   double                  PixelScale(void) const      { return ZoomFactor() * DpiFactor(); }
   bool                    CanZoomOut(void) const      { return (m_zoom_index > 0); }
   bool                    CanZoomIn(void) const       { return (m_zoom_index < ASG_ZOOM_COUNT - 1); }

   void                    SetZoomIndex(const int index)
     {
      m_zoom_index = ClampIndex(index);
     }

   int                     Px(const double base_pixels) const
     {
      int pixels = (int)MathRound(base_pixels * PixelScale());
      return (pixels < 1) ? 1 : pixels;
     }

   int                     FontPx(const int base_points) const
     {
      int size = (int)MathRound((double)base_points * ZoomFactor());
      return (size < 6) ? 6 : size;
     }

   string                  ZoomText(void) const
     {
      return IntegerToString(ZoomPercent()) + "%";
     }

   int                     ChartWidth(void) const
     {
      long width = 0;
      if(ChartGetInteger(m_chart_id, CHART_WIDTH_IN_PIXELS, 0, width))
         return (int)width;
      return 1280;
     }

   int                     ChartHeight(void) const
     {
      long height = 0;
      if(ChartGetInteger(m_chart_id, CHART_HEIGHT_IN_PIXELS, 0, height))
         return (int)height;
      return 720;
     }

   int                     TopOffset(void) const
     {
      int offset = 0;
      if(ChartGetInteger(m_chart_id, CHART_SHOW_ONE_CLICK, 0))
         offset += Px(ASG_HUD_ONE_CLICK_OFFSET);
      if(ChartGetInteger(m_chart_id, CHART_SHOW_OHLC, 0))
         offset += Px(ASG_HUD_OHLC_OFFSET);
      return offset;
     }
  };

#endif // ASG_UI_SCALER_MQH
