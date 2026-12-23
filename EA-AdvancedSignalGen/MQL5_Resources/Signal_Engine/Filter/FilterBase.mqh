//+------------------------------------------------------------------+
//| FilterBase.mqh                                                    |
//| Filter request contract and abstract filter base                  |
//+------------------------------------------------------------------+
#ifndef ASG_FILTER_BASE_MQH
#define ASG_FILTER_BASE_MQH

#include "../Core/Types.mqh"
#include "../Core/Enums.mqh"

struct SFilterRequest
  {
   ENUM_ASG_PROFILE        profile;
   ENUM_ASG_STYLE          style;
   ENUM_ASG_STRATEGY       strategy;
   ENUM_ASG_DIRECTION      direction;
   ENUM_ASG_BIAS           bias;
   ENUM_ASG_SESSION        session;
   ENUM_ASG_REGIME         regime;
   double                  atr_ratio;
   double                  adx_max_10;
   double                  adx_min;
   double                  cost_r;
   double                  max_cost_r;
   bool                    cost_valid;
   bool                    news_blocked;
   bool                    news_risk;
   int                     flags;
  };

struct SFilterDecision
  {
   bool                    pass;
   ENUM_ASG_REJECT_REASON  reason;
   string                  text;
   bool                    news_risk;
  };

class CFilterBase
  {
protected:
   static void             SetDecision(SFilterDecision &decision, const bool pass,
                                       const ENUM_ASG_REJECT_REASON reason, const string text)
     {
      decision.pass = pass;
      decision.reason = pass ? ASG_REJECT_NONE : reason;
      decision.text = text;
     }

public:
   virtual                 ~CFilterBase(void) {}
   virtual string             Name(void) const { return "Filter"; }
   virtual bool               Check(const SFilterRequest &request, SFilterDecision &decision)
     {
      SetDecision(decision, true, ASG_REJECT_NONE, "");
      return true;
     }
  };

#endif // ASG_FILTER_BASE_MQH
