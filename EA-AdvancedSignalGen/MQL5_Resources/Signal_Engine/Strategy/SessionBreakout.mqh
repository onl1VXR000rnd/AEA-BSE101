//+------------------------------------------------------------------+
//| SessionBreakout.mqh                                               |
//| S4 Session Breakout: Asia range (FX/metals) or NY open (USTEC)    |
//+------------------------------------------------------------------+
#ifndef ASG_SESSION_BREAKOUT_MQH
#define ASG_SESSION_BREAKOUT_MQH

#include "StrategyBase.mqh"
#include "PriceStructure.mqh"
#include "../Signal/SignalContext.mqh"
#include "../Config/StrategyPresets.mqh"
#include "../Market/TimeService.mqh"

struct SSessionGuard
  {
   datetime                day_start;
   int                     count;
   datetime                last_signal_utc;
  };

class CSessionBreakout : public IStrategy
  {
private:
   SSessionGuard           m_guard[ASG_PROFILE_COUNT][2];
   datetime                m_last_bar_utc[ASG_PROFILE_COUNT];
   long                    m_offset[ASG_PROFILE_COUNT];

   static bool             IsUstec(const CSignalContext &ctx)
     {
      if(StringFind(ctx.canonical, "USTEC") >= 0 || StringFind(ctx.canonical, "NAS") >= 0 ||
         StringFind(ctx.canonical, "US100") >= 0)
         return true;
      return false;
     }

   static int              DirIndex(const ENUM_ASG_DIRECTION direction)
     {
      return (direction == ASG_DIRECTION_BUY) ? 0 : 1;
     }

public:
                        CSessionBreakout(void)
     {
      for(int p = 0; p < ASG_PROFILE_COUNT; p++)
        {
         m_last_bar_utc[p] = 0;
         m_offset[p] = 0;
         for(int d = 0; d < 2; d++)
           {
            m_guard[p][d].day_start = 0;
            m_guard[p][d].count = 0;
            m_guard[p][d].last_signal_utc = 0;
           }
        }
     }

   void                       Reset(void)
     {
      for(int p = 0; p < ASG_PROFILE_COUNT; p++)
        {
         m_last_bar_utc[p] = 0;
         m_offset[p] = 0;
         for(int d = 0; d < 2; d++)
           {
            m_guard[p][d].day_start = 0;
            m_guard[p][d].count = 0;
            m_guard[p][d].last_signal_utc = 0;
           }
        }
     }

   bool                       IsWindowActive(const CSignalContext &ctx,
                                             const ENUM_ASG_PROFILE profile) const
     {
      if(!ctx.ready)
         return false;
      SS4Rules rules = CStrategyPresets::S4(profile);
      bool ustec = IsUstec(ctx);
      int london = CTimeService::LondonOffsetSeconds(ctx.utc_time);
      int newyork = CTimeService::NewYorkOffsetSeconds(ctx.utc_time);
      datetime day_start = ctx.utc_time - (ctx.utc_time % 86400);
      long range_end = 0;
      long window_end = 0;
      if(ustec)
        {
         range_end = (long)day_start + 9 * 3600 + 45 * 60 - newyork;
         window_end = (long)day_start + rules.ustec_window_end_hour * 3600 - newyork;
        }
      else
        {
         range_end = (long)day_start + 8 * 3600 - london;
         window_end = (long)day_start + rules.window_end_london_hour * 3600 - london;
        }
      MqlRates last_bar = ctx.Bar(1);
      if(last_bar.time == 0)
         return false;
      long offset = (long)ctx.server_time - (long)ctx.utc_time;
      long last_utc = (long)last_bar.time - offset;
      return (last_utc >= range_end && last_utc < window_end);
     }

   virtual ENUM_ASG_STRATEGY  Id(void) const override { return ASG_STRATEGY_SESSION_BREAK; }
   virtual string             Name(void) const override { return "S4 Session Breakout"; }

   virtual void               OnSignalEmitted(const ENUM_ASG_PROFILE profile,
                                              const ENUM_ASG_DIRECTION direction) override
     {
      int p = (int)profile;
      if(p < 0 || p >= ASG_PROFILE_COUNT)
         return;
      if(direction != ASG_DIRECTION_BUY && direction != ASG_DIRECTION_SELL)
         return;
      int idx = DirIndex(direction);
      datetime day_start = m_last_bar_utc[p] - (m_last_bar_utc[p] % 86400);
      if(m_guard[p][idx].day_start != day_start)
        {
         m_guard[p][idx].day_start = day_start;
         m_guard[p][idx].count = 0;
         m_guard[p][idx].last_signal_utc = 0;
        }
      m_guard[p][idx].count++;
      m_guard[p][idx].last_signal_utc = m_last_bar_utc[p];
     }

   virtual bool               Evaluate(const CSignalContext &ctx, const ENUM_ASG_PROFILE profile,
                                       const ENUM_ASG_REGIME regime, SSignalCandidate &candidate) override
     {
      if(!ctx.ready)
         return false;
      if(candidate.style == ASG_STYLE_SWING || candidate.style == ASG_STYLE_POSITION)
        {
         candidate.reject_reason = ASG_REJECT_UNSUPPORTED;
         candidate.reject_text = "Session breakout is not available for swing or position style";
         return false;
        }
      bool ustec = IsUstec(ctx);
      if(ustec)
        {
         if(ctx.signal_tf != PERIOD_M5 && ctx.signal_tf != PERIOD_M15)
           {
            candidate.reject_reason = ASG_REJECT_UNSUPPORTED;
            candidate.reject_text = "USTEC session breakout requires M5 or M15";
            return false;
           }
        }
      else if(ctx.signal_tf != PERIOD_M5 && ctx.signal_tf != PERIOD_M15 &&
              ctx.signal_tf != PERIOD_M30)
        {
         candidate.reject_reason = ASG_REJECT_UNSUPPORTED;
         candidate.reject_text = "Session breakout requires M5, M15 or M30";
         return false;
        }
      SS4Rules rules = CStrategyPresets::S4(profile);
      int london = CTimeService::LondonOffsetSeconds(ctx.utc_time);
      int newyork = CTimeService::NewYorkOffsetSeconds(ctx.utc_time);
      datetime day_start = ctx.utc_time - (ctx.utc_time % 86400);
      long range_start = 0;
      long range_end = 0;
      long window_end = 0;
      if(ustec)
        {
         range_start = (long)day_start + 9 * 3600 + 30 * 60 - newyork;
         range_end = range_start + 15 * 60;
         window_end = (long)day_start + rules.ustec_window_end_hour * 3600 - newyork;
        }
      else
        {
         range_start = (long)day_start;
         range_end = (long)day_start + 8 * 3600 - london;
         window_end = (long)day_start + rules.window_end_london_hour * 3600 - london;
        }
      long offset = (long)ctx.server_time - (long)ctx.utc_time;
      int count = ArraySize(ctx.rates);
      double range_high = 0.0;
      double range_low = DBL_MAX;
      bool any = false;
      for(int k = 1; k < count; k++)
        {
         MqlRates bar = ctx.Bar(k);
         if(bar.time == 0)
            continue;
         long bar_utc = (long)bar.time - offset;
         if(bar_utc >= range_start && bar_utc < range_end)
           {
            if(bar.high > range_high)
               range_high = bar.high;
            if(bar.low < range_low)
               range_low = bar.low;
            any = true;
           }
        }
      if(!any || range_low >= DBL_MAX || range_high <= range_low)
        {
         candidate.reject_reason = ASG_REJECT_DATA;
         candidate.reject_text = "Session range is unavailable";
         return false;
        }
      MqlRates last_bar = ctx.Bar(1);
      long last_utc = (long)last_bar.time - offset;
      if(last_utc < range_end || last_utc >= window_end)
        {
         candidate.reject_reason = ASG_REJECT_SESSION;
         candidate.reject_text = "Outside the breakout window";
         return false;
        }
      double range_size = range_high - range_low;
      double adr = CPriceStructure::AverageDailyRange(ctx.symbol, 14);
      double min_ratio = ustec ? rules.ustec_min_ratio : rules.range_min_ratio;
      double max_ratio = ustec ? rules.ustec_max_ratio : rules.range_max_ratio;
      if(adr > 0.0 && (range_size < min_ratio * adr || range_size > max_ratio * adr))
        {
         candidate.reject_reason = ASG_REJECT_STRUCTURE;
         candidate.reject_text = "Session range outside the acceptance band";
         return false;
        }
      double buffer = rules.buffer_atr * ctx.atr;
      ENUM_ASG_DIRECTION direction = ASG_DIRECTION_NONE;
      double edge = 0.0;
      if(last_bar.close > range_high + buffer)
        {
         direction = ASG_DIRECTION_BUY;
         edge = range_high;
        }
      else if(last_bar.close < range_low - buffer)
        {
         direction = ASG_DIRECTION_SELL;
         edge = range_low;
        }
      if(direction == ASG_DIRECTION_NONE)
        {
         candidate.reject_reason = ASG_REJECT_STRUCTURE;
         candidate.reject_text = "No close beyond the session range";
         return false;
        }
      int p = (int)profile;
      if(p < 0 || p >= ASG_PROFILE_COUNT)
         return false;
      m_last_bar_utc[p] = (datetime)last_utc;
      m_offset[p] = offset;
      int idx = DirIndex(direction);
      if(m_guard[p][idx].day_start != day_start)
        {
         m_guard[p][idx].day_start = day_start;
         m_guard[p][idx].count = 0;
         m_guard[p][idx].last_signal_utc = 0;
        }
      if(m_guard[p][idx].count >= rules.max_day)
        {
         candidate.reject_reason = ASG_REJECT_DUPLICATE;
         candidate.reject_text = "Daily session-breakout limit reached for this direction";
         return false;
        }
      if(m_guard[p][idx].count > 0)
        {
         bool returned = false;
         datetime signal_utc = m_guard[p][idx].last_signal_utc;
         for(int k = 1; k < count; k++)
           {
            MqlRates prior = ctx.Bar(k);
            if(prior.time == 0)
               continue;
            long prior_utc = (long)prior.time - offset;
            if(prior_utc <= (long)signal_utc)
               break;
            if(prior.close <= range_high && prior.close >= range_low)
              {
               returned = true;
               break;
              }
           }
         if(!returned)
           {
            candidate.reject_reason = ASG_REJECT_DUPLICATE;
            candidate.reject_text = "Price has not returned inside the session range since the last signal";
            return false;
           }
        }
      STriggerQuality quality = CCandlePatterns::Quality(ctx.rates, ArraySize(ctx.rates));
      candidate.pattern = CCandlePatterns::Detect(ctx.rates, ArraySize(ctx.rates), direction);
      candidate.body_ratio = quality.body_ratio;
      candidate.close_position = quality.close_position;
      candidate.strict_trigger = true;
      candidate.entry = last_bar.close;
      candidate.anchor = (range_high + range_low) / 2.0;
      candidate.sl_buffer_atr = 0.0;
      candidate.pullback_token = day_start;
      candidate.guard_token = day_start;
      candidate.ema20_location_atr = MathAbs(last_bar.close - edge) / ctx.atr;
      candidate.chase = false;
      candidate.custom_plan = false;
      candidate.valid = true;
      candidate.direction = direction;
      candidate.reject_reason = ASG_REJECT_NONE;
      candidate.reject_text = "";
      return true;
     }
  };

#endif // ASG_SESSION_BREAKOUT_MQH
