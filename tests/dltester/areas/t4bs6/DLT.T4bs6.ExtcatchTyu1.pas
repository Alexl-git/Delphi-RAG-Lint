unit DLT.T4bs6.ExtcatchTyu1;

/// <summary>Twin of run_v167_EXTCATCH_TYU1.ps1 (DTEST4B slice 6, 1.68): a type_use ref the project does not declare gets its LIBRARY target (refs.external_target = the qualified name of the ONE library class / interface / record of that name the unit can see, external_kind = 'type'); project types, undeclared names and generic parameters keep no target.</summary>
/// <remarks>Same 14 checks as the runner (one test per Check line). Fixture tests\fixtures\v167\extcatch\tyu (lib\ indexed as the library, proj\ indexed with --library-db) is copied into the scratch folder; every engine call is a SPAWNED engine (DLT.T3s1.Common). Category t4bs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_EXTCATCH_TYU1.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs6')]
  TDLT4bs6ExtcatchTyu1Test = class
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
    procedure T1ExtcatchTyu1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

type
  TUse = record
    Found: Boolean;
    Xt: string;
    Xk: string;
    Sym: string;
  end;

function UseAt(const pRows: TTwinRows; const pUnit, pName: string; pLine: Integer): TUse;
begin
  Result:= Default(TUse);
  var N: Integer:= 0;
  for var R: Integer:= 0 to pRows.Count - 1 do
    if SameText(TPath.GetFileNameWithoutExtension(pRows.Cell(R, 'path')), pUnit) and (pRows.Cell(R, 'name') = pName) and (pRows.Cell(R, 'line') = IntToStr(pLine)) then
    begin
      Inc(N);
      Result.Xt:= pRows.Cell(R, 'xt');
      Result.Xk:= pRows.Cell(R, 'xk');
      Result.Sym:= pRows.Cell(R, 'sym');
    end;
  Result.Found:= N = 1;
end;

function Show(const pU: TUse): string;
begin
  Result:= (if pU.Found then Format('external_target=''%s'' external_kind=''%s'' symbol=''%s''', [pU.Xt, pU.Xk, pU.Sym]) else '<no such ref>');
end;

procedure Want(pRec: TC4Rec; const pUses: TTwinRows; const pId, pUnit, pName: string; pLine: Integer; const pTarget: string);
begin
  var R: TUse:= UseAt(pUses, pUnit, pName, pLine);
  var Ok: Boolean:= R.Found and (R.Xt = pTarget) and (R.Sym = '') and (if pTarget <> '' then R.Xk = 'type' else R.Xk = '');
  pRec.Add(pId, Ok, Show(R) + ' expected external_target ''' + pTarget + '''');
end;

procedure TDLT4bs6ExtcatchTyu1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs6tyu1');
  try
    TT4s.CopyTop(Fx, 'tests\fixtures\v167\extcatch\tyu\lib', 'lib');
    TT4s.CopyTop(Fx, 'tests\fixtures\v167\extcatch\tyu\proj', 'proj');
    var LibDb: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('proj.sqlite');
    var O: string:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]).Both;
    FRec.Add('library index built', TFile.Exists(LibDb), O);
    O:= TT3.Go(Fx, ['index', Fx.P('proj'), '--db', Db, '--library-db', LibDb]).Both;
    FRec.Add('project index built with --library-db', TFile.Exists(Db), O);
    var UseRows: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT f.path AS path, r.name_text AS name, r.start_line AS line, COALESCE(r.external_target, '''') AS xt, '
      + 'COALESCE(r.external_kind, '''') AS xk, COALESCE(s.qualified_name, '''') AS sym '
      + 'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''type_use''');
    FRec.Add('instrument: type_use refs read back (>= 11)', UseRows.Count >= 11, 'got ' + IntToStr(UseRows.Count));  // dl:ok magic-literal@48b4 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
    var Own: TUse:= UseAt(UseRows, 'TyuVcl', 'TOwn', 14);
    FRec.Add('P1 a project type binds by symbol_id, no library target (TOwn l14)', Own.Found and (Own.Sym = 'TyuVcl.TOwn') and (Own.Xt = ''), Show(Own));
    // controls (green before and after) and the contract (RED before TYU-1)
    Want(FRec, UseRows, 'C1 an undeclared name stays without a target (TNotDeclared l18)', 'TyuVcl', 'TNotDeclared', 18, '');  // dl:ok large-magic-number@5c7a -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    Want(FRec, UseRows, 'C2 a generic parameter is not the library type of its name (TBox<TValue>.FItem l21)', 'TyuVcl', 'TValue', 21, '');  // dl:ok large-magic-number@376d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    Want(FRec, UseRows, 'C3 a unit that uses neither library unit gets no target (TyuNone TMemo l7)', 'TyuNone', 'TMemo', 7, '');
    Want(FRec, UseRows, 'X1 TMemo in a unit that uses LibVcl only -> LibVcl.TMemo', 'TyuVcl', 'TMemo', 12, 'LibVcl.TMemo');
    Want(FRec, UseRows, 'X2 TLabel (one library declaration) -> LibVcl.TLabel', 'TyuVcl', 'TLabel', 13, 'LibVcl.TLabel');
    Want(FRec, UseRows, 'X3 a library record -> LibRtti.TValue', 'TyuVcl', 'TValue', 15, 'LibRtti.TValue');
    Want(FRec, UseRows, 'X4 TList<Integer> names the GENERIC declaration -> LibVcl.TList', 'TyuVcl', 'TList', 16, 'LibVcl.TList');
    Want(FRec, UseRows, 'X5 a bare TList names the non-generic declaration -> LibRtti.TList', 'TyuVcl', 'TList', 17, 'LibRtti.TList');  // dl:ok large-magic-number@2beb -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    Want(FRec, UseRows, 'X6 TMemo in a unit that uses LibFmx only -> LibFmx.TMemo', 'TyuFmx', 'TMemo', 10, 'LibFmx.TMemo');
    Want(FRec, UseRows, 'X7 both units used: the one used LAST wins -> LibVcl.TMemo', 'TyuBoth', 'TMemo', 10, 'LibVcl.TMemo');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs6ExtcatchTyu1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs6ExtcatchTyu1Test.T1ExtcatchTyu1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExtcatchTyu1Check', ['library index built',
    'project index built with --library-db',
    'instrument: type_use refs read back (>= 11)',
    'P1 a project type binds by symbol_id, no library target (TOwn l14)',
    'C1 an undeclared name stays without a target (TNotDeclared l18)',
    'C2 a generic parameter is not the library type of its name (TBox<TValue>.FItem l21)',
    'C3 a unit that uses neither library unit gets no target (TyuNone TMemo l7)',
    'X1 TMemo in a unit that uses LibVcl only -> LibVcl.TMemo',
    'X2 TLabel (one library declaration) -> LibVcl.TLabel',
    'X3 a library record -> LibRtti.TValue',
    'X4 TList<Integer> names the GENERIC declaration -> LibVcl.TList',
    'X5 a bare TList names the non-generic declaration -> LibRtti.TList',
    'X6 TMemo in a unit that uses LibFmx only -> LibFmx.TMemo',
    'X7 both units used: the one used LAST wins -> LibVcl.TMemo']);
  TDUnitX.RegisterTestFixture(TDLT4bs6ExtcatchTyu1Test);

end.
