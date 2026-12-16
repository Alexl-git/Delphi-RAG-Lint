@echo off
REM Manually build tree-sitter-dfm.dll for Win32 via cl.exe.
REM Usage: %~nx0 [grammar-checkout] [output-dll]
REM   grammar-checkout  default C:\Projects\tree-sitter-dfm (a worktree path works)
REM   output-dll        default <this checkout>\third_party\dll-win32\tree-sitter-dfm.dll
set "GRAM=%~1"
if "%GRAM%"=="" set "GRAM=C:\Projects\tree-sitter-dfm"
REM the checkout this bat lives in, never the main tree by name: a lane worktree writes its own third_party
for %%I in ("%~dp0..") do set "ROOT=%%~fI"
set "OUT=%~2"
if "%OUT%"=="" set "OUT=%ROOT%\third_party\dll-win32\tree-sitter-dfm.dll"
call "%~dp0_vsenv.bat" 32 >NUL 2>NUL
cd /D "%~dp0"
cl /nologo /O2 /LD /MD /D_CRT_SECURE_NO_WARNINGS /wd4146 /wd4244 /wd4267 /wd4090 ^
   /I "C:\Projects\tree-sitter-delphi13\node_modules\tree-sitter\vendor\tree-sitter\lib\include" ^
   "%GRAM%\src\parser.c" ^
   /Fe:"%OUT%" ^
   /link /EXPORT:tree_sitter_dfm /MACHINE:X86
echo EXIT:%errorlevel%
