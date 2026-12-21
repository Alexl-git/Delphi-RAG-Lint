unit DLT.T4cs1.BatteryTierGuard;

/// <summary>Twin of run_battery_tier_guard.ps1 (1.68 BATTSPLIT): the battery runs in two tiers (tests\battery-tiers.tsv) and nothing is lost in the split. T1: every run_*.ps1 under tests\ has exactly one manifest row with a tier release|weekly and a reason, no row names a runner that no longer exists, neither tier is empty. T2: planted defects (an unlisted runner, a duplicate row, a bad tier, a stale row, an all-release manifest) are each reported. T3: `run_battery.ps1 -List -Tier release|weekly|all` are disjoint and sum to all, the release list is the manifest's release rows, the default tier is release, the header names the tier and the skipped count. T4: -Include without -Tier still selects a weekly runner, with -Tier release it does not.</summary>
/// <remarks>17 runner checks plus 3 added controls -> 20 tests (ids = the runner's Check names; the runner's counts in a name are dropped). Test-BatteryTierManifest and Read-BatteryTierManifest (tests\autotest\lib\BatteryTier.ps1) are ported to Delphi (TierProblems, ReadManifest); the driver arms (T3, T4) spawn pwsh against tests\run_battery.ps1 -List (the PowerShell driver, retires with it). Read-only on the tree. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_battery_tier_guard.ps1 twin.</summary>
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
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4cs1.Common;

type
  TTierRow = record
    Runner: string;
    Tier: string;
    Reason: string;
  end;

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
    'T3 -List -Tier release|weekly|all exit 0',
    'T3 release and weekly lists are disjoint',
    'T3 release + weekly = all',
    'T3 every runner -Tier release lists is a release row',
    'T3 the default tier is release',
    'T3 the header prints the tier and the count it skipped',
    'T4 -Include without -Tier selects a weekly runner',
    'T4 -Include with -Tier release leaves it out (refuses an empty selection, exit 2)',
    'T1 the guard sees a planted unlisted runner on the real tree',
    'T3 -Tier weekly lists at least one runner',
    'T3 -Tier release lists at least one runner');
  PLANTED = 'tests/autotest/run_planted_new_runner_xyz.ps1';
  REFUSED_EXIT = 2;

/// <summary>Reads battery-tiers.tsv: comments, blanks and the header are skipped, duplicates kept.</summary>
function ReadManifest(const pPath: string): TArray<TTierRow>;
begin
  Result:= [];
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    if (L = '') or L.StartsWith('#') then
      Continue;
    var F: TArray<string>:= L.Split([#9]);
    if F[0] = 'runner' then
      Continue;
    var R: TTierRow;
    R.Runner:= F[0];
    R.Tier:= '';
    R.Reason:= '';
    if Length(F) > 1 then
      R.Tier:= F[1];
    if Length(F) > 2 then
      R.Reason:= F[2];
    Result:= Result + [R];
  end;
end;

/// <summary>True when pArr holds pItem (ordinal, case-insensitive).</summary>
function Has(const pArr: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pArr do
    if SameText(S, pItem) then
      Exit(True);
end;

/// <summary>Test-BatteryTierManifest of tests\autotest\lib\BatteryTier.ps1: the problem strings of a runner list against manifest rows; empty = clean.</summary>
function TierProblems(const pRunners: TArray<string>; const pRows: TArray<TTierRow>): TArray<string>;
begin
  Result:= [];
  var Seen: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    var Weekly: Integer:= 0;
    var Release: Integer:= 0;
    for var R: TTierRow in pRows do
    begin
      var K: string:= LowerCase(R.Runner);
      if Seen.ContainsKey(K) then
        Result:= Result + ['listed twice: ' + R.Runner]
      else
        Seen.Add(K, R.Runner);
      if (R.Tier <> 'release') and (R.Tier <> 'weekly') then
        Result:= Result + ['bad tier ''' + R.Tier + ''': ' + R.Runner];
      if Trim(R.Reason) = '' then
        Result:= Result + ['no reason: ' + R.Runner];
      if R.Tier = 'weekly' then
        Inc(Weekly);
      if R.Tier = 'release' then
        Inc(Release);
    end;
    var Have: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var X: string in pRunners do
      begin
        var K: string:= LowerCase(X);
        Have.AddOrSetValue(K, True);
        if not Seen.ContainsKey(K) then
          Result:= Result + ['unlisted runner (no tier): ' + X];
      end;
      for var K: string in Seen.Keys do
        if not Have.ContainsKey(K) then
          Result:= Result + ['stale row (no such runner): ' + Seen[K]];
    finally
      Have.Free;
    end;
    if Weekly = 0 then
      Result:= Result + ['weekly tier is empty'];
    if Release = 0 then
      Result:= Result + ['release tier is empty'];
  finally
    Seen.Free;
  end;
end;

/// <summary>Number of problem strings that start with, or equal, pPrefix.</summary>
function CountStarting(const pProblems: TArray<string>; const pPrefix: string): Integer;
begin
  Result:= 0;
  for var P: string in pProblems do
    if P.StartsWith(pPrefix) then
      Inc(Result);
end;

/// <summary>The lines of pText that are a listed runner (tests/...ps1).</summary>
function Listed(const pText: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pText.Split([#10]) do
    if TT4cs1.Rx(Trim(L), '^tests/.+\.ps1$') then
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

procedure TDLT4cs1BatteryTierGuardTest.SetupFixture;  // dl:ok cyclomatic-complexity@3c94 -- REVIEWED 2026-12-21 PSF22C: one script transcribed check for check from run_battery_tier_guard.ps1; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1tierguard');
  try
    var Bat: string:= TDLPaths.Repo('tests\run_battery.ps1');
    var Man: string:= TDLPaths.Repo('tests\battery-tiers.tsv');
    var Tests: string:= TDLPaths.Repo('tests');
    FRec.Add(IDS[0], TFile.Exists(Man), Man);
    var Rows: TArray<TTierRow>:= ReadManifest(Man);
    var Runners: TArray<string>:= [];
    for var F: string in TDirectory.GetFiles(Tests, 'run_*.ps1', TSearchOption.soAllDirectories) do
    begin
      var Rel: string:= 'tests/' + F.Substring(Length(Tests) + 1).Replace('\', '/');
      if Rel <> 'tests/run_battery.ps1' then
        Runners:= Runners + [Rel];
    end;
    var P: TArray<string>:= TierProblems(Runners, Rows);
    FRec.Add(IDS[1], Length(P) = 0, IntToStr(Length(Runners)) + ' runners, ' + IntToStr(Length(Rows)) + ' rows; ' + (if Length(P) > 0 then P[0] else ''));
    var Rel0: TArray<TTierRow>:= [];
    var Wk: TArray<TTierRow>:= [];
    for var R: TTierRow in Rows do
      if R.Tier = 'release' then
        Rel0:= Rel0 + [R]
      else if R.Tier = 'weekly' then
        Wk:= Wk + [R];
    FRec.Add(IDS[2], Length(Wk) > 0, IntToStr(Length(Wk)));
    FRec.Add(IDS[3], Length(Rel0) > 0, IntToStr(Length(Rel0)));
    // T2 -- planted defects
    P:= TierProblems(Runners + [PLANTED], Rows);
    FRec.Add(IDS[4], CountStarting(P, 'unlisted runner (no tier): ' + PLANTED) = 1);
    FRec.Add(IDS[17], (Length(Rows) > 0) and (Length(Runners) > 0) and (Length(TierProblems(Runners, Rows)) = 0));
    P:= TierProblems(Runners, Rows + [Rows[0]]);
    FRec.Add(IDS[5], CountStarting(P, 'listed twice') = 1);
    var Bad: TArray<TTierRow>:= Copy(Rows);
    Bad[0].Tier:= 'nightly';
    Bad[0].Reason:= 'x';
    P:= TierProblems(Runners, Bad);
    FRec.Add(IDS[6], CountStarting(P, 'bad tier ''nightly''') = 1);
    var Stale: TTierRow;
    Stale.Runner:= 'tests/autotest/run_gone_xyz.ps1';
    Stale.Tier:= 'release';
    Stale.Reason:= 'x';
    P:= TierProblems(Runners, Rows + [Stale]);
    FRec.Add(IDS[7], CountStarting(P, 'stale row') = 1);
    var AllRel: TArray<TTierRow>:= Copy(Rows);
    for var I: Integer:= 0 to High(AllRel) do
      AllRel[I].Tier:= 'release';
    P:= TierProblems(Runners, AllRel);
    FRec.Add(IDS[8], CountStarting(P, 'weekly tier is empty') = 1);
    // T3 -- the driver
    var LRel: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-NonInteractive', '-File', Bat, '-List', '-Tier', 'release']);
    var LWk: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-NonInteractive', '-File', Bat, '-List', '-Tier', 'weekly']);
    var LAll: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-NonInteractive', '-File', Bat, '-List', '-Tier', 'all']);
    var LDef: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-NonInteractive', '-File', Bat, '-List']);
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
      for var R: TTierRow in Rel0 do
        if SameText(R.Runner, S) then
          IsRel:= True;
      if not IsRel then
        Inc(NotRel);
    end;
    FRec.Add(IDS[12], NotRel = 0, IntToStr(NotRel) + ' not release rows');
    FRec.Add(IDS[13], string.Join('|', KDef) = string.Join('|', KRel), 'default=' + IntToStr(Length(KDef)) + ' release=' + IntToStr(Length(KRel)));
    FRec.Add(IDS[14], CountMatching(LRel.Both, '-Tier release : runners skipped by tier = ' + IntToStr(Length(KWk)) + ' ') = 1);
    // T4 -- -Include names a weekly runner
    var W1: string:= '';
    for var R: TTierRow in Wk do
      if Has(KAll, R.Runner) then
      begin
        W1:= R.Runner;
        Break;
      end;
    var Inc1: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-NonInteractive', '-File', Bat, '-List', '-Include', W1]);
    var Inc2: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-NonInteractive', '-File', Bat, '-List', '-Include', W1, '-Tier', 'release']);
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
