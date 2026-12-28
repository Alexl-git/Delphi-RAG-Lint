@echo off
REM rsvars.bat of RAD Studio 37.0, then the 64-bit compilers first: bin\dcc64.exe and dcc32.exe are 32-bit programs that leave
REM handles open in the process System (tests\dltester\common\DLT.Compiler.pas says why). Call this, never rsvars.bat, before dcc or msbuild.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat" >NUL
if errorlevel 1 exit /b 1
if not exist "%BDS%\bin64\dcc64.exe" exit /b 0
set "PATH=%BDS%\bin64;%PATH%"
set "DCC_PreferredToolArchitecture=x64"
exit /b 0
