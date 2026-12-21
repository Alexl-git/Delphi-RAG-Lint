@echo off
REM Build every SHIPPED data module (1.67 PIPEMOD, SPEC-PIPEMOD section 9) and stage them into each engine folder named.
REM Usage: build_pipemod_all.bat [<engine dir> ...]
REM   no argument   build only (src\tools\data-modules\<kind>\<Platform>\Debug\)
REM   <engine dir>  stage through build\stage-pipemod.ps1: <dir>\modules\dl-data-<kind>.exe (Win64) and
REM                 <dir>\modules\x86\dl-data-paradox.exe (Win32), each copy through stage-engine.ps1 (hold + retry),
REM                 then the layout / bitness check. A folder under third_party\dll-win32 or third_party\dll is refused.
REM The shipped set is firebird (Win64), csv (Win64), excel (Win64), paradox (Win32). dl-data-fake is TEST-ONLY: it is never built or
REM staged here (tests build it with src\tools\data-modules\fake\build_fake.bat). Keep this list and $PipeModShipped in
REM build\PipeModLayout.ps1 in step: tests\autotest\run_pipemod_layout_guard.ps1 compares them.
REM Prints PIPEMOD_ALL_EXITCODE=<n> last; exit code 0 = every module built (and staged).
setlocal
set PM_HERE=%~dp0
call "%PM_HERE%_build_pipemod_local.bat" firebird Win64
if errorlevel 1 goto failed
call "%PM_HERE%_build_pipemod_local.bat" csv Win64
if errorlevel 1 goto failed
call "%PM_HERE%_build_pipemod_local.bat" excel Win64
if errorlevel 1 goto failed
call "%PM_HERE%_build_pipemod_local.bat" paradox Win32
if errorlevel 1 goto failed
:stage
if "%~1"=="" goto done
pwsh -NoProfile -File "%PM_HERE%stage-pipemod.ps1" -EngineDir "%~1"
if errorlevel 1 goto failed
shift
goto stage
:done
echo PIPEMOD_ALL_EXITCODE=0
endlocal & exit /b 0
:failed
echo ERROR: build_pipemod_all.bat failed (see the lines above)
echo PIPEMOD_ALL_EXITCODE=1
endlocal & exit /b 1
