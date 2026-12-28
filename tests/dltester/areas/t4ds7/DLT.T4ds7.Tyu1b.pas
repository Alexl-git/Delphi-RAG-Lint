unit DLT.T4ds7.Tyu1b;

/// <summary>Twin of run_v167_TYU1B.ps1: which declarations of the PROJECT index keep the library type-use stream from offering a type_use its LIBRARY target: a scoped enum value never counts, a declaration in a project COPY of a library unit counts only for a site in that unit, and the oracle no longer offers a type declared in the IMPLEMENTATION section of a used unit; three phases (plain project unit, hand-written project_copies rows, rows removed again).</summary>
/// <remarks>All 32 checks (1:1); since 2.11 a project declaration that the site cannot see does not hide the library type (P2, P4, P5, P9, P10 expected no target before). P9 and P10 therefore no longer prove that the pass clears its own target when the copy row goes: the answer is the same with and without the row. Fixture tests\fixtures\v167\tyu1b copied to a scratch folder, a private library DB, settings.conditionalCopies pinned off by a local .drag-lint.json; the project_copies rows are written by hand through the engine's sqlite3.dll (TT47.SqliteExec), as the runner does with a C# shim. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_TYU1B.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7Tyu1bTest = class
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
    procedure T1Tyu1bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T4ds7.Common;

type
  /// <summary>One run: the fixture, the marker lines and the type_use rows read back.</summary>
  TTyuRun = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FFxDir: string;  // dl:ok field-could-be-local@d77e -- REVIEWED 2026-12-06 DTEST4D: state kept as fields like the runner script variables it mirrors
    FProjDb: string;
    FLines: TDictionary<string, Integer>;
    function UseRows: TTwinRows;
    function UseAt(const pAll: TTwinRows; const pUnit, pName, pMarker: string): Integer;
    function Show(const pAll: TTwinRows; pRow: Integer): string;
    procedure Want(const pAll: TTwinRows; const pN, pUnit, pName, pMarker, pTarget: string);
    procedure Bound(const pAll: TTwinRows; const pN, pUnit, pName, pMarker, pSym: string);
    procedure Controls(const pAll: TTwinRows; const pTag: string);
  public
    /// <summary>Creates the run.</summary>
    /// <param name="pRec">The recorder.</param>
    constructor Create(pRec: TC4Rec);
    /// <summary>Frees the marker table.</summary>
    destructor Destroy; override;
    /// <summary>Runs the whole script.</summary>
    /// <param name="pFx">The scratch folder.</param>
    procedure Go(pFx: TC4Fx);
  end;

constructor TTyuRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FLines:= TDictionary<string, Integer>.Create;
end;

destructor TTyuRun.Destroy;
begin
  FLines.Free;
  inherited;
end;

function TTyuRun.UseRows: TTwinRows;
begin
  Result:= TT3.Sql(FFx, FProjDb, 'SELECT f.path AS path, r.name_text AS name, r.start_line AS line, COALESCE(r.external_target, '''') AS xt, ' +
    'COALESCE(r.external_kind, '''') AS xk, COALESCE(s.qualified_name, '''') AS sym ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''type_use''');
end;

function TTyuRun.UseAt(const pAll: TTwinRows; const pUnit, pName, pMarker: string): Integer;
begin
  Result:= -1;
  var Hits: Integer:= 0;
  for var R: Integer:= 0 to pAll.Count - 1 do
    if SameText(TPath.GetFileNameWithoutExtension(pAll.Cell(R, 'path')), pUnit) and SameText(pAll.Cell(R, 'name'), pName) and (pAll.Cell(R, 'line') = IntToStr(FLines[pMarker])) then  // dl:ok dictionary-get-without-check@a38f -- REVIEWED 2026-12-06 DTEST4D: marker table filled from the fixture just read: a missing marker raising is the runner marker-not-found failure
    begin
      Result:= R;
      Inc(Hits);
    end;
  if Hits <> 1 then
    Result:= -1;
end;

function TTyuRun.Show(const pAll: TTwinRows; pRow: Integer): string;  // dl:ok method-could-be-static@c44b -- REVIEWED 2026-12-06 DTEST4D: helper kept beside the run state like the runner function it mirrors
begin
  Result:= (if pRow < 0 then '<no such ref>' else Format('external_target=''%s'' external_kind=''%s'' symbol=''%s''', [pAll.Cell(pRow, 'xt'), pAll.Cell(pRow, 'xk'), pAll.Cell(pRow, 'sym')]));
end;

procedure TTyuRun.Want(const pAll: TTwinRows; const pN, pUnit, pName, pMarker, pTarget: string);
begin
  var R: Integer:= UseAt(pAll, pUnit, pName, pMarker);
  var Ok: Boolean:= (R >= 0) and (pAll.Cell(R, 'xt') = pTarget) and (pAll.Cell(R, 'sym') = '') and (if pTarget <> '' then pAll.Cell(R, 'xk') = 'type' else pAll.Cell(R, 'xk') = '');
  FRec.Add(pN, Ok, Show(pAll, R) + ' expected external_target ''' + pTarget + ''', no symbol');
end;

procedure TTyuRun.Bound(const pAll: TTwinRows; const pN, pUnit, pName, pMarker, pSym: string);
begin
  var R: Integer:= UseAt(pAll, pUnit, pName, pMarker);
  FRec.Add(pN, (R >= 0) and (pAll.Cell(R, 'sym') = pSym) and (pAll.Cell(R, 'xt') = ''), Show(pAll, R) + ' expected symbol ''' + pSym + ''', no external_target');
end;

procedure TTyuRun.Controls(const pAll: TTwinRows; const pTag: string);
begin
  Bound(pAll, 'P1' + pTag + ' a visible project class wins by symbol_id (U5 TShadowed)', 'TyuUse', 'TShadowed', 'U5', 'TyuOwn.TShadowed');
  Want(pAll, 'P2' + pTag + ' a project class the site cannot see leaves the library one (V1 TShadowed)', 'TyuUse2', 'TShadowed', 'V1', 'LibCore.TShadowed');
  Want(pAll, 'P3' + pTag + ' an UNSCOPED project enum value still declines (U4 TLoose)', 'TyuUse', 'TLoose', 'U4', '');
end;

procedure TTyuRun.Go(pFx: TC4Fx);
const
  CCopiesDdl = 'CREATE TABLE IF NOT EXISTS project_copies (file_id INTEGER PRIMARY KEY REFERENCES files(id) ON DELETE CASCADE, ' +
    'library_db TEXT NOT NULL, library_fp TEXT NOT NULL, symbols TEXT NOT NULL, copied_at_unix INTEGER NOT NULL)';
begin
  FFx:= pFx;
  pFx.CopyFixture('tests\fixtures\v167\tyu1b', 'tyu1b');
  FFxDir:= pFx.P('tyu1b');
  var Dproj: string:= FFxDir + '\ProjT.dproj';
  var LibDb: string:= pFx.P('lib.sqlite');
  FProjDb:= pFx.P('projT.sqlite');
  pFx.Cwd:= pFx.Work;  // only the explicit --db / --library-db count
  TFile.WriteAllText(pFx.P('.drag-lint.json'), '{ "settings": { "conditionalCopies": "off" } }', TEncoding.ASCII);
  TT47.ScanMarkers(FFxDir, ['TyuUse.pas', 'TyuUse2.pas'], '// ([UV]\d+)\b', FLines);
  var Lc: TArray<string>:= TFile.ReadAllLines(FFxDir + '\lib\LibCopy.pas');
  for var I: Integer:= 0 to High(Lc) do
  begin
    if TRegEx.IsMatch(Lc[I], '^\s*InCopy:') then
      FLines.AddOrSetValue('InCopy', I + 1);
    if TRegEx.IsMatch(Lc[I], '^\s*InImpl:') then
      FLines.AddOrSetValue('InImpl', I + 1);
  end;
  var Keys: TArray<string>:= FLines.Keys.ToArray;
  TArray.Sort<string>(Keys);
  FRec.Add('I0 fixture markers U1..U8, V1..V3, InCopy, InImpl found', FLines.Count = 13, 'found: ' + string.Join(',', Keys));  // dl:ok magic-literal@5ebe -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
  var R1: TDLProcResult:= TT3.Go(pFx, ['index', FFxDir + '\lib', '--db', LibDb]);
  var R2: TDLProcResult:= TT3.Go(pFx, ['index', FFxDir + '\lib2', '--db', LibDb]);
  FRec.Add('I1 private library (lib\LibCopy + lib2\LibCore) built', (R1.ExitCode = 0) and (R2.ExitCode = 0) and TFile.Exists(LibDb), R1.Both + #10 + R2.Both);
  var Rp: TDLProcResult:= TT3.Go(pFx, ['index', '--project', Dproj, '--db', FProjDb, '--library-db', LibDb]);
  FRec.Add('I2 ProjT indexed against the private library', (Rp.ExitCode = 0) and TFile.Exists(FProjDb), Rp.Both);
  var Held: TTwinRows:= TT3.Sql(pFx, FProjDb, 'SELECT path FROM files WHERE lower(path) LIKE ''%\libcopy.pas'' OR lower(path) LIKE ''%\libcore.pas''');
  FRec.Add('I3 the project index holds LibCopy.pas (search path) and not LibCore.pas (library only)', (Held.Count = 1) and Held.Cell(0, 'path').ToLower.EndsWith('\libcopy.pas'), 'held: ' + Held.Cell(0, 'path'));
  // phase 1: LibCopy is a plain project unit (no project_copies row)
  var U1: TTwinRows:= UseRows;
  FRec.Add('I4 type_use refs read back (>= 11)', U1.Count >= 11, 'got ' + IntToStr(U1.Count));  // dl:ok magic-literal@833f -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
  Controls(U1, '');
  Want(U1, 'P4 a PROJECT unit''s implementation-section record leaves the library one (U3 TComparer, LibCopy not a copy)', 'TyuUse', 'TComparer', 'U3', 'LibCore.TComparer');
  Want(U1, 'P5 a PROJECT unit''s class the site cannot see leaves the library one (V2 TCopyThing, LibCopy not a copy)', 'TyuUse2', 'TCopyThing', 'V2', 'LibCore.TCopyThing');
  Bound(U1, 'P11 two project units declaring TDup: the one used last wins by symbol_id (U8)', 'TyuUse', 'TDup', 'U8', 'LibCopy2.TDup');
  Want(U1, 'X1 a SCOPED project enum value hides no bare name -> LibCore.TPlain (U2)', 'TyuUse', 'TPlain', 'U2', 'LibCore.TPlain');
  Want(U1, 'X2 a scoped value of a used unit hides no bare name -> LibCore.TBase (U1)', 'TyuUse', 'TBase', 'U1', 'LibCore.TBase');
  Want(U1, 'X3 nor in the unit that declares the value -> LibCore.TBase (LibCopy InCopy)', 'LibCopy', 'TBase', 'InCopy', 'LibCore.TBase');
  Want(U1, 'X9 a library type in the IMPLEMENTATION of a used unit is not visible: LibHidden used last, still LibCore.TStore (V3)', 'TyuUse2', 'TStore', 'V3', 'LibCore.TStore');
  // phase 2: LibCopy is a project COPY (row written by hand), resolve again
  var Rc: Integer:= TT47.SqliteExec(TPath.Combine(TPath.GetDirectoryName(TT3.Exe), 'sqlite3.dll'), FProjDb, CCopiesDdl + '; DELETE FROM project_copies; INSERT INTO project_copies ' +
    '(file_id, library_db, library_fp, symbols, copied_at_unix) SELECT id, ''' + LibDb.Replace('''', '''''') + ''', '''', ''tyu1b'', 0 ' +
    'FROM files WHERE lower(path) LIKE ''%\libcopy.pas'' OR lower(path) LIKE ''%\libcopy2.pas''');
  var N: Integer:= TT3.Sql(pFx, FProjDb, 'SELECT file_id FROM project_copies').Count;
  FRec.Add('I5 project_copies rows for LibCopy.pas and LibCopy2.pas written by hand', (Rc = 0) and (N = 2), Format('rc=%d rows=%d', [Rc, N]));
  var Rx: TDLProcResult:= TT3.Go(pFx, ['index', '--project', Dproj, '--db', FProjDb, '--library-db', LibDb, '--resolve-only']);
  FRec.Add('I6 resolve pass with the copy row', Rx.ExitCode = 0, Rx.Both);
  var U2: TTwinRows:= UseRows;
  Controls(U2, ' (copy)');
  Bound(U2, 'P6 the copy''s visible class stays the project type stream''s (U6 TCopyThing -> LibCopy.TCopyThing)', 'TyuUse', 'TCopyThing', 'U6', 'LibCopy.TCopyThing');
  Bound(U2, 'P7 a site in the copy binds the copy''s own implementation record (InImpl TComparer)', 'LibCopy', 'TComparer', 'InImpl', 'LibCopy.TComparer');
  var G: Integer:= UseAt(U2, 'TyuUse', 'TCopyGen', 'U7');
  FRec.Add('P8 a generic class of the copy never gets a library target (U7 TCopyGen<Integer>): bound by symbol or declined', (G >= 0) and (U2.Cell(G, 'xt') = ''), Show(U2, G));
  Bound(U2, 'P12 two COPIES declaring TDup stay the project type stream''s: the one used last by symbol_id, no target (U8)', 'TyuUse', 'TDup', 'U8', 'LibCopy2.TDup');
  Want(U2, 'X4 a copy''s implementation-section record is not a project declaration -> LibCore.TComparer (U3)', 'TyuUse', 'TComparer', 'U3', 'LibCore.TComparer');
  Want(U2, 'X5 a copy''s class the site cannot see is not a project declaration -> LibCore.TCopyThing (V2)', 'TyuUse2', 'TCopyThing', 'V2', 'LibCore.TCopyThing');
  Want(U2, 'X6 the copy''s scoped value still hides nothing -> LibCore.TBase (U1)', 'TyuUse', 'TBase', 'U1', 'LibCore.TBase');
  Want(U2, 'X7 a site inside the copy (System.JSON''s shape in Loader) -> LibCore.TBase (InCopy)', 'LibCopy', 'TBase', 'InCopy', 'LibCore.TBase');
  Want(U2, 'X8 the scoped project value with the copy row -> LibCore.TPlain (U2)', 'TyuUse', 'TPlain', 'U2', 'LibCore.TPlain');
  // phase 3: the row removed again -- the stream clears its own targets
  Rc:= TT47.SqliteExec(TPath.Combine(TPath.GetDirectoryName(TT3.Exe), 'sqlite3.dll'), FProjDb, CCopiesDdl + '; DELETE FROM project_copies');
  var Rz: TDLProcResult:= TT3.Go(pFx, ['index', '--project', Dproj, '--db', FProjDb, '--library-db', LibDb, '--resolve-only']);
  var U3: TTwinRows:= UseRows;
  FRec.Add('I7 resolve pass without the copy row', (Rc = 0) and (Rz.ExitCode = 0), Rz.Both);
  Want(U3, 'P9 without the row U3 TComparer is the library one still', 'TyuUse', 'TComparer', 'U3', 'LibCore.TComparer');
  Want(U3, 'P10 without the row V2 TCopyThing is the library one still', 'TyuUse2', 'TCopyThing', 'V2', 'LibCore.TCopyThing');
  pFx.Cwd:= '';
end;

procedure TDLT4ds7Tyu1bTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7tyu1b');
  var Run: TTyuRun:= TTyuRun.Create(FRec);
  try
    Run.Go(Fx);
  finally
    Run.Free;
    Fx.Free;
  end;
end;


procedure TDLT4ds7Tyu1bTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7Tyu1bTest.T1Tyu1bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Tyu1bCheck', [
    'I0 fixture markers U1..U8, V1..V3, InCopy, InImpl found',
    'I1 private library (lib\LibCopy + lib2\LibCore) built',
    'I2 ProjT indexed against the private library',
    'I3 the project index holds LibCopy.pas (search path) and not LibCore.pas (library only)',
    'I4 type_use refs read back (>= 11)',
    'I5 project_copies rows for LibCopy.pas and LibCopy2.pas written by hand',
    'I6 resolve pass with the copy row',
    'P8 a generic class of the copy never gets a library target (U7 TCopyGen<Integer>): bound by symbol or declined',
    'I7 resolve pass without the copy row',
    'P4 a PROJECT unit''s implementation-section record leaves the library one (U3 TComparer, LibCopy not a copy)',
    'P5 a PROJECT unit''s class the site cannot see leaves the library one (V2 TCopyThing, LibCopy not a copy)',
    'P11 two project units declaring TDup: the one used last wins by symbol_id (U8)',
    'X1 a SCOPED project enum value hides no bare name -> LibCore.TPlain (U2)',
    'X2 a scoped value of a used unit hides no bare name -> LibCore.TBase (U1)',
    'X3 nor in the unit that declares the value -> LibCore.TBase (LibCopy InCopy)',
    'X9 a library type in the IMPLEMENTATION of a used unit is not visible: LibHidden used last, still LibCore.TStore (V3)',
    'P6 the copy''s visible class stays the project type stream''s (U6 TCopyThing -> LibCopy.TCopyThing)',
    'P7 a site in the copy binds the copy''s own implementation record (InImpl TComparer)',
    'P12 two COPIES declaring TDup stay the project type stream''s: the one used last by symbol_id, no target (U8)',
    'X4 a copy''s implementation-section record is not a project declaration -> LibCore.TComparer (U3)',
    'X5 a copy''s class the site cannot see is not a project declaration -> LibCore.TCopyThing (V2)',
    'X6 the copy''s scoped value still hides nothing -> LibCore.TBase (U1)',
    'X7 a site inside the copy (System.JSON''s shape in Loader) -> LibCore.TBase (InCopy)',
    'X8 the scoped project value with the copy row -> LibCore.TPlain (U2)',
    'P9 without the row U3 TComparer is the library one still',
    'P10 without the row V2 TCopyThing is the library one still',
    'P1 a visible project class wins by symbol_id (U5 TShadowed)',
    'P2 a project class the site cannot see leaves the library one (V1 TShadowed)',
    'P3 an UNSCOPED project enum value still declines (U4 TLoose)',
    'P1 (copy) a visible project class wins by symbol_id (U5 TShadowed)',
    'P2 (copy) a project class the site cannot see leaves the library one (V1 TShadowed)',
    'P3 (copy) an UNSCOPED project enum value still declines (U4 TLoose)']);
  TDUnitX.RegisterTestFixture(TDLT4ds7Tyu1bTest);

end.