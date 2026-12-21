@echo off
REM Build ONE data module (1.67 PIPEMOD, SPEC-PIPEMOD section 9): rsvars -> cd -> msbuild, the delphi-build shape.
REM Usage: _build_pipemod_local.bat <kind> <Win32|Win64> [Debug|Release]
REM   kind = firebird | csv | excel | paradox | fake. Output: src\tools\data-modules\<kind>\<Platform>\<Config>\dl-data-<kind>.exe
REM Bitness is fixed per kind and a wrong pair is REFUSED here, before msbuild: firebird, csv and excel are Win64 only,
REM paradox is Win32 only (BDE is 32-bit; its .dproj has no Win64 platform), fake (test-only, never staged) is either.
REM Prints BUILD_EXITCODE=<n>; exit code 0 = built.
setlocal
set PM_KIND=%~1
set PM_PLAT=%~2
set PM_CFG=%~3
if "%PM_CFG%"=="" set PM_CFG=Debug
if "%PM_KIND%"=="" goto usage
if /I "%PM_PLAT%"=="Win32" goto platok
if /I "%PM_PLAT%"=="Win64" goto platok
goto usage
:platok
if /I "%PM_KIND%"=="firebird" if /I not "%PM_PLAT%"=="Win64" goto wrongbits
if /I "%PM_KIND%"=="csv" if /I not "%PM_PLAT%"=="Win64" goto wrongbits
if /I "%PM_KIND%"=="excel" if /I not "%PM_PLAT%"=="Win64" goto wrongbits
if /I "%PM_KIND%"=="paradox" if /I not "%PM_PLAT%"=="Win32" goto wrongbits
set PM_DIR=%~dp0..\src\tools\data-modules\%PM_KIND%
if not exist "%PM_DIR%\dl-data-%PM_KIND%.dproj" (
  echo ERROR: no project %PM_DIR%\dl-data-%PM_KIND%.dproj
  echo BUILD_EXITCODE=2
  endlocal & exit /b 2
)
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%PM_DIR%"
msbuild /t:Build /p:Config=%PM_CFG% /p:Platform=%PM_PLAT% /v:minimal dl-data-%PM_KIND%.dproj
set PM_RC=%errorlevel%
echo BUILD_EXITCODE=%PM_RC%
endlocal & exit /b %PM_RC%
:wrongbits
echo ERROR: dl-data-%PM_KIND% is not built for %PM_PLAT% (firebird / csv: Win64 only; paradox: Win32 only)
echo BUILD_EXITCODE=2
endlocal & exit /b 2
:usage
echo usage: _build_pipemod_local.bat ^<firebird^|csv^|paradox^|fake^> ^<Win32^|Win64^> [Debug^|Release]
echo BUILD_EXITCODE=2
endlocal & exit /b 2
