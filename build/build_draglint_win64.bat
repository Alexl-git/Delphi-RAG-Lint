@echo off
REM Build drag-lint.exe Win64 -> dll-win64/.
REM Usage: build_draglint_win64.bat [-NoStage]
REM   -NoStage  build + stage ONLY beside the linked exe (src\cli\Win64\Debug: tree-sitter DLLs,
REM             rules\, casts.castlib, sqlite3.dll) and stop BEFORE anything is written to
REM             third_party\dll-win64 (engine, switch, uri handler, stage-engine.ps1). For lane worktrees
REM             and measurements; the default (no argument) is unchanged. -NoStage also builds WITH EurekaLog + a detailed .map (ENGINEEL26).
setlocal
set NOSTAGE=
if /I "%~1"=="-NoStage" set NOSTAGE=1
set RSVARS="%~dp0rsvars64.bat"
call %RSVARS%
if errorlevel 1 exit /b 1

set HERE=%~dp0
set ROOT=%HERE%..
set STAGEDIRS="%ROOT%\src\cli\Win64\Debug" "%ROOT%\third_party\dll-win64"
if defined NOSTAGE set STAGEDIRS="%ROOT%\src\cli\Win64\Debug"

REM ENGINEEL26 (owner ruling 2026-12-23): a -NoStage (lane / test) engine carries EurekaLog and keeps a detailed .map, so a crash gives a readable
REM stack. The release engine (no -NoStage) is built exactly as before: no EurekaLog units, no .map. The property is DL_ENGINE_EL, not the DL_EUREKALOG
REM env that pack-lint-release.ps1 sets for the viewer / console. DL_ENGINE_EL=0 in the environment turns it off; unset = on when ecc32 is installed.
set ECC=C:\Program Files (x86)\Neos Eureka S.r.l\EurekaLog 7\Bin64\ecc32.exe
set ELENGINE=0
if defined NOSTAGE if exist "%ECC%" set ELENGINE=1
if defined NOSTAGE if "%DL_ENGINE_EL%"=="0" set ELENGINE=0

cd /D "%ROOT%\src\cli"
if "%ELENGINE%"=="1" (set ELPROP=/p:DL_ENGINE_EL=1) else (set ELPROP=/p:DL_ENGINE_EL=0)
REM Which sources this engine is built from, by content: drag-lint.exe.sources beside it (DLT.T220psfhelp.ExeFreshnessGuard reads it).
pwsh -NoProfile -File "%ROOT%\build\stamp-engine-sources.ps1" -Phase Before -Exe "%ROOT%\src\cli\Win64\Debug\drag-lint.exe" -Root "%ROOT%"
if errorlevel 1 exit /b 1
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 %ELPROP% /v:minimal drag-lint.dproj
if errorlevel 1 exit /b 1
if "%ELENGINE%"=="1" (
  "%ECC%" "--el_alter_exe=%ROOT%\src\cli\drag-lint.dproj;%ROOT%\src\cli\Win64\Debug\drag-lint.exe" --el_buildconfig=Debug --el_platform=Win64
  if errorlevel 1 (
    echo ERROR: EurekaLog post-process failed -- drag-lint.exe would not start; deleted
    del /Q "%ROOT%\src\cli\Win64\Debug\drag-lint.exe" 2>NUL
    exit /b 1
  )
  echo OK: -NoStage engine built WITH EurekaLog + detailed .map
)
pwsh -NoProfile -File "%ROOT%\build\stamp-engine-sources.ps1" -Phase After -Exe "%ROOT%\src\cli\Win64\Debug\drag-lint.exe" -Root "%ROOT%"
if errorlevel 1 exit /b 1

REM Stage the tree-sitter companions NEXT TO THE LINKED EXE, not only next to the
REM staged copy. The .pas declarations import them implicitly, so the loader needs
REM them in the exe's own directory. Without this the freshly linked
REM src\cli\Win64\Debug\drag-lint.exe -- which 51 of the 79 suites under
REM tests\autotest resolve -- cannot start: the loader falls through to PATH,
REM finds the x86 copies in third_party\dll, and dies 0xC000007B
REM STATUS_INVALID_IMAGE_FORMAT. That is a bitness mismatch, NOT a missing-DLL
REM error (which would be 0xC0000135), which is why it never looked like a
REM staging problem.
REM
REM WHAT GUARDS THIS: nothing dedicated, by choice. Remove this copy and the first
REM suite run without an explicit -Exe dies at process start, before its first
REM check, across all 51 -- loud and immediate. A .bat-level guard would be a
REM second implementation of the copy below. DLBattery.exe and
REM tests\autotest\run_exe_freshness.ps1 do not close it either: the freshness
REM guard checks exe existence and mtime-vs-newest-source only -- it never looks
REM for tree-sitter DLLs beside the exe, so it could not catch a regression here.
REM The DLLs copied below must be the ones git HEAD records: a merge that could not replace a
REM loaded DLL left the July DFM grammar deployed under a v1.2.0 HEAD (2026-11-10). Lane override:
REM DRAGLINT_ALLOW_DLL_DRIFT=1. Guard: DLTester DLT.T4ds5.ThirdpartyHeadGuard.
pwsh -NoProfile -File "%ROOT%\build\check-thirdparty-head.ps1" -Root "%ROOT%"
if errorlevel 1 exit /b 1
copy /Y "%ROOT%\third_party\dll-win64\tree-sitter*.dll" "%ROOT%\src\cli\Win64\Debug\" >NUL
if errorlevel 1 (
  echo ERROR: failed to stage tree-sitter companions into %ROOT%\src\cli\Win64\Debug
  exit /b 1
)

REM Stage the RULE CATALOGUE beside both exes. rules\ is the only TRACKED copy;
REM <exe-dir>\rules is gitignored, and until now nothing produced it -- so a
REM fresh clone had no external rules at all, and an edit to rules\*.scm was
REM INERT until someone remembered to copy it by hand. That is not theoretical:
REM the bare-except anchor fix was edited, built, and measured against the OLD
REM rule, with the whole suite passing. The Release and Win32 copies were 35 and
REM 104 files behind when this was found.
REM
REM dll-win32 WAS in this list between 0fddcf2 and the Win32 retirement, because
REM the IDE plugin fell back to the engine beside its BPL and that engine had no
REM rules\, so it answered "0 finding(s)" for every file and the editor gutter
REM went blank for a session. The fallback itself is now GONE (owner ruling
REM 2026-08-26: the engine is 64-bit only), so there is no 32-bit engine left to
REM keep a catalogue for. Do not re-add it without re-adding the fallback.
REM
REM DLBattery.exe (register K41) hashes rules\ against both of these
REM and shouts on drift, so this copy and that check are a matched pair: the
REM build makes them right, the battery proves they stayed right.
for %%D in (%STAGEDIRS%) do (
  if not exist "%%~D\rules" mkdir "%%~D\rules"
  REM MIRROR, NOT COPY. copy /Y never DELETES, so a rule RETIRED from rules\
  REM survived beside the exe forever. Retiring hardcoded-absolute-path.scm for
  REM the B7 built-in exposed it: the stale .scm would have loaded ALONGSIDE the
  REM new built-in under the SAME rule id on the next deploy, restoring the very
  REM finding flood the rewrite removed. The battery K41 content check could not
  REM see it either -- it walks rules\ asking present-and-identical, which
  REM finds MISSING and DIFFERS but never ORPHAN. Both halves fixed 2026-08-31.
  if exist "%%~D\rules\*.scm"  del /Q "%%~D\rules\*.scm"
  if exist "%%~D\rules\*.json" del /Q "%%~D\rules\*.json"
  copy /Y "%ROOT%\rules\*.scm"  "%%~D\rules\" >NUL
  copy /Y "%ROOT%\rules\*.json" "%%~D\rules\" >NUL
  if exist "%ROOT%\rules\rule-examples.jsonl" copy /Y "%ROOT%\rules\rule-examples.jsonl" "%%~D\rules\" >NUL
  if exist "%ROOT%\rules\compiler-needs.tsv" copy /Y "%ROOT%\rules\compiler-needs.tsv" "%%~D\rules\" >NUL
  if exist "%ROOT%\rules\builtin-symbols.txt" copy /Y "%ROOT%\rules\builtin-symbols.txt" "%%~D\rules\" >NUL
  if exist "%ROOT%\rules\enum-persist-sinks.txt" copy /Y "%ROOT%\rules\enum-persist-sinks.txt" "%%~D\rules\" >NUL
  if exist "%ROOT%\rules\form-object-without-field.exempt.txt" copy /Y "%ROOT%\rules\form-object-without-field.exempt.txt" "%%~D\rules\" >NUL
)

REM STAGE THE CAST LIBRARY BESIDE BOTH EXES (1.26.2). The converter's editor
REM resolves casts.castlib BESIDE ITS EXE first, and the converter's engine pins
REM copy the dll-win64 tree -- so a castlib that lives only under docs\ never
REM reaches them. Missing it is not cosmetic: 1.26.2's `dfmdata graphic` line is
REM what lets keep-bytes-if-compatible carry a TPicture glyph into TdxSmartGlyph;
REM without it the engine (correctly) refuses to carry, and every glyph is a
REM todo. pack-lint-release.ps1 already puts the same file at the archive root.
for %%D in (%STAGEDIRS%) do (
  copy /Y "%ROOT%\docs\examples\convrules\casts.castlib" "%%~D\casts.castlib" >NUL
  if errorlevel 1 (
    echo ERROR: failed to stage casts.castlib into %%~D
    exit /b 1
  )
)
REM STAGE THE METHOD FORMATTER (2.12). format-method runs yadf2\YADF2.exe beside
REM the engine; it has parser DLLs of its own, therefore a folder of its own.
for %%D in (%STAGEDIRS%) do (
  if not exist "%%~D\yadf2" mkdir "%%~D\yadf2"
  copy /Y "%ROOT%\third_party\yadf2\bin64\*.*" "%%~D\yadf2\" >NUL
  if errorlevel 1 (
    echo ERROR: failed to stage yadf2 into %%~D
    exit /b 1
  )
)
REM STAGE sqlite3.dll BESIDE EVERY STAGED ENGINE. The engine loads it dynamically
REM (FireDAC); it was never shipped, so a machine without RAD Studio on PATH got
REM FTS5=False and "-314 Cannot load vendor library sqlite3.dll". Guarded by
REM tests\autotest\run_installed_layout_sqlite.ps1.
set SQLITE_SRC=C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\sqlite3.dll
if not exist "%SQLITE_SRC%" (
  echo ERROR: x64 sqlite3.dll not found in Studio 37.0 bin64
  exit /b 1
)
REM A byte-identical copy is left alone: any running deployed engine has the DLL
REM loaded, so an unconditional copy /Y failed on the lock BEFORE stage-engine.ps1
REM (below) got its chance to hold and stop the holders (1.40.0 release, 2026-11-02).
for %%D in (%STAGEDIRS%) do (
  fc /b "%SQLITE_SRC%" "%%~D\sqlite3.dll" >NUL 2>&1
  if errorlevel 1 (
    copy /Y "%SQLITE_SRC%" "%%~D\sqlite3.dll" >NUL
    if errorlevel 1 (
      echo ERROR: failed to stage sqlite3.dll into %%~D
      exit /b 1
    )
  )
)
REM -NoStage: everything above landed beside the linked exe only; stop before the engine/switch/uri-handler stage.
if defined NOSTAGE (
  REM SWITCHSTAGE24: DLTester t4fs4 looks for drag-lint-switch.exe beside the engine (like the other companions), so a lane build builds it and copies it next to the linked exe.
  pushd "%ROOT%\src\tools\lsp-switch"
  msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal drag-lint-switch.dproj
  if errorlevel 1 (
    popd
    echo ERROR: drag-lint-switch.dproj build failed
    exit /b 1
  )
  popd
  copy /Y "%ROOT%\src\tools\lsp-switch\Win64\Debug\drag-lint-switch.exe" "%ROOT%\src\cli\Win64\Debug\drag-lint-switch.exe" >NUL
  if errorlevel 1 (
    echo ERROR: failed to stage drag-lint-switch.exe beside the linked exe
    exit /b 1
  )
  echo OK: -NoStage: built src\cli\Win64\Debug\drag-lint.exe, third_party\dll-win64 untouched
  exit /b 0
)
REM v160 VIEWHOST: build the chart viewer host first; stage-engine.ps1 copies drag-lint-view.exe + WebView2Loader.dll
REM beside the engine (Update-ToolExes) and Build-Installer requires them.
call "%HERE%build_view_host.bat"
if errorlevel 1 exit /b 1

REM STAGE THE ENGINE. The plain copy stays FIRST and is the ordinary path: when
REM nothing holds the target this is one copy and no PowerShell is launched.
REM
REM When it does fail, the cause is almost always a LOCK, and the old message
REM ("failed to stage <path>") named the FILE and not the HOLDER -- which is why
REM the real cause took several rebuild cycles to identify. A running process
REM holds an execute lock on its own image, and the Delphi plugin spawns
REM drag-lint.exe as a long-lived LSP child, so an IDE that is merely OPEN
REM blocks the deploy moments after the compile succeeded.
REM
REM stage-engine.ps1 names the holder, asks the plugin to hold off so it will
REM NOT respawn, stops it, and retries. Killing without the hold-off loses the
REM race -- both clients respawn the server within about a second.
copy /Y "%ROOT%\src\cli\Win64\Debug\drag-lint.exe" "%ROOT%\third_party\dll-win64\drag-lint.exe" >NUL
if errorlevel 1 (
  pwsh -NoProfile -File "%ROOT%\build\stage-engine.ps1" -FreshExe "%ROOT%\src\cli\Win64\Debug\drag-lint.exe" -Target "%ROOT%\third_party\dll-win64\drag-lint.exe"
  if errorlevel 1 (
    echo ERROR: failed to stage %ROOT%\third_party\dll-win64\drag-lint.exe
    exit /b 1
  )
)
copy /Y "%ROOT%\src\cli\Win64\Debug\drag-lint.exe.sources" "%ROOT%\third_party\dll-win64\drag-lint.exe.sources" >NUL
echo OK: staged Win64 drag-lint.exe + tree-sitter companions

REM The LSP switch (drag-lint-switch.exe) ships beside the engine and was never built
REM here: the deployed copy went stale (lacked --params / --vscode --on|--off).
REM Staged through stage-engine.ps1 like the engine. Guard:
REM DLTester DLT.T4e4.ReleaseShipsSwitchGuard.
pushd "%ROOT%\src\tools\lsp-switch"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal drag-lint-switch.dproj
if errorlevel 1 (
  popd
  echo ERROR: drag-lint-switch.dproj build failed
  exit /b 1
)
popd
pwsh -NoProfile -File "%ROOT%\build\stage-engine.ps1" -FreshExe "%ROOT%\src\tools\lsp-switch\Win64\Debug\drag-lint-switch.exe" -Target "%ROOT%\third_party\dll-win64\drag-lint-switch.exe"
if errorlevel 1 (
  echo ERROR: failed to stage %ROOT%\third_party\dll-win64\drag-lint-switch.exe
  exit /b 1
)
echo OK: staged Win64 drag-lint-switch.exe

REM v160 INT: the chart viewer host and its WebView2 loader ship beside the engine. stage-engine.ps1 refreshes them only
REM when it stages drag-lint.exe itself (Update-ToolExes, the locked-engine path); the plain copy above never calls it,
REM so a normal build left them out of third_party\dll-win64. Stage them here, like drag-lint-switch.exe.
pwsh -NoProfile -File "%ROOT%\build\stage-engine.ps1" -FreshExe "%ROOT%\src\tools\view-host\Win64\Debug\drag-lint-view.exe" -Target "%ROOT%\third_party\dll-win64\drag-lint-view.exe"
if errorlevel 1 (
  echo ERROR: failed to stage %ROOT%\third_party\dll-win64\drag-lint-view.exe
  exit /b 1
)
copy /Y "%ROOT%\third_party\webview2\x64\WebView2Loader.dll" "%ROOT%\third_party\dll-win64\" >NUL
if errorlevel 1 (
  echo ERROR: failed to stage WebView2Loader.dll
  exit /b 1
)
echo OK: staged drag-lint-view.exe + WebView2Loader.dll

REM v170 CONSOLE-S2D: the stand-alone DL Console (dl-console.exe) and its command data (console-commands.json, which the
REM console reads BESIDE the engine) ship beside the engine. Staged like the viewer host: the exe through stage-engine.ps1,
REM the generated json (tracked, kept current by featuregen) by a plain copy. Guard: tests\autotest\run_release_pack_payload_guard.ps1.
call "%HERE%build_dl_console.bat"
if errorlevel 1 (
  echo ERROR: build_dl_console.bat failed
  exit /b 1
)
pwsh -NoProfile -File "%ROOT%\build\stage-engine.ps1" -FreshExe "%ROOT%\src\tools\dl-console\Win64\Debug\dl-console.exe" -Target "%ROOT%\third_party\dll-win64\dl-console.exe"
if errorlevel 1 (
  echo ERROR: failed to stage %ROOT%\third_party\dll-win64\dl-console.exe
  exit /b 1
)
copy /Y "%ROOT%\features\generated\console-commands.json" "%ROOT%\third_party\dll-win64\" >NUL
if errorlevel 1 (
  echo ERROR: failed to stage console-commands.json
  exit /b 1
)
echo OK: staged dl-console.exe + console-commands.json

REM The draglint:// protocol handler ships beside the engine: Build-Installer
REM throws without drag-lint-open.exe, so every engine build also builds it.
call "%HERE%build_uri_handler.bat"
if errorlevel 1 (
  echo ERROR: build_uri_handler.bat failed
  exit /b 1
)
echo OK: staged drag-lint-open.exe

REM v167 PIPEMOD-BUILD: the data modules beside BOTH exes (SPEC-PIPEMOD 9): dl-data-firebird / dl-data-csv (Win64) in
REM modules\, dl-data-paradox (Win32, BDE) in modules\x86\, each through stage-engine.ps1. Never the test-only fake.
call "%HERE%build_pipemod_all.bat" %STAGEDIRS%
if errorlevel 1 (
  echo ERROR: build_pipemod_all.bat failed
  exit /b 1
)
echo OK: staged the data modules
endlocal
