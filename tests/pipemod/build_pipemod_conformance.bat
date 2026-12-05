@echo off
REM Build the PIPEMOD conformance suite console (1.67 lane PIPEMOD-CONF) from THIS checkout. Arg 1: Win64 (default) or Win32.
REM Output: bin\<Platform>\PipeModConformance.exe
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
set PM_DCC=dcc64
set PM_OUT=Win64
if /I "%~1"=="Win32" set PM_DCC=dcc32
if /I "%~1"=="Win32" set PM_OUT=Win32
if not exist "dcu\conf-%PM_OUT%" mkdir "dcu\conf-%PM_OUT%"
if not exist "bin\%PM_OUT%" mkdir "bin\%PM_OUT%"
%PM_DCC% -B -NU"dcu\conf-%PM_OUT%" -E"bin\%PM_OUT%" -U"..\..\src\pipemod;..\..\src\core" -NSSystem;Winapi;System.Win;Data PipeModConformance.dpr
echo BUILD_EXITCODE=%errorlevel%
