unit DLT.T3s3.X67aConnection;

/// <summary>Twin of run_v163_X67a_connection.ps1. 1.63 EXT163-FACTS row X6-7a: refs.access_mode of `Connection` member accesses (19 write, 20 write, 21 read), the value expression right of the write at line 19 (dmMain.FDConn) and the ref GetConn of line 20.</summary>
/// <remarks>Same 4 checks as the runner (column answers, modes 19/20/21, line 19 value, line 20 value ref -> 4 tests). Fixture tests\fixtures\v163\x67a-connection is copied into a scratch folder and indexed by a SPAWNED engine; the refs come from `sql --json`. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_X67a_connection.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3X67aConnectionTest = class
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
    procedure T1X67aConnectionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s3.Common,
  DLT.TwinKit;



procedure TDLT3s3X67aConnectionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3x67aconnection');
  try
    var I: TT3Idx:= TT3s3.Idx(Fx, 'tests\fixtures\v163\x67a-connection', 'x67a');
    var Ok: Boolean;
    var T: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT r.start_line AS ln, r.start_col AS col, r.access_mode AS am FROM refs r JOIN files f ON f.id = r.file_id ' +
      'WHERE f.path LIKE ''%uConn.pas'' AND r.kind = ''member-access'' AND r.name_text = ''Connection'' ORDER BY r.start_line', Ok);
    FRec.Add('X6-7a refs.access_mode answers', Ok, 'query failed = column missing (1.61)');
    var Modes: string:= TT3s3.Cols(T, ['ln', 'am'], '=', ',');
    FRec.Add('X6-7a Connection: 19 write, 20 write, 21 read', SameText(Modes, '19=write,20=write,21=read'), 'got=' + Modes);
    var C19: TArray<Integer>:= T.Idx(['ln', '19']);
    var Col19: string:= (if Length(C19) > 0 then T.Cell(C19[0], 'col') else '0');
    var V: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT r.receiver_text AS rc, r.name_text AS nm FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%uConn.pas'' ' +
      'AND r.start_line = 19 AND r.kind = ''member-access'' AND r.start_col > ' + Col19 + ' ORDER BY r.start_col DESC LIMIT 1');
    var Val: string:= (if V.Count > 0 then V.Cell(0, 'rc') + '.' + V.Cell(0, 'nm') else 'no row');
    FRec.Add('X6-7a line 19 value = dmMain.FDConn (refs right of the write)', SameText(Val, 'dmMain.FDConn'), 'got=' + Val);
    var Call: TTwinRows:= TT3s3.Q(Fx, I.Db, 'SELECT COUNT(*) AS n FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%uConn.pas'' AND r.start_line = 20 ' +
      'AND r.kind IN (''call'', ''read'') AND r.name_text = ''GetConn''', Ok);
    FRec.Add('X6-7a line 20 value is the ref GetConn (a parenless call or a variable: the reader resolves it)', Ok and (Call.Cell(0, 'n') = '1'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3X67aConnectionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3X67aConnectionTest.T1X67aConnectionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X67aConnectionCheck', ['X6-7a refs.access_mode answers', 'X6-7a Connection: 19 write, 20 write, 21 read',
    'X6-7a line 19 value = dmMain.FDConn (refs right of the write)',
    'X6-7a line 20 value is the ref GetConn (a parenless call or a variable: the reader resolves it)']);
  TDUnitX.RegisterTestFixture(TDLT3s3X67aConnectionTest);

end.