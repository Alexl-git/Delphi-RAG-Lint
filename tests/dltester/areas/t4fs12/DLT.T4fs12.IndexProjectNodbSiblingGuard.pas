unit DLT.T4fs12.IndexProjectNodbSiblingGuard;

/// <summary>Twin of run_index_project_nodb_sibling_guard.ps1 (spec 2026-09-29 filed-defects-map s.1): `index --project X.dpr` with NO --db writes ONLY to X's own database, never to another project's. The rule (owner ruling 2026-08-13: the authoritative set is the platform library plus the project's OWN DB): a --project run's DB is (1) an explicit --db, else (2) the exact manifest owner of the project file, else (3) &lt;project dir&gt;\_D-RAG\&lt;base&gt;.sqlite; two sections claiming the project REFUSE. Sections 0 (isolation proof), 1-4 (index), 5 (read verbs), 6 / 6b / 6c / 6d (purge-locals, exceptions-sync, wiring, positional project files, the config db key) and 7 (refresh-findings / compile-check, which need a working dcc) are asserted with the runner's size+mtime stamps.</summary>
/// <remarks>Twin of run_index_project_nodb_sibling_guard.ps1. All 56 checks of the runner, same order, same arms and conditions. The runner's "ISOLATION IS PART OF THE TEST" is kept: two engine COPIES with their own drag-lint.json in the scratch folder, a working directory under the scratch folder, and no write verb runs when the proof fails (the later checks then never run and fail). The stamp of the real Micronite2027.sqlite is read from the file attributes only (never opened). The runner's `sql --json` reader is the engine's own verb. Section 7 spawns the engine's compile-check, which spawns the real dcc. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_project_nodb_sibling_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12IndexProjectNodbSiblingGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexProjectNodbSiblingGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs12.Common;

const
  Micronite = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite';  // dl:ok hardcoded-absolute-path@44d7 -- REVIEWED 2026-12-09 DTEST4F: the runner's own path default; only existence-tested or copied, never opened by an engine
  CompileTimeoutMs = 300000;
  IdIso1 = 'resolve-dbs names only paths under the temp root, loads no global defaults, and resolves Hello to the fixture DB';
  IdIso2 = 'eng2: resolve-dbs names only temp-root paths, and sees ITS manifest (Hello2 claimed twice)';
  IdFix = 'fixture: library-Win64.sqlite and FolderSec.sqlite exist';
  IdFixLib = 'fixture: the Library SECTION resolves to library-Win64.sqlite';
  Id1A = 'Hello3 (registered, not yet indexed) -> Database: names its section DB';
  Id1B = 'Hello3.sqlite was created';
  Id1C = 'nothing was created under <cwd>\_D-RAG';
  Id2A = 'Hello (registered) -> Database: names the section DB';
  Id2B = 'Hello.sqlite holds Hello.dpr (the snapshot is not vacuous)';
  Id3A = 'index --project Hello2 exits 0';
  Id3B = 'Database: names Hello2.sqlite (the project''s own _D-RAG DB)';
  Id3C = 'Hello2.sqlite exists';
  Id3D = 'Hello2.sqlite holds Hello2.dpr';
  Id3E = 'Hello.sqlite file list is UNCHANGED';
  Id3F = 'Hello.sqlite does not hold Hello2.dpr';
  Id3G = 'Hello.sqlite size+mtime unchanged';
  Id3H = 'Hello3.sqlite size+mtime unchanged';
  Id4A = 'index --project refuses (non-zero exit)';
  Id4B = 'the refusal names BOTH claiming sections';
  Id4C = 'no Database: line was printed (nothing was opened)';
  Id4D = 'Hello2.sqlite untouched by the refused run';
  Id4E = 'Hello.sqlite untouched by the refused run';
  Id5A = 'control: query --project Hello (registered) answers from Hello.sqlite';
  Id5B = 'query --project Hello2 (unregistered, own DB exists) answers from its own DB';
  Id5C = 'control: query --project Hello finds HelloOnlyProc (it is in Hello.sqlite)';
  Id5D = 'query --project Hello2 does NOT find HelloOnlyProc (sibling Hello.sqlite is not read)';
  Id5E = 'control: query --project Hello2 DOES find LibOnlyProc (the platform library stays in the set)';
  Id5F = 'query --project Hello4 (unregistered, never indexed) does NOT answer from a sibling DB';
  Id5G = 'and it SAYS no index owns the project';
  Id5H = 'lint-all --project Hello4 refuses rather than linting against a sibling DB';
  Id5I = 'no DB was created for Hello4 by a read verb';
  Id5J = 'Hello.sqlite size+mtime unchanged by the read verbs';
  Id6A = 'purge-locals --project Hello (no --db) refuses';
  Id6B = 'Hello.sqlite size+mtime unchanged by purge-locals';
  Id6bA = 'exceptions-sync --project Hello4 --apply (no --db) refuses, naming --db';
  Id6bB = 'no exceptions unit was written anywhere';
  Id6bC = 'library-Win64.sqlite untouched';
  Id6bD = 'wiring --project Hello4 (no --db) refuses rather than reading the library as the project';
  Id6cA = 'positional Hello5 (unregistered) -> its own _D-RAG DB';
  Id6cB = 'positional Orphan.dpr under a FOLDER section -> its own _D-RAG DB, not the section''s';
  Id6cC = 'FolderSec.sqlite untouched by the positional project index';
  Id6cD = 'Hello.sqlite untouched by the positional unregistered runs';
  Id6cE = 'positional Hello.dpr (registered) -> the section DB (ExpandSectionDb), not eng\Hello.sqlite';
  Id6cF = 'no eng\Hello.sqlite (the dead OutDir name) was created';
  Id6dA = 'index --project Hello2 from a folder with .drag-lint.json {db: x.sqlite} writes x.sqlite';
  Id6dB = 'Hello2.sqlite untouched when the config names another db';
  Id6dC = 'a SIBLING folder''s config db is ignored with a warning (4b-1) -> Hello2''s own DB';
  Id6dD = 'control: a command-line --db REPLACES the config db';
  Id7A = 'refresh-findings --project Hello2 (no --db) resolved a DB (not the usage/no-db exit 2)';
  Id7B = 'refresh-findings left Hello.sqlite alone';
  Id7C = 'compile-check --project Hello2 (unregistered) compiled and caches into its own DB (no skip warning)';
  Id7D = 'compile-check <unit> with no project does not cache through a FOLDER match, and says so';
  Id7E = 'compile-check left Hello.sqlite alone';
  Id7F = 'compile-check proj\uGreet.pas: finding paths are real files, no repeated directory';
  Id7G = 'control: compile-check <registered .dpr> compiled, cached into Hello.sqlite, and printed no skip warning';
  IdMicro = 'Micronite2027.sqlite size+mtime unchanged';
  NoIndex = 'no drag-lint index found';
  NoSkip = 'no database resolved for this target';
  Apps: array[0..4] of string = ('Hello', 'Hello2', 'Hello3', 'Hello4', 'Hello5');

type
  TRun = record
    Code: Integer;
    Text: string;
    Out: string;
  end;

  /// <summary>One script run: the scratch layout, the two engine copies and the recorder.</summary>
  TSibling = class  // dl:ok high-response@b593 -- REVIEWED 2026-12-09 DTEST4F: one runner script transcribed check for check
  strict private
    FRec: TC4Rec;
    FRoot, FEng, FProj, FFold, FLib, FCfg: string;
    FExe1, FExe2: string;
    FHelloDb, FHello2Db, FHello3Db, FHello4Db, FHello5Db, FOrphanDb, FFolderDb, FLibDb, FCfgDb: string;
    FHelloStamp, FHello2Stamp, FHello3Stamp, FLibStamp, FFolderStamp: string;  // dl:ok field-could-be-local@4e4c -- REVIEWED 2026-12-09 DTEST4F: runner script state class fields mirror runner script variables
    FHelloFiles: TArray<string>;  // dl:ok field-could-be-local@7d94 -- REVIEWED 2026-12-09 DTEST4F: runner script state class fields mirror runner script variables
    function Eng(const pExe, pCwd: string; const pArgs: array of string; pTimeoutMs: Cardinal = DefaultTimeoutMs): TRun;
    function DbLine(const pText: string): string;
    function FilePaths(const pDb: string): TArray<string>;
    function CountMatch(const pPaths: TArray<string>; const pRx: string): Integer;
    function Same(const pA, pB: string): Boolean;
    procedure WriteFixture;
    function Isolation: Boolean;
    procedure RunIndexSections;
    procedure RunReadSection;
    procedure RunWriteVerbs;
    procedure RunPositional;
    procedure RunConfigDb;
    procedure RunCompileSection;
    procedure Put(const pPath, pText: string);
  public
    /// <summary>Binds the run to a scratch fixture and a recorder.</summary>
    /// <param name="pFx">The scratch fixture (not owned).</param>
    /// <param name="pRec">The recorder (not owned).</param>
    constructor Create(pFx: TC4Fx; pRec: TC4Rec);
    /// <summary>The runner's script body, check for check.</summary>
    procedure Run;
  end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function Crlf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10).Replace(#10, #13#10);
end;

function JEsc(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

constructor TSibling.Create(pFx: TC4Fx; pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FRoot:= pFx.Work;
  FEng:= pFx.P('eng');
  FProj:= pFx.P('proj');
  FFold:= pFx.P('fold');
  FLib:= pFx.P('lib');
  FCfg:= pFx.P('cfg');
  FHelloDb:= TT4fDb.Guard(TPath.Combine(FProj, '_D-RAG\Hello.sqlite'));
  FHello2Db:= TT4fDb.Guard(TPath.Combine(FProj, '_D-RAG\Hello2.sqlite'));
  FHello3Db:= TT4fDb.Guard(TPath.Combine(FProj, '_D-RAG\Hello3.sqlite'));
  FHello4Db:= TT4fDb.Guard(TPath.Combine(FProj, '_D-RAG\Hello4.sqlite'));
  FHello5Db:= TT4fDb.Guard(TPath.Combine(FProj, '_D-RAG\Hello5.sqlite'));
  FOrphanDb:= TT4fDb.Guard(TPath.Combine(FFold, '_D-RAG\Orphan.sqlite'));
  FFolderDb:= TT4fDb.Guard(TPath.Combine(FEng, 'FolderSec.sqlite'));
  FLibDb:= TT4fDb.Guard(TPath.Combine(FEng, 'library-Win64.sqlite'));
  FCfgDb:= TT4fDb.Guard(TPath.Combine(FRoot, 'x.sqlite'));
end;

procedure TSibling.Put(const pPath, pText: string);  // dl:ok method-could-be-static@69e2 -- REVIEWED 2026-12-09 DTEST4F: runner script state class: methods mirror runner functions
begin
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  TFile.WriteAllText(pPath, Crlf(pText), TEncoding.ASCII);
end;

function TSibling.Eng(const pExe, pCwd: string; const pArgs: array of string; pTimeoutMs: Cardinal): TRun;  // dl:ok method-could-be-static@4eb2 -- REVIEWED 2026-12-09 DTEST4F: runner script state class: methods mirror runner functions
begin
  var R: TDLProcResult:= TT4s12.Go(pExe, pCwd, pArgs, pTimeoutMs);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Text:= (if R.TimedOut then 'TIMEOUT' else R.StdOut + #10 + R.StdErr);
end;

function TSibling.DbLine(const pText: string): string;  // dl:ok method-could-be-static@0f40 -- REVIEWED 2026-12-09 DTEST4F: runner script state class: methods mirror runner functions
begin
  Result:= '';
  for var L: string in pText.Replace(#13, '').Split([#10]) do
    if TRegEx.IsMatch(L, '^Database:\s', [roIgnoreCase]) then
      Exit(TRegEx.Replace(L, '^Database:\s*', '', [roIgnoreCase]).Trim);
end;

function TSibling.FilePaths(const pDb: string): TArray<string>;
begin
  Result:= nil;
  var R: TRun:= Eng(FExe1, FRoot, ['sql', '--query', 'select path from files order by path', '--db', pDb, '--json']);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.Out.Trim);
  try
    if J is not TJSONObject then
      Exit;
    var Ix: Integer:= -1;
    var Cols: TArray<TJSONObject>:= C4Objs(J, 'columns');
    for var I: Integer:= 0 to High(Cols) do
      if C4Str(Cols[I], 'name') = 'path' then
        Ix:= I;
    var Rows: TJSONValue:= J.FindValue('rows');
    if (Ix < 0) or (Rows is not TJSONArray) then
      Exit;
    for var Row: TJSONValue in TJSONArray(Rows) do
      if (Row is TJSONArray) and (TJSONArray(Row).Count > Ix) then
        Result:= Result + [TJSONArray(Row).Items[Ix].Value];
  finally
    J.Free;
  end;
end;

function TSibling.CountMatch(const pPaths: TArray<string>; const pRx: string): Integer;  // dl:ok method-could-be-static@ded0 -- REVIEWED 2026-12-09 DTEST4F: runner script state class: methods mirror runner functions
begin
  Result:= 0;
  for var P: string in pPaths do
    if Rx(P, pRx) then
      Inc(Result);
end;

function TSibling.Same(const pA, pB: string): Boolean;
begin
  Result:= TT4s12.SamePath(pA, pB, FRoot);
end;

procedure TSibling.WriteFixture;
begin
  for var D: string in [FEng, FProj, FFold, FLib, FCfg] do
    TDirectory.CreateDirectory(D);
  FExe1:= TT4s12.EngineCopy(FEng);
  var Eng2: string:= TPath.Combine(FRoot, 'eng2');
  FExe2:= TT4s12.EngineCopy(Eng2);
  TT4s12.WriteManifest(FEng, '{ "settings": { "defaultPlatform": "Win64", "maxJobs": 1 }, "indexes": { "sections": ['#10 +
    '  { "name": "Hello", "include": ["..\\proj\\Hello.dpr"] },'#10 +
    '  { "name": "Hello3", "include": ["..\\proj\\Hello3.dpr"] },'#10 +
    '  { "name": "FolderSec", "include": ["..\\fold"] },'#10 +
    '  { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win64"] } ] } }'#10);
  TT4s12.WriteManifest(Eng2, '{ "settings": { "defaultPlatform": "Win64", "maxJobs": 1 }, "indexes": { "sections": ['#10 +
    '  { "name": "Hello", "include": ["..\\proj\\Hello.dpr"] },'#10 +
    '  { "name": "Hello2", "include": ["..\\proj\\Hello2.dpr"] },'#10 +
    '  { "name": "Hello2a", "include": ["..\\proj\\Hello2.dpr"] } ] } }'#10);
  Put(TPath.Combine(FProj, 'uGreet.pas'), 'unit uGreet;'#10#10'interface'#10#10'procedure SayHello;'#10#10'implementation'#10#10'procedure SayHello;'#10'var'#10'  Unused: Integer;'#10'begin'#10'end;'#10#10'end.');
  Put(TPath.Combine(FProj, 'uHelloOnly.pas'), 'unit uHelloOnly;'#10#10'interface'#10#10'procedure HelloOnlyProc;'#10#10'implementation'#10#10'procedure HelloOnlyProc;'#10'begin'#10'end;'#10#10'end.');
  for var App: string in Apps do
    Put(TPath.Combine(FProj, App + '.dpr'), 'program ' + App + ';'#10#10'uses'#10'  uGreet in ''uGreet.pas''' +
      (if App = 'Hello' then ','#13#10'  uHelloOnly in ''uHelloOnly.pas''' else '') + ';'#10#10'begin'#10'  SayHello;'#10'end.');
  Put(TPath.Combine(FFold, 'uOrph.pas'), 'unit uOrph;'#10#10'interface'#10#10'procedure OrphProc;'#10#10'implementation'#10#10'procedure OrphProc;'#10'begin'#10'end;'#10#10'end.');
  Put(TPath.Combine(FFold, 'Orphan.dpr'), 'program Orphan;'#10#10'uses'#10'  uOrph in ''uOrph.pas'';'#10#10'begin'#10'  OrphProc;'#10'end.');
  Put(TPath.Combine(FLib, 'uLibDecoy.pas'), 'unit uLibDecoy;'#10#10'interface'#10#10'uses'#10'  System.SysUtils;'#10#10'procedure LibOnlyProc;'#10#10'implementation'#10#10 +
    'procedure LibOnlyProc;'#10'begin'#10'  raise Exception.Create(''library decoy message'');'#10'end;'#10#10'end.');
  // An exceptions config at the fixture root, so exceptions-sync would really WRITE if it picked a store
  Put(TPath.Combine(FRoot, 'drag-lint-lint.json'), '{ "exceptions": {} }');
end;

function TSibling.Isolation: Boolean;
begin
  var RdAll: TRun:= Eng(FExe1, FRoot, ['resolve-dbs', '--platform', 'win64']);
  var RdProj: TRun:= Eng(FExe1, FRoot, ['resolve-dbs', '--project', 'proj\Hello.dpr']);
  var Foreign: Integer:= 0;
  var Lines: TArray<string>:= (RdAll.Text + #10 + RdProj.Text).Replace(#13, '').Split([#10]);
  for var L: string in Lines do
    if TRegEx.IsMatch(L, '[A-Za-z]:\\') and (not Rx(L, TRegEx.Escape(FRoot))) then
      Inc(Foreign);
  var First: string:= '';
  for var L: string in RdProj.Text.Replace(#13, '').Split([#10]) do
    if (First = '') and Rx(L.Trim, '\.sqlite$') then
      First:= L.Trim;
  var Isolated: Boolean:= (Foreign = 0) and (not Rx(RdAll.Text, 'loaded defaults from')) and Same(First, FHelloDb);
  FRec.Add(IdIso1, Isolated, 'foreign=' + Foreign.ToString + ' project=[' + RdProj.Text.Trim + ']');
  var Rd2All: TRun:= Eng(FExe2, FRoot, ['resolve-dbs', '--platform', 'win64']);
  var Rd2Proj: TRun:= Eng(FExe2, FRoot, ['resolve-dbs', '--project', 'proj\Hello2.dpr']);
  var Foreign2: Integer:= 0;
  for var L: string in (Rd2All.Text + #10 + Rd2Proj.Text).Replace(#13, '').Split([#10]) do
    if TRegEx.IsMatch(L, '[A-Za-z]:\\') and (not Rx(L, TRegEx.Escape(FRoot))) then
      Inc(Foreign2);
  var Isolated2: Boolean:= (Foreign2 = 0) and (not Rx(Rd2All.Text, 'loaded defaults from')) and (Rd2Proj.Code <> 0) and Rx(Rd2Proj.Text, 'section: Hello2a');
  FRec.Add(IdIso2, Isolated2, 'foreign=' + Foreign2.ToString + ' project=[' + Rd2Proj.Text.Trim + ']');
  Result:= Isolated and Isolated2;
end;

procedure TSibling.RunIndexSections;
begin
  // fixture DBs built with an EXPLICIT --db: the "platform library" and the FOLDER section's DB
  Eng(FExe1, FRoot, ['index', FLib, '--db', FLibDb]);
  Eng(FExe1, FRoot, ['index', FFold, '--db', FFolderDb]);
  FRec.Add(IdFix, TFile.Exists(FLibDb) and TFile.Exists(FFolderDb), FLibDb);
  var RdLib: TRun:= Eng(FExe1, FRoot, ['resolve-dbs', '--platform', 'win64']);
  FRec.Add(IdFixLib, Rx(RdLib.Text, TRegEx.Escape(FLibDb)), RdLib.Text.Trim);
  FLibStamp:= TT4s12.Stamp(FLibDb);
  FFolderStamp:= TT4s12.Stamp(FFolderDb);

  // 1) a REGISTERED project indexed for the first time with no --db
  var R3: TRun:= Eng(FExe1, FRoot, ['index', '--project', 'proj\Hello3.dpr']);
  var Db3: string:= DbLine(R3.Text);
  FRec.Add(Id1A, Same(Db3, FHello3Db), 'exit=' + R3.Code.ToString + ' Database=[' + Db3 + ']');
  FRec.Add(Id1B, TFile.Exists(FHello3Db), FHello3Db);
  FRec.Add(Id1C, not TDirectory.Exists(TPath.Combine(FRoot, '_D-RAG')), TPath.Combine(FRoot, '_D-RAG'));

  // 2) POSITIVE CONTROL: a registered project that already has its DB re-indexes into it with no --db
  Eng(FExe1, FRoot, ['index', '--project', 'proj\Hello.dpr', '--db', FHelloDb]);
  var R1: TRun:= Eng(FExe1, FRoot, ['index', '--project', 'proj\Hello.dpr']);
  var Db1: string:= DbLine(R1.Text);
  FRec.Add(Id2A, Same(Db1, FHelloDb), 'exit=' + R1.Code.ToString + ' Database=[' + Db1 + ']');
  FHelloFiles:= FilePaths(FHelloDb);
  FRec.Add(Id2B, CountMatch(FHelloFiles, '\\hello\.dpr$') = 1, string.Join(',', FHelloFiles));  // dl:ok hardcoded-absolute-path@7ca2 -- REVIEWED 2026-12-09 DTEST4F: the runner's own path default; only existence-tested or copied, never opened by an engine
  FHelloStamp:= TT4s12.Stamp(FHelloDb);
  FHello3Stamp:= TT4s12.Stamp(FHello3Db);

  // 3) THE DEFECT: an UNREGISTERED project, no --db
  var R2: TRun:= Eng(FExe1, FRoot, ['index', '--project', 'proj\Hello2.dpr']);
  var Db2: string:= DbLine(R2.Text);
  FRec.Add(Id3A, R2.Code = 0, 'exit=' + R2.Code.ToString);
  FRec.Add(Id3B, Same(Db2, FHello2Db), 'Database=[' + Db2 + ']');
  FRec.Add(Id3C, TFile.Exists(FHello2Db), FHello2Db);
  var H2Files: TArray<string>:= nil;
  if TFile.Exists(FHello2Db) then
    H2Files:= FilePaths(FHello2Db);
  FRec.Add(Id3D, CountMatch(H2Files, '\\hello2\.dpr$') = 1, string.Join(',', H2Files));  // dl:ok hardcoded-absolute-path@db5b -- REVIEWED 2026-12-09 DTEST4F: the runner's own path default; only existence-tested or copied, never opened by an engine
  var After: TArray<string>:= FilePaths(FHelloDb);
  FRec.Add(Id3E, string.Join('|', FHelloFiles) = string.Join('|', After), 'before=[' + string.Join(',', FHelloFiles) + '] after=[' + string.Join(',', After) + ']');
  FRec.Add(Id3F, CountMatch(After, '\\hello2\.dpr$') = 0, string.Join(',', After));  // dl:ok hardcoded-absolute-path@fea5 -- REVIEWED 2026-12-09 DTEST4F: the runner's own path default; only existence-tested or copied, never opened by an engine
  FRec.Add(Id3G, FHelloStamp = TT4s12.Stamp(FHelloDb), FHelloStamp + ' -> ' + TT4s12.Stamp(FHelloDb));
  FRec.Add(Id3H, FHello3Stamp = TT4s12.Stamp(FHello3Db), FHello3Stamp + ' -> ' + TT4s12.Stamp(FHello3Db));

  // 4) AMBIGUITY: two sections claim Hello2.dpr -> refuse, naming both
  FHello2Stamp:= TT4s12.Stamp(FHello2Db);
  var Ra: TRun:= Eng(FExe2, FRoot, ['index', '--project', 'proj\Hello2.dpr']);
  FRec.Add(Id4A, Ra.Code <> 0, 'exit=' + Ra.Code.ToString);
  FRec.Add(Id4B, Rx(Ra.Text, '(?m)section:\s*Hello2\s*$') and Rx(Ra.Text, '(?m)section:\s*Hello2a\s*$'), Ra.Text.Trim);
  FRec.Add(Id4C, DbLine(Ra.Text) = '', DbLine(Ra.Text));
  FRec.Add(Id4D, FHello2Stamp = TT4s12.Stamp(FHello2Db), FHello2Stamp + ' -> ' + TT4s12.Stamp(FHello2Db));
  FRec.Add(Id4E, FHelloStamp = TT4s12.Stamp(FHelloDb), FHelloStamp);
end;

procedure TSibling.RunReadSection;
begin
  var Qc: TRun:= Eng(FExe1, FRoot, ['query', '--name', 'SayHello', '--project', 'proj\Hello.dpr']);
  FRec.Add(Id5A, Rx(Qc.Text, 'uGreet\.SayHello'), Qc.Text.Trim);
  var Qo: TRun:= Eng(FExe1, FRoot, ['query', '--name', 'SayHello', '--project', 'proj\Hello2.dpr']);
  FRec.Add(Id5B, Rx(Qo.Text, 'uGreet\.SayHello'), Qo.Text.Trim);
  // OWN vs SIBLING: HelloOnlyProc lives only in Hello.sqlite
  var Qhc: TRun:= Eng(FExe1, FRoot, ['query', '--name', 'HelloOnlyProc', '--project', 'proj\Hello.dpr']);
  FRec.Add(Id5C, Rx(Qhc.Text, 'uHelloOnly\.HelloOnlyProc'), Qhc.Text.Trim);
  var Qhs: TRun:= Eng(FExe1, FRoot, ['query', '--name', 'HelloOnlyProc', '--project', 'proj\Hello2.dpr']);
  FRec.Add(Id5D, not Rx(Qhs.Text, 'uHelloOnly\.HelloOnlyProc'), Qhs.Text.Trim);
  var Qlib: TRun:= Eng(FExe1, FRoot, ['query', '--name', 'LibOnlyProc', '--project', 'proj\Hello2.dpr']);
  FRec.Add(Id5E, Rx(Qlib.Text, 'uLibDecoy\.LibOnlyProc'), Qlib.Text.Trim);
  var Q4: TRun:= Eng(FExe1, FRoot, ['query', '--name', 'SayHello', '--project', 'proj\Hello4.dpr']);
  FRec.Add(Id5F, not Rx(Q4.Text, 'uGreet\.SayHello'), Q4.Text.Trim);
  FRec.Add(Id5G, Rx(Q4.Text, 'no index owns'), Q4.Text.Trim);
  var L4: TRun:= Eng(FExe1, FRoot, ['lint-all', '--project', 'proj\Hello4.dpr']);
  FRec.Add(Id5H, (L4.Code <> 0) and Rx(L4.Text, NoIndex), 'exit=' + L4.Code.ToString + ' ' + L4.Text.Trim);
  FRec.Add(Id5I, not TFile.Exists(FHello4Db), FHello4Db);
  FRec.Add(Id5J, FHelloStamp = TT4s12.Stamp(FHelloDb), FHelloStamp);
end;

procedure TSibling.RunWriteVerbs;
begin
  // 6) purge-locals needs an explicit --db
  var Pl: TRun:= Eng(FExe1, FRoot, ['purge-locals', '--project', 'proj\Hello.dpr']);
  FRec.Add(Id6A, (Pl.Code <> 0) and Rx(Pl.Text, 'needs an explicit --db'), 'exit=' + Pl.Code.ToString + ' ' + Pl.Text.Trim);
  FRec.Add(Id6B, FHelloStamp = TT4s12.Stamp(FHelloDb), FHelloStamp + ' -> ' + TT4s12.Stamp(FHelloDb));

  // 6b) A SOURCE WRITER never takes the platform LIBRARY as the project store
  var Es: TRun:= Eng(FExe1, FRoot, ['exceptions-sync', '--project', 'proj\Hello4.dpr', '--apply']);
  FRec.Add(Id6bA, (Es.Code = 2) and Rx(Es.Text, NoIndex) and Rx(Es.Text, '--db'), 'exit=' + Es.Code.ToString + ' ' + Es.Text.Trim);
  var Written: TArray<string>:= TDirectory.GetFiles(FRoot, 'uExceptionDefinitions.pas', TSearchOption.soAllDirectories);
  FRec.Add(Id6bB, Length(Written) = 0, string.Join(',', Written));
  FRec.Add(Id6bC, FLibStamp = TT4s12.Stamp(FLibDb), FLibStamp + ' -> ' + TT4s12.Stamp(FLibDb));
  var Wi: TRun:= Eng(FExe1, FRoot, ['wiring', '--qname', 'IGreeter', '--project', 'proj\Hello4.dpr']);
  FRec.Add(Id6bD, (Wi.Code = 2) and Rx(Wi.Text, NoIndex), 'exit=' + Wi.Code.ToString + ' ' + Wi.Text.Trim);
end;

procedure TSibling.RunPositional;
begin
  // 6c) run from the ENGINE dir with ABSOLUTE targets
  var P5: TRun:= Eng(FExe1, FEng, ['index', TPath.Combine(FProj, 'Hello5.dpr')]);
  FRec.Add(Id6cA, Same(DbLine(P5.Text), FHello5Db), 'exit=' + P5.Code.ToString + ' Database=[' + DbLine(P5.Text) + ']');
  var Po: TRun:= Eng(FExe1, FEng, ['index', TPath.Combine(FFold, 'Orphan.dpr')]);
  FRec.Add(Id6cB, Same(DbLine(Po.Text), FOrphanDb), 'exit=' + Po.Code.ToString + ' Database=[' + DbLine(Po.Text) + ']');
  FRec.Add(Id6cC, FFolderStamp = TT4s12.Stamp(FFolderDb), FFolderStamp + ' -> ' + TT4s12.Stamp(FFolderDb));
  FRec.Add(Id6cD, FHelloStamp = TT4s12.Stamp(FHelloDb), FHelloStamp);
  var Ph: TRun:= Eng(FExe1, FEng, ['index', TPath.Combine(FProj, 'Hello.dpr')]);
  FRec.Add(Id6cE, Same(DbLine(Ph.Text), FHelloDb), 'exit=' + Ph.Code.ToString + ' Database=[' + DbLine(Ph.Text) + ']');
  FRec.Add(Id6cF, not TFile.Exists(TPath.Combine(FEng, 'Hello.sqlite')), TPath.Combine(FEng, 'Hello.sqlite'));
  FHelloStamp:= TT4s12.Stamp(FHelloDb);   // the registered re-index legitimately touched it
end;

procedure TSibling.RunConfigDb;
begin
  // 6d) a "db" key in a .drag-lint.json IS an explicit --db
  var ProjCfg: string:= TPath.Combine(FProj, '.drag-lint.json');
  Put(ProjCfg, '{'#10'  "db": "' + JEsc(FCfgDb) + '"'#10'}');
  FHello2Stamp:= TT4s12.Stamp(FHello2Db);
  { 2.2 ISOGUARD: a db a defaults file chose is written only by a DEPLOYED (or isolated) engine; a scratch copy is a
    stray engine and refuses (exit 2), so this check runs a copy laid out like third_party\dll-win64 (as t2f1 A3). }
  var Deployed: string:= TT4s12.EngineCopy(TPath.Combine(FRoot, 'repo\third_party\dll-win64'));
  var Rc: TRun:= Eng(Deployed, FProj, ['index', '--project', TPath.Combine(FProj, 'Hello2.dpr')]);
  FRec.Add(Id6dA, Same(DbLine(Rc.Text), FCfgDb) and TFile.Exists(FCfgDb), 'exit=' + Rc.Code.ToString + ' Database=[' + DbLine(Rc.Text) + ']');
  FRec.Add(Id6dB, FHello2Stamp = TT4s12.Stamp(FHello2Db), FHello2Stamp + ' -> ' + TT4s12.Stamp(FHello2Db));
  TFile.Delete(ProjCfg);
  Put(TPath.Combine(FCfg, '.drag-lint.json'), '{'#10'  "db": "' + JEsc(FCfgDb) + '"'#10'}');
  var Rs: TRun:= Eng(FExe1, FCfg, ['index', '--project', TPath.Combine(FProj, 'Hello2.dpr')]);
  FRec.Add(Id6dC, Same(DbLine(Rs.Text), FHello2Db) and Rx(Rs.Text, 'ignoring the "db" key of'), 'exit=' + Rs.Code.ToString + ' Database=[' + DbLine(Rs.Text) + ']');
  var Rcl: TRun:= Eng(FExe1, FCfg, ['index', '--project', TPath.Combine(FProj, 'Hello2.dpr'), '--db', FHello2Db]);
  FRec.Add(Id6dD, Same(DbLine(Rcl.Text), FHello2Db), 'Database=[' + DbLine(Rcl.Text) + ']');
  FHello2Stamp:= TT4s12.Stamp(FHello2Db);
end;

procedure TSibling.RunCompileSection;
begin
  // 7) THE COMPILER-FINDINGS WRITERS (need a working dcc)
  var Rf: TRun:= Eng(FExe1, FRoot, ['refresh-findings', '--project', 'proj\Hello2.dpr', '--full'], CompileTimeoutMs);
  FRec.Add(Id7A, Rf.Code <> 2, 'exit=' + Rf.Code.ToString + ' ' + Rf.Text.Trim);
  FRec.Add(Id7B, FHelloStamp = TT4s12.Stamp(FHelloDb), FHelloStamp + ' -> ' + TT4s12.Stamp(FHelloDb));
  var Cp: TRun:= Eng(FExe1, FRoot, ['compile-check', 'proj\Hello2.dpr', '--project', 'proj\Hello2.dpr', '--format', 'json'], CompileTimeoutMs);
  FRec.Add(Id7C, Rx(Cp.Out, '(?m)^\s*\[') and (not Rx(Cp.Text, NoSkip)), Cp.Text.Trim);
  var Cu: TRun:= Eng(FExe1, FRoot, ['compile-check', 'proj\uGreet.pas', '--format', 'json'], CompileTimeoutMs);
  FRec.Add(Id7D, Rx(Cu.Text, NoSkip), Cu.Text.Trim);
  FRec.Add(Id7E, FHelloStamp = TT4s12.Stamp(FHelloDb), FHelloStamp + ' -> ' + TT4s12.Stamp(FHelloDb));
  // every finding path must name a file that exists and never repeat the directory; not vacuous: at least one finding
  var Files: TArray<string>:= nil;
  for var L: string in Cu.Out.Replace(#13, '').Split([#10]) do
    if Rx(L, '^\s*\[') then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(L);
      try
        if J is TJSONArray then
          for var Item: TJSONValue in TJSONArray(J) do
            Files:= Files + [C4Str(Item, 'file')];
      finally
        J.Free;
      end;
      Break;
    end;
  var Bad: TArray<string>:= nil;
  for var F: string in Files do
    if Rx(F, '\\proj\\proj\\') or (not TFile.Exists(F)) then  // dl:ok hardcoded-absolute-path@1a02 -- REVIEWED 2026-12-09 DTEST4F: the runner's own path default; only existence-tested or copied, never opened by an engine
      Bad:= Bad + [F];
  FRec.Add(Id7F, (Length(Files) > 0) and (Length(Bad) = 0), 'files=[' + string.Join('; ', Files) + '] bad=[' + string.Join('; ', Bad) + ']');
  var Cr: TRun:= Eng(FExe1, FRoot, ['compile-check', 'proj\Hello.dpr', '--format', 'json'], CompileTimeoutMs);
  FRec.Add(Id7G, Rx(Cr.Out, '(?m)^\s*\[') and (not Rx(Cr.Text, NoSkip)) and (FHelloStamp <> TT4s12.Stamp(FHelloDb)),
    'stamp ' + FHelloStamp + ' -> ' + TT4s12.Stamp(FHelloDb) + '; ' + Cr.Text.Trim);
end;

procedure TSibling.Run;
begin
  var MicroBefore: string:= TT4s12.Stamp(Micronite);
  WriteFixture;
  if not Isolation then
    Exit;   // the runner: ISOLATION FAILED -- no write verb was run
  RunIndexSections;
  RunReadSection;
  RunWriteVerbs;
  RunPositional;
  RunConfigDb;
  RunCompileSection;
  var MicroAfter: string:= TT4s12.Stamp(Micronite);
  FRec.Add(IdMicro, MicroBefore = MicroAfter, MicroBefore + ' -> ' + MicroAfter);
end;

procedure TDLT4fs12IndexProjectNodbSiblingGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-nodbsibling');
  try
    var Run: TSibling:= TSibling.Create(Fx, FRec);
    try
      Run.Run;
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12IndexProjectNodbSiblingGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12IndexProjectNodbSiblingGuardTest.T1IndexProjectNodbSiblingGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexProjectNodbSiblingGuardCheck', [IdIso1, IdIso2, IdFix, IdFixLib, Id1A, Id1B, Id1C, Id2A, Id2B, Id3A, Id3B, Id3C, Id3D, Id3E,
    Id3F, Id3G, Id3H, Id4A, Id4B, Id4C, Id4D, Id4E, Id5A, Id5B, Id5C, Id5D, Id5E, Id5F, Id5G, Id5H, Id5I, Id5J, Id6A, Id6B, Id6bA, Id6bB, Id6bC,
    Id6bD, Id6cA, Id6cB, Id6cC, Id6cD, Id6cE, Id6cF, Id6dA, Id6dB, Id6dC, Id6dD, Id7A, Id7B, Id7C, Id7D, Id7E, Id7F, Id7G, IdMicro]);
  TDUnitX.RegisterTestFixture(TDLT4fs12IndexProjectNodbSiblingGuardTest);

end.
