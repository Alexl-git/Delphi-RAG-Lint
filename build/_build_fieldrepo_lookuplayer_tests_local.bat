@echo off
REM Build the tier 3 lookup layer test runner (Win64, 1.62 lane LOOKUP-LAYER) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\src\sql;..\..\src\project;..\..\src\core;..\..\src\lint;..\..\src\preprocess;..\..\src\parser;..\..\src\doc;..\..\src\query;..\..\src\refactor;..\..\src\storage;..\..\src\analysis;..\..\src\config;..\..\src\index;..\..\src\lsp;..\..\src\diagnostics;..\..\third_party\delphi-tree-sitter" -NSSystem;Winapi;System.Win;Data;FireDAC LookupLayerTests.dpr
echo BUILD_EXITCODE=%errorlevel%