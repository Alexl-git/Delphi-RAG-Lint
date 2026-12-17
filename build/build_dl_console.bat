@echo off
REM Build dl-console.exe (Win64) -- the stand-alone DL Console (v170 CONSOLE-S1). Plain VCL, no third-party units.
REM Usage: build_dl_console.bat [Debug|Release]      (default Debug)
REM
REM First compiles the manifest + version info resource (make_console_res.ps1: the version is DRAGLINT_VERSION), then builds.
REM The exe stays in src\tools\dl-console\Win64\<Config>. build_draglint_win64.bat stages the Debug one beside the engine
REM (third_party\dll-win64) with console-commands.json; pack-lint-release.ps1 builds Release and stages it the same way. It
REM looks for drag-lint.exe beside itself, then in the sibling folder dll-win64; from a build tree start it with --engine <drag-lint.exe>.
setlocal
set CFG=%~1
if "%CFG%"=="" set CFG=Debug
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
if errorlevel 1 exit /b 1

pwsh -NoProfile -File "%~dp0make_console_res.ps1" -Root "%~dp0.."
if errorlevel 1 exit /b 1

cd /D "%~dp0..\src\tools\dl-console"
msbuild /t:Build /p:Config=%CFG% /p:Platform=Win64 /v:minimal dl-console.dproj
if errorlevel 1 exit /b 1
echo OK: built Win64 %CFG% dl-console.exe
endlocal