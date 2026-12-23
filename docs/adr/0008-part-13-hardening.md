# ADR 0008: Part 13 hardening, self-test and Strategy Tester Auto override

## Status

Accepted

## Context

Part 13 of `docs/FINAL_EA-AdvancedSignalGen_Architecture-Blueprint.md` closes the
Phase 1 delivery. It requires hardening rather than new trading behaviour:

- functional checks in Chapter 18.6: clean compilation, no order functions,
  broker neutrality, DPI and zoom without clipped text, hotkeys that do not
  change the chart scale, timeframe switching without orphaned objects, and
  rollover handling;
- load behaviour with 11 monitored symbols and at most 4 HUD refreshes per
  second;
- measured latency budgets (OnTick below 1 ms, new closed bar below 50 ms,
  fewer than 800 chart objects);
- internal self test behind `InpRunSelfTest` (the input already existed but had
  no implementation);
- user documentation and a manual functional test checklist.

Part 12 delivered Auto mode with a fail-closed gate manifest
(`docs/adr/0007-part-12-auto-mode.md`). During backtests there is no live
forward-test history, so a correctly fail-closed Auto strategy produces no
signals at all until an operator approves a combination. The owner approved a
Strategy Tester-only override so Auto behaviour can still be studied in the
tester while live trading stays fail closed.

The audit before this part also found defects to fix:

- the `NEWS_PAUSE` engine state had stale placeholder text and no transition
  into or out of it;
- the HUD zoom hotkey recaptured the chart scale after restoring it, so a late
  chart redraw could defeat the restore;
- visual tester ticks forced a HUD rebuild on every tick instead of throttling;
- session and scorecard view bounds were hard-coded (5 and 4) instead of shared
  constants;
- CSV export helpers reported success even when the file could not be opened;
- derived `virtual` methods did not carry the `override` specifier required by
  the Chapter 19 code standard.

## Options

### Option A: In-place hardening with a tester-only Auto override (chosen)

Keep the module layout. Add:

- `InpAutoAllowUnapprovedInTester` (default `false`) and the matching
  `SAsgConfig` field. `CAutoRouter::Build` takes an explicit `bypass_gate`
  flag. `CSignalEngine` computes it as
  `config.auto_allow_unapproved_tester && MQLInfoInteger(MQL_TESTER) != 0`,
  so a live terminal can never bypass the gate even if the input is `true`.
- `Test/SelfTest.mqh`: deterministic tests for preset round trips, gate CSV
  parsing and fail-closed behaviour, routing and the bypass flag, score caps and
  scorecard boundaries, run at startup when `InpRunSelfTest` is enabled.
- `Core/PerfMonitor.mqh`: microsecond counters for tick, closed-bar and HUD
  work, logged on shutdown against the Chapter 15 budgets.
- targeted fixes for the anomalies above.
- `docs/USER_GUIDE.md`, `EA-AdvancedSignalGen/README.md` and `README.md` with
  installation, inputs, gate manifest contract, tester override warning and the
  manual functional test checklist.

Trade-offs: the bypass input adds one configuration surface, but it is inert
outside the Strategy Tester and documented with a warning. Instrumentation adds
two `GetMicrosecondCount` calls per tick and per bar, which is negligible next
to indicator and context work.

### Option B: Separate tester-only Auto flag compiled into the router

Have `CAutoRouter` query `MQL_INFO_TESTER` directly and read a global input.

- Pros: fewer parameters.
- Cons: hidden environment dependency inside a pure policy class, harder to
  self-test; risks the live path drifting if the check is refactored.

### Option C: Approve all strategies in the tester by seeding a manifest

Generate a temporary approvals file at tester start.

- Pros: no router change.
- Cons: writes operator files from the EA, races with a real manifest, and
  hides which modes are actually approved.

## Decision

Option A. `CAutoRouter` stays deterministic and receives the already-resolved
decision from `CSignalEngine`. The live path remains fail closed.

`NEWS_PAUSE` is entered from `RUNNING` (or `DATA_WAIT` recovery) when the
calendar guard blocks the active profile and style for the current symbol, and
it returns to `RUNNING` when the window ends. Data loss still moves the engine
to `DATA_WAIT`.

## Consequences

- Backtests of Auto can run with `InpAutoAllowUnapprovedInTester = true` and
  the status/log record makes the bypass explicit. Live terminals cannot
  bypass the gate.
- Self-test failures abort initialization only when `InpRunSelfTest = true`.
- Performance counters are diagnostic; they never change signal decisions.
- The CSV exporters surface write failures to the caller and the engine log.

## Failure modes

- Missing or malformed gate CSV: Auto fails closed (unchanged). The tester
  override still applies only inside Strategy Tester.
- Calendar unavailable: `IsBlocked` returns false; the engine does not stall in
  `NEWS_PAUSE`.
- Self-test cannot create its temporary CSV: the self-test fails visibly under
  `InpRunSelfTest` instead of silently skipping.
- Performance counters cannot overflow in practice (microsecond sums stored in
  `ulong`).

## Rollback

The changes are additive and reversible: revert the Part 13 commit, or set
`InpAutoAllowUnapprovedInTester = false` and `InpRunSelfTest = false` to
disable both new paths without recompiling. The bug fixes and `override`
specifiers have no runtime configuration and roll back with the commit.
