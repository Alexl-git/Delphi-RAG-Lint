@echo off
REM v1.62 SHUTDOWN-AV: build the teardown probe package, its runtime-package host and the JoinOrPin tests (Win32, like bds.exe) from THIS checkout.
REM Usage: _build_teardown_tests_local.bat [outdir]
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\teardown"
set OUT=%~1
if "%OUT%"=="" set OUT=.
if not exist "%OUT%\dcu" mkdir "%OUT%\dcu"
dcc32 -B -LE"%OUT%" -LN"%OUT%" -NU"%OUT%\dcu" -NSSystem;Winapi TeardownProbe.dpk
if errorlevel 1 goto done
dcc32 -B -LUrtl -E"%OUT%" -NU"%OUT%\dcu" -NSSystem;Winapi TeardownHost.dpr
if errorlevel 1 goto done
dcc32 -B -E"%OUT%" -NU"%OUT%\dcu" -NSSystem;Winapi ThreadJoinTests.dpr
if errorlevel 1 goto done
dcc32 -B -E"%OUT%" -NU"%OUT%\dcu" -NSSystem;Winapi GhostTextStopTests.dpr
:done
echo BUILD_EXITCODE=%errorlevel%