@echo off
REM Build the TTCSV (CSV -> FDMemTable) console test runner (Win64) from THIS checkout.
call "%~dp0rsvars64.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -NSSystem;Data;Winapi CsvMemTableTests.dpr
echo BUILD_EXITCODE=%errorlevel%
