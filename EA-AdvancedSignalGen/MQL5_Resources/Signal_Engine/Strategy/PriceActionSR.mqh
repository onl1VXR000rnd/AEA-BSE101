//+------------------------------------------------------------------+
//| PriceActionSR.mqh                                                 |
//| S5 Price Action S/R: reversal at swing or prior day/week levels   |
//+------------------------------------------------------------------+
#ifndef ASG_PRICE_ACTION_SR_MQH
#define ASG_PRICE_ACTION_SR_MQH

#include "StrategyBase.mqh"
#include "PriceStructure.mqh"
#include "../Signal/SignalContext.mqh"
#include "../Config/StrategyPresets.mqh"
#include "../Config/StylePresets.mqh"

class CPriceActionSR : public IStrategy
  {
private:
   static void             CollectLevels(const CSignalContext &ctx, const int lookback,
                                         double &supports[], double &resistances[])
     {
      ArrayResize(supports, 0);
      ArrayResize(resistances, 0);
      int count = ArraySize(ctx.rates);
      int start = (count > lookback) ? (count - lookback) : 0;
      MqlRates subset[];
      ArrayResize(subset, count - start);
      for(int i = start; i < count; i++)
         subset[i - start] = ctx.rates[i];
      double highs[];
      double lows[];
      CPriceStructure::SwingPoints(subset, ArraySize(subset), 3, highs, lows);
      int s_count = 0;
      int r_count = 0;
      for(int i = 0; i < ArraySize(highs); i++)
        {
         ArrayResize(resistances, r_count + 1);
         resistances[r_count] = highs[i];
         r_count++;
        }
      for(int i = 0; i < ArraySize(lows); i++)
        {
         ArrayResize(supports, s_count + 1);
         supports[s_count] = lows[i];
         s_count++;
        }
      double pdh = 0.0, pdl = 0.0, pdh2 = 0.0, pdl2 = 0.0;
      if(CPriceStructure::PreviousDayLevels(ctx.symbol, pdh, pdl, pdh2, pdl2))
        {
         if(pdh > 0.0) { ArrayResize(resistances, r_count + 1); resistances[r_count++] = pdh; }
         if(pdl > 0.0) { ArrayResize(supports, s_count + 1); supports[s_count++] = pdl; }
        }
      double pwh = 0.0, pwl = 0.0;
      if(CPriceStructure::PreviousWeekLevels(ctx.symbol, pwh, pwl))
        {
         if(pwh > 0.0) { ArrayResize(resistances, r_count + 1); resistances[r_count++] = pwh; }
         if(pwl > 0.0) { ArrayResize(supports, s_count + 1); supports[s_count++] = pwl; }
        }
     }

   static double           NearestWithin(const double &levels[], const double price,
                                         const double near_distance)
     {
      double best = 0.0;
      double best_distance = DBL_MAX;
      for(int i = 0; i < ArraySize(levels); i++)
        {
         double distance = MathAbs(levels[i] - price);
         if(distance <= near_distance && distance < best_distance)
           {
            best = levels[i];
            best_distance = distance;
           }
        }
      return best;
     }

   static double           NearestBelow(const double &levels[], const double price)
     {
      double best = 0.0;
      for(int i = 0; i < ArraySize(levels); i++)
        {
         if(levels[i] < price && (best == 0.0 || levels[i] > best))
            best = levels[i];
        }
      return best;
     }

   static double           NearestAbove(const double &levels[], const double price)
     {
      double best = 0.0;
      for(int i = 0; i < ArraySize(levels); i++)
        {
         if(levels[i] > price && (best == 0.0 || levels[i] < best))
            best = levels[i];
        }
      return best;
     }

   static double           PatternExtreme(const CSignalContext &ctx, const ENUM_ASG_DIRECTION direction)
     {
      MqlRates bar = ctx.Bar(1);
      double extreme = (direction == ASG_DIRECTION_BUY) ? bar.low : bar.high;
      for(int k = 2; k <= 3; k++)
        {
         MqlRates prior = ctx.Bar(k);
         if(prior.time == 0)
            continue;
         if(direction == ASG_DIRECTION_BUY && prior.low < extreme)
            extreme = prior.low;
         if(direction == ASG_DIRECTION_SELL && prior.high > extreme)
            extreme = prior.high;
        }
      return extreme;
     }

public:
   virtual ENUM_ASG_STRATEGY  Id(void) const override { return ASG_STRATEGY_PRICE_ACTION; }
   virtual string             Name(void) const override { return "S5 Price Action S/R"; }

   virtual bool               Evaluate(const CSignalContext &ctx, const ENUM_ASG_PROFILE profile,
                                       const ENUM_ASG_REGIME regime, SSignalCandidate &candidate) override
     {
      if(!ctx.ready)
         return false;
      SS5Rules rules = CStrategyPresets::S5(profile);
      SStyleRules style = CStylePresets::Get(candidate.style);
      MqlRates bar = ctx.Bar(1);
      if(bar.time == 0)
         return false;
      double supports[];
      double resistances[];
      CollectLevels(ctx, 120, supports, resistances);
      if(ArraySize(supports) == 0 && ArraySize(resistances) == 0)
        {
         candidate.reject_reason = ASG_REJECT_STRUCTURE;
         candidate.reject_text = "No swing or session levels available";
         return false;
        }
      double near = rules.near_atr * ctx.atr;
      double support = NearestWithin(supports, bar.low, near);
      double resistance = NearestWithin(resistances, bar.high, near);
      ENUM_ASG_DIRECTION direction = ASG_DIRECTION_NONE;
      ENUM_ASG_PATTERN pattern = ASG_PATTERN_NONE;
      double level = 0.0;
      if(support > 0.0 && bar.close > support)
        {
         pattern = CCandlePatterns::DetectLevel(ctx.rates, ArraySize(ctx.rates),
                                                ASG_DIRECTION_BUY, ctx.atr, rules.loose_mode);
         if(pattern != ASG_PATTERN_NONE)
           {
            direction = ASG_DIRECTION_BUY;
            level = support;
           }
        }
      if(direction == ASG_DIRECTION_NONE && resistance > 0.0 && bar.close < resistance)
        {
         pattern = CCandlePatterns::DetectLevel(ctx.rates, ArraySize(ctx.rates),
                                                ASG_DIRECTION_SELL, ctx.atr, rules.loose_mode);
         if(pattern != ASG_PATTERN_NONE)
           {
            direction = ASG_DIRECTION_SELL;
            level = resistance;
           }
        }
      if(direction == ASG_DIRECTION_NONE)
        {
         candidate.reject_reason = ASG_REJECT_STRUCTURE;
         candidate.reject_text = "No reversal pattern at a nearby level";
         return false;
        }
      double extreme = PatternExtreme(ctx, direction);
      double buffer = 0.20 * ctx.atr;
      double sl = (direction == ASG_DIRECTION_BUY) ? extreme - buffer : extreme + buffer;
      double risk = MathAbs(bar.close - sl);
      if(risk <= 0.0)
        {
         candidate.reject_reason = ASG_REJECT_SL_RANGE;
         candidate.reject_text = "Stop-loss distance is zero";
         return false;
        }
      double distance = 0.0;
      if(direction == ASG_DIRECTION_BUY)
        {
         double obstacle = NearestAbove(resistances, bar.close);
         if(obstacle > 0.0)
            distance = obstacle - bar.close;
        }
      else
        {
         double obstacle = NearestBelow(supports, bar.close);
         if(obstacle > 0.0)
            distance = bar.close - obstacle;
        }
      if(distance > 0.0 && distance < 1.0 * risk)
        {
         candidate.reject_reason = ASG_REJECT_STRUCTURE;
         candidate.reject_text = "Nearest opposing level is closer than 1R";
         return false;
        }
      STriggerQuality quality = CCandlePatterns::Quality(ctx.rates, ArraySize(ctx.rates));
      candidate.pattern = pattern;
      candidate.body_ratio = quality.body_ratio;
      candidate.close_position = quality.close_position;
      candidate.strict_trigger = !rules.loose_mode;
      candidate.entry = bar.close;
      candidate.anchor = level;
      candidate.pullback_token = bar.time;
      candidate.custom_plan = true;
      candidate.rescale_custom_tp = true;
      candidate.custom_sl = sl;
      candidate.custom_tp1 = (direction == ASG_DIRECTION_BUY) ? bar.close + risk * style.tp1_r :
                                                                 bar.close - risk * style.tp1_r;
      candidate.custom_tp2 = (direction == ASG_DIRECTION_BUY) ? bar.close + risk * style.tp2_r :
                                                                 bar.close - risk * style.tp2_r;
      candidate.ema20_location_atr = (ctx.atr > 0.0) ? MathAbs(bar.close - level) / ctx.atr : 0.0;
      candidate.chase = false;
      candidate.valid = true;
      candidate.direction = direction;
      candidate.reject_reason = ASG_REJECT_NONE;
      candidate.reject_text = "";
      return true;
     }
  };

#endif // ASG_PRICE_ACTION_SR_MQH
