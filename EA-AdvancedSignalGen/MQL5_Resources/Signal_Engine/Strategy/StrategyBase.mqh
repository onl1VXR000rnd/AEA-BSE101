//+------------------------------------------------------------------+
//| StrategyBase.mqh                                                  |
//| Candidate contract and abstract base for signal strategies        |
//+------------------------------------------------------------------+
#ifndef ASG_STRATEGY_BASE_MQH
#define ASG_STRATEGY_BASE_MQH

#include "../Core/Types.mqh"
#include "../Signal/SignalContext.mqh"

struct SSignalCandidate
  {
   bool                    valid;
   ENUM_ASG_STRATEGY       strategy;
   ENUM_ASG_STYLE          style;
   ENUM_ASG_DIRECTION      direction;
   ENUM_ASG_PATTERN        pattern;
   double                  entry;
   double                  anchor;
   double                  ema20_location_atr;
   double                  body_ratio;
   double                  close_position;
   double                  pullback_low;
   double                  pullback_high;
   int                     pullback_bars_ago;
   datetime                pullback_token;
   bool                    strict_trigger;
   bool                    chase;
   bool                    custom_plan;
   bool                    rescale_custom_tp;
   double                  custom_sl;
   double                  custom_tp1;
   double                  custom_tp2;
   double                  sl_buffer_atr;
   datetime                guard_token;
   ENUM_ASG_REJECT_REASON  reject_reason;
   string                  reject_text;
  };

class IStrategy
  {
public:
   virtual                 ~IStrategy(void) {}
   virtual ENUM_ASG_STRATEGY Id(void) const { return ASG_STRATEGY_TREND_PULLBACK; }
   virtual string             Name(void) const { return ""; }
   virtual bool               Evaluate(const CSignalContext &context, const ENUM_ASG_PROFILE profile,
                                       const ENUM_ASG_REGIME regime, SSignalCandidate &candidate)
     {
      ClearCandidate(candidate, ASG_STRATEGY_TREND_PULLBACK);
      return false;
     }
   virtual void               OnSignalEmitted(const ENUM_ASG_PROFILE profile,
                                              const ENUM_ASG_DIRECTION direction) { }

protected:
   static void             ClearCandidate(SSignalCandidate &candidate,
                                          const ENUM_ASG_STRATEGY strategy)
     {
      candidate.valid = false;
      candidate.strategy = strategy;
      candidate.direction = ASG_DIRECTION_NONE;
      candidate.pattern = ASG_PATTERN_NONE;
      candidate.entry = 0.0;
      candidate.anchor = 0.0;
      candidate.ema20_location_atr = 0.0;
      candidate.body_ratio = 0.0;
      candidate.close_position = 0.5;
      candidate.pullback_low = 0.0;
      candidate.pullback_high = 0.0;
      candidate.pullback_bars_ago = 0;
      candidate.pullback_token = 0;
      candidate.strict_trigger = false;
      candidate.chase = false;
      candidate.custom_plan = false;
      candidate.rescale_custom_tp = false;
      candidate.custom_sl = 0.0;
      candidate.custom_tp1 = 0.0;
      candidate.custom_tp2 = 0.0;
      candidate.sl_buffer_atr = 0.0;
      candidate.guard_token = 0;
      candidate.reject_reason = ASG_REJECT_NONE;
      candidate.reject_text = "";
     }
  };

#endif // ASG_STRATEGY_BASE_MQH
