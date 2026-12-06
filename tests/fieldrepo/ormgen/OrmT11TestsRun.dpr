program OrmT11TestsRun;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane ORM167 (ORM redo T11 rest) -- DUnitX console runner for the object test units that
  `repo gen-orm-tests` writes for the fixture tables of tests\autotest\run_v167_ORM167_T11.ps1 (BINALL, EN, DT, NOCOL, NUL),
  compiled with the stub units of this folder and the units `repo gen-orm` writes. Prints the DUnitX console log, then
  "<n> passed, <m> failed"; exit code 1 when a test fails, 2 when the run itself raises. }

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  Test.BinRoundTrip.BINALL,
  Test.BinRoundTrip.EN,
  Test.BinRoundTrip.DT,
  Test.BinRoundTrip.NOCOL,
  Test.BinRoundTrip.NUL;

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
