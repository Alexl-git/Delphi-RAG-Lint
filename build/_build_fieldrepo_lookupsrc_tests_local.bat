@echo off
REM Build the field-repository lookup source resolver tests (Win64, 1.62 lane LOOKUP-RES) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
set S=..\..\src
dcc64 -B -NUdcu -E. -U"%S%\sql;%S%\project;%S%\lsp;%S%\parser;%S%\doc;%S%\query;%S%\refactor;%S%\core;%S%\diagnostics;%S%\index;%S%\storage;%S%\lint;%S%\analysis;%S%\preprocess;..\..\third_party\delphi-tree-sitter" -NSSystem;Winapi;System.Win;Data;FireDAC;Vcl LookupSourceTests.dpr
set RC=%errorlevel%
copy /Y "..\..\third_party\dll-win64\tree-sitter*.dll" . >NUL
echo BUILD_EXITCODE=%RC%
