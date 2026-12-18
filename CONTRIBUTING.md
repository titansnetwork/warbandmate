# Contributing to WarbandMate v2

Thanks for helping improve WarbandMate. The v2 codebase lives entirely under
`addons/`; legacy 1.x code is archived under `legacy/` (gitignored) and is not
part of v2 development.

## Before you start

Read these documents first:

- [`docs/v2/CONTRACT.md`](docs/v2/CONTRACT.md) — implementation contract and APIs
- [`docs/v2/ARCHITECTURE.md`](docs/v2/ARCHITECTURE.md) — host/companion structure
- [`docs/v2/TERMINOLOGY.md`](docs/v2/TERMINOLOGY.md) — categories, page titles and banned terms
- [`docs/v2/UI_STANDARD.md`](docs/v2/UI_STANDARD.md) — layout, style tokens and settings rules

## Ground rules

- Lua must remain compatible with Retail WoW's Lua 5.1 runtime and also parse under
  Lua 5.4. Use `C_*` namespaces and guard optional globals; no classic/legacy fallbacks.
- Native WoW templates and widgets come first; take shared helpers from `UI` in
  `WarbandMate/UI/Components.lua` (`WarbandMateAPI:GetUI()` for companions).
- Never set custom fields on Blizzard-created frames or regions. Keep per-frame
  state in weak-key tables (`setmetatable({}, { __mode = "k" })`).
- All user-facing text must be localized: built-in modules use `ns.T(en, zh)`,
  companions keep their locale tables in `Localization.lua` and select `zhCN`
  when `GetLocale() == "zhCN"`.
- Do not use legacy plugin APIs, old brand names or banned terminology (including in
  comments); `scripts/check_v2.py` scans for them.
- Only one implementation per concern: no copied helper stacks across modules.
- Bump the relevant `.toc` version / document user-facing changes in `CHANGELOG.md`
  when making a release.

## Checks

Run these from the repository root before opening a pull request:

```bash
python scripts/check_v2.py       # TOC/files/luac/terminology/legacy-token scan
lua tests/v2/run.lua             # headless Lua test runner (Lua 5.4 + stub)
bash scripts/check.sh            # both of the above plus luac -p on addons
bash scripts/package_v2.sh       # verifies dist/WarbandMate-<version>.zip contents
```

On Windows without bash:

```powershell
python scripts\check_v2.py
lua tests\v2\run.lua
```

If `luac`/`luac5.4` is unavailable, the syntax step is skipped with a warning; CI
runs it on every push and pull request. In-game testing is still required for
frames, events and taint-sensitive behavior.
