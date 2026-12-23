//+------------------------------------------------------------------+
//| Types.mqh                                                         |
//| Plain data contracts shared across engine modules                 |
//+------------------------------------------------------------------+
#ifndef ASG_TYPES_MQH
#define ASG_TYPES_MQH

#include "Defines.mqh"
#include "Enums.mqh"

struct SProfileRules
  {
   string            name;
   int               min_score;
   int               min_score_scalping;
   int               min_score_by_regime[ASG_REGIME_COUNT];
   int               max_signals_per_pullback;
   int               min_bars_between_same_direction;
   bool              allow_bias_uncertain;
   bool              allow_counter_trend;
   double            atr_min_ratio;
   double            atr_max_ratio;
   double            high_vol_ratio;
   double            shock_ratio;
   int               news_guard_before_min;
   int               news_guard_after_min;
   int               news_risk_before_min;
   int               news_risk_after_min;
   double            max_cost_r[ASG_STYLE_COUNT];
  };

struct SStyleRules
  {
   string            name;
   ENUM_TIMEFRAMES   default_tf;
   ENUM_TIMEFRAMES   bias_tf;
   double            sl_min_atr;
   double            sl_max_atr;
   double            tp1_r;
   double            tp2_r;
   int               time_stop_bars;
   bool              news_holds_signals;
   double            macro_weight;
   double            default_risk_percent;
  };

struct SAsgConfig
  {
   ENUM_ASG_PROFILE        default_profile;
   ENUM_ASG_STRATEGY       default_strategy;
   string                  auto_gate_file;
   bool                    auto_allow_unapproved_tester;
   ENUM_ASG_STYLE          default_style;
   bool                    auto_resume;
   bool                    smc_enabled;
   bool                    scanner_enabled;
   string                  scanner_symbols;
   string                  symbol_override;
   ENUM_ASG_TIME_RULE      server_time_rule;
   double                  server_base_offset_hours;
   double                  risk_percent;
   double                  commission_per_lot;
   int                     slippage_points;
   int                     news_before_min;
   int                     news_after_min;
   int                     replay_bars;
   int                     alert_grade_a;
   int                     alert_grade_b;
   int                     alert_grade_c;
   int                     alert_setup;
   int                     alert_exit;
   int                     alert_news;
   int                     alert_rollover;
   int                     alert_data;
   ENUM_ASG_LABEL_DENSITY  label_density;
   int                     hud_zoom;
   bool                    run_self_test;
   bool                    debug_log;
  };

struct SAsgState
  {
   ENUM_ASG_PROFILE        profile;
   ENUM_ASG_STRATEGY       strategy;
   ENUM_ASG_STYLE          style;
   bool                    smc_enabled;
   bool                    scanner_enabled;
   int                     zoom_index;
   bool                    collapsed;
   ENUM_ASG_TAB            active_tab;
   double                  risk_percent;
   bool                    risk_custom;
   bool                    engine_was_running;
   int                     filter_flags;
   int                     overlay_flags;
   bool                    alert_sound;
   bool                    alert_push;
  };

struct SResolvedSymbol
  {
   bool                    valid;
   string                  requested_symbol;
   string                  broker_symbol;
   string                  canonical;
   string                  prefix;
   string                  suffix;
   string                  base_currency;
   string                  profit_currency;
   ENUM_ASG_SYMBOL_CLASS   symbol_class;
   int                     digits;
   double                  point;
   double                  tick_size;
   double                  tick_value;
   double                  contract_size;
   double                  volume_min;
   double                  volume_max;
   double                  volume_step;
   int                     stops_level_points;
   int                     freeze_level_points;
   long                    trade_mode;
   bool                    trade_disabled;
   bool                    override_applied;
   string                  error;
   string                  warning;
  };

struct SSymbolContext
  {
   bool                    valid;
   string                  symbol;
   string                  canonical;
   ENUM_ASG_SYMBOL_CLASS   symbol_class;
   int                     digits;
   double                  point;
   double                  bid;
   double                  ask;
   double                  spread_price;
   int                     spread_points;
   datetime                tick_time;
   datetime                tick_time_utc;
   long                    tick_age_seconds;
   double                  bid_size;
   double                  ask_size;
   bool                    stale;
   bool                    trade_disabled;
   string                  error;
   datetime                updated_utc;
  };

struct STimeSnapshot
  {
   datetime                server_time;
   datetime                utc_time;
   datetime                local_time;
   datetime                wib_time;
   ENUM_ASG_TIME_RULE      rule;
   bool                    rule_unsure;
   bool                    detected_from_history;
   double                  base_offset_hours;
   int                     offset_seconds_now;
   ENUM_ASG_SESSION        session;
   bool                    market_open;
   bool                    rollover_risk;
   long                    seconds_to_rollover;
   string                  warning;
  };

struct SDataReadiness
  {
   bool                    ready;
   int                     signal_bars;
   int                     signal_required;
   int                     bias_bars;
   int                     bias_required;
   int                     momentum_bars;
   int                     momentum_required;
   string                  progress_text;
   string                  blocking_reason;
  };

struct SCostEstimate
  {
   bool                    valid;
   bool                    commission_known;
   double                  spread_price;
   double                  commission_per_lot;
   double                  spread_cost_r;
   double                  commission_cost_r;
   double                  slippage_cost_r;
   double                  total_cost_r;
   double                  max_cost_r;
   bool                    passes;
   string                  reason;
  };

struct SLogEntry
  {
   datetime                time_utc;
   datetime                time_server;
   datetime                time_local;
   ENUM_ASG_LOG_LEVEL      level;
   string                  message;
  };

struct SSignal
  {
   ulong                   id;
   string                  symbol;
   ENUM_TIMEFRAMES         timeframe;
   datetime                bar_time;
   datetime                bar_time_utc;
   ENUM_ASG_PROFILE        profile;
   ENUM_ASG_STRATEGY       strategy;
   ENUM_ASG_STYLE          style;
   ENUM_ASG_DIRECTION      direction;
   ENUM_ASG_PATTERN        pattern;
   double                  entry;
   double                  sl;
   double                  tp1;
   double                  tp2;
   double                  rr_tp1;
   double                  rr_tp2;
   double                  atr;
   double                  spread;
   double                  cost_r;
   int                     score_base;
   int                     mod_macro;
   int                     mod_smc;
   int                     bonus_auto;
   int                     score;
   ENUM_ASG_GRADE          grade;
   bool                    smc_enabled;
   string                  smc_summary;
   ENUM_ASG_BIAS           bias;
   ENUM_ASG_MOMENTUM       momentum;
   ENUM_ASG_REGIME         regime;
   ENUM_ASG_SESSION        session;
   int                     tags;
   datetime                pullback_token;
   ENUM_ASG_ENTRY_STATE    entry_state;
   ENUM_ASG_ORIGIN         origin;
   ENUM_ASG_REJECT_REASON  reject_reason;
   ENUM_ASG_SIGNAL_STATUS  status;
   bool                    spread_stop;
   double                  result_tp1_r;
   double                  result_tp2_r;
   double                  mfe_r;
   double                  mae_r;
   string                  ea_version;
  };

struct STradePlan
  {
   bool                    valid;
   ENUM_ASG_DIRECTION      direction;
   double                  entry;
   double                  sl;
   double                  tp1;
   double                  tp2;
   double                  risk_distance;
   double                  reward_tp1_r;
   double                  reward_tp2_r;
   string                  reason;
  };

struct SHudSnapshot
  {
   ENUM_ASG_ENGINE_STATE   engine_state;
   bool                    engine_active;
   string                  state_label;
   string                  status_headline;
   string                  status_detail;
   string                  symbol;
   string                  chart_symbol;
   string                  timeframe_text;
   string                  class_text;
   bool                    market_valid;
   string                  market_error;
   bool                    market_open;
   string                  session_text;
   string                  rollover_text;
   string                  server_time_text;
   string                  utc_time_text;
   string                  local_time_text;
   string                  server_offset_text;
   string                  time_rule_text;
   string                  time_warning;
   double                  bid;
   double                  ask;
   int                     spread_points;
   double                  atr;
   bool                    atr_valid;
   double                  adx;
   bool                    adx_valid;
   bool                    cost_valid;
   bool                    commission_known;
   double                  commission_per_lot;
   double                  max_cost_r;
   bool                    cost_gate_passed;
   string                  cost_text;
   bool                    data_ready;
   string                  data_progress;
   bool                    tf_mismatch;
   ENUM_TIMEFRAMES         suggested_timeframe;
   string                  suggested_timeframe_text;
   string                  configured_symbols;
   int                     configured_symbol_count;
   string                  lot_text;
   bool                    lot_valid;
   bool                    lot_below_min;
   bool                    scanner_enabled;
   bool                    scanner_owner;
   string                  scanner_meta;
   string                  scanner_exposure;
   int                     scanner_row_count;
   string                  scanner_symbols[ASG_SCANNER_MAX_ROWS];
   string                  scanner_lines[ASG_SCANNER_MAX_ROWS];
   int                     news_line_count;
   string                  news_lines[ASG_NEWS_HUD_LINES];
   int                     macro_line_count;
   string                  macro_lines[3];
  };

#endif // ASG_TYPES_MQH
