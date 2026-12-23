# ADR 0005: Part 08-09 strategy expansion (S2-S5) and SMC/ICT module

- Status: accepted
- Date: 2026-12-23

## Context

Part 08 of `docs/FINAL_EA-AdvancedSignalGen_Architecture-Blueprint.md`
(chapter 11) adds strategies S2 Donchian Breakout, S3 Mean Reversion,
S4 Session Breakout and S5 Price Action S/R on top of the S1 Trend Pullback
from Part 04. Part 09 (chapter 12) adds the optional SMC/ICT module: default
OFF, deterministic rules, zero weight for sweep and CHoCH, and full recording
even while the switch is OFF so ON and OFF can be compared on one data set.

## Decision

- `Config/StrategyPresets` centralises the per-strategy parameters for the
  STANDARD, ADAPTIVE and AGGRESSIVE style presets. `Signal/SignalRegistry`
  maps strategy ids to their classes and `Signal/TradePlan` builds entry, SL
  and TP1/TP2 from each strategy's own rule.
- Each strategy implements `CStrategyBase` (`Detect`, `Reset`): S2 Donchian
  Breakout with the channel-return guard; S3 Mean Reversion using ADX on both
  timeframes, Bollinger widening check, RSI threshold and the WICK mode for
  AGGRESSIVE; S4 Session Breakout using the London Asia range for FX/metals
  and the first 15 minutes after the 09:30 New York open for USTEC, with a
  per-day signal cap and a return-inside-range requirement for the second
  signal; S5 Price Action S/R combining `CandlePatterns::DetectLevel` with
  pattern-extreme stop and a 1R obstacle guard.
- `Strategy/PriceStructure` provides swing highs/lows and level detection used
  by S5. `Signal/SignalContext` exposes RSI14, Bollinger bands and `adx_bias`.
- `Smc/SmcAnalyzer` implements chapter 12 deterministically: confirmed swing
  = 3 lower highs/lows on both sides; break on candle close (BOS, or CHoCH
  when it flips the current structure direction, first break is BOS);
  displacement = range >= 1.2 ATR and body >= 60% of range; order block =
  last opposite candle within 10 bars before the displacement break, status
  FRESH/TESTED/BROKEN, expires after 100 bars; FVG = Low[1] > High[3] or
  High[1] < Low[3] with displacement on candle [2] and gap >= 0.10 ATR,
  status OPEN/PARTIAL/FILLED, expires after 50 bars; equal highs/lows when
  swing levels differ by <= 0.10 ATR; sweep when a swing, equal level,
  prior-day or prior-week high/low is exceeded by >= 0.05 ATR and the candle
  closes back inside.
- SMC scoring: structure +4/-4, FRESH order block with entry inside +4,
  OPEN FVG between SL and entry +2, sweep and CHoCH start at 0. The modifier
  is capped at +/-10 and the combined modifier (macro + SMC) at +/-15.
  Analysis always runs and is recorded (`smc_enabled`, `mod_smc`,
  `smc_summary`) in the closed-signal CSV. With the switch ON the assistant
  adds the `EXPERIMENTAL` risk tag.
- `Presentation/SmcRenderer` draws the overlay only while the SMC switch is
  ON: outline-only order block and FVG rectangles (max 5 nearest each),
  dashed BOS / dotted CHoCH lines and a sweep arrow marker. Turning the
  switch OFF clears all SMC objects from the chart while keeping the analysis
  values for CSV export.
- `SignalContext::ClosedIndex` now points at the last copied closed bar
  (`ArraySize(rates) - 1`) so rates and indicator series share the same
  shift-1 alignment.

## Consequences

- S2-S5 and the SMC module compile through the same `CSignalEngine` path; the
  scanner reuses `CSignalEngine` per symbol and inherits the same rules.
- SMC stays OFF by default and cannot change a signal score until the user
  enables the switch; its CSV columns still allow a later ON/OFF comparison.
- MQL5 compilation and live strategy-testing gate results are still pending
  on MetaTrader; parameter values follow the blueprint tables and may be
  revised after those tests per section 20.3.
