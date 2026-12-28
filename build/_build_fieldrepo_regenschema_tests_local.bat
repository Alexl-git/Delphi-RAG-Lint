@echo off
REM Build the field-repository schema-8 (contract C3) test runner (Win64, 1.63 lane RG-MODEL) from THIS checkout.
call "%~dp0rsvars64.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\src\sql" -NSSystem;Winapi;System.Win;Data;FireDAC RegenSchemaTests.dpr
echo BUILD_EXITCODE=%errorlevel%