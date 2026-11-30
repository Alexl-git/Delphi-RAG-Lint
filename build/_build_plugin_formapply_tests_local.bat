@echo off
REM Build the in-process form apply tests of the IDE plugin (TTOTA 1.61, Win64) from THIS checkout.
REM Usage: _build_plugin_formapply_tests_local.bat [outdir]
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\plugin\formapply"
set OUT=%~1
if "%OUT%"=="" set OUT=.
if not exist "%OUT%\dcu" mkdir "%OUT%\dcu"
dcc64 -B -NU"%OUT%\dcu" -E"%OUT%" -NSSystem;Winapi;System.Win;Vcl;Data FormApplyTests.dpr
echo MODEL_EXITCODE=%errorlevel%