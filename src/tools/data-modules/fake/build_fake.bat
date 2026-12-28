@echo off
REM Build dl-data-fake.exe (1.67 lane PIPEMOD-CORE). Arg 1: Win64 (default) or Win32. Output: .\<Platform>\Debug\.
call "%~dp0..\..\..\..\build\rsvars64.bat"
cd /D "%~dp0"
set PM_PLATFORM=Win64
if /I "%~1"=="Win32" set PM_PLATFORM=Win32
msbuild /t:Build /p:Config=Debug /p:Platform=%PM_PLATFORM% /v:minimal dl-data-fake.dproj
echo BUILD_EXITCODE=%errorlevel%