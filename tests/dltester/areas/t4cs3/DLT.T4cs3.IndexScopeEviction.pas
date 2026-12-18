unit DLT.T4cs3.IndexScopeEviction;

/// <summary>Twin of run_index_scope_eviction.ps1: an indexed file that still EXISTS on disk but left the scan scope is evicted (prune only removes vanished files). PROJECT scan: a unit dropped from the .dproj; LIBRARY scan: a newly added --exclude glob; eviction is bounded to the roots of the run (a sibling project in a shared DB survives); the FTS5 shadow rows of an evicted file are removed (probed with a MATCH on string_fts itself); a recompile after the scope change converges to a fresh rebuild; the manifest arm (index --all --recompile) evicts too and keeps its database (schema_meta sentinel survives).</summary>
/// <remarks>39 runner checks -> 39 tests, 1:1 (ids = the runner Check names). The index is read with the staged sqlite3.dll (TT4fSqlite) because the FTS5 probe must hit string_fts itself; every DB is a scratch DB of the fixture folder. The runner's two FTS5-absent skip lines are not reproduced: a sqlite3.dll without FTS5 fails the 1f / 3d checks here (the engine needs FTS5 anyway). Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_scope_eviction.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3IndexScopeEvictionTest = class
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
    procedure T1IndexScopeEvictionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Process,
  DLT.T4fs1.Sqlite,
  DLT.T4cs3.Common;

const
  ID_1A_EXIT = '1a. initial index of project A exits 0';
  ID_1A_BOTH = '1a. both members are indexed';
  ID_1A_M1 = '1a. Member1 has symbols';
  ID_1A_M2 = '1a. Member2 has symbols';
  ID_1B_DISK = '1b. Member2.pas is still on disk';
  ID_1C_EXIT = '1c. recompile after the scope change exits 0';
  ID_1C_REPORT = '1c. the run REPORTS what it evicted';
  ID_1D_FILES = '1d. Member2 has NO files row';
  ID_1D_SYMS = '1d. Member2 has NO symbols';
  ID_1D_ORPH = '1d. no orphaned symbols were left behind';
  ID_1E_M1 = '1e. Member1 is untouched';
  ID_1E_DPR = '1e. the .dpr survived (it is the closure root)';
  ID_1F_PRE = '1f. the marker WAS in the fts index before eviction';
  ID_1F_POST = '1f. eviction left NO stranded fts5 entries';
  ID_2A_B = '2a. project B indexed';
  ID_2A_UNCH = '2a. recompiling A leaves B''s DB byte-for-byte unchanged';
  ID_2B_BOTH = '2b. the shared DB holds both projects';
  ID_2B_KEEPB = '2b. recompiling A did NOT evict project B from the shared DB';
  ID_2B_KEEPA = '2b. and it still holds A';
  ID_3A_EXIT = '3a. initial library index exits 0';
  ID_3A_ALL = '3a. all three units are indexed';
  ID_3B_EXIT = '3b. recompile with a new exclude exits 0';
  ID_3C_GONE = '3c. the newly excluded unit is GONE';
  ID_3C_SYMS = '3c. its symbols went with it';
  ID_3C_ONE = '3c. LibOne survived untouched';
  ID_3C_THREE = '3c. LibThree survived untouched';
  ID_3C_ORPH = '3c. no orphaned symbols';
  ID_3D_PRE = '3d. the library marker WAS in the fts index';
  ID_3D_POST = '3d. library eviction left NO stranded fts5 entries';
  ID_4A_EQ = '4a. PROJECT: recompile-after-eviction == a fresh rebuild';
  ID_4A_REAL = '4a. and the converged content is real';
  ID_4B_EQ = '4b. LIBRARY: recompile-after-eviction == a fresh rebuild';
  ID_4B_REAL = '4b. and the converged content is real';
  ID_5A_BOTH = '5a. the section indexed both members';
  ID_5B_EXIT = '5b. index --all --recompile exits 0';
  ID_5B_SENT = '5b. the section DB was NOT recreated -- this run was incremental';
  ID_5B_EVICT = '5b. the section evicted the dropped member';
  ID_5B_KEEP = '5b. and kept the one still in the project';
  ID_5B_ORPH = '5b. no orphaned symbols in the section DB';
  SENTINEL_VALUE = 'survives-a-recompile';
  MISSING_DB = 'MISSING-DB';
  TAIL_LINES = 2;

type
  /// <summary>The scratch fixture of one run plus the probes of the runner (Snap, Rows, FtsHits, Sentinel).</summary>
  TEvict = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>Binds the scratch fixture.</summary>
    /// <param name="pFx">The scratch folder.</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>Writes project A (App.dpr + App.dproj); Member2 is a member only when pWith2.</summary>
    /// <param name="pWith2">True to list Member2.</param>
    procedure WriteProjA(pWith2: Boolean);
    /// <summary>Writes every other fixture file (members, project B, library tree).</summary>
    procedure WriteRest;
    /// <summary>One engine call (hermetic engine, scratch cwd), output of both streams.</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code and output.</returns>
    function Run(const pArgs: array of string): TDLProcResult;
    /// <summary>The last two output lines joined (the runner detail).</summary>
    /// <param name="pR">An engine result.</param>
    /// <returns>The text.</returns>
    class function Tail(const pR: TDLProcResult): string;
    /// <summary>One entry per indexed file: lower-case path = symbol count, ';' separated.</summary>
    /// <param name="pDb">The DB.</param>
    /// <returns>The snapshot; MISSING-DB when absent, ERROR:... when the read fails.</returns>
    class function Snap(const pDb: string): string;
    /// <summary>The runner Leaves view of a snapshot (leaf name + count).</summary>
    /// <param name="pSnap">A snapshot.</param>
    /// <returns>The short text.</returns>
    class function Leaves(const pSnap: string): string;
    /// <summary>A count: files / symbols matching a path pattern, or orphaned symbols.</summary>
    /// <param name="pDb">The DB.</param>
    /// <param name="pWhat">files, symbols or orphans.</param>
    /// <param name="pPat">Path fragment (lower-cased).</param>
    /// <returns>The count as text.</returns>
    class function Rows(const pDb, pWhat: string; const pPat: string = ''): string;
    /// <summary>Hits of a term in the string_fts index table itself.</summary>
    /// <param name="pDb">The DB.</param>
    /// <param name="pTerm">The term.</param>
    /// <returns>The count as text; NOFTS:... when the table cannot be read.</returns>
    class function FtsHits(const pDb, pTerm: string): string;
    /// <summary>Sets or reads the schema_meta sentinel row.</summary>
    /// <param name="pDb">The DB.</param>
    /// <param name="pSet">True to set it.</param>
    /// <returns>SET, the stored value, GONE or ERROR:...</returns>
    class function Sentinel(const pDb: string; pSet: Boolean): string;
    /// <summary>Snapshot has files and is not a missing-db / error text.</summary>
    /// <param name="pSnap">A snapshot.</param>
    /// <returns>True when real content.</returns>
    class function HasContent(const pSnap: string): Boolean;
    /// <summary>Path of a name in the scratch folder.</summary>
    /// <param name="pName">Relative name.</param>
    /// <returns>The path.</returns>
    function P(const pName: string): string;
  end;

function L(const pLines: array of string): string;
begin
  Result:= string.Join(#10, pLines) + #10;
end;

constructor TEvict.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
end;

function TEvict.P(const pName: string): string;
begin
  Result:= FFx.P(pName);
end;

function TEvict.Run(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4cs3.Eng(FFx, pArgs);
end;

class function TEvict.Tail(const pR: TDLProcResult): string;
begin
  var Lines: TArray<string>:= pR.Both.Replace(#13#10, #10).Trim([#10]).Split([#10]);
  Result:= '';
  for var N: Integer:= Length(Lines) - TAIL_LINES to High(Lines) do
    if N >= 0 then
      Result:= Result + (if Result = '' then '' else ' | ') + Lines[N];
end;

procedure TEvict.WriteProjA(pWith2: Boolean);
begin
  var Refs: string:= '        <DCCReference Include="Member1.pas"/>';
  if pWith2 then
  begin
    FFx.Put('projA\App.dpr', L(['program App;', '', 'uses', '  Member1 in ''Member1.pas'',', '  Member2 in ''Member2.pas'';', '', 'begin',
      '  Member1.RunOne;', '  Member2.RunTwo;', 'end.']));
    Refs:= Refs + #10'        <DCCReference Include="Member2.pas"/>';
  end
  else
    FFx.Put('projA\App.dpr', L(['program App;', '', 'uses', '  Member1 in ''Member1.pas'';', '', 'begin', '  Member1.RunOne;', 'end.']));
  FFx.Put('projA\App.dproj', L(['<?xml version="1.0" encoding="utf-8"?>',
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '    <PropertyGroup>',
    '        <MainSource>App.dpr</MainSource>', '        <ProjectVersion>20.3</ProjectVersion>', '        <Platform>Win64</Platform>',
    '        <Config Condition="''$(Config)''==''''">Debug</Config>', '    </PropertyGroup>', '    <ItemGroup>',
    '        <DelphiCompile Include="App.dpr">', '            <MainSource>MainSource</MainSource>', '        </DelphiCompile>', Refs,
    '    </ItemGroup>', '</Project>']));
end;

procedure TEvict.WriteRest;
begin
  FFx.Put('projA\Member1.pas', L(['unit Member1;', '', 'interface', '', 'procedure RunOne;', '', 'implementation', '', 'const',
    '  ONE_MARK = ''zzqqmemberonemarker'';', '', 'procedure RunOne;', 'var', '  S: string;', 'begin', '  S:= ONE_MARK;', 'end;', '', 'end.']));
  FFx.Put('projA\Member2.pas', L(['unit Member2;', '', 'interface', '', 'type', '  TSecondThing = class(TObject)', '  public',
    '    procedure Alpha;', '    function Beta: Integer;', '  end;', '', 'procedure RunTwo;', '', 'implementation', '', 'const',
    '  TWO_MARK = ''zzqqmembertwomarker'';', '', 'procedure TSecondThing.Alpha;', 'begin', 'end;', '',
    'function TSecondThing.Beta: Integer;', 'begin', '  Result:= 0;', 'end;', '', 'procedure RunTwo;', 'var', '  S: string;', 'begin',
    '  S:= TWO_MARK;', 'end;', '', 'end.']));
  WriteProjA(True);
  FFx.Put('projB\Other.dpr', L(['program Other;', '', 'uses', '  BUnit in ''BUnit.pas'';', '', 'begin', '  BUnit.RunB;', 'end.']));
  FFx.Put('projB\Other.dproj', L(['<?xml version="1.0" encoding="utf-8"?>',
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '    <PropertyGroup>',
    '        <MainSource>Other.dpr</MainSource>', '        <ProjectVersion>20.3</ProjectVersion>', '        <Platform>Win64</Platform>',
    '        <Config Condition="''$(Config)''==''''">Debug</Config>', '    </PropertyGroup>', '    <ItemGroup>',
    '        <DelphiCompile Include="Other.dpr">', '            <MainSource>MainSource</MainSource>', '        </DelphiCompile>',
    '        <DCCReference Include="BUnit.pas"/>', '    </ItemGroup>', '</Project>']));
  FFx.Put('projB\BUnit.pas', L(['unit BUnit;', '', 'interface', '', 'procedure RunB;', '', 'implementation', '', 'procedure RunB;', 'var',
    '  S: string;', 'begin', '  S:= ''zzqqbunitmarker'';', 'end;', '', 'end.']));
  FFx.Put('lib\LibOne.pas', L(['unit LibOne;', '', 'interface', '', 'function OneName: string;', '', 'implementation', '',
    'function OneName: string;', 'begin', '  Result:= ''lib one'';', 'end;', '', 'end.']));
  FFx.Put('lib\LibTwo.pas', L(['unit LibTwo;', '', 'interface', '', 'type', '  TTwoHolder = class(TObject)', '  public',
    '    function Tag: string;', '  end;', '', 'implementation', '', 'function TTwoHolder.Tag: string;', 'begin',
    '  Result:= ''zzqqlibtwomarker'';', 'end;', '', 'end.']));
  FFx.Put('lib\LibThree.pas', L(['unit LibThree;', '', 'interface', '', 'function ThreeName: string;', '', 'implementation', '',
    'function ThreeName: string;', 'begin', '  Result:= ''lib three'';', 'end;', '', 'end.']));
end;

class function TEvict.Snap(const pDb: string): string;
begin
  if not TFile.Exists(pDb) then
    Exit(MISSING_DB);
  try
    Result:= TT4fSqlite.Scalar(pDb, 'SELECT group_concat(p || ''='' || c, '';'') FROM (SELECT LOWER(f.path) AS p, COUNT(s.id) AS c ' +
      'FROM files f LEFT JOIN symbols s ON s.file_id = f.id GROUP BY f.id ORDER BY LOWER(f.path))');
  except
    on E: Exception do
      Result:= 'ERROR:' + E.Message;
  end;
end;

class function TEvict.Leaves(const pSnap: string): string;
begin
  Result:= '';
  if pSnap = '' then
    Exit;
  for var Item: string in pSnap.Split([';']) do
  begin
    var Eq: Integer:= Item.LastDelimiter('=') + 1;
    Result:= Result + (if Result = '' then '' else ',') + ExtractFileName(Item.Substring(0, Eq - 1)) + Item.Substring(Eq - 1);
  end;
end;

class function TEvict.Rows(const pDb, pWhat, pPat: string): string;
begin
  if not TFile.Exists(pDb) then
    Exit(MISSING_DB);
  var Like: string:= '''%' + pPat.ToLowerInvariant.Replace('''', '''''') + '%''';
  if pPat = '' then
    Like:= '''%''';
  var Sql: string:= 'SELECT COUNT(*) FROM symbols WHERE file_id NOT IN (SELECT id FROM files)';
  if pWhat = 'files' then
    Sql:= 'SELECT COUNT(*) FROM files WHERE LOWER(path) LIKE ' + Like  // dl:ok sql-injection-concat@320c -- scratch-only SQL assembled from fixture constants of the twin (no external input), transcribed from the runner
  else if pWhat = 'symbols' then
    Sql:= 'SELECT COUNT(*) FROM symbols s JOIN files f ON f.id = s.file_id WHERE LOWER(f.path) LIKE ' + Like;  // dl:ok sql-injection-concat@1ca2 -- scratch-only SQL assembled from fixture constants of the twin (no external input), transcribed from the runner
  try
    Result:= TT4fSqlite.Scalar(pDb, Sql);
  except
    on E: Exception do
      Result:= 'ERROR:' + E.Message;
  end;
end;

class function TEvict.FtsHits(const pDb, pTerm: string): string;
begin
  if not TFile.Exists(pDb) then
    Exit(MISSING_DB);
  try
    Result:= TT4fSqlite.Scalar(pDb, 'SELECT COUNT(*) FROM string_fts WHERE string_fts MATCH ''' + pTerm.Replace('''', '''''') + '''');
  except
    on E: Exception do
      Result:= 'NOFTS:' + E.Message;
  end;
end;

class function TEvict.Sentinel(const pDb: string; pSet: Boolean): string;
begin
  if not TFile.Exists(pDb) then
    Exit(MISSING_DB);
  try
    if pSet then
    begin
      TT4fSqlite.Exec(pDb, 'INSERT OR REPLACE INTO schema_meta(key, value) VALUES (''evict_sentinel'', ''' + SENTINEL_VALUE + ''')');  // dl:ok sql-injection-concat@7a98 -- scratch-only SQL assembled from fixture constants of the twin (no external input), transcribed from the runner
      Exit('SET');
    end;
    Result:= TT4fSqlite.Scalar(pDb, 'SELECT value FROM schema_meta WHERE key = ''evict_sentinel''');
    if Result = '' then
      Result:= 'GONE';
  except
    on E: Exception do
      Result:= 'ERROR:' + E.Message;
  end;
end;

class function TEvict.HasContent(const pSnap: string): Boolean;
begin
  Result:= (pSnap <> '') and not pSnap.StartsWith(MISSING_DB) and not pSnap.StartsWith('ERROR:');
end;

function Has(const pText, pPart: string): Boolean;
begin
  Result:= pText.Contains(pPart);
end;

function ToIntOr0(const pText: string): Integer;
begin
  Result:= StrToIntDef(pText, 0);
end;

procedure TDLT4cs3IndexScopeEvictionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3evict');
  try
    var E: TEvict:= TEvict.Create(Fx);
    try
      E.WriteRest;
      var DprojA: string:= E.P('projA\App.dproj');
      var DprojB: string:= E.P('projB\Other.dproj');
      var Lib: string:= E.P('lib');
      // 1. PROJECT SCAN: a unit dropped from the .dproj is evicted although the file is still on disk
      var DbA: string:= E.P('projA.sqlite');
      var R: TDLProcResult:= E.Run(['index', '--project', DprojA, '--db', DbA, '--platform', 'Win64', '--quiet']);
      FRec.Add(ID_1A_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + E.Tail(R));
      var Before: string:= E.Snap(DbA);
      FRec.Add(ID_1A_BOTH, Has(Before, 'member1.pas') and Has(Before, 'member2.pas'), E.Leaves(Before));
      var M1Before: string:= E.Rows(DbA, 'symbols', 'member1.pas');
      FRec.Add(ID_1A_M1, ToIntOr0(M1Before) > 0, 'symbols=' + M1Before);
      var M2Before: string:= E.Rows(DbA, 'symbols', 'member2.pas');
      FRec.Add(ID_1A_M2, ToIntOr0(M2Before) > 0, 'symbols=' + M2Before + ' -- a zero here makes 1d vacuous');
      var FtsBefore: string:= E.FtsHits(DbA, 'zzqqmembertwomarker');
      E.WriteProjA(False);
      FRec.Add(ID_1B_DISK, TFile.Exists(E.P('projA\Member2.pas')), 'the whole point: prune only removes files that are GONE');
      R:= E.Run(['index', '--project', DprojA, '--db', DbA, '--platform', 'Win64', '--recompile', '--quiet']);
      FRec.Add(ID_1C_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + E.Tail(R));
      var Reported: Boolean:= False;
      for var Line: string in R.Both.Replace(#13#10, #10).Split([#10]) do
        if Line.ToLower.Contains('member2.pas') and Line.ToLower.Contains('evict') then
          Reported:= True;
      FRec.Add(ID_1C_REPORT, Reported, 'a corpus that has been quietly wrong must announce itself once');
      var AfterFiles: string:= E.Rows(DbA, 'files', 'member2.pas');
      FRec.Add(ID_1D_FILES, AfterFiles = '0', 'files rows=' + AfterFiles);
      var AfterSyms: string:= E.Rows(DbA, 'symbols', 'member2.pas');
      FRec.Add(ID_1D_SYMS, AfterSyms = '0', 'symbols=' + AfterSyms);
      FRec.Add(ID_1D_ORPH, E.Rows(DbA, 'orphans') = '0', 'symbols with no files row=' + E.Rows(DbA, 'orphans'));
      var M1After: string:= E.Rows(DbA, 'symbols', 'member1.pas');
      FRec.Add(ID_1E_M1, M1After = M1Before, 'before=' + M1Before + ' after=' + M1After);
      FRec.Add(ID_1E_DPR, Has(E.Snap(DbA), 'app.dpr'), E.Leaves(E.Snap(DbA)));
      FRec.Add(ID_1F_PRE, (not FtsBefore.StartsWith('NOFTS')) and (ToIntOr0(FtsBefore) > 0),
        'hits=' + FtsBefore + ' -- a zero here would make the next assertion vacuous');
      FRec.Add(ID_1F_POST, E.FtsHits(DbA, 'zzqqmembertwomarker') = '0', 'string_literals must be deleted explicitly, not left to the FK cascade');
      // 2. EVICTION IS SCOPED to the roots of this run
      var DbB: string:= E.P('projB.sqlite');
      E.Run(['index', '--project', DprojB, '--db', DbB, '--platform', 'Win64', '--quiet']);
      var BBefore: string:= E.Snap(DbB);
      FRec.Add(ID_2A_B, E.HasContent(BBefore), E.Leaves(BBefore));
      E.Run(['index', '--project', DprojA, '--db', DbA, '--platform', 'Win64', '--recompile', '--quiet']);
      FRec.Add(ID_2A_UNCH, E.Snap(DbB) = BBefore, 'before=' + E.Leaves(BBefore) + ' after=' + E.Leaves(E.Snap(DbB)));
      var DbBoth: string:= E.P('both.sqlite');
      E.Run(['index', E.P('projB\BUnit.pas'), '--db', DbBoth, '--platform', 'Win64', '--quiet']);
      E.Run(['index', '--project', DprojA, '--db', DbBoth, '--platform', 'Win64', '--quiet']);
      var BothBefore: string:= E.Snap(DbBoth);
      FRec.Add(ID_2B_BOTH, Has(BothBefore, 'bunit.pas') and Has(BothBefore, 'member1.pas'), E.Leaves(BothBefore));
      E.Run(['index', '--project', DprojA, '--db', DbBoth, '--platform', 'Win64', '--recompile', '--quiet']);
      var BothAfter: string:= E.Snap(DbBoth);
      FRec.Add(ID_2B_KEEPB, Has(BothAfter, 'bunit.pas'), E.Leaves(BothAfter));
      FRec.Add(ID_2B_KEEPA, Has(BothAfter, 'member1.pas'), E.Leaves(BothAfter));
      // 3. LIBRARY SCAN: a new exclude glob removes what it now covers
      var DbL: string:= E.P('lib.sqlite');
      R:= E.Run(['index', Lib, '--db', DbL, '--platform', 'Win64', '--quiet']);
      FRec.Add(ID_3A_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + E.Tail(R));
      var LibBefore: string:= E.Snap(DbL);
      FRec.Add(ID_3A_ALL, Has(LibBefore, 'libone.pas') and Has(LibBefore, 'libtwo.pas') and Has(LibBefore, 'libthree.pas'), E.Leaves(LibBefore));
      var L1Before: string:= E.Rows(DbL, 'symbols', 'libone.pas');
      var L3Before: string:= E.Rows(DbL, 'symbols', 'libthree.pas');
      var FtsLBefore: string:= E.FtsHits(DbL, 'zzqqlibtwomarker');
      R:= E.Run(['index', Lib, '--db', DbL, '--platform', 'Win64', '--recompile', '--exclude', 'LibTwo.pas', '--quiet']);
      FRec.Add(ID_3B_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + E.Tail(R));
      FRec.Add(ID_3C_GONE, E.Rows(DbL, 'files', 'libtwo.pas') = '0', 'files rows=' + E.Rows(DbL, 'files', 'libtwo.pas'));
      FRec.Add(ID_3C_SYMS, E.Rows(DbL, 'symbols', 'libtwo.pas') = '0', 'symbols=' + E.Rows(DbL, 'symbols', 'libtwo.pas'));
      FRec.Add(ID_3C_ONE, E.Rows(DbL, 'symbols', 'libone.pas') = L1Before, 'before=' + L1Before + ' after=' + E.Rows(DbL, 'symbols', 'libone.pas'));
      FRec.Add(ID_3C_THREE, E.Rows(DbL, 'symbols', 'libthree.pas') = L3Before, 'before=' + L3Before + ' after=' + E.Rows(DbL, 'symbols', 'libthree.pas'));
      FRec.Add(ID_3C_ORPH, E.Rows(DbL, 'orphans') = '0', 'orphans=' + E.Rows(DbL, 'orphans'));
      FRec.Add(ID_3D_PRE, (not FtsLBefore.StartsWith('NOFTS')) and (ToIntOr0(FtsLBefore) > 0), 'hits=' + FtsLBefore);
      FRec.Add(ID_3D_POST, E.FtsHits(DbL, 'zzqqlibtwomarker') = '0', 'hits after=' + E.FtsHits(DbL, 'zzqqlibtwomarker'));
      // 4. CONVERGENCE after a scope change, both scan types
      var DbPFresh: string:= E.P('projA_fresh.sqlite');
      E.Run(['index', '--project', DprojA, '--db', DbPFresh, '--platform', 'Win64', '--rebuild', '--quiet']);
      var Recompiled: string:= E.Snap(DbA);
      var Fresh: string:= E.Snap(DbPFresh);
      FRec.Add(ID_4A_EQ, Recompiled = Fresh, 'recompiled=' + E.Leaves(Recompiled) + ' vs fresh=' + E.Leaves(Fresh));
      FRec.Add(ID_4A_REAL, E.HasContent(Fresh), '(' + Fresh + ')');
      var DbLFresh: string:= E.P('lib_fresh.sqlite');
      E.Run(['index', Lib, '--db', DbLFresh, '--platform', 'Win64', '--rebuild', '--exclude', 'LibTwo.pas', '--quiet']);
      var LibRecompiled: string:= E.Snap(DbL);
      var LibFresh: string:= E.Snap(DbLFresh);
      FRec.Add(ID_4B_EQ, LibRecompiled = LibFresh, 'recompiled=' + E.Leaves(LibRecompiled) + ' vs fresh=' + E.Leaves(LibFresh));
      FRec.Add(ID_4B_REAL, E.HasContent(LibFresh), '(' + LibFresh + ')');
      // 5. THE MANIFEST ARM evicts too (index --all)
      E.WriteProjA(True);
      var Cfg: string:= E.P('manifest.drag-lint.json');
      Fx.Put('manifest.drag-lint.json', L(['{', '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },',
        '  "indexes": {', '    "outDir": "out",', '    "sections": [', '      { "name": "EvictSection", "db": "evict.sqlite", "include": ["projA\\App.dproj"] }',
        '    ]', '  }', '}']));
      var SectionDb: string:= E.P('out\evict.sqlite');
      E.Run(['index', '--all', '--config', Cfg, '--only', 'EvictSection', '--jobs', '1']);
      var SecBefore: string:= E.Snap(SectionDb);
      FRec.Add(ID_5A_BOTH, Has(SecBefore, 'member1.pas') and Has(SecBefore, 'member2.pas'), E.Leaves(SecBefore));
      E.Sentinel(SectionDb, True);
      E.WriteProjA(False);
      R:= E.Run(['index', '--all', '--config', Cfg, '--only', 'EvictSection', '--jobs', '1', '--recompile']);
      FRec.Add(ID_5B_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add(ID_5B_SENT, E.Sentinel(SectionDb, False) = SENTINEL_VALUE,
        'sentinel=' + E.Sentinel(SectionDb, False) + '; a dropped-and-recreated DB loses it (and the IDE''s open handle)');
      FRec.Add(ID_5B_EVICT, E.Rows(SectionDb, 'files', 'member2.pas') = '0', 'files rows=' + E.Rows(SectionDb, 'files', 'member2.pas'));
      FRec.Add(ID_5B_KEEP, E.Rows(SectionDb, 'files', 'member1.pas') = '1', 'files rows=' + E.Rows(SectionDb, 'files', 'member1.pas'));
      FRec.Add(ID_5B_ORPH, E.Rows(SectionDb, 'orphans') = '0', 'orphans=' + E.Rows(SectionDb, 'orphans'));
    finally
      E.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3IndexScopeEvictionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3IndexScopeEvictionTest.T1IndexScopeEvictionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexScopeEvictionCheck', [
    ID_1A_EXIT, ID_1A_BOTH, ID_1A_M1, ID_1A_M2, ID_1B_DISK, ID_1C_EXIT, ID_1C_REPORT, ID_1D_FILES, ID_1D_SYMS, ID_1D_ORPH, ID_1E_M1,
    ID_1E_DPR, ID_1F_PRE, ID_1F_POST, ID_2A_B, ID_2A_UNCH, ID_2B_BOTH, ID_2B_KEEPB, ID_2B_KEEPA, ID_3A_EXIT, ID_3A_ALL, ID_3B_EXIT,
    ID_3C_GONE, ID_3C_SYMS, ID_3C_ONE, ID_3C_THREE, ID_3C_ORPH, ID_3D_PRE, ID_3D_POST, ID_4A_EQ, ID_4A_REAL, ID_4B_EQ, ID_4B_REAL,
    ID_5A_BOTH, ID_5B_EXIT, ID_5B_SENT, ID_5B_EVICT, ID_5B_KEEP, ID_5B_ORPH]);
  TDUnitX.RegisterTestFixture(TDLT4cs3IndexScopeEvictionTest);

end.
