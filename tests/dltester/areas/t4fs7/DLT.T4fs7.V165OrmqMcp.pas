unit DLT.T4fs7.V165OrmqMcp;

/// <summary>Twin of run_v165_ORMQ.ps1 (the MCP arm): the MCP find_callers tool with receiver_type "TGen*" keeps only the resolved call sites whose receiver's static type matches the mask: "2 caller(s) with receiver type matching "TGen*"".</summary>
/// <remarks>The missing arm of the existing t3s10 twin (its TWINNED note: the one check that feeds JSON-RPC to `serve` on a redirected stdin file): 2 checks (the fixture index plus the runner's MCP check). Same 1-unit fixture as the runner; one spawned `serve` session with its stdin read from a file. PARTIAL twin of the runner (the CLI arms live in t3s10). Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_ORMQ.ps1 (the MCP arm) twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7V165OrmqMcpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V165OrmqMcpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Fixture = 'unit uOrmq;'#10#10'interface'#10#10'type'#10'  TGenFoo = class'#10'  public'#10'    procedure Assign(ASrc: TGenFoo);'#10'  end;'#10'  TGenBar = class(TGenFoo)'#10'  end;'#10 +
    '  THand = class'#10'  public'#10'    procedure Assign(ASrc: THand);'#10'  end;'#10#10'procedure UseAll;'#10#10'implementation'#10#10 +
    '{$REGION ''DB-RAD 1 hash=aa11''}'#10'procedure TGenFoo.Assign(ASrc: TGenFoo);'#10'begin'#10'end;'#10'{$ENDREGION}'#10#10 +
    'procedure THand.Assign(ASrc: THand);'#10'begin'#10'{$REGION ''DB-RAD 3 hash=cc33''}'#10'{$ENDREGION}'#10'end;'#10#10 +
    '{$REGION ''DB-RAD 2 hash=bb22''}'#10'procedure UseAll;'#10'var'#10'  F, G: TGenFoo;'#10'  B: TGenBar;'#10'  H, K: THand;'#10'begin'#10'  F.Assign(G);'#10 +
    '  B.Assign(F);'#10'  H.Assign(K);'#10'end;'#10'{$ENDREGION}'#10#10'end.'#10;

procedure TDLT4fs7V165OrmqMcpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-ormq');
  try
    Fx.Put('fx\uOrmq.pas', Fixture);
    var Ix: Integer:= TT4s1.Idx(Fx, Fx.P('fx'), '');
    FRec.Add('fixture indexed', Ix = 0, 'exit=' + IntToStr(Ix));
    var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Fx.Db, [TT4s7.InitLineId(0),
      TT4s7.CallLine(1, 'find_callers', '{"name":"Assign","receiver_type":"TGen*"}')], []);
    try
      var Txt: string:= TT4s7.ToolText(R, 1);
      FRec.Add('MCP find_callers receiver_type TGen* gives 2 sites', TRegEx.IsMatch(Txt, '2 caller\(s\) with receiver type matching "TGen\*"'), 'got: ' + Txt.Replace(#10, ' | '));
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7V165OrmqMcpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7V165OrmqMcpTest.T1V165OrmqMcpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V165OrmqMcpCheck', ['fixture indexed',
    'MCP find_callers receiver_type TGen* gives 2 sites']);
  TDUnitX.RegisterTestFixture(TDLT4fs7V165OrmqMcpTest);

end.