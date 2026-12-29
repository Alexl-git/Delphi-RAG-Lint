@echo off
setlocal
set HERE=%~dp0
if not defined EXE set EXE=%HERE%..\..\third_party\dll-win64\drag-lint.exe
"%EXE%" lint "%HERE%BrokenSyntax.pas" > "%HERE%t53_out.txt" 2>&1
type "%HERE%t53_out.txt"
rem 2.12: one place is named once, syntax-error stands for parser-error
findstr /c:"syntax-error" "%HERE%t53_out.txt" >NUL || (echo FAIL: neither syntax-error nor parser-error fired && exit /b 1)
echo PASS
exit /b 0
