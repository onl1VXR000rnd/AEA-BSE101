//+------------------------------------------------------------------+
//| TrendPullback.mqh                                                 |
//| S1 Trend Pullback: EMA20/50 trend, ADX regime, pullback zone      |
//+------------------------------------------------------------------+
#ifndef ASG_TREND_PULLBACK_MQH
#define ASG_TREND_PULLBACK_MQH

#include "StrategyBase.mqh"
#include "CandlePatterns.mqh"
#include "../Config/StrategyPresets.mqh"
#include "../Config/StylePresets.mqh"

class CTrendPullback : public IStrategy
  {
private:
   int                     m_filter_flags;

public:
                        CTrendPullback(void) : m_filter_flags(ASG_FILTER_DEFAULT_MASK) {}

   void                       SetFilterFlags(const int flags) { m_filter_flags = flags; }

   virtual ENUM_ASG_STRATEGY Id(void) const override { return ASG_STRATEGY_TREND_PULLBACK; }
   virtual string             Name(void) const override { return CStrategyPresets::S1Name(); }

   virtual bool               Evaluate(const CSignalContext &ctx, const ENUM_ASG_PROFILE profile,
                                       const ENUM_ASG_REGIME regime, SSignalCandidate &candidate) override
     {
      ClearCandidate(candidate, ASG_STRATEGY_TREND_PULLBACK);
      if(!ctx.ready)
        {
         candidate.reject_reason = ASG_REJECT_DATA;
         candidate.reject_text = "Signal context is not ready";
         return false;
        }

      SS1Rules rules = CStrategyPresets::S1(profile);
      double adx_minimum = ((m_filter_flags & ASG_FILTER_ADX) != 0) ? rules.adx_min : 0.0;
      if(ctx.ema20 <= 0.0 || ctx.ema50 <= 0.0 || ctx.adx_max_10 < adx_minimum)
        {
         candidate.reject_reason = ASG_REJECT_REGIME;
         candidate.reject_text = "ADX below strategy minimum";
         return false;
        }

      ENUM_ASG_DIRECTION direction = ASG_DIRECTION_NONE;
      if(ctx.ema20 > ctx.ema50)
         direction = ASG_DIRECTION_BUY;
      else if(ctx.ema20 < ctx.ema50)
         direction = ASG_DIRECTION_SELL;
      if(direction == ASG_DIRECTION_NONE)
        {
         candidate.reject_reason = ASG_REJECT_TREND;
         candidate.reject_text = "EMA20/EMA50 trend is not aligned";
         return false;
        }
      candidate.direction = direction;

      int pullback_shift = 0;
      for(int shift = rules.pullback_lookback; shift >= 1; shift--)
        {
         MqlRates bar = ctx.Bar(shift);
         double ema = ctx.Ema20At(shift);
         double atr_value = ctx.AtrAt(shift);
         if(ema <= 0.0 || atr_value <= 0.0)
            continue;
         bool in_zone = (direction == ASG_DIRECTION_BUY) ?
                        (bar.low <= ema + rules.zone_atr * atr_value) :
                        (bar.high >= ema - rules.zone_atr * atr_value);
         if(!in_zone)
            continue;
         bool valid_before = true;
         for(int k = 1; k <= rules.full_close_bars; k++)
           {
            MqlRates prior = ctx.Bar(shift + k);
            double prior_ema = ctx.Ema20At(shift + k);
            if(prior.time == 0 || prior_ema <= 0.0)
              {
               valid_before = false;
               break;
              }
            if(direction == ASG_DIRECTION_BUY && prior.close <= prior_ema)
               valid_before = false;
            if(direction == ASG_DIRECTION_SELL && prior.close >= prior_ema)
               valid_before = false;
           }
         if(valid_before)
           {
            pullback_shift = shift;
            break;
           }
        }
      if(pullback_shift == 0)
        {
         candidate.reject_reason = ASG_REJECT_TREND;
         candidate.reject_text = "No pullback into EMA20 zone";
         return false;
        }
      if(pullback_shift > rules.max_bars_from_pullback)
        {
         candidate.reject_reason = ASG_REJECT_TREND;
         candidate.reject_text = "Pullback is older than the strategy window";
         return false;
        }

      double invalidation = rules.invalidation_atr * ctx.atr;
      double pullback_extreme = (direction == ASG_DIRECTION_BUY) ? DBL_MAX : -DBL_MAX;
      double pre_pullback_extreme = (direction == ASG_DIRECTION_BUY) ? -DBL_MAX : DBL_MAX;
      double pullback_peak = (direction == ASG_DIRECTION_BUY) ? -DBL_MAX : DBL_MAX;
      for(int shift = pullback_shift; shift >= 1; shift--)
        {
         MqlRates bar = ctx.Bar(shift);
         double ema50_value = ctx.Ema50At(shift);
         double atr_value = ctx.AtrAt(shift);
         if(ema50_value <= 0.0 || atr_value <= 0.0)
           {
            candidate.reject_reason = ASG_REJECT_DATA;
            candidate.reject_text = "Insufficient indicator history";
            return false;
           }
         if(direction == ASG_DIRECTION_BUY)
           {
            if(bar.close < ema50_value - invalidation)
              {
               candidate.reject_reason = ASG_REJECT_TREND;
               candidate.reject_text = "Pullback broke below EMA50 invalidation";
               return false;
              }
            if(bar.low < pullback_extreme)
               pullback_extreme = bar.low;
            if(bar.high > pullback_peak)
               pullback_peak = bar.high;
           }
         else
           {
            if(bar.close > ema50_value + invalidation)
              {
               candidate.reject_reason = ASG_REJECT_TREND;
               candidate.reject_text = "Pullback broke above EMA50 invalidation";
               return false;
              }
            if(bar.high > pullback_extreme)
               pullback_extreme = bar.high;
            if(bar.low < pullback_peak)
               pullback_peak = bar.low;
           }
        }
      for(int k = 1; k <= rules.full_close_bars; k++)
        {
         MqlRates prior = ctx.Bar(pullback_shift + k);
         if(prior.time == 0)
            continue;
         if(direction == ASG_DIRECTION_BUY && prior.high > pre_pullback_extreme)
            pre_pullback_extreme = prior.high;
         if(direction == ASG_DIRECTION_SELL && prior.low < pre_pullback_extreme)
            pre_pullback_extreme = prior.low;
        }
      MqlRates last_bar = ctx.Bar(1);
      bool ended = (direction == ASG_DIRECTION_BUY && pullback_peak > pre_pullback_extreme) ||
                   (direction == ASG_DIRECTION_SELL && pullback_peak < pre_pullback_extreme);
      if(ended)
        {
         candidate.reject_reason = ASG_REJECT_TREND;
         candidate.reject_text = "Pullback ended with a new extreme";
         return false;
        }

      bool strict_mode = CStrategyPresets::UseStrictTrigger(profile, regime);
      MqlRates prior_bar = ctx.Bar(2);
      bool trigger_ok = false;
      if(direction == ASG_DIRECTION_BUY)
        {
         trigger_ok = last_bar.close > ctx.ema20 && last_bar.close > last_bar.open;
         if(trigger_ok && strict_mode)
            trigger_ok = last_bar.close > prior_bar.high;
        }
      else
        {
         trigger_ok = last_bar.close < ctx.ema20 && last_bar.close < last_bar.open;
         if(trigger_ok && strict_mode)
            trigger_ok = last_bar.close < prior_bar.low;
        }
      if(!trigger_ok)
        {
         candidate.reject_reason = ASG_REJECT_TREND;
         candidate.reject_text = strict_mode ? "Strict close trigger not confirmed" :
                                               "Early close trigger not confirmed";
         return false;
        }

      int rates_count = ArraySize(ctx.rates);
      candidate.pattern = CCandlePatterns::Detect(ctx.rates, rates_count, direction);
      STriggerQuality quality = CCandlePatterns::Quality(ctx.rates, rates_count);
      candidate.body_ratio = quality.body_ratio;
      candidate.close_position = quality.close_position;
      candidate.strict_trigger = strict_mode;
      candidate.entry = last_bar.close;
      candidate.anchor = pullback_extreme;
      candidate.pullback_low = (direction == ASG_DIRECTION_BUY) ? pullback_extreme : 0.0;
      candidate.pullback_high = (direction == ASG_DIRECTION_SELL) ? pullback_extreme : 0.0;
      candidate.pullback_bars_ago = pullback_shift;
      candidate.pullback_token = ctx.Bar(pullback_shift).time;
      double measured = (direction == ASG_DIRECTION_BUY) ? last_bar.low : last_bar.high;
      candidate.ema20_location_atr = MathAbs(measured - ctx.ema20) / ctx.atr;
      candidate.chase = MathAbs(last_bar.close - ctx.ema20) > rules.max_chase_atr * ctx.atr;
      candidate.valid = true;
      candidate.reject_reason = ASG_REJECT_NONE;
      candidate.reject_text = "";
      return true;
     }
  };

#endif // ASG_TREND_PULLBACK_MQH
