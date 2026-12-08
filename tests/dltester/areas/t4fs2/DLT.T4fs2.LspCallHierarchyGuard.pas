unit DLT.T4fs2.LspCallHierarchyGuard;

/// <summary>Twin of run_lsp_call_hierarchy_guard.ps1 (lane 145 lsp): textDocument/prepareCallHierarchy, callHierarchy/incomingCalls and
/// callHierarchy/outgoingCalls on a fixture where A calls B twice, B calls C once, C calls nothing and a class method Run calls A. Positive
/// controls: initialize advertises callHierarchyProvider; prepare on B gives one item named B (selectionRange on the name); incoming(B) is
/// exactly A with TWO fromRanges; incoming(A) is Run; incoming(Run) and outgoing(C) are []; outgoing(B) is exactly C with one fromRange.
/// Honest misses: prepare on whitespace, on a type name and in a file the index does not hold answer null (never an error); a stale item
/// (unknown id) answers [].</summary>
/// <remarks>One test per Check line of the runner (15). Two scripted lsp sessions (LspSession ids 1 / 11.. / 2, stdin from a file) on a scratch DB
/// in a TC4Fx folder; the second session echoes the items the first returned. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_call_hierarchy_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2LspCallHierarchyGuardTest = class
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
    procedure T1LspCallHierarchyGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  FIXTURE = '''
    unit uCall;
    interface
    type
      TRunner = class
      public
        procedure Run;
      end;
    procedure A;
    procedure B;
    procedure C;
    implementation
    procedure C;
    begin
    end;
    procedure B;
    begin
      C;
    end;
    procedure A;
    begin
      B;
      B;
    end;
    procedure TRunner.Run;
    begin
      A;
    end;
    end.
    ''';
  LOOSE = 'unit loose;'#13#10'interface'#13#10'procedure Z;'#13#10'implementation'#13#10'procedure Z;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  M_PREP = 'textDocument/prepareCallHierarchy';
  M_IN = 'callHierarchy/incomingCalls';
  M_OUT = 'callHierarchy/outgoingCalls';
  ID_B = 11;
  ID_A = 12;
  ID_C = 13;
  ID_RUN = 14;
  ID_BLANK = 15;
  ID_TYPE = 16;
  ID_LOOSE = 17;
  COL_NAME = 10;
  COL_RUN = 19;
  COL_TYPE = 4;
  COL_LOOSE = 5;
  LINE_LOOSE = 2;
  STALE_ID = 999999;
  KIND_FUNCTION = 12;

function LineOf(const pLines: TArray<string>; const pPattern: string; pFrom: Integer): Integer;
begin
  Result:= -1;
  for var I: Integer:= pFrom to High(pLines) do
    if TS2.Rx(pLines[I], pPattern) then
      Exit(I);
end;

function Item(pRes: TT4fRpcResult; pId: Integer): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= pRes.ResultOf(pId);
  if (V is TJSONArray) and (TJSONArray(V).Count > 0) and (TJSONArray(V).Items[0] is TJSONObject) then
    Result:= TJSONObject(TJSONArray(V).Items[0]);
end;

function ArrCount(pRes: TT4fRpcResult; pId: Integer): Integer;
begin
  Result:= -1;
  var V: TJSONValue:= pRes.ResultOf(pId);
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

function Req(const pMethod, pItemJson: string): TT4fLspReq;
begin
  Result:= TT4fLspReq.Req(pMethod, '{"item":' + pItemJson + '}');
end;

procedure TDLT4fs2LspCallHierarchyGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2chg');
  try
    Fx.Put('src\uCall.pas', FIXTURE);
    Fx.Put('loose.pas', LOOSE);
    var Db: string:= Fx.P('call.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add('fixture indexed', FileExists(Db));
    var Lines: TArray<string>:= Fx.Text('src\uCall.pas').Replace(#13#10, #10).Split([#10]);
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uCall.pas'));
    var LooseUri: string:= TT4fRpc.FileUri(Fx.P('loose.pas'));
    var Impl: Integer:= LineOf(Lines, '^implementation', 0) + 1;
    var BBody: Integer:= LineOf(Lines, '^procedure B;$', Impl);
    var ABody: Integer:= LineOf(Lines, '^procedure A;$', Impl);
    var CBody: Integer:= LineOf(Lines, '^procedure C;$', Impl);
    var RunBody: Integer:= LineOf(Lines, '^procedure TRunner\.Run;', 0);
    var Call1: Integer:= LineOf(Lines, '^  B;$', ABody);
    var Call2: Integer:= LineOf(Lines, '^  B;$', Call1 + 1);
    var CInB: Integer:= LineOf(Lines, '^  C;$', BBody);
    var TName: Integer:= LineOf(Lines, '^  TRunner = class', 0);
    var R1: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, Db, [
      TT4fLspReq.Req(M_PREP, TT4fRpc.PosParams(Uri, BBody, COL_NAME)), TT4fLspReq.Req(M_PREP, TT4fRpc.PosParams(Uri, ABody, COL_NAME)),
      TT4fLspReq.Req(M_PREP, TT4fRpc.PosParams(Uri, CBody, COL_NAME)), TT4fLspReq.Req(M_PREP, TT4fRpc.PosParams(Uri, RunBody, COL_RUN)),
      TT4fLspReq.Req(M_PREP, TT4fRpc.PosParams(Uri, 1, 0)), TT4fLspReq.Req(M_PREP, TT4fRpc.PosParams(Uri, TName, COL_TYPE)),
      TT4fLspReq.Req(M_PREP, TT4fRpc.PosParams(LooseUri, LINE_LOOSE, COL_LOOSE))], []);
    try
      var Init: TJSONValue:= R1.ResultOf(T4F_LSP_ID_INIT);
      FRec.Add('initialize advertises callHierarchyProvider', (Init is TJSONObject) and (TJSONObject(Init).FindValue('capabilities.callHierarchyProvider') is TJSONTrue));
      FRec.Add('prepare answered (not -32601)', R1.ResultOf(ID_B) <> nil);
      if R1.ResultOf(ID_B) = nil then
        Exit;
      var PB: TJSONObject:= Item(R1, ID_B);
      FRec.Add('prepare on B: one item named B', (ArrCount(R1, ID_B) = 1) and (PB <> nil) and (PB.GetValue<string>('name', '') = 'B'));
      FRec.Add('prepare item selectionRange is on the name (line of the declaration, width 1)', (ArrCount(R1, ID_B) = 1) and (PB <> nil) and
        (PB.GetValue<Integer>('selectionRange.end.character', 0) - PB.GetValue<Integer>('selectionRange.start.character', 0) = 1));
      FRec.Add('prepare on whitespace -> null', R1.IsNullResult(ID_BLANK) and (R1.ErrorOf(ID_BLANK) = nil));
      FRec.Add('prepare on a type name -> null (not a routine)', R1.IsNullResult(ID_TYPE));
      FRec.Add('prepare in an unindexed file -> null (not an error)', R1.IsNullResult(ID_LOOSE) and (R1.ErrorOf(ID_LOOSE) = nil));
      var ItemA: string:= Item(R1, ID_A).ToJSON;
      var ItemB: string:= PB.ToJSON;
      var ItemC: string:= Item(R1, ID_C).ToJSON;
      var ItemRun: string:= Item(R1, ID_RUN).ToJSON;
      var Stale: string:= '{"name":"B","kind":' + IntToStr(KIND_FUNCTION) + ',"uri":' + TT4fRpc.JStr(Uri) + ',"range":' + PB.GetValue('range').ToJSON +
        ',"selectionRange":' + PB.GetValue('selectionRange').ToJSON + ',"data":{"id":' + IntToStr(STALE_ID) + ',"path":' + TT4fRpc.JStr(Fx.P('src\uCall.pas')) + '}}';
      var R2: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, Fx.Work, Db, [Req(M_IN, ItemB), Req(M_OUT, ItemB), Req(M_IN, ItemA), Req(M_IN, ItemRun),
        Req(M_OUT, ItemC), Req(M_IN, Stale)], []);
      try
        var InB: TJSONObject:= Item(R2, ID_B);
        FRec.Add('incoming(B): exactly one caller, A', (ArrCount(R2, ID_B) = 1) and (InB <> nil) and (InB.GetValue<string>('from.name', '') = 'A'));
        if (ArrCount(R2, ID_B) = 1) and (InB <> nil) then
        begin
          var Fr: TJSONArray:= InB.GetValue<TJSONArray>('fromRanges', nil);
          FRec.Add('incoming(B): two fromRanges, on the two call lines in A', (Fr <> nil) and (Fr.Count = 2) and
            (Fr.Items[0].GetValue<Integer>('start.line', -1) = Call1) and (Fr.Items[1].GetValue<Integer>('start.line', -1) = Call2));
        end;
        var OutB: TJSONObject:= Item(R2, ID_A);
        var FrO: TJSONArray:= nil;
        if OutB <> nil then
          FrO:= OutB.GetValue<TJSONArray>('fromRanges', nil);
        FRec.Add('outgoing(B): exactly one callee, C, with one fromRange on the call line', (ArrCount(R2, ID_A) = 1) and (OutB <> nil) and
          (OutB.GetValue<string>('to.name', '') = 'C') and (FrO <> nil) and (FrO.Count = 1) and (FrO.Items[0].GetValue<Integer>('start.line', -1) = CInB));
        var InA: TJSONObject:= Item(R2, ID_C);
        FRec.Add('incoming(A): the method Run', (ArrCount(R2, ID_C) = 1) and (InA <> nil) and (InA.GetValue<string>('from.name', '') = 'Run'));
        FRec.Add('incoming(Run): [] (nobody calls it)', ArrCount(R2, ID_RUN) = 0);
        FRec.Add('outgoing(C): [] (calls nothing)', ArrCount(R2, ID_BLANK) = 0);
        FRec.Add('a stale item (unknown id) answers [] not an error', (ArrCount(R2, ID_TYPE) = 0) and (R2.ErrorOf(ID_TYPE) = nil));
      finally
        R2.Free;
      end;
    finally
      R1.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2LspCallHierarchyGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2LspCallHierarchyGuardTest.T1LspCallHierarchyGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspCallHierarchyGuardCheck', [
    'fixture indexed', 'initialize advertises callHierarchyProvider', 'prepare answered (not -32601)', 'prepare on B: one item named B',
    'prepare item selectionRange is on the name (line of the declaration, width 1)', 'prepare on whitespace -> null',
    'prepare on a type name -> null (not a routine)', 'prepare in an unindexed file -> null (not an error)', 'incoming(B): exactly one caller, A',
    'incoming(B): two fromRanges, on the two call lines in A', 'outgoing(B): exactly one callee, C, with one fromRange on the call line',
    'incoming(A): the method Run', 'incoming(Run): [] (nobody calls it)', 'outgoing(C): [] (calls nothing)',
    'a stale item (unknown id) answers [] not an error']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2LspCallHierarchyGuardTest);

end.
