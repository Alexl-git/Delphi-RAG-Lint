@echo off
REM Build dl-data-firebird.exe (1.67 lane PIPEMOD-FB), Win64 only. Output: .\Win64\Debug\,
REM or the folder given as the first argument (exe there, dcus in its dcu-firebird\).
set "OUTPROPS="
if not "%~1"=="" set "OUTPROPS=/p:DCC_ExeOutput="%~f1" /p:DCC_DcuOutput="%~f1\dcu-firebird""
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal %OUTPROPS% dl-data-firebird.dproj
echo BUILD_EXITCODE=%errorlevel%
