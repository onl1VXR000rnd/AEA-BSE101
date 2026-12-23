//+------------------------------------------------------------------+
//| MeanReversion.mqh                                                 |
//| S3 Mean Reversion: band stretch, RSI extreme and range regime     |
//+------------------------------------------------------------------+
#ifndef ASG_MEAN_REVERSION_MQH
#define ASG_MEAN_REVERSION_MQH

#include "StrategyBase.mqh"
#include "../Signal/SignalContext.mqh"
#include "../Config/StrategyPresets.mqh"
#include "../Config/StylePresets.mqh"

class CMeanReversion : public IStrategy
  {
public:
   virtual ENUM_ASG_STRATEGY  Id(void) const override { return ASG_STRATEGY_MEAN_REVERSION; }
   virtual string             Name(void) const override { return "S3 Mean Reversion"; }

   virtual bool               Evaluate(const CSignalContext &ctx, const ENUM_ASG_PROFILE profile,
                                       const ENUM_ASG_REGIME regime, SSignalCandidate &candidate) override
     {
      if(!ctx.ready)
         return false;
      if(candidate.style == ASG_STYLE_POSITION)
        {
         candidate.reject_reason = ASG_REJECT_UNSUPPORTED;
         candidate.reject_text = "Mean reversion is not available for position style";
         return false;
        }
      if(!ctx.oscillators_ready)
        {
         candidate.reject_reason = ASG_REJECT_DATA;
         candidate.reject_text = "RSI or Bollinger bands are unavailable";
         return false;
        }
      SS3Rules rules = CStrategyPresets::S3(profile);
      if(ctx.adx >= rules.adx_sig || ctx.adx_bias >= rules.adx_bias)
        {
         candidate.reject_reason = ASG_REJECT_REGIME;
         candidate.reject_text = "ADX above the mean-reversion limit";
         return false;
        }
      if(ctx.bb_width_prev_atr > 0.0 && ctx.bb_width_atr > rules.widen_max * ctx.bb_width_prev_atr)
        {
         candidate.reject_reason = ASG_REJECT_VOLATILITY;
         candidate.reject_text = "Bollinger width is expanding too fast";
         return false;
        }
      if(ctx.bb_mid > ctx.bb_upper || ctx.bb_mid < ctx.bb_lower)
        {
         candidate.reject_reason = ASG_REJECT_DATA;
         candidate.reject_text = "Bollinger bands are invalid";
         return false;
        }
      MqlRates bar = ctx.Bar(1);
      MqlRates bar2 = ctx.Bar(2);
      if(bar.time == 0 || bar2.time == 0)
        {
         candidate.reject_reason = ASG_REJECT_DATA;
         candidate.reject_text = "Closed bars are unavailable";
         return false;
        }
      double rsi_low = 100.0 - rules.rsi_max;
      bool setup_buy = (bar2.close < ctx.bb_lower_prev && ctx.rsi_prev < rules.rsi_max);
      bool setup_sell = (bar2.close > ctx.bb_upper_prev && ctx.rsi_prev > rsi_low);
      if(rules.wick_mode)
        {
         setup_buy = setup_buy || (bar.low < ctx.bb_lower && ctx.rsi < rules.rsi_max);
         setup_sell = setup_sell || (bar.high > ctx.bb_upper && ctx.rsi > rsi_low);
        }
      ENUM_ASG_DIRECTION direction = ASG_DIRECTION_NONE;
      if(setup_buy && bar.close > ctx.bb_lower)
         direction = ASG_DIRECTION_BUY;
      else if(setup_sell && bar.close < ctx.bb_upper)
         direction = ASG_DIRECTION_SELL;
      if(direction == ASG_DIRECTION_NONE)
        {
         candidate.reject_reason = ASG_REJECT_STRUCTURE;
         candidate.reject_text = "No band stretch with a confirming close";
         return false;
        }
      int lookback = 3;
      double extreme = (direction == ASG_DIRECTION_BUY) ? bar.low : bar.high;
      for(int k = 2; k <= lookback; k++)
        {
         MqlRates prior = ctx.Bar(k);
         if(prior.time == 0)
            continue;
         if(direction == ASG_DIRECTION_BUY && prior.low < extreme)
            extreme = prior.low;
         if(direction == ASG_DIRECTION_SELL && prior.high > extreme)
            extreme = prior.high;
        }
      double buffer = 0.25 * ctx.atr;
      double sl = (direction == ASG_DIRECTION_BUY) ? extreme - buffer : extreme + buffer;
      double tp1 = ctx.bb_mid;
      double tp2 = (direction == ASG_DIRECTION_BUY) ? ctx.bb_upper : ctx.bb_lower;
      double risk = MathAbs(bar.close - sl);
      if(risk <= 0.0)
        {
         candidate.reject_reason = ASG_REJECT_SL_RANGE;
         candidate.reject_text = "Stop-loss distance is zero";
         return false;
        }
      SStyleRules style = CStylePresets::Get(candidate.style);
      double min_risk = style.sl_min_atr * ctx.atr;
      double max_risk = style.sl_max_atr * ctx.atr;
      if(risk < min_risk)
        {
         sl = (direction == ASG_DIRECTION_BUY) ? bar.close - min_risk : bar.close + min_risk;
         risk = min_risk;
        }
      if(risk > max_risk)
        {
         candidate.reject_reason = ASG_REJECT_SL_RANGE;
         candidate.reject_text = "Stop-loss is wider than the style limit";
         return false;
        }
      double tp1_distance = (direction == ASG_DIRECTION_BUY) ? tp1 - bar.close : bar.close - tp1;
      if(tp1_distance < 1.0 * risk)
        {
         candidate.reject_reason = ASG_REJECT_SL_RANGE;
         candidate.reject_text = "Middle band is closer than 1R";
         return false;
        }
      STriggerQuality quality = CCandlePatterns::Quality(ctx.rates, ArraySize(ctx.rates));
      candidate.pattern = ASG_PATTERN_REJECTION;
      candidate.body_ratio = quality.body_ratio;
      candidate.close_position = quality.close_position;
      candidate.strict_trigger = !rules.wick_mode;
      candidate.entry = bar.close;
      candidate.anchor = extreme;
      candidate.pullback_token = bar.time;
      candidate.custom_plan = true;
      candidate.custom_sl = sl;
      candidate.custom_tp1 = tp1;
      candidate.custom_tp2 = tp2;
      candidate.ema20_location_atr = (direction == ASG_DIRECTION_BUY) ?
                                     (bar.close - ctx.bb_lower) / ctx.atr :
                                     (ctx.bb_upper - bar.close) / ctx.atr;
      candidate.chase = false;
      candidate.valid = true;
      candidate.direction = direction;
      candidate.reject_reason = ASG_REJECT_NONE;
      candidate.reject_text = "";
      return true;
     }
  };

#endif // ASG_MEAN_REVERSION_MQH
