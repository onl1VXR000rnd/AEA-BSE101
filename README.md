# EA-AdvancedSignalGen

Signal-only MetaTrader 5 Expert Advisor built from
`docs/FINAL_EA-AdvancedSignalGen_Architecture-Blueprint.md` (Version 2.0).

The EA generates graded signals (`BULLISH`, `BEARISH`, `UNCERTAIN`) and HUD
overlays. It never opens, modifies or closes orders: it contains no trade
execution functions, and every entry and exit is placed manually by the trader.

## Repository layout

- `EA-AdvancedSignalGen/EA_Signal_Engine.mq5` - entry point (event handlers only).
- `EA-AdvancedSignalGen/MQL5_Resources/Signal_Engine/` - engine modules
  (`Core`, `Config`, `Market`, `Signal`, `Strategy`, `Filter`, `Tracking`,
  `Fundamental`, `Scanner`, `Alert`, `Presentation`, `UI`, `Test`).
- `docs/FINAL_EA-AdvancedSignalGen_Architecture-Blueprint.md` - design source of truth.
- `docs/adr/` - architecture decision records for every development part.
- `docs/USER_GUIDE.md` - installation, inputs, HUD, files, gate manifest and
  the manual functional test checklist.
- `test/index.html` - smoke-test page from the initial repository setup.

## Install

1. In MetaEditor, open the data folder (`File > Open Data Folder`).
2. Copy `EA-AdvancedSignalGen/` into `<MQL5>/Experts/`, so the entry point is
   `<MQL5>/Experts/EA-AdvancedSignalGen/EA_Signal_Engine.mq5` with
   `MQL5_Resources/` beside it.
3. Compile `EA_Signal_Engine.mq5` (F7). Target: 0 errors, 0 warnings.
4. Attach to an M15 or higher chart, enable AutoTrading, and read the HUD.

Full usage notes: [docs/USER_GUIDE.md](docs/USER_GUIDE.md).

## Current status

Parts 01-13 of Phase 1 are implemented (see `docs/adr/`). Compilation inside
MetaEditor and the manual functional tests in the user guide are performed by
the operator; the repository has no MQL5 compiler.
