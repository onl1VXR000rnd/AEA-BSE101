//+------------------------------------------------------------------+
//| Inputs.mqh                                                        |
//| User-facing EA inputs and conversion into a runtime config        |
//+------------------------------------------------------------------+
#ifndef ASG_INPUTS_MQH
#define ASG_INPUTS_MQH

#include "../Core/Types.mqh"

input group "General"
input ENUM_ASG_PROFILE   InpProfile            = ASG_PROFILE_STANDARD;
input ENUM_ASG_STRATEGY  InpStrategy           = ASG_STRATEGY_TREND_PULLBACK;
input ENUM_ASG_STYLE     InpStyle              = ASG_STYLE_DAY;
input bool               InpAutoResume         = false;

input group "Auto Mode"
input string             InpAutoGateFile       = ASG_AUTO_GATE_FILE_DEFAULT;
input bool               InpAutoAllowUnapprovedInTester = false;

input group "SMC"
input bool               InpSmcEnabled         = false;

input group "Symbols"
input bool               InpScannerEnabled     = false;
input string             InpScannerSymbols     = ASG_DEFAULT_SCANNER_SYMBOLS;
input string             InpSymbolOverride     = "";

input group "Time"
input ENUM_ASG_TIME_RULE InpServerTimeRule     = ASG_TIME_AUTO;
input double             InpServerBaseOffset   = 0.0;

input group "Risk"
input double             InpRiskPercent        = 0.0;

input group "Cost"
input double             InpCommissionPerLot   = -1.0;
input int                InpSlippagePoints     = 0;

input group "News"
input int                InpNewsBeforeMin      = -1;
input int                InpNewsAfterMin       = -1;

input group "History"
input int                InpReplayBars         = 500;

input group "Alert"
input int                InpAlertGradeA        = ASG_DEFAULT_ALERTS_GRADE_A;
input int                InpAlertGradeB        = ASG_DEFAULT_ALERTS_GRADE_B;
input int                InpAlertGradeC        = ASG_DEFAULT_ALERTS_GRADE_C;
input int                InpAlertSetup         = ASG_DEFAULT_ALERTS_SETUP;
input int                InpAlertExit          = ASG_DEFAULT_ALERTS_EXIT;
input int                InpAlertNews          = ASG_DEFAULT_ALERTS_NEWS;
input int                InpAlertRollover      = ASG_DEFAULT_ALERTS_ROLLOVER;
input int                InpAlertData          = ASG_DEFAULT_ALERTS_DATA;

input group "Display"
input ENUM_ASG_LABEL_DENSITY InpLabelDensity   = ASG_DENSITY_STANDARD;
input int                InpHudZoom            = 100;

input group "Debug"
input bool               InpRunSelfTest        = false;
input bool               InpDebugLog           = false;

SAsgConfig BuildRuntimeConfig(void)
  {
   SAsgConfig cfg;
   cfg.default_profile        = InpProfile;
   cfg.default_strategy       = InpStrategy;
   cfg.auto_gate_file         = InpAutoGateFile;
   cfg.auto_allow_unapproved_tester = InpAutoAllowUnapprovedInTester;
   cfg.default_style          = InpStyle;
   cfg.auto_resume            = InpAutoResume;
   cfg.smc_enabled            = InpSmcEnabled;
   cfg.scanner_enabled        = InpScannerEnabled;
   cfg.scanner_symbols        = InpScannerSymbols;
   cfg.symbol_override        = InpSymbolOverride;
   cfg.server_time_rule       = InpServerTimeRule;
   cfg.server_base_offset_hours = InpServerBaseOffset;
   cfg.risk_percent           = InpRiskPercent;
   cfg.commission_per_lot     = InpCommissionPerLot;
   cfg.slippage_points        = InpSlippagePoints;
   cfg.news_before_min        = InpNewsBeforeMin;
   cfg.news_after_min         = InpNewsAfterMin;
   cfg.replay_bars            = InpReplayBars;
   cfg.alert_grade_a          = InpAlertGradeA;
   cfg.alert_grade_b          = InpAlertGradeB;
   cfg.alert_grade_c          = InpAlertGradeC;
   cfg.alert_setup            = InpAlertSetup;
   cfg.alert_exit             = InpAlertExit;
   cfg.alert_news             = InpAlertNews;
   cfg.alert_rollover         = InpAlertRollover;
   cfg.alert_data             = InpAlertData;
   cfg.label_density          = InpLabelDensity;
   cfg.hud_zoom               = InpHudZoom;
   cfg.run_self_test          = InpRunSelfTest;
   cfg.debug_log              = InpDebugLog;
   return cfg;
  }

#endif // ASG_INPUTS_MQH
