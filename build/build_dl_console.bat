@echo off
REM Build dl-console.exe (Win64) -- the stand-alone DL Console (v170 CONSOLE-S1). Plain VCL plus EurekaLog (error reports).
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

REM v210 CELOG: EurekaLog post-process. dl-console.dproj compiles EurekaLog in (EUREKALOG define) but msbuild never injects
REM its OPTIONS (dl-console.eof): an exe built by msbuild alone dies at start-up with 0x80004005. ecc32 --el_alter_exe is
REM post-process only (no recompile) and reads the detailed .map beside the exe (DCC_MapFile=3 in the .dproj). Any failure
REM here fails the build: the half-built exe is deleted so nothing stages or ships it.
set ECC=C:\Program Files (x86)\Neos Eureka S.r.l\EurekaLog 7\Bin64\ecc32.exe
set OUTEXE=%CD%\Win64\%CFG%\dl-console.exe
if not exist "%ECC%" goto :noecc
"%ECC%" "--el_alter_exe=%CD%\dl-console.dproj;%OUTEXE%" --el_buildconfig=%CFG% --el_platform=Win64
if errorlevel 1 (
  echo ERROR: EurekaLog post-process failed -- dl-console.exe would not start; deleted
  del /Q "%OUTEXE%" 2>NUL
  exit /b 1
)
pwsh -NoProfile -File "%~dp0check_eurekalog_exe.ps1" -Exe "%OUTEXE%"
if errorlevel 1 (
  del /Q "%OUTEXE%" 2>NUL
  exit /b 1
)
echo OK: EurekaLog options injected
echo OK: built Win64 %CFG% dl-console.exe
endlocal