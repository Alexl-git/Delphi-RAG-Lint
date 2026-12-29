unit DLT.T4cs1.BatteryTierGuard;

/// <summary>The battery runs in two tiers (tests\battery-tiers.tsv) and nothing is lost in the split. T1: everything the battery runs (each run_*.ps1 under tests\ and the tester) has exactly one manifest row with a tier release|weekly and a reason, no row names a runner that no longer exists, neither tier is empty (weekly may be, while the tester is the only runner). T2: planted defects (an unlisted runner, a duplicate row, a bad tier, a stale row, an all-release manifest) are each reported. T3, on a scratch tree with the tester and one weekly script: `DLBattery.exe --list --tier release|weekly|all` are disjoint and sum to all, the release list is the manifest's release rows, the default tier is release, the header names the tier and the skipped count. T4: --include without --tier still selects a weekly runner, with --tier release it does not.</summary>
/// <remarks>From run_battery_tier_guard.ps1 (1.68 BATTSPLIT). The rules are TDLBTiers.Parse and .Problems (DLB.Tiers), which write the file too; T3 and T4 start DLBattery.exe with --list. Read-only on the tree. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The two tiers of the battery.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatteryTierGuardTest = class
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
    procedure T1BatteryTierCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLB.Discover,  // dl:ok uses-global-census@f8e2 -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.Tiers,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.T4cs1.Common;

const
  IDS: array[0..19] of string = (
    'T1 manifest exists',
    'T1 every runner in exactly one tier',
    'T1 weekly tier not empty',
    'T1 release tier not empty',
    'T2 an unlisted new runner is reported',
    'T2 a runner listed twice is reported',
    'T2 a tier other than release|weekly is reported',
    'T2 a stale row is reported',
    'T2 an empty weekly tier is reported',
    'T3 --list --tier release|weekly|all exit 0',
    'T3 release and weekly lists are disjoint',
    'T3 release + weekly = all',
    'T3 every runner --tier release lists is a release row',
    'T3 the default tier is release',
    'T3 the header prints the tier and the count it skipped',
    'T4 --include without --tier selects a weekly runner',
    'T4 --include with --tier release leaves it out (refuses an empty selection, exit 2)',
    'T1 the guard sees a planted unlisted runner on the real tree',
    'T3 --tier weekly lists at least one runner',
    'T3 --tier release lists at least one runner');
  PLANTED = 'tests/autotest/run_planted_new_runner_xyz.ps1';
  WEEKLY_SCRIPT = 'tests/autotest/run_planted_weekly.ps1';
  REFUSED_EXIT = 2;

/// <summary>True when pArr holds pItem (ordinal, case-insensitive).</summary>
function Has(const pArr: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pArr do
    if SameText(S, pItem) then
      Exit(True);
end;

/// <summary>Number of problem strings that start with, or equal, pPrefix.</summary>
function CountStarting(const pProblems: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= 0;
  for var P: string in pProblems do
    if P.StartsWith(pPrefix) then
      Inc(Result);
end;

/// <summary>The lines of pText that are a listed runner (tests/... .ps1 or .exe).</summary>
function Listed(const pText: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pText.Split([#10]) do
    if TT4cs1.Rx(Trim(L), '^tests/\S+\.(ps1|exe)$') then
      Result:= Result + [Trim(L)];
end;

/// <summary>Lines of pText matching pPattern.</summary>
function CountMatching(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if TT4cs1.Rx(L, pPattern) then
      Inc(Result);
end;

/// <summary>A tree with the tester and one weekly script, and the manifest text of both. The real tree has no script left (2.11).</summary>
function TwoTierTree(const pFx: TC4Fx; const pManifest: string): string;
begin
  Result:= pFx.P('tree');
  TDirectory.CreateDirectory(TPath.Combine(Result, 'tests\autotest'));
  TDirectory.CreateDirectory(TPath.Combine(Result, 'tests\dltester\areas'));
  TFile.WriteAllText(TPath.Combine(Result, 'tests\dltester\' + DLB_DEFAULT_TESTER + '.dpr'), 'program ' + DLB_DEFAULT_TESTER + ';');
  TFile.WriteAllText(TPath.Combine(Result, WEEKLY_SCRIPT.Replace('/', '\')), '# planted');
  TFile.WriteAllText(TPath.Combine(Result, 'tests\battery-tiers.tsv'), pManifest);
end;

/// <summary>One run of DLBattery.exe on the tree pTree.</summary>
function List(const pTree: string; const pArgs: TArray<string>): TDLProcResult;
begin
  Result:= RunDLBattery(pArgs + ['--repo', pTree], '', CHILD_TIMEOUT_MS);
end;

procedure TDLT4cs1BatteryTierGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1tierguard');
  try
    var Man: string:= TDLPaths.Repo('tests\battery-tiers.tsv');
    FRec.Add(IDS[0], TFile.Exists(Man), Man);
    var Rows: TArray<TDLBTierRow>:= TDLBTiers.Parse(TFile.ReadAllText(Man));
    var Runners: TArray<string>:= TDLBDiscover.BatteryItems(TDLPaths.RepoRoot, DLB_DEFAULT_TESTER);
    var P: TArray<string>:= TDLBTiers.Problems(Runners, Rows);
    FRec.Add(IDS[1], Length(P) = 0, IntToStr(Length(Runners)) + ' runners, ' + IntToStr(Length(Rows)) + ' rows; ' + (if Length(P) > 0 then P[0] else ''));
    var Rel0: TArray<TDLBTierRow>:= [];
    var Wk: TArray<TDLBTierRow>:= [];
    for var R: TDLBTierRow in Rows do
      if R.Tier = 'release' then
        Rel0:= Rel0 + [R]
      else if R.Tier = 'weekly' then
        Wk:= Wk + [R];
    FRec.Add(IDS[2], (Length(Wk) > 0) or (Length(Runners) = 1), IntToStr(Length(Wk)));
    FRec.Add(IDS[3], Length(Rel0) > 0, IntToStr(Length(Rel0)));
    // T2 -- planted defects
    var Two: TArray<TDLBTierRow>:= TDLBTiers.Parse(TFile.ReadAllText(Man).TrimRight + #13#10 + WEEKLY_SCRIPT + #9'weekly'#9'planted'#9'-1');
    var TwoRunners: TArray<string>:= Runners + [WEEKLY_SCRIPT];
    P:= TDLBTiers.Problems(Runners + [PLANTED], Rows);
    FRec.Add(IDS[4], CountStarting(P, 'unlisted runner (no tier): ' + PLANTED) = 1);
    FRec.Add(IDS[17], (Length(Rows) > 0) and (Length(Runners) > 0) and (Length(TDLBTiers.Problems(Runners, Rows)) = 0));
    P:= TDLBTiers.Problems(Runners, Rows + [Rows[0]]);
    FRec.Add(IDS[5], CountStarting(P, 'listed twice') = 1);
    var Bad: TArray<TDLBTierRow>:= Copy(Rows);
    Bad[0].Tier:= 'nightly';
    Bad[0].Reason:= 'x';
    P:= TDLBTiers.Problems(Runners, Bad);
    FRec.Add(IDS[6], CountStarting(P, 'bad tier ''nightly''') = 1);
    var Stale: TDLBTierRow;
    Stale.Runner:= 'tests/autotest/run_gone_xyz.ps1';
    Stale.Tier:= 'release';
    Stale.Reason:= 'x';
    P:= TDLBTiers.Problems(Runners, Rows + [Stale]);
    FRec.Add(IDS[7], CountStarting(P, 'stale row') = 1);
    var AllRel: TArray<TDLBTierRow>:= Copy(Two);
    for var I: Integer:= 0 to High(AllRel) do
      AllRel[I].Tier:= 'release';
    P:= TDLBTiers.Problems(TwoRunners, AllRel);
    FRec.Add(IDS[8], (CountStarting(P, 'weekly tier is empty') = 1) and (Length(TDLBTiers.Problems(TwoRunners, Two)) = 0));
    // T3 -- the driver
    var Tree: string:= TwoTierTree(Fx, TFile.ReadAllText(Man).TrimRight + #13#10 + WEEKLY_SCRIPT + #9'weekly'#9'planted'#9'-1'#13#10);
    var LRel: TDLProcResult:= List(Tree, ['--list', '--tier', 'release']);
    var LWk: TDLProcResult:= List(Tree, ['--list', '--tier', 'weekly']);
    var LAll: TDLProcResult:= List(Tree, ['--list', '--tier', 'all']);
    var LDef: TDLProcResult:= List(Tree, ['--list']);
    var KRel: TArray<string>:= Listed(LRel.Both);
    var KWk: TArray<string>:= Listed(LWk.Both);
    var KAll: TArray<string>:= Listed(LAll.Both);
    var KDef: TArray<string>:= Listed(LDef.Both);
    FRec.Add(IDS[9], (LRel.ExitCode = 0) and (LWk.ExitCode = 0) and (LAll.ExitCode = 0), 'rel=' + IntToStr(LRel.ExitCode) + ' wk=' + IntToStr(LWk.ExitCode) + ' all=' + IntToStr(LAll.ExitCode));
    FRec.Add(IDS[18], Length(KWk) > 0);
    FRec.Add(IDS[19], Length(KRel) > 0);
    var Overlap: Integer:= 0;
    for var S: string in KRel do
      if Has(KWk, S) then
        Inc(Overlap);
    FRec.Add(IDS[10], Overlap = 0, IntToStr(Overlap) + ' overlap');
    FRec.Add(IDS[11], Length(KRel) + Length(KWk) = Length(KAll), IntToStr(Length(KRel)) + ' + ' + IntToStr(Length(KWk)) + ' = ' + IntToStr(Length(KAll)));
    var NotRel: Integer:= 0;
    for var S: string in KRel do
    begin
      var IsRel: Boolean:= False;
      for var R: TDLBTierRow in Rel0 do
        if SameText(R.Runner, S) then
          IsRel:= True;
      if not IsRel then
        Inc(NotRel);
    end;
    FRec.Add(IDS[12], NotRel = 0, IntToStr(NotRel) + ' not release rows');
    FRec.Add(IDS[13], string.Join('|', KDef) = string.Join('|', KRel), 'default=' + IntToStr(Length(KDef)) + ' release=' + IntToStr(Length(KRel)));
    FRec.Add(IDS[14], CountMatching(LRel.Both, '--tier release : runners skipped by tier = ' + IntToStr(Length(KWk)) + ' ') = 1);
    // T4 -- --include names a weekly runner
    var W1: string:= '';
    for var R: TDLBTierRow in Two do
      if (R.Tier = 'weekly') and Has(KAll, R.Runner) then
      begin
        W1:= R.Runner;
        Break;
      end;
    var Inc1: TDLProcResult:= List(Tree, ['--list', '--include', W1]);
    var Inc2: TDLProcResult:= List(Tree, ['--list', '--include', W1, '--tier', 'release']);
    FRec.Add(IDS[15], (W1 <> '') and Has(Listed(Inc1.Both), W1), 'code=' + IntToStr(Inc1.ExitCode) + ' ' + W1);
    FRec.Add(IDS[16], (W1 <> '') and (Inc2.ExitCode = REFUSED_EXIT) and not Has(Listed(Inc2.Both), W1), 'code=' + IntToStr(Inc2.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1BatteryTierGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatteryTierGuardTest.T1BatteryTierCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1BatteryTierCheck', [IDS[0], IDS[1], IDS[2], IDS[3], IDS[4], IDS[17], IDS[5], IDS[6], IDS[7], IDS[8], IDS[9], IDS[18], IDS[19], IDS[10], IDS[11], IDS[12], IDS[13], IDS[14], IDS[15], IDS[16]]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryTierGuardTest);

end.
