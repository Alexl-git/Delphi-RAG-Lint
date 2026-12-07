unit DLT.T4fs1.ExplicitDbStrict;

/// <summary>Twin of run_explicit_db_strict.ps1: an explicit `--db` naming a file that does not exist (or sits at a stale schema) must REFUSE the run on every verb that takes one: exit 2, the message names the ghost path and its ordinal (#2 of 2, #1 of 1, tracking the position), every missing path is named, stdout carries no partial answer, no verb creates the DB it was told does not exist, and a refused run does not migrate the stale database. Positive controls: every verb answers with two good --db, the manifest-resolved path is untouched, the stale matrix verbs answer on current DBs, a manifest whose every store is stale exits 2 and the same shape over a current DB answers.</summary>
/// <remarks>Same 24 checks as the runner (1:1). The runner was listed as realdb-blocked: it only ever indexes its own two-unit fixture into scratch DBs and creates its ghost / stale paths there. The stale v12 DB is made with a raw sqlite3.dll binding (DLT.T4fs1.Sqlite, the runner's SqliteHelper.ps1) in the TC4Fx folder. Every call is a spawned HERMETIC engine copy (DLT.T3s1.Common TT3.HermeticExe, the runner's Get-HermeticEngine) with its stdout and stderr kept apart; the T8 engine is a second copy (exe + dlls) with no drag-lint.json. The runner worked in C:\TEMP bare; the twin works in a TC4Fx scratch folder. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_explicit_db_strict.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1ExplicitDbStrictTest = class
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
    procedure T1ExplicitDbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite;

const
  AlphaSrc = 'unit uAlpha;'#10'interface'#10'type'#10'  TAlphaBase = class(TObject)'#10'  private'#10'    FTag: Integer;'#10'  public'#10'    procedure Touch;'#10 +
    '    property Tag: Integer read FTag write FTag;'#10'  end;'#10'implementation'#10'procedure TAlphaBase.Touch;'#10'var'#10'  Scratch: Integer;'#10'begin'#10 +
    '  if FTag > 0 then'#10'    Scratch := FTag * 2;'#10'  FTag := Scratch;'#10'end;'#10'end.'#10;
  BetaSrc = 'unit uBeta;'#10'interface'#10'type'#10'  TBetaThing = class(TObject)'#10'  public'#10'    procedure Run;'#10'  end;'#10'implementation'#10'uses'#10'  System.SysUtils;'#10 +
    'procedure TBetaThing.Run;'#10'var'#10'  I: Integer;'#10'  S: string;'#10'begin'#10'  for I := 0 to 3 do'#10'    if I > 1 then'#10'      S := IntToStr(I);'#10'  if S = '''' then'#10 +
    '    Exit;'#10'end;'#10'end.'#10;
  FormSrc = 'unit uForm;'#10'interface'#10'uses'#10'  uAlpha;'#10'type'#10'  TMyForm = class(TObject)'#10'  published'#10'    alpha1: TAlphaBase;'#10'  end;'#10'implementation'#10'end.'#10;
  FormDfm = 'object MyForm: TMyForm'#10'  object alpha1: TAlphaBase'#10'    Tag = 1'#10'  end'#10'end'#10;
  StaleDdl =
    'CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);' +
    'INSERT INTO schema_meta(key, value) VALUES (''schema_version'', ''12'');' +
    'CREATE TABLE files (id INTEGER PRIMARY KEY, path TEXT NOT NULL UNIQUE, mtime_unix INTEGER NOT NULL, sha256 TEXT NOT NULL, parsed_at INTEGER NOT NULL, language TEXT NOT NULL);' +
    'CREATE TABLE symbols (id INTEGER PRIMARY KEY, file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE, parent_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE,' +
    ' kind TEXT NOT NULL, name TEXT NOT NULL, qualified_name TEXT NOT NULL, signature TEXT, modifiers TEXT, section TEXT, heritage TEXT, is_virtual INTEGER,' +
    ' start_line INTEGER NOT NULL, start_col INTEGER NOT NULL, end_line INTEGER NOT NULL, end_col INTEGER NOT NULL, impl_start_line INTEGER, impl_end_line INTEGER);' +
    'CREATE TABLE refs (id INTEGER PRIMARY KEY, symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL, file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    ' kind TEXT NOT NULL, name_text TEXT NOT NULL, start_line INTEGER NOT NULL, start_col INTEGER NOT NULL, end_line INTEGER NOT NULL, end_col INTEGER NOT NULL);';
  VerbTimeoutMs = 90000;

type
  /// <summary>One verb of a matrix: its name and its arguments without --db.</summary>
  TVerb = record
    /// <summary>Row name.</summary>
    N: string;
    /// <summary>Arguments without --db.</summary>
    A: TArray<string>;
  end;

  /// <summary>What one spawned run produced, streams kept apart.</summary>
  TRun = record
    /// <summary>Exit code (-1 on timeout).</summary>
    Code: Integer;
    /// <summary>stdout.</summary>
    Out: string;
    /// <summary>stderr.</summary>
    Err: string;
    /// <summary>The stale DB's schema version after the run (stale runs only).</summary>
    Ver: string;
  end;

  /// <summary>The state of one run of the twin.</summary>
  TWorld = class
  public
    /// <summary>Scratch folder.</summary>
    Fx: TC4Fx;  // dl:ok public-field@32ce -- REVIEWED 2026-12-06 DTEST4F: plain data record of a test helper, mirrors the runner result object
    /// <summary>The hermetic engine.</summary>
    Exe: string;  // dl:ok public-field@abfb -- REVIEWED 2026-12-06 DTEST4F: plain data record of a test helper, mirrors the runner result object
    /// <summary>Ghost DB 1 (never exists).</summary>
    Ghost: string;  // dl:ok public-field@1349 -- REVIEWED 2026-12-06 DTEST4F: plain data record of a test helper, mirrors the runner result object
    /// <summary>Ghost DB 2.</summary>
    Ghost2: string;  // dl:ok public-field@53b3 -- REVIEWED 2026-12-06 DTEST4F: plain data record of a test helper, mirrors the runner result object
    /// <summary>Stale v12 DB.</summary>
    DbV12: string;  // dl:ok public-field@d015 -- REVIEWED 2026-12-06 DTEST4F: plain data record of a test helper, mirrors the runner result object
    /// <summary>Source of project a.</summary>
    FileA: string;  // dl:ok public-field@31bc -- REVIEWED 2026-12-06 DTEST4F: plain data record of a test helper, mirrors the runner result object
    /// <summary>Which verbs created a ghost.</summary>
    Creators: TList<string>;  // dl:ok public-field@5586 -- REVIEWED 2026-12-06 DTEST4F: plain data record of a test helper, mirrors the runner result object
    /// <summary>Creates the lists.</summary>
    constructor Create;
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
  end;

constructor TWorld.Create;
begin
  inherited Create;
  Creators:= TList<string>.Create;
end;

destructor TWorld.Destroy;
begin
  Creators.Free;
  inherited Destroy;
end;

/// <summary>Verb helper.</summary>
function V(const pN: string; const pA: array of string): TVerb;
begin
  Result.N:= pN;
  Result.A:= nil;
  for var S: string in pA do
    Result.A:= Result.A + [S];
end;

/// <summary>pA followed by pB.</summary>
function Cat(const pA: TArray<string>; const pB: array of string): TArray<string>;
begin
  Result:= pA;
  for var S: string in pB do
    Result:= Result + [S];
end;

/// <summary>Deletes the ghost DBs (the runner's Reset-Ghosts).</summary>
procedure ResetGhosts(pW: TWorld);
begin
  for var G: string in [pW.Ghost, pW.Ghost2] do
    if TFile.Exists(G) then
      TFile.Delete(G);  // dl:ok stat-gated-destructive@f918 -- REVIEWED 2026-12-06 DTEST4F: deletes only a ghost / stale DB inside the twin own scratch folder to reset the fixture, as the runner does
end;

/// <summary>The runner's Run-Verb: ghosts reset before and after, creators recorded.</summary>
function RunVerb(pW: TWorld; const pArgs: TArray<string>; const pLabel: string): TRun;
begin
  ResetGhosts(pW);
  var R: TDLProcResult:= TDLProcess.Run(pW.Exe, pArgs, pW.Fx.P('cwd'), VerbTimeoutMs);
  var Made: string:= '';
  for var G: string in [pW.Ghost, pW.Ghost2] do
    if TFile.Exists(G) then
      Made:= Made + (if Made = '' then '' else '+') + ExtractFileName(G);
  if (Made <> '') and (pLabel <> '') then
    pW.Creators.Add(pLabel + ' -> ' + Made);
  ResetGhosts(pW);
  Result.Code:= (if R.TimedOut then -1 else R.ExitCode);
  Result.Out:= R.StdOut;
  Result.Err:= (if R.TimedOut then '(timed out)' else R.StdErr);
  Result.Ver:= '';
end;

/// <summary>The runner's StdoutIsSilent: no line except blanks and the "(loaded defaults" banner.</summary>
function Silent(const pText: string): Boolean;
begin
  Result:= True;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if (L.Trim <> '') and not L.StartsWith('(loaded defaults') then
      Exit(False);
end;

/// <summary>Both streams.</summary>
function Both(const pR: TRun): string;
begin
  Result:= pR.Out + #10 + pR.Err;
end;

/// <summary>Case-insensitive regex test (PowerShell -match).</summary>
function Mx(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

/// <summary>The runner's Reset-StaleDb: a v12 DB whose files table holds the two source files.</summary>
procedure ResetStale(pW: TWorld);
begin
  for var S: string in [pW.DbV12, pW.DbV12 + '-wal', pW.DbV12 + '-shm'] do
    if TFile.Exists(S) then
      TFile.Delete(S);  // dl:ok stat-gated-destructive@e913 -- REVIEWED 2026-12-06 DTEST4F: deletes only a ghost / stale DB inside the twin own scratch folder to reset the fixture, as the runner does
  var Sql: string:= StaleDdl;
  var I: Integer:= 0;
  for var F: string in [pW.FileA, pW.Fx.P('a\uForm.pas')] do
  begin
    Inc(I);
    var P: string:= TPath.GetFullPath(F).Replace('/', '\');
    if (Length(P) > 1) and (P[2] = ':') then
      P:= UpperCase(P.Substring(0, 1)) + P.Substring(1);
    Sql:= Sql + 'INSERT INTO files(id, path, mtime_unix, sha256, parsed_at, language) VALUES (' + IntToStr(I) + ', ''' + P.Replace('''', '''''') + ''', 0, '''', 0, ''pascal'');';
  end;
  TT4fSqlite.Exec(pW.DbV12, Sql);
end;

/// <summary>The runner's Get-StaleSchemaVersion: 'NONE' without schema_meta, the number otherwise, 'ERR' on an error.</summary>
function StaleVersion(pW: TWorld): string;
begin
  try
    Result:= TT4fSqlite.Scalar(pW.DbV12, 'select value from schema_meta where key=''schema_version''');
    if Result = '' then
      Result:= 'NONE';
  except  // dl:ok bare-except@7572 -- REVIEWED 2026-12-06 DTEST4F: a failed sqlite probe is reported as the runner reports it (ERR); the check then fails by value
    Result:= 'ERR';
  end;
end;

/// <summary>The runner's Run-Stale: the stale DB recreated, then one run.</summary>
function RunStale(pW: TWorld; const pArgs: TArray<string>): TRun;
begin
  ResetStale(pW);
  Result:= RunVerb(pW, pArgs, '');
  Result.Ver:= StaleVersion(pW);
end;

/// <summary>Items joined by a separator.</summary>
function JoinList(pL: TList<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pL.ToArray);
end;

/// <summary>The T8 manifest dir: a .drag-lint.json with one section over src a and the DB's folder as outDir.</summary>
function NewManifestDir(pW: TWorld; const pName, pDb: string): string;
begin
  Result:= pW.Fx.P(pName);
  pW.Fx.Put(pName + '\.drag-lint.json', '{ "indexes": { "outDir": "' + ExtractFileDir(pDb).Replace('\', '\\') + '", "sections": [ { "name": "Only", "db": "' +
    ExtractFileName(pDb) + '", "include": ["' + pW.Fx.P('a').Replace('\', '\\') + '"] } ] } }');
end;

/// <summary>The T8 run: the T8 engine in a directory.</summary>
function RunInDir(const pExe, pDir: string; const pArgs: TArray<string>): TRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, pDir, VerbTimeoutMs);
  Result.Code:= (if R.TimedOut then -1 else R.ExitCode);
  Result.Out:= R.StdOut;
  Result.Err:= (if R.TimedOut then '(timed out)' else R.StdErr);
  Result.Ver:= '';
end;

/// <summary>The two-DB matrix of the missing-DB arms.</summary>
function MissingMatrix(pW: TWorld; const pRules: string): TList<TVerb>;
begin
  Result:= TList<TVerb>.Create;
  Result.AddRange([V('proptree', ['proptree', '--qname', 'uAlpha.TAlphaBase', '--depth', '1']), V('reverse-calltree', ['reverse-calltree', '--qname', 'uAlpha.TAlphaBase.Touch']),
    V('butterfly', ['butterfly', '--qname', 'uAlpha.TAlphaBase.Touch']), V('hover', ['hover', '--qname', 'uAlpha.TAlphaBase']), V('usages', ['usages', '--name', 'Touch']),
    V('typeat', ['typeat', pW.FileA + ':8:15']), V('find-unit', ['find-unit', '--name', 'TBetaThing', '--in', pW.FileA]), V('lint', ['lint', pW.FileA, '--rules-dir', pRules]),
    V('lint-all', ['lint-all', '--rules-dir', pRules]), V('check-ast', ['check-ast', pW.FileA]), V('wiring', ['wiring', '--coverage']), V('exceptions-sync', ['exceptions-sync']),
    V('deps-report', ['deps-report']), V('convert-scaffold', ['convert-scaffold', '--from', 'uAlpha.TAlphaBase', '--to', 'uBeta.TBetaThing']),
    V('query --name', ['query', '--name', 'TAlphaBase']), V('query type-usage', ['query', 'type-usage', '--in', pW.FileA, '--names', 'TAlphaBase'])]);
end;

/// <summary>The stale-schema matrix (argument-complete rows, see the runner's comments).</summary>
function StaleMatrix(pW: TWorld; const pConvRules, pConvBlock, pDummy: string): TList<TVerb>;
begin
  Result:= TList<TVerb>.Create;
  Result.AddRange([V('proptree', ['proptree', '--qname', 'uAlpha.TAlphaBase', '--depth', '1']), V('reverse-calltree', ['reverse-calltree', '--qname', 'uAlpha.TAlphaBase.Touch']),
    V('butterfly', ['butterfly', '--qname', 'uAlpha.TAlphaBase.Touch']), V('find-unit', ['find-unit', '--name', 'TBetaThing', '--in', pW.FileA]),
    V('resolve-uses', ['resolve-uses', '--name', 'TBetaThing', '--in', pW.FileA]), V('query --name', ['query', '--name', 'TAlphaBase']),
    V('query --text', ['query', '--text', 'hello world']), V('query type-usage', ['query', 'type-usage', '--in', pW.FileA, '--names', 'TAlphaBase']),
    V('query unit-usage', ['query', 'unit-usage', '--unit', 'uAlpha', '--in', pW.FileA]),
    V('convert-scaffold', ['convert-scaffold', '--from', 'uAlpha.TAlphaBase', '--to', 'uBeta.TBetaThing']),
    V('convert-validate', ['convert-validate', '--rules', pConvRules, '--from', 'uAlpha.TAlphaBase', '--to', 'uBeta.TBetaThing']),
    V('convert-reemit', ['convert-reemit', '--from-block', pConvBlock, '--rules', pConvRules, '--from', 'uAlpha.TAlphaBase', '--to', 'uBeta.TBetaThing']),
    V('convert-apply', ['convert-apply', '--unit', pW.Fx.P('a\uForm.pas'), '--rules', pConvRules]), V('usages', ['usages', '--name', 'Touch']),
    V('typeat', ['typeat', pW.FileA + ':8:15']), V('deps-report', ['deps-report']), V('uses-report', ['uses-report', '--output', pW.Fx.P('uses.csv')]),
    V('hover', ['hover', '--qname', 'uAlpha.TAlphaBase.Touch']), V('wiring', ['wiring', '--qname', 'uAlpha.TAlphaBase']), V('wiring --coverage', ['wiring', '--coverage']),
    V('impact', ['impact', '--qname', 'uAlpha.TAlphaBase.Touch']), V('slice', ['slice', '--qname', 'uAlpha.TAlphaBase']), V('bench-context', ['bench-context', '--n', '1']),
    V('generate-docs', ['generate-docs', '--qname', 'uAlpha.TAlphaBase.Touch']), V('find-deadcode', ['find-deadcode']),
    V('check-unit', ['check-unit', pW.FileA, '--resolve-uses']), V('cycles', ['cycles']), V('uses-audit', ['uses-audit', pW.FileA]), V('uses-fix sweep', ['uses-fix']),
    V('uses-fix', ['uses-fix', pW.FileA, '--project', pDummy]), V('generate-test', ['generate-test', '--qname', 'uAlpha.TAlphaBase.Touch']), V('check-ast', ['check-ast', pW.FileA]),
    V('find-callees', ['find-callees', '--qname', 'uAlpha.TAlphaBase.Touch']), V('context', ['context', '--task', 'modify uAlpha.TAlphaBase.Touch']),
    V('query find', ['query', 'find', '--no-docs', '--kind', 'class']), V('query typecat', ['query', 'typecat', '--name', 'TAlphaBase']),
    V('surface', ['surface', '--qname', 'uAlpha.TAlphaBase']), V('ambiguous-calls', ['ambiguous-calls']), V('dump-refs', ['dump-refs', pW.FileA]),
    V('doc-drift', ['doc-drift', '--qname', 'uAlpha.TAlphaBase.Touch']), V('dump-call-edges', ['dump-call-edges'])]);
end;

/// <summary>The T5 / P5 / T8 arms: the stale-schema half of the runner.</summary>
procedure StaleArms(pW: TWorld; pRec: TC4Rec; const pDbA, pDbB, pConvRules, pConvBlock: string);
begin
  var Dummy: string:= pW.Fx.P('stub.dproj');
  pW.Fx.Put('stub.dproj', '<Project></Project>');
  var Stale: TList<TVerb>:= StaleMatrix(pW, pConvRules, pConvBlock, Dummy);
  var T5: TList<string>:= TList<string>.Create;
  var T5b: TList<string>:= TList<string>.Create;
  var T5c: TList<string>:= TList<string>.Create;
  var T5d: TList<string>:= TList<string>.Create;
  var P5: TList<string>:= TList<string>.Create;
  var T8: TList<string>:= TList<string>.Create;
  var P8: TList<string>:= TList<string>.Create;
  var Names: TList<string>:= TList<string>.Create;
  try
    var NConv: Integer:= 0;
    var NMig: Integer:= 0;
    for var S: TVerb in Stale do
    begin
      Names.Add(S.N);
      if S.N.StartsWith('convert-') then
        Inc(NConv);
      if (S.N = 'usages') or (S.N = 'typeat') or (S.N = 'deps-report') or (S.N = 'uses-report') then
        Inc(NMig);
    end;
    var MissingAudited: string:= '';
    for var A: string in ['hover', 'wiring', 'wiring --coverage', 'impact', 'slice', 'bench-context', 'generate-docs', 'find-deadcode', 'check-unit', 'cycles',
      'uses-audit', 'uses-fix sweep', 'uses-fix', 'generate-test', 'check-ast'] do
      if not Names.Contains(A) then
        MissingAudited:= MissingAudited + (if MissingAudited = '' then '' else ', ') + A;
    pRec.Add('V the stale matrix covers all four convert-* verbs', NConv = 4, 'a convert verb missing from this matrix stays lenient on stale, silently');  // dl:ok magic-literal@f163 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    pRec.Add('V the stale matrix covers the four migrate-on-read verbs (usages, typeat, deps-report, uses-report)', NMig = 4);  // dl:ok magic-literal@0a25 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
    pRec.Add('V the stale matrix covers all 15 rows of the 2026-09-16 read-verb audit', MissingAudited = '', 'dropped from the matrix: ' + MissingAudited);
    for var S: TVerb in Stale do
    begin
      var R: TRun:= RunStale(pW, Cat(S.A, ['--db', pW.DbV12, '--db', pDbA, '--db', pDbB]));
      if R.Code <> 2 then T5.Add(S.N + '=exit' + IntToStr(R.Code));
      if Mx(R.Out, 'index schema v') then T5b.Add(S.N);
      if not Silent(R.Out) then T5c.Add(S.N);
      if R.Ver <> '12' then T5d.Add(S.N + '->v' + R.Ver);
    end;
    pRec.Add('T5 a stale-schema explicit --db exits 2 on every verb', T5.Count = 0, 'still answered from the remaining stores: ' + JoinList(T5, ', '));
    pRec.Add('T5b the schema line is on STDERR, never stdout', T5b.Count = 0, JoinList(T5b, ', '));
    pRec.Add('T5c stdout carries NO partial answer when a --db is stale', T5c.Count = 0, 'answered anyway on stdout: ' + JoinList(T5c, ', '));
    pRec.Add('T5d a refused run does NOT migrate the stale database', T5d.Count = 0, 'migrated a database it was told to read: ' + JoinList(T5d, ', '));
    for var S: TVerb in Stale do
    begin
      var R: TRun:= RunVerb(pW, Cat(S.A, ['--db', pDbA, '--db', pDbB]), '');
      if R.Code >= 2 then P5.Add(S.N + '=exit' + IntToStr(R.Code));
      if Mx(R.Out, 'index schema v') then P5.Add(S.N + '=spurious-schema-line');
    end;
    pRec.Add('P5 POSITIVE CONTROL the stale matrix verbs still answer on CURRENT --db', P5.Count = 0, 'these broke on good databases: ' + JoinList(P5, ', '));
    // T8: a manifest-resolved list whose EVERY store is stale; a private engine copy without drag-lint.json
    var T8Dir: string:= pW.Fx.P('t8-engine');
    TDirectory.CreateDirectory(T8Dir);
    TFile.Copy(pW.Exe, TPath.Combine(T8Dir, ExtractFileName(pW.Exe)), True);
    for var D: string in TDirectory.GetFiles(ExtractFileDir(pW.Exe), '*.dll') do
      TFile.Copy(D, TPath.Combine(T8Dir, ExtractFileName(D)), True);
    var T8Exe: string:= TPath.Combine(T8Dir, ExtractFileName(pW.Exe));
    var StaleDir: string:= NewManifestDir(pW, 'mf-stale', pW.DbV12);
    var OkDir: string:= NewManifestDir(pW, 'mf-ok', pDbA);
    ResetStale(pW);
    var Rv: TRun:= RunInDir(T8Exe, StaleDir, ['resolve-dbs']);
    var RvDbs: TList<string>:= TList<string>.Create;
    try
      for var L: string in Rv.Out.Replace(#13#10, #10).Split([#10]) do
        if L.Trim.EndsWith('.sqlite', True) then
          RvDbs.Add(L.Trim);
      pRec.Add('V8 CONTROL the T8 engine resolves the local manifest''s list ONLY (v12.sqlite)', (RvDbs.Count = 1) and SameText(RvDbs[0], pW.DbV12), JoinList(RvDbs, '; '));
    finally
      RvDbs.Free;
    end;
    for var CaseNo: Integer:= 0 to 1 do
    begin
      var A: TArray<string>;
      if CaseNo = 0 then  // dl:ok ifthen-to-if-expression@af5c -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
        A:= ['query', 'find-callers', '--name', 'Touch']
      else
        A:= ['query', '--name', 'TAlphaBase'];
      var Lbl: string:= string.Join(' ', A);
      ResetStale(pW);
      var R: TRun:= RunInDir(T8Exe, StaleDir, A);
      if R.Code <> 2 then
        T8.Add(Lbl + '=exit' + IntToStr(R.Code))
      else if not Mx(R.Err, 'OLD SCHEMA') then
        T8.Add(Lbl + '=no-reason-on-stderr');
      var G: TRun:= RunInDir(T8Exe, OkDir, A);
      if G.Code >= 2 then
        P8.Add(Lbl + '=exit' + IntToStr(G.Code));
    end;
    pRec.Add('T8 a manifest list whose every store is stale exits 2, not an empty-answer 1', T8.Count = 0, 'answered ''nothing'' as if the index were empty: ' + JoinList(T8, ', '));
    pRec.Add('P8 POSITIVE CONTROL the same manifest shape over a CURRENT db still answers', P8.Count = 0, 'the manifest fixture itself is broken: ' + JoinList(P8, ', '));
  finally
    Names.Free; P8.Free; T8.Free; P5.Free; T5d.Free; T5c.Free; T5b.Free; T5.Free; Stale.Free;  // dl:ok multiple-statements-per-line@efa3 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
  end;
end;

procedure TDLT4fs1ExplicitDbStrictTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var W: TWorld:= TWorld.Create;
  try
    W.Fx:= TC4Fx.Create('t4fs1-edb');  // dl:ok create-inside-try@62dc -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
    W.Exe:= TT3.HermeticExe;
    TDirectory.CreateDirectory(W.Fx.P('cwd'));
    W.Fx.Put('a\uAlpha.pas', AlphaSrc);
    W.Fx.Put('b\uBeta.pas', BetaSrc);
    W.Fx.Put('a\uForm.pas', FormSrc);
    W.Fx.Put('a\uForm.dfm', FormDfm);
    var DbA: string:= W.Fx.P('a.sqlite');
    var DbB: string:= W.Fx.P('b.sqlite');
    W.Ghost:= W.Fx.P('ghost.sqlite');
    W.Ghost2:= W.Fx.P('ghost2.sqlite');
    W.DbV12:= W.Fx.P('v12.sqlite');
    W.FileA:= W.Fx.P('a\uAlpha.pas');
    var ConvRules: string:= W.Fx.P('rules.txt');
    var ConvBlock: string:= W.Fx.P('block.txt');
    W.Fx.Put('rules.txt', '#convert TAlphaBase -> TBetaThing, uBeta'#10);
    W.Fx.Put('block.txt', 'object alpha1: TAlphaBase'#10'  Tag = 1'#10'end'#10);
    TDLProcess.Run(W.Exe, ['index', W.Fx.P('a'), '--db', TT4fDb.Guard(DbA)], W.Fx.P('cwd'));
    TDLProcess.Run(W.Exe, ['index', W.Fx.P('b'), '--db', TT4fDb.Guard(DbB)], W.Fx.P('cwd'));
    var Matrix: TList<TVerb>:= MissingMatrix(W, TDLPaths.Repo('rules'));
    var T1: TList<string>:= TList<string>.Create;
    var T2: TList<string>:= TList<string>.Create;
    var T3: TList<string>:= TList<string>.Create;
    var T4: TList<string>:= TList<string>.Create;
    var Broken: TList<string>:= TList<string>.Create;
    try
      FRec.Add('V the verb matrix is populated', Matrix.Count >= 15, 'only ' + IntToStr(Matrix.Count) + ' verb(s)');  // dl:ok magic-literal@4251 -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
      for var M: TVerb in Matrix do
      begin
        var R: TRun:= RunVerb(W, Cat(M.A, ['--db', DbA, '--db', DbB]), '');
        if R.Code >= 2 then
          Broken.Add(M.N + ' (exit ' + IntToStr(R.Code) + ')');
      end;
      FRec.Add('P1 POSITIVE CONTROL every verb answers with two GOOD --db', Broken.Count = 0, 'these did not work even with valid databases: ' + JoinList(Broken, ' | '));
      var Quiet: TRun:= RunVerb(W, ['proptree', '--qname', 'uAlpha.TAlphaBase', '--depth', '1', '--db', DbA, '--db', DbB], '');
      FRec.Add('P3 POSITIVE CONTROL two good --db produce NO "does not exist" line', not Mx(Quiet.Err, 'does not exist') and not Mx(Quiet.Out, 'does not exist'),
        'the error fires when nothing is wrong');
      for var M: TVerb in Matrix do
      begin
        var R: TRun:= RunVerb(W, Cat(M.A, ['--db', DbA, '--db', W.Ghost]), M.N);
        if R.Code <> 2 then
          T1.Add(M.N + '=exit' + IntToStr(R.Code));
        var BothText: string:= Both(R);
        if not Mx(BothText, 'ghost\.sqlite') or not Mx(BothText, '#2 of 2') then
          T2.Add(M.N + '[' + (if Mx(BothText, 'ghost\.sqlite') then 'no-ordinal' else 'unnamed') + ']');
        if not Silent(R.Out) then
          T3.Add(M.N);
      end;
      FRec.Add('T1 a missing explicit --db exits 2 on every verb', T1.Count = 0, 'still not 2: ' + JoinList(T1, ', '));
      FRec.Add('T2 the message names the ghost path AND its ordinal (#2 of 2)', T2.Count = 0, 'incomplete message: ' + JoinList(T2, ', '));
      FRec.Add('T3 stdout carries NO partial answer when a --db is missing', T3.Count = 0, 'answered anyway on stdout: ' + JoinList(T3, ', '));
      for var M: TVerb in Matrix do
      begin
        var R: TRun:= RunVerb(W, Cat(M.A, ['--db', W.Ghost]), M.N);
        if (R.Code <> 2) or not Mx(R.Out + R.Err, '#1 of 1') then
          T4.Add(M.N + '=exit' + IntToStr(R.Code));
      end;
      FRec.Add('T4 a single missing --db exits 2 and says "#1 of 1"', T4.Count = 0, 'degraded silently or mis-numbered: ' + JoinList(T4, ', '));
      var First: TRun:= RunVerb(W, ['proptree', '--qname', 'uAlpha.TAlphaBase', '--db', W.Ghost, '--db', DbA], '');
      var Last: TRun:= RunVerb(W, ['proptree', '--qname', 'uAlpha.TAlphaBase', '--db', DbA, '--db', W.Ghost], '');
      FRec.Add('T6 the ordinal tracks the position in the argument list', Mx(First.Out + First.Err, '#1 of 2') and Mx(Last.Out + Last.Err, '#2 of 2'));
      var Two: TRun:= RunVerb(W, ['proptree', '--qname', 'uAlpha.TAlphaBase', '--db', W.Ghost, '--db', W.Ghost2], '');
      FRec.Add('T7 two missing --db name BOTH (one run, not two)', Mx(Two.Out + Two.Err, 'ghost\.sqlite') and Mx(Two.Out + Two.Err, 'ghost2\.sqlite'),
        'only the first missing path was reported');
      FRec.Add('V no verb CREATED the database it was told did not exist', W.Creators.Count = 0, 'these manufactured an empty index from a typo: ' + JoinList(W.Creators, ', '));
      var NoDb: TRun:= RunVerb(W, ['proptree', '--qname', 'uAlpha.TAlphaBase', '--depth', '1'], '');
      FRec.Add('P2 POSITIVE CONTROL a run with NO --db is not hit by the new error', not Mx(NoDb.Err, 'does not exist:') and not Mx(NoDb.Out, 'does not exist:'),
        'got exit ' + IntToStr(NoDb.Code));
      ResetStale(W);
      var HaveSqlite: Boolean:= TFile.Exists(W.DbV12) and (StaleVersion(W) = '12');
      FRec.Add('V the stale-schema fixture is really at v12 (sqlite3.dll available)', HaveSqlite, 'no usable sqlite3.dll');
      FRec.Add('V the stale fixture CONTAINS the source files (membership probe must say yes)', TT4fSqlite.Scalar(W.DbV12, 'select count(*) from files') = '2',
        'an empty stale index is skipped as ''not mine'' before the schema is ever checked');
      if HaveSqlite then
        StaleArms(W, FRec, DbA, DbB, ConvRules, ConvBlock);
    finally
      Broken.Free; T4.Free; T3.Free; T2.Free; T1.Free; Matrix.Free;  // dl:ok multiple-statements-per-line@c0cb -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
    end;
  finally
    W.Fx.Free;
    W.Free;
  end;
end;

procedure TDLT4fs1ExplicitDbStrictTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1ExplicitDbStrictTest.T1ExplicitDbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExplicitDbCheck', ['V the verb matrix is populated', 'P1 POSITIVE CONTROL every verb answers with two GOOD --db',
    'P3 POSITIVE CONTROL two good --db produce NO "does not exist" line', 'T1 a missing explicit --db exits 2 on every verb',
    'T2 the message names the ghost path AND its ordinal (#2 of 2)', 'T3 stdout carries NO partial answer when a --db is missing',
    'T4 a single missing --db exits 2 and says "#1 of 1"', 'T6 the ordinal tracks the position in the argument list', 'T7 two missing --db name BOTH (one run, not two)',
    'V no verb CREATED the database it was told did not exist', 'P2 POSITIVE CONTROL a run with NO --db is not hit by the new error',
    'V the stale-schema fixture is really at v12 (sqlite3.dll available)', 'V the stale fixture CONTAINS the source files (membership probe must say yes)',
    'V the stale matrix covers all four convert-* verbs', 'V the stale matrix covers the four migrate-on-read verbs (usages, typeat, deps-report, uses-report)',
    'V the stale matrix covers all 15 rows of the 2026-09-16 read-verb audit', 'T5 a stale-schema explicit --db exits 2 on every verb',
    'T5b the schema line is on STDERR, never stdout', 'T5c stdout carries NO partial answer when a --db is stale', 'T5d a refused run does NOT migrate the stale database',
    'P5 POSITIVE CONTROL the stale matrix verbs still answer on CURRENT --db', 'V8 CONTROL the T8 engine resolves the local manifest''s list ONLY (v12.sqlite)',
    'T8 a manifest list whose every store is stale exits 2, not an empty-answer 1', 'P8 POSITIVE CONTROL the same manifest shape over a CURRENT db still answers']);
  TDUnitX.RegisterTestFixture(TDLT4fs1ExplicitDbStrictTest);

end.
