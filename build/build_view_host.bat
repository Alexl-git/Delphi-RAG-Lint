@echo off
REM Build drag-lint-view.exe (Win64 Debug) -- the chart viewer host (v160 VIEWHOST, G77 plan S2).
REM
REM Builds only: the exe stays in src\tools\view-host\Win64\Debug, where build\stage-engine.ps1 (run for
REM drag-lint.exe by build_draglint_win64.bat) picks it up together with third_party\webview2\x64\
REM WebView2Loader.dll and copies both beside the deployed engine when newer. GUI subsystem, VCL + TEdgeBrowser.
REM
REM v230 ELCOND23: EurekaLog error reports are optional, as in build_dl_console.bat. DL_EUREKALOG=1 builds WITH
REM EurekaLog (ecc32 required: fails without), 0 WITHOUT, unset = auto: on when ecc32 is installed, off elsewhere.
setlocal
set HERE=%~dp0
set ROOT=%HERE%..

set ECC=C:\Program Files (x86)\Neos Eureka S.r.l\EurekaLog 7\Bin64\ecc32.exe
if not defined DL_EUREKALOG if exist "%ECC%" set DL_EUREKALOG=1
if not defined DL_EUREKALOG set DL_EUREKALOG=0
if not "%DL_EUREKALOG%"=="1" goto :elchecked
if exist "%ECC%" goto :elchecked
echo ERROR: DL_EUREKALOG=1 but EurekaLog's ecc32.exe is not installed (set DL_EUREKALOG=0 to build without EurekaLog)
exit /b 1
:elchecked

REM DL_VIEW_HOST_PREBUILT=1: as DL_CONSOLE_PREBUILT in build_dl_console.bat -- the exe that DLBattery.exe prepare built is kept.
if not "%DL_VIEW_HOST_PREBUILT%"=="1" goto :build
set OUTEXE=%ROOT%\src\tools\view-host\Win64\Debug\drag-lint-view.exe
if not exist "%OUTEXE%" goto :build
if not "%DL_EUREKALOG%"=="1" goto :keep
pwsh -NoProfile -File "%HERE%check_eurekalog_exe.ps1" -Exe "%OUTEXE%"
if errorlevel 1 goto :build
:keep
echo OK: kept the prebuilt Win64 drag-lint-view.exe
exit /b 0

:build
set RSVARS="C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
call %RSVARS%
if errorlevel 1 exit /b 1

cd /D "%ROOT%\src\tools\view-host"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /p:DL_EUREKALOG=%DL_EUREKALOG% /v:minimal drag-lint-view.dproj
if errorlevel 1 exit /b 1
set OUTEXE=%CD%\Win64\Debug\drag-lint-view.exe
if "%DL_EUREKALOG%"=="1" goto :eurekalog
echo OK: built without EurekaLog (DL_EUREKALOG=0)
goto :built

:eurekalog
REM msbuild compiles EurekaLog's code but never injects its OPTIONS (drag-lint-view.eof): ecc32 --el_alter_exe does
REM (post-process only, reads the detailed .map, DCC_MapFile=3). Any failure deletes the exe so nothing stages it.
"%ECC%" "--el_alter_exe=%CD%\drag-lint-view.dproj;%OUTEXE%" --el_buildconfig=Debug --el_platform=Win64
if errorlevel 1 (
  echo ERROR: EurekaLog post-process failed -- drag-lint-view.exe would not start; deleted
  del /Q "%OUTEXE%" 2>NUL
  exit /b 1
)
pwsh -NoProfile -File "%HERE%check_eurekalog_exe.ps1" -Exe "%OUTEXE%"
if errorlevel 1 (
  del /Q "%OUTEXE%" 2>NUL
  exit /b 1
)
echo OK: EurekaLog options injected
:built
echo OK: built Win64 drag-lint-view.exe
endlocal