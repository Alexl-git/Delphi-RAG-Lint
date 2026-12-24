program DLBatteryTests;

{ DUnitX tests of DLBattery.exe (tests\dltester\battery): units + the PARITY test against
  tests\run_battery.ps1. Build: build_dlbattery.bat. Run:
  Win64\Debug\DLBatteryTests.exe --exitbehavior:Continue [--xml:<file>] [--include:battery] }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  DUnitX.Loggers.Xml.NUnit,
  DLB.Glob in '..\DLB.Glob.pas',
  DLB.Spawn in '..\DLB.Spawn.pas',
  DLB.Inputs in '..\DLB.Inputs.pas',
  DLB.Tree in '..\DLB.Tree.pas',
  DLB.Tests.Units in 'DLB.Tests.Units.pas',
  DLB.Tests.Inputs in 'DLB.Tests.Inputs.pas',
  DLB.Tests.Parity in 'DLB.Tests.Parity.pas',
  DLT.Parity.Core in '..\..\areas\parity\DLT.Parity.Core.pas',
  DLB.Parity in '..\DLB.Parity.pas',
  DLB.Tests.Harvest in 'DLB.Tests.Harvest.pas';

var
  Runner : ITestRunner;
  Results: IRunResults;
begin
  try
    TDUnitX.CheckCommandLine;
    Runner:= TDUnitX.CreateRunner;
    Runner.UseRTTI:= True;
    Runner.FailsOnNoAsserts:= False;
    Runner.AddLogger(TDUnitXConsoleLogger.Create(True));
    if TDUnitX.Options.XMLOutputFile <> '' then
      Runner.AddLogger(TDUnitXXMLNUnitFileLogger.Create(TDUnitX.Options.XMLOutputFile));
    Results:= Runner.Execute;
    if not Results.AllPassed then System.ExitCode:= EXIT_ERRORS;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode:= EXIT_ERRORS;
    end;
  end;
end.
