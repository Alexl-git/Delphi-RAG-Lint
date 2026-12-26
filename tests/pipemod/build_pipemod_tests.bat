@echo off
REM Build the PIPEMOD unit tests (1.67 lane PIPEMOD-CORE) from THIS checkout. Arg 1: Win64 (default) or Win32.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
set PM_DCC=dcc64
set PM_OUT=Win64
if /I "%~1"=="Win32" set PM_DCC=dcc32
if /I "%~1"=="Win32" set PM_OUT=Win32
if not exist "dcu\%PM_OUT%" mkdir "dcu\%PM_OUT%"
if not exist "bin\%PM_OUT%" mkdir "bin\%PM_OUT%"
%PM_DCC% -B -NU"dcu\%PM_OUT%" -E"bin\%PM_OUT%" -U"..\..\src\pipemod;..\..\src\core;..\..\src\sql;..\..\src\cli;..\..\src\lint;..\..\src\lint\v280" -NSSystem;Winapi;System.Win;Data PipeModTests.dpr
echo BUILD_EXITCODE=%errorlevel%