//+------------------------------------------------------------------+
//| Filters.mqh                                                       |
//| Toggleable hard gates for cost, news, session, bias, ADX and ATR  |
//+------------------------------------------------------------------+
#ifndef ASG_FILTERS_MQH
#define ASG_FILTERS_MQH

#include "FilterBase.mqh"
#include "../Core/Defines.mqh"
#include "../Config/ProfilePresets.mqh"

class CFilterCost : public CFilterBase
  {
public:
   virtual string             Name(void) const override { return "COST"; }
   virtual bool               Check(const SFilterRequest &request, SFilterDecision &decision) override
     {
      SetDecision(decision, true, ASG_REJECT_NONE, "");
      if((request.flags & ASG_FILTER_COST) == 0)
         return true;
      if(!request.cost_valid)
        {
         SetDecision(decision, false, ASG_REJECT_DATA, "Cost estimate unavailable");
         return false;
        }
      if(request.cost_r > request.max_cost_r)
        {
         SetDecision(decision, false, ASG_REJECT_COST,
                     StringFormat("Cost %.2fR > %.2fR", request.cost_r, request.max_cost_r));
         return false;
        }
      return true;
     }
  };

class CFilterNews : public CFilterBase
  {
public:
   virtual string             Name(void) const override { return "NEWS"; }
   virtual bool               Check(const SFilterRequest &request, SFilterDecision &decision) override
     {
      SetDecision(decision, true, ASG_REJECT_NONE, "");
      if((request.flags & ASG_FILTER_NEWS) == 0)
         return true;
      decision.news_risk = request.news_risk;
      if(request.news_blocked)
        {
         SetDecision(decision, false, ASG_REJECT_NEWS, "High-impact news window");
         decision.news_risk = true;
         return false;
        }
      return true;
     }
  };

class CFilterSession : public CFilterBase
  {
public:
   virtual string             Name(void) const override { return "SESSION"; }
   virtual bool               Check(const SFilterRequest &request, SFilterDecision &decision) override
     {
      SetDecision(decision, true, ASG_REJECT_NONE, "");
      if((request.flags & ASG_FILTER_SESSION) == 0)
         return true;
      if(request.session == ASG_SESSION_LONDON || request.session == ASG_SESSION_NEW_YORK ||
         request.session == ASG_SESSION_OVERLAP)
         return true;
      SetDecision(decision, false, ASG_REJECT_SESSION, "Outside London/New York session");
      return false;
     }
  };

class CFilterHtfTrend : public CFilterBase
  {
public:
   virtual string             Name(void) const override { return "HTF_TREND"; }
   virtual bool               Check(const SFilterRequest &request, SFilterDecision &decision) override
     {
      SetDecision(decision, true, ASG_REJECT_NONE, "");
      if((request.flags & ASG_FILTER_HTF) == 0)
         return true;
      if(request.strategy == ASG_STRATEGY_MEAN_REVERSION ||
         request.strategy == ASG_STRATEGY_SESSION_BREAK)
         return true;
      SProfileRules rules = CProfilePresets::Get(request.profile);
      if(request.bias == ASG_BIAS_UNCERTAIN)
        {
         if(rules.allow_bias_uncertain)
            return true;
         SetDecision(decision, false, ASG_REJECT_BIAS, "Bias is uncertain");
         return false;
        }
      bool aligned = (request.direction == ASG_DIRECTION_BUY && request.bias == ASG_BIAS_BULLISH) ||
                     (request.direction == ASG_DIRECTION_SELL && request.bias == ASG_BIAS_BEARISH);
      if(aligned || rules.allow_counter_trend)
         return true;
      SetDecision(decision, false, ASG_REJECT_BIAS, "Bias opposes signal direction");
      return false;
     }
  };

class CFilterAdx : public CFilterBase
  {
public:
   virtual string             Name(void) const override { return "ADX"; }
   virtual bool               Check(const SFilterRequest &request, SFilterDecision &decision) override
     {
      SetDecision(decision, true, ASG_REJECT_NONE, "");
      if((request.flags & ASG_FILTER_ADX) == 0)
         return true;
      if(request.strategy != ASG_STRATEGY_TREND_PULLBACK)
         return true;
      if(request.adx_max_10 < request.adx_min)
        {
         SetDecision(decision, false, ASG_REJECT_REGIME, "ADX below strategy minimum");
         return false;
        }
      return true;
     }
  };

class CFilterVolatility : public CFilterBase
  {
public:
   virtual string             Name(void) const override { return "VOLATILITY"; }
   virtual bool               Check(const SFilterRequest &request, SFilterDecision &decision) override
     {
      SetDecision(decision, true, ASG_REJECT_NONE, "");
      if((request.flags & ASG_FILTER_VOLATILITY) == 0)
         return true;
      SProfileRules rules = CProfilePresets::Get(request.profile);
      if(request.atr_ratio < rules.atr_min_ratio || request.atr_ratio > rules.atr_max_ratio)
        {
         SetDecision(decision, false, ASG_REJECT_VOLATILITY, "ATR ratio outside profile range");
         return false;
        }
      return true;
     }
  };

#endif // ASG_FILTERS_MQH
