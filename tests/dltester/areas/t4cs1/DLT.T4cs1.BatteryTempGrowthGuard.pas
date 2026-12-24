unit DLT.T4cs1.BatteryTempGrowthGuard;

/// <summary>The battery's temp-growth net, DLT.TempGrowth. Nothing new is no growth (negative control); a planted drag-lint-* folder, a dl-* folder (1.69 INBOX3) and a draglint_checkunit_* folder are each reported by name, the bounded caches and the one fixed draglint_checkunit folder are not. D1 names every watched folder, D2 the roots.</summary>
/// <remarks>From run_battery_temp_growth_guard.ps1 (v1511 HYG H01). The net watches only a scratch folder here, so another session cannot turn a check red. No child process. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>What the temp-growth net sees.</summary>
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
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.TempGrowth;

const
  ID_N1 = 'N1 negative control: nothing planted -> no growth (other sessions may add dirs; re-run if this names a foreign dir)';
  ID_P1 = 'P1 positive control: a planted drag-lint-* dir IS reported as growth';
  ID_P2 = 'P2 positive control: a planted dl-* dir IS reported as growth';
  ID_P3 = 'P3 positive control: draglint_checkunit_* (not the one fixed folder) IS reported as growth';
  ID_D1 = 'D1 the watched folders are the planted work folders and none of the bounded ones';
  ID_D2 = 'D2 the net watches C:\TEMP and the process TEMP';
  /// <summary>Bounded caches and fixed folders: never growth.</summary>
  NOT_WATCHED: array[0..6] of string = ('drag-lint-hermetic', 'drag-lint-cache-x', 'draglint_firedacload', 'draglint_glyphdecode', 'draglint_checkunit',
    'draglint_fixture_dcu', 'other');
  /// <summary>Every work folder planted here, sorted.</summary>
  WATCHED = 'dl-growthprobe drag-lint-case drag-lint-growthprobe drag_lint_x draglint-x draglint_checkunit_probe reparse_guard_x';

/// <summary>The sorted folder names directly below pRoot out of a list of full paths (another session may change C:\TEMP between two listings).</summary>
function NamesBelow(const pRoot: string; const pPaths: TArray<string>): string;
begin
  var Names: TArray<string>:= nil;
  for var P: string in pPaths do
    if SameText(ExtractFileDir(P.Trim), pRoot) then
      Names:= Names + [ExtractFileName(P.Trim).ToLower];
  TArray.Sort<string>(Names);
  Result:= string.Join(' ', Names);
end;

procedure TDLT4cs1BatteryTempGrowthGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1tempgrowth');
  try
    var Tmp: string:= Fx.P('childtmp');
    TDirectory.CreateDirectory(Tmp);
    var Net: TDLTempGrowth:= TDLTempGrowth.Create([Tmp]);
    try
      var R: string:= TDLTempGrowth.Report(Net.NewDirs);
      FRec.Add(ID_N1, SameText(R, 'TEMP GROWTH GUARD: PASS (no new work dirs)'), R);
      TDirectory.CreateDirectory(Tmp + '\drag-lint-growthprobe');
      R:= TDLTempGrowth.Report(Net.NewDirs);
      FRec.Add(ID_P1, R.Contains('FAIL -- ') and R.Contains(Tmp + '\drag-lint-growthprobe'), R);
      TDirectory.CreateDirectory(Tmp + '\dl-growthprobe');
      R:= TDLTempGrowth.Report(Net.NewDirs);
      FRec.Add(ID_P2, R.Contains('FAIL -- ') and R.Contains(Tmp + '\dl-growthprobe'), R);
      for var N: string in NOT_WATCHED do
        TDirectory.CreateDirectory(Tmp + '\' + N);
      TDirectory.CreateDirectory(Tmp + '\draglint_checkunit_probe');
      var Names: TArray<string>:= NamesBelow(Tmp, Net.NewDirs).Split([' ']);
      FRec.Add(ID_P3, MatchStr('draglint_checkunit_probe', Names) and (IndexStr('draglint_checkunit', Names) < 0), string.Join(' ', Names));
    finally
      Net.Free;
    end;
    for var N: string in ['draglint-x', 'drag_lint_x', 'reparse_guard_x', 'Drag-Lint-Case'] do
      TDirectory.CreateDirectory(Tmp + '\' + N);
    var Native: string:= NamesBelow(Tmp, TDLTempGrowth.Watched([Tmp]));
    FRec.Add(ID_D1, Native.ToLower = WATCHED, 'watched: ' + Native);
    var Roots: TArray<string>:= TDLTempGrowth.DefaultRoots;
    FRec.Add(ID_D2, (Length(Roots) = 2) and SameText(Roots[0], 'C:\TEMP') and SameText(ExcludeTrailingPathDelimiter(Roots[1]),  // dl-hyg:ok compares the name of a watched root, writes nothing
      ExcludeTrailingPathDelimiter(TPath.GetTempPath)), string.Join(' ', Roots));  // dl-hyg:ok compares the watched roots, writes nothing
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
  TC4Registry.Add('T1TempGrowthCheck', [ID_N1, ID_P1, ID_P2, ID_P3, ID_D1, ID_D2]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryTempGrowthGuardTest);

end.
