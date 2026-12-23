# EA_Signal_Engine (EA-AdvancedSignalGen)

Signal-only Expert Advisor for MetaTrader 5. No order placement functions are
included by design.

## Compile

Place `EA_Signal_Engine.mq5` and `MQL5_Resources/` under
`<MQL5>/Experts/EA-AdvancedSignalGen/`, then compile the `.mq5` file in
MetaEditor. Every module is included through
`MQL5_Resources/Signal_Engine/...` relative paths, so the folder must stay
together.

## Entry point

`EA_Signal_Engine.mq5` only forwards terminal events (`OnInit`, `OnDeinit`,
`OnTick`, `OnTimer`, `OnChartEvent`) to `CEngine` in
`MQL5_Resources/Signal_Engine/Core/Engine.mqh`.

## Main modules

| Folder | Responsibility |
|---|---|
| `Core` | Lifecycle, state machine, logging, state store, perf counters |
| `Config` | Inputs, profile/style/strategy presets, gate registry |
| `Market` | Symbols, time service, indicators, costs, bar detection |
| `Signal` | Context, scoring, trade plan, risk tags, engine pipeline |
| `Strategy` | S1-S5 strategies, regime detector, auto router |
| `Filter` | Session, spread, volatility, SMC, news filters |
| `Tracking` | Virtual tracker, scorecard, reports |
| `Fundamental` | News calendar source, exporter, macro bias |
| `Scanner` | Optional multi-symbol scanner |
| `Alert` | Alert dispatch and throttling |
| `Presentation` | Chart objects for signals, levels and SMC |
| `UI` | HUD panel, tabs, theme, scaler, keyboard handler |
| `Test` | Deterministic startup self-test (`InpRunSelfTest`) |

## Key inputs

- `InpProfile`: Standard, Adaptive or Aggressive.
- `InpStrategy`: S1-S5 or Auto. Auto uses the fail-closed gate manifest.
- `InpAutoGateFile`: approval CSV under `MQL5/Files/AdvancedSignalGen/`.
- `InpAutoAllowUnapprovedInTester`: Strategy Tester only bypass of the gate.
  It has no effect in live or demo terminals.
- `InpSmcEnabled`: enables the SMC/ICT modifier (experimental, default off).
- `InpScannerEnabled`, `InpScannerSymbols`: multi-symbol scanning.
- `InpRunSelfTest`: runs `Test/SelfTest.mqh` at startup; failures abort init
  with a logged reason.
- `InpHudZoom`, `InpLabelDensity`: HUD zoom and label density.

See `docs/USER_GUIDE.md` at the repository root for the full guide and the
manual functional test checklist.
