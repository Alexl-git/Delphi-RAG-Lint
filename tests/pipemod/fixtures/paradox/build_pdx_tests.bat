@echo off
REM Build PdxTests.exe (1.67 lane PIPEMOD-PDX) from THIS checkout. Win32 only (BDE). Output: .\bin\Win32\,
REM or the folder given as the first argument (exe there, dcus in its dcu-PdxTests\).
set "BIN=bin\Win32"
set "DCU=dcu\Win32"
if not "%~1"=="" set "BIN=%~f1"
if not "%~1"=="" set "DCU=%~f1\dcu-PdxTests"
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
if not exist "%DCU%" mkdir "%DCU%"
if not exist "%BIN%" mkdir "%BIN%"
dcc32 -B -NU"%DCU%" -E"%BIN%" -U"..\..\..\..\src\pipemod;..\..\..\..\src\core;..\..\..\..\src\tools\data-modules\paradox" -NSSystem;Winapi;System.Win;Data;Bde PdxTests.dpr
echo BUILD_EXITCODE=%errorlevel%
