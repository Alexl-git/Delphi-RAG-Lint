program ChartHostTests;

{ DUnitX console runner for DragLint.Plugin.ChartHost (1.60 CHARTFRAME): the pure cases, and the driver cases that
  run TChartHostPanel against StubViewHost.exe, which must sit beside this exe. Build and run through
  the DLTester twin DLT.T5cs4.V160Chartframe (tests\dltester\areas\t5cs4). }

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils
  , Vcl.Forms
  , DUnitX.TestFramework
  , DUnitX.Loggers.Console
  , DRagLint.Core.JobObject in '..\..\src\core\DRagLint.Core.JobObject.pas'
  , DragLint.Plugin.ChartHost in '..\..\src\delphi-plugin\DragLint.Plugin.ChartHost.pas'
  , DragLint.Plugin.ChartView in '..\..\src\delphi-plugin\DragLint.Plugin.ChartView.pas'
  , DragLint.Plugin.ThemeHook in '..\..\src\delphi-plugin\DragLint.Plugin.ThemeHook.pas'
  , ChartHostTests.Cases in 'ChartHostTests.Cases.pas'
  , ChartHostTests.Driver in 'ChartHostTests.Driver.pas'
  ;

const
  EXIT_FAILED = 1;
  EXIT_CRASHED = 2;

var
  Runner : ITestRunner;
  Results: IRunResults;
begin
  try
    Application.Initialize;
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
