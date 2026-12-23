//+------------------------------------------------------------------+
//| FilterChain.mqh                                                   |
//| Ordered filter chain with per-filter rejection counters           |
//+------------------------------------------------------------------+
#ifndef ASG_FILTER_CHAIN_MQH
#define ASG_FILTER_CHAIN_MQH

#include "Filters.mqh"

class CFilterChain
  {
private:
   CFilterSession          m_session;
   CFilterNews             m_news;
   CFilterCost             m_cost;
   CFilterHtfTrend         m_htf;
   CFilterAdx              m_adx;
   CFilterVolatility       m_volatility;
   int                     m_rejects[6];
   int                     m_passes;

   static int              FilterBit(const int index)
     {
      if(index == 0)
         return ASG_FILTER_SESSION;
      if(index == 1)
         return ASG_FILTER_NEWS;
      if(index == 2)
         return ASG_FILTER_COST;
      if(index == 3)
         return ASG_FILTER_HTF;
      if(index == 4)
         return ASG_FILTER_ADX;
      return ASG_FILTER_VOLATILITY;
     }

public:
                        CFilterChain(void) { ResetCounters(); }

   void                    ResetCounters(void)
     {
      for(int i = 0; i < 6; i++)
         m_rejects[i] = 0;
      m_passes = 0;
     }

   int                     RejectCount(const int index) const
     {
      if(index < 0 || index >= 6)
         return 0;
      return m_rejects[index];
     }

   int                     PassCount(void) const { return m_passes; }

   bool                    Evaluate(const SFilterRequest &request, SFilterDecision &decision,
                                   int &failed_index)
     {
      failed_index = -1;
      decision.pass = true;
      decision.reason = ASG_REJECT_NONE;
      decision.text = "";
      decision.news_risk = request.news_risk;
      CFilterBase *filters[6];
      filters[0] = GetPointer(m_session);
      filters[1] = GetPointer(m_news);
      filters[2] = GetPointer(m_cost);
      filters[3] = GetPointer(m_htf);
      filters[4] = GetPointer(m_adx);
      filters[5] = GetPointer(m_volatility);
      for(int i = 0; i < 6; i++)
        {
         bool active = ((request.flags & FilterBit(i)) != 0);
         SFilterDecision local;
         if(!filters[i].Check(request, local))
           {
            decision = local;
            failed_index = i;
            m_rejects[i]++;
            return false;
           }
         if(active && local.news_risk)
            decision.news_risk = true;
        }
      m_passes++;
      return true;
     }
  };

#endif // ASG_FILTER_CHAIN_MQH
