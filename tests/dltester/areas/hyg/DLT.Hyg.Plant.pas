unit DLT.Hyg.Plant;

/// <summary>Switchable plants the DTEST-HYG guards use as positive controls: a test that
/// leaks a file OUTSIDE the run root (the temp-growth guard must go RED) and slow tests
/// that keep a run alive long enough for `--status` and `stop` to be asked.</summary>
/// <remarks>Inert unless switched on: DLTESTER_PLANT_LEAK=1 plants the leak;
/// DLTESTER_HYG_SLOW_MS=&lt;n&gt; makes each Slow test sleep n ms; DLTESTER_PLANT_WORK=1 gives Slow1 and Slow2 a work folder
/// (plant-red-*, plant-green-*), which DLTESTER_PLANT_HOLD=1 makes the current folder in Slow2, so its delete fails. Category hygplant (never
/// part of the hyg shard, so a normal run neither sleeps nor leaks).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Guard plants.</summary>
  [TestFixture]
  [Category('hygplant')]
  THygPlantTests = class
  public
    /// <summary>With DLTESTER_PLANT_LEAK=1: writes dltester-plant-leak-&lt;pid&gt;.txt straight
    /// into the ORIGINAL TEMP (skipping DLT.Temp), the leak the temp-growth guard must catch.</summary>
    [Test] procedure PlantedLeak;
    /// <summary>With DLTESTER_PLANT_CWD_LEAK=1: writes dltester-plant-cwd-leak.txt into the CURRENT directory, the stray the
    /// DLT.Hyg.CwdStray guard must catch.</summary>
    [Test] procedure PlantedCwdLeak;
    /// <summary>Sleeps DLTESTER_HYG_SLOW_MS ms (0 when unset). With DLTESTER_PLANT_RED=1 it fails: 388 expected, 368 came.</summary>
    [Test] procedure Slow1;
    /// <summary>Sleeps DLTESTER_HYG_SLOW_MS ms (0 when unset).</summary>
    [Test] procedure Slow2;
    /// <summary>Sleeps DLTESTER_HYG_SLOW_MS ms (0 when unset).</summary>
    [Test] procedure Slow3;
    /// <summary>Sleeps DLTESTER_HYG_SLOW_MS ms (0 when unset).</summary>
    [Test] procedure Slow4;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Temp,
  DLT.WorkDir;

{ A work folder with a file in it; '' when that plant is off. }
function PlantedWork(const pTag: string): string;
begin
  Result:= '';
  if GetEnvironmentVariable('DLTESTER_PLANT_WORK') <> '1' then Exit;
  Result:= TDLWorkDir.New(pTag);
  TFile.WriteAllText(TPath.Combine(Result, 'evidence.txt'), pTag);
end;

procedure SleepIfAsked;
begin
  var Ms: Integer:= StrToIntDef(GetEnvironmentVariable('DLTESTER_HYG_SLOW_MS'), 0);
  if Ms > 0 then Sleep(Ms);
  Assert.Pass;
end;

procedure THygPlantTests.PlantedLeak;
begin
  if GetEnvironmentVariable('DLTESTER_PLANT_LEAK') <> '1' then Assert.Pass('SKIP: plant off');
  var Leak: string:= TPath.Combine(TDLTemp.OriginalTemp, Format('dltester-plant-leak-%d.txt', [GetCurrentProcessId]));
  TFile.WriteAllText(Leak, 'planted by DLT.Hyg.Plant (DLTESTER_PLANT_LEAK=1); the temp-growth guard must report it');
  Assert.Pass;
end;

procedure THygPlantTests.PlantedCwdLeak;
begin
  if GetEnvironmentVariable('DLTESTER_PLANT_CWD_LEAK') <> '1' then Assert.Pass('SKIP: plant off');
  TFile.WriteAllText('dltester-plant-cwd-leak.txt', 'planted by DLT.Hyg.Plant (DLTESTER_PLANT_CWD_LEAK=1)');
  Assert.Pass;
end;

procedure THygPlantTests.Slow1;
begin
  var Work: string:= PlantedWork('plant-red');
  try
    if GetEnvironmentVariable('DLTESTER_PLANT_RED') = '1' then Assert.AreEqual(388, 368, 'planted');
    SleepIfAsked;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure THygPlantTests.Slow2;
begin
  var Work: string:= PlantedWork('plant-green');
  if (Work <> '') and (GetEnvironmentVariable('DLTESTER_PLANT_HOLD') = '1') then Assert.IsTrue(SetCurrentDir(Work), 'premise: the current folder');
  try
    SleepIfAsked;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure THygPlantTests.Slow3;
begin
  SleepIfAsked;
end;

procedure THygPlantTests.Slow4;
begin
  SleepIfAsked;
end;

initialization
  TDUnitX.RegisterTestFixture(THygPlantTests);

end.
