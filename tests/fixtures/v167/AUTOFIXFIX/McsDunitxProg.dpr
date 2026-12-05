program McsDunitxProg;

{ v167 AUTOFIX-FIX harness: runs the DUnitX fixture of
  tests\autofix\declines\method-could-be-static\dunitxattr.pas and prints how many
  tests DUnitX found and passed. Expected output: tests=4 passed=4. }

{$APPTYPE CONSOLE}

uses
  DUnitX.TestFramework,
  dunitxattr;

var
  Runner : ITestRunner;
  Results: IRunResults;

begin
  Runner := TDUnitX.CreateRunner;
  Runner.FailsOnNoAsserts := False;
  Results := Runner.Execute;
  Writeln('tests=', Results.TestCount, ' passed=', Results.PassCount);
end.
