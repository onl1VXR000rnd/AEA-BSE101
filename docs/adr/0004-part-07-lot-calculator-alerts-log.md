# ADR 0004: Part 07 lot calculator, alert routing and log levels

- Status: accepted
- Date: 2026-12-23

## Context

Part 07 of `docs/FINAL_EA-AdvancedSignalGen_Architecture-Blueprint.md`
(sections 17.3-17.5 and the alert inputs in 24.1) turns the signal engine into a
daily-driver tool: a position-size suggestion from risk percent, alert routing
to popup, sound and push, and log levels where `DEBUG` goes to the file only.
Commission detection and the versioned log file already exist from Part 02 and
Part 01, so this part adds the missing lot calculator, alert manager, HUD
toggles and the lot line on the SIGNAL tab.

## Decision

- `Risk/CLotCalculator` computes `loss_per_lot = |OrderCalcProfit(1 lot,
  entry, sl)| + commission_per_lot`, with a tick-value fallback if the broker
  call fails. `raw_lot = equity * risk_percent / 100 / loss_per_lot`, then
  floors to `SYMBOL_VOLUME_STEP` between `VOLUME_MIN` and `VOLUME_MAX`. If the
  result is below the minimum lot the calculator never rounds up: it returns
  `below_min = true` with `BELOW MIN LOT <min> RISK <money> (<pct>%)`. If the
  required margin exceeds 90% of free margin the volume is stepped down; if
  that drops below the minimum it returns a `MARGIN` warning instead of a lot.
- `Alert/CAlertManager` routes events per kind: signal grade A/B/C use the
  `InpAlertGradeA/B/C` masks; setup, exit, news, rollover and data have their
  own input masks. Each mask is a bit field of popup (`Alert`), sound
  (`PlaySound`, 1 s minimum gap) and push (`SendNotification`). Signals are
  batched for up to 15 s (max 8 lines, 250 chars) to avoid push spam; exits
  and reminders are sent immediately. A 64-entry key ring deduplicates repeated
  events (one alert per signal id, event time or rollover hour). Popup, sound
  and push are disabled in the Strategy Tester.
- Engine triggers: new LIVE signal on bar close, LIVE tracker exit with the
  resulting TP1/TP2 R, next high-impact calendar event inside 30 minutes,
  rollover inside 15 minutes while a tracked signal is active, and a data
  problem when the running engine's market snapshot becomes invalid.
- `SAsgState` gained `alert_sound` and `alert_push` (default on, persisted in
  the state file); the SIGNAL tab shows `LOT <lots> RISK <money> (<pct>%)`
  and `PUSH [ON/OFF]` / `SOUND [ON/OFF]` toggles.
- `CLogger::Store` now skips `DEBUG` so debug details are written to the file
  only, matching the level table in section 17.5.

## Alternatives considered

1. Round the lot to the nearest step: simpler, but can exceed the requested
   risk. Rejected; floors instead.
2. Compute lot with `SYMBOL_TRADE_TICK_VALUE` only: no broker-side cost check.
   Rejected; `OrderCalcProfit`/`OrderCalcMargin` are the broker's own numbers
   and the tick-value path remains only as a fallback.
3. Alert via a third-party webhook: needs network and credentials, violates
   the native-only constraint. Rejected; native popup/sound/push only.

## Consequences

- Positive: no order function is used (the lot is advisory only); toggles are
  live; alerts can be silenced by channel without recompiling.
- Negative: push requires the terminal's MetaQuotes ID; sound file names are
  the terminal defaults and fall back to `alert2.wav`; the lot line refreshes
  on the HUD throttle and therefore may lag a tick.
- Rollback: additive only; reverting the commit leaves Part 05-06 unchanged.
  Old state files load `alert_sound`/`alert_push` as true via defaults.
