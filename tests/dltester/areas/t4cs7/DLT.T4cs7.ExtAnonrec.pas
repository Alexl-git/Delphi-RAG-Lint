unit DLT.T4cs7.ExtAnonrec;

/// <summary>Twin of run_v168_EXT_ANONREC.ps1 (EXT168-ANONREC): fields of an ANONYMOUS record type declared on a global variable (and on a class field) belong to that variable (uAnon.GVar.GI, parent = GVar) and a member access GVar.GI binds to the field. P = positive controls, X = the extraction contract.</summary>
/// <remarks>12 runner checks -> 12 tests, 1:1. Spawned engine: index of the copied fixture tests\fixtures\v168\anonrec, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_ANONREC.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtAnonrecTest = class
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
    procedure T4cs7ExtAnonrecCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T4cs7.Common;

const
  ID_IX = 'index built';
  ID_INS = 'instrument: symbols read back (>= 7)';
  ID_P1 = 'P1 named record field: uAnon.TNamed.NI, parent uAnon.TNamed';
  ID_P2 = 'P2 GNamed.NI member access bound to uAnon.TNamed.NI';
  ID_P3 = 'P3 GVar itself is a unit var uAnon.GVar';
  ID_X1 = 'X1 anonymous-record field GI: qualified uAnon.GVar.GI, parent uAnon.GVar';
  ID_X2 = 'X2 anonymous-record field GS: qualified uAnon.GVar.GS, parent uAnon.GVar';
  ID_X3 = 'X3 no unit-level orphan field uAnon.GI / uAnon.GS';
  ID_X4 = 'X4 GVar.GI member access bound to uAnon.GVar.GI';
  ID_P4 = 'P4 plain class field uAnonFld.THolder.FPlain, parent uAnonFld.THolder';
  ID_X5 = 'X5 anonymous-record class field member DA: qualified uAnonFld.THolder.FData.DA, parent uAnonFld.THolder.FData';
  ID_X6 = 'X6 no class-level orphan uAnonFld.THolder.DA / DB';

function ShowField(const pSyms: TTwinRows; pRow: Integer): string;
begin
  if pRow < 0 then
    Exit('<no single field row>');
  Result:= 'q=''' + pSyms.Cell(pRow, 'q') + ''' parent=''' + pSyms.Cell(pRow, 'parent') + ''' line=' + pSyms.Cell(pRow, 'line');
end;
procedure TDLT4cs7ExtAnonrecTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7anonrec');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\anonrec', Log), Log);
    var Syms: TTwinRows:= S7Sql(Fx, 'SELECT s.kind AS kind, s.name AS name, s.qualified_name AS q, s.start_line AS line, COALESCE(p.qualified_name, '''') AS parent FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id');
    FRec.Add(ID_INS, Syms.Count >= 7, 'got ' + IntToStr(Syms.Count));  // dl:ok magic-literal@4df0 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Acc: TTwinRows:= S7Sql(Fx, 'SELECT r.name_text AS name, r.start_line AS line, COALESCE(s.qualified_name, '''') AS sym FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''member-access''');
    var NI: Integer:= S7One(Syms, ['kind', 'field', 'name', 'NI']);
    FRec.Add(ID_P1, (NI >= 0) and SameText(Syms.Cell(NI, 'q'), 'uAnon.TNamed.NI') and SameText(Syms.Cell(NI, 'parent'), 'uAnon.TNamed'), ShowField(Syms, NI));
    S7Want(FRec, ID_P2, Acc, 'NI', 25, 'uAnon.TNamed.NI');  // dl:ok large-magic-number@e5a2 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_P3, Syms.CountWhere(['q', 'uAnon.GVar', 'kind', 'var']) = 1, 'rows=' + IntToStr(Syms.CountWhere(['q', 'uAnon.GVar'])));
    var GI: Integer:= S7One(Syms, ['kind', 'field', 'name', 'GI']);
    var GS: Integer:= S7One(Syms, ['kind', 'field', 'name', 'GS']);
    FRec.Add(ID_X1, (GI >= 0) and SameText(Syms.Cell(GI, 'q'), 'uAnon.GVar.GI') and SameText(Syms.Cell(GI, 'parent'), 'uAnon.GVar'), ShowField(Syms, GI));
    FRec.Add(ID_X2, (GS >= 0) and SameText(Syms.Cell(GS, 'q'), 'uAnon.GVar.GS') and SameText(Syms.Cell(GS, 'parent'), 'uAnon.GVar'), ShowField(Syms, GS));
    FRec.Add(ID_X3, (Syms.CountWhere(['q', 'uAnon.GI']) + Syms.CountWhere(['q', 'uAnon.GS'])) = 0, 'orphans present');
    S7Want(FRec, ID_X4, Acc, 'GI', 24, 'uAnon.GVar.GI');
    var DA: Integer:= S7One(Syms, ['kind', 'field', 'name', 'DA']);
    FRec.Add(ID_P4, (Syms.CountWhere(['q', 'uAnonFld.THolder.FPlain']) = 1) and (Syms.CountWhere(['q', 'uAnonFld.THolder.FPlain', 'parent', 'uAnonFld.THolder']) = 1), 'rows=' + IntToStr(Syms.CountWhere(['q', 'uAnonFld.THolder.FPlain'])));
    FRec.Add(ID_X5, (DA >= 0) and SameText(Syms.Cell(DA, 'q'), 'uAnonFld.THolder.FData.DA') and SameText(Syms.Cell(DA, 'parent'), 'uAnonFld.THolder.FData'), ShowField(Syms, DA));
    FRec.Add(ID_X6, (Syms.CountWhere(['q', 'uAnonFld.THolder.DA']) + Syms.CountWhere(['q', 'uAnonFld.THolder.DB'])) = 0, 'orphans present');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtAnonrecTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtAnonrecTest.T4cs7ExtAnonrecCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ExtAnonrecCheck', [ID_IX, ID_INS, ID_P1, ID_P2, ID_P3, ID_X1, ID_X2, ID_X3, ID_X4, ID_P4, ID_X5, ID_X6]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtAnonrecTest);

end.
