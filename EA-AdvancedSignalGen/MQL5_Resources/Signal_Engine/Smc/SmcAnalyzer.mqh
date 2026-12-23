//+------------------------------------------------------------------+
//| SmcAnalyzer.mqh                                                   |
//| SMC/ICT context: structure, order blocks, FVG, liquidity sweeps   |
//| Deterministic rules per blueprint chapter 12                      |
//+------------------------------------------------------------------+
#ifndef ASG_SMC_ANALYZER_MQH
#define ASG_SMC_ANALYZER_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"

#define ASG_SMC_SWING_STRENGTH        3
#define ASG_SMC_MAX_ZONES             12
#define ASG_SMC_MAX_SWINGS            512
#define ASG_SMC_OB_LOOKBACK           10
#define ASG_SMC_OB_MAX_AGE            100
#define ASG_SMC_FVG_MAX_AGE           50
#define ASG_SMC_SWEEP_LOOKBACK        12
#define ASG_SMC_RECENT_SWEEP_BARS     5
#define ASG_SMC_RECENT_CHOCH_BARS     10
#define ASG_SMC_OB_FRESH              0
#define ASG_SMC_OB_TESTED             1
#define ASG_SMC_OB_BROKEN             2
#define ASG_SMC_FVG_OPEN              0
#define ASG_SMC_FVG_PARTIAL           1
#define ASG_SMC_FVG_FILLED            2

struct SSmcOrderBlock
  {
   bool                    bullish;
   double                  high;
   double                  low;
   datetime                time;
   int                     status;
   int                     age;
  };

struct SSmcFvg
  {
   bool                    bullish;
   double                  high;
   double                  low;
   datetime                time;
   int                     status;
   int                     age;
  };

struct SSmcAnalysis
  {
   bool                    valid;
   int                     structure;
   bool                    choch;
   bool                    choch_recent;
   datetime                choch_time;
   double                  choch_level;
   bool                    choch_bullish;
   bool                    bos;
   datetime                bos_time;
   double                  bos_level;
   bool                    bos_bullish;
   datetime                structure_time;
   int                     ob_count;
   int                     fvg_count;
   bool                    in_bull_ob;
   bool                    in_bear_ob;
   bool                    near_bull_fvg;
   bool                    near_bear_fvg;
   bool                    equal_highs;
   double                  equal_highs_level;
   bool                    equal_lows;
   double                  equal_lows_level;
   bool                    sweep_found;
   bool                    sweep_recent;
   bool                    sweep_bullish;
   datetime                sweep_time;
   double                  sweep_level;
   int                     mod_smc;
   string                  summary;
   SSmcOrderBlock          obs[ASG_SMC_MAX_ZONES];
   SSmcFvg                 fvgs[ASG_SMC_MAX_ZONES];
  };

class CSmcAnalyzer
  {
private:
   static bool             IsBullish(const MqlRates &bar) { return bar.close > bar.open; }
   static bool             IsBearish(const MqlRates &bar) { return bar.close < bar.open; }

   static bool             IsDisplacement(const MqlRates &bar, const double atr)
     {
      double range = bar.high - bar.low;
      if(range <= 0.0 || atr <= 0.0)
         return false;
      double body = MathAbs(bar.close - bar.open);
      return (range >= 1.2 * atr && body >= 0.6 * range);
     }

   static void             ResetAnalysis(SSmcAnalysis &analysis)
     {
      analysis.valid = false;
      analysis.structure = 0;
      analysis.choch = false;
      analysis.choch_recent = false;
      analysis.choch_time = 0;
      analysis.choch_level = 0.0;
      analysis.choch_bullish = false;
      analysis.bos = false;
      analysis.bos_time = 0;
      analysis.bos_level = 0.0;
      analysis.bos_bullish = false;
      analysis.structure_time = 0;
      analysis.ob_count = 0;
      analysis.fvg_count = 0;
      analysis.in_bull_ob = false;
      analysis.in_bear_ob = false;
      analysis.near_bull_fvg = false;
      analysis.near_bear_fvg = false;
      analysis.equal_highs = false;
      analysis.equal_highs_level = 0.0;
      analysis.equal_lows = false;
      analysis.equal_lows_level = 0.0;
      analysis.sweep_found = false;
      analysis.sweep_recent = false;
      analysis.sweep_bullish = false;
      analysis.sweep_time = 0;
      analysis.sweep_level = 0.0;
      analysis.mod_smc = 0;
      analysis.summary = "NONE";
     }

   static bool             HasObAt(const SSmcAnalysis &analysis, const datetime time)
     {
      for(int i = 0; i < analysis.ob_count; i++)
        {
         if(analysis.obs[i].time == time)
            return true;
        }
      return false;
     }

   static bool             HasFvgAt(const SSmcAnalysis &analysis, const datetime time)
     {
      for(int i = 0; i < analysis.fvg_count; i++)
        {
         if(analysis.fvgs[i].time == time)
            return true;
        }
      return false;
     }

   static void             PushOb(SSmcAnalysis &analysis, const SSmcOrderBlock &ob)
     {
      if(analysis.ob_count >= ASG_SMC_MAX_ZONES || HasObAt(analysis, ob.time))
         return;
      analysis.obs[analysis.ob_count] = ob;
      analysis.ob_count++;
     }

   static void             PushFvg(SSmcAnalysis &analysis, const SSmcFvg &fvg)
     {
      if(analysis.fvg_count >= ASG_SMC_MAX_ZONES || HasFvgAt(analysis, fvg.time))
         return;
      analysis.fvgs[analysis.fvg_count] = fvg;
      analysis.fvg_count++;
     }

   static void             BuildOrderBlock(SSmcAnalysis &analysis, const MqlRates &rates[],
                                           const int count, const int signal_index,
                                           const double atr, const bool bullish)
     {
      int zone_index = -1;
      int lower = MathMax(0, signal_index - ASG_SMC_OB_LOOKBACK);
      for(int j = signal_index - 1; j >= lower; j--)
        {
         if(bullish && IsBearish(rates[j]))
           {
            zone_index = j;
            break;
           }
         if(!bullish && IsBullish(rates[j]))
           {
            zone_index = j;
            break;
           }
        }
      if(zone_index < 0)
         return;
      int age = count - 1 - zone_index;
      if(age > ASG_SMC_OB_MAX_AGE)
         return;
      double zone_high = rates[zone_index].high;
      double zone_low = rates[zone_index].low;
      if(zone_high <= zone_low)
         return;
      bool tested = false;
      for(int m = signal_index + 1; m < count; m++)
        {
         if(bullish && rates[m].close < zone_low)
            return;
         if(!bullish && rates[m].close > zone_high)
            return;
         if(rates[m].low <= zone_high && rates[m].high >= zone_low)
            tested = true;
        }
      SSmcOrderBlock ob;
      ob.bullish = bullish;
      ob.high = zone_high;
      ob.low = zone_low;
      ob.time = rates[zone_index].time;
      ob.status = tested ? ASG_SMC_OB_TESTED : ASG_SMC_OB_FRESH;
      ob.age = age;
      PushOb(analysis, ob);
     }

   static datetime         DayStart(const datetime time)
     {
      long stamp = (long)time;
      long day = stamp / 86400;
      return (datetime)(day * 86400);
     }

   static datetime         WeekStart(const datetime time)
     {
      datetime day = DayStart(time);
      MqlDateTime dt;
      TimeToStruct(day, dt);
      int offset = (dt.day_of_week == 0) ? 6 : dt.day_of_week - 1;
      return (datetime)((long)day - (long)offset * 86400);
     }

   static double           PriorPeriodHigh(const MqlRates &rates[], const int count,
                                           const datetime from_time, const datetime to_time)
     {
      double result = 0.0;
      for(int i = 0; i < count; i++)
        {
         if(rates[i].time >= from_time && rates[i].time < to_time)
           {
            if(rates[i].high > result || result == 0.0)
               result = rates[i].high;
           }
        }
      return result;
     }

   static double           PriorPeriodLow(const MqlRates &rates[], const int count,
                                          const datetime from_time, const datetime to_time)
     {
      double result = 0.0;
      for(int i = 0; i < count; i++)
        {
         if(rates[i].time >= from_time && rates[i].time < to_time)
           {
            if(rates[i].low < result || result == 0.0)
               result = rates[i].low;
           }
        }
      return result;
     }

   static bool             LevelSweptHigh(const double level, const MqlRates &bar, const double atr)
     {
      return (level > 0.0 && bar.high >= level + 0.05 * atr && bar.close < level);
     }

   static bool             LevelSweptLow(const double level, const MqlRates &bar, const double atr)
     {
      return (level > 0.0 && bar.low <= level - 0.05 * atr && bar.close > level);
     }

public:
   static void             Analyze(const MqlRates &rates[], const int count, const double atr,
                                   SSmcAnalysis &analysis)
     {
      ResetAnalysis(analysis);
      if(count < ASG_SMC_SWING_STRENGTH * 2 + 5 || atr <= 0.0)
         return;

      int strength = ASG_SMC_SWING_STRENGTH;
      double sh_price[ASG_SMC_MAX_SWINGS];
      int sh_index[ASG_SMC_MAX_SWINGS];
      datetime sh_time[ASG_SMC_MAX_SWINGS];
      int sh_count = 0;
      double sl_price[ASG_SMC_MAX_SWINGS];
      int sl_index[ASG_SMC_MAX_SWINGS];
      datetime sl_time[ASG_SMC_MAX_SWINGS];
      int sl_count = 0;

      // Confirmed swings: 3 lower highs/lows on both sides
      for(int c = strength; c < count - strength; c++)
        {
         bool swing_high = true;
         bool swing_low = true;
         for(int k = 1; k <= strength; k++)
           {
            if(rates[c].high <= rates[c - k].high || rates[c].high <= rates[c + k].high)
               swing_high = false;
            if(rates[c].low >= rates[c - k].low || rates[c].low >= rates[c + k].low)
               swing_low = false;
           }
         if(swing_high && sh_count < ASG_SMC_MAX_SWINGS)
           {
            sh_price[sh_count] = rates[c].high;
            sh_index[sh_count] = c;
            sh_time[sh_count] = rates[c].time;
            sh_count++;
           }
         if(swing_low && sl_count < ASG_SMC_MAX_SWINGS)
           {
            sl_price[sl_count] = rates[c].low;
            sl_index[sl_count] = c;
            sl_time[sl_count] = rates[c].time;
            sl_count++;
           }
        }

      // Structure breaks, CHoCH/BOS and order blocks
      int structure = 0;
      int next_sh = 0;
      int next_sl = 0;
      double active_sh = 0.0;
      double active_sl = 0.0;
      int active_sh_index = -1;
      int active_sl_index = -1;
      int last_choch_index = -1;
      int last_bos_index = -1;
      for(int i = 0; i < count; i++)
        {
         while(next_sh < sh_count && sh_index[next_sh] + strength <= i)
           {
            active_sh = sh_price[next_sh];
            active_sh_index = sh_index[next_sh];
            next_sh++;
           }
         while(next_sl < sl_count && sl_index[next_sl] + strength <= i)
           {
            active_sl = sl_price[next_sl];
            active_sl_index = sl_index[next_sl];
            next_sl++;
           }
         if(active_sh > 0.0 && active_sh_index < i && rates[i].close > active_sh)
           {
            bool flip = (structure < 0);
            if(flip)
              {
               analysis.choch = true;
               analysis.choch_time = rates[i].time;
               analysis.choch_level = active_sh;
               analysis.choch_bullish = true;
               last_choch_index = i;
              }
            else
              {
               analysis.choch = false;
               analysis.bos = true;
               analysis.bos_time = rates[i].time;
               analysis.bos_level = active_sh;
               analysis.bos_bullish = true;
               last_bos_index = i;
              }
            structure = 1;
            analysis.structure = 1;
            analysis.structure_time = rates[i].time;
            if(IsDisplacement(rates[i], atr))
               BuildOrderBlock(analysis, rates, count, i, atr, true);
            active_sh = 0.0;
            active_sh_index = -1;
           }
         else if(active_sl > 0.0 && active_sl_index < i && rates[i].close < active_sl)
           {
            bool flip = (structure > 0);
            if(flip)
              {
               analysis.choch = true;
               analysis.choch_time = rates[i].time;
               analysis.choch_level = active_sl;
               analysis.choch_bullish = false;
               last_choch_index = i;
              }
            else
              {
               analysis.choch = false;
               analysis.bos = true;
               analysis.bos_time = rates[i].time;
               analysis.bos_level = active_sl;
               analysis.bos_bullish = false;
               last_bos_index = i;
              }
            structure = -1;
            analysis.structure = -1;
            analysis.structure_time = rates[i].time;
            if(IsDisplacement(rates[i], atr))
               BuildOrderBlock(analysis, rates, count, i, atr, false);
            active_sl = 0.0;
            active_sl_index = -1;
           }
        }
      if(last_choch_index >= 0 && (count - 1 - last_choch_index) <= ASG_SMC_RECENT_CHOCH_BARS)
         analysis.choch_recent = true;
      if(last_bos_index < 0)
         analysis.bos = false;

      // Fair value gaps: Low[1] > High[3], gap >= 0.10 ATR, candle [2] displacement
      for(int i = count - 1; i >= 2 && analysis.fvg_count < ASG_SMC_MAX_ZONES; i--)
        {
         int age = count - 1 - i;
         if(age > ASG_SMC_FVG_MAX_AGE)
            continue;
         if(!IsDisplacement(rates[i - 1], atr))
            continue;
         SSmcFvg gap;
         gap.bullish = false;
         gap.high = 0.0;
         gap.low = 0.0;
         gap.time = rates[i].time;
         gap.status = ASG_SMC_FVG_OPEN;
         gap.age = age;
         bool found = false;
         if(rates[i].low > rates[i - 2].high && IsBullish(rates[i - 1]))
           {
            gap.bullish = true;
            gap.high = rates[i].low;
            gap.low = rates[i - 2].high;
            found = true;
           }
         else if(rates[i].high < rates[i - 2].low && IsBearish(rates[i - 1]))
           {
            gap.bullish = false;
            gap.high = rates[i - 2].low;
            gap.low = rates[i].high;
            found = true;
           }
         if(!found || gap.high <= gap.low)
            continue;
         if(gap.high - gap.low < 0.10 * atr)
            continue;
         bool filled = false;
         bool partial = false;
         for(int m = i + 1; m < count; m++)
           {
            if(gap.bullish)
              {
               if(rates[m].low <= gap.low)
                 {
                  filled = true;
                  break;
                 }
               if(rates[m].low <= gap.high)
                  partial = true;
              }
            else
              {
               if(rates[m].high >= gap.high)
                 {
                  filled = true;
                  break;
                 }
               if(rates[m].high >= gap.low)
                  partial = true;
              }
           }
         if(filled)
            continue;
         gap.status = partial ? ASG_SMC_FVG_PARTIAL : ASG_SMC_FVG_OPEN;
         PushFvg(analysis, gap);
        }

      // Equal highs and lows from recent confirmed swings
      for(int a = sh_count - 1; a >= 0 && a >= sh_count - 8; a--)
        {
         for(int b = a - 1; b >= 0 && b >= a - 4; b--)
           {
            if(MathAbs(sh_price[a] - sh_price[b]) <= 0.10 * atr)
              {
               analysis.equal_highs = true;
               analysis.equal_highs_level = sh_price[a];
               break;
              }
           }
         if(analysis.equal_highs)
            break;
        }
      for(int a = sl_count - 1; a >= 0 && a >= sl_count - 8; a--)
        {
         for(int b = a - 1; b >= 0 && b >= a - 4; b--)
           {
            if(MathAbs(sl_price[a] - sl_price[b]) <= 0.10 * atr)
              {
               analysis.equal_lows = true;
               analysis.equal_lows_level = sl_price[a];
               break;
              }
           }
         if(analysis.equal_lows)
            break;
        }

      // Liquidity sweep: swing / equal high / prior-day / prior-week levels
      int latest = count - 1;
      datetime day_start = DayStart(rates[latest].time);
      datetime week_start = WeekStart(rates[latest].time);
      double prev_day_high = PriorPeriodHigh(rates, count, (datetime)((long)day_start - 86400), day_start);
      double prev_day_low = PriorPeriodLow(rates, count, (datetime)((long)day_start - 86400), day_start);
      double prev_week_high = PriorPeriodHigh(rates, count, (datetime)((long)week_start - 7 * 86400), week_start);
      double prev_week_low = PriorPeriodLow(rates, count, (datetime)((long)week_start - 7 * 86400), week_start);

      double high_levels[8];
      double low_levels[8];
      int high_level_count = 0;
      int low_level_count = 0;
      if(sh_count > 0)
         high_levels[high_level_count++] = sh_price[sh_count - 1];
      if(sh_count > 1)
         high_levels[high_level_count++] = sh_price[sh_count - 2];
      if(sl_count > 0)
         low_levels[low_level_count++] = sl_price[sl_count - 1];
      if(sl_count > 1)
         low_levels[low_level_count++] = sl_price[sl_count - 2];
      if(analysis.equal_highs)
         high_levels[high_level_count++] = analysis.equal_highs_level;
      if(analysis.equal_lows)
         low_levels[low_level_count++] = analysis.equal_lows_level;
      if(prev_day_high > 0.0)
         high_levels[high_level_count++] = prev_day_high;
      if(prev_day_low > 0.0)
         low_levels[low_level_count++] = prev_day_low;
      if(prev_week_high > 0.0)
         high_levels[high_level_count++] = prev_week_high;
      if(prev_week_low > 0.0)
         low_levels[low_level_count++] = prev_week_low;
      int sweep_from = MathMax(strength, count - ASG_SMC_SWEEP_LOOKBACK);
      for(int i = latest; i >= sweep_from && !analysis.sweep_found; i--)
        {
         for(int k = 0; k < high_level_count; k++)
           {
            if(LevelSweptHigh(high_levels[k], rates[i], atr))
              {
               analysis.sweep_found = true;
               analysis.sweep_bullish = false;
               analysis.sweep_time = rates[i].time;
               analysis.sweep_level = high_levels[k];
               analysis.sweep_recent = ((latest - i) <= ASG_SMC_RECENT_SWEEP_BARS);
               break;
              }
           }
         if(analysis.sweep_found)
            break;
         for(int k = 0; k < low_level_count; k++)
           {
            if(LevelSweptLow(low_levels[k], rates[i], atr))
              {
               analysis.sweep_found = true;
               analysis.sweep_bullish = true;
               analysis.sweep_time = rates[i].time;
               analysis.sweep_level = low_levels[k];
               analysis.sweep_recent = ((latest - i) <= ASG_SMC_RECENT_SWEEP_BARS);
               break;
              }
           }
        }

      // Current location against active zones
      double last_close = rates[latest].close;
      for(int i = 0; i < analysis.ob_count; i++)
        {
         if(last_close <= analysis.obs[i].high && last_close >= analysis.obs[i].low)
           {
            if(analysis.obs[i].bullish)
               analysis.in_bull_ob = true;
            else
               analysis.in_bear_ob = true;
           }
        }
      for(int i = 0; i < analysis.fvg_count; i++)
        {
         if(last_close <= analysis.fvgs[i].high && last_close >= analysis.fvgs[i].low)
           {
            if(analysis.fvgs[i].bullish)
               analysis.near_bull_fvg = true;
            else
               analysis.near_bear_fvg = true;
           }
        }

      analysis.valid = (analysis.structure != 0 || analysis.ob_count > 0 ||
                        analysis.fvg_count > 0 || analysis.sweep_found);
      int fresh_count = 0;
      int tested_count = 0;
      for(int i = 0; i < analysis.ob_count; i++)
        {
         if(analysis.obs[i].status == ASG_SMC_OB_FRESH)
            fresh_count++;
         else
            tested_count++;
        }
      int open_count = 0;
      int partial_count = 0;
      for(int i = 0; i < analysis.fvg_count; i++)
        {
         if(analysis.fvgs[i].status == ASG_SMC_FVG_OPEN)
            open_count++;
         else
            partial_count++;
        }
      string structure_text = (analysis.structure > 0) ? "BULL" :
                               ((analysis.structure < 0) ? "BEAR" : "NONE");
      string sweep_text = analysis.sweep_found ? (analysis.sweep_bullish ? "BULL" : "BEAR") : "NONE";
      analysis.summary = StringFormat("STR=%s;BOS=%d;CHoCH=%d;OB=%d(F%d/T%d);FVG=%d(O%d/P%d);SWEEP=%s;RECENT=%d;EQH=%d;EQL=%d",
                                      structure_text, analysis.bos ? 1 : 0,
                                      analysis.choch ? 1 : 0, analysis.ob_count,
                                      fresh_count, tested_count, analysis.fvg_count,
                                      open_count, partial_count, sweep_text,
                                      analysis.sweep_recent ? 1 : 0,
                                      analysis.equal_highs ? 1 : 0,
                                      analysis.equal_lows ? 1 : 0);
     }

   static int              Modifier(const SSmcAnalysis &analysis, const ENUM_ASG_DIRECTION direction,
                                    const double entry, const double sl)
     {
      if(!analysis.valid || direction == ASG_DIRECTION_NONE)
         return 0;
      int bullish = (direction == ASG_DIRECTION_BUY) ? 1 : -1;
      if(bullish != 1 && bullish != -1)
         return 0;
      int modifier = 0;
      if(analysis.structure != 0)
         modifier += (analysis.structure == bullish) ? 4 : -4;
      bool ob_match = false;
      for(int i = 0; i < analysis.ob_count && !ob_match; i++)
        {
         if(analysis.obs[i].status != ASG_SMC_OB_FRESH)
            continue;
         if((analysis.obs[i].bullish && bullish < 0) ||
            (!analysis.obs[i].bullish && bullish > 0))
            continue;
         if(entry <= analysis.obs[i].high && entry >= analysis.obs[i].low)
            ob_match = true;
        }
      if(ob_match)
         modifier += 4;
      bool fvg_match = false;
      for(int i = 0; i < analysis.fvg_count && !fvg_match; i++)
        {
         if(analysis.fvgs[i].status != ASG_SMC_FVG_OPEN)
            continue;
         if((analysis.fvgs[i].bullish && bullish < 0) ||
            (!analysis.fvgs[i].bullish && bullish > 0))
            continue;
         if(bullish > 0)
           {
            if(analysis.fvgs[i].low >= sl && analysis.fvgs[i].high <= entry)
               fvg_match = true;
           }
         else
           {
            if(analysis.fvgs[i].low >= entry && analysis.fvgs[i].high <= sl)
               fvg_match = true;
           }
        }
      if(fvg_match)
         modifier += 2;
      if(modifier > 10)
         modifier = 10;
      if(modifier < -10)
         modifier = -10;
      return modifier;
     }
  };

#endif // ASG_SMC_ANALYZER_MQH
