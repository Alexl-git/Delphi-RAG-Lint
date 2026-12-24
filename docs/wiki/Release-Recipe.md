# Release recipe (pack + installer engine)

Hand-written page for whoever cuts a release. Scripts: `build\pack-lint-release.ps1`,
`build\stage-installer-engine.ps1`. History: the seven gaps of the 2.4 publish (PUBLISH240 notes),
closed by lane RELRECIPE26. Nothing here is generated.

## 1. Check first: `-DryRun`

```
pwsh -NoProfile -File build\pack-lint-release.ps1 -Version <X.Y.Z> -DryRun
```

Runs every pre-check (feature-page help index, feature-page gate, C runtime, payload inputs), prints
the build and stage plan, and stops. Nothing is built, staged, zipped or deleted; the output folder
is not touched. Add `-SkipBuild` to demand that every payload exe is already on disk. A missing one
is refused BY NAME with the recipe that builds it, for example:

```
PACK REFUSED: missing drag-lint-config.exe: <path> (built by src\config\drag-lint-config.dproj)
```

`build\stage-installer-engine.ps1 -OutDir <dir> -DryRun` does the same for the installer engine
folder: every missing source file is listed at once, nothing is copied.

## 2. What the pack builds (the recipe gaps, closed)

| Gap | Now |
|---|---|
| drag-lint-config.exe was never built | the pack builds it (msbuild Release Win64 of `src\config\drag-lint-config.dproj`, output `src\config\Win64\Release`) |
| dl-project-setup.exe had no build step | the pack runs `src\tools\project-setup\build.bat` (dcc32, Win32) and gates on its `BUILD_EXITCODE=0` |
| drag_lint_graph.exe has no source in this repo | `stage-installer-engine.ps1` takes it from `-SourceDir`, else `-GraphExe`, else the deployed `C:\Projects\Delphi-RAG-lint\third_party\dll-win64`, and prints which |
| `WWW\help\dl\index.json` missing in a fresh worktree | the pack builds the feature-page generator and runs `build --all` itself (engine: `DRAGLINT_EXE`, else `-EngineExe`, else the deployed engine, else `src\cli\Win64\Debug`); with no engine it refuses and names the file |
| `drag-lint-open.exe` was built only by the engine build bat | the pack builds it (Win64 Release) and stages it with the set |
| the themed exes were refreshed one by one | after the builds the pack stages the whole set through `stage-engine.ps1` in one loop: drag-lint-view, drag-lint-config, ConvRulesEditor, dl-field-repo, dl-field-repo-std, dl-project-setup, console-commands.json (plus the engine, switch and console staged earlier). Never a bare Copy-Item into `third_party\`. |

## 2a. The payload: one program set in the setup and the zip (owner 2026-12-23)

The setup and the Win64 zip hold the same end-user programs: drag-lint.exe (64-bit), drag-lint-config, drag-lint-switch, drag-lint-open, drag-lint-view, dl-console + console-commands.json, dl-project-setup, drag_lint_graph, ConvRulesEditor, dl-field-repo (+std), and the data modules with `modules\x86\dl-data-paradox.exe` as a 32-bit program. People without Delphi 13 or without a loadable BPL (Delphi 5) work with DL this way, without IDE and AI. The pack reads the engine (64) and the Paradox module (32) bitness from the finished zip; `DLT.T4e4.ReleasePackPayloadGuard` checks the set (program by program) and the bitness checks. `DragLintGraphViewer.exe` is the older 32-bit viewer that `drag_lint_graph.exe` replaces (the plugin tries both names, `drag_lint_graph.exe` first); it is not shipped. None of these programs needs a DLL beyond the engine folder and the Windows system set.

## 3. Two steps that stay manual (they depend on live state)

- **`-OldCopyDir` order (gap 6).** `tools\reparse-libraries.ps1 -OldCopyDir <dir>` copies every
  project DB, including `-wal` and `-shm`. A DB that another session is indexing right now (ORM3
  Micronite2027 was the case) holds a locked `-shm` and the copy fails. Take the old copies BEFORE
  you deploy the new engine, or skip `-OldCopyDir` for that DB. Do not deploy first and copy after.
- **Keep the explain base (gap 7).** No `explain-<ver>-base.txt` survives between releases (the accept
  folders are deleted). Copy the base of the release you ship into the next lane folder
  (`C:\TEMP\claude\lanes\<wave>\PUBLISH<ver>\explain-<ver>-base.txt`) before the accept folders go.

## 4. Never

No push, no `gh` and no deploy from a dry run. A real pack writes `C:\TEMP\rel-<X.Y.Z>` (or `-OutDir`)
and stages into `third_party\dll-win64`; run it only for a release.
