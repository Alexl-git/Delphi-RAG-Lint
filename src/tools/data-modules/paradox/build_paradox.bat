@echo off
REM Build dl-data-paradox.exe (1.67 lane PIPEMOD-PDX). Win32 ONLY (BDE); there is no Win64 platform. Output: .\Win32\Debug\,
REM or the folder given as the first argument (exe there, dcus in its dcu-paradox\).
set "OUTPROPS="
if not "%~1"=="" set "OUTPROPS=/p:DCC_ExeOutput="%~f1" /p:DCC_DcuOutput="%~f1\dcu-paradox""
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
msbuild /t:Build /p:Config=Debug /p:Platform=Win32 /v:minimal %OUTPROPS% dl-data-paradox.dproj
echo BUILD_EXITCODE=%errorlevel%
