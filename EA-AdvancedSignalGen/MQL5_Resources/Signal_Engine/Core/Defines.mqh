//+------------------------------------------------------------------+
//| Defines.mqh                                                       |
//| Program identity, object naming, limits and shared constants     |
//+------------------------------------------------------------------+
#ifndef ASG_DEFINES_MQH
#define ASG_DEFINES_MQH

#define ASG_PROGRAM_NAME              "EA-AdvancedSignalGen"
#define ASG_PROGRAM_TITLE             "ADVANCED SIGNAL GEN"
#define ASG_VERSION                   "1.00"

#define ASG_OBJECT_PREFIX_BASE        "ASG_"
#define ASG_STATE_VERSION             1
#define ASG_STATE_FOLDER              "AdvancedSignalGen"
#define ASG_STATE_FILE_PREFIX         "state_"
#define ASG_LOG_FOLDER                "AdvancedSignalGen"
#define ASG_LOG_FILE_PREFIX           "log_"

#define ASG_PROFILE_COUNT             3
#define ASG_STYLE_COUNT               4
#define ASG_STRATEGY_COUNT            6
#define ASG_SYMBOL_CLASS_COUNT        5
#define ASG_SESSION_COUNT             5
#define ASG_VIEW_COUNT                4
#define ASG_AUTO_MAX_ROUTE            4
#define ASG_AUTO_MERGE_BONUS          5
#define ASG_AUTO_GATE_FILE_DEFAULT    "auto_gate_approvals.csv"
#define ASG_TAB_COUNT                 4
#define ASG_REGIME_COUNT              5
#define ASG_ZOOM_COUNT                9
#define ASG_MAX_SYMBOLS               11

#define ASG_BARS_SIGNAL_REQUIRED      300
#define ASG_BARS_BIAS_RECOMMENDED     250
#define ASG_BARS_BIAS_MIN             60
#define ASG_BARS_MOMENTUM_MIN         60
#define ASG_H1_WEEKS_REQUIRED         40
#define ASG_H1_DETECTION_BARS         12000

#define ASG_WARMUP_TIMEOUT_SECONDS    120
#define ASG_STALE_TICK_SECONDS        120
#define ASG_HUD_REFRESH_MS            250
#define ASG_PERF_TICK_BUDGET_US       1000
#define ASG_PERF_BAR_BUDGET_US        50000
#define ASG_PERF_OBJECT_LIMIT         800
#define ASG_HUD_LOG_LINES             5
#define ASG_HUD_LOG_MAX_CHARS         60
#define ASG_HUD_LABEL_MAX_CHARS       63
#define ASG_HUD_BASE_WIDTH            440
#define ASG_HUD_ROW_HEIGHT            22
#define ASG_HUD_MARGIN                8
#define ASG_HUD_BASE_FONT             8
#define ASG_HUD_ROW_GAP               4
#define ASG_HUD_CONTENT_PAD           8
#define ASG_HUD_PRIMARY_BUTTON_H      26
#define ASG_HUD_MARKET_LINE_H         16
#define ASG_HUD_STATUS_CARD_H         44
#define ASG_HUD_RISK_HINT_H           12
#define ASG_HUD_LOG_LINE_H            13
#define ASG_HUD_LOG_LABEL_H           14
#define ASG_HUD_HEADER_H              24
#define ASG_HUD_PROFILE_H             24
#define ASG_HUD_TAB_H                 22
#define ASG_HUD_DROPDOWN_ITEM_H       22
#define ASG_HUD_ONE_CLICK_OFFSET      38
#define ASG_HUD_OHLC_OFFSET           18

#define ASG_RISK_MIN_PERCENT          0.05
#define ASG_RISK_MAX_PERCENT          5.00

#define ASG_SECONDS_MINUTE            60
#define ASG_SECONDS_HOUR              3600
#define ASG_SECONDS_DAY               86400
#define ASG_THIRD_PARTY_BUFFER        64

#define ASG_SERVER_OFFSET_MIN_HOURS   (-12)
#define ASG_SERVER_OFFSET_MAX_HOURS   14
#define ASG_SERVER_OFFSET_STEP_SEC    1800
#define ASG_SERVER_CLOSE_TOLERANCE_SEC 1200

#define ASG_COMMISSION_LOOKBACK_DAYS  90
#define ASG_COMMISSION_MAX_SAMPLES    20

#define ASG_ALERT_POPUP               1
#define ASG_ALERT_SOUND               2
#define ASG_ALERT_PUSH                4

#define ASG_DEFAULT_ALERTS_GRADE_A    7
#define ASG_DEFAULT_ALERTS_GRADE_B    3
#define ASG_DEFAULT_ALERTS_GRADE_C    2
#define ASG_DEFAULT_ALERTS_SETUP      0
#define ASG_DEFAULT_ALERTS_EXIT       2
#define ASG_DEFAULT_ALERTS_NEWS       2
#define ASG_DEFAULT_ALERTS_ROLLOVER   2
#define ASG_DEFAULT_ALERTS_DATA       3
#define ASG_ALERT_PUSH_BATCH_SEC      15
#define ASG_ALERT_PUSH_MAX_LINES      8
#define ASG_ALERT_PUSH_MAX_CHARS      250
#define ASG_ALERT_SOUND_MIN_GAP_SEC   1
#define ASG_ALERT_NEWS_LEAD_SEC       1800
#define ASG_ALERT_ROLLOVER_LEAD_SEC   900
#define ASG_ALERT_DEDUPE_RING         64

#define ASG_DEFAULT_SCANNER_SYMBOLS   "XAUUSD,XAGUSD,USTEC,EURUSD,GBPUSD,AUDUSD,NZDUSD,USDCAD,USDJPY,EURJPY,GBPJPY"
#define ASG_SCANNER_MAX_ROWS          11
#define ASG_SCANNER_TIMER_MS          250
#define ASG_SCANNER_OWNER_GLOBAL      "ASG_SCANNER_OWNER"
#define ASG_SCANNER_OWNER_TS_GLOBAL   "ASG_SCANNER_OWNER_TS"
#define ASG_SCANNER_OWNER_TTL_SEC     15
#define ASG_NEWS_HUD_LINES            5
#define ASG_MACRO_LOOKBACK_DAYS       22
#define ASG_MACRO_MAJORS              "USD,EUR,GBP,JPY,AUD,NZD,CAD,CHF"

// Risk tag bits used by signal records and the HUD.
#define ASG_TAG_ROLLOVER_RISK         0x0001
#define ASG_TAG_NEWS_RISK             0x0002
#define ASG_TAG_COUNTER_TREND         0x0004
#define ASG_TAG_HIGH_VOLATILITY       0x0008
#define ASG_TAG_SHORT_HISTORY         0x0010
#define ASG_TAG_TF_MISMATCH           0x0020
#define ASG_TAG_SPREAD_STOP           0x0040
#define ASG_TAG_OPPOSITE_SIGNAL       0x0080
#define ASG_TAG_LOW_SAMPLE            0x0100
#define ASG_TAG_WEAK_LAST_50          0x0200
#define ASG_TAG_EXPERIMENTAL          0x0400
#define ASG_TAG_LATE                  0x0800
#define ASG_TAG_SHADOW                0x1000
#define ASG_SIGNAL_HISTORY_LIMIT      300

#define ASG_FILTER_HTF                0x0001
#define ASG_FILTER_ADX                0x0002
#define ASG_FILTER_VOLATILITY         0x0004
#define ASG_FILTER_SESSION            0x0008
#define ASG_FILTER_COST               0x0010
#define ASG_FILTER_NEWS               0x0020
#define ASG_FILTER_DEFAULT_MASK       (ASG_FILTER_HTF | ASG_FILTER_ADX | ASG_FILTER_VOLATILITY | ASG_FILTER_COST | ASG_FILTER_NEWS)

#define ASG_OVERLAY_EMA               0x0001
#define ASG_OVERLAY_BOLLINGER         0x0002
#define ASG_OVERLAY_DONCHIAN          0x0004
#define ASG_OVERLAY_RSI               0x0008
#define ASG_OVERLAY_MACD              0x0010
#define ASG_OVERLAY_ADX               0x0020
#define ASG_OVERLAY_DEFAULT_MASK      ASG_OVERLAY_EMA
#define ASG_CHECKBOX_FILTER_COUNT     6
#define ASG_CHECKBOX_OVERLAY_COUNT    6
#define ASG_CHECKBOX_TOTAL_COUNT      (ASG_CHECKBOX_FILTER_COUNT + ASG_CHECKBOX_OVERLAY_COUNT)
#define ASG_HUD_CHECKBLOCK_H          128

#define ASG_CALENDAR_FOLDER           "AdvancedSignalGen"
#define ASG_CALENDAR_FILE             "calendar.csv"
#define ASG_SIGNALS_FOLDER            "AdvancedSignalGen"
#define ASG_TRACKER_MAX_ACTIVE        64
#define ASG_SCORECARD_MIN_SAMPLE      30

// Virtual key codes used by the HUD keyboard handler.
#define ASG_VK_ESCAPE                 0x1B
#define ASG_VK_ADD                    0x6B
#define ASG_VK_SUBTRACT               0x6D
#define ASG_VK_OEM_PLUS               0xBB
#define ASG_VK_OEM_MINUS              0xBD
#define ASG_VK_PLUS_CHAR              43
#define ASG_VK_MINUS_CHAR             45

// Logical session names are evaluated in UTC after New York and London DST.
#define ASG_SESSION_BOUNDARY_TYO_OPEN 0
#define ASG_NY_OPEN_HOUR              8
#define ASG_LONDON_OPEN_HOUR          8
#define ASG_LONDON_CLOSE_HOUR         17
#define ASG_NY_CLOSE_HOUR             17
#define ASG_ROLLOVER_RISK_START_HOUR  16
#define ASG_ROLLOVER_RISK_START_MIN   45
#define ASG_ROLLOVER_RISK_END_HOUR    18

#endif // ASG_DEFINES_MQH
