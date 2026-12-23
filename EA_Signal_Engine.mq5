//+------------------------------------------------------------------+
//|                                          EA_Signal_Engine.mq5    |
//| EA-AdvancedSignalGen - signal-only analysis engine for MT5       |
//| No order placement, modification or execution of any kind.       |
//+------------------------------------------------------------------+
#property copyright "EA-AdvancedSignalGen"
#property link      "https://github.com/onl1VXR000rnd/AEA-BSE101"
#property version   "1.00"
#property description "Signal-only analytical engine. Manual execution only."

#include "MQL5_Resources/Signal_Engine/Core/Engine.mqh"

CEngine g_engine;

int OnInit()
  {
   return g_engine.OnInit();
  }

void OnDeinit(const int reason)
  {
   g_engine.OnDeinit(reason);
  }

void OnTick()
  {
   g_engine.OnTick();
  }

void OnTimer()
  {
   g_engine.OnTimer();
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   g_engine.OnChartEvent(id, lparam, dparam, sparam);
  }

double OnTester()
  {
   return g_engine.OnTester();
  }
