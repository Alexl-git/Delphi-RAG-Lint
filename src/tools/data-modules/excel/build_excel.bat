@echo off
REM Build dl-data-excel.exe (2.2 lane D03). Win64 only (SPEC-PIPEMOD section 9). Output: .\Win64\Debug\.
call "%~dp0..\..\..\..\build\rsvars64.bat"
cd /D "%~dp0"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal dl-data-excel.dproj
echo BUILD_EXITCODE=%errorlevel%