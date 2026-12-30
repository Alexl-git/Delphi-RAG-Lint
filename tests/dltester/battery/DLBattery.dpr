program DLBattery;

{ DLBattery.exe -- the driver of the tests: runs the battery, runs DLTester alone, builds DLTester, prepares a fresh checkout and
  writes the tier list. `DLBattery.exe --help` lists every verb and option (DLB.Cli).
  Build it with build_dlbattery.bat: that needs dcc64 only and no other built file, so it is the first step in a fresh clone. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  DLB.Glob in 'DLB.Glob.pas',
  DLB.Spawn in 'DLB.Spawn.pas',
  DLB.Stop in 'DLB.Stop.pas',
  DLB.Load in 'DLB.Load.pas',
  DLB.Inputs in 'DLB.Inputs.pas',
  DLB.Discover in 'DLB.Discover.pas',
  DLB.Tree in 'DLB.Tree.pas',
  DLB.Report in 'DLB.Report.pas',
  DLB.Tiers in 'DLB.Tiers.pas',
  DLB.TestXml in 'DLB.TestXml.pas',
  DLB.Reds in 'DLB.Reds.pas',
  DLB.Checks in 'DLB.Checks.pas',
  DLB.ELog in 'DLB.ELog.pas',
  DLB.Engine in 'DLB.Engine.pas',
  DLB.SelfCheck in 'DLB.SelfCheck.pas',
  DLB.Build in 'DLB.Build.pas',
  DLB.Programs in 'DLB.Programs.pas',
  DLB.Prepare in 'DLB.Prepare.pas',
  DLB.Plan in 'DLB.Plan.pas',
  DLB.Tester in 'DLB.Tester.pas',
  DLB.Battery in 'DLB.Battery.pas',
  DLB.Cli in 'DLB.Cli.pas',
  DLT.Temp in '..\common\DLT.Temp.pas',
  DLT.TempGrowth in '..\common\DLT.TempGrowth.pas',
  DLT.Results in '..\common\DLT.Results.pas',
  DLT.Progress in '..\common\DLT.Progress.pas',
  DLT.Parity.Core in '..\areas\parity\DLT.Parity.Core.pas',
  DLB.Parity in 'DLB.Parity.pas',
  DLT.UnitLists in '..\common\DLT.UnitLists.pas',
  DLT.JobAtoms in '..\common\DLT.JobAtoms.pas',
  DLT.Workers in '..\common\DLT.Workers.pas',
  DLT.Compiler in '..\common\DLT.Compiler.pas',
  DLT.Paths in '..\common\DLT.Paths.pas';

const
  EXIT_FATAL = 2;

var
  Args: TArray<string>;
begin
  try
    for var I: Integer:= 1 to ParamCount do Args:= Args + [ParamStr(I)];
    System.ExitCode:= TDLBCli.Main(Args);
  except
    on E: Exception do
    begin
      Writeln('DLBattery: FATAL ', E.ClassName, ': ', E.Message);
      System.ExitCode:= EXIT_FATAL;
    end;
  end;
end.
