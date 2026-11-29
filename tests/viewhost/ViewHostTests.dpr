program ViewHostTests;

{ DUnitX console runner for G-78 (plan S2): DRagLint.Core.ViewHost (the plugin <-> drag-lint-view.exe
  contract) and the panel form of DragLint.Plugin.ReportText.BuildAskCmdLine. Built and run by
  tests\autotest\run_v159_view_host.ps1. }

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils
  , DUnitX.TestFramework
  , DUnitX.Loggers.Console
  , DRagLint.Charts.DocInsight in '..\..\src\charts\DRagLint.Charts.DocInsight.pas'
  , DragLint.Plugin.ReportText in '..\..\src\delphi-plugin\DragLint.Plugin.ReportText.pas'
  , DRagLint.Core.ViewHost in '..\..\src\core\DRagLint.Core.ViewHost.pas'
  , ViewHostTests.Cases in 'ViewHostTests.Cases.pas'
  ;

const
  EXIT_FAILED = 1;
  EXIT_CRASHED = 2;

var
  Runner : ITestRunner;
  Results: IRunResults;
begin
  try
    Runner:= TDUnitX.CreateRunner;
    Runner.UseRTTI:= True;
    Runner.FailsOnNoAsserts:= True;
    Runner.AddLogger(TDUnitXConsoleLogger.Create(True));
    Results:= Runner.Execute;
    Writeln(Format('%d passed, %d failed', [Results.PassCount, Results.FailureCount + Results.ErrorCount]));
    if not Results.AllPassed then System.ExitCode:= EXIT_FAILED;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode:= EXIT_CRASHED;
    end;
  end;
end.
