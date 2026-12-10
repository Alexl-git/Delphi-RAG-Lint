unit DLT.T4fs7.McpRenameRefusals;

/// <summary>Twin of run_mcp_rename_refusals.ps1: the MCP rename_symbol tool refuses exactly where the CLI rename refuses: a new name that collides with an existing one and a name used inside an {$I} include are refused (applied=false, nothing proposed), while a clean rename (the include only mentions the name in a comment) returns edits.</summary>
/// <remarks>Same 12 checks as the runner (1:1). Two scratch fixtures indexed into scratch DBs; one spawned `serve` session per fixture (dry_run, so nothing is written), stdin read from a file. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_rename_refusals.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7McpRenameRefusalsTest = class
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
    procedure T1McpRenameRefusalsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  HostUnit = 'unit uHost;'#10#10'interface'#10#10'function Helper: Integer;'#10'function Other: Integer;'#10'procedure DoWork;'#10#10'implementation'#10#10 +
    'function Helper: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10#10'function Other: Integer;'#10'begin'#10'  Result:= 2;'#10'end;'#10#10 +
    'procedure DoWork;'#10'var'#10'  X: Integer;'#10'begin'#10'  {$I body.inc}'#10'end;'#10#10'end.'#10;

/// <summary>One fixture (host unit plus include body) indexed into its own scratch DB; true when the index exited 0.</summary>
function NewFixture(pFx: TC4Fx; const pName, pInc: string; out pDb: string): Boolean;
begin
  pFx.Put(pName + '\src\uHost.pas', HostUnit);
  pFx.Put(pName + '\src\body.inc', pInc);
  pDb:= pFx.P(pName + '\idx.sqlite');
  Result:= TT4s1.Idx(pFx, pFx.P(pName + '\src'), pDb) = 0;
end;

/// <summary>One serve session renaming uHost.Helper to every target (dry_run); ids 2.. carry the payloads.</summary>
function RenameSession(pFx: TC4Fx; const pName, pDb: string; const pTargets: array of string): TT4fRpcResult;
begin
  var Lines: TArray<string>:= [TT4s7.InitLine, '{"jsonrpc":"2.0","method":"notifications/initialized"}'];
  var I: Integer:= 2;
  for var T: string in pTargets do
  begin
    Lines:= Lines + [TT4s7.CallLine(I, 'rename_symbol', '{"qname":"uHost.Helper","to":"' + T + '","dry_run":"true"}')];
    Inc(I);
  end;
  Result:= TT4fRpc.McpSession(TT3.Exe, pFx.P(pName), pDb, Lines, []);
end;

procedure TDLT4fs7McpRenameRefusalsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-mrr');
  try
    var DbA: string;
    FRec.Add('A index exits 0', NewFixture(Fx, 'A', '  X:= Helper;'#10, DbA));
    var RA: TT4fRpcResult:= RenameSession(Fx, 'A', DbA, ['Other', 'Helper2']);
    try
      var C: TJSONValue:= TT4s7.ToolJson(RA, 2, Keep);
      var N: TJSONValue:= TT4s7.ToolJson(RA, 3, Keep);  // dl:ok magic-literal@3a33 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      FRec.Add('conflict: replied', C <> nil);
      FRec.Add('conflict: applied=false', TT4s1.Str(C, 'applied') = 'false', 'applied=' + TT4s1.Str(C, 'applied'));
      FRec.Add('conflict: error says cannot rename', TT4s1.Str(C, 'error').ToLower.Contains('cannot rename'), 'error=' + TT4s1.Str(C, 'error'));
      FRec.Add('conflict: no edits', Length(TT4s1.Arr(C, 'edits')) = 0);
      FRec.Add('include: replied', N <> nil);
      FRec.Add('include: applied=false', TT4s1.Str(N, 'applied') = 'false', 'applied=' + TT4s1.Str(N, 'applied'));
      FRec.Add('include: error names body.inc', TT4s1.Str(N, 'error').ToLower.Contains('body.inc'), 'error=' + TT4s1.Str(N, 'error'));
    finally
      RA.Free;
    end;
    var DbB: string;
    FRec.Add('B index exits 0', NewFixture(Fx, 'B', '  // Helper'#10'  X:= 1;'#10, DbB));
    var RB: TT4fRpcResult:= RenameSession(Fx, 'B', DbB, ['Helper2']);
    try
      var P: TJSONValue:= TT4s7.ToolJson(RB, 2, Keep);
      FRec.Add('clean rename: replied', P <> nil);
      FRec.Add('clean rename: no error', TT4s1.Str(P, 'error') = '', 'error=' + TT4s1.Str(P, 'error'));
      FRec.Add('clean rename: returns edits', Length(TT4s1.Arr(P, 'edits')) > 0, 'edits=' + IntToStr(Length(TT4s1.Arr(P, 'edits'))));
    finally
      RB.Free;
    end;
  finally
    Fx.Free;
    Keep.Free;
  end;
end;

procedure TDLT4fs7McpRenameRefusalsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7McpRenameRefusalsTest.T1McpRenameRefusalsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1McpRenameRefusalsCheck', ['A index exits 0',
    'conflict: replied',
    'conflict: applied=false',
    'conflict: error says cannot rename',
    'conflict: no edits',
    'include: replied',
    'include: applied=false',
    'include: error names body.inc',
    'B index exits 0',
    'clean rename: replied',
    'clean rename: no error',
    'clean rename: returns edits']);
  TDUnitX.RegisterTestFixture(TDLT4fs7McpRenameRefusalsTest);

end.