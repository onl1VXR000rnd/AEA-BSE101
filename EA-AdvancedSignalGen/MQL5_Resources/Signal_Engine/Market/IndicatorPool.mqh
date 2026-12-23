//+------------------------------------------------------------------+
//| IndicatorPool.mqh                                                 |
//| Shared, checked indicator handles for signal and bias timeframes  |
//+------------------------------------------------------------------+
#ifndef ASG_INDICATOR_POOL_MQH
#define ASG_INDICATOR_POOL_MQH

#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"

struct SIndicatorSlot
  {
   ENUM_ASG_INDICATOR      kind;
   string                  key;
   string                  symbol;
   ENUM_TIMEFRAMES         timeframe;
   int                     period;
   int                     aux1;
   int                     aux2;
   int                     aux3;
   int                     handle;
   int                     last_error;
   int                     read_count;
   int                     failure_count;
  };

class CIndicatorPool
  {
private:
   SIndicatorSlot          m_slots[];
   CLogger                 *m_logger;
   int                     m_failure_count;

   int                     BuildKey(const ENUM_ASG_INDICATOR kind, const string symbol,
                                    const ENUM_TIMEFRAMES timeframe, const int period,
                                    const int aux1, const int aux2, const int aux3) const
     {
      return StringFormat("%d|%s|%d|%d|%d|%d|%d", (int)kind, symbol, (int)timeframe,
                          period, aux1, aux2, aux3);
     }

   int                     FindSlot(const string key) const
     {
      for(int index = 0; index < ArraySize(m_slots); index++)
        {
         if(m_slots[index].key == key)
            return index;
        }
      return -1;
     }

   int                     CreateHandle(const ENUM_ASG_INDICATOR kind, const string symbol,
                                        const ENUM_TIMEFRAMES timeframe, const int period,
                                        const int aux1, const int aux2, const int aux3)
     {
      if(kind == ASG_IND_EMA)
         return iMA(symbol, timeframe, period, 0, MODE_EMA, PRICE_CLOSE);
      if(kind == ASG_IND_ATR)
         return iATR(symbol, timeframe, period);
      if(kind == ASG_IND_ADX)
         return iADX(symbol, timeframe, period);
      if(kind == ASG_IND_RSI)
         return iRSI(symbol, timeframe, period, PRICE_CLOSE);
      if(kind == ASG_IND_BANDS)
        {
         double deviation = (double)aux1 / 10.0;
         return iBands(symbol, timeframe, period, 0, deviation, PRICE_CLOSE);
        }
      if(kind == ASG_IND_MACD)
         return iMACD(symbol, timeframe, aux1, aux2, aux3, PRICE_CLOSE);
      return INVALID_HANDLE;
     }

   int                     GetOrCreate(const ENUM_ASG_INDICATOR kind, const string symbol,
                                       const ENUM_TIMEFRAMES timeframe, const int period,
                                       const int aux1, const int aux2, const int aux3)
     {
      string key = BuildKey(kind, symbol, timeframe, period, aux1, aux2, aux3);
      int existing = FindSlot(key);
      if(existing >= 0)
         return m_slots[existing].handle;

      int handle = CreateHandle(kind, symbol, timeframe, period, aux1, aux2, aux3);
      int count = ArraySize(m_slots);
      ArrayResize(m_slots, count + 1);
      m_slots[count].kind = kind;
      m_slots[count].key = key;
      m_slots[count].symbol = symbol;
      m_slots[count].timeframe = timeframe;
      m_slots[count].period = period;
      m_slots[count].aux1 = aux1;
      m_slots[count].aux2 = aux2;
      m_slots[count].aux3 = aux3;
      m_slots[count].handle = handle;
      m_slots[count].last_error = 0;
      m_slots[count].read_count = 0;
      m_slots[count].failure_count = 0;

      if(handle == INVALID_HANDLE && m_logger != NULL)
         m_logger->Error(StringFormat("Indicator handle failed: %s, code %d",
                                      key, GetLastError()));
      return handle;
     }

   bool                    ReadValue(const ENUM_ASG_INDICATOR kind, const string symbol,
                                     const ENUM_TIMEFRAMES timeframe, const int period,
                                     const int aux1, const int aux2, const int aux3,
                                     const int buffer_index, const int shift, double &value)
     {
      string key = BuildKey(kind, symbol, timeframe, period, aux1, aux2, aux3);
      int slot_index = FindSlot(key);
      int handle = (slot_index >= 0) ? m_slots[slot_index].handle :
                    GetOrCreate(kind, symbol, timeframe, period, aux1, aux2, aux3);
      slot_index = FindSlot(key);
      if(handle == INVALID_HANDLE || slot_index < 0)
        {
         value = 0.0;
         return false;
        }

      double buffer[];
      ResetLastError();
      int copied = CopyBuffer(handle, buffer_index, shift, 1, buffer);
      m_slots[slot_index].read_count++;
      if(copied != 1 || ArraySize(buffer) < 1)
        {
         int error_code = GetLastError();
         m_slots[slot_index].failure_count++;
         m_failure_count++;
         if(m_slots[slot_index].last_error != error_code && m_logger != NULL)
           {
            m_logger->Warn(StringFormat("CopyBuffer failed, code %d (%s)", error_code, key));
            m_slots[slot_index].last_error = error_code;
           }
         value = 0.0;
         return false;
        }

      m_slots[slot_index].last_error = 0;
      value = buffer[0];
      return true;
     }

public:
                        CIndicatorPool(void)
     {
      m_logger = NULL;
      m_failure_count = 0;
     }

   void                    Init(CLogger *logger)
     {
      m_logger = logger;
      m_failure_count = 0;
      ArrayResize(m_slots, 0);
     }

   int                     HandleOf(const ENUM_ASG_INDICATOR kind, const string symbol,
                                    const ENUM_TIMEFRAMES timeframe, const int period,
                                    const int aux1, const int aux2, const int aux3)
     {
      return GetOrCreate(kind, symbol, timeframe, period, aux1, aux2, aux3);
     }

   bool                    ReadSeries(const ENUM_ASG_INDICATOR kind, const string symbol,
                                      const ENUM_TIMEFRAMES timeframe, const int period,
                                      const int aux1, const int aux2, const int aux3,
                                      const int buffer_index, const int start, const int count,
                                      double &values[])
     {
      string key = BuildKey(kind, symbol, timeframe, period, aux1, aux2, aux3);
      int slot_index = FindSlot(key);
      int handle = (slot_index >= 0) ? m_slots[slot_index].handle :
                    GetOrCreate(kind, symbol, timeframe, period, aux1, aux2, aux3);
      slot_index = FindSlot(key);
      if(handle == INVALID_HANDLE || slot_index < 0 || count <= 0)
         return false;

      ResetLastError();
      int copied = CopyBuffer(handle, buffer_index, start, count, values);
      m_slots[slot_index].read_count++;
      if(copied != count)
        {
         int error_code = GetLastError();
         m_slots[slot_index].failure_count++;
         m_failure_count++;
         if(m_slots[slot_index].last_error != error_code && m_logger != NULL)
           {
            m_logger->Warn(StringFormat("CopyBuffer series failed, code %d (%s)", error_code, key));
            m_slots[slot_index].last_error = error_code;
           }
         return false;
        }
      m_slots[slot_index].last_error = 0;
      return true;
     }

   bool                    ReadEmaSeries(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                         const int period, const int start, const int count,
                                         double &values[])
     {
      return ReadSeries(ASG_IND_EMA, symbol, timeframe, period, 0, 0, 0, 0, start, count, values);
     }

   bool                    ReadAtrSeries(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                         const int period, const int start, const int count,
                                         double &values[])
     {
      return ReadSeries(ASG_IND_ATR, symbol, timeframe, period, 0, 0, 0, 0, start, count, values);
     }

   bool                    ReadAdxSeries(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                         const int period, const int start, const int count,
                                         double &values[])
     {
      return ReadSeries(ASG_IND_ADX, symbol, timeframe, period, 0, 0, 0, 0, start, count, values);
     }

   bool                    ReadEma(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                   const int period, const int shift, double &value)
     {
      return ReadValue(ASG_IND_EMA, symbol, timeframe, period, 0, 0, 0, 0, shift, value);
     }

   bool                    ReadAtr(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                   const int period, const int shift, double &value)
     {
      return ReadValue(ASG_IND_ATR, symbol, timeframe, period, 0, 0, 0, 0, shift, value);
     }

   bool                    ReadAdx(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                   const int period, const int shift, double &value)
     {
      return ReadValue(ASG_IND_ADX, symbol, timeframe, period, 0, 0, 0, 0, shift, value);
     }

   bool                    ReadRsi(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                   const int period, const int shift, double &value)
     {
      return ReadValue(ASG_IND_RSI, symbol, timeframe, period, 0, 0, 0, 0, shift, value);
     }

   bool                    ReadMacd(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                    const int fast_ema, const int slow_ema, const int signal_ema,
                                    const int buffer_index, const int shift, double &value)
     {
      return ReadValue(ASG_IND_MACD, symbol, timeframe, 0, fast_ema, slow_ema, signal_ema,
                       buffer_index, shift, value);
     }

   bool                    ReadBands(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                     const int period, const double deviation,
                                     const int buffer_index, const int shift, double &value)
     {
      int deviation_tenths = (int)MathRound(deviation * 10.0);
      return ReadValue(ASG_IND_BANDS, symbol, timeframe, period, deviation_tenths, 0, 0,
                       buffer_index, shift, value);
     }

   bool                    Prepare(const string symbol, const ENUM_TIMEFRAMES signal_tf,
                                   const ENUM_TIMEFRAMES bias_tf)
     {
      int handles[10];
      handles[0] = GetOrCreate(ASG_IND_EMA, symbol, signal_tf, 20, 0, 0, 0);
      handles[1] = GetOrCreate(ASG_IND_EMA, symbol, signal_tf, 50, 0, 0, 0);
      handles[2] = GetOrCreate(ASG_IND_EMA, symbol, signal_tf, 200, 0, 0, 0);
      handles[3] = GetOrCreate(ASG_IND_ATR, symbol, signal_tf, 14, 0, 0, 0);
      handles[4] = GetOrCreate(ASG_IND_ADX, symbol, signal_tf, 14, 0, 0, 0);
      handles[5] = GetOrCreate(ASG_IND_RSI, symbol, signal_tf, 14, 0, 0, 0);
      handles[6] = GetOrCreate(ASG_IND_BANDS, symbol, signal_tf, 20, 20, 0, 0);
      handles[7] = GetOrCreate(ASG_IND_MACD, symbol, signal_tf, 0, 12, 26, 9);
      handles[8] = GetOrCreate(ASG_IND_EMA, symbol, bias_tf, 200, 0, 0, 0);
      handles[9] = GetOrCreate(ASG_IND_ATR, symbol, bias_tf, 14, 0, 0, 0);
      for(int index = 0; index < ArraySize(handles); index++)
        {
         if(handles[index] == INVALID_HANDLE)
            return false;
        }
      return true;
     }

   void                    ReleaseAll(void)
     {
      for(int index = 0; index < ArraySize(m_slots); index++)
        {
         if(m_slots[index].handle != INVALID_HANDLE)
            IndicatorRelease(m_slots[index].handle);
        }
      ArrayResize(m_slots, 0);
      m_failure_count = 0;
     }

   int                     HandleCount(void) const
     {
      int count = 0;
      for(int index = 0; index < ArraySize(m_slots); index++)
        {
         if(m_slots[index].handle != INVALID_HANDLE)
            count++;
        }
      return count;
     }

   int                     FailureCount(void) const
     {
      return m_failure_count;
     }
  };

#endif // ASG_INDICATOR_POOL_MQH
