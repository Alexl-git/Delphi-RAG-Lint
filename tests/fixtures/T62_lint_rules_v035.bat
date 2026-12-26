@echo off
setlocal
set HERE=%~dp0
if not defined EXE set EXE=%HERE%..\..\third_party\dll-win64\drag-lint.exe

REM OFF by default since 2.8, so the run names them.
"%EXE%" lint "%HERE%RuleTest.pas" --enable inherited-bare > "%HERE%t62_out.txt" 2>&1
type "%HERE%t62_out.txt"

findstr /c:"boolean-comparison-true" "%HERE%t62_out.txt" >NUL || (echo FAIL: boolean-comparison-true did not fire && exit /b 1)
findstr /c:"redundant-as-tobject" "%HERE%t62_out.txt" >NUL || (echo FAIL: redundant-as-tobject did not fire && exit /b 1)
findstr /c:"inherited-bare" "%HERE%t62_out.txt" >NUL || (echo FAIL: inherited-bare did not fire && exit /b 1)
echo PASS
exit /b 0
