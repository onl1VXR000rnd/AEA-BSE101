# ADR 0009: 64-bit chart identifier throughout the HUD layer

## Status

Accepted

## Context

After the compile fixes in commits `fb030b1` and `8b716c3`, the EA attached to a
chart and initialized, but no HUD object appeared.

`ChartID()` in MQL5 returns `long` (64-bit), and real terminal chart IDs are
18-digit values (for example `133246248352168440` in the MQL5 reference for
`ChartID`). `CEngine::OnInit` passed `(int)ChartID()` to `CHudPanel::Init`, and
every HUD helper (`CUiControls`, `CHudPanel`, `CUiScaler`, `CKeyboardHandler`)
stored the chart ID as `int`. Truncation produced an ID that matched no chart,
so `ObjectCreate` and related calls failed with `ERR_CHART_WRONG_ID (4101)`.

The failure was silent: `CUiControls::CreateRect`/`CreateButton` returned
`false`, callers ignored that return value, `m_hud.Init(...)` was not checked,
and `OnInit` still returned `INIT_SUCCEEDED`. The other chart modules
(`CChartRenderer`, `CSmcRenderer`, `CIndicatorOverlay`, `CStateStore`) already
used `long`.

## Options

1. **Change the HUD layer to `long`** and remove the cast in `CEngine::OnInit`.
   Matches the MQL5 chart API and the existing non-HUD modules.
   - Pros: fixes the root cause; no initialization-order workaround.
   - Cons: touches five files (several signatures in `CUiControls`).
2. **Pass `0` (current chart) instead of `ChartID()`** to HUD functions.
   - Pros: small diff.
   - Cons: relies on MT5's "0 means this chart" shorthand in an Expert Advisor
     that can inspect other charts; inconsistent with the rest of the code.
3. **Keep `int` and convert only at call sites.**
   - Pros: no signature changes.
   - Cons: truncation remains in every stored ID; failure recurs.

## Decision

Option 1. All HUD chart IDs are `long`:

- `UI/Controls.mqh`: every static method takes `const long chart_id`.
- `UI/HudPanel.mqh`, `UI/UiScaler.mqh`, `UI/KeyboardHandler.mqh`: members and
  `Init` take `long chart_id`.
- `Core/Engine.mqh`: `m_hud.Init(ChartID(), ...)` without a cast; a `false`
  return logs `HUD initialization failed; panel will not be displayed`.
- `CHudPanel::Init` checks that the `panel` object exists after the first
  rebuild, logs the chart ID and `GetLastError()` if not, and returns `false`.

## Consequences

- HUD creation, updates, clicks, hotkeys and resize handling all address the
  chart the EA is attached to, matching the blueprint HUD requirements.
- A future panel-creation failure is visible in the Journal instead of silent.
- No trading behaviour or input contract changes.

## Failure modes

- If the `panel` object cannot be created (for example a restricted chart),
  the EA logs the failure and keeps running without the panel; it does not abort
  initialization.
- Chart IDs fit in `long` by MQL5 definition; no conversion loss remains.

## Rollback

No runtime flag is involved. Revert commit `e58175f` to restore the previous
behaviour.

## Verification

- Static scan of 59 MQL5 files: 0 issues; no `int chart_id` or
  `(int)ChartID()` remains in `EA-AdvancedSignalGen/`.
- `git diff --check` clean.
- Not verified here: MetaEditor compile (F7) and visual HUD rendering on a live
  MT5 chart, because no MetaTrader 5 terminal exists in this workspace.
