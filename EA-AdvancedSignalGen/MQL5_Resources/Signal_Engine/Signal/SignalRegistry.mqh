//+------------------------------------------------------------------+
//| SignalRegistry.mqh                                                |
//| In-memory signal store and duplicate / cooldown guards            |
//+------------------------------------------------------------------+
#ifndef ASG_SIGNAL_REGISTRY_MQH
#define ASG_SIGNAL_REGISTRY_MQH

#include "../Core/Types.mqh"

class CSignalRegistry
  {
private:
   SSignal                 m_signals[];
   ulong                   m_next_id;
   int                     m_capacity;
   int                     m_count;

public:
                        CSignalRegistry(void)
     {
      m_next_id = 1000;
      m_capacity = 300;
      m_count = 0;
      ArrayResize(m_signals, 0);
     }

   void                    Init(const int capacity)
     {
      m_capacity = (capacity > 0) ? capacity : 300;
      Reset();
     }

   void                    Reset(void)
     {
      m_next_id = 1000;
      m_count = 0;
      ArrayResize(m_signals, 0);
     }

   int                     Count(void) const { return m_count; }

   bool                    Get(const int index, SSignal &signal) const
     {
      if(index < 0 || index >= m_count)
         return false;
      signal = m_signals[index];
      return true;
     }

   bool                    HasDuplicate(const string symbol, const ENUM_ASG_PROFILE profile,
                                         const datetime bar_time, const ENUM_ASG_DIRECTION direction) const
     {
      for(int i = m_count - 1; i >= 0; i--)
        {
         if(m_signals[i].symbol == symbol && m_signals[i].profile == profile &&
            m_signals[i].bar_time == bar_time && m_signals[i].direction == direction)
            return true;
        }
      return false;
     }

   int                     CountInPullback(const string symbol, const ENUM_ASG_PROFILE profile,
                                           const datetime pullback_token) const
     {
      if(pullback_token == 0)
         return 0;
      int total = 0;
      for(int i = m_count - 1; i >= 0; i--)
        {
         if(m_signals[i].symbol == symbol && m_signals[i].profile == profile &&
            m_signals[i].pullback_token == pullback_token)
            total++;
        }
      return total;
     }

   int                     BarsSinceSameDirection(const string symbol, const ENUM_ASG_PROFILE profile,
                                                  const ENUM_ASG_DIRECTION direction,
                                                  const datetime current_bar_time,
                                                  const int tf_seconds) const
     {
      if(tf_seconds <= 0)
         return 9999;
      int minimum = 9999;
      for(int i = m_count - 1; i >= 0; i--)
        {
         if(m_signals[i].symbol != symbol || m_signals[i].profile != profile ||
            m_signals[i].direction != direction)
            continue;
         int bars = (int)((current_bar_time - m_signals[i].bar_time) / tf_seconds);
         if(bars < minimum)
            minimum = bars;
        }
      return minimum;
     }

   bool                    HasActiveOpposite(const string symbol, const ENUM_ASG_DIRECTION direction,
                                             const datetime current_bar_time,
                                             const int tf_seconds, const int window_bars) const
     {
      if(tf_seconds <= 0 || direction == ASG_DIRECTION_NONE)
         return false;
      ENUM_ASG_DIRECTION opposite = (direction == ASG_DIRECTION_BUY) ?
                                    ASG_DIRECTION_SELL : ASG_DIRECTION_BUY;
      for(int i = m_count - 1; i >= 0; i--)
        {
         if(m_signals[i].symbol != symbol || m_signals[i].direction != opposite)
            continue;
         int bars = (int)((current_bar_time - m_signals[i].bar_time) / tf_seconds);
         if(bars >= 0 && bars <= window_bars)
            return true;
        }
      return false;
     }

   bool                    HasActiveSameDirection(const string symbol, const ENUM_ASG_DIRECTION direction) const
     {
      for(int i = m_count - 1; i >= 0; i--)
        {
         if(m_signals[i].symbol != symbol || m_signals[i].direction != direction)
            continue;
         ENUM_ASG_SIGNAL_STATUS status = m_signals[i].status;
         if(status == ASG_SIGNAL_WAIT || status == ASG_SIGNAL_SETUP ||
            status == ASG_SIGNAL_CONFIRMED || status == ASG_SIGNAL_ACTIVE ||
            status == ASG_SIGNAL_TP1_HIT)
            return true;
        }
      return false;
     }

   int                     CountSameDirectionSince(const string symbol, const ENUM_ASG_PROFILE profile,
                                                   const ENUM_ASG_DIRECTION direction,
                                                   const datetime since_time) const
     {
      int total = 0;
      for(int i = m_count - 1; i >= 0; i--)
        {
         if(m_signals[i].symbol == symbol && m_signals[i].profile == profile &&
            m_signals[i].direction == direction && m_signals[i].bar_time >= since_time)
            total++;
        }
      return total;
     }

   int                     Add(SSignal &signal)
     {
      if(signal.id == 0)
        {
         m_next_id++;
         signal.id = m_next_id;
        }
      if(m_count >= m_capacity)
        {
         int drop = m_count - m_capacity + 1;
         for(int i = drop; i < m_count; i++)
            m_signals[i - drop] = m_signals[i];
         m_count -= drop;
         ArrayResize(m_signals, m_count);
        }
      ArrayResize(m_signals, m_count + 1);
      m_signals[m_count] = signal;
      m_count++;
      return m_count - 1;
     }

   string                  FormatId(const ulong id) const
     {
      string text = IntegerToString((long)id);
      while(StringLen(text) < 4)
         text = "0" + text;
      return text;
     }

   void                    MarkResult(const ulong id, const ENUM_ASG_SIGNAL_STATUS status,
                                      const double result_tp1_r, const double result_tp2_r,
                                      const double mfe_r, const double mae_r)
     {
      for(int i = m_count - 1; i >= 0; i--)
        {
         if(m_signals[i].id != id)
            continue;
         m_signals[i].status = status;
         m_signals[i].result_tp1_r = result_tp1_r;
         m_signals[i].result_tp2_r = result_tp2_r;
         m_signals[i].mfe_r = mfe_r;
         m_signals[i].mae_r = mae_r;
         return;
        }
     }
  };

#endif // ASG_SIGNAL_REGISTRY_MQH
