@echo off
REM Build the field-repository schema-5 (GRIDCOL2 / NOTES) test runner (Win64) from THIS checkout.
call "%~dp0rsvars64.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\src\sql" -NSSystem;Winapi;System.Win;Data;FireDAC GridCol2SchemaTests.dpr
echo BUILD_EXITCODE=%errorlevel%
