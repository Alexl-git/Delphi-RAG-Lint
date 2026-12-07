unit DLT.T4cs7.ExtNoretfwd;

/// <summary>Twin of run_v168_EXT_NORETFWD.ps1 (EXT168-NORETFWD): a routine whose `noreturn` directive stands only on the body header (a forward declaration without it) is still stored noreturn: symbols.directives and symbol_extras.noreturn. P = positive controls, X = the extraction contract.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1. Spawned engine: index of the copied fixture tests\fixtures\v168\noretfwd, then `sql --json`. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v168_EXT_NORETFWD.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7ExtNoretfwdTest = class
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
    procedure T4cs7ExtNoretfwdCheck(const pId: string);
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
  ID_INS = 'instrument: routines read back (3)';
  ID_P1 = 'P1 Fail1 (interface header noreturn): directives noreturn';
  ID_P2 = 'P2 Fail1: symbol_extras.noreturn = 1';
  ID_P3 = 'P3 Run is not noreturn';
  ID_P4 = 'P4 Fail2 forward + body = ONE symbol row (decl line 10, impl line 25)';
  ID_X1 = 'X1 Fail2 (noreturn only on the body header): directives noreturn';
  ID_X2 = 'X2 Fail2: symbol_extras.noreturn = 1';

function Show(const pSyms: TTwinRows; pRow: Integer): string;
begin
  if pRow < 0 then
    Exit('<no single row>');
  Result:= 'line=' + pSyms.Cell(pRow, 'line') + ' impl=' + pSyms.Cell(pRow, 'impl') + ' directives=''' + pSyms.Cell(pRow, 'dir') + ''' noreturn=' + pSyms.Cell(pRow, 'nr');
end;
procedure TDLT4cs7ExtNoretfwdTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7noretfwd');
  try
    var Log: string;
    FRec.Add(ID_IX, S7IndexFixture(Fx, 'tests\fixtures\v168\noretfwd', Log), Log);
    var Syms: TTwinRows:= S7Sql(Fx, 'SELECT s.qualified_name AS q, s.start_line AS line, COALESCE(s.impl_start_line, 0) AS impl, COALESCE(s.directives, '''') AS dir, COALESCE(x.noreturn, 0) AS nr FROM symbols s LEFT JOIN symbol_extras x ON x.symbol_id = s.id WHERE s.kind IN (''procedure'', ''function'')');
    FRec.Add(ID_INS, Syms.Count = 3, 'got ' + IntToStr(Syms.Count));  // dl:ok magic-literal@5548 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var F1: Integer:= S7One(Syms, ['q', 'NrFwd.Fail1']);
    var F2: Integer:= S7One(Syms, ['q', 'NrFwd.Fail2']);
    var Rn: Integer:= S7One(Syms, ['q', 'NrFwd.Run']);
    FRec.Add(ID_P1, (F1 >= 0) and S7HasWord(S7Words(Syms.Cell(F1, 'dir')), 'noreturn'), Show(Syms, F1));
    FRec.Add(ID_P2, (F1 >= 0) and (Syms.Cell(F1, 'nr') = '1'), Show(Syms, F1));
    FRec.Add(ID_P3, (Rn >= 0) and (Syms.Cell(Rn, 'nr') = '0') and not S7HasWord(S7Words(Syms.Cell(Rn, 'dir')), 'noreturn'), Show(Syms, Rn));
    FRec.Add(ID_P4, (F2 >= 0) and (Syms.Cell(F2, 'line') = '10') and (Syms.Cell(F2, 'impl') = '25'), Show(Syms, F2));
    FRec.Add(ID_X1, (F2 >= 0) and S7HasWord(S7Words(Syms.Cell(F2, 'dir')), 'noreturn'), Show(Syms, F2));
    FRec.Add(ID_X2, (F2 >= 0) and (Syms.Cell(F2, 'nr') = '1'), Show(Syms, F2));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7ExtNoretfwdTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7ExtNoretfwdTest.T4cs7ExtNoretfwdCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7ExtNoretfwdCheck', [ID_IX, ID_INS, ID_P1, ID_P2, ID_P3, ID_P4, ID_X1, ID_X2]);
  TDUnitX.RegisterTestFixture(TDLT4cs7ExtNoretfwdTest);

end.
