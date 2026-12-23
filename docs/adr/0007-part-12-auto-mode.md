# ADR 0007: Part 12 Auto Mode routing and gate approvals

## Status

Accepted

## Context

Part 12 of `docs/FINAL_EA-AdvancedSignalGen_Architecture-Blueprint.md` (Chapter 13)
requires an Auto strategy mode that:

- routes a closed bar by regime and profile using the blueprint routing table;
- keeps only strategies that passed the testing gate for the profile, style and
  symbol group;
- enables S4 and disables S3 while the S4 session window is active;
- resolves conflicts between strategies on the same bar: opposite directions
  produce no signal, the same direction merges into one signal using the
  highest-scoring plan with a separate +5 bonus (after the +/-15 modifier cap,
  final score still capped at 100);
- checks ordered fallback strategies only when the primary strategy gives no
  candidate;
- displays `AUTO: NO APPROVED STRATEGY` when no approved strategy exists.

Testing gate results are produced outside the live signal loop (forward tests
on demo accounts using the Part 05 scorecard). They must survive restarts and
builds, and the absence of results must fail closed: no approval means no Auto
signal.

## Options

### Option A: External CSV approval manifest + pure-policy router (chosen)

`CGateRegistry` loads `MQL5/Files/AdvancedSignalGen/auto_gate_approvals.csv`
(overridable with `InpAutoGateFile`) into a
`[strategy][profile][style][symbol_group]` matrix. `CAutoRouter` is a
deterministic policy object that maps profile + regime + S4 window + approvals
to an ordered route. `CSignalEngine` evaluates each route entry and owns
conflict resolution, merge bonus and emission.

- Pros: fail closed when the file is missing; no live loop dependency on
  test data; approvals auditable and versionable; reloadable without recompiling
  the EA; testable as pure logic.
- Cons: an extra file the operator must place under the terminal's `Files`
  folder; one more contract to document.

### Option B: Automatic approvals from in-memory scorecard at runtime

Read `CTrackingScorecard` statistics and approve strategies whose PF,
expectancy and sample size pass Chapter 18 thresholds.

- Pros: no manual file.
- Cons: in-memory samples are rebuilt per chart/run and are not the forward
  testing gate; different charts could approve different strategies; fails
  open when data is noisy; not auditable after restart.

### Option C: Static compile-time approval table

Hard-code approved combinations in source.

- Pros: simplest implementation.
- Cons: requires recompilation after every gate run; cannot be changed from the
  terminal; promotes accidental approvals in shipped code.

## Decision

Use Option A.

### Components

- `Config/GateRegistry.mqh` (`CGateRegistry`): parses the CSV manifest, fails
  closed, counts approvals and refreshes when the file's modify time changes.
- `Strategy/AutoRouter.mqh` (`CAutoRouter`): pure routing table from Chapter 13:
  - `TREND`: Standard/Adaptive = S1 primary, S2 and S5 fallback; Aggressive =
    S1, S2, S5 concurrent.
  - `EXPANSION`: Standard = S2; Adaptive = S2, S1; Aggressive = S2, S1, S5.
  - `RANGE`: Standard = S3; Adaptive/Aggressive = S3, S5.
  - `TRANSITION`: Standard = S5 with grade A required; Adaptive = S5, S1;
    Aggressive = S5, S1, S2.
  - `SHOCK`: no route (already rejected before routing).
  - Active S4 window removes S3 and adds S4 as a concurrent entry.
  - Every route entry must be approved for the active profile, style and
    symbol class; unapproved entries are removed before evaluation.
- `Signal/SignalEngine.mqh`: evaluates raw candidates per route entry, stops
  after the first fallback candidate when primary entries gave none, rejects
  mixed directions, selects the highest score on a same-direction merge, and
  passes the +5 bonus through `CScoreEngine::Compute` via `bonus_auto`.
- `Config/Inputs.mqh`: `InpAutoGateFile` input (default
  `auto_gate_approvals.csv`), forwarded through `SAsgConfig.auto_gate_file`.
- `Core/Engine.mqh`: applies the persisted/HUD strategy through
  `CSignalEngine::SetStrategy` so Auto can be selected from the HUD.

### Approval manifest contract

Path: `MQL5/Files/AdvancedSignalGen/<InpAutoGateFile>` (unless the value
contains a path separator, in which case it is used relative to `MQL5/Files`).
UTF-8/ANSI text, one record per line, `#` or `//` comments and blank lines
ignored. Columns:

`strategy,profile,style,symbol_group,approved[,note]`

- `strategy`: `S1`..`S5` or `TREND_PULLBACK`, `DONCHIAN`, `MEAN_REVERSION`,
  `SESSION_BREAKOUT`, `PRICE_ACTION` (enum index `0`..`4` also accepted).
- `profile`: `STANDARD`/`ADAPTIVE`/`AGGRESSIVE` (or `0`..`2`).
- `style`: `SCALPING`/`DAY`/`SWING`/`POSITION` (or `0`..`3`).
- `symbol_group`: `FOREX`/`FX`, `METAL`, `INDEX`, `CRYPTO`, `OTHER` (or `0`..`4`).
- `approved`: `1/true/yes/on/approved/passed` or
  `0/false/no/off/rejected/failed`. Later rows override earlier rows for the
  same key.

Example:

```
# strategy,profile,style,symbol_group,approved,note
S1,STANDARD,DAY,FOREX,1,T2 forward test passed
S4,STANDARD,SCALPING,INDEX,1,USTEC M5 forward test passed
```

### Data flow and failure modes

`OnClosedBar` -> context/regime -> for each profile: SHOCK check -> Auto route
(profile, regime, S4 window, approvals) -> evaluate approved primary entries ->
if no primary candidate, evaluate fallbacks in order -> conflict/merge ->
score with bonus -> normal threshold, duplicate and registry checks -> state
and HUD.

- Missing/unreadable manifest: zero approvals; Auto rejects with
  `AUTO: NO APPROVED STRATEGY`; maual strategies are unaffected.
- Malformed row: row skipped, warning logged, other rows still load.
- No approved route for the current profile/regime/style/symbol group: same
  fail-closed rejection.
- Strategy conflict on one bar: `ASG_REJECT_CONFLICT`, no signal; no side
  effects on registry or strategy guards for discarded candidates.
- All primary strategies fail before producing a candidate: fallbacks are
  evaluated in order; the first raw candidate stops fallback evaluation even
  if later pipeline filters reject it.
- Gate file changed while running: reloaded on the next closed bar in Auto mode.

## Consequences

- Auto mode cannot trade until an approved test manifest exists; this is
  intentional and matches Chapter 13 and Part 12 exit criteria.
- Operators must copy/maintain the manifest under the terminal's
  `MQL5/Files/AdvancedSignalGen` folder.
- The signal's `strategy` field records the selected real strategy (S1..S5),
  not `AUTO`, so scorecards continue to attribute forward results per strategy;
  `bonus_auto` records whether the merge bonus was applied.
- Existing single-strategy mode keeps its scoring and threshold behavior; the
  shared pipeline also fixes a missing `request.strategy` assignment that made
  strategy-aware filters see the wrong strategy.

## Delivery increments and rollback

1. Gate manifest loader and parser with fail-closed behavior.
2. Pure Auto router table with unit-testable rules and S4 window helper.
3. SignalEngine pipeline refactor and Auto conflict/merge evaluation.
4. Engine/UI wiring (`SetStrategy` from persisted state) and status string.

Rollback is reversible: switch the persisted strategy back to S1..S5; the
single-strategy path does not depend on the manifest. The new files can be
removed without touching market, tracking or risk modules.

## Riskiest assumption to prove first

That a manually maintained CSV manifest is an acceptable operational contract
for gate approvals, and that the gate is genuinely empty at Part 12 time. The
implementation proves this by failing closed and showing the required HUD text
until a valid row is added; a later Part can replace the loader with an import
exported by the testing workflow without changing the router contract.
