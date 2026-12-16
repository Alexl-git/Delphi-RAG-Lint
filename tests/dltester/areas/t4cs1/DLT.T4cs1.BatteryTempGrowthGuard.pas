unit DLT.T4cs1.BatteryTempGrowthGuard;

/// <summary>Twin of run_battery_temp_growth_guard.ps1 (v1511 HYG H01): the battery's temp-growth net. Snapshot the watched work dirs (drag-lint-*, draglint_*, ... under C:\TEMP and the child's TEMP), compare with no new dir: no growth (negative control); plant a drag-lint-* dir in the child's TEMP and compare: exit 1 and the planted dir is named (positive control); the same for a dl-* dir (1.69 INBOX3, P2).</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1 (ids = the runner's Check names). The runner's self-test is replaced by driving the script's own -Snapshot / -Compare modes in pwsh children whose TEMP and TMP point into the scratch folder (the twin plants there, never in a shared TEMP); C:\TEMP is watched too, so another session adding a drag-lint-* dir there during the run can make the negative control red, exactly as in the runner. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_battery_temp_growth_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatteryTempGrowthGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1TempGrowthCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4cs1.Common;

const
  ID_N1 = 'N1 negative control: nothing planted -> no growth (other sessions may add dirs; re-run if this names a foreign dir)';
  ID_P1 = 'P1 positive control: a planted drag-lint-* dir IS reported as growth';
  ID_P2 = 'P2 positive control: a planted dl-* dir IS reported as growth';
  ID_P3 = 'P3 positive control: draglint_checkunit_* (not the one fixed folder) IS reported as growth';

/// <summary>Runs the guard script with one mode in a child whose TEMP / TMP is pTemp.</summary>
function Guard(pFx: TC4Fx; const pTemp: string; const pMode: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['-File', TDLPaths.Repo('tests\autotest\run_battery_temp_growth_guard.ps1')];
  for var S: string in pMode do
    A:= A + [S];
  var OldTemp: string:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok the twin points the CHILD's TEMP at its scratch folder and restores the parent's value afterwards
  var OldTmp: string:= GetEnvironmentVariable('TMP');  // dl-hyg:ok restored after the child run, see OldTemp
  SetEnvironmentVariable('TEMP', PChar(pTemp));
  SetEnvironmentVariable('TMP', PChar(pTemp));
  try
    Result:= TT4cs1.Pwsh(pFx, A);
  finally
    SetEnvironmentVariable('TEMP', PChar(OldTemp));
    SetEnvironmentVariable('TMP', PChar(OldTmp));
  end;
end;

procedure TDLT4cs1BatteryTempGrowthGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1tempgrowth');
  try
    var Tmp: string:= Fx.P('childtmp');
    TDirectory.CreateDirectory(Tmp);
    var Snap: string:= Fx.P('snap.txt');
    var S: TDLProcResult:= Guard(Fx, Tmp, ['-Snapshot', Snap]);
    var N: TDLProcResult:= Guard(Fx, Tmp, ['-Compare', Snap]);
    FRec.Add(ID_N1, (S.ExitCode = 0) and (N.ExitCode = 0), 'snapshot exit ' + IntToStr(S.ExitCode) + ', compare exit ' + IntToStr(N.ExitCode) + ': ' + Trim(N.Both));
    TDirectory.CreateDirectory(Tmp + '\drag-lint-growthprobe-t4cs1');
    var P: TDLProcResult:= Guard(Fx, Tmp, ['-Compare', Snap]);
    FRec.Add(ID_P1, (P.ExitCode = 1) and P.Both.ToLower.Contains('drag-lint-growthprobe-t4cs1'), 'exit ' + IntToStr(P.ExitCode) + ': ' + Trim(P.Both));
    TDirectory.CreateDirectory(Tmp + '\dl-growthprobe-t4cs1');
    var P2: TDLProcResult:= Guard(Fx, Tmp, ['-Compare', Snap]);
    FRec.Add(ID_P2, (P2.ExitCode = 1) and P2.Both.ToLower.Contains('dl-growthprobe-t4cs1'), 'exit ' + IntToStr(P2.ExitCode) + ': ' + Trim(P2.Both));
    TDirectory.CreateDirectory(Tmp + '\draglint_checkunit'); // the engine's one fixed folder: never growth
    TDirectory.CreateDirectory(Tmp + '\draglint_checkunit_probe-t4cs1');
    var P3: TDLProcResult:= Guard(Fx, Tmp, ['-Compare', Snap]);
    FRec.Add(ID_P3, (P3.ExitCode = 1) and P3.Both.ToLower.Contains('draglint_checkunit_probe-t4cs1') and P3.Both.Contains('3 new work dir(s)'), 'exit ' + IntToStr(P3.ExitCode) + ': ' + Trim(P3.Both));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1BatteryTempGrowthGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatteryTempGrowthGuardTest.T1TempGrowthCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TempGrowthCheck', [ID_N1, ID_P1, ID_P2, ID_P3]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryTempGrowthGuardTest);

end.
