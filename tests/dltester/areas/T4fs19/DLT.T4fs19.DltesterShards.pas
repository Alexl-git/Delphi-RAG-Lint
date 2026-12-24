unit DLT.T4fs19.DltesterShards;

/// <summary>Twin of run_v167_dltester_shards.ps1 (1.67 TAILS167 R7): run_dltester.ps1 run with no -Include / -Run shards by DUnitX category (one tester process per [Category('x')], plus one catch-all --exclude shard), the plan lists an --include shard for every category found in tests\dltester\areas\**\*.pas, the battery carries a runner budget floor of at least 1800 s for run_dltester.ps1, and a real sharded run reports the same tests as one filtered process.</summary>
/// <remarks>Twin of run_v167_dltester_shards.ps1, check for check, 19 checks: setup (own category scan), (a) -PlanOnly x6 plus the two controls, (b) the battery floor, (c) setup x2, positive control, both exits, the DLTESTER line count, the equal totals, the sum, the [PASS] set. The subject is the PowerShell script tests\dltester\run_dltester.ps1 (under tests\), so it is SPAWNED (pwsh -NoProfile -File), exactly as the runner does; the (c) arm starts one real DLTester1.exe run of the categories selftest and ported, as one filtered process and as two shards, on the private engine (DLTESTER_ENGINE_EXE passed as -Exe). Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_dltester_shards.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19DltesterShardsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19ShardsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

type
  /// <summary>One run of run_dltester.ps1: exit code and its output lines (stdout and stderr merged).</summary>
  TRunnerOut = record
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>Output lines.</summary>
    Lines: TArray<string>;
  end;

  /// <summary>One PLAN line of -PlanOnly.</summary>
  TShard = record
    /// <summary>Shard name.</summary>
    Name: string;
    /// <summary>The DUnitX filter argument.</summary>
    Argv: string;
  end;

const
  RunLimitMs = 2_700_000;
  FloorMin = 1800;
  PassPrefix = '[PASS]';
  FloorId = '(b) run_battery.ps1 has a RunnerBudgetSec floor for run_dltester.ps1 >= 1800 (found *)';

/// <summary>The runner's Invoke-Runner: one run_dltester.ps1 invocation.</summary>
function InvokeRunner(const pArgs: array of string): TRunnerOut;
begin
  var A: TArray<string>:= ['-NoProfile', '-File', TDLPaths.Repo('tests\dltester\run_dltester.ps1')];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', A, TDLPaths.RepoRoot, RunLimitMs);
  Result.Code:= R.ExitCode;
  Result.Lines:= R.Both.Replace(#13, '').Split([#10]);
end;

/// <summary>The runner's Get-PlanShards.</summary>
function PlanShards(const pLines: TArray<string>): TArray<TShard>;
begin
  Result:= nil;
  for var L: string in pLines do
  begin
    var M: TMatch:= TRegEx.Match(L, '^PLAN shard=(\S+) cap=\d+ argv=(.*)$');
    if M.Success then
    begin
      var S: TShard;
      S.Name:= M.Groups[1].Value;
      S.Argv:= M.Groups[2].Value.Trim;
      Result:= Result + [S];
    end;
  end;
end;

/// <summary>The categories this twin finds by its own scan of tests\dltester\areas\**\*.pas.</summary>
function ScanCategories: TStringList;
begin
  Result:= TStringList.Create;
  Result.CaseSensitive:= True;
  Result.Sorted:= True;
  Result.Duplicates:= dupIgnore;
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\dltester\areas'), '*.pas', TSearchOption.soAllDirectories) do
    for var Line: string in TFile.ReadAllLines(F) do
    begin
      if Line.TrimLeft.StartsWith('//') then
        Continue;
      for var M: TMatch in TRegEx.Matches(Line, '\[\s*Category\s*\(\s*''([^'']+)''\s*\)\s*\]') do
        // one attribute may name several categories ('a,b'): the runner and DUnitX split them, so does this scan
        for var C: string in M.Groups[1].Value.Split([',', ';']) do
          if C.Trim <> '' then
            Result.Add(C.Trim);
    end;
end;

/// <summary>The first number group of `tests=N` in a DLTESTER line, -1 when none.</summary>
function TestsOf(const pLine: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pLine, 'tests=(\d+)');
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

/// <summary>The lines of an output that match a (case-insensitive, as -match) pattern.</summary>
function Matching(const pLines: TArray<string>; const pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pPattern, [roIgnoreCase]) then
      Result:= Result + [L];
end;

/// <summary>The [PASS] lines of an output, sorted ordinally and joined.</summary>
function PassSet(const pLines: TArray<string>; out pCount: Integer): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var S: string in pLines do
      if S.StartsWith(PassPrefix) then
        L.Add(S);
    L.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareStr(pA, pB);
      end));
    pCount:= L.Count;
    Result:= string.Join(#10, L.ToArray);
  finally
    L.Free;
  end;
end;

procedure TDLT4fs19DltesterShardsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Cats: TStringList:= ScanCategories;
  try
    FRec.Add('setup: the area sources declare categories', Cats.Count >= 2, 'found ' + IntToStr(Cats.Count));

    // (a) the plan
    var Plan: TRunnerOut:= InvokeRunner(['-PlanOnly']);
    var Shards: TArray<TShard>:= PlanShards(Plan.Lines);
    FRec.Add('(a) -PlanOnly exits 0', Plan.Code = 0, 'exit=' + IntToStr(Plan.Code));
    FRec.Add('(a) unfiltered plan lists >= 2 shards', Length(Shards) >= 2, 'shards=' + IntToStr(Length(Shards)));
    var Missing: string:= '';
    for var C: string in Cats do
    begin
      var Hit: Boolean:= False;
      for var S: TShard in Shards do
        if S.Argv = '--include:' + C then
          Hit:= True;
      if not Hit then
        Missing:= Missing + (if Missing = '' then '' else ', ') + C;
    end;
    FRec.Add('(a) an --include shard exists for every category found in the sources', Missing = '', 'missing: ' + Missing);
    var CatchAll: TArray<TShard>:= nil;
    for var S: TShard in Shards do
      if S.Argv.StartsWith('--exclude:', True) then
        CatchAll:= CatchAll + [S];
    FRec.Add('(a) exactly one catch-all --exclude shard', Length(CatchAll) = 1, 'found ' + IntToStr(Length(CatchAll)));
    if Length(CatchAll) = 1 then
    begin
      var Excluded: TArray<string>:= CatchAll[0].Argv.Substring('--exclude:'.Length).Split([',']);
      var NotExcl: string:= '';
      for var C: string in Cats do
      begin
        var Hit: Boolean:= False;
        for var E: string in Excluded do
          if E = C then
            Hit:= True;
        if not Hit then
          NotExcl:= NotExcl + (if NotExcl = '' then '' else ', ') + C;
      end;
      FRec.Add('(a) the catch-all excludes every category', NotExcl = '', 'not excluded: ' + NotExcl);
    end;
    FRec.Add('(a) shard count = categories + 1 catch-all', Length(Shards) = Cats.Count + 1, 'shards=' + IntToStr(Length(Shards)) + ' categories=' + IntToStr(Cats.Count));
    var One: TRunnerOut:= InvokeRunner(['-PlanOnly', '-Categories', 'selftest']);
    var OneShards: TArray<TShard>:= PlanShards(One.Lines);
    FRec.Add('control: -Categories selftest plans exactly one shard and no catch-all', (One.Code = 0) and (Length(OneShards) = 1) and (OneShards[0].Argv = '--include:selftest'),
      'exit=' + IntToStr(One.Code) + ' shards=' + IntToStr(Length(OneShards)));
    var Filt: TRunnerOut:= InvokeRunner(['-PlanOnly', '-Include', 'selftest']);
    var FiltShards: TArray<TShard>:= PlanShards(Filt.Lines);
    FRec.Add('control: -Include selftest stays ONE filtered shard (the original single-process path)', (Filt.Code = 0) and (Length(FiltShards) = 1) and (FiltShards[0].Argv = '--include:selftest'),
      'exit=' + IntToStr(Filt.Code) + ' shards=' + IntToStr(Length(FiltShards)));

    // (b) the battery floor
    var FloorSec: Integer:= 0;
    for var L: string in TFile.ReadAllLines(TDLPaths.Repo('tests\run_battery.ps1')) do
    begin
      if L.TrimLeft.StartsWith('#') then
        Continue;
      var M: TMatch:= TRegEx.Match(L, '''run_dltester\.ps1''\s*=\s*(\d+)');
      if M.Success then
        FloorSec:= StrToInt(M.Groups[1].Value);
    end;
    FRec.Add(FloorId, FloorSec >= FloorMin, 'floor=' + IntToStr(FloorSec) + ' (found ' + IntToStr(FloorSec) + ')');

    // (c) a real run: one process vs the sharded plan, same tests
    var TesterExe: string:= TDLPaths.Repo('tests\dltester\Win64\Debug\DLTester1.exe');
    if not TFile.Exists(TesterExe) then
      TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tests\dltester\build_dltester.ps1')], TDLPaths.RepoRoot, RunLimitMs);
    FRec.Add('(c) setup: DLTester1.exe exists', TFile.Exists(TesterExe), TesterExe);
    var Exe: string:= TT3.Exe;
    FRec.Add('(c) setup: an engine exe is available for the ported shard (pass -Exe)', (Exe <> '') and TFile.Exists(Exe), 'Exe=''' + Exe + '''');
    if TFile.Exists(TesterExe) and (Exe <> '') and TFile.Exists(Exe) then
    begin
      var SingleRun: TRunnerOut:= InvokeRunner(['-NoBuild', '-Exe', Exe, '-Include', 'selftest,ported']);
      var ShardRun: TRunnerOut:= InvokeRunner(['-NoBuild', '-Exe', Exe, '-ShardJobs', '2', '-Categories', 'selftest,ported']);
      var SLine: TArray<string>:= Matching(SingleRun.Lines, '^DLTESTER \S+ shard=selftest,ported tests=\d+');
      var SN: Integer:= (if (Length(SLine) = 1) and TRegEx.IsMatch(SLine[0], 'tests=(\d+) pass=(\d+) fail=(\d+)', [roIgnoreCase]) then TestsOf(SLine[0]) else -1);
      var ShLines: TArray<string>:= Matching(ShardRun.Lines, '^DLTESTER \S+ shard=(selftest|ported) tests=\d+');
      var ShAll: TArray<string>:= Matching(ShardRun.Lines, '^DLTESTER \S+ shard=all tests=\d+ pass=\d+ fail=\d+ seconds=');
      var HN: Integer:= (if Length(ShAll) = 1 then TestsOf(ShAll[0]) else -1);
      FRec.Add('(c) positive control: the single-process run selected tests (N > 0)', SN > 0, 'line: ' + string.Join(' | ', SLine));
      FRec.Add('(c) the single-process run exits 0', SingleRun.Code = 0, 'exit=' + IntToStr(SingleRun.Code));
      FRec.Add('(c) the sharded run exits 0', ShardRun.Code = 0, 'exit=' + IntToStr(ShardRun.Code));
      FRec.Add('(c) the sharded run printed one DLTESTER line per shard (2) and one shard=all total', (Length(ShLines) = 2) and (Length(ShAll) = 1),
        'shard lines=' + IntToStr(Length(ShLines)) + ' total lines=' + IntToStr(Length(ShAll)));
      FRec.Add('(c) both report the same total test count', (SN > 0) and (HN = SN), 'single=' + IntToStr(SN) + ' sharded=' + IntToStr(HN));
      var SumN: Integer:= 0;
      for var L: string in ShLines do
        if TestsOf(L) >= 0 then
          Inc(SumN, TestsOf(L));
      FRec.Add('(c) the shard=all total equals the sum of the shard lines', HN = SumN, 'total=' + IntToStr(HN) + ' sum=' + IntToStr(SumN));
      var C1: Integer;
      var C2: Integer;
      var P1: string:= PassSet(SingleRun.Lines, C1);
      var P2: string:= PassSet(ShardRun.Lines, C2);
      FRec.Add('(c) both print the same set of [PASS] lines', (C1 > 0) and (P1 = P2), 'single=' + IntToStr(C1) + ' sharded=' + IntToStr(C2));
    end;
  finally
    Cats.Free;
  end;
end;

procedure TDLT4fs19DltesterShardsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19DltesterShardsTest.T1S19ShardsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19ShardsCheck', ['setup: the area sources declare categories', '(a) -PlanOnly exits 0', '(a) unfiltered plan lists >= 2 shards',
    '(a) an --include shard exists for every category found in the sources', '(a) exactly one catch-all --exclude shard', '(a) the catch-all excludes every category',
    '(a) shard count = categories + 1 catch-all', 'control: -Categories selftest plans exactly one shard and no catch-all',
    'control: -Include selftest stays ONE filtered shard (the original single-process path)', FloorId, '(c) setup: DLTester1.exe exists',
    '(c) setup: an engine exe is available for the ported shard (pass -Exe)', '(c) positive control: the single-process run selected tests (N > 0)',
    '(c) the single-process run exits 0', '(c) the sharded run exits 0', '(c) the sharded run printed one DLTESTER line per shard (2) and one shard=all total',
    '(c) both report the same total test count', '(c) the shard=all total equals the sum of the shard lines', '(c) both print the same set of [PASS] lines']);
  TDUnitX.RegisterTestFixture(TDLT4fs19DltesterShardsTest);

end.
