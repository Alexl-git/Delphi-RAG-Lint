unit DLT.Parity.P4P5;

/// <summary>Parity gate rules P4 (real exe) and P5 (PowerShell-free) of DTEST-PARITY
/// (C:\TEMP\claude\lanes\v168\DTEST-PARITY\PLAN.md section 2.4) as pure functions: the DUnitX
/// checks in DLT.Parity.P4P5Gate feed them the repo files and planted fixtures.</summary>
/// <remarks>
/// <para>P4: a PARITY.tsv row whose mode (column 4) is `exe` maps a runner that spawned the engine
/// (or dcc64 / node / git). Every results.tsv line of its Fixture.Test from an exe-mode run
/// (RUN-START message `engine=exe`) must show engine_inproc = 0, and the lines together (a provider test's
/// cases; the harness books the [SetupFixture] spawn to the first case) engine_spawns &gt; 0
/// (columns 9 and 10, DLT.Results). The newest line per test name wins.</para>
/// <para>P5: no harness unit (tests\dltester, *.pas) holds a string literal that IS the PowerShell
/// exe -- name.exe, path-qualified or not, or a command line starting with it -- unless
/// tests\dltester\parity\PWSH-ALLOW.tsv lists the unit. Comments and prose literals (an Assert
/// message naming a version) do not count.</para>
/// <para>PWSH-ALLOW.tsv: `unit TAB kind TAB subject TAB why`. unit = path below tests\dltester.
/// kind SUBJECT: the twin's subject is a PowerShell product script OUTSIDE tests\ (risk R6); subject =
/// its repo-relative path, which must exist. kind PENDING: a twin still to be ported by the slice
/// named in subject; the row `MAX-PENDING TAB n` caps their number (a ratchet: lower it, never raise
/// it). A row whose unit no longer names the exe is stale and fails, so the list only shrinks.</para>
/// <para>This unit owns its TSV reading on purpose (GATE-AB-CONTRACT: no compile dependency on
/// GATE-A's DLT.Parity.Core). Stateless; thread-safe.</para>
/// </remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>One results.tsv test line of an exe-mode run.</summary>
  TDLP4Line = record
    /// <summary>Column 5: the DUnitX full name (unit.fixture.test[.case]).</summary>
    Name: string;
    /// <summary>Column 9: children started through DLT.Process during the test.</summary>
    Spawns: Int64;
    /// <summary>Column 10: in-process engine runs during the test.</summary>
    InProc: Int64;
    /// <summary>Column 6 is SKIP: the test did not run its checks (e.g. a missing archived engine), so it is no spawn evidence either way.</summary>
    Skipped: Boolean;
  end;

  /// <summary>One string literal of a harness unit that names the PowerShell exe.</summary>
  TDLP5Hit = record
    /// <summary>Unit path below tests\dltester (backslashes), or the name a caller gave a planted source.</summary>
    UnitPath: string;
    /// <summary>1-based line of the literal's start.</summary>
    Line: Integer;
    /// <summary>The literal's text (quotes removed, '' unescaped).</summary>
    Literal: string;
  end;

  /// <summary>P4 / P5 rule functions.</summary>
  TDLParityP4P5 = class
  public
    /// <summary>Reads an ASCII TSV file: blank lines and lines starting with '#' are skipped.</summary>
    /// <param name="pPath">The file; a missing file gives no rows.</param>
    /// <returns>One array of cells per row.</returns>
    class function ReadTsv(const pPath: string): TArray<TArray<string>>;
    /// <summary>True when some line of pResultsLines starts an exe-mode run.</summary>
    /// <param name="pResultsLines">results.tsv lines.</param>
    /// <returns>Whether any P4 evidence can exist in the file.</returns>
    class function HasExeModeRun(const pResultsLines: TArray<string>): Boolean;
    /// <summary>The newest exe-mode line per test name.</summary>
    /// <param name="pResultsLines">results.tsv lines in file order.</param>
    /// <returns>One entry per test name seen in a run whose RUN-START message holds `engine=exe`;
    /// lines with fewer than 10 columns (PowerShell battery, older builds) are not evidence.</returns>
    class function ExeModeLines(const pResultsLines: TArray<string>): TArray<TDLP4Line>;
    /// <summary>True when a results name belongs to a PARITY Fixture.Test.</summary>
    /// <param name="pResultName">DUnitX full name from results.tsv.</param>
    /// <param name="pFixtureTest">PARITY.tsv column 3.</param>
    /// <returns>Equal, or pFixtureTest is a dotted suffix (unit prefix), optionally followed by a
    /// dotted test-case name.</returns>
    class function TestMatches(const pResultName, pFixtureTest: string): Boolean;
    /// <summary>P4 over PARITY rows and exe-mode evidence.</summary>
    /// <param name="pParityRows">PARITY.tsv rows (runner_key, label, Fixture.Test, mode, note).</param>
    /// <param name="pEvidence">ExeModeLines of the results file.</param>
    /// <returns>One message per violation; empty = P4 holds.</returns>
    class function CheckP4(const pParityRows: TArray<TArray<string>>; const pEvidence: TArray<TDLP4Line>): TArray<string>;
    /// <summary>The string literals of one Pascal source that name the PowerShell exe.</summary>
    /// <param name="pUnitPath">Written into each hit.</param>
    /// <param name="pSource">The unit text.</param>
    /// <returns>Hits in source order (exe-shaped literals only); literals inside comments are not seen.</returns>
    class function PwshLiterals(const pUnitPath, pSource: string): TArray<TDLP5Hit>;
    /// <summary>PwshLiterals over every *.pas below pRoot.</summary>
    /// <param name="pRoot">tests\dltester (absolute).</param>
    /// <returns>Hits with UnitPath relative to pRoot.</returns>
    class function ScanTree(const pRoot: string): TArray<TDLP5Hit>;
    /// <summary>P5 over scanner hits and the allow list.</summary>
    /// <param name="pHits">ScanTree (or planted) hits.</param>
    /// <param name="pAllowRows">PWSH-ALLOW.tsv rows.</param>
    /// <param name="pRepoRoot">Root that SUBJECT paths are relative to.</param>
    /// <returns>One message per violation; empty = P5 holds.</returns>
    class function CheckP5(const pHits: TArray<TDLP5Hit>; const pAllowRows: TArray<TArray<string>>;
      const pRepoRoot: string): TArray<string>;
    /// <summary>P5 with the helper-test exception (owner ruling 2026-12-21): a twin unit named in
    /// PWSH-SPAWN-ALLOWED.txt may name the PS exe, a twin of a runner that is NOT in that file may not.</summary>
    /// <param name="pHits">ScanTree (or planted) hits.</param>
    /// <param name="pAllowRows">PWSH-ALLOW.tsv rows (the unchanged rule for every other unit).</param>
    /// <param name="pRepoRoot">Root that unit and helper paths are relative to (unit paths are below tests\dltester).</param>
    /// <param name="pSpawnRows">PWSH-SPAWN-ALLOWED.txt rows: RULING date text, MAX-RUNNERS n, RUNNER runner helper why, TWIN runner unit why.</param>
    /// <param name="pTwinnedLines">Every area TWINNED.txt line; a row "run_x.ps1 -> DLT.Unit" proves the unit is that runner's twin.</param>
    /// <returns>One message per violation; empty = P5 holds.</returns>
    class function CheckP5Spawn(const pHits: TArray<TDLP5Hit>; const pAllowRows: TArray<TArray<string>>;
      const pRepoRoot: string; const pSpawnRows: TArray<TArray<string>>; const pTwinnedLines: TArray<string>): TArray<string>;
  end;

const
  /// <summary>PARITY.tsv mode value that makes P4 apply.</summary>
  DLT_P4_MODE_EXE = 'exe';
  /// <summary>PARITY.tsv mode value that exempts a row from P4.</summary>
  DLT_P4_MODE_NONE = 'none';
  /// <summary>PWSH-ALLOW.tsv kind of a permanent row (subject outside tests\).</summary>
  DLT_P5_KIND_SUBJECT = 'SUBJECT';
  /// <summary>PWSH-ALLOW.tsv kind of a temporary row (to be ported by the named slice).</summary>
  DLT_P5_KIND_PENDING = 'PENDING';
  /// <summary>PWSH-ALLOW.tsv row that caps PENDING rows.</summary>
  DLT_P5_MAX_PENDING = 'MAX-PENDING';
  /// <summary>PWSH-SPAWN-ALLOWED.txt row that dates the owner ruling.</summary>
  DLT_P5_SPAWN_RULING = 'RULING';
  /// <summary>PWSH-SPAWN-ALLOWED.txt kind: RUNNER TAB run_x.ps1 TAB helper-path TAB why names a runner whose twin may spawn the PS helper.</summary>
  DLT_P5_SPAWN_KIND_RUNNER = 'RUNNER';
  /// <summary>PWSH-SPAWN-ALLOWED.txt kind: TWIN TAB run_x.ps1 TAB unit-below-tests\dltester TAB why is the twin unit that may name the PS exe.</summary>
  DLT_P5_SPAWN_KIND_TWIN = 'TWIN';
  /// <summary>PWSH-SPAWN-ALLOWED.txt row that caps the RUNNER rows.</summary>
  DLT_P5_SPAWN_MAX = 'MAX-RUNNERS';

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections;

const
  TAB = #9;
  QUOTE = '''';
  RESULTS_MIN_COLS = 10;
  COL_RUNID = 1;
  COL_NAME = 4;
  COL_STATUS = 5;
  COL_MSG = 7;
  COL_SPAWNS = 8;
  COL_INPROC = 9;
  PAR_MIN_COLS = 4;
  PAR_KEY = 0;
  PAR_TEST = 2;
  PAR_MODE = 3;
  ALLOW_MIN_COLS = 4;
  ALLOW_UNIT = 0;
  ALLOW_KIND = 1;
  ALLOW_SUBJECT = 2;
  ALLOW_WHY = 3;
  SPAWN_MIN_COLS = 4;
  SPAWN_RUNNER = 1;
  SPAWN_TARGET = 2;
  SPAWN_WHY = 3;
  ENGINE_EXE_TOKEN = 'engine=exe';
  RUN_START = 'RUN-START';
  { Spelled in two halves so this unit's own literals never trip the scan. }
  EXE_A = 'pw' + 'sh';
  EXE_B = 'power' + 'shell';
  TESTS_PREFIX = 'tests\';
  { The literal IS the exe (name.exe, path-qualified or not) or a command line starting with it; a bare
    name cannot be spawned (SearchPath adds no .exe), and
    prose that merely mentions PowerShell (an Assert message, a version) is not a spawn. }
  EXE_PATTERN = '(?i)^(?:.*[\\/])?(?:' + EXE_A + '|' + EXE_B + ')\.exe(?:$|\s)';

var
  ExeLiteral: TRegEx;

class function TDLParityP4P5.ReadTsv(const pPath: string): TArray<TArray<string>>;
begin
  Result:= [];
  if not TFile.Exists(pPath) then Exit;
  for var L: string in TFile.ReadAllLines(pPath, TEncoding.ASCII) do
  begin
    var S: string:= L.TrimRight([#13]);
    if (S.Trim = '') or S.StartsWith('#') then Continue;
    Result:= Result + [S.Split([TAB])];
  end;
end;

class function TDLParityP4P5.HasExeModeRun(const pResultsLines: TArray<string>): Boolean;
begin
  for var L: string in pResultsLines do
  begin
    var C: TArray<string>:= L.Split([TAB]);
    if (Length(C) > COL_MSG) and (C[COL_NAME] = RUN_START) and C[COL_MSG].Contains(ENGINE_EXE_TOKEN) then Exit(True);
  end;
  Result:= False;
end;

class function TDLParityP4P5.ExeModeLines(const pResultsLines: TArray<string>): TArray<TDLP4Line>;
begin
  var ExeRuns: THashSet<string>:= THashSet<string>.Create;
  var Newest: TDictionary<string, TDLP4Line>:= TDictionary<string, TDLP4Line>.Create;
  var Order: TList<string>:= TList<string>.Create;
  try
    for var L: string in pResultsLines do
    begin
      var C: TArray<string>:= L.Split([TAB]);
      if Length(C) <= COL_MSG then Continue;
      if C[COL_NAME] = RUN_START then
      begin
        if C[COL_MSG].Contains(ENGINE_EXE_TOKEN) then ExeRuns.Add(C[COL_RUNID]);
        Continue;
      end;
      if (Length(C) < RESULTS_MIN_COLS) or not ExeRuns.Contains(C[COL_RUNID]) then Continue;
      var E: TDLP4Line;
      E.Name:= C[COL_NAME];
      E.Spawns:= StrToInt64Def(C[COL_SPAWNS], 0);
      E.InProc:= StrToInt64Def(C[COL_INPROC], 0);
      E.Skipped:= SameText(C[COL_STATUS].Trim, 'SKIP');
      if not Newest.ContainsKey(E.Name) then Order.Add(E.Name);
      Newest.AddOrSetValue(E.Name, E);
    end;
    Result:= [];
    for var N: string in Order do Result:= Result + [Newest[N]];
  finally
    Order.Free;
    Newest.Free;
    ExeRuns.Free;
  end;
end;

class function TDLParityP4P5.TestMatches(const pResultName, pFixtureTest: string): Boolean;
begin
  if (pFixtureTest = '') or (pResultName = '') then Exit(False);
  if SameText(pResultName, pFixtureTest) then Exit(True);
  var R: string:= '.' + pResultName.ToLower + '.';
  Result:= R.Contains('.' + pFixtureTest.ToLower + '.') or R.Contains('.' + pFixtureTest.ToLower + '(');
end;

{ The last dot-separated part of a test name, lower case, without a '(case)' tail. TestMatches(pResultName, pFixtureTest) implies that this
  key of pFixtureTest is the key of one of the parts of pResultName, so a lookup by it misses no match. }
function PartKey(const pPart: string): string;
begin
  Result:= pPart.ToLower;
  var Paren: Integer:= Result.IndexOf('(');
  if Paren >= 0 then Result:= Result.Substring(0, Paren);
end;

function LastPart(const pName: string): string;
begin
  Result:= pName.Substring(pName.LastIndexOf('.') + 1);
end;

{ Evidence positions (ascending) by the key of every part of the line's name: 35,000 table rows against 45,000 lines, compared pair by pair,
  took longer than a shard may run. Caller frees. }
function EvidenceIndex(const pEvidence: TArray<TDLP4Line>): TObjectDictionary<string, TList<Integer>>;
begin
  Result:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  for var I: Integer:= 0 to High(pEvidence) do
    for var Part: string in pEvidence[I].Name.Split(['.']) do
    begin
      var Key: string:= PartKey(Part);
      var At: TList<Integer>;
      if not Result.TryGetValue(Key, At) then
      begin
        At:= TList<Integer>.Create;
        Result.Add(Key, At);
      end;
      if (At.Count = 0) or (At.Last <> I) then At.Add(I);
    end;
end;

class function TDLParityP4P5.CheckP4(const pParityRows: TArray<TArray<string>>;
  const pEvidence: TArray<TDLP4Line>): TArray<string>;
begin
  Result:= [];
  var ByPart: TObjectDictionary<string, TList<Integer>>:= EvidenceIndex(pEvidence);
  var None: TList<Integer>:= TList<Integer>.Create; { the candidates of a test no line names }
  try
    for var Row: TArray<string> in pParityRows do
    begin
      if Length(Row) < PAR_MIN_COLS then Continue; { shape is GATE-A's P1 }
      var Mode: string:= Row[PAR_MODE].Trim;
      if SameText(Mode, DLT_P4_MODE_NONE) then Continue;
      var Who: string:= Row[PAR_KEY] + ' -> ' + Row[PAR_TEST];
      if not SameText(Mode, DLT_P4_MODE_EXE) then
      begin
        Result:= Result + [Format('P4 %s: mode "%s" is neither %s nor %s', [Who, Mode, DLT_P4_MODE_EXE, DLT_P4_MODE_NONE])];
        Continue;
      end;
      var Seen: Integer:= 0;
      var Spawned: Int64:= 0;
      var SkippedLines: Integer:= 0;
      var Candidates: TList<Integer>;
      if not ByPart.TryGetValue(PartKey(LastPart(Row[PAR_TEST].Trim)), Candidates) then Candidates:= None;
      for var At: Integer in Candidates do
      begin
        var E: TDLP4Line:= pEvidence[At];
        if not TestMatches(E.Name, Row[PAR_TEST].Trim) then Continue;
        Inc(Spawned, E.Spawns);
        if E.InProc > 0 then
          Result:= Result + [Format('P4 %s: %s ran the engine in-process %d time(s) in exe mode', [Who, E.Name, E.InProc])];
        { 2.0: a SKIP line ran no checks (no archived engine, no real DB): it proves neither a spawn nor its absence }
        if E.Skipped then
          Inc(SkippedLines)
        else
          Inc(Seen);
      end;
      { A provider test (one [Test] with many cases) does its engine work once, in [SetupFixture]: the harness books it to the
        first case, so the spawn evidence is the SUM over the test's lines, not each case. }
      if (Seen > 0) and (Spawned <= 0) then
        Result:= Result + [Format('P4 %s: spawned no child in exe mode (engine_spawns=0 over %d line(s))', [Who, Seen])];
      if (Seen = 0) and (SkippedLines = 0) then
        Result:= Result + [Format('P4 %s: no exe-mode results line', [Who])];
    end;
  finally
    None.Free;
    ByPart.Free;
  end;
end;

class function TDLParityP4P5.PwshLiterals(const pUnitPath, pSource: string): TArray<TDLP5Hit>;

  procedure Consider(const pLiteral: string; pLine: Integer; var pHits: TArray<TDLP5Hit>);
  begin
    if not ExeLiteral.IsMatch(pLiteral.Trim) then Exit;
    var H: TDLP5Hit;
    H.UnitPath:= pUnitPath;
    H.Line:= pLine;
    H.Literal:= pLiteral;
    pHits:= pHits + [H];
  end;

begin
  Result:= [];
  var S: string:= pSource;
  var N: Integer:= Length(S);
  var I: Integer:= 1;
  var Line: Integer:= 1;
  while I <= N do
  begin
    var C: Char:= S[I];
    if C = #10 then
    begin
      Inc(Line);
      Inc(I);
    end
    else if (C = '/') and (I < N) and (S[I + 1] = '/') then
    begin
      while (I <= N) and (S[I] <> #10) do Inc(I);
    end
    else if C = '{' then
    begin
      while (I <= N) and (S[I] <> '}') do
      begin
        if S[I] = #10 then Inc(Line);
        Inc(I);
      end;
      Inc(I);
    end
    else if (C = '(') and (I < N) and (S[I + 1] = '*') then
    begin
      Inc(I, 2);
      while (I < N) and not ((S[I] = '*') and (S[I + 1] = ')')) do
      begin
        if S[I] = #10 then Inc(Line);
        Inc(I);
      end;
      Inc(I, 2);
    end
    else if C = QUOTE then
    begin
      var StartLine: Integer:= Line;
      var Lit: TStringBuilder:= TStringBuilder.Create;
      try
        Inc(I);
        while I <= N do
        begin
          if S[I] = QUOTE then
          begin
            if (I < N) and (S[I + 1] = QUOTE) then
            begin
              Lit.Append(QUOTE);
              Inc(I, 2);
              Continue;
            end;
            Inc(I);
            Break;
          end;
          if S[I] = #10 then Inc(Line); { an unterminated or multi-line literal still ends somewhere }
          Lit.Append(S[I]);
          Inc(I);
        end;
        Consider(Lit.ToString, StartLine, Result);
      finally
        Lit.Free;
      end;
    end
    else
      Inc(I);
  end;
end;

class function TDLParityP4P5.ScanTree(const pRoot: string): TArray<TDLP5Hit>;
begin
  Result:= [];
  var Root: string:= IncludeTrailingPathDelimiter(TPath.GetFullPath(pRoot));
  var Files: TArray<string>:= TDirectory.GetFiles(Root, '*.pas', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files);
  for var F: string in Files do
  begin
    var Rel: string:= F.Substring(Length(Root));
    Result:= Result + PwshLiterals(Rel, TFile.ReadAllText(F, TEncoding.ANSI));
  end;
end;

class function TDLParityP4P5.CheckP5(const pHits: TArray<TDLP5Hit>; const pAllowRows: TArray<TArray<string>>;
  const pRepoRoot: string): TArray<string>;
begin
  Result:= [];
  var Allowed: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var HitUnits: THashSet<string>:= THashSet<string>.Create;
  try
    var Pending: Integer:= 0;
    var MaxPending: Integer:= 0;
    for var Row: TArray<string> in pAllowRows do
    begin
      if (Length(Row) >= 2) and SameText(Row[ALLOW_UNIT].Trim, DLT_P5_MAX_PENDING) then
      begin
        MaxPending:= StrToIntDef(Row[ALLOW_KIND].Trim, 0);
        Continue;
      end;
      if Length(Row) < ALLOW_MIN_COLS then
      begin
        Result:= Result + [Format('P5 allow-list row has %d column(s), want %d: %s', [Length(Row), ALLOW_MIN_COLS, string.Join(' | ', Row)])];
        Continue;
      end;
      var U: string:= Row[ALLOW_UNIT].Trim.ToLower;
      var Kind: string:= Row[ALLOW_KIND].Trim;
      var Subject: string:= Row[ALLOW_SUBJECT].Trim;
      if Row[ALLOW_WHY].Trim = '' then Result:= Result + [Format('P5 allow-list %s: empty why', [U])];
      if SameText(Kind, DLT_P5_KIND_SUBJECT) then
      begin
        if Subject.ToLower.Replace('/', '\').StartsWith(TESTS_PREFIX) then
          Result:= Result + [Format('P5 allow-list %s: subject %s is under tests\ (port it; the allow list is for product scripts)', [U, Subject])]
        else if (Subject = '') or not TFile.Exists(TPath.Combine(pRepoRoot, Subject)) then
          Result:= Result + [Format('P5 allow-list %s: subject %s does not exist', [U, Subject])];
      end
      else if SameText(Kind, DLT_P5_KIND_PENDING) then
        Inc(Pending)
      else
        Result:= Result + [Format('P5 allow-list %s: kind "%s" is neither %s nor %s', [U, Kind, DLT_P5_KIND_SUBJECT, DLT_P5_KIND_PENDING])];
      Allowed.AddOrSetValue(U, 0);
    end;
    if Pending > MaxPending then
      Result:= Result + [Format('P5 allow-list: %d PENDING row(s) over %s %d (the cap only goes down)', [Pending, DLT_P5_MAX_PENDING, MaxPending])];
    for var H: TDLP5Hit in pHits do
    begin
      var U: string:= H.UnitPath.ToLower;
      HitUnits.Add(U);
      if not Allowed.ContainsKey(U) then
        Result:= Result + [Format('P5 %s(%d): names the PS exe: %s', [H.UnitPath, H.Line, H.Literal])];
    end;
    for var U: string in Allowed.Keys do
      if not HitUnits.Contains(U) then
        Result:= Result + [Format('P5 allow-list %s: stale row (the unit no longer names the PS exe; delete the row)', [U])];
  finally
    HitUnits.Free;
    Allowed.Free;
  end;
end;

class function TDLParityP4P5.CheckP5Spawn(const pHits: TArray<TDLP5Hit>; const pAllowRows: TArray<TArray<string>>;
  const pRepoRoot: string; const pSpawnRows: TArray<TArray<string>>; const pTwinnedLines: TArray<string>): TArray<string>;
begin
  Result:= [];
  var Runners: THashSet<string>:= THashSet<string>.Create;
  var Units: THashSet<string>:= THashSet<string>.Create;
  var HitUnits: THashSet<string>:= THashSet<string>.Create;
  try
    var MaxRunners: Integer:= 0;
    var Ruling: Boolean:= False;
    for var Row: TArray<string> in pSpawnRows do
    begin
      var Kind: string:= Row[0].Trim;
      if SameText(Kind, DLT_P5_SPAWN_RULING) then
      begin
        Ruling:= (Length(Row) >= 3) and TRegEx.IsMatch(Row[1].Trim, '^\d{4}-\d\d-\d\d$') and (Row[2].Trim <> '');  // dl:ok regex-created-in-loop@a461 -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
        Continue;
      end;
      if SameText(Kind, DLT_P5_SPAWN_MAX) then
      begin
        if Length(Row) >= 2 then MaxRunners:= StrToIntDef(Row[1].Trim, 0);
        Continue;
      end;
      if Length(Row) < SPAWN_MIN_COLS then
      begin
        Result:= Result + [Format('P5 spawn-list row has %d column(s), want %d: %s', [Length(Row), SPAWN_MIN_COLS, string.Join(' | ', Row)])];
        Continue;
      end;
      var Runner: string:= Row[SPAWN_RUNNER].Trim;
      var Target: string:= Row[SPAWN_TARGET].Trim;
      if Row[SPAWN_WHY].Trim = '' then Result:= Result + [Format('P5 spawn-list %s %s: empty why', [Kind, Runner])];
      if not TRegEx.IsMatch(Runner, '^run_[A-Za-z0-9_]+\.ps1$') then  // dl:ok regex-created-in-loop@dd4c -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
        Result:= Result + [Format('P5 spawn-list %s: runner must be a bare run_*.ps1 name', [Runner])];
      if SameText(Kind, DLT_P5_SPAWN_KIND_RUNNER) then
      begin
        Runners.Add(Runner.ToLower);
        if (Target = '') or not TFile.Exists(TPath.Combine(pRepoRoot, Target)) then
          Result:= Result + [Format('P5 spawn-list %s: helper %s does not exist (the exception is for twins of a PS HELPER that stays)', [Runner, Target])];
      end
      else if SameText(Kind, DLT_P5_SPAWN_KIND_TWIN) then
      begin
        if not TFile.Exists(TPath.Combine(TPath.Combine(pRepoRoot, 'tests\dltester'), Target)) then
          Result:= Result + [Format('P5 spawn-list %s: twin unit %s does not exist', [Runner, Target])];
        var Linked: Boolean:= False;
        var UnitName: string:= TPath.GetFileNameWithoutExtension(Target);
        for var L: string in pTwinnedLines do
          if L.StartsWith(Runner + ' ->') and L.Contains(UnitName) then Linked:= True;
        if not Linked then
          Result:= Result + [Format('P5 spawn-list %s: no TWINNED.txt row "%s -> ...%s" ties the unit to the runner', [Runner, Runner, UnitName])];
        Units.Add(Target.ToLower);
      end
      else
        Result:= Result + [Format('P5 spawn-list %s: kind "%s" is neither %s nor %s', [Runner, Kind, DLT_P5_SPAWN_KIND_RUNNER, DLT_P5_SPAWN_KIND_TWIN])];
    end;
    for var Row: TArray<string> in pSpawnRows do
      if (Length(Row) >= SPAWN_MIN_COLS) and SameText(Row[0].Trim, DLT_P5_SPAWN_KIND_TWIN)
        and not Runners.Contains(Row[SPAWN_RUNNER].Trim.ToLower) then
        Result:= Result + [Format('P5 spawn-list %s: a TWIN row whose runner is not an allowed RUNNER row', [Row[SPAWN_RUNNER].Trim])];
    if (Length(pSpawnRows) > 0) and not Ruling then
      Result:= Result + [Format('P5 spawn-list: missing a %s row (ruling date and text)', [DLT_P5_SPAWN_RULING])];
    if Runners.Count > MaxRunners then
      Result:= Result + [Format('P5 spawn-list: %d RUNNER row(s) over %s %d (the cap only goes down)', [Runners.Count, DLT_P5_SPAWN_MAX, MaxRunners])];
    var Rest: TArray<TDLP5Hit>:= [];
    for var H: TDLP5Hit in pHits do
    begin
      var U: string:= H.UnitPath.ToLower;
      if Units.Contains(U) then HitUnits.Add(U) else Rest:= Rest + [H];
    end;
    for var U: string in Units do
      if not HitUnits.Contains(U) then
        Result:= Result + [Format('P5 spawn-list %s: stale row (the unit no longer names the PS exe; delete the row)', [U])];
    Result:= Result + CheckP5(Rest, pAllowRows, pRepoRoot);
  finally
    HitUnits.Free;
    Units.Free;
    Runners.Free;
  end;
end;
initialization
  ExeLiteral:= TRegEx.Create(EXE_PATTERN);

end.
