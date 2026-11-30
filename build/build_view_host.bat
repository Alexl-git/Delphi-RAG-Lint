@echo off
REM Build drag-lint-view.exe (Win64 Debug) -- the chart viewer host (v160 VIEWHOST, G77 plan S2).
REM
REM Builds only: the exe stays in src\tools\view-host\Win64\Debug, where build\stage-engine.ps1 (run for
REM drag-lint.exe by build_draglint_win64.bat) picks it up together with third_party\webview2\x64\
REM WebView2Loader.dll and copies both beside the deployed engine when newer. GUI subsystem, VCL + TEdgeBrowser.
setlocal
set RSVARS="C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
call %RSVARS%
if errorlevel 1 exit /b 1

set HERE=%~dp0
set ROOT=%HERE%..

cd /D "%ROOT%\src\tools\view-host"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal drag-lint-view.dproj
if errorlevel 1 exit /b 1
echo OK: built Win64 drag-lint-view.exe
endlocal