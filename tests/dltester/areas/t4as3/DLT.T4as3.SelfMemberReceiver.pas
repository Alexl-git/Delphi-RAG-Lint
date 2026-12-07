unit DLT.T4as3.SelfMemberReceiver;

/// <summary>Twin of run_self_member_receiver.ps1: a `Self.Member` ref records receiver_text 'Self' (read and write), the Self token itself stays a plain read with no receiver, and the controls (bare member in a `with` body, `P.Log` member access) keep NULL / 'P' receivers.</summary>
/// <remarks>Same 6 checks as the runner; the engine is SPAWNED (`index --library-db none`, `sql --json` rows mapped by column name). Fixture line and column positions are asserted, so the fixture layout is fixed. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_self_member_receiver.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3SelfMemberReceiverTest = class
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
    procedure T1SelfReceiverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as1.Common;

function RefAt(pFx: TC4Fx; const pDb: string; pLine, pCol: Integer; out pKind, pName, pRcv: string): Boolean;
begin
  var Rows: TTwinRows:= TT4.Sql(pFx, pDb, 'select kind, name_text, coalesce(receiver_text,''<null>'') rcv from refs where start_line=' + IntToStr(pLine) + ' and start_col=' + IntToStr(pCol));
  Result:= Rows.Count = 1;
  pKind:= '';
  pName:= '';
  pRcv:= '';
  if Result then
  begin
    pKind:= Rows.Cell(0, 'kind');
    pName:= Rows.Cell(0, 'name_text');
    pRcv:= Rows.Cell(0, 'rcv');
  end;
end;

procedure TDLT4as3SelfMemberReceiverTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3selfrcv');
  try
    Fx.Put('fixture\us.pas', TT4.Ln(['unit us;', '', 'interface', '', 'type', '  TPort = class', '    InBuf: Integer;', '    Log: Integer;', '  end;', '  TConsumer = class',
      '    InBuf: Integer;', '    procedure Go(P: TPort);', '  end;', '', 'implementation', '', 'procedure TConsumer.Go(P: TPort);', 'begin', '  with P do', '    Log := Self.InBuf + InBuf;',
      '  Self.InBuf := P.Log;', 'end;', '', 'end.']));
    var Db: string:= Fx.P('self.sqlite');
    var Ix: Integer:= TT4.Go(Fx, ['index', Fx.P('fixture'), '--db', Db, '--library-db', 'none']).ExitCode;
    FRec.Add('index exits 0', Ix = 0, 'exit=' + IntToStr(Ix));
    var K, N, R: string;
    var Ok: Boolean:= RefAt(Fx, Db, 20, 25, K, N, R);  // dl:ok large-magic-number@e0f4, magic-literal@e0f4 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('control: bare InBuf in the with body has NULL receiver', Ok and (N = 'InBuf') and (R = '<null>'), 'got ' + K + '/' + N + '/' + R);
    Ok:= RefAt(Fx, Db, 21, 19, K, N, R);  // dl:ok large-magic-number@5bb8, magic-literal@5bb8 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('control: member-access P.Log has receiver ''P''', Ok and (N = 'Log') and (R = 'P'), 'got ' + K + '/' + N + '/' + R);
    Ok:= RefAt(Fx, Db, 20, 17, K, N, R);  // dl:ok large-magic-number@c295, magic-literal@c295 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('Self.InBuf read (with body) has receiver ''Self''', Ok and (K = 'read') and (N = 'InBuf') and (R = 'Self'), 'got ' + K + '/' + N + '/' + R);
    Ok:= RefAt(Fx, Db, 21, 8, K, N, R);  // dl:ok large-magic-number@82c5, magic-literal@82c5 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('Self.InBuf := (write) has receiver ''Self''', Ok and (K = 'write') and (N = 'InBuf') and (R = 'Self'), 'got ' + K + '/' + N + '/' + R);
    Ok:= RefAt(Fx, Db, 20, 12, K, N, R);  // dl:ok magic-literal@226f -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('the Self token itself stays a plain read, receiver NULL', Ok and (K = 'read') and (N = 'Self') and (R = '<null>'), 'got ' + K + '/' + N + '/' + R);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3SelfMemberReceiverTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3SelfMemberReceiverTest.T1SelfReceiverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SelfReceiverCheck', ['index exits 0', 'control: bare InBuf in the with body has NULL receiver', 'control: member-access P.Log has receiver ''P''',
    'Self.InBuf read (with body) has receiver ''Self''', 'Self.InBuf := (write) has receiver ''Self''', 'the Self token itself stays a plain read, receiver NULL']);
  TDUnitX.RegisterTestFixture(TDLT4as3SelfMemberReceiverTest);

end.
