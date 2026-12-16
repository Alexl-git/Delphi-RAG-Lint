@echo off
REM Build tree-sitter.dll for Win32 (x86) -- matches the Win32 IDE plugin BPL.
REM Usage: %~nx0 [output-dll]
REM   output-dll  default <this checkout>\third_party\dll-win32\tree-sitter.dll
REM the checkout this bat lives in, never the main tree by name: a lane worktree writes its own third_party
for %%I in ("%~dp0..") do set "ROOT=%%~fI"
set "OUT=%~1"
if "%OUT%"=="" set "OUT=%ROOT%\third_party\dll-win32\tree-sitter.dll"
set "TSLIB=C:\Projects\tree-sitter-delphi13\node_modules\tree-sitter\vendor\tree-sitter\lib"
call "%~dp0_vsenv.bat" 32 >NUL 2>NUL
cd /D "%~dp0"
cl /nologo /O2 /LD /MD /D_CRT_SECURE_NO_WARNINGS /wd4146 /wd4244 /wd4267 /wd4090 ^
   /I "%TSLIB%\include" ^
   /I "%TSLIB%\src" ^
   "%TSLIB%\src\lib.c" ^
   /Fe:"%OUT%" ^
   /link /DEF:"%ROOT%\build\tree-sitter-runtime.def" ^
         /MACHINE:X86
echo EXIT:%errorlevel%
