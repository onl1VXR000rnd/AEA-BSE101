# ADR 0006: Part 10 multi-symbol scanner and Part 11 macro bias

- Status: accepted
- Date: 2026-12-23

## Context

Part 10 of `docs/FINAL_EA-AdvancedSignalGen_Architecture-Blueprint.md`
(chapter 15) adds a multi-symbol scanner that must show the same result as
opening the chart manually. Part 11 (chapter 14.3) replaces the simple macro
bias helper with the calendar-based time-decayed score and extends calendar
history for it.

## Decision

- `Scanner/ScannerEngine` keeps one `CMarketLayer` + `CSignalEngine` pair per
  watchlist symbol and steps them round-robin every 250 ms on a timer, so
  each symbol is evaluated on its own closed bar with the active profile and
  style only. A `GlobalVariable` owner lock (with a TTL heartbeat) ensures a
  single chart runs the scanner at a time; other charts show it as disabled
  by another owner. Rows expose bias, momentum, score, signal state and the
  click-to-switch action; exposure is summarised per currency, and new LIVE
  scanner signals enter the same alert queue as the chart signal.
- `Fundamental/MacroBias` computes per-currency scores from calendar events
  released before now, weighted by importance (high 1.0, medium 0.4) and
  decayed with a style half-life (intraday 24 h, swing 120 h, position
  480 h), normalised to [-1, 1] by dividing by 3. Pair bias is
  `base - quote`; metals and crypto mirror USD negatively (`-N_USD`), indices
  return 0. The modifier is `round(10 * PairBias * direction * style_macro_weight)`
  capped by the style weight, and capped again with SMC at +/-15 combined.
- `Fundamental/CalendarSource` and `CalendarExporter` cover a 22-day event
  history including medium and high impact events, and the CSV export adds an
  optional `impact` column. In the Strategy Tester the source falls back to
  that CSV file; live it uses the MQL5 economic calendar.
- Engine, HUD, state store and types were extended for the scanner tab,
  scanner toggle, profile/style sync and the macro bias display.

## Consequences

- Scanner and chart share the same signal pipeline, so a scanner row can be
  reproduced by switching to that symbol. Memory and CPU scale with the
  watchlist size because each symbol holds its own market layer and signal
  engine.
- Macro modifier is zero when the calendar is unavailable, when the style
  weight is zero, or for index symbols; no silent fallback to fake values.

## Verification

- Static consistency scan over all 55 `.mqh/.mq5` files: includes resolve,
  braces/brackets balance. MetaEditor compilation and live strategy testing
  remain pending in this environment (no MQL5 compiler installed).
