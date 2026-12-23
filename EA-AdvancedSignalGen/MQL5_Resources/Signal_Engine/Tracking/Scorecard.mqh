//+------------------------------------------------------------------+
//| Scorecard.mqh                                                     |
//| Result aggregation per profile, session, strategy, style and view |
//+------------------------------------------------------------------+
#ifndef ASG_SCORECARD_MQH
#define ASG_SCORECARD_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "VirtualTracker.mqh"

struct SStatsBucket
  {
   int                     count;
   int                     wins;
   double                  gross_profit;
   double                  gross_loss;
   double                  sum_r;
   double                  sum_tp2_r;
   double                  equity;
   double                  peak;
   double                  max_dd;
   int                     lose_streak;
   int                     max_lose_streak;
   double                  sum_mfe;
   double                  sum_mae;
   double                  sum_cost;
   int                     closed_by_sl;
   int                     closed_by_tp;
   double                  last50[50];
   int                     last50_count;
   int                     last50_next;
  };

struct SScoreMetrics
  {
   int                     count;
   double                  win_pct;
   double                  profit_factor;
   double                  expectancy_r;
   double                  tp2_expectancy_r;
   double                  max_dd_r;
   int                     max_lose_streak;
   double                  avg_mfe_r;
   double                  avg_mae_r;
   double                  last50_expectancy_r;
   double                  wilson_low;
   double                  wilson_high;
   double                  avg_cost_r;
   bool                    low_sample;
   bool                    weak_last50;
  };

class CScorecard
  {
private:
   SStatsBucket            m_overall;
   SStatsBucket            m_profile[ASG_PROFILE_COUNT];
   SStatsBucket            m_session[ASG_SESSION_COUNT];
   SStatsBucket            m_strategy[ASG_STRATEGY_COUNT];
   SStatsBucket            m_style[ASG_STYLE_COUNT];
   SStatsBucket            m_view[ASG_VIEW_COUNT];

   static void             ClearBucket(SStatsBucket &bucket)
     {
      bucket.count = 0;
      bucket.wins = 0;
      bucket.gross_profit = 0.0;
      bucket.gross_loss = 0.0;
      bucket.sum_r = 0.0;
      bucket.sum_tp2_r = 0.0;
      bucket.equity = 0.0;
      bucket.peak = 0.0;
      bucket.max_dd = 0.0;
      bucket.lose_streak = 0;
      bucket.max_lose_streak = 0;
      bucket.sum_mfe = 0.0;
      bucket.sum_mae = 0.0;
      bucket.sum_cost = 0.0;
      bucket.closed_by_sl = 0;
      bucket.closed_by_tp = 0;
      bucket.last50_count = 0;
      bucket.last50_next = 0;
      for(int i = 0; i < 50; i++)
         bucket.last50[i] = 0.0;
     }

   static void             Push(SStatsBucket &bucket, const STrackRecord &record,
                                const double result_r, const double result_tp2_r)
     {
      if(result_r == 0.0 && !record.closed_tp1)
         return;
      bucket.count++;
      bool win = (result_r > 0.0);
      if(win)
        {
         bucket.wins++;
         bucket.gross_profit += result_r;
         bucket.lose_streak = 0;
         bucket.closed_by_tp++;
        }
      else
        {
         bucket.gross_loss += MathAbs(result_r);
         bucket.lose_streak++;
         if(bucket.lose_streak > bucket.max_lose_streak)
            bucket.max_lose_streak = bucket.lose_streak;
         bucket.closed_by_sl++;
        }
      bucket.sum_r += result_r;
      bucket.sum_tp2_r += result_tp2_r;
      bucket.equity += result_r;
      if(bucket.equity > bucket.peak)
         bucket.peak = bucket.equity;
      double drawdown = bucket.peak - bucket.equity;
      if(drawdown > bucket.max_dd)
         bucket.max_dd = drawdown;
      bucket.sum_mfe += record.mfe_r;
      bucket.sum_mae += record.mae_r;
      bucket.sum_cost += record.cost_r;
      bucket.last50[bucket.last50_next] = result_r;
      bucket.last50_next = (bucket.last50_next + 1) % 50;
      if(bucket.last50_count < 50)
         bucket.last50_count++;
     }

   static double           WilsonLow(const int wins, const int count)
     {
      if(count <= 0)
         return 0.0;
      double n = (double)count;
      double p = (double)wins / n;
      double z = 1.96;
      double denom = 1.0 + (z * z) / n;
      double center = p + (z * z) / (2.0 * n);
      double margin = z * MathSqrt((p * (1.0 - p) + (z * z) / (4.0 * n)) / n);
      return (center - margin) / denom;
     }

   static double           WilsonHigh(const int wins, const int count)
     {
      if(count <= 0)
         return 0.0;
      double n = (double)count;
      double p = (double)wins / n;
      double z = 1.96;
      double denom = 1.0 + (z * z) / n;
      double center = p + (z * z) / (2.0 * n);
      double margin = z * MathSqrt((p * (1.0 - p) + (z * z) / (4.0 * n)) / n);
      return (center + margin) / denom;
     }

   static void             BuildMetrics(const SStatsBucket &bucket, SScoreMetrics &metrics)
     {
      metrics.count = bucket.count;
      metrics.win_pct = (bucket.count > 0) ? (100.0 * bucket.wins / bucket.count) : 0.0;
      metrics.profit_factor = (bucket.gross_loss > 0.0) ?
                              (bucket.gross_profit / bucket.gross_loss) : 0.0;
      metrics.expectancy_r = (bucket.count > 0) ? (bucket.sum_r / bucket.count) : 0.0;
      metrics.tp2_expectancy_r = (bucket.count > 0) ? (bucket.sum_tp2_r / bucket.count) : 0.0;
      metrics.max_dd_r = bucket.max_dd;
      metrics.max_lose_streak = bucket.max_lose_streak;
      metrics.avg_mfe_r = (bucket.count > 0) ? (bucket.sum_mfe / bucket.count) : 0.0;
      metrics.avg_mae_r = (bucket.count > 0) ? (bucket.sum_mae / bucket.count) : 0.0;
      metrics.avg_cost_r = (bucket.count > 0) ? (bucket.sum_cost / bucket.count) : 0.0;
      double last_sum = 0.0;
      for(int i = 0; i < bucket.last50_count; i++)
         last_sum += bucket.last50[i];
      metrics.last50_expectancy_r = (bucket.last50_count > 0) ?
                                    (last_sum / bucket.last50_count) : 0.0;
      metrics.wilson_low = 100.0 * WilsonLow(bucket.wins, bucket.count);
      metrics.wilson_high = 100.0 * WilsonHigh(bucket.wins, bucket.count);
      metrics.low_sample = (bucket.count < ASG_SCORECARD_MIN_SAMPLE);
      metrics.weak_last50 = (bucket.last50_count >= 20 && metrics.last50_expectancy_r < 0.0 &&
                             metrics.expectancy_r >= 0.0);
     }

public:
                        CScorecard(void) { Reset(); }

   void                    Reset(void)
     {
      ClearBucket(m_overall);
      for(int i = 0; i < ASG_PROFILE_COUNT; i++)
         ClearBucket(m_profile[i]);
      for(int i = 0; i < ASG_SESSION_COUNT; i++)
         ClearBucket(m_session[i]);
      for(int i = 0; i < ASG_STRATEGY_COUNT; i++)
         ClearBucket(m_strategy[i]);
      for(int i = 0; i < ASG_STYLE_COUNT; i++)
         ClearBucket(m_style[i]);
      for(int i = 0; i < ASG_VIEW_COUNT; i++)
         ClearBucket(m_view[i]);
     }

   void                    Add(const STrackRecord &record)
     {
      double result_r = record.result_tp1_r;
      if(!record.closed_tp1)
         return;
      double result_tp2 = record.closed_tp2 ? record.result_tp2_r : 0.0;
      Push(m_overall, record, result_r, result_tp2);
      int p = (int)record.profile;
      if(p >= 0 && p < ASG_PROFILE_COUNT)
         Push(m_profile[p], record, result_r, result_tp2);
      int s = (int)record.session;
      if(s >= 0 && s < ASG_SESSION_COUNT)
         Push(m_session[s], record, result_r, result_tp2);
      int st = (int)record.strategy;
      if(st >= 0 && st < ASG_STRATEGY_COUNT)
         Push(m_strategy[st], record, result_r, result_tp2);
      int sy = (int)record.style;
      if(sy >= 0 && sy < ASG_STYLE_COUNT)
         Push(m_style[sy], record, result_r, result_tp2);
      int view = ViewIndex(record);
      if(view >= 0 && view < ASG_VIEW_COUNT)
         Push(m_view[view], record, result_r, result_tp2);
     }

   static int              ViewIndex(const STrackRecord &record)
     {
      if(record.origin == ASG_ORIGIN_SHADOW)
         return 3;
      if(record.origin == ASG_ORIGIN_PARALLEL)
         return 1;
      if(record.origin == ASG_ORIGIN_HIST)
         return 2;
      return 0;
     }

   void                    Overall(SScoreMetrics &metrics) const { BuildMetrics(m_overall, metrics); }

   void                    ByProfile(const ENUM_ASG_PROFILE profile, SScoreMetrics &metrics) const
     {
      int index = (int)profile;
      if(index < 0 || index >= ASG_PROFILE_COUNT)
         return;
      BuildMetrics(m_profile[index], metrics);
     }

   void                    BySession(const ENUM_ASG_SESSION session, SScoreMetrics &metrics) const
     {
      int index = (int)session;
      if(index < 0 || index >= 5)
         return;
      BuildMetrics(m_session[index], metrics);
     }

   void                    ByView(const int view_index, SScoreMetrics &metrics) const
     {
      if(view_index < 0 || view_index >= 4)
         return;
      BuildMetrics(m_view[view_index], metrics);
     }

   void                    ByStrategy(const ENUM_ASG_STRATEGY strategy, SScoreMetrics &metrics) const
     {
      int index = (int)strategy;
      if(index < 0 || index >= ASG_STRATEGY_COUNT)
         return;
      BuildMetrics(m_strategy[index], metrics);
     }

   void                    ByStyle(const ENUM_ASG_STYLE style, SScoreMetrics &metrics) const
     {
      int index = (int)style;
      if(index < 0 || index >= ASG_STYLE_COUNT)
         return;
      BuildMetrics(m_style[index], metrics);
     }

   void                    ByProfileAndView(const ENUM_ASG_PROFILE profile, const int view_index,
                                            SScoreMetrics &metrics) const
     {
      if(view_index != 0)
        {
         ByView(view_index, metrics);
         return;
        }
      ByProfile(profile, metrics);
     }
  };

#endif // ASG_SCORECARD_MQH
