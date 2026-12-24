program DLBattery;

{ DLBattery.exe -- THE battery driver in Delphi (port of tests\run_battery.ps1; lane DTEST-ORCH, 1.68).
  Usage: DLBattery.exe [--repo <dir>] [--include a,b] [--exclude c] [--timeout-sec 600] [--jobs 1] [--list]
                       [--heartbeat-min 10] [--log-dir <dir>] [--skip-prepare] [--old-exe <path>]
                       [--dltester runner|native] [--shard-jobs 4] [--shard-timeout-min 30] [--tester DLTester1]
                       [--categories a,b] [--own-station a,b|all] [--pwsh <path>] [--allow-missing-prereqs] [--strict-inputs]
         DLBattery.exe --harvest-labels [--repo <dir>] [--log-dir <dir>]... [--out <dir>]
         DLBattery.exe --match-parity <area> [--repo <dir>] [--labels <dir>] [--out <dir>]
  Exit: 0 green, 1 a FAIL / TIMEOUT / TEMP growth, 2 nothing selected / bad arguments / refused,
        3 --harvest-labels without usable seed logs (no --log-dir, a missing folder, or no *.ps1.log in them; nothing written).
  Design: lane folder DESIGN.txt; build: build_dlbattery.bat. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  DLB.Glob in 'DLB.Glob.pas',
  DLB.Spawn in 'DLB.Spawn.pas',
  DLB.Inputs in 'DLB.Inputs.pas',
  DLB.Discover in 'DLB.Discover.pas',
  DLB.Tree in 'DLB.Tree.pas',
  DLB.Report in 'DLB.Report.pas',
  DLB.Battery in 'DLB.Battery.pas',
  DLT.Temp in '..\common\DLT.Temp.pas',
  DLT.TempGrowth in '..\common\DLT.TempGrowth.pas',
  DLT.Results in '..\common\DLT.Results.pas',
  DLT.Parity.Core in '..\areas\parity\DLT.Parity.Core.pas',
  DLB.Parity in 'DLB.Parity.pas';

const
  EXIT_USAGE = 2;

var
  Opt: TDLBOptions;
  Args: TArray<string>;
begin
  try
    for var I: Integer:= 1 to ParamCount do Args:= Args + [ParamStr(I)];
    if TDLBParityCli.Wants(Args) then
    begin
      System.ExitCode:= TDLBParityCli.Main(Args);
      Exit;
    end;
    var Err: string:= TDLBOptions.Parse(Args, Opt);
    if Err <> '' then
    begin
      Writeln('DLBattery: ', Err);
      Writeln('usage: DLBattery.exe [--repo <dir>] [--include a,b] [--exclude c] [--timeout-sec N] [--jobs N] [--list]');
      Writeln('       [--heartbeat-min M] [--log-dir <dir>] [--skip-prepare] [--old-exe <path>] [--dltester runner|native]');
      Writeln('       [--shard-jobs N] [--shard-timeout-min M] [--tester DLTester1] [--categories a,b] [--own-station a,b|all] [--pwsh <path>] [--allow-missing-prereqs] [--strict-inputs]');
      System.ExitCode:= EXIT_USAGE;
      Exit;
    end;
    var B: TDLBattery:= TDLBattery.Create(Opt);
    try
      System.ExitCode:= B.Run;
    finally
      B.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('DLBattery: FATAL ', E.ClassName, ': ', E.Message);
      System.ExitCode:= EXIT_USAGE;
    end;
  end;
end.