@echo off
REM Build the field-repository lookup settings test runner (Win64, 1.62 lane LOOKUP-SPEC) from THIS checkout.
call "%~dp0rsvars64.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\src\sql;..\..\src\project;..\..\src\core" -NSSystem;Winapi;System.Win;Data;FireDAC LookupTierTests.dpr
echo BUILD_EXITCODE=%errorlevel%