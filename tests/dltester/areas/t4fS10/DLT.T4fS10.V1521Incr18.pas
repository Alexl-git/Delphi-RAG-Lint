unit DLT.T4fS10.V1521Incr18;

/// <summary>Twin of run_v1521_INCR18.ps1: GitHub #18 -- a one-file incremental index must not re-run whole-database work, and the narrower resolve scope must write the SAME database. Part 1: seven edits of a 17-unit fixture (S = scoped incremental, W = DRAGLINT_NO_SCOPED_RESOLVE, F = fresh full index; S = W and S = F, 0 diff rows, the path and narrowing witnesses, a positive control with the test seam DRAGLINT_TEST_SCOPE_NO_NAMES). Part 1c: scoped purity (S = P = F; seam DRAGLINT_TEST_PURITY_SEEDS_ONLY). Part 1b: the closure cache (C = U = F; seam DRAGLINT_TEST_CC_STAMP_ONLY). Part 2 (the drag-lint CLI tree, opt-in -Dl) is skipped exactly as the runner skips it without -Dl.</summary>
/// <remarks>Twin of run_v1521_INCR18.ps1, check for check (the runner's labels; every scenario / control arm is one id). The fixtures are the runner's here-strings kept verbatim as tests\dltester\areas\t4fS10\fixtures\incr18\{src,pur,cc}; the eight uFill units and the four closure units are written by the twin as the runner's loops do. Every index run is the private engine spawned with the runner's environment seams set around the call (DRAGLINT_RULE_CACHE=0 for the whole run). The database comparison spawns pwsh.exe on tools\measure\index_db_diff.ps1, the same tool the runner calls (needs PWSH-ALLOW; the tool is the subject of every "0 diff rows" check). Part 2 is the runner's opt-in -Dl arm: a DLTester run has no such switch, so it is the SKIP arm only (the "DL ..." labels are SKIP-ARM). Never touches a real DB.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1521_INCR18.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10V1521Incr18Test = class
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
    procedure T1Incr18Check(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  LeftOut = 'local / parameter name\(s\) left out of the name scope';
  KeptIn = 'local / parameter name\(s\) kept in the name scope';
  ScopeLine = 'resolve: purity scope -- (\d+) of (\d+) routine\(s\) re-derived';
  SettleMs = 2500;
  MinEdges = 10;
  MinReused = 6;
  FixRel = 'tests\dltester\areas\t4fS10\fixtures\incr18';
  SkipLabel = 'PART 2 (drag-lint CLI index: timing gate + diff on real edits) -- opt-in, pass -Dl';

type
  TEnvPair = record
    Name, Value: string;
  end;

  TScenario = record
    Name, FileName, Find, Repl, Witness: string;
    Control: Boolean;
  end;

  TPurScenario = record
    Name, FileName, Find, Repl, Flip: string;
    Control, Small, Whole: Boolean;
  end;

  TCcEdit = record
    Name, UnitFile, FileName, Text, Find, Repl: string;
    Joins, Control, Settle, Delete: Boolean;
  end;

  TCacheLine = record
    Found: Boolean;
    Reused, Computed, NotCacheable: Integer;
  end;

  TDiff = record
    Same: Boolean;
    Code: Integer;
    Text: string;
  end;

const
  Scenarios: array[0..6] of TScenario = (
    (Name: 'rename a local'; FileName: 'uLeaf.pas'; Find: 'Shared'; Repl: 'Total'; Witness: LeftOut; Control: False),
    (Name: 'add a parameter'; FileName: 'uUtil.pas'; Find: 'function Shared(AValue: Integer): Integer;'; Repl: 'function Shared(AValue: Integer; AScale: Integer = 2): Integer;'; Witness: LeftOut; Control: True),
    (Name: 'rename a routine others call'; FileName: 'uUtil.pas'; Find: 'Helper'; Repl: 'HelperX'; Witness: ''; Control: False),
    (Name: 'edit an enum'; FileName: 'uUtil.pas'; Find: '(mdOne, mdTwo)'; Repl: '(mdOne, mdTwo, mdThree)'; Witness: ''; Control: False),
    (Name: 'edit a DFM-bound handler'; FileName: 'uForm.pas'; Find: 'FCount := Helper(FCount);'; Repl: 'FCount := Helper(FCount) + 1;'; Witness: ''; Control: False),
    (Name: 'edit an include host'; FileName: 'uHost.pas'; Find: 'Shared := AValue;'; Repl: 'Shared := AValue + 0;'; Witness: KeptIn; Control: False),
    (Name: 'edit the include'; FileName: 'uBody.inc'; Find: 'Helper(AValue);'; Repl: 'Helper(AValue) + 0;'; Witness: ''; Control: False));

  PurScenarios: array[0..4] of TPurScenario = (
    (Name: 'PUR a callee gains a global write'; FileName: 'uPurA.pas'; Find: '  Result := AValue + 1;'; Repl: '  GCount := AValue;'#13#10'  Result := AValue + 1;'; Flip: 'Far'; Control: True; Small: True; Whole: False),
    (Name: 'PUR a called routine is withdrawn'; FileName: 'uPurA.pas'; Find: 'Gone'; Repl: 'Gone2'; Flip: ''; Control: False; Small: True; Whole: False),
    (Name: 'PUR a base class gains a field a descendant writes'; FileName: 'uPurBase.pas'; Find: '    FSeen: Integer;'; Repl: '    FSeen: Integer;'#13#10'    Extra: Integer;'; Flip: ''; Control: False; Small: True; Whole: False),
    (Name: 'PUR a body edit that moves no verdict'; FileName: 'uPurC.pas'; Find: 'Result := Over(AValue);'; Repl: 'Result := Over(AValue) + 0;'; Flip: ''; Control: False; Small: True; Whole: False),
    (Name: 'PUR a procedural type appears'; FileName: 'uPurT.pas'; Find: 'THook = Integer;'; Repl: 'THook = procedure;'; Flip: ''; Control: False; Small: False; Whole: True));

  CcEdits: array[0..3] of TCcEdit = (
    (Name: 'edit a NESTED include (a define two includes down switches a uses entry on)'; UnitFile: 'uextra.pas'; FileName: 'cc18cfg2.inc'; Text: '{$DEFINE WITH_EXTRA}'; Find: ''; Repl: '';
      Joins: True; Control: True; Settle: True; Delete: False),
    (Name: 'create a MISSING include'; UnitFile: 'uopt.pas'; FileName: 'cc18opt.inc'; Text: '{$DEFINE OPT_ON}'; Find: ''; Repl: ''; Joins: True; Control: False; Settle: False; Delete: False),
    (Name: 'delete an include'; UnitFile: 'udx.pas'; FileName: 'cc18on.inc'; Text: ''; Find: ''; Repl: ''; Joins: False; Control: False; Settle: False; Delete: True),
    (Name: 'edit a constant another unit''s IF reads (no include)'; UnitFile: 'uifx.pas'; FileName: 'uConsts.pas'; Text: ''; Find: 'CC_LEVEL = 1;'; Repl: 'CC_LEVEL = 2;'; Joins: True; Control: False; Settle: False; Delete: False));

  FillTemplate = 'unit uFill%0:d;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  uUtil;'#13#10#13#10'function Fill%0:d(AValue: Integer): Integer;'#13#10#13#10'implementation'#13#10#13#10 +
    'function Fill%0:d(AValue: Integer): Integer;'#13#10'begin'#13#10'  Result := Helper(AValue) + %0:d;'#13#10'end;'#13#10#13#10'end.';
  CcUnitTemplate = 'unit %0:s;'#13#10#13#10'interface'#13#10#13#10'function %0:sValue: Integer;'#13#10#13#10'implementation'#13#10#13#10'function %0:sValue: Integer;'#13#10'begin'#13#10'  Result := 7;'#13#10'end;'#13#10#13#10'end.';

function SeamNone: TArray<TEnvPair>;
begin
  Result:= nil;
end;

function Seam(const pNames: array of string): TArray<TEnvPair>;
begin
  Result:= nil;
  for var N: string in pNames do
  begin
    var P: TEnvPair;
    P.Name:= N;
    P.Value:= '1';
    Result:= Result + [P];
  end;
end;

{ The runner's Write-Ascii: 7-bit ASCII, CRLF. }
procedure WriteAscii(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

{ The runner's Remove-Db (acts first: a missing file is not an error). }
procedure RemoveDb(const pDb: string);
begin
  for var S: string in ['', '-wal', '-shm'] do DeleteFile(pDb + S);  // dl:ok ignored-must-use-result@855d -- REVIEWED 2026-12-09 DTEST4F: DeleteFile on a path that may not exist: absent is the expected state (the runner guards with Test-Path and ignores the outcome)
end;

{ The runner's Copy-Db. }
procedure CopyDb(const pFrom, pTo: string);
begin
  RemoveDb(pTo);
  TFile.Copy(pFrom, pTo);
end;

{ The last four lines of an engine output (failure detail). }
function Tail4(const pText: string): string;
begin
  var L: TArray<string>:= pText.Split([#10]);
  Result:= '';
  for var I: Integer:= Max(0, Length(L) - 4) to High(L) do Result:= Result + L[I] + #10;  // dl:ok magic-literal@cb52 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
end;

{ The runner's Invoke-Engine: stdout + stderr of one engine run with the seams set around it (LF line ends). }
function Invoke(const pWork: string; const pArgs: array of string; const pEnv: TArray<TEnvPair>): string;
begin
  for var E: TEnvPair in pEnv do SetEnvironmentVariable(PChar(E.Name), PChar(E.Value));
  try
    var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, pArgs, pWork);
    var O: string:= R.StdOut;
    if (O <> '') and not O.EndsWith(#10) then O:= O + #10;
    Result:= (O + R.StdErr).Replace(#13#10, #10);
  finally
    for var E: TEnvPair in pEnv do SetEnvironmentVariable(PChar(E.Name), nil);
  end;
end;

function Matches(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

{ The runner's Compare-Db: index_db_diff.ps1 on two DBs (exit 0 identical, 1 differences, other = no comparison). }
function CompareDb(const pWork, pA, pB: string): TDiff;
begin
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\measure\index_db_diff.ps1'), pA, pB], pWork);
  Result.Code:= R.ExitCode;
  Result.Same:= R.ExitCode = 0;
  var Lines: TArray<string>:= R.Both.Replace(#13#10, #10).Split([#10]);
  Result.Text:= '';
  var N: Integer:= 0;
  for var L: string in Lines do
    if (N < 16) and TRegEx.IsMatch(L, 'DIFF|only A|only B|^\s+[AB] |TABLE ONLY|FILE ONLY|index_db_diff|Traceback|Error') then  // dl:ok magic-literal@360a -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    begin
      Result.Text:= Result.Text + L + #10;
      Inc(N);
    end;
  if (R.ExitCode <> 0) and (R.ExitCode <> 1) then Result.Text:= 'index_db_diff exit ' + IntToStr(R.ExitCode) + ' -- NOT a comparison' + #10 + Result.Text;
end;

{ First number of the first row of a `sql --json` document (the runner's '"rows" : [ [ n' regex); pDefault when none. }
function FirstNumber(const pJson, pPattern: string; pDefault: Integer): Integer;
begin
  var M: TMatch:= TRegEx.Match(pJson, pPattern);
  Result:= (if M.Success then StrToIntDef(M.Groups[1].Value, pDefault) else pDefault);
end;

function EffectFree(const pWork, pDb, pName: string): Integer;
begin
  var O: string:= Invoke(pWork, ['sql', '--query', 'SELECT ifnull(sf.effect_free, -1) AS e FROM symbol_facts sf JOIN symbols s ON s.id = sf.symbol_id WHERE s.name = ''' + pName + '''', '--db', pDb, '--json'], SeamNone);  // dl:ok sql-injection-concat@9854 -- REVIEWED 2026-12-09 DTEST4F: scratch fixture DB of the twin, statements built from constants of the runner own seed rows
  Result:= FirstNumber(O, '"rows"\s*:\s*\[\s*\[\s*(-?\d+)', -1);
end;

function FileRows(const pWork, pDb, pFileName: string): Integer;
begin
  var O: string:= Invoke(pWork, ['sql', '--query', 'SELECT count(*) AS n FROM files WHERE lower(path) LIKE ''%\' + pFileName.ToLower + '''', '--db', pDb, '--json'], SeamNone);
  Result:= FirstNumber(O, '"rows"\s*:\s*\[\s*\[\s*(\d+)', -1);
end;

function CacheLine(const pOut: string): TCacheLine;
begin
  var M: TMatch:= TRegEx.Match(pOut, 'CLOSURE CACHE: (\d+) unit scan\(s\) reused, (\d+) computed \((\d+) not cacheable\)');
  Result.Found:= M.Success;
  Result.Reused:= (if M.Success then StrToInt(M.Groups[1].Value) else 0);
  Result.Computed:= (if M.Success then StrToInt(M.Groups[2].Value) else 0);
  Result.NotCacheable:= (if M.Success then StrToInt(M.Groups[3].Value) else 0);
end;

function WitnessLabel(const pWitness: string): string;
begin
  Result:= 'narrowing line ''' + pWitness.Replace('\', '') + '''';
end;

function SmallLabel: string;
begin
  Result:= 'the scope is smaller than the database (* of *)';
end;

{ The check ids in runner order (the runner's labels; "* of *" stands for the run-time counts). }
function AllIds: TArray<string>;
begin
  Result:= ['SANITY: the fixture base index holds call edges (an empty A/B proves nothing)'];
  for var S: TScenario in Scenarios do
  begin
    Result:= Result + [S.Name + ': run S took the SCOPED path', S.Name + ': run W took the WHOLE-DB path', S.Name + ': run S re-derived a purity scope, run W every routine',
      S.Name + ': scoped = whole-database resolve (0 diff rows)', S.Name + ': scoped incremental = full reindex (0 diff rows)'];
    if S.Witness <> '' then Result:= Result + [S.Name + ': ' + WitnessLabel(S.Witness)];
    if S.Control then Result:= Result + [S.Name + ': POSITIVE CONTROL -- a files-only scope (test seam) took the SCOPED path', S.Name + ': POSITIVE CONTROL -- a files-only scope shows diff rows'];
  end;
  Result:= Result + ['PUR SANITY: the full index of the fixture ran purity over the whole database (no scope line)', 'PUR SANITY: Far is effect-free and UsesGone is not, before any edit'];
  for var P: TPurScenario in PurScenarios do
  begin
    Result:= Result + [P.Name + ': run S resolved SCOPED'];
    if P.Whole then Result:= Result + [P.Name + ': run S fell back to the whole database and said why']
    else
    begin
      Result:= Result + [P.Name + ': run S re-derived a purity scope'];
      if P.Small then Result:= Result + [P.Name + ': ' + SmallLabel];
    end;
    Result:= Result + [P.Name + ': run P re-derived every routine (DRAGLINT_NO_SCOPED_PURITY)', P.Name + ': scoped purity = whole purity (0 diff rows)', P.Name + ': scoped purity = full reindex (0 diff rows)'];
    if P.Flip <> '' then Result:= Result + [P.Name + ': the verdict of ' + P.Flip + ', two files away, moved to not-effect-free'];
    if P.Control then
      Result:= Result + [P.Name + ': POSITIVE CONTROL -- the seeds-only seam ran scoped', P.Name + ': POSITIVE CONTROL -- a scope that does not follow callers shows diff rows', P.Name + ': POSITIVE CONTROL -- ' + P.Flip + ' kept its stale effect-free verdict'];
  end;
  Result:= Result + ['CC: the base index ran the closure walk with the cache on and computed scans it can store', 'CC: the base closure holds uDx (include cc18on.inc defines D_ON) and not uExtra / uOpt / uIfX',
    'CC: the unit whose IF asks another unit for a constant is not cacheable', 'CC nothing changed: stored scans are reused and no cacheable unit is computed again',
    'CC nothing changed: the cached run leaves the database as it was (0 diff rows)'];
  for var E: TCcEdit in CcEdits do
  begin
    var Want: Integer:= Ord(E.Joins);
    var Pre: string:= 'CC ' + E.Name + ': ';
    Result:= Result + [Pre + 'run C reused stored scans', Pre + 'run U walked cold', Pre + 'the closure changed (' + E.UnitFile + ' rows: full index ' + IntToStr(Want) + ', cached ' + IntToStr(Want) + ')',
      Pre + 'cached = uncached (0 diff rows)', Pre + 'cached = full index (0 diff rows)'];
    if E.Control then
      Result:= Result + [Pre + 'POSITIVE CONTROL -- the unit-stamp-only key (test seam) reused stored scans', Pre + 'POSITIVE CONTROL -- the unit-stamp-only key leaves a STALE closure (' + E.UnitFile + ' missing)',
        Pre + 'POSITIVE CONTROL -- the unit-stamp-only key shows diff rows'];
    if E.Settle then
      Result:= Result + [Pre + 'the settled edit is scanned once more and stored', Pre + 'then every stored scan answers again', Pre + 'the re-stored cache still equals the full index (0 diff rows)'];
  end;
  Result:= Result + [SkipLabel];
end;

{ Applies the edit of one scenario to pFile; raises when the text to find is absent (the runner's "the edit applies" FAIL). }
procedure ApplyEdit(const pName, pFile, pFind, pRepl: string);
begin
  var T: string:= TFile.ReadAllText(pFile);
  if not T.Contains(pFind) then raise EInOutError.Create(pName + ': the edit applies -- no ''' + pFind + ''' in ' + pFile);
  WriteAscii(pFile, T.Replace(pFind, pRepl));
end;

procedure TDLT4fS10V1521Incr18Test.SetupFixture;  // dl:ok cyclomatic-complexity@b54d -- REVIEWED 2026-12-09 DTEST4F: one transcribed runner script (one sequential setup, one recorded check per runner label); splitting it would separate the checks from the state they read
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-incr18');
  var SavedRuleCache: string:= GetEnvironmentVariable('DRAGLINT_RULE_CACHE');
  try
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE', '0');
    var Work: string:= Fx.Work;
    var WHOLE: TArray<TEnvPair>:= Seam(['DRAGLINT_NO_SCOPED_RESOLVE']);
    var NONAMES: TArray<TEnvPair>:= Seam(['DRAGLINT_TEST_SCOPE_NO_NAMES']);

    // ------------------------------------------------------------- PART 1: fixture
    Fx.CopyFixture(FixRel + '\src', 'src');
    var Src: string:= Fx.P('src');
    for var N: Integer:= 1 to 8 do WriteAscii(TPath.Combine(Src, 'uFill' + IntToStr(N) + '.pas'), Format(FillTemplate, [N]));  // dl:ok magic-literal@61ef -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    var DbBase: string:= TT4fDb.Guard(Fx.P('base.sqlite'));
    Invoke(Work, ['index', Src, '--db', DbBase], SeamNone);
    var Cnt: string:= Invoke(Work, ['sql', '--query', 'SELECT count(*) AS n FROM call_edges', '--db', DbBase, '--json'], SeamNone);
    var BaseEdges: Integer:= FirstNumber(Cnt, '"rows"\s*:\s*\[\s*\[\s*(\d+)', 0);
    FRec.Add('SANITY: the fixture base index holds call edges (an empty A/B proves nothing)', BaseEdges >= MinEdges, 'edges=' + IntToStr(BaseEdges) + #10 + Cnt);

    for var Sc: TScenario in Scenarios do
    begin
      var FileP: string:= TPath.Combine(Src, Sc.FileName);
      var Keep: string:= Fx.P(Sc.FileName + '.orig');
      TFile.Copy(FileP, Keep, True);
      ApplyEdit(Sc.Name, FileP, Sc.Find, Sc.Repl);
      var DbS: string:= TT4fDb.Guard(Fx.P('s.sqlite'));
      var DbW: string:= TT4fDb.Guard(Fx.P('w.sqlite'));
      var DbF: string:= TT4fDb.Guard(Fx.P('f.sqlite'));
      CopyDb(DbBase, DbS);
      CopyDb(DbBase, DbW);
      RemoveDb(DbF);
      var OutS: string:= Invoke(Work, ['index', Src, '--db', DbS], SeamNone);
      var OutW: string:= Invoke(Work, ['index', Src, '--db', DbW], WHOLE);
      Invoke(Work, ['index', Src, '--db', DbF], SeamNone);
      FRec.Add(Sc.Name + ': run S took the SCOPED path', Matches(OutS, 'starting SCOPED pass'));
      FRec.Add(Sc.Name + ': run W took the WHOLE-DB path', Matches(OutW, 'starting WHOLE-DB pass'));
      FRec.Add(Sc.Name + ': run S re-derived a purity scope, run W every routine', Matches(OutS, 'resolve: purity scope -- \d+ of \d+ routine\(s\) re-derived') and not Matches(OutW, 'resolve: purity scope -- \d+ of'));
      var D: TDiff:= CompareDb(Work, DbS, DbW);
      FRec.Add(Sc.Name + ': scoped = whole-database resolve (0 diff rows)', D.Same, D.Text);
      D:= CompareDb(Work, DbS, DbF);
      FRec.Add(Sc.Name + ': scoped incremental = full reindex (0 diff rows)', D.Same, D.Text);
      if Sc.Witness <> '' then FRec.Add(Sc.Name + ': ' + WitnessLabel(Sc.Witness), Matches(OutS, Sc.Witness));
      if Sc.Control then
      begin
        var DbC: string:= TT4fDb.Guard(Fx.P('c.sqlite'));
        CopyDb(DbBase, DbC);
        var OutC: string:= Invoke(Work, ['index', Src, '--db', DbC], NONAMES);
        D:= CompareDb(Work, DbC, DbW);
        FRec.Add(Sc.Name + ': POSITIVE CONTROL -- a files-only scope (test seam) took the SCOPED path', Matches(OutC, 'starting SCOPED pass'));
        FRec.Add(Sc.Name + ': POSITIVE CONTROL -- a files-only scope shows diff rows', not D.Same and (D.Code = 1), 'index_db_diff exit ' + IntToStr(D.Code) + ': the diff cannot see a lost edge' + #10 + D.Text);
      end;
      TFile.Copy(Keep, FileP, True);
    end;

    // ------------------------------------------------------------- PART 1c: scoped purity
    Fx.CopyFixture(FixRel + '\pur', 'src_pur');
    var PSrc: string:= Fx.P('src_pur');
    var NOSCOPEDPURITY: TArray<TEnvPair>:= Seam(['DRAGLINT_NO_SCOPED_PURITY']);
    var SEEDSONLY: TArray<TEnvPair>:= Seam(['DRAGLINT_TEST_PURITY_SEEDS_ONLY']);
    var DbPur: string:= TT4fDb.Guard(Fx.P('pur_base.sqlite'));
    var OutBase: string:= Invoke(Work, ['index', PSrc, '--db', DbPur], SeamNone);
    FRec.Add('PUR SANITY: the full index of the fixture ran purity over the whole database (no scope line)', Matches(OutBase, 'resolve: purity -- \d+ routine') and not Matches(OutBase, 'resolve: purity scope'));
    var FarBase: Integer:= EffectFree(Work, DbPur, 'Far');
    var GoneBase: Integer:= EffectFree(Work, DbPur, 'UsesGone');
    FRec.Add('PUR SANITY: Far is effect-free and UsesGone is not, before any edit', (FarBase = 1) and (GoneBase = 0), 'Far=' + IntToStr(FarBase) + ' UsesGone=' + IntToStr(GoneBase));

    for var Pc: TPurScenario in PurScenarios do
    begin
      var FileP: string:= TPath.Combine(PSrc, Pc.FileName);
      var Keep: string:= Fx.P(Pc.FileName + '.orig');
      TFile.Copy(FileP, Keep, True);
      ApplyEdit(Pc.Name, FileP, Pc.Find, Pc.Repl);
      var DbS: string:= TT4fDb.Guard(Fx.P('ps.sqlite'));
      var DbP: string:= TT4fDb.Guard(Fx.P('pp.sqlite'));
      var DbF: string:= TT4fDb.Guard(Fx.P('pf.sqlite'));
      CopyDb(DbPur, DbS);
      CopyDb(DbPur, DbP);
      RemoveDb(DbF);
      var OutS: string:= Invoke(Work, ['index', PSrc, '--db', DbS], SeamNone);
      var OutP: string:= Invoke(Work, ['index', PSrc, '--db', DbP], NOSCOPEDPURITY);
      Invoke(Work, ['index', PSrc, '--db', DbF], SeamNone);
      FRec.Add(Pc.Name + ': run S resolved SCOPED', Matches(OutS, 'starting SCOPED pass'));
      if Pc.Whole then
        FRec.Add(Pc.Name + ': run S fell back to the whole database and said why', Matches(OutS, 'resolve: purity scope -- whole database: the procedural type names'))
      else
      begin
        var M: TMatch:= TRegEx.Match(OutS, ScopeLine);
        var N: Integer:= (if M.Success then StrToInt(M.Groups[1].Value) else 0);
        var Total: Integer:= (if M.Success then StrToInt(M.Groups[2].Value) else 0);
        FRec.Add(Pc.Name + ': run S re-derived a purity scope', M.Success);
        if Pc.Small then FRec.Add(Pc.Name + ': ' + SmallLabel, M.Success and (N >= 1) and (N < Total), 'scope ' + IntToStr(N) + ' of ' + IntToStr(Total));
      end;
      FRec.Add(Pc.Name + ': run P re-derived every routine (DRAGLINT_NO_SCOPED_PURITY)', Matches(OutP, 'resolve: purity scope -- whole database: DRAGLINT_NO_SCOPED_PURITY is set'));
      var D: TDiff:= CompareDb(Work, DbS, DbP);
      FRec.Add(Pc.Name + ': scoped purity = whole purity (0 diff rows)', D.Same, D.Text);
      D:= CompareDb(Work, DbS, DbF);
      FRec.Add(Pc.Name + ': scoped purity = full reindex (0 diff rows)', D.Same, D.Text);
      if Pc.Flip <> '' then
        FRec.Add(Pc.Name + ': the verdict of ' + Pc.Flip + ', two files away, moved to not-effect-free', EffectFree(Work, DbS, Pc.Flip) = 0, 'effect_free=' + IntToStr(EffectFree(Work, DbS, Pc.Flip)));  // dl:ok duplicate-code@a818 -- REVIEWED 2026-12-09 DTEST4F: the runner three parts repeat one S / W / F database comparison; kept as in the runner for check-for-check parity
      if Pc.Control then
      begin
        var DbC: string:= TT4fDb.Guard(Fx.P('pc.sqlite'));
        CopyDb(DbPur, DbC);
        var OutC: string:= Invoke(Work, ['index', PSrc, '--db', DbC], SEEDSONLY);
        D:= CompareDb(Work, DbC, DbF);
        FRec.Add(Pc.Name + ': POSITIVE CONTROL -- the seeds-only seam ran scoped', Matches(OutC, 'TEST SEAM DRAGLINT_TEST_PURITY_SEEDS_ONLY'));
        FRec.Add(Pc.Name + ': POSITIVE CONTROL -- a scope that does not follow callers shows diff rows', not D.Same and (D.Code = 1), 'index_db_diff exit ' + IntToStr(D.Code) + ': the diff cannot see a stale verdict' + #10 + D.Text);
        FRec.Add(Pc.Name + ': POSITIVE CONTROL -- ' + Pc.Flip + ' kept its stale effect-free verdict', EffectFree(Work, DbC, Pc.Flip) = 1, 'effect_free=' + IntToStr(EffectFree(Work, DbC, Pc.Flip)));
      end;
      TFile.Copy(Keep, FileP, True);
    end;

    // ------------------------------------------------------------- PART 1b: closure cache
    Fx.CopyFixture(FixRel + '\cc', 'cc');
    var Cc: string:= Fx.P('cc');
    var CcProj: string:= TPath.Combine(Cc, 'Proj.dpr');
    for var U: string in ['uExtra', 'uOpt', 'uDx', 'uIfX'] do WriteAscii(TPath.Combine(Cc, U + '.pas'), Format(CcUnitTemplate, [U]));
    var PROF: TArray<TEnvPair>:= Seam(['DRAGLINT_PROFILE']);
    var NOCACHE: TArray<TEnvPair>:= Seam(['DRAGLINT_PROFILE', 'DRAGLINT_NO_CLOSURE_CACHE']);
    var NOINCS: TArray<TEnvPair>:= Seam(['DRAGLINT_PROFILE', 'DRAGLINT_TEST_CC_STAMP_ONLY']);
    var CcBase: string:= TT4fDb.Guard(Fx.P('cc_base.sqlite'));
    Sleep(SettleMs);
    var OutCb: string:= Invoke(Work, ['index', '--project', CcProj, '--db', CcBase], PROF);
    var LineBase: TCacheLine:= CacheLine(OutCb);
    FRec.Add('CC: the base index ran the closure walk with the cache on and computed scans it can store', LineBase.Found and (LineBase.Computed > LineBase.NotCacheable), Tail4(OutCb));
    var RDx: Integer:= FileRows(Work, CcBase, 'udx.pas');
    var RExtra: Integer:= FileRows(Work, CcBase, 'uextra.pas');
    var ROpt: Integer:= FileRows(Work, CcBase, 'uopt.pas');
    var RIfx: Integer:= FileRows(Work, CcBase, 'uifx.pas');
    FRec.Add('CC: the base closure holds uDx (include cc18on.inc defines D_ON) and not uExtra / uOpt / uIfX', (RDx = 1) and (RExtra = 0) and (ROpt = 0) and (RIfx = 0),
      'uDx=' + IntToStr(RDx) + ' uExtra=' + IntToStr(RExtra) + ' uOpt=' + IntToStr(ROpt) + ' uIfX=' + IntToStr(RIfx));
    FRec.Add('CC: the unit whose IF asks another unit for a constant is not cacheable', LineBase.Found and (LineBase.NotCacheable >= 1));
    var DbN: string:= TT4fDb.Guard(Fx.P('cc_n.sqlite'));
    CopyDb(CcBase, DbN);
    var OutN: string:= Invoke(Work, ['index', '--project', CcProj, '--db', DbN], PROF);
    var LineN: TCacheLine:= CacheLine(OutN);
    FRec.Add('CC nothing changed: stored scans are reused and no cacheable unit is computed again', LineN.Found and (LineN.Reused >= MinReused) and (LineN.Computed = LineN.NotCacheable));
    var Dn: TDiff:= CompareDb(Work, DbN, CcBase);
    FRec.Add('CC nothing changed: the cached run leaves the database as it was (0 diff rows)', Dn.Same, Dn.Text);

    for var Ed: TCcEdit in CcEdits do
    begin
      var FileP: string:= TPath.Combine(Cc, Ed.FileName);
      var Keep: string:= Fx.P('cc_' + Ed.FileName + '.orig');
      var Had: Boolean:= TFile.Exists(FileP);
      var Stamp: TDateTime:= 0;
      if Had then
      begin
        TFile.Copy(FileP, Keep, True);
        Stamp:= TFile.GetLastWriteTimeUtc(FileP);
      end;
      try
        if Ed.Find <> '' then WriteAscii(FileP, TFile.ReadAllText(FileP).Replace(Ed.Find, Ed.Repl))
        else if Ed.Delete then TFile.Delete(FileP)
        else WriteAscii(FileP, Ed.Text + #13#10);
        var DbC: string:= TT4fDb.Guard(Fx.P('cc_c.sqlite'));
        var DbU: string:= TT4fDb.Guard(Fx.P('cc_u.sqlite'));
        var DbF: string:= TT4fDb.Guard(Fx.P('cc_f.sqlite'));
        CopyDb(CcBase, DbC);
        CopyDb(CcBase, DbU);
        RemoveDb(DbF);
        var OutC: string:= Invoke(Work, ['index', '--project', CcProj, '--db', DbC], PROF);
        var OutU: string:= Invoke(Work, ['index', '--project', CcProj, '--db', DbU], NOCACHE);
        Invoke(Work, ['index', '--project', CcProj, '--db', DbF], NOCACHE);
        var Want: Integer:= Ord(Ed.Joins);
        var LineC: TCacheLine:= CacheLine(OutC);
        var Pre: string:= 'CC ' + Ed.Name + ': ';
        FRec.Add(Pre + 'run C reused stored scans', LineC.Found and (LineC.Reused > 0), Tail4(OutC));
        FRec.Add(Pre + 'run U walked cold', not CacheLine(OutU).Found);
        var RF: Integer:= FileRows(Work, DbF, Ed.UnitFile);
        var RC: Integer:= FileRows(Work, DbC, Ed.UnitFile);
        var RB: Integer:= FileRows(Work, CcBase, Ed.UnitFile);
        FRec.Add(Pre + 'the closure changed (' + Ed.UnitFile + ' rows: full index ' + IntToStr(Want) + ', cached ' + IntToStr(Want) + ')', (RF = Want) and (RC = Want) and (RB <> Want),
          'base=' + IntToStr(RB) + ' F=' + IntToStr(RF) + ' C=' + IntToStr(RC));
        var D: TDiff:= CompareDb(Work, DbC, DbU);
        FRec.Add(Pre + 'cached = uncached (0 diff rows)', D.Same, D.Text);
        D:= CompareDb(Work, DbC, DbF);
        FRec.Add(Pre + 'cached = full index (0 diff rows)', D.Same, D.Text);
        if Ed.Control then
        begin
          var DbK: string:= TT4fDb.Guard(Fx.P('cc_k.sqlite'));
          CopyDb(CcBase, DbK);
          var OutK: string:= Invoke(Work, ['index', '--project', CcProj, '--db', DbK], NOINCS);
          var LineK: TCacheLine:= CacheLine(OutK);
          FRec.Add(Pre + 'POSITIVE CONTROL -- the unit-stamp-only key (test seam) reused stored scans', LineK.Found and (LineK.Reused > 0));
          FRec.Add(Pre + 'POSITIVE CONTROL -- the unit-stamp-only key leaves a STALE closure (' + Ed.UnitFile + ' missing)', FileRows(Work, DbK, Ed.UnitFile) = 0, 'rows=' + IntToStr(FileRows(Work, DbK, Ed.UnitFile)));
          D:= CompareDb(Work, DbK, DbF);
          FRec.Add(Pre + 'POSITIVE CONTROL -- the unit-stamp-only key shows diff rows', not D.Same and (D.Code = 1), 'index_db_diff exit ' + IntToStr(D.Code) + ': the diff cannot see a stale closure' + #10 + D.Text);
        end;
        if Ed.Settle then
        begin
          Sleep(SettleMs);
          var Out2: string:= Invoke(Work, ['index', '--project', CcProj, '--db', DbC], PROF);
          var Out3: string:= Invoke(Work, ['index', '--project', CcProj, '--db', DbC], PROF);
          var Line2: TCacheLine:= CacheLine(Out2);
          var Line3: TCacheLine:= CacheLine(Out3);
          // Run C stores the edited scan at once when the machine took over 2 s from the edit to the walk (RACY_WINDOW_TICKS): then nothing is left to
          // compute here. Run C's own count says which of the two happened, and each has exactly one right answer.
          var HeldBack: Boolean:= LineC.NotCacheable > LineBase.NotCacheable;
          FRec.Add(Pre + 'the settled edit is scanned once more and stored', Line2.Found and ((Line2.Computed > Line2.NotCacheable) = HeldBack),
            'held back in run C: ' + BoolToStr(HeldBack, True) + #10 + Tail4(Out2));
          FRec.Add(Pre + 'then every stored scan answers again', Line3.Found and (Line3.Computed = Line3.NotCacheable) and (Line3.Reused > LineC.Reused), Tail4(Out3));
          D:= CompareDb(Work, DbC, DbF);
          FRec.Add(Pre + 'the re-stored cache still equals the full index (0 diff rows)', D.Same, D.Text);
        end;
      finally
        if Had then
        begin
          TFile.Copy(Keep, FileP, True);
          TFile.SetLastWriteTimeUtc(FileP, Stamp);
        end
        else DeleteFile(FileP);  // dl:ok ignored-must-use-result@abf3 -- REVIEWED 2026-12-09 DTEST4F: DeleteFile on a path that may not exist: absent is the expected state (the runner guards with Test-Path and ignores the outcome)
      end;
    end;

    // ------------------------------------------------------------- PART 2: the runner's opt-in -Dl arm
    FRec.Add(SkipLabel, True, 'SKIP: Part 2 runs only with -Dl; a DLTester run never passes it');
  finally
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE', (if SavedRuleCache = '' then nil else PChar(SavedRuleCache)));
    Fx.Free;
  end;
end;

procedure TDLT4fS10V1521Incr18Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10V1521Incr18Test.T1Incr18Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Incr18Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fS10V1521Incr18Test);

end.
