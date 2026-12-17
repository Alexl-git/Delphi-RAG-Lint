# build\ -- build scripts

All `.bat`/`.ps1` here are 7-bit ASCII, CRLF. Build the engine and plugin through the
`delphi-build` skill recipe (rsvars -> msbuild, output to a log).

## Where binaries go: the three-directory rule (`third_party\`)

| Directory | Holds | Written by |
|---|---|---|
| `dll-win64\` | x64 `tree-sitter.dll`, `tree-sitter-delphi13.dll`, `tree-sitter-dfm.dll` and the Win64 `drag-lint.exe` | every 64-bit build (`_buildgrammar.bat`, `_buildgrammar64_manual.bat`, `_builddfm64_manual.bat`, `_buildruntime64.bat`, `build_draglint_win64.bat` via `stage-engine.ps1`) |
| `dll-win32\` | x86 tree-sitter DLLs, the IDE BPL/DCP (`dclDragLintWizard.*`) | every 32-bit build (`_buildgrammar32*.bat`, `_builddfm32*.bat`, `_buildruntime32.bat`, `deploy-staged.bat`) |
| `dll\` | LEGACY. Tracked x86 tree-sitter DLLs that `deploy-staged.bat` (`DLL32`) copies into `dll-win32\`, plus an old BPL and `rules\` | nothing new. Never write an x64 DLL or an engine exe here (`tests\autotest\run_no_engine_beside_bpl.ps1`) |

Why: the 64-bit grammar bat used to default its output to `dll\`, overwriting the canonical
x86 copies with x64 ones and breaking the Win32 stage. A bare-name lookup that reaches `dll\`
or `dll-win32\` before `dll-win64\` loads the wrong bitness (0xC000007B), or a stale engine.

Readers of `dll\` (checked 2026-11-08): `deploy-staged.bat`, `build_draglint.bat` and
`build_phase0.bat` (legacy 64-bit bats that still point `OUT` at it), and the tracked files
themselves. `pack-lint-release.ps1`, `stage-engine.ps1`, `installer\` and the plugin/CLI
`.dproj` files do not read it.

## The x86 `sqlite3.dll` (`dll-win32\`)

| | |
|---|---|
| Version | SQLite 3.45.3, the version of the x64 DLL (both: source id `2024-04-15 13:34:05 8653b758870e...`) |
| Source | <https://www.sqlite.org/2024/sqlite-dll-win-x86-3450300.zip>, fetched 2026-12-16 |
| SHA3-256 of the zip | `b5d01cccf1cea00b4250bc26d3941ba29b16eaaaa7ce9fe9f7776b8e4491ff2f` -- equals the value on sqlite.org's download page of 2024-04-30 (read from web.archive.org; the live page lists only the current version) |
| SHA256 of `sqlite3.dll` | `71AF11756E50F98620802744A1AAAEEA16EED462F6B27A20EA3B57F4F8641700` (2,485,760 bytes, not signed) |
| Licence | public domain |
| Read by | `pack-lint-release.ps1` for the win32 archive, nothing else: the IDE plugin and the x86 data module do not use SQLite |

Studio's own x86 file (`Studio\37.0\bin\sqlite3.dll`) is SQLite of 2015 without FTS5; `index` ends with exit 3 on
it. The x64 DLL is Studio's (`bin64\`). `smoke-engine.ps1 -EngineDir <dir>[,<dir>]` runs engines on a small demo
and compares their counts; the pack and `stage-installer-engine.ps1` refuse an engine that fails it.
## Grammar / runtime bats

`_buildgrammar.bat [grammar-checkout] [output-dll]` (x64, tree-sitter CLI),
`_buildgrammar32.bat` (x86 CLI), `_buildgrammar32_manual.bat` / `_buildgrammar64_manual.bat`
(`cl.exe` direct, the form that works when the CLI cannot find a compiler). Same two
parameters everywhere; the default output is `dll-win32\` for the 32 bats and `dll-win64\`
for the 64 bats. A worktree path works as the first parameter. Pass an explicit second
parameter to build to a scratch path without touching `third_party\`.

`_builddfm.bat`, `_builddfm32.bat`, `_builddfm32_manual.bat` and `_builddfm64_manual.bat` take the same two
parameters (default grammar checkout `C:\Projects\tree-sitter-dfm`); `_buildruntime*.bat [output-dll]` takes
one. Every default output is the `third_party\` of the checkout the bat lives in, so a bat run from a lane
worktree never writes the main tree (DLTester area `v169rulestail`).

## Grammar gate tools

`tools\grammar\` holds the grammar lanes' instruments: `tsdiff` (tree-by-tree comparison of
two grammar DLLs over a file list), `tserr` (ERROR / MISSING counts and outermost-ERROR bytes,
old vs new) and `tsparse` (S-expression dump of one file), built by
`tools\grammar\build-grammar-tools.bat [grammar-checkout] [out-dir]` with the same `_vsenv.bat`
the manual grammar bats use; `tools\grammar\gate-grammar.ps1` runs generate + DLL build +
`tree-sitter test` + tsdiff/tserr for one grammar worktree against a base DLL pair. They read
DLLs only and never write `third_party\`. See `tools\grammar\README.md`.

## Staging a built engine

`stage-engine.ps1 -FreshExe <new> -Target <deployed>` holds the deployed engine, kills the
processes running the target IMAGE (by image path, never by name), copies, and retries; the
build bats and `pack-lint-release.ps1` stage through it. `build_draglint_win64.bat -NoStage`
builds without staging (lane/worktree builds). Never kill `drag-lint.exe` by name or
bare-copy over it; see `docs\wiki\ide-release.md`.

`stage-installer-engine.ps1 -OutDir <folder> [-EngineExe <Release drag-lint.exe>] [-Build]` makes the dll-win64-layout folder
that `installer\Build-Installer.ps1 -EngineDir` wants: only the files drag-lint.iss ships, the Release exe over the Debug one,
refused when the exe does not report DRAGLINT_VERSION or is a Debug-size build; `-Build` then runs Build-Installer.
