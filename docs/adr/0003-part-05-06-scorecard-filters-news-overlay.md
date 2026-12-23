# ADR 0003: Part 05-06 virtual tracker, scorecard, filter chain, news guard and overlays

- Status: accepted
- Date: 2026-12-23

## Context

Part 05 and Part 06 of `docs/FINAL_EA-AdvancedSignalGen_Architecture-Blueprint.md`
add measurement and gating on top of the Part 04 signal core:

- A virtual trade simulator that scores every emitted signal (live, parallel
  profiles, historical and shadow-rejected) under two TP models, with MFE/MAE,
  spread and commission costs and a style-driven time stop.
- A scorecard aggregated per profile, session, strategy, style and view, with
  Wilson confidence interval, low-sample and weak-last-50 flags, CSV export and
  a tester objective value.
- A toggleable filter chain (HTF, ADX, Volatility, Session, Cost, News) and a
  news guard driven by the MQL5 economic calendar (CSV fallback for tester),
  plus macro bias and indicator overlays with HUD checkboxes.

All code stays pure native MQL5, OOP, signal-only, with no order functions.

## Decision

- `Tracking/CVirtualTracker` keeps a fixed-size list of active signals. Entry is
  the first tick after the signal bar closes (BUY=ask, SELL=bid). SL is checked
  before TP within a tick (conservative). TP1 model closes all at TP1; TP2
  model books 50% at TP1, moves stop to breakeven, and runs the rest to TP2.
  Time stop uses `CStylePresets::time_stop_bars`. Every record carries a
  `close_status` so the signal registry can be updated with the outcome.
- `Tracking/CScorecard` buckets closed records by profile, session, view,
  strategy and style, computes N, win rate, profit factor, expectancy, max
  drawdown, losing streak, mean MFE/MAE, last-50 expectancy, Wilson 95% interval,
  `LOW SAMPLE` (< 30) and `WEAK LAST 50` flags.
- `Tracking/CReportExporter` writes append-only CSV files under
  `Common\Files\AdvancedSignalGen\` (`signals_*`, `rejects_*`, `metrics_*`).
  `OnTester` returns `expectancy * sqrt(N)` once N >= 100, otherwise 0.
- `Filter/C*` form an ordered chain (Session, News, Cost, HTF, ADX, Volatility),
  each gate toggleable via bit flags. Default mask enables HTF, ADX, Volatility,
  Cost and News; Session is off by default as in the blueprint.
- Shadow rejections (score, duplicate, pullback, cooldown) are emitted as
  `SHADOW` records so the scorecard can measure filtered-out opportunity.
- `Fundamental/CCalendarSource` refreshes high-impact events per bar, live via
  the MQL5 Calendar API and from `Common\Files\AdvancedSignalGen\calendar.csv`
  in the tester. Per-profile block windows are 30/60, 15/30 and 10/15 minutes;
  SWING/POSITION treat news as a warning tag (`NEWS RISK`) rather than a block.
  `CMacroBias` converts nearby high-impact events into a clamped macro modifier.
- `UI/CIndicatorOverlay` creates and removes up to six chart indicators (EMA,
  Bollinger, Donchian placeholder, RSI, MACD, ADX) with oscillators in a
  subwindow; the HUD exposes 12 checkboxes on the SIGNAL tab (6 filters and
  6 overlays) and an EXPORT CALENDAR button on the NEWS tab. Flags persist in
  the per-chart `StateStore`.

## Alternatives considered

1. Backtest outcomes with the Strategy Tester trade engine: accurate fills but
   requires real order functions, which the blueprint forbids. Rejected.
2. Compute stats only in an external script: off-repo, not native MQL5, and
   cannot score shadow signals. Rejected.
3. Use `iCustom` for a Donchian indicator: needs an external indicator file
   that is not part of this repository. Deferred; SMA20 placeholder is used and
   noted as a gap.

## Consequences

- Positive: all signals (including rejected ones) are measured, and gates can
  be toggled live without recompiling; outcomes flow back into the registry.
- Negative: the tracker is an approximation of real fills (no slippage beyond
  spread, no swap, no partial-fill modelling); calendar API return handling and
  Donchian overlay are unverified until compiled in MetaEditor.
- Migration/rollback: additive only; reverting this commit returns the Part 04
  pipeline. Existing state files load with default filter/overlay flags.
