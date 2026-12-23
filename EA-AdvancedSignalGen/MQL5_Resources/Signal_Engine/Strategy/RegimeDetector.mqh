//+------------------------------------------------------------------+
//| RegimeDetector.mqh                                                |
//| Market regime classification with profile hysteresis              |
//+------------------------------------------------------------------+
#ifndef ASG_REGIME_DETECTOR_MQH
#define ASG_REGIME_DETECTOR_MQH

#include "../Core/Types.mqh"
#include "../Config/ProfilePresets.mqh"
#include "../Config/StrategyPresets.mqh"

class CRegimeDetector
  {
private:
   ENUM_ASG_REGIME         m_stable[ASG_PROFILE_COUNT];
   ENUM_ASG_REGIME         m_pending[ASG_PROFILE_COUNT];
   int                     m_pending_bars[ASG_PROFILE_COUNT];

   static int              HoldBars(const ENUM_ASG_PROFILE profile)
     {
      if(profile == ASG_PROFILE_AGGRESSIVE)
         return 1;
      return 2;
     }

public:
                        CRegimeDetector(void)
     {
      for(int i = 0; i < ASG_PROFILE_COUNT; i++)
        {
         m_stable[i] = ASG_REGIME_TRANSITION;
         m_pending[i] = ASG_REGIME_TRANSITION;
         m_pending_bars[i] = 0;
        }
     }

   void                    Reset(void)
     {
      for(int i = 0; i < ASG_PROFILE_COUNT; i++)
        {
         m_stable[i] = ASG_REGIME_TRANSITION;
         m_pending[i] = ASG_REGIME_TRANSITION;
         m_pending_bars[i] = 0;
        }
     }

   ENUM_ASG_REGIME         Current(const ENUM_ASG_PROFILE profile) const
     {
      int index = (int)profile;
      if(index < 0 || index >= ASG_PROFILE_COUNT)
         return ASG_REGIME_TRANSITION;
      return m_stable[index];
     }

   ENUM_ASG_REGIME         Classify(const ENUM_ASG_PROFILE profile, const ENUM_ASG_BIAS bias,
                                    const double adx, const double adx_prev,
                                    const double atr_ratio) const
     {
      SProfileRules rules = CProfilePresets::Get(profile);
      if(atr_ratio >= rules.shock_ratio)
         return ASG_REGIME_SHOCK;
      if(bias != ASG_BIAS_UNCERTAIN && adx >= 22.0 && adx >= adx_prev)
         return ASG_REGIME_TREND;
      if(atr_ratio >= 1.5 || (adx >= 25.0 && adx > adx_prev + 3.0))
         return ASG_REGIME_EXPANSION;
      if(adx < 20.0 && atr_ratio <= 1.2)
         return ASG_REGIME_RANGE;
      return ASG_REGIME_TRANSITION;
     }

   ENUM_ASG_REGIME         Update(const ENUM_ASG_PROFILE profile, const ENUM_ASG_REGIME candidate)
     {
      int index = (int)profile;
      if(index < 0 || index >= ASG_PROFILE_COUNT)
         return candidate;
      if(candidate == m_stable[index])
        {
         m_pending[index] = candidate;
         m_pending_bars[index] = 0;
         return m_stable[index];
        }
      if(candidate != m_pending[index])
        {
         m_pending[index] = candidate;
         m_pending_bars[index] = 1;
        }
      else
         m_pending_bars[index]++;
      if(m_pending_bars[index] >= HoldBars(profile))
        {
         m_stable[index] = candidate;
         m_pending_bars[index] = 0;
        }
      return m_stable[index];
     }

   static bool             IsPrimaryForS1(const ENUM_ASG_REGIME regime)
     {
      return regime == ASG_REGIME_TREND;
     }

   static bool             IsFallbackForS1(const ENUM_ASG_REGIME regime)
     {
      return regime == ASG_REGIME_EXPANSION;
     }

   static int              RegimeFitScore(const ENUM_ASG_REGIME regime)
     {
      return RegimeFitScore(ASG_STRATEGY_TREND_PULLBACK, regime);
     }

   static bool             IsPrimaryFor(const ENUM_ASG_STRATEGY strategy,
                                        const ENUM_ASG_REGIME regime)
     {
      if(strategy == ASG_STRATEGY_TREND_PULLBACK)
         return regime == ASG_REGIME_TREND;
      if(strategy == ASG_STRATEGY_DONCHIAN)
         return regime == ASG_REGIME_EXPANSION;
      if(strategy == ASG_STRATEGY_MEAN_REVERSION)
         return regime == ASG_REGIME_RANGE;
      if(strategy == ASG_STRATEGY_SESSION_BREAK)
         return regime == ASG_REGIME_EXPANSION || regime == ASG_REGIME_TRANSITION;
      if(strategy == ASG_STRATEGY_PRICE_ACTION)
         return regime == ASG_REGIME_TREND || regime == ASG_REGIME_TRANSITION;
      return false;
     }

   static bool             IsFallbackFor(const ENUM_ASG_STRATEGY strategy,
                                         const ENUM_ASG_REGIME regime)
     {
      if(strategy == ASG_STRATEGY_TREND_PULLBACK)
         return regime == ASG_REGIME_EXPANSION;
      if(strategy == ASG_STRATEGY_DONCHIAN)
         return regime == ASG_REGIME_TREND;
      if(strategy == ASG_STRATEGY_MEAN_REVERSION)
         return false;
      if(strategy == ASG_STRATEGY_SESSION_BREAK)
         return regime == ASG_REGIME_TREND || regime == ASG_REGIME_RANGE;
      if(strategy == ASG_STRATEGY_PRICE_ACTION)
         return regime == ASG_REGIME_RANGE;
      return false;
     }

   static int              RegimeFitScore(const ENUM_ASG_STRATEGY strategy,
                                          const ENUM_ASG_REGIME regime)
     {
      if(IsPrimaryFor(strategy, regime))
         return 20;
      if(IsFallbackFor(strategy, regime))
         return 12;
      return 0;
     }
  };

#endif // ASG_REGIME_DETECTOR_MQH
