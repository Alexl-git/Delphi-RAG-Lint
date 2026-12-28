@echo off
REM Build the RG-PROC procedural-regeneration test runner (Win64) from THIS checkout.
call "%~dp0rsvars64.bat"
cd /D "%~dp0..\tests\fieldrepo\regen\proc"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\..\..\src\sql;..\..\..\..\src\core;..\..\..\..\src\lint;..\..\..\..\src\lint\v280" -NSSystem;Winapi;System.Win;Data;FireDAC RegenProcTests.dpr
echo BUILD_EXITCODE=%errorlevel%
