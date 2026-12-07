@echo off
setlocal
if not defined EXE set EXE=%~dp0..\..\third_party\dll-win64\drag-lint.exe
set DB=%~dp0..\t1.sqlite
del /q "%DB%" 2>NUL
"%EXE%" index "%~dp0Smoke.pas" --db "%DB%"
"%EXE%" sql --query "SELECT name FROM sqlite_master WHERE type='table' AND name='symbol_docs'" --db "%DB%" | findstr /x "symbol_docs" >NUL || (echo FAIL: symbol_docs table missing && exit /b 1)
echo PASS
