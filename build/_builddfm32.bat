@echo off
REM Build tree-sitter-dfm.dll for Win32 (x86) via cl.exe and stage it to dll-win32 AND dll.
REM 149 DF: "tree-sitter build" ignores the vcvars32 environment and links an x64 DLL even under
REM _vsenv.bat 32 (PE machine 0x8664 verified), so the Win32 route compiles src\parser.c with cl
REM /MACHINE:X86 the way _builddfm32_manual.bat does. parser.c includes tree_sitter/parser.h
REM relative to its own folder, so no extra include path is needed.
REM Usage: %~nx0 [grammar-checkout] [output-dll]
REM   grammar-checkout  default C:\Projects\tree-sitter-dfm (a worktree path works)
REM   output-dll        default <this checkout>\third_party\dll-win32\tree-sitter-dfm.dll
set "GRAM=%~1"
if "%GRAM%"=="" set "GRAM=C:\Projects\tree-sitter-dfm"
REM the checkout this bat lives in, never the main tree by name: a lane worktree writes its own third_party
for %%I in ("%~dp0..") do set "ROOT=%%~fI"
set "OUT=%~2"
if "%OUT%"=="" set "OUT=%ROOT%\third_party\dll-win32\tree-sitter-dfm.dll"
REM The copy into the legacy dll\ folder happens for the default output only: a given output-dll is the one file written.
set "LEGACY="
if "%~2"=="" set "LEGACY=%ROOT%\third_party\dll\tree-sitter-dfm.dll"
for %%I in ("%OUT%") do set "OUTBASE=%%~dpnI"
call "%~dp0_vsenv.bat" 32 >NUL 2>NUL
cd /D "%~dp0"
cl /nologo /O2 /LD /MD /D_CRT_SECURE_NO_WARNINGS /wd4146 /wd4244 /wd4267 /wd4090 ^
   "%GRAM%\src\parser.c" ^
   /Fe:"%OUT%" ^
   /link /EXPORT:tree_sitter_dfm /MACHINE:X86
if errorlevel 1 goto :done
if defined LEGACY copy /Y "%OUT%" "%LEGACY%" >NUL
del /Q "%~dp0parser.obj" "%OUTBASE%.exp" "%OUTBASE%.lib" >NUL 2>NUL
:done
echo EXIT:%errorlevel%
