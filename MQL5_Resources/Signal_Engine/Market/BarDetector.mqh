//+------------------------------------------------------------------+
//| BarDetector.mqh                                                   |
//| Closed-bar boundary detection per symbol and timeframe             |
//+------------------------------------------------------------------+
#ifndef ASG_BAR_DETECTOR_MQH
#define ASG_BAR_DETECTOR_MQH

#include "../Core/Types.mqh"

struct SBarSlot
  {
   string                  symbol;
   ENUM_TIMEFRAMES         timeframe;
   datetime                last_bar_time;
   bool                    seeded;
  };

class CBarDetector
  {
private:
   SBarSlot                m_slots[];

   int                     FindSlot(const string symbol, const ENUM_TIMEFRAMES timeframe) const
     {
      for(int index = 0; index < ArraySize(m_slots); index++)
        {
         if(m_slots[index].symbol == symbol && m_slots[index].timeframe == timeframe)
            return index;
        }
      return -1;
     }

public:
                        CBarDetector(void)
     {
      ArrayResize(m_slots, 0);
     }

   bool                    IsNewBar(const string symbol, const ENUM_TIMEFRAMES timeframe)
     {
      long last_bar = 0;
      if(!SeriesInfoInteger(symbol, timeframe, SERIES_LASTBAR_DATE, last_bar))
         return false;
      datetime last_bar_time = (datetime)last_bar;
      int index = FindSlot(symbol, timeframe);
      if(index < 0)
        {
         int count = ArraySize(m_slots);
         ArrayResize(m_slots, count + 1);
         m_slots[count].symbol = symbol;
         m_slots[count].timeframe = timeframe;
         m_slots[count].last_bar_time = last_bar_time;
         m_slots[count].seeded = true;
         return false;
        }
      if(!m_slots[index].seeded)
        {
         m_slots[index].seeded = true;
         m_slots[index].last_bar_time = last_bar_time;
         return false;
        }
      if(last_bar_time > m_slots[index].last_bar_time)
        {
         m_slots[index].last_bar_time = last_bar_time;
         return true;
        }
      if(last_bar_time < m_slots[index].last_bar_time)
         m_slots[index].last_bar_time = last_bar_time;
      return false;
     }

   datetime                LastBarTime(const string symbol, const ENUM_TIMEFRAMES timeframe) const
     {
      int index = FindSlot(symbol, timeframe);
      if(index < 0)
         return 0;
      return m_slots[index].last_bar_time;
     }

   void                    Clear(void)
     {
      ArrayResize(m_slots, 0);
     }
  };

#endif // ASG_BAR_DETECTOR_MQH
