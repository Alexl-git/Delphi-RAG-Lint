unit DLT.T4cs5.V151FrameGuard;

/// <summary>Twin of run_v151_frame_guard.ps1 (wave v151 lane FRAME): pins the rule-catalog counts of `rules --json` (total / fixable / default-on from DLT.RuleCounts, 607 / 161 / 474 at 1.68.1, no duplicate rule id), that all 33 scaffold units of the v151 lanes exist and are listed in BOTH drag-lint.dpr and drag-lint.dproj, and the hooks in the sources: the provider rows at the end of BuiltinRegistry, the OFF list as one function, TV151Dispatch.CheckFile twice and CheckProject once in DRagLint.CLI.pas, each gated by `if TV151Dispatch.Wants(` or `if V151Wanted` within 16 lines above, and V151Wanted derived from the dispatch's own id list.</summary>
/// <remarks>11 runner checks -> 11 tests, 1:1. The expected counts are the runner's parameter defaults and move with it (a rule lane that adds rules re-pins both). Reads the sources of the repo tree the twin runs from (TDLPaths.RepoRoot), runs the engine once with that tree as working folder. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_frame_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5V151FrameGuardTest = class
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
    procedure T1V151FrameGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  System.Math,
  DLT.Process,
  DLT.Paths,
  DLT.RuleCounts,
  DLT.T4cs5.Common;

const
  EXPECT_TOTAL = RULES_EXPECT_TOTAL; // one place: common\DLT.RuleCounts.pas
  EXPECT_FIXABLE = RULES_EXPECT_FIXABLE;
  EXPECT_ON = RULES_EXPECT_ON;
  LANES: array[0..14] of string = ('APP', 'CMP', 'DFMA', 'DFMB', 'DS', 'EXC', 'MEM', 'OO', 'RTLCOLL', 'RTLSTR', 'STY', 'THRA', 'THRB', 'TXT', 'TYP');
  IDS: array[0..10] of string = ('rules total = ExpectTotal', 'rules fixable = ExpectFixable', 'rules default-on = ExpectOn', 'no duplicate rule id in the catalog',
    'all 33 scaffold units exist and are in dpr + dproj', 'BuiltinRegistry appends the provider rows', 'OFF list is one function over core + provider rows',
    'CLI calls TV151Dispatch.CheckFile twice (lint, lint-all loop)', 'CLI calls TV151Dispatch.CheckProject once (lint-all)',
    'every v151 call is gated by TV151Dispatch.Wants or V151Wanted', 'V151Wanted is derived from TV151Dispatch.RuleIds');

procedure TDLT4cs5V151FrameGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5frame');
  try
    var Repo: string:= TDLPaths.RepoRoot;
    // 1. counts
    var R: TDLProcResult:= S5Go(Fx, Repo, ['rules', '--json', '--rules-dir', 'rules']);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      var Total: Integer:= C4Int((if J is TJSONObject then TJSONObject(J).GetValue('summary') else nil), 'total');
      var Fixable: Integer:= 0;
      var On: Integer:= 0;
      var Seen: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
      try
        var Dups: Integer:= 0;
        for var E: TJSONObject in C4Objs(J, 'rules') do
        begin
          if C4IsTrue(E, 'fixable') then
            Inc(Fixable);
          if C4IsTrue(E, 'default_enabled') then
            Inc(On);
          var Id: string:= LowerCase(C4Str(E, 'id'));
          var N: Integer;
          if Seen.TryGetValue(Id, N) then
          begin
            if N = 1 then
              Inc(Dups);
            Seen[Id]:= N + 1;
          end
          else
            Seen.Add(Id, 1);
        end;
        FRec.Add(IDS[0], Total = EXPECT_TOTAL, 'got ' + IntToStr(Total));
        FRec.Add(IDS[1], Fixable = EXPECT_FIXABLE, 'got ' + IntToStr(Fixable));
        FRec.Add(IDS[2], On = EXPECT_ON, 'got ' + IntToStr(On));
        FRec.Add(IDS[3], Dups = 0, 'duplicated ids: ' + IntToStr(Dups));
      finally
        Seen.Free;
      end;
    finally
      J.Free;
    end;
    // 2. units in dpr and dproj
    var Units: TArray<string>:= ['lint\v151\DRagLint.V151.Api.pas', 'lint\v151\DRagLint.V151.Dispatch.pas', 'lint\fixers\DRagLint.Fix.V151.Legacy.pas'];
    for var L: string in LANES do
    begin
      Units:= Units + ['lint\v151\DRagLint.V151.' + L + '.pas'];
      if L <> 'RTLSTR' then
        Units:= Units + ['lint\v151\DRagLint.V151.' + L + '.Support.pas'];
      if L = 'TYP' then
        Units:= Units + ['lint\fixers\DRagLint.Fix.V151.' + L + '.pas'];
    end;
    var Dpr: string:= TFile.ReadAllText(TPath.Combine(Repo, 'src\cli\drag-lint.dpr'));
    var Dproj: string:= TFile.ReadAllText(TPath.Combine(Repo, 'src\cli\drag-lint.dproj'));
    var Missing: string:= '';
    for var U: string in Units do
    begin
      var Rel: string:= '..\' + U;
      if not TFile.Exists(TPath.Combine(Repo, 'src\' + U)) then
        Missing:= Missing + ', file:' + U;
      if not Dpr.Contains('''' + Rel + '''') then
        Missing:= Missing + ', dpr:' + U;
      if not Dproj.Contains('Include="' + Rel + '"') then
        Missing:= Missing + ', dproj:' + U;
    end;
    FRec.Add(IDS[4], (Missing = '') and (Length(Units) = 33), IntToStr(Length(Units)) + ' units' + Missing);  // dl:ok magic-literal@6c51, large-magic-number@6c51 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    // 3. hooks
    var Cat: string:= TFile.ReadAllText(TPath.Combine(Repo, 'src\lint\DRagLint.Lint.RuleCatalog.pas'));
    FRec.Add(IDS[5], Cat.Contains('L.AddRange(GProviderRows);'), '');
    FRec.Add(IDS[6], S5Cx(Cat, 'function BUILTIN_RULES_OFF_BY_DEFAULT: TArray<string>;') and Cat.Contains('BUILTIN_RULES_OFF_BY_DEFAULT_CORE + GProviderOff'), '');
    var Cli: string:= TFile.ReadAllText(TPath.Combine(Repo, 'src\cli\DRagLint.CLI.pas'));
    FRec.Add(IDS[7], TRegEx.Matches(Cli, 'TV151Dispatch\.CheckFile\(').Count = 2, '');
    FRec.Add(IDS[8], TRegEx.Matches(Cli, 'TV151Dispatch\.CheckProject\(').Count = 1, '');
    var CliLines: TArray<string>:= Cli.Split([#10]);
    var Ungated: string:= '';
    for var I: Integer:= 0 to High(CliLines) do
      if S5Cx(CliLines[I], 'TV151Dispatch\.Check(File|Project)\(') then
      begin
        var Above: string:= '';
        for var K: Integer:= Max(0, I - 16) to I - 1 do  // dl:ok magic-literal@12c3 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
          Above:= Above + CliLines[K] + #10;
        if not S5Cx(Above, '\bif\s+(TV151Dispatch\.Wants\(|V151Wanted\b)') then
          Ungated:= Ungated + IntToStr(I + 1) + ', ';
      end;
    var Derived: Boolean:= S5Cx(Cli, 'V151Ids:\s*TArray<string>:=\s*TV151Dispatch\.RuleIds;')
      and S5Cx(Cli, 'V151Wanted:\s*Boolean:=\s*\(Length\(V151Ids\) > 0\) and LintRuleWants\(Nr, V151Ids\);');
    FRec.Add(IDS[9], Ungated = '', 'ungated lines: ' + Ungated);
    FRec.Add(IDS[10], Derived, '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs5V151FrameGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5V151FrameGuardTest.T1V151FrameGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V151FrameGuardCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4cs5V151FrameGuardTest);

end.
