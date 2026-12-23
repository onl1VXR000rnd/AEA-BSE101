//+------------------------------------------------------------------+
//| PriceStructure.mqh                                                |
//| Swing points, daily/weekly levels and range helpers               |
//+------------------------------------------------------------------+
#ifndef ASG_PRICE_STRUCTURE_MQH
#define ASG_PRICE_STRUCTURE_MQH

#include "../Core/Types.mqh"

class CPriceStructure
  {
public:
   static bool             DayLevels(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                     const int shift, double &high, double &low)
     {
      MqlRates bars[];
      int copied = CopyRates(symbol, timeframe, shift, 1, bars);
      if(copied < 1)
         return false;
      high = bars[0].high;
      low = bars[0].low;
      return (high > low);
     }

   static bool             PreviousDayLevels(const string symbol, double &pdh, double &pdl,
                                             double &day_before_high, double &day_before_low)
     {
      MqlRates bars[];
      int copied = CopyRates(symbol, PERIOD_D1, 1, 2, bars);
      if(copied < 2)
         return false;
      pdh = bars[1].high;
      pdl = bars[1].low;
      day_before_high = bars[0].high;
      day_before_low = bars[0].low;
      return true;
     }

   static bool             PreviousWeekLevels(const string symbol, double &pwh, double &pwl)
     {
      MqlRates bars[];
      int copied = CopyRates(symbol, PERIOD_W1, 1, 1, bars);
      if(copied < 1)
         return false;
      pwh = bars[0].high;
      pwl = bars[0].low;
      return (pwh > pwl);
     }

   static double           AverageDailyRange(const string symbol, const int days)
     {
      MqlRates bars[];
      int wanted = (days > 1) ? days : 1;
      int copied = CopyRates(symbol, PERIOD_D1, 1, wanted, bars);
      if(copied < 1)
         return 0.0;
      double sum = 0.0;
      for(int i = 0; i < copied; i++)
         sum += (bars[i].high - bars[i].low);
      return sum / copied;
     }

   static datetime         DayStartServer(const datetime server_time)
     {
      return server_time - (server_time % 86400);
     }

   // rates[] is chronological; the newest bar is count-1.
   static int              SwingPoints(const MqlRates &rates[], const int count, const int strength,
                                       double &swing_highs[], double &swing_lows[])
     {
      ArrayResize(swing_highs, 0);
      ArrayResize(swing_lows, 0);
      if(count < strength * 2 + 1 || strength < 1)
         return 0;
      int high_count = 0;
      int low_count = 0;
      for(int i = strength; i <= count - 1 - strength; i++)
        {
         bool is_high = true;
         bool is_low = true;
         for(int k = 1; k <= strength; k++)
           {
            if(rates[i].high <= rates[i - k].high || rates[i].high < rates[i + k].high)
               is_high = false;
            if(rates[i].low >= rates[i - k].low || rates[i].low > rates[i + k].low)
               is_low = false;
           }
         if(is_high)
           {
            ArrayResize(swing_highs, high_count + 1);
            swing_highs[high_count] = rates[i].high;
            high_count++;
           }
         if(is_low)
           {
            ArrayResize(swing_lows, low_count + 1);
            swing_lows[low_count] = rates[i].low;
            low_count++;
           }
        }
      return high_count + low_count;
     }

   static bool             NearestLevels(const MqlRates &rates[], const int count, const int strength,
                                         const double price, double &resistance, double &support)
     {
      double highs[];
      double lows[];
      SwingPoints(rates, count, strength, highs, lows);
      resistance = 0.0;
      support = 0.0;
      for(int i = 0; i < ArraySize(highs); i++)
        {
         if(highs[i] > price && (resistance == 0.0 || highs[i] < resistance))
            resistance = highs[i];
        }
      for(int i = 0; i < ArraySize(lows); i++)
        {
         if(lows[i] < price && (support == 0.0 || lows[i] > support))
            support = lows[i];
        }
      return (resistance > 0.0 || support > 0.0);
     }
  };

#endif // ASG_PRICE_STRUCTURE_MQH
