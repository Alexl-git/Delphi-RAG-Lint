unit DLT.T4cs7.ExtOvlocal;

/// <summary>Twin of run_v168_EXT_OVLOCAL.ps1 (EXT168-OVLOCAL): two overloads of a method that each declare a local type of the SAME name keep their own: a member access through a local of such a type binds to the field of ITS overload (OvLoc.TStrm.Read.TWordBytes.W at line 19 vs 33). P = positive controls, X = the extraction contract.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1. Spawned engine: index of the copied fixture tests\fixtures\v168\ovlocal, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_OVLOCAL.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtOvlocalTest = class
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
    procedure T4cs7ExtOvlocalCheck(const pId: string);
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
  ID_INS = 'instrument: member-access refs read back (6)';
  ID_P1 = 'P1 non-overloaded Peek: p.Lo bound to its local TPair.Lo';
  ID_P2 = 'P2 non-overloaded Peek: p.Hi bound to its local TPair.Hi';
  ID_P3 = 'P3 the two local TWordBytes types hang under DIFFERENT overloads (decl lines 8 and 9)';
  ID_X1 = 'X1 Read #1 t.W -> its own TWordBytes.W (line 19)';
  ID_X2 = 'X2 Read #1 t.B -> its own TWordBytes.B (line 20)';
  ID_X3 = 'X3 Read #2 t.W -> its own TWordBytes.W (line 33)';
  ID_X4 = 'X4 Read #2 t.B -> its own TWordBytes.B (line 34)';


procedure TDLT4cs7ExtOvlocalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7ovlocal');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\ovlocal', Log), Log);
    var Acc: TTwinRows:= S7Sql(Fx, 'SELECT r.name_text AS name, r.start_line AS line, COALESCE(s.qualified_name, '''') AS sym, COALESCE(s.start_line, 0) AS sline FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''member-access''');
    FRec.Add(ID_INS, Acc.Count = 6, 'got ' + IntToStr(Acc.Count));  // dl:ok magic-literal@c2b1 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    S7Want(FRec, ID_P1, Acc, 'Lo', 52, 'OvLoc.TStrm.Peek.TPair.Lo', 46);  // dl:ok large-magic-number@dc0e -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    S7Want(FRec, ID_P2, Acc, 'Hi', 53, 'OvLoc.TStrm.Peek.TPair.Hi', 47);  // dl:ok large-magic-number@de4a -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    var Lt: TTwinRows:= S7Sql(Fx, 'SELECT t.parent_id AS pid, p.start_line AS pline FROM symbols t JOIN symbols p ON p.id = t.parent_id WHERE t.qualified_name = ''OvLoc.TStrm.Read.TWordBytes''');
    var Lines: TList<Integer>:= TList<Integer>.Create;
    try
      for var I: Integer:= 0 to Lt.Count - 1 do
        Lines.Add(StrToIntDef(Lt.Cell(I, 'pline'), 0));
      Lines.Sort;
      var Joined: string:= '';
      for var L: Integer in Lines do
        Joined:= Joined + (if Joined = '' then '' else ',') + IntToStr(L);
      FRec.Add(ID_P3, (Lt.Count = 2) and (Joined = '8,9'), 'got parent decl lines ' + Joined);
    finally
      Lines.Free;
    end;
    S7Want(FRec, ID_X1, Acc, 'W', 25, 'OvLoc.TStrm.Read.TWordBytes.W', 19);  // dl:ok large-magic-number@fd90 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    S7Want(FRec, ID_X2, Acc, 'B', 26, 'OvLoc.TStrm.Read.TWordBytes.B', 20);  // dl:ok large-magic-number@1b5b -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    S7Want(FRec, ID_X3, Acc, 'W', 39, 'OvLoc.TStrm.Read.TWordBytes.W', 33);  // dl:ok large-magic-number@8d91 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
    S7Want(FRec, ID_X4, Acc, 'B', 40, 'OvLoc.TStrm.Read.TWordBytes.B', 34);  // dl:ok large-magic-number@2109 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtOvlocalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtOvlocalTest.T4cs7ExtOvlocalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ExtOvlocalCheck', [ID_IX, ID_INS, ID_P1, ID_P2, ID_P3, ID_X1, ID_X2, ID_X3, ID_X4]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtOvlocalTest);

end.
