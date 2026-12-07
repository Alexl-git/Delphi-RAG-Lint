@echo off
setlocal
set HERE=%~dp0
if not defined EXE set EXE=%HERE%..\..\third_party\dll-win64\drag-lint.exe
pwsh -NoProfile -File "%HERE%lsp_send.ps1" T26 "%HERE%t26_in.bin"
if errorlevel 1 (echo FAIL: lsp_send.ps1 failed && exit /b 1)
type "%HERE%t26_in.bin" | "%EXE%" lsp --db "%HERE%t8.sqlite" > "%HERE%t26_out.txt"
type "%HERE%t26_out.txt"
findstr /c:"publishDiagnostics" "%HERE%t26_out.txt" >NUL || (echo FAIL: no publishDiagnostics notification && exit /b 1)
echo PASS
exit /b 0
