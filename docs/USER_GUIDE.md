# EA-AdvancedSignalGen - User Guide

Version 1.00. This guide covers installation, inputs, HUD, files written by
the EA, the Auto gate manifest and the manual functional test checklist.

## 1. What the EA does

The EA analyses the current chart (and optional scanner symbols) on closed
bars and displays a graded signal: direction, grade, score, entry zone, SL,
TP1, TP2, risk tags and the reason chain. It never places, modifies or closes
orders. All trading decisions and executions remain manual.

## 2. Installation

1. MetaTrader 5 -> `File > Open Data Folder` -> `MQL5`.
2. Copy the `EA-AdvancedSignalGen` folder into `MQL5/Experts/`. Keep
   `EA_Signal_Engine.mq5` and `MQL5_Resources/` side by side.
3. Compile `EA_Signal_Engine.mq5` in MetaEditor (F7). Expected: 0 errors,
   0 warnings.
4. Open an M15 or higher chart, drag the EA onto it, allow algo trading.
5. The HUD appears on the chart; status shows `WARMING UP` until history and
   indicators are ready, then `SIGNAL ENGINE LIVE`.

## 3. Inputs

### General

| Input | Default | Meaning |
|---|---|---|
| `InpProfile` | Standard | Standard, Adaptive or Aggressive preset |
| `InpStrategy` | S1 Trend Pullback | Strategy, or Auto |
| `InpStyle` | Day | Scalping, Day, Swing or Position (TP/SL/time stop profile) |
| `InpAutoResume` | false | Resume after chart change, parameter change or reconnect |

### Auto mode

| Input | Default | Meaning |
|---|---|---|
| `InpAutoGateFile` | `auto_gate_approvals.csv` | Approval manifest under `MQL5/Files/AdvancedSignalGen/` |
| `InpAutoAllowUnapprovedInTester` | false | Strategy Tester only: allow Auto routes without approvals. Ignored live. |

Auto mode is fail-closed: without approved rows it shows
`AUTO: NO APPROVED STRATEGY` and emits nothing.

### SMC, Symbols, Time, Risk, Cost, News

| Input | Default | Meaning |
|---|---|---|
| `InpSmcEnabled` | false | Enable SMC/ICT modifier (signals tagged `EXPERIMENTAL`) |
| `InpScannerEnabled` | false | Enable multi-symbol scanner |
| `InpScannerSymbols` | built-in list | Comma-separated scanner symbols |
| `InpSymbolOverride` | empty | Force a canonical symbol (broker suffix handling) |
| `InpServerTimeRule` | Auto | Server time rule (auto, offset, manual) |
| `InpServerBaseOffset` | 0.0 | Manual server base offset |
| `InpRiskPercent` | 0 (off) | Risk % used for the lot hint; 0 disables calculation |
| `InpCommissionPerLot` | -1 (auto) | Commission per lot override |
| `InpSlippagePoints` | 0 | Slippage assumption for the lot hint |
| `InpNewsBeforeMin` | -1 (preset) | Minutes before high-impact news to block |
| `InpNewsAfterMin` | -1 (preset) | Minutes after high-impact news to block |

### Alert, Display, Debug

| Input | Default | Meaning |
|---|---|---|
| `InpAlertGradeA/B/C`, `InpAlertSetup`, `InpAlertExit`, `InpAlertNews`, `InpAlertRollover`, `InpAlertData` | preset | Alert toggles per event |
| `InpLabelDensity` | Standard | Compact, Standard or Detailed labels |
| `InpHudZoom` | 100 | HUD zoom (70%-200%) |
| `InpRunSelfTest` | false | Run deterministic self-test at startup; failure aborts init |
| `InpDebugLog` | false | Verbose logging |

## 4. HUD and hotkeys

- Top bar: engine status, profile, strategy, style, countdown and buttons.
- Tabs: main signal view, details/reasons, scorecard and scanner views.
- Buttons: start/stop engine, profile/strategy/style selectors, zoom +/-.
- Hotkeys: `Ctrl` + `Numpad +` (or `+`) zooms the HUD in, `Ctrl` + `Numpad -`
  (or `-`) zooms out without changing the chart scale; `Escape` closes an
  open overlay. Zoom, profile and density choices persist in the state file.

Engine states shown in the status line: `STOPPED`, `WARMING UP`,
`DATA WAIT`, `SIGNAL ENGINE LIVE`, `NEWS PAUSE`, `ENGINE ERROR`.

## 5. Files written

Under `MQL5/Files/AdvancedSignalGen/`:

- `state_<symbol>_<timeframe>.dat` - persisted UI/engine state.
- `log_YYYYMMDD.txt` - daily log.
- `signals_<symbol>_<timeframe>.csv` - closed signal records.
- `rejects_<symbol>_<timeframe>.csv` - rejected candidates with reason codes.
- `metrics_<symbol>_<timeframe>.csv` - scorecard rows.
- `calendar.csv` - imported news calendar (optional input).
- `auto_gate_approvals.csv` - Auto approval manifest (operator-authored).

Under the terminal Common folder (`MQL5/Files` shared):

- `AdvancedSignalGen/` - shared report copies when exported.

## 6. Auto gate manifest

CSV file `MQL5/Files/AdvancedSignalGen/auto_gate_approvals.csv`:

```
# strategy,profile,style,symbol_group,approved,note
S1,STANDARD,DAY,FOREX,1,T2 forward test passed
```

- `strategy`: `S1`..`S5` (or enum index 0..4).
- `profile`: `STANDARD`, `ADAPTIVE`, `AGGRESSIVE` (or 0..2).
- `style`: `SCALPING`, `DAY`, `SWING`, `POSITION` (or 0..3).
- `symbol_group`: `FOREX`, `METAL`, `INDEX`, `CRYPTO`, `OTHER` (or 0..4).
- `approved`: `1/true/yes/on/approved/passed` or `0/false/no/off/rejected/failed`.

Later rows override earlier rows for the same key. A missing file means zero
approvals. The file is reloaded automatically when its modify time changes.

Warning: `InpAutoAllowUnapprovedInTester = true` is for Strategy Tester
backtests only. It is ignored outside the tester, so live and demo terminals
stay fail-closed.

## 7. News pause

When the calendar guard blocks the active profile and style for the current
symbol, the engine enters `NEWS_PAUSE` with the headline `NEWS PAUSE` and
resumes automatically when the window closes. If the calendar file is not
available the engine keeps running and the news filter stays open.

## 8. Performance and self-test

- `InpRunSelfTest = true` runs deterministic tests for presets, gate CSV
  parsing, routing and score boundaries at startup. Any failure is logged and
  aborts initialization.
- On shutdown, the log prints ticks/bars/HUD timing (microseconds) and chart
  object count, with warnings when Chapter 15 budgets are exceeded.

## 9. Manual functional test checklist (Blueprint 18.6)

Run these in MetaEditor / Strategy Tester / demo accounts. They are not
automated by the repository.

- [ ] Compile: 0 errors, 0 warnings.
- [ ] Order ban: no order function names exist in the source.
- [ ] Parity: replay, live and tester signals match on all three profiles.
- [ ] Timeframe switch x20: no leftover objects; HUD, profile and zoom kept.
- [ ] Profile change with active signal: old signal unchanged, new signals
      follow the new profile.
- [ ] Disconnect/reconnect: no duplicate signals.
- [ ] Rollover: `ROLLOVER RISK` tag appears at the right hour in winter and
      summer time.
- [ ] Broker neutrality: runs on at least 2 brokers and 3 account types
      (suffix, contract size, server hours) without code changes.
- [ ] DPI and zoom: no clipped text at 100%, 125%, 150% scaling, HUD zoom
      from 70% to 200%.
- [ ] Hotkey: `Ctrl` + numpad changes HUD zoom and does not change chart scale.
- [ ] SMC off: scores and signals identical to the EA without the SMC module.
- [ ] Load: 11 scanner symbols run without stalling the chart.
