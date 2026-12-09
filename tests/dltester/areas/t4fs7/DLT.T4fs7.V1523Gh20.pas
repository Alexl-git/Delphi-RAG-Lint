unit DLT.T4fs7.V1523Gh20;

/// <summary>Twin of run_v1523_GH20.ps1: GitHub #20: the MCP tool get_impact walks the resolved callers like the CLI `impact` (TCircle.Draw depth 1 = 2 callers / 2 units, depth 2 equals the CLI levels) and answers isError true for a qname that names no symbol (no callers reported).</summary>
/// <remarks>Same 6 checks as the runner (1:1). One scratch fixture DB; one spawned `serve` session with its stdin read from a file; the CLI `impact` reference is a spawned call. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_GH20.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7V1523Gh20Test = class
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
    procedure T1V1523Gh20Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  System.Generics.Collections,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

/// <summary>The levels array of a get_impact payload (empty when not JSON).</summary>
function Levels(pPayload: TJSONValue): TArray<TJSONValue>;
begin
  Result:= TT4s1.Arr(pPayload, 'levels');
end;

procedure TDLT4fs7V1523Gh20Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-gh20');
  try
    Fx.Put('fx\Shapes.pas', 'unit Shapes;'#10'interface'#10'type'#10'  TCircle = class'#10'  public'#10'    procedure Draw;'#10'  end;'#10'  TSquare = class'#10'  public'#10'    procedure Draw;'#10'  end;'#10 +
      'implementation'#10'procedure TCircle.Draw; begin end;'#10'procedure TSquare.Draw; begin end;'#10'end.'#10);
    Fx.Put('fx\Painter.pas', 'unit Painter;'#10'interface'#10'uses Shapes;'#10'procedure PaintCircle(C: TCircle);'#10'implementation'#10'procedure PaintCircle(C: TCircle); begin C.Draw; end;'#10'end.'#10);
    Fx.Put('fx\AnsiPainter.pas', 'unit AnsiPainter;'#10'interface'#10'uses Shapes;'#10'procedure PaintAnsi(C: TCircle);'#10'implementation'#10'procedure PaintAnsi(C: TCircle); begin C.Draw; end;'#10'end.'#10);
    Fx.Put('fx\SquarePainter.pas', 'unit SquarePainter;'#10'interface'#10'uses Shapes;'#10'procedure PaintSquare(S: TSquare);'#10'implementation'#10'procedure PaintSquare(S: TSquare); begin S.Draw; end;'#10'end.'#10);
    Fx.Put('fx\Client.pas', 'unit Client;'#10'interface'#10'uses Shapes, Painter;'#10'procedure Go;'#10'implementation'#10'procedure Go; var C: TCircle; begin C := TCircle.Create; PaintCircle(C); end;'#10'end.'#10);
    var Ix: Integer:= TT4s1.Idx(Fx, Fx.P('fx'), '');
    FRec.Add('fixture indexed', (Ix = 0) and TFile.Exists(Fx.Db), 'exit ' + IntToStr(Ix));
    var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Fx.Db, [TT4s7.InitLineId(0),
      TT4s7.CallLine(1, 'get_impact', '{"qname":"Shapes.TCircle.Draw","depth":1}'), TT4s7.CallLine(2, 'get_impact', '{"qname":"Shapes.TCircle.Draw","depth":2}'),
      TT4s7.CallLine(3, 'get_impact', '{"qname":"NoSuchUnit.TNothing.Draw","depth":1}'), TT4s7.CallLine(4, 'get_impact', '{"qname":"Shapes.TSquare.Draw","depth":1}')], []);
    try
      var P1: TJSONValue:= TT4s7.ToolJson(R, 1, Keep);
      var L1: TArray<TJSONValue>:= Levels(P1);
      FRec.Add('MCP get_impact TCircle.Draw depth 1 = 2 callers / 2 units', (Length(L1) > 0) and (TT4s1.Str(L1[0], 'callers') = '2') and (TT4s1.Str(L1[0], 'units') = '2'), TT4s7.ToolText(R, 1));
      var L4: TArray<TJSONValue>:= Levels(TT4s7.ToolJson(R, 4, Keep));  // dl:ok magic-literal@6c59 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('MCP get_impact TSquare.Draw depth 1 = 1 caller / 1 unit', (Length(L4) > 0) and (TT4s1.Str(L4[0], 'callers') = '1'), TT4s7.ToolText(R, 4));  // dl:ok magic-literal@5cf0 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var Cli: string:= TT3.Go(Fx, ['impact', '--qname', 'Shapes.TCircle.Draw', '--depth', '2', '--format', 'json', '--db', TT4fDb.Guard(Fx.Db)]).StdOut;
      var Cp: TJSONValue:= TJSONObject.ParseJSONValue(Cli.Trim);
      if Cp <> nil then
        Keep.Add(Cp);
      var Lc: TArray<TJSONValue>:= Levels(Cp);
      var Lm: TArray<TJSONValue>:= Levels(TT4s7.ToolJson(R, 2, Keep));
      var Same: Boolean:= (Length(Lc) = Length(Lm)) and (Length(Lc) >= 2);
      if Same then
        for var I: Integer:= 0 to High(Lc) do
          if (TT4s1.Str(Lc[I], 'callers') <> TT4s1.Str(Lm[I], 'callers')) or (TT4s1.Str(Lc[I], 'units') <> TT4s1.Str(Lm[I], 'units')) then
            Same:= False;
      FRec.Add('MCP depth 2 levels equal the CLI impact levels (and there are 2)', Same, 'cli=' + Cli.Trim + ' mcp=' + TT4s7.ToolText(R, 2));
      FRec.Add('MCP get_impact for a qname naming no symbol: isError true', (R.Response(3) <> nil) and (TT4s1.Str(R.Response(3), 'result.isError') = 'true'), TT4s1.Str(R.Response(3), 'result'));  // dl:ok magic-literal@d854 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('MCP get_impact unknown qname: no callers reported', not TRegEx.IsMatch(TT4s7.ToolText(R, 3), '"callers":\s*[1-9]'), TT4s7.ToolText(R, 3));  // dl:ok magic-literal@e8bb -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    finally
      R.Free;
    end;
  finally
    Fx.Free;
    Keep.Free;
  end;
end;

procedure TDLT4fs7V1523Gh20Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7V1523Gh20Test.T1V1523Gh20Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1523Gh20Check', ['fixture indexed',
    'MCP get_impact TCircle.Draw depth 1 = 2 callers / 2 units',
    'MCP get_impact TSquare.Draw depth 1 = 1 caller / 1 unit',
    'MCP depth 2 levels equal the CLI impact levels (and there are 2)',
    'MCP get_impact for a qname naming no symbol: isError true',
    'MCP get_impact unknown qname: no callers reported']);
  TDUnitX.RegisterTestFixture(TDLT4fs7V1523Gh20Test);

end.