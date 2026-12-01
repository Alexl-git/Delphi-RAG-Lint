@echo off
REM Build the OQ3 caption-rule test runner (Win64) from THIS checkout. Lane ORM3-FILL (1.62).
REM Usage: _build_fieldrepo_captionrule_tests_local.bat [outdir]
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo"
set OUT=%~1
if "%OUT%"=="" set OUT=.
if not exist "%OUT%\dcu" mkdir "%OUT%\dcu"
dcc64 -B -NU"%OUT%\dcu" -E"%OUT%" -U"..\..\src\sql" -NSSystem;Winapi;System.Win;Data;FireDAC CaptionRuleTests.dpr
echo BUILD_EXITCODE=%errorlevel%
