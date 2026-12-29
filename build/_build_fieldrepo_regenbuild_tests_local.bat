@echo off
REM Build the regen-build test runner (Win64, 1.65 lane RG-B) from THIS checkout. Output: beside the .dpr,
REM or the folder given as the first argument (exe there, dcus in its dcu\).
set "OUTDIR=."
if not "%~1"=="" set "OUTDIR=%~f1"
call "%~dp0rsvars64.bat"
cd /D "%~dp0..\tests\fieldrepo\regen\build"
if not exist "%OUTDIR%\dcu" mkdir "%OUTDIR%\dcu"
dcc64 -B -NU"%OUTDIR%\dcu" -E"%OUTDIR%" -U"..\..\..\..\src\sql;..\..\..\..\src\cli;..\..\..\..\src\core;..\..\..\..\src\lint;..\..\..\..\src\lint\v280;..\..\..\..\src\pipemod;..\..\..\..\src\tools\data-modules\firebird" -NSSystem;Winapi;System.Win;Data;FireDAC RegenBuildTests.dpr
echo BUILD_EXITCODE=%errorlevel%