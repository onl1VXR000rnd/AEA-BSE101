//+------------------------------------------------------------------+
//| DonchianBreakout.mqh                                              |
//| S2 Donchian Breakout: channel close breakout with ATR stop        |
//+------------------------------------------------------------------+
#ifndef ASG_DONCHIAN_BREAKOUT_MQH
#define ASG_DONCHIAN_BREAKOUT_MQH

#include "StrategyBase.mqh"
#include "../Signal/SignalContext.mqh"
#include "../Config/StrategyPresets.mqh"
#include "../Config/StylePresets.mqh"

class CDonchianBreakout : public IStrategy
  {
private:
   bool                    m_guard_active[ASG_PROFILE_COUNT];
   ENUM_ASG_DIRECTION      m_guard_dir[ASG_PROFILE_COUNT];

public:
                        CDonchianBreakout(void)
     {
      ArrayInitialize(m_guard_active, false);
      ArrayInitialize(m_guard_dir, ASG_DIRECTION_NONE);
     }

   void                       Reset(void)
     {
      ArrayInitialize(m_guard_active, false);
      ArrayInitialize(m_guard_dir, ASG_DIRECTION_NONE);
     }

   virtual ENUM_ASG_STRATEGY  Id(void) const override { return ASG_STRATEGY_DONCHIAN; }
   virtual string             Name(void) const override { return "S2 Donchian Breakout"; }

   virtual void               OnSignalEmitted(const ENUM_ASG_PROFILE profile,
                                              const ENUM_ASG_DIRECTION direction) override
     {
      int p = (int)profile;
      if(p < 0 || p >= ASG_PROFILE_COUNT)
         return;
      m_guard_active[p] = true;
      m_guard_dir[p] = direction;
     }

   virtual bool               Evaluate(const CSignalContext &ctx, const ENUM_ASG_PROFILE profile,
                                       const ENUM_ASG_REGIME regime, SSignalCandidate &candidate) override
     {
      if(!ctx.ready)
         return false;
      if(regime == ASG_REGIME_SHOCK || regime == ASG_REGIME_RANGE)
        {
         candidate.reject_reason = ASG_REJECT_REGIME;
         candidate.reject_text = "Breakout rejected in range or shock regime";
         return false;
        }
      SS2Rules rules = CStrategyPresets::S2(profile);
      SStyleRules style = CStylePresets::Get(candidate.style);
      int bars = rules.channel_bars;
      if(bars < 5 || ArraySize(ctx.rates) < bars + 4)
        {
         candidate.reject_reason = ASG_REJECT_DATA;
         candidate.reject_text = "Not enough bars for the Donchian channel";
         return false;
        }
      double channel_high = 0.0;
      double channel_low = DBL_MAX;
      for(int k = 2; k <= bars + 1; k++)
        {
         MqlRates bar = ctx.Bar(k);
         if(bar.time == 0)
            continue;
         if(bar.high > channel_high)
            channel_high = bar.high;
         if(bar.low < channel_low)
            channel_low = bar.low;
        }
      if(channel_high <= 0.0 || channel_low >= DBL_MAX)
        {
         candidate.reject_reason = ASG_REJECT_DATA;
         candidate.reject_text = "Donchian channel unavailable";
         return false;
        }
      int p = (int)profile;
      if(p < 0 || p >= ASG_PROFILE_COUNT)
         return false;
      MqlRates last_bar = ctx.Bar(1);
      ENUM_ASG_DIRECTION direction = ASG_DIRECTION_NONE;
      double channel_edge = 0.0;
      if(last_bar.close > channel_high)
        {
         direction = ASG_DIRECTION_BUY;
         channel_edge = channel_high;
        }
      else if(last_bar.close < channel_low)
        {
         direction = ASG_DIRECTION_SELL;
         channel_edge = channel_low;
        }
      if(m_guard_active[p])
        {
         bool inside = (last_bar.close <= channel_high && last_bar.close >= channel_low);
         if(inside)
            m_guard_active[p] = false;
         else if(direction == m_guard_dir[p])
           {
            candidate.reject_reason = ASG_REJECT_DUPLICATE;
            candidate.reject_text = "Same-direction breakout awaits a return into the channel";
            return false;
           }
        }
      if(direction == ASG_DIRECTION_NONE)
        {
         candidate.reject_reason = ASG_REJECT_TREND;
         candidate.reject_text = "Close did not break the channel";
         return false;
        }
      if(rules.atr_min > 0.0 && ctx.atr_ratio < rules.atr_min)
        {
         candidate.reject_reason = ASG_REJECT_VOLATILITY;
         candidate.reject_text = "ATR ratio below the breakout threshold";
         return false;
        }
      double bar_range = last_bar.high - last_bar.low;
      double bar_body = MathAbs(last_bar.close - last_bar.open);
      if(bar_range <= 0.0 || (bar_body / bar_range) < rules.body_min)
        {
         candidate.reject_reason = ASG_REJECT_TREND;
         candidate.reject_text = "Candle body below the breakout minimum";
         return false;
        }
      double chase_distance = MathAbs(last_bar.close - channel_edge);
      if(ctx.atr <= 0.0 || chase_distance > rules.chase_max * ctx.atr)
        {
         candidate.reject_reason = ASG_REJECT_TREND;
         candidate.reject_text = "Breakout close is too far from the channel";
         return false;
        }
      double k_atr = (style.sl_min_atr + style.sl_max_atr) / 2.0;
      double risk = k_atr * ctx.atr;
      if(risk <= 0.0)
        {
         candidate.reject_reason = ASG_REJECT_DATA;
         candidate.reject_text = "ATR is unavailable for the stop-loss";
         return false;
        }
      STriggerQuality quality = CCandlePatterns::Quality(ctx.rates, ArraySize(ctx.rates));
      candidate.body_ratio = quality.body_ratio;
      candidate.close_position = quality.close_position;
      candidate.strict_trigger = true;
      candidate.entry = last_bar.close;
      candidate.anchor = channel_edge;
      candidate.pullback_token = ctx.Bar(2).time;
      candidate.custom_plan = true;
      candidate.rescale_custom_tp = true;
      candidate.custom_sl = (direction == ASG_DIRECTION_BUY) ? last_bar.close - risk : last_bar.close + risk;
      candidate.custom_tp1 = (direction == ASG_DIRECTION_BUY) ? last_bar.close + risk * style.tp1_r :
                                                                  last_bar.close - risk * style.tp1_r;
      candidate.custom_tp2 = (direction == ASG_DIRECTION_BUY) ? last_bar.close + risk * style.tp2_r :
                                                                  last_bar.close - risk * style.tp2_r;
      candidate.ema20_location_atr = (ctx.atr > 0.0) ? chase_distance / ctx.atr : 0.0;
      candidate.chase = false;
      candidate.valid = true;
      candidate.direction = direction;
      candidate.reject_reason = ASG_REJECT_NONE;
      candidate.reject_text = "";
      return true;
     }
  };

#endif // ASG_DONCHIAN_BREAKOUT_MQH
