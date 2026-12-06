unit DLT.T4as1.LibraryRootSymbol;

/// <summary>Twin of run_library_root_symbol.ps1: a library (.dpr `library T2Lib`) gets a root symbol of kind program with no parent, its declarations are parented to it and qualified T2Lib.*, its uses clause is recorded (section program), and units / params keep their own parents.</summary>
/// <remarks>Same 7 checks as the runner (L1, L2 x3, L3, C1, C2). The fixture is the repo's tests\fixtures\t2-library-root-150 copied into the scratch folder; the engine is SPAWNED and sql --json rows are positional (mapped onto the column aliases). Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_root_symbol.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1LibraryRootSymbolTest = class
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
    procedure T1LibRootCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as1.Common;

const
  InLib = 'f.path LIKE ''%\T2Lib.dpr''';

procedure TDLT4as1LibraryRootSymbolTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1libroot');
  try
    Fx.CopyFixture('tests\fixtures\t2-library-root-150', 'fx');
    var Db: string:= Fx.P('libroot.sqlite');
    TT4.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var P: TTwinRows:= TT4.Sql(Fx, Db, 'SELECT s.id AS id, s.kind AS kind, s.parent_id AS pid FROM symbols s JOIN files f ON f.id=s.file_id WHERE ' + InLib + ' AND s.name=''T2Lib''');  // dl:ok sql-injection-concat@3993 -- REVIEWED 2026-12-06 DTEST4A: fixed fixture query text assembled from constants of this twin, never from external input
    FRec.Add('L1 T2Lib.dpr has a root symbol T2Lib (kind program, parent NULL)', (P.Count = 1) and (P.Cell(0, 'kind') = 'program') and (P.Cell(0, 'pid') = ''), 'rows=' + IntToStr(P.Count));
    var LibId: string:= (if P.Count = 1 then P.Cell(0, 'id') else '-1');
    for var N: string in ['CLibVer', 'GLibCount', 'LibAdd'] do
    begin
      var R: TTwinRows:= TT4.Sql(Fx, Db, 'SELECT s.parent_id AS pid, s.qualified_name AS qn FROM symbols s JOIN files f ON f.id=s.file_id WHERE ' + InLib + ' AND s.name=''' + N + '''');  // dl:ok sql-injection-concat@0fef -- REVIEWED 2026-12-06 DTEST4A: fixed fixture query text assembled from constants of this twin, never from external input
      FRec.Add('L2 ' + N + ' parented to the library root, qualified T2Lib.' + N, (R.Count = 1) and (R.Cell(0, 'pid') = LibId) and (R.Cell(0, 'qn') = 'T2Lib.' + N), 'rows=' + IntToStr(R.Count));
    end;
    var U: TTwinRows:= TT4.Sql(Fx, Db, 'SELECT uu.unit_name AS un, uu.section AS sec FROM unit_uses uu JOIN files f ON f.id=uu.file_id WHERE ' + InLib);  // dl:ok sql-injection-concat@a052 -- REVIEWED 2026-12-06 DTEST4A: fixed fixture query text assembled from constants of this twin, never from external input
    FRec.Add('L3 the library uses clause is recorded: uT2LibUnit, section program', (U.Count = 1) and (U.Cell(0, 'un') = 'uT2LibUnit') and (U.Cell(0, 'sec') = 'program'), 'rows=' + IntToStr(U.Count));
    var C: TTwinRows:= TT4.Sql(Fx, Db, 'SELECT count(*) AS n FROM symbols WHERE kind=''unit'' AND parent_id IS NULL AND name=''uT2LibUnit''');
    FRec.Add('C1 control: uT2LibUnit stays kind unit, parent NULL', (C.Count = 1) and (C.Cell(0, 'n') = '1'));
    var A: TTwinRows:= TT4.Sql(Fx, Db, 'SELECT ps.name AS pn FROM symbols s JOIN symbols ps ON ps.id=s.parent_id JOIN files f ON f.id=s.file_id WHERE ' + InLib + ' AND s.kind=''param'' AND s.name=''A''');  // dl:ok sql-injection-concat@9a43 -- REVIEWED 2026-12-06 DTEST4A: fixed fixture query text assembled from constants of this twin, never from external input
    FRec.Add('C2 control: param A keeps its routine parent LibAdd', (A.Count = 1) and (A.Cell(0, 'pn') = 'LibAdd'), 'rows=' + IntToStr(A.Count));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1LibraryRootSymbolTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1LibraryRootSymbolTest.T1LibRootCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LibRootCheck', ['L1 T2Lib.dpr has a root symbol T2Lib (kind program, parent NULL)', 'L2 CLibVer parented to the library root, qualified T2Lib.CLibVer',
    'L2 GLibCount parented to the library root, qualified T2Lib.GLibCount', 'L2 LibAdd parented to the library root, qualified T2Lib.LibAdd',
    'L3 the library uses clause is recorded: uT2LibUnit, section program', 'C1 control: uT2LibUnit stays kind unit, parent NULL', 'C2 control: param A keeps its routine parent LibAdd']);
  TDUnitX.RegisterTestFixture(TDLT4as1LibraryRootSymbolTest);

end.
