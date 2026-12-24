//+------------------------------------------------------------------+
//| KeyboardHandler.mqh                                               |
//| Ctrl + plus/minus zoom hotkeys without disturbing chart zoom      |
//+------------------------------------------------------------------+
#ifndef ASG_KEYBOARD_HANDLER_MQH
#define ASG_KEYBOARD_HANDLER_MQH

#include "../Core/Enums.mqh"
#include "../Core/Defines.mqh"

class CKeyboardHandler
  {
private:
   long                    m_chart_id;
   int                     m_last_chart_scale;
   bool                    m_has_scale;

   static bool             ControlIsDown(void)
     {
      return (TerminalInfoInteger(TERMINAL_KEYSTATE_CONTROL) != 0);
     }

public:
                        CKeyboardHandler(void)
     {
      m_chart_id = 0;
      m_last_chart_scale = 0;
      m_has_scale = false;
     }

   void                    Init(const long chart_id)
     {
      m_chart_id = chart_id;
      m_last_chart_scale = 0;
      m_has_scale = false;
      CaptureChartScale();
     }

   void                    CaptureChartScale(void)
     {
      long scale = 0;
      if(ChartGetInteger(m_chart_id, CHART_SCALE, 0, scale))
        {
         m_last_chart_scale = (int)scale;
         m_has_scale = true;
        }
     }

   void                    RestoreChartScale(void)
     {
      if(m_has_scale)
         ChartSetInteger(m_chart_id, CHART_SCALE, 0, m_last_chart_scale);
     }

   bool                    ScaleIsRestored(void) const
     {
      if(!m_has_scale)
         return true;
      long scale = 0;
      if(!ChartGetInteger(m_chart_id, CHART_SCALE, 0, scale))
         return true;
      return ((int)scale == m_last_chart_scale);
     }

   ENUM_ASG_HOTKEY        ActionFor(const long key_code) const
     {
      if(key_code == ASG_VK_ESCAPE)
         return ASG_HOTKEY_CLOSE_OVERLAY;
      if(!ControlIsDown())
         return ASG_HOTKEY_NONE;
      if(key_code == ASG_VK_ADD || key_code == ASG_VK_OEM_PLUS || key_code == ASG_VK_PLUS_CHAR)
         return ASG_HOTKEY_ZOOM_IN;
      if(key_code == ASG_VK_SUBTRACT || key_code == ASG_VK_OEM_MINUS || key_code == ASG_VK_MINUS_CHAR)
         return ASG_HOTKEY_ZOOM_OUT;
      return ASG_HOTKEY_NONE;
     }
  };

#endif // ASG_KEYBOARD_HANDLER_MQH
