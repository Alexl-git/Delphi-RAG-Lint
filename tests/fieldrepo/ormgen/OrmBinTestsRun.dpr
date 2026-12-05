program OrmBinTestsRun;

{$APPTYPE CONSOLE}

{ drag-lint 1.66 lane ORMT2-C (ORM redo T11) -- DUnitX console runner for the round-trip test units that
  `repo gen-orm-tests` writes for the fixture tables of tests\autotest\run_v166_ORMT2_C.ps1 (BINALL, EN, DT, NOCOL),
  compiled with the stub units of this folder and the units `repo gen-orm` writes. Prints the DUnitX console log, then
  "<n> passed, <m> failed"; exit code 1 when a test fails, 2 when the run itself raises. }

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  Test.BinRoundTrip.BINALL,
  Test.BinRoundTrip.EN,
  Test.BinRoundTrip.DT,
  Test.BinRoundTrip.NOCOL;

const
  EXIT_FAILED = 1;
  EXIT_CRASHED = 2;

var
  Runner: ITestRunner;
  Results: IRunResults;
begin
  try
    Runner:= TDUnitX.CreateRunner;
    Runner.UseRTTI:= True;
    Runner.FailsOnNoAsserts:= True;
    Runner.AddLogger(TDUnitXConsoleLogger.Create(False));
    Results:= Runner.Execute;
    Writeln(Format('%d passed, %d failed', [Results.PassCount, Results.FailureCount + Results.ErrorCount]));
    if not Results.AllPassed then
      System.ExitCode:= EXIT_FAILED;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode:= EXIT_CRASHED;
    end;
  end;
end.
