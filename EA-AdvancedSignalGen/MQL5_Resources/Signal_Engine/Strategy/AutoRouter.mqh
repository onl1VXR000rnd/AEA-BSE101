//+------------------------------------------------------------------+
//| AutoRouter.mqh                                                    |
//| Blueprint Chapter 13: Auto mode routing by regime and profile     |
//+------------------------------------------------------------------+
#ifndef ASG_AUTO_ROUTER_MQH
#define ASG_AUTO_ROUTER_MQH

#include "../Core/Defines.mqh"
#include "../Core/Enums.mqh"
#include "../Config/GateRegistry.mqh"

struct SAutoRouteEntry
  {
   ENUM_ASG_STRATEGY       strategy;
   bool                    fallback;
  };

struct SAutoRoute
  {
   SAutoRouteEntry         entries[ASG_AUTO_MAX_ROUTE];
   int                     count;
   bool                    require_grade_a;
  };

class CAutoRouter
  {
private:
   static void             Append(SAutoRoute &route, const ENUM_ASG_STRATEGY strategy,
                                  const bool fallback)
     {
      if(route.count >= ASG_AUTO_MAX_ROUTE)
         return;
      route.entries[route.count].strategy = strategy;
      route.entries[route.count].fallback = fallback;
      route.count++;
     }

   static void             BuildBaseRoute(const ENUM_ASG_PROFILE profile,
                                          const ENUM_ASG_REGIME regime, SAutoRoute &route)
     {
      if(regime == ASG_REGIME_TREND)
        {
         Append(route, ASG_STRATEGY_TREND_PULLBACK, false);
         if(profile == ASG_PROFILE_STANDARD || profile == ASG_PROFILE_ADAPTIVE)
           {
            Append(route, ASG_STRATEGY_DONCHIAN, true);
            Append(route, ASG_STRATEGY_PRICE_ACTION, true);
           }
         else
           {
            Append(route, ASG_STRATEGY_DONCHIAN, false);
            Append(route, ASG_STRATEGY_PRICE_ACTION, false);
           }
         return;
        }
      if(regime == ASG_REGIME_EXPANSION)
        {
         Append(route, ASG_STRATEGY_DONCHIAN, false);
         if(profile == ASG_PROFILE_ADAPTIVE)
            Append(route, ASG_STRATEGY_TREND_PULLBACK, false);
         else if(profile == ASG_PROFILE_AGGRESSIVE)
           {
            Append(route, ASG_STRATEGY_TREND_PULLBACK, false);
            Append(route, ASG_STRATEGY_PRICE_ACTION, false);
           }
         return;
        }
      if(regime == ASG_REGIME_RANGE)
        {
         Append(route, ASG_STRATEGY_MEAN_REVERSION, false);
         if(profile == ASG_PROFILE_ADAPTIVE || profile == ASG_PROFILE_AGGRESSIVE)
            Append(route, ASG_STRATEGY_PRICE_ACTION, false);
         return;
        }
      if(regime == ASG_REGIME_TRANSITION)
        {
         Append(route, ASG_STRATEGY_PRICE_ACTION, false);
         if(profile == ASG_PROFILE_STANDARD)
            route.require_grade_a = true;
         else if(profile == ASG_PROFILE_ADAPTIVE)
            Append(route, ASG_STRATEGY_TREND_PULLBACK, false);
         else
           {
            Append(route, ASG_STRATEGY_TREND_PULLBACK, false);
            Append(route, ASG_STRATEGY_DONCHIAN, false);
           }
         return;
        }
     }

   static void             ApplySessionWindow(const bool s4_window_active, SAutoRoute &route)
     {
      if(!s4_window_active)
         return;
      SAutoRoute before = route;
      route.count = 0;
      Append(route, ASG_STRATEGY_SESSION_BREAK, false);
      for(int i = 0; i < before.count; i++)
        {
         if(before.entries[i].strategy == ASG_STRATEGY_MEAN_REVERSION)
            continue;
         Append(route, before.entries[i].strategy, before.entries[i].fallback);
        }
     }

public:
   static void             Build(const ENUM_ASG_PROFILE profile, const ENUM_ASG_REGIME regime,
                                 const bool s4_window_active, const ENUM_ASG_STYLE style,
                                 const ENUM_ASG_SYMBOL_CLASS symbol_class,
                                 CGateRegistry *gate, SAutoRoute &route,
                                 const bool bypass_gate = false)
     {
      route.count = 0;
      route.require_grade_a = false;
      if(regime == ASG_REGIME_SHOCK || (gate == NULL && !bypass_gate))
         return;

      BuildBaseRoute(profile, regime, route);
      ApplySessionWindow(s4_window_active, route);

      if(bypass_gate)
         return;

      SAutoRoute filtered;
      filtered.count = 0;
      filtered.require_grade_a = route.require_grade_a;
      for(int i = 0; i < route.count; i++)
        {
         if(!gate.IsApproved(route.entries[i].strategy, profile, style, symbol_class))
            continue;
         Append(filtered, route.entries[i].strategy, route.entries[i].fallback);
        }
      route = filtered;
     }

   static bool             HasFallback(const SAutoRoute &route)
     {
      for(int i = 0; i < route.count; i++)
         if(route.entries[i].fallback)
            return true;
      return false;
     }

   static string           Describe(const SAutoRoute &route)
     {
      string text = "";
      for(int i = 0; i < route.count; i++)
        {
         if(i > 0)
            text += (route.entries[i].fallback ? " | " : " + ");
         text += (route.entries[i].fallback ? "backup " : "") +
                 IntegerToString((int)route.entries[i].strategy + 1);
        }
      return (StringLen(text) > 0) ? text : "none";
     }
  };

#endif // ASG_AUTO_ROUTER_MQH
