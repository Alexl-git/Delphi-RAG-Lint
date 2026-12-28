@echo off
REM Build the regeneration planner test runner (Win64, 1.64 lane RG-A) from THIS checkout.
call "%~dp0rsvars64.bat"
cd /D "%~dp0..\tests\fieldrepo\regen\plan"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\..\..\src\sql;..\..\..\..\src\core;..\..\..\..\src\lint;..\..\..\..\src\lint\v280" -NSSystem;Winapi;System.Win;Data;FireDAC RegenPlanTests.dpr
echo BUILD_EXITCODE=%errorlevel%
