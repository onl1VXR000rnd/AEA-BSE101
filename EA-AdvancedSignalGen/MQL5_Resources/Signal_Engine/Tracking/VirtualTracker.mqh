//+------------------------------------------------------------------+
//| VirtualTracker.mqh                                                |
//| Virtual outcome simulation for TP1 and TP2 models (no orders)     |
//+------------------------------------------------------------------+
#ifndef ASG_VIRTUAL_TRACKER_MQH
#define ASG_VIRTUAL_TRACKER_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "../Config/StylePresets.mqh"

struct STrackRecord
  {
   ulong                   id;
   string                  symbol;
   ENUM_TIMEFRAMES         timeframe;
   ENUM_ASG_PROFILE        profile;
   ENUM_ASG_STRATEGY       strategy;
   ENUM_ASG_STYLE          style;
   ENUM_ASG_SESSION        session;
   ENUM_ASG_ORIGIN         origin;
   ENUM_ASG_DIRECTION      direction;
   ENUM_ASG_GRADE          grade;
   ENUM_ASG_REJECT_REASON  reject_reason;
   int                     score;
   int                     tags;
   bool                    smc_enabled;
   int                     mod_smc;
   string                  smc_summary;
   double                  signal_entry;
   double                  sl;
   double                  tp1;
   double                  tp2;
   double                  cost_r;
   double                  atr;
   datetime                bar_time;
   datetime                bar_time_utc;
   bool                    entered;
   double                  fill_price;
   datetime                fill_time;
   double                  risk_distance;
   double                  commission_r;
   bool                    closed_tp1;
   bool                    closed_tp2;
   bool                    tp1_hit;
   double                  result_tp1_r;
   double                  result_tp2_r;
   double                  tp1_r;
   double                  tp2_r;
   double                  mfe_r;
   double                  mae_r;
   bool                    spread_stop;
   ENUM_ASG_SIGNAL_STATUS  close_status;
   int                     bars_held;
   datetime                last_bar_time;
  };

class CVirtualTracker
  {
private:
   STrackRecord            m_records[];
   int                     m_tf_seconds;

   static double           NetCostR(const STrackRecord &record)
     {
      double commission = record.commission_r;
      return (commission > 0.0) ? commission : 0.0;
     }

   static double           PriceToR(const STrackRecord &record, const double price)
     {
      if(record.risk_distance <= 0.0)
         return 0.0;
      if(record.direction == ASG_DIRECTION_BUY)
         return (price - record.fill_price) / record.risk_distance;
      return (record.fill_price - price) / record.risk_distance;
     }

   static void             UpdateExcursions(STrackRecord &record, const double bid, const double ask)
     {
      double mid = (bid + ask) * 0.5;
      double favorable = (record.direction == ASG_DIRECTION_BUY) ? bid : ask;
      double adverse = (record.direction == ASG_DIRECTION_BUY) ? bid : ask;
      double r_high = PriceToR(record, favorable);
      double r_low = PriceToR(record, adverse);
      if(r_high > record.mfe_r)
         record.mfe_r = r_high;
      if(r_low < record.mae_r)
         record.mae_r = r_low;
      if(record.direction == ASG_DIRECTION_BUY && bid <= record.sl && mid > record.sl)
         record.spread_stop = true;
      if(record.direction == ASG_DIRECTION_SELL && ask >= record.sl && mid < record.sl)
         record.spread_stop = true;
     }

public:
                        CVirtualTracker(void)
     {
      m_tf_seconds = 60;
      ArrayResize(m_records, 0);
     }

   void                    Reset(void)
     {
      ArrayResize(m_records, 0);
     }

   int                     ActiveCount(void) const { return ArraySize(m_records); }

   static STrackRecord     FromSignal(const SSignal &signal)
     {
      STrackRecord record;
      record.id = signal.id;
      record.symbol = signal.symbol;
      record.timeframe = signal.timeframe;
      record.profile = signal.profile;
      record.strategy = signal.strategy;
      record.style = signal.style;
      record.session = signal.session;
      record.origin = signal.origin;
      record.direction = signal.direction;
      record.grade = signal.grade;
      record.reject_reason = signal.reject_reason;
      record.score = signal.score;
      record.tags = signal.tags;
      record.smc_enabled = signal.smc_enabled;
      record.mod_smc = signal.mod_smc;
      record.smc_summary = signal.smc_summary;
      record.smc_enabled = signal.smc_enabled;
      record.signal_entry = signal.entry;
      record.sl = signal.sl;
      record.tp1 = signal.tp1;
      record.tp2 = signal.tp2;
      record.cost_r = signal.cost_r;
      record.atr = signal.atr;
      record.bar_time = signal.bar_time;
      record.bar_time_utc = signal.bar_time_utc;
      record.entered = false;
      record.fill_price = 0.0;
      record.fill_time = 0;
      record.risk_distance = 0.0;
      record.commission_r = 0.0;
      record.closed_tp1 = false;
      record.closed_tp2 = false;
      record.tp1_hit = false;
      record.result_tp1_r = 0.0;
      record.result_tp2_r = 0.0;
      record.tp1_r = 0.0;
      record.tp2_r = 0.0;
      record.mfe_r = 0.0;
      record.mae_r = 0.0;
      record.spread_stop = false;
      record.bars_held = 0;
      record.last_bar_time = signal.bar_time;
      return record;
     }

   bool                    Add(const SSignal &signal)
     {
      if(signal.direction == ASG_DIRECTION_NONE)
         return false;
      int count = ArraySize(m_records);
      if(count >= ASG_TRACKER_MAX_ACTIVE)
         return false;
      for(int i = 0; i < count; i++)
        {
         if(signal.id != 0)
           {
            if(m_records[i].id == signal.id)
               return false;
           }
         else if(m_records[i].origin == signal.origin && m_records[i].profile == signal.profile &&
                 m_records[i].bar_time == signal.bar_time && m_records[i].strategy == signal.strategy)
            return false;
        }
      ArrayResize(m_records, count + 1);
      m_records[count] = FromSignal(signal);
      return true;
     }

   int                     Update(const string symbol, const datetime bar_time, const double bid,
                                  const double ask, const ENUM_TIMEFRAMES timeframe,
                                  STrackRecord &closed[])
     {
      int tf_seconds = PeriodSeconds(timeframe);
      if(tf_seconds <= 0)
         tf_seconds = 60;
      int closed_count = 0;
      for(int i = ArraySize(m_records) - 1; i >= 0; i--)
        {
         STrackRecord record = m_records[i];
         if(record.symbol != symbol)
            continue;
         if(bar_time != record.last_bar_time && record.entered)
           {
            record.bars_held++;
            record.last_bar_time = bar_time;
           }
         if(!record.entered)
           {
            if(bar_time <= record.bar_time)
               continue;
            record.fill_price = (record.direction == ASG_DIRECTION_BUY) ? ask : bid;
            record.fill_time = bar_time;
            record.risk_distance = (record.direction == ASG_DIRECTION_BUY) ?
                                   (record.fill_price - record.sl) : (record.sl - record.fill_price);
            if(record.risk_distance <= 0.0)
              {
               RemoveAt(i);
               continue;
              }
            double spread_r = (ask - bid) / record.risk_distance;
            record.commission_r = record.cost_r - spread_r;
            if(record.commission_r < 0.0)
               record.commission_r = 0.0;
            record.entered = true;
           }

         UpdateExcursions(record, bid, ask);
         double net_cost = NetCostR(record);
         bool hit_sl = (record.direction == ASG_DIRECTION_BUY) ? (bid <= record.sl) :
                       (ask >= record.sl);
         bool hit_tp1 = (record.direction == ASG_DIRECTION_BUY) ? (bid >= record.tp1) :
                        (ask <= record.tp1);
         bool hit_tp2 = (record.direction == ASG_DIRECTION_BUY) ? (bid >= record.tp2) :
                        (ask <= record.tp2);
         int max_bars = CStylePresets::Get(record.style).time_stop_bars;
         bool time_stop = (max_bars > 0 && record.bars_held >= max_bars);

         if(hit_sl && !record.tp1_hit)
           {
            record.result_tp1_r = -1.0 - net_cost;
            record.result_tp2_r = -1.0 - net_cost;
            record.closed_tp1 = true;
            record.closed_tp2 = true;
            record.close_status = ASG_SIGNAL_SL_HIT;
            closed_count = AppendClosed(closed, closed_count, record);
            RemoveAt(i);
            continue;
           }
         if(hit_tp1 && !record.tp1_hit)
           {
            record.tp1_hit = true;
            record.tp1_r = PriceToR(record, record.tp1) - net_cost;
            if(record.result_tp1_r == 0.0 && !record.closed_tp1)
              {
               record.result_tp1_r = record.tp1_r;
               record.closed_tp1 = true;
              }
           }
         if(hit_tp2 && record.tp1_hit)
           {
            double rest = PriceToR(record, record.tp2) - net_cost;
            record.result_tp2_r = 0.5 * record.tp1_r + 0.5 * rest;
            record.closed_tp2 = true;
            record.close_status = ASG_SIGNAL_TP2_HIT;
            closed_count = AppendClosed(closed, closed_count, record);
            RemoveAt(i);
            continue;
           }
         if(record.tp1_hit && hit_sl)
           {
            record.result_tp2_r = 0.5 * record.tp1_r;
            record.closed_tp2 = true;
            record.close_status = ASG_SIGNAL_TP1_HIT;
            closed_count = AppendClosed(closed, closed_count, record);
            RemoveAt(i);
            continue;
           }
         if(time_stop)
           {
            double mark = (record.direction == ASG_DIRECTION_BUY) ? bid : ask;
            double end_r = PriceToR(record, mark) - net_cost;
            if(!record.closed_tp1)
              {
               record.result_tp1_r = end_r;
               record.closed_tp1 = true;
              }
            if(!record.closed_tp2)
              {
               if(record.tp1_hit)
                  record.result_tp2_r = 0.5 * record.tp1_r + 0.5 * end_r;
               else
                  record.result_tp2_r = end_r;
               record.closed_tp2 = true;
              }
            record.close_status = record.tp1_hit ? ASG_SIGNAL_TP1_HIT : ASG_SIGNAL_TIME_STOP;
            closed_count = AppendClosed(closed, closed_count, record);
            RemoveAt(i);
            continue;
           }
         if(record.closed_tp1 && record.closed_tp2)
           {
            closed_count = AppendClosed(closed, closed_count, record);
            RemoveAt(i);
            continue;
           }
         m_records[i] = record;
        }
      return closed_count;
     }

private:
   static int              AppendClosed(STrackRecord &closed[], const int count,
                                       const STrackRecord &record)
     {
      ArrayResize(closed, count + 1);
      closed[count] = record;
      return count + 1;
     }

   void                    RemoveAt(const int index)
     {
      int count = ArraySize(m_records);
      if(index < 0 || index >= count)
         return;
      for(int i = index; i < count - 1; i++)
         m_records[i] = m_records[i + 1];
      ArrayResize(m_records, count - 1);
     }
  };

#endif // ASG_VIRTUAL_TRACKER_MQH
