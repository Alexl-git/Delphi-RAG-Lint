program GenRoundTrip;

{ v164 ENUMGEN: the generated unit + its generated DUnitX tests, run with the console logger. Compiled by
  run_v164_enumgen.ps1 from the folder the harness wrote GenEnums.pas / GenEnumsTests.pas into. Exit 0 = all pass. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils
  , DUnitX.Loggers.Console
  , DUnitX.TestFramework
  , GenEnums
  , GenEnumsTests
  ;

var
  LRunner: ITestRunner;
  LResults: IRunResults;
begin
  try
    TDUnitX.CheckCommandLine;
    LRunner:= TDUnitX.CreateRunner;
    LRunner.UseRTTI:= True;
    LRunner.AddLogger(TDUnitXConsoleLogger.Create(True));
    LResults:= LRunner.Execute;
    if not LResults.AllPassed then ExitCode:= 1;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode:= 2;
    end;
  end;
end.
