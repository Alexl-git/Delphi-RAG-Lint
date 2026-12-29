@echo off
setlocal
set HERE=%~dp0
if not defined EXE set EXE=%HERE%..\..\third_party\dll-win64\drag-lint.exe

REM OFF by default since 2.8, 2.9 and 2.13, so the run names them.
"%EXE%" lint "%HERE%RuleTest.pas" --enable assert-call,case-magic-numbers,nested-with,compiler-magic-comments > "%HERE%t56_out.txt" 2>&1
type "%HERE%t56_out.txt"

findstr /c:"compiler-magic-comments" "%HERE%t56_out.txt" >NUL || (echo FAIL: compiler-magic-comments did not fire && exit /b 1)
findstr /c:"nested-with" "%HERE%t56_out.txt" >NUL || (echo FAIL: nested-with did not fire && exit /b 1)
findstr /c:"assert-call" "%HERE%t56_out.txt" >NUL || (echo FAIL: assert-call did not fire && exit /b 1)
findstr /c:"case-magic-numbers" "%HERE%t56_out.txt" >NUL || (echo FAIL: case-magic-numbers did not fire && exit /b 1)
echo PASS
exit /b 0
