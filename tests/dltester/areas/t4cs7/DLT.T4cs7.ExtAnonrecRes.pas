unit DLT.T4cs7.ExtAnonrecRes;

/// <summary>Twin of run_v168_EXT_ANONREC_RES.ps1 (EXT168-ANONREC resolver half): a member access through a CLASS FIELD whose type is an inline record binds to the field under that declaration (uAnonRes.THolder.FData.DA). P = positive control, X = RED until EXT168-PARSE + EXT168-RES are merged.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1. Spawned engine: index of the copied fixture tests\fixtures\v168\anonrec-res, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_ANONREC_RES.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtAnonrecResTest = class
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
    procedure T4cs7ExtAnonrecResCheck(const pId: string);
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
  ID_INS = 'instrument: member-access refs read back (>= 3)';
  ID_P1 = 'P1 pH.FData (a plain class field) bound to uAnonRes.THolder.FData';
  ID_X1 = 'X1 FData.DA inside a method -> the inline record field uAnonRes.THolder.FData.DA';
  ID_X2 = 'X2 pH.FData.DB through a chain -> uAnonRes.THolder.FData.DB';


procedure TDLT4cs7ExtAnonrecResTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7anonrecres');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\anonrec-res', Log), Log);
    var Acc: TTwinRows:= S7Sql(Fx, 'SELECT r.name_text AS name, r.start_line AS line, COALESCE(s.qualified_name, '''') AS sym FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''member-access''');
    FRec.Add(ID_INS, Acc.Count >= 3, 'got ' + IntToStr(Acc.Count));  // dl:ok magic-literal@1fe9 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    S7Want(FRec, ID_P1, Acc, 'FData', 30, 'uAnonRes.THolder.FData');
    S7Want(FRec, ID_X1, Acc, 'DA', 21, 'uAnonRes.THolder.FData.DA');  // dl:ok large-magic-number@43ca -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    S7Want(FRec, ID_X2, Acc, 'DB', 30, 'uAnonRes.THolder.FData.DB');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtAnonrecResTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtAnonrecResTest.T4cs7ExtAnonrecResCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ExtAnonrecResCheck', [ID_IX, ID_INS, ID_P1, ID_X1, ID_X2]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtAnonrecResTest);

end.
