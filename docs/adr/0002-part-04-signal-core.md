# ADR 0002: Part 04 signal core (S1 Trend Pullback, three profiles)

- Status: accepted
- Date: 2026-12-23

## Context

Part 04 of `docs/FINAL_EA-AdvancedSignalGen_Architecture-Blueprint.md` adds the
signal core: per-close context, regime detection, S1 Trend Pullback, three
profiles evaluated in parallel, core filters (cost, HTF bias, ADX, volatility),
trade plan, score and chart labels. It must stay pure MQL5, signal-only, and
solve only on closed candles (no repaint).

## Decision

- Build a per-close `CSignalContext` from `CMarketLayer` (bars, EMA20/50,
  EMA50/200 on bias TF, ATR and ADX series). Reads are done once per closed
  bar and reused by all three profiles.
- Classify regime per profile with hysteresis (2/2/1 candles) and reject new
  signals in `SHOCK`.
- Evaluate STANDARD, ADAPTIVE and AGGRESSIVE every closed bar through the same
  `IStrategy` interface (`CTrendPullback`), differencing only by presets in
  `Config/StrategyPresets.mqh` (ADX 20/18/15, zone 0/0.10/0.25, STRICT/EARLY,
  max signals per pullback 1/2/3).
- Apply core gates in the pipeline: bias rule per profile, ATR ratio range,
  ADX/EMA preconditions, SL range by style, `CCostModel` cost gate, minimum
  score by profile/style/regime, and duplicate/pullback/cooldown guards in
  `CSignalRegistry`.
- Score deterministically 0-100 with explicit component split; macro and SMC
  modifiers are wired as zero placeholders until their Parts land.
- Draw labels/arrows/SL/TP lines with objects under the `ASG_SIG_` prefix and
  respect `InpLabelDensity`; redraw only from closed-bar events.

## Alternatives considered

1. Evaluate profiles sequentially in separate passes with fresh indicator
   reads each time: simpler control flow, but triples indicator reads and can
   mix bar states between profiles. Rejected.
2. Put all gates inside each strategy: fewer files, but filters would be
   duplicated and could not be toggled centrally in Part 06 (filter chain).
   Rejected; gates stay in the signal pipeline.
3. Recompute pullback origin from scratch per signal instead of a pullback
   token: fewer stored fields, but cannot enforce MAX_SIGNAL per pullback.
   Rejected.

## Consequences

- Positive: one context read per close, profiles strictly comparable, guards
  are explicit, scoring auditable.
- Negative: more modules to maintain; `MarketLayer` and `IndicatorPool` grow a
  few accessors.
- Rollback: all Part 04 code sits behind the engine call in
  `Engine::ProcessSignalBar`; reverting the commit restores Part 03 behavior.
- Verification: include resolution and brace balance checked locally;
  MetaEditor compile and three-profile parity test remain to be run on the
  user's Windows terminal.
