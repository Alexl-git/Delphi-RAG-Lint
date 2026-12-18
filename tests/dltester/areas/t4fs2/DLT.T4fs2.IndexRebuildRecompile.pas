unit DLT.T4fs2.IndexRebuildRecompile;

/// <summary>Twin of run_index_rebuild_recompile.ps1: the index MODE axis, --rebuild (from scratch) against --recompile (incremental),
/// asserted for BOTH scan types (a .dproj closure and a plain folder tree). The claim is convergence: for one scope the two modes end with
/// the SAME content (the files with their symbol counts); group 3 keeps that from being vacuous (a DB polluted with a file outside every
/// walked root keeps it under --recompile and loses it under --rebuild, with no stranded FTS5 entry and the DB file itself kept); group 4
/// a second --rebuild is idempotent; 5 --rebuild --dry-run does not wipe; 6 the two flags together are a usage error (exit 2, both named);
/// 7 the manifest arm (`index --all`) honours the mode: no warning on a defaulted mode, --recompile keeps the section DB (sentinel row
/// survives), --rebuild clears its rows but keeps the file.</summary>
/// <remarks>One test per Check line of the runner (23). The runner's SQLite reads (snapshot of files + symbol counts, the schema_meta sentinel,
/// the string_fts MATCH probe) are FireDAC SQLite reads / one INSERT on the scratch DB (the engine's own driver), opened only while no engine
/// runs. Every engine call is spawned from the scratch folder. Without FTS5 the two 3d checks book a SKIP, as the runner skips them.
/// Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_rebuild_recompile.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2IndexRebuildRecompileTest = class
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
    procedure R1IndexRebuildRecompileCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Variants,
  System.IOUtils,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  APP_DPR = '''
    program App;

    uses
      Member1 in 'Member1.pas',
      FormUnit in 'FormUnit.pas';

    begin
      Member1.RunIt;
    end.
    ''';
  MEMBER1_PAS = '''
    unit Member1;

    interface

    procedure RunIt;

    implementation

    const
      GREETING = 'member one speaking';

    procedure RunIt;
    var
      S: string;
    begin
      S:= GREETING;
    end;

    end.
    ''';
  FORMUNIT_PAS = '''
    unit FormUnit;

    interface

    type
      TfrmDemo = class(TObject)
        procedure btnGoClick(Sender: TObject);
      end;

    implementation

    {$R *.dfm}

    procedure TfrmDemo.btnGoClick(Sender: TObject);
    begin
    end;

    end.
    ''';
  FORMUNIT_DFM = '''
    object frmDemo: TfrmDemo
      Left = 0
      Top = 0
      Caption = 'rebuild mode fixture'
      object btnGo: TButton
        Left = 8
        Top = 8
        Caption = 'Go'
        OnClick = btnGoClick
      end
    end
    ''';
  APP_DPROJ = '''
    <?xml version="1.0" encoding="utf-8"?>
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
            <MainSource>App.dpr</MainSource>
            <ProjectVersion>20.3</ProjectVersion>
            <Platform>Win64</Platform>
            <Config Condition="'$(Config)'==''">Debug</Config>
        </PropertyGroup>
        <ItemGroup>
            <DelphiCompile Include="App.dpr">
                <MainSource>MainSource</MainSource>
            </DelphiCompile>
            <DCCReference Include="Member1.pas"/>
            <DCCReference Include="FormUnit.pas"/>
        </ItemGroup>
    </Project>
    ''';
  LIB_ALPHA = '''
    unit LibAlpha;

    interface

    function AlphaName: string;

    implementation

    function AlphaName: string;
    begin
      Result:= 'alpha of the library tree';
    end;

    end.
    ''';
  LIB_BETA = '''
    unit LibBeta;

    interface

    type
      TBetaHolder = class(TObject)
      public
        function Tag: string;
      end;

    implementation

    function TBetaHolder.Tag: string;
    begin
      Result:= 'beta of the library tree';
    end;

    end.
    ''';
  OUTSIDER_PAS = '''
    unit Outsider;

    interface

    const
      OUTSIDER_MARK = 'zzqqoutsidermarker';

    procedure NotInAnyScope;

    implementation

    procedure NotInAnyScope;
    var
      S: string;
    begin
      S:= 'zzqqoutsidermarker again';
    end;

    end.
    ''';
  MANIFEST = '''
    {
      "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },
      "indexes": {
        "outDir": "out",
        "sections": [
          { "name": "ModeSection", "db": "section.sqlite", "include": ["proj\\App.dproj"] }
        ]
      }
    }
    ''';
  SENTINEL_VALUE = 'survives-a-rebuild';
  OUTSIDER_MARKER = 'zzqqoutsidermarker';

function Connect(const pDb: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  Result.DriverName:= 'SQLite';
  Result.Params.Values['Database']:= TT4fDb.Guard(pDb);
  Result.LoginPrompt:= False;
  Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-18 TESTCONVAX: the opened scratch-DB connection is returned to the caller, which frees it in its own finally
end;

/// <summary>Content snapshot: one entry per indexed file, lower-cased path = symbol count, sorted, joined with ';'.</summary>
function Snap(const pDb: string): string;
begin
  if not TFile.Exists(pDb) then
    Exit('MISSING-DB');
  Result:= '';
  try
    var C: TFDConnection:= Connect(pDb);
    try
      var Q: TFDQuery:= TFDQuery.Create(nil);
      try
        Q.Connection:= C;
        Q.Open('SELECT LOWER(f.path), COUNT(s.id) FROM files f LEFT JOIN symbols s ON s.file_id = f.id GROUP BY f.id ORDER BY LOWER(f.path)');
        while not Q.Eof do
        begin
          Result:= Result + (if Result = '' then '' else ';') + Q.Fields[0].AsString + '=' + IntToStr(Q.Fields[1].AsInteger);
          Q.Next;
        end;
      finally
        Q.Close;
        Q.Free;
      end;
    finally
      C.Free;
    end;
  except
    on E: Exception do
      Result:= 'ERROR:' + E.Message;
  end;
end;

/// <summary>The schema_meta sentinel: writes it (pSet) or reads it back ('GONE' when the row is missing).</summary>
function Sentinel(const pDb: string; pSet: Boolean): string;
begin
  if not TFile.Exists(pDb) then
    Exit('MISSING-DB');
  try
    var C: TFDConnection:= Connect(pDb);
    try
      if pSet then
      begin
        C.ExecSQL('INSERT OR REPLACE INTO schema_meta(key, value) VALUES (''rebuild_sentinel'', :v)', [SENTINEL_VALUE]);
        Exit('SET');
      end;
      var V: Variant:= C.ExecSQLScalar('SELECT value FROM schema_meta WHERE key = ''rebuild_sentinel''');
      Result:= (if VarIsNull(V) or VarIsEmpty(V) then 'GONE' else VarToStr(V));
    finally
      C.Free;
    end;
  except
    on E: Exception do
      Result:= 'ERROR:' + E.Message;
  end;
end;

/// <summary>MATCH against string_fts itself (not `query --text`: the CLI joins back to string_literals and cannot see a stranded entry).</summary>
function FtsHits(const pDb: string; const pTerm: string): string;
begin
  if not TFile.Exists(pDb) then
    Exit('MISSING-DB');
  try
    var C: TFDConnection:= Connect(pDb);
    try
      Result:= IntToStr(Integer(C.ExecSQLScalar('SELECT COUNT(*) FROM string_fts WHERE string_fts MATCH :t', [pTerm])));
    finally
      C.Free;
    end;
  except
    on E: Exception do
      Result:= 'NOFTS:' + E.Message;
  end;
end;

/// <summary>A snapshot counts as CONTENT only when it is neither empty nor one of the probe's own error markers.</summary>
function HasContent(const pSnap: string): Boolean;
begin
  Result:= (pSnap <> '') and not pSnap.StartsWith('MISSING-DB') and not pSnap.StartsWith('ERROR:');
end;

/// <summary>The snapshot as leaf name + count pairs, for assertion messages.</summary>
function Leaves(const pSnap: string): string;
begin
  Result:= '';
  for var E: string in pSnap.Split([';']) do
  begin
    var Eq: Integer:= E.LastDelimiter('=');
    var Path: string:= (if Eq >= 0 then E.Substring(0, Eq) else E);
    var Cnt: string:= (if Eq >= 0 then E.Substring(Eq) else '');
    Result:= Result + (if Result = '' then '' else ',') + ExtractFileName(Path.Replace('/', '\')) + Cnt;
  end;
end;

/// <summary>The last two lines of an engine run (stdout then stderr), joined with ' | ', for assertion messages.</summary>
function Tail(const pRes: TDLProcResult): string;
begin
  var L: TArray<string>:= (pRes.StdOut + #10 + pRes.StdErr).Split([#10], TStringSplitOptions.ExcludeEmpty);
  Result:= '';
  for var I: Integer:= Length(L) - 2 to Length(L) - 1 do
    if I >= 0 then
      Result:= Result + (if Result = '' then '' else ' | ') + L[I].Trim;
end;

/// <summary>Lines of an engine run that name --recompile as a WARNING / NOTE: (the runner's WarnLines).</summary>
function WarnLines(const pRes: TDLProcResult): Integer;
begin
  Result:= 0;
  for var S: string in (pRes.StdOut + #10 + pRes.StdErr).Split([#10]) do
    if S.Contains('--recompile') and (S.Contains('WARNING') or S.Contains('NOTE:')) then
      Inc(Result);
end;

procedure TDLT4fs2IndexRebuildRecompileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2rebuild');
  try
    Fx.Put('proj\App.dpr', APP_DPR);
    Fx.Put('proj\Member1.pas', MEMBER1_PAS);
    Fx.Put('proj\FormUnit.pas', FORMUNIT_PAS);
    Fx.Put('proj\FormUnit.dfm', FORMUNIT_DFM);
    Fx.Put('proj\App.dproj', APP_DPROJ);
    Fx.Put('lib\LibAlpha.pas', LIB_ALPHA);
    Fx.Put('lib\LibBeta.pas', LIB_BETA);
    Fx.Put('Outsider.pas', OUTSIDER_PAS);
    var Dproj: string:= Fx.P('proj\App.dproj');
    var Lib: string:= Fx.P('lib');
    var Outsider: string:= Fx.P('Outsider.pas');
    // ---- 1. PROJECT scan: the two modes converge on the same content
    var DbPR: string:= TT4fDb.Guard(Fx.P('proj_rebuild.sqlite'));
    var DbPC: string:= TT4fDb.Guard(Fx.P('proj_recompile.sqlite'));
    var R: TDLProcResult:= TS2.Go(Fx, ['index', '--project', Dproj, '--db', DbPR, '--platform', 'Win64', '--rebuild', '--quiet']);
    FRec.Add('index --project --rebuild exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R));
    R:= TS2.Go(Fx, ['index', '--project', Dproj, '--db', DbPC, '--platform', 'Win64', '--recompile', '--quiet']);
    FRec.Add('index --project --recompile exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R));
    var SnapA: string:= Snap(DbPR);
    var SnapB: string:= Snap(DbPC);
    FRec.Add('PROJECT scan: rebuild and recompile converge', SnapA = SnapB, 'A=' + Leaves(SnapA) + ' vs B=' + Leaves(SnapB));
    FRec.Add('PROJECT scan: the converged content is real', HasContent(SnapA),
      'an empty or unreadable index would make the convergence assertion vacuous (' + SnapA + ')');
    // --recompile passed explicitly must be indistinguishable from passing neither
    var DbPD: string:= TT4fDb.Guard(Fx.P('proj_default.sqlite'));
    TS2.Go(Fx, ['index', '--project', Dproj, '--db', DbPD, '--platform', 'Win64', '--quiet']);
    FRec.Add('PROJECT scan: --recompile == the default (no mode flag)', Snap(DbPD) = SnapB);
    // ---- 2. LIBRARY scan (a folder tree): the same convergence
    var DbLR: string:= TT4fDb.Guard(Fx.P('lib_rebuild.sqlite'));
    var DbLC: string:= TT4fDb.Guard(Fx.P('lib_recompile.sqlite'));
    R:= TS2.Go(Fx, ['index', Lib, '--db', DbLR, '--platform', 'Win64', '--rebuild', '--quiet']);
    FRec.Add('index <folder> --rebuild exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R));
    R:= TS2.Go(Fx, ['index', Lib, '--db', DbLC, '--platform', 'Win64', '--recompile', '--quiet']);
    FRec.Add('index <folder> --recompile exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R));
    var SnapC: string:= Snap(DbLR);
    var SnapD: string:= Snap(DbLC);
    FRec.Add('LIBRARY scan: rebuild and recompile converge', SnapC = SnapD, 'C=' + Leaves(SnapC) + ' vs D=' + Leaves(SnapD));
    FRec.Add('LIBRARY scan: the converged content is real', HasContent(SnapC), '(' + SnapC + ')');
    // ---- 3. what --rebuild actually does: the DB already holds a file the scope does not contain
    var DbPol: string:= TT4fDb.Guard(Fx.P('polluted.sqlite'));
    TS2.Go(Fx, ['index', '--project', Dproj, '--db', DbPol, '--platform', 'Win64', '--quiet']);
    TS2.Go(Fx, ['index', Outsider, '--db', DbPol, '--platform', 'Win64', '--quiet']);
    var Polluted: string:= Snap(DbPol);
    FRec.Add('3a. the pollution landed', Polluted.Contains('outsider.pas'), Leaves(Polluted));
    Sentinel(DbPol, True);
    var FtsBefore: string:= FtsHits(DbPol, OUTSIDER_MARKER);
    // the CONTROL: --recompile leaves the out-of-root file alone (eviction is bounded to the walked roots)
    var DbPol2: string:= TT4fDb.Guard(Fx.P('polluted_recompile.sqlite'));
    TFile.Copy(DbPol, DbPol2, True);
    TS2.Go(Fx, ['index', '--project', Dproj, '--db', DbPol2, '--platform', 'Win64', '--recompile', '--quiet']);
    FRec.Add('3b. CONTROL: --recompile KEEPS the out-of-root file', Snap(DbPol2).Contains('outsider.pas'),
      'if this ever fails, eviction stopped being bounded and the convergence assertions above stopped meaning anything');
    // the REBUILD
    R:= TS2.Go(Fx, ['index', '--project', Dproj, '--db', DbPol, '--platform', 'Win64', '--rebuild', '--quiet']);
    FRec.Add('3c. --rebuild over a polluted DB exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R));
    var Rebuilt: string:= Snap(DbPol);
    FRec.Add('3c. --rebuild REMOVED the out-of-scope file', not Rebuilt.Contains('outsider.pas'), Leaves(Rebuilt));
    FRec.Add('3c. --rebuild converged on the clean project content', Rebuilt = SnapA, 'rebuilt=' + Leaves(Rebuilt) + ' vs clean=' + Leaves(SnapA));
    // 3d. the FTS5 shadow tables went with it
    var FtsAfter: string:= FtsHits(DbPol, OUTSIDER_MARKER);
    if FtsBefore.StartsWith('NOFTS') then
    begin
      FRec.Add('3d. the marker WAS in the fts index before the rebuild', True, 'SKIP: this sqlite3 has no FTS5 -- ' + FtsBefore);
      FRec.Add('3d. --rebuild left NO stranded fts5 entries', True, 'SKIP: this sqlite3 has no FTS5 -- ' + FtsBefore);
    end
    else
    begin
      FRec.Add('3d. the marker WAS in the fts index before the rebuild', StrToIntDef(FtsBefore, 0) > 0,
        'hits=' + FtsBefore + ' -- a zero here would make the next assertion vacuous');
      FRec.Add('3d. --rebuild left NO stranded fts5 entries', FtsAfter = '0',
        'hits after rebuild=' + FtsAfter + ' (string_literals must be deleted explicitly, not left to the FK cascade)');
    end;
    // 3e. rows, not the file: the schema_meta sentinel survived
    FRec.Add('3e. --rebuild deletes ROWS, not the DB file', Sentinel(DbPol, False) = SENTINEL_VALUE,
      'a dropped-and-recreated DB would lose this schema_meta row (and any settings beside it)');
    // ---- 4. --rebuild is idempotent
    TS2.Go(Fx, ['index', '--project', Dproj, '--db', DbPol, '--platform', 'Win64', '--rebuild', '--quiet']);
    FRec.Add('4. a second --rebuild produces identical content', Snap(DbPol) = SnapA, Leaves(Snap(DbPol)));
    // ---- 5. --dry-run must not wipe
    var DbDry: string:= TT4fDb.Guard(Fx.P('dryrun.sqlite'));
    TS2.Go(Fx, ['index', '--project', Dproj, '--db', DbDry, '--platform', 'Win64', '--quiet']);
    var BeforeDry: string:= Snap(DbDry);
    TS2.Go(Fx, ['index', '--project', Dproj, '--db', DbDry, '--platform', 'Win64', '--rebuild', '--dry-run', '--quiet']);
    FRec.Add('5. --rebuild --dry-run leaves the index untouched', Snap(DbDry) = BeforeDry,
      'before=' + Leaves(BeforeDry) + ' after=' + Leaves(Snap(DbDry)));
    // ---- 6. the two modes are mutually exclusive
    R:= TS2.Go(Fx, ['index', '--project', Dproj, '--db', TT4fDb.Guard(Fx.P('both.sqlite')), '--rebuild', '--recompile']);
    FRec.Add('6. --rebuild --recompile together exits 2', R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode) + '; ' + Tail(R));
    var Named: Boolean:= False;
    for var S: string in (R.StdOut + #10 + R.StdErr).Split([#10]) do
      if S.Contains('ERROR') and S.Contains('--rebuild') and S.Contains('--recompile') then
        Named:= True;
    FRec.Add('6. the error names both flags', Named, Tail(R));
    // ---- 7. the manifest arm honours the mode axis
    Fx.Put('manifest.drag-lint.json', MANIFEST);
    var Cfg: string:= Fx.P('manifest.drag-lint.json');
    var SectionDb: string:= TT4fDb.Guard(Fx.P('out\section.sqlite'));
    // 7a. the baseline: a plain `index --all`, mode defaulted
    if not DeleteFile(SectionDb) and TFile.Exists(SectionDb) then  // the section DB may not exist yet (nor its out folder)
      raise EInOutError.Create('cannot remove ' + SectionDb);
    var ROut: TDLProcResult:= TS2.Go(Fx, ['index', '--all', '--config', Cfg, '--only', 'ModeSection', '--jobs', '1']);
    FRec.Add('7a. a plain index --all exits 0', ROut.ExitCode = 0, 'exit=' + IntToStr(ROut.ExitCode));
    FRec.Add('7a. NO warning when the mode was merely defaulted', WarnLines(ROut) = 0,
      'a warning on every run is a warning nobody reads (matched=' + IntToStr(WarnLines(ROut)) + ')');
    var ASnap: string:= Snap(SectionDb);
    FRec.Add('7a. it built a correct index', HasContent(ASnap) and ASnap.Contains('app.dpr') and ASnap.Contains('formunit.dfm'), Leaves(ASnap));
    // 7b. --recompile is HONOURED: no warning, no wipe, same content (the sentinel tells an incremental walk from a full rebuild)
    Sentinel(SectionDb, True);
    var BOut: TDLProcResult:= TS2.Go(Fx, ['index', '--all', '--config', Cfg, '--only', 'ModeSection', '--jobs', '1', '--recompile']);
    FRec.Add('7b. index --all --recompile exits 0', BOut.ExitCode = 0, 'exit=' + IntToStr(BOut.ExitCode));
    FRec.Add('7b. NO warning -- the flag now does what it says', WarnLines(BOut) = 0, 'matched=' + IntToStr(WarnLines(BOut)));
    FRec.Add('7b. --recompile did NOT recreate the section DB', Sentinel(SectionDb, False) = SENTINEL_VALUE,
      'sentinel=' + Sentinel(SectionDb, False) + ' -- a deleted-and-recreated .sqlite loses it, and drops the handle the IDE plugin holds');
    FRec.Add('7b. and the content is unchanged', Snap(SectionDb) = ASnap, Leaves(Snap(SectionDb)));
    // 7c. --rebuild on the manifest arm clears ROWS and keeps the FILE (no --platform: the section DB is Win32)
    TS2.Go(Fx, ['index', Outsider, '--db', SectionDb, '--quiet']);
    FRec.Add('7c. the pollution landed', Snap(SectionDb).Contains('outsider.pas'), Leaves(Snap(SectionDb)));
    var COut: TDLProcResult:= TS2.Go(Fx, ['index', '--all', '--config', Cfg, '--only', 'ModeSection', '--jobs', '1', '--rebuild']);
    FRec.Add('7c. index --all --rebuild exits 0', COut.ExitCode = 0, 'exit=' + IntToStr(COut.ExitCode));
    FRec.Add('7c. --rebuild removed the out-of-scope file', not Snap(SectionDb).Contains('outsider.pas'), Leaves(Snap(SectionDb)));
    FRec.Add('7c. --rebuild deletes ROWS, not the DB file', Sentinel(SectionDb, False) = SENTINEL_VALUE,
      'a dropped-and-recreated DB would lose this schema_meta row (and any settings beside it)');
    FRec.Add('7c. --rebuild converged on the clean section content', Snap(SectionDb) = ASnap, Leaves(Snap(SectionDb)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2IndexRebuildRecompileTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2IndexRebuildRecompileTest.R1IndexRebuildRecompileCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('R1IndexRebuildRecompileCheck', [
    'index --project --rebuild exits 0', 'index --project --recompile exits 0', 'PROJECT scan: rebuild and recompile converge',
    'PROJECT scan: the converged content is real', 'PROJECT scan: --recompile == the default (no mode flag)', 'index <folder> --rebuild exits 0',
    'index <folder> --recompile exits 0', 'LIBRARY scan: rebuild and recompile converge', 'LIBRARY scan: the converged content is real',
    '3a. the pollution landed', '3b. CONTROL: --recompile KEEPS the out-of-root file', '3c. --rebuild over a polluted DB exits 0',
    '3c. --rebuild REMOVED the out-of-scope file', '3c. --rebuild converged on the clean project content',
    '3d. the marker WAS in the fts index before the rebuild', '3d. --rebuild left NO stranded fts5 entries',
    '3e. --rebuild deletes ROWS, not the DB file', '4. a second --rebuild produces identical content',
    '5. --rebuild --dry-run leaves the index untouched', '6. --rebuild --recompile together exits 2', '6. the error names both flags',
    '7a. a plain index --all exits 0', '7a. NO warning when the mode was merely defaulted', '7a. it built a correct index',
    '7b. index --all --recompile exits 0', '7b. NO warning -- the flag now does what it says', '7b. --recompile did NOT recreate the section DB',
    '7b. and the content is unchanged', '7c. the pollution landed', '7c. index --all --rebuild exits 0', '7c. --rebuild removed the out-of-scope file',
    '7c. --rebuild deletes ROWS, not the DB file', '7c. --rebuild converged on the clean section content']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2IndexRebuildRecompileTest);

end.
