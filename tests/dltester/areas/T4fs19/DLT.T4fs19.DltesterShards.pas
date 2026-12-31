unit DLT.T4fs19.DltesterShards;

/// <summary>`DLBattery.exe run` with no --include / --run shards by DUnitX category (one tester process per [Category('x')], plus one catch-all --exclude shard); the plan lists an --include shard for every category found in tests\dltester\areas\**\*.pas, gives every area that opens windows its own window station, and a real sharded run reports the same tests as one filtered process.</summary>
/// <remarks>From run_v167_dltester_shards.ps1 (1.67 TAILS167 R7). Its check (b), a time budget for the runner script of at least 1800 s, went with that script: the battery has a cap per shard, and (b) is now that no planned cap is under 60 minutes. The subject is a program, so it is SPAWNED; the (c) arm starts one real DLTester1.exe run of the categories selftest and ported, as one filtered process and as two shards, on the private engine (DLTESTER_ENGINE_EXE passed as --exe). Category T4fs19.</remarks>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The shard plan and the sharded run.</summary>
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
  DLT.T3s1.Common,
  DLT.T4e.BuiltExes;

type
  /// <summary>One run of DLBattery.exe: exit code and its output lines (stdout and stderr merged).</summary>
  TRunnerOut = record
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>Output lines.</summary>
    Lines: TArray<string>;
  end;

  /// <summary>One PLAN line of --plan-only.</summary>
  TShard = record
    /// <summary>Shard name.</summary>
    Name: string;
    /// <summary>Time cap in minutes.</summary>
    Cap: Integer;
    /// <summary>The shard gets a window station of its own.</summary>
    OwnStation: Boolean;
    /// <summary>The DUnitX filter argument.</summary>
    Argv: string;
    /// <summary>This shard as one part of its area.</summary>
    /// <param name="pPart">Which one: 1/2.</param>
    /// <returns>The part.</returns>
    function Cut(const pPart: string): TShard;
  end;

const
  RunLimitMs = 2_700_000;
  CapFloorMin = 60;
  OwnStationArg = ' --own-station';
  { an area known to open windows, and one known not to }
  GuiArea = 'v170console';
  PlainArea = 'lintperf'; { selftest drives windows since 2.16 (DLT.SelfTest.GuiWatch) }
  PassPrefix = '[PASS]';
  PartsId = '(a) an area that is split runs every part from 1 to N, each once';
  PartsControlId = 'control: a part planned twice and one left out are found';
  FloorId = '(b) no shard is planned with a cap under 60 minutes';
  GuiId = '(d) an area that drives windows gets --own-station, one that does not gets none';

function TShard.Cut(const pPart: string): TShard;
begin
  Result:= Self;
  Result.Argv:= '--include:x --part:' + pPart;
end;

/// <summary>One `DLBattery.exe run` invocation.</summary>
function InvokeRunner(const pArgs: array of string): TRunnerOut;
begin
  var A: TArray<string>:= ['run', '--repo', TDLPaths.RepoRoot];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLProcResult:= RunDLBattery(A, TDLPaths.RepoRoot, RunLimitMs);
  Result.Code:= R.ExitCode;
  Result.Lines:= R.Both.Replace(#13, '').Split([#10]);
end;
/// <summary>The PLAN lines; Argv is the DUnitX filter without the window station switch.</summary>
function PlanShards(const pLines: TArray<string>): TArray<TShard>;
begin
  Result:= nil;
  var Rx: TRegEx:= TRegEx.Create('^PLAN shard=(\S+) cap=(\d+) argv=(.*)$');
  for var L: string in pLines do
  begin
    var M: TMatch:= Rx.Match(L);
    if M.Success then
    begin
      var S: TShard;
      S.Name:= M.Groups[1].Value;
      S.Cap:= M.Groups[2].Value.ToInteger;
      S.OwnStation:= M.Groups[3].Value.Contains(OwnStationArg);
      S.Argv:= M.Groups[3].Value.Replace(OwnStationArg, '').Trim;
      Result:= Result + [S];
    end;
  end;
end;

/// <summary>The plan with the parts of an area joined again: an area that runs as 1/3, 2/3 and 3/3 becomes one shard with the filter of the whole area.</summary>
/// <param name="pShards">The planned shards.</param>
/// <param name="pBroken">Filters whose parts are not 1 to N, each once.</param>
/// <returns>One shard for each area.</returns>
function JoinParts(const pShards: TArray<TShard>; out pBroken: string): TArray<TShard>;
begin
  Result:= nil;
  pBroken:= '';
  var PartRx: TRegEx:= TRegEx.Create('^(.*) --part:(\d+)/(\d+)(?::test)?$');
  var Parts: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    for var S: TShard in pShards do
    begin
      var M: TMatch:= PartRx.Match(S.Argv);
      if not M.Success then
      begin
        Result:= Result + [S];
        Continue;
      end;
      var Whole: string:= M.Groups[1].Value;
      var Seen: string:= '';
      if not Parts.TryGetValue(Whole, Seen) then
      begin
        var Joined: TShard:= S;
        Joined.Argv:= Whole;
        Result:= Result + [Joined];
      end;
      Parts.AddOrSetValue(Whole, Seen + M.Groups[2].Value + '/' + M.Groups[3].Value + ' ');
    end;
    for var P: TPair<string, string> in Parts do
    begin
      var Last: Integer:= StrToInt(P.Value.TrimRight.Split(['/'])[P.Value.CountChar('/')]);
      var Want: TArray<string>:= [];
      for var I: Integer:= 1 to Last do
        Want:= Want + [Format('%d/%d', [I, Last])];
      if P.Value.TrimRight <> string.Join(' ', Want) then
        pBroken:= pBroken + P.Key + ' (' + P.Value.TrimRight + ') ';
    end;
  finally
    Parts.Free;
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

/// <summary>The red tests of an output, for the message of a check that failed.</summary>
function Reds(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' | ', Matching(pLines, '^\[(FAIL|ERROR)\]'));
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
    var Plan: TRunnerOut:= InvokeRunner(['--plan-only']);
    var Shards: TArray<TShard>:= PlanShards(Plan.Lines);
    FRec.Add('(a) --plan-only exits 0', Plan.Code = 0, 'exit=' + IntToStr(Plan.Code));
    FRec.Add('(a) unfiltered plan lists >= 2 shards', Length(Shards) >= 2, 'shards=' + IntToStr(Length(Shards)));
    var Broken: string;
    var Areas: TArray<TShard>:= JoinParts(Shards, Broken);
    FRec.Add(PartsId, (Broken = '') and (Length(Areas) < Length(Shards)), 'shards=' + IntToStr(Length(Shards)) + ' areas=' + IntToStr(Length(Areas)) + ' broken: ' + Broken);
    JoinParts([Shards[0].Cut('1/2'), Shards[0].Cut('1/2')], Broken);
    FRec.Add(PartsControlId, Broken <> '', 'nothing said about 1/2 and 1/2');
    var Missing: string:= '';
    for var C: string in Cats do
    begin
      var Hit: Boolean:= False;
      for var S: TShard in Areas do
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
    FRec.Add('(a) shard count = categories + 1 catch-all', Length(Areas) = Cats.Count + 1, 'areas=' + IntToStr(Length(Areas)) + ' categories=' + IntToStr(Cats.Count));
    var One: TRunnerOut:= InvokeRunner(['--plan-only', '--categories', 'selftest']);
    var OneShards: TArray<TShard>:= PlanShards(One.Lines);
    FRec.Add('control: --categories selftest plans exactly one shard and no catch-all', (One.Code = 0) and (Length(OneShards) = 1) and (OneShards[0].Argv = '--include:selftest'),
      'exit=' + IntToStr(One.Code) + ' shards=' + IntToStr(Length(OneShards)));
    var Filt: TRunnerOut:= InvokeRunner(['--plan-only', '--include', 'selftest']);
    var FiltShards: TArray<TShard>:= PlanShards(Filt.Lines);
    FRec.Add('control: --include selftest stays ONE filtered shard (the original single-process path)', (Filt.Code = 0) and (Length(FiltShards) = 1) and (FiltShards[0].Argv = '--include:selftest'),
      'exit=' + IntToStr(Filt.Code) + ' shards=' + IntToStr(Length(FiltShards)));

    // (b) the caps, (d) the window stations
    var UnderFloor: TArray<string>:= [];
    var GuiOwn: Boolean:= False;
    var PlainOwn: Boolean:= True;
    for var S: TShard in Shards do
    begin
      if S.Cap < CapFloorMin then
        UnderFloor:= UnderFloor + [Format('%s=%d', [S.Name, S.Cap])];
      if S.Name = GuiArea then
        GuiOwn:= S.OwnStation;
      if S.Name = PlainArea then
        PlainOwn:= S.OwnStation;
    end;
    FRec.Add(FloorId, (Length(Shards) > 0) and (UnderFloor = nil), 'under the floor: ' + string.Join(' ', UnderFloor));
    FRec.Add(GuiId, GuiOwn and not PlainOwn, Format('%s=%s %s=%s', [GuiArea, BoolToStr(GuiOwn, True), PlainArea, BoolToStr(PlainOwn, True)]));
    // (c) a real run: one process vs the sharded plan, same tests
    var TesterExe: string:= TDLPaths.Repo('tests\dltester\Win64\Debug\DLTester1.exe');
    if not TFile.Exists(TesterExe) then
      RunDLBattery(['build', '--repo', TDLPaths.RepoRoot], TDLPaths.RepoRoot, RunLimitMs);
    FRec.Add('(c) setup: DLTester1.exe exists', TFile.Exists(TesterExe), TesterExe);
    var Exe: string:= TT3.Exe;
    FRec.Add('(c) setup: an engine exe is available for the ported shard (pass --exe)', (Exe <> '') and TFile.Exists(Exe), 'Exe=''' + Exe + '''');
    if TFile.Exists(TesterExe) and (Exe <> '') and TFile.Exists(Exe) then
    begin
      var SingleRun: TRunnerOut:= InvokeRunner(['--no-build', '--exe', Exe, '--include', 'selftest,ported']);
      var ShardRun: TRunnerOut:= InvokeRunner(['--no-build', '--exe', Exe, '--shard-jobs', '2', '--categories', 'selftest,ported']);
      var SLine: TArray<string>:= Matching(SingleRun.Lines, '^DLTESTER \S+ shard=selftest,ported tests=\d+');
      var SN: Integer:= (if (Length(SLine) = 1) and TRegEx.IsMatch(SLine[0], 'tests=(\d+) pass=(\d+) fail=(\d+)', [roIgnoreCase]) then TestsOf(SLine[0]) else -1);
      var ShLines: TArray<string>:= Matching(ShardRun.Lines, '^DLTESTER \S+ shard=(selftest|ported) tests=\d+');
      var ShAll: TArray<string>:= Matching(ShardRun.Lines, '^DLTESTER \S+ shard=all tests=\d+ pass=\d+ fail=\d+ seconds=');
      var HN: Integer:= (if Length(ShAll) = 1 then TestsOf(ShAll[0]) else -1);
      FRec.Add('(c) positive control: the single-process run selected tests (N > 0)', SN > 0, 'line: ' + string.Join(' | ', SLine));
      FRec.Add('(c) the single-process run exits 0', SingleRun.Code = 0, 'exit=' + IntToStr(SingleRun.Code) + ' ' + Reds(SingleRun.Lines));
      FRec.Add('(c) the sharded run exits 0', ShardRun.Code = 0, 'exit=' + IntToStr(ShardRun.Code) + ' ' + Reds(ShardRun.Lines));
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
  TC4Registry.Add('T1S19ShardsCheck', ['setup: the area sources declare categories', '(a) --plan-only exits 0', '(a) unfiltered plan lists >= 2 shards',
    '(a) an --include shard exists for every category found in the sources', '(a) exactly one catch-all --exclude shard', '(a) the catch-all excludes every category',
    '(a) shard count = categories + 1 catch-all', PartsId, PartsControlId, 'control: --categories selftest plans exactly one shard and no catch-all',
    'control: --include selftest stays ONE filtered shard (the original single-process path)', FloorId, GuiId, '(c) setup: DLTester1.exe exists',
    '(c) setup: an engine exe is available for the ported shard (pass --exe)', '(c) positive control: the single-process run selected tests (N > 0)',
    '(c) the single-process run exits 0', '(c) the sharded run exits 0', '(c) the sharded run printed one DLTESTER line per shard (2) and one shard=all total',
    '(c) both report the same total test count', '(c) the shard=all total equals the sum of the shard lines', '(c) both print the same set of [PASS] lines']);
  TDUnitX.RegisterTestFixture(TDLT4fs19DltesterShardsTest);

end.
