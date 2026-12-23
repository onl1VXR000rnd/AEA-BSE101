//+------------------------------------------------------------------+
//| IndicatorOverlay.mqh                                              |
//| Toggle chart indicators from HUD checkboxes (own handles only)    |
//+------------------------------------------------------------------+
#ifndef ASG_INDICATOR_OVERLAY_MQH
#define ASG_INDICATOR_OVERLAY_MQH

#include "../Core/Defines.mqh"

class CIndicatorOverlay
  {
private:
   long                    m_chart_id;
   int                     m_handles[6];
   int                     m_subwindow[6];
   string                  m_names[6];
   bool                    m_ready;

   void                    ClearSlot(const int slot)
     {
      if(m_handles[slot] != INVALID_HANDLE)
        {
         IndicatorRelease(m_handles[slot]);
         m_handles[slot] = INVALID_HANDLE;
        }
      m_subwindow[slot] = -1;
     }

   void                    RemoveIndicator(const int slot)
     {
      if(!m_ready || m_chart_id <= 0)
         return;
      int total_windows = (int)ChartGetInteger(m_chart_id, CHART_WINDOWS_TOTAL);
      for(int window = 0; window < total_windows; window++)
        {
         int total = (int)ChartIndicatorsTotal(m_chart_id, window);
         for(int index = total - 1; index >= 0; index--)
           {
            string name = ChartIndicatorName(m_chart_id, window, index);
            if(StringLen(m_names[slot]) > 0 && name == m_names[slot])
               ChartIndicatorDelete(m_chart_id, window, name);
           }
        }
      ClearSlot(slot);
     }

   int                     CreateHandle(const int slot, const string symbol, const ENUM_TIMEFRAMES tf)
     {
      if(slot == 0)
         return iMA(symbol, tf, 20, 0, MODE_EMA, PRICE_CLOSE);
      if(slot == 1)
         return iBands(symbol, tf, 20, 0, 2.0, PRICE_CLOSE);
      if(slot == 2)
         return iMA(symbol, tf, 20, 0, MODE_SMA, PRICE_CLOSE);
      if(slot == 3)
         return iRSI(symbol, tf, 14, PRICE_CLOSE);
      if(slot == 4)
         return iMACD(symbol, tf, 12, 26, 9, PRICE_CLOSE);
      return iADX(symbol, tf, 14);
     }

   void                    AddIndicator(const int slot, const string symbol, const ENUM_TIMEFRAMES tf)
     {
      if(!m_ready || m_chart_id <= 0)
         return;
      int handle = CreateHandle(slot, symbol, tf);
      if(handle == INVALID_HANDLE)
         return;
      int window = 0;
      if(slot == 3 || slot == 4 || slot == 5)
         window = (int)ChartGetInteger(m_chart_id, CHART_WINDOWS_TOTAL);
      if(!ChartIndicatorAdd(m_chart_id, window, handle))
        {
         IndicatorRelease(handle);
         return;
        }
      m_handles[slot] = handle;
      m_subwindow[slot] = window;
      m_names[slot] = "";
      int total = (int)ChartIndicatorsTotal(m_chart_id, window);
      if(total > 0)
         m_names[slot] = ChartIndicatorName(m_chart_id, window, total - 1);
     }

public:
                        CIndicatorOverlay(void)
     {
      m_chart_id = 0;
      m_ready = false;
      for(int i = 0; i < 6; i++)
        {
         m_handles[i] = INVALID_HANDLE;
         m_subwindow[i] = -1;
         m_names[i] = "";
        }
     }

   void                    Init(const long chart_id)
     {
      m_chart_id = chart_id;
      m_ready = (chart_id > 0);
      for(int i = 0; i < 6; i++)
        {
         m_handles[i] = INVALID_HANDLE;
         m_subwindow[i] = -1;
         m_names[i] = "";
        }
     }

   void                    Deinit(void)
     {
      for(int i = 0; i < 6; i++)
         RemoveIndicator(i);
      m_ready = false;
     }

   void                    Sync(const string symbol, const ENUM_TIMEFRAMES timeframe, const int mask)
     {
      if(!m_ready || StringLen(symbol) == 0)
         return;
      for(int slot = 0; slot < 6; slot++)
        {
         bool wanted = ((mask & (1 << slot)) != 0);
         bool present = (m_handles[slot] != INVALID_HANDLE);
         if(wanted && !present)
            AddIndicator(slot, symbol, timeframe);
         else if(!wanted && present)
            RemoveIndicator(slot);
        }
     }
  };

#endif // ASG_INDICATOR_OVERLAY_MQH
