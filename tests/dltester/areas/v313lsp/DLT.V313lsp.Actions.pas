unit DLT.V313lsp.Actions;

/// <summary>2.13 LSP313: the server asks for saves in the long form, and a review marker is offered behind the repairs, never preferred and never as
/// an answer to "fix all".</summary>
/// <remarks>Category v313lsp.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>Capabilities and code actions on the protocol.</summary>
  [TestFixture]
  [Category('v313lsp')]
  TDLTV313lspActionsTest = class
  strict private
    function ActionsOf(const pRule, pLine, pOnly: string): TArray<TJSONObject>;
    function Titles(const pActions: TArray<TJSONObject>): TArray<string>;
  public
    /// <summary>textDocumentSync names open / close, full text and save.</summary>
    [Test] procedure Sync_AsksForSaves;
    /// <summary>A save publishes the findings of the file as it is now on disk.</summary>
    [Test] procedure Save_PublishesTheNewState;
    /// <summary>A finding with a repair: the repair is first, the marker behind it, "disable" last.</summary>
    [Test] procedure Repair_BeforeMarker;
    /// <summary>A finding without a repair: the marker is offered, not preferred.</summary>
    [Test] procedure NoRepair_MarkerIsNotPreferred;
    /// <summary>A client that asks for fix all gets repairs only.</summary>
    [Test] procedure FixAll_HasNoMarker;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  SOURCE = 'unit uAct;'#13#10'interface'#13#10'procedure Go;'#13#10'implementation'#13#10'procedure Go;'#13#10'var'#13#10'  A: Integer;'#13#10'begin'#13#10 +
    '  A := $fF;'#13#10'  A := A;'#13#10'end;'#13#10'end.'#13#10;
  HEX_LINE  = '  A := $fF;';
  SELF_LINE = '  A := A;';
  HEX_RULE  = 'mixed-case-hex';
  SELF_RULE = 'self-assignment';
  MARK      = 'Mark as reviewed: ';
  INIT      = '{"processId":null,"rootUri":null,"capabilities":{}}';
  PUBLISH   = 'textDocument/publishDiagnostics';

function LineOf(const pText: string): Integer;
begin
  Result:= IndexText(pText, SOURCE.Split([#13#10]));
end;

procedure TDLTV313lspActionsTest.Sync_AsksForSaves;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v313lspsync');
  try
    var Run: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, ['lsp'], TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT)) + TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}')), Fx.Work, True);
    try
      Assert.IsNotNull(Run.ResultOf(1), Run.Proc.StdErr);
      var Sync: TJSONValue:= Run.ResultOf(1).FindValue('capabilities.textDocumentSync');
      Assert.IsTrue(Sync is TJSONObject, 'a bare number: a client that keeps to the protocol sends no didSave');
      Assert.IsTrue(Sync.GetValue<Boolean>('openClose', False), 'openClose');
      Assert.AreEqual(1, Sync.GetValue<Integer>('change', 0), 'the whole text');
      Assert.IsTrue(Sync.FindValue('save') is TJSONObject, 'save');
      Assert.IsFalse(Sync.GetValue<Boolean>('save.includeText', True), 'the server reads the saved file');
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

{ An editor that keeps to the protocol: it sends didSave only when the server asked for it. }
procedure TDLTV313lspActionsTest.Save_PublishesTheNewState;
const
  WAIT_MS = 60000;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v313lspsave');
  var Pipe: TT4fPipe:= nil;
  try
    Fx.Put('uAct.pas', SOURCE);
    var Doc: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(Fx.P('uAct.pas')));
    Pipe:= TT4fPipe.Create(TT3.Exe, ['lsp'], Fx.Work);
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT)));
    var AsksForSaves: Boolean:= False;
    var Reply: TJSONObject:= Pipe.ReadFrame(WAIT_MS);
    try
      Assert.IsNotNull(Reply, Pipe.StdErr);
      var Save: TJSONValue:= Reply.FindValue('result.capabilities.textDocumentSync.save');
      AsksForSaves:= (Save is TJSONObject) or (Save is TJSONTrue);
    finally
      Reply.Free;
    end;
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', Doc + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(SOURCE) + '}}')));
    var Shown: string:= '';
    repeat
      var Frame: TJSONObject:= Pipe.ReadFrame(WAIT_MS);
      Assert.IsNotNull(Frame, 'no findings after the opening: ' + Pipe.StdErr);
      try
        if Frame.GetValue<string>('method', '') = PUBLISH then Shown:= Frame.ToString;
      finally
        Frame.Free;
      end;
    until Shown <> '';
    Assert.Contains(Shown, HEX_RULE);

    Fx.Put('uAct.pas', SOURCE.Replace('$fF', '$FF'));
    if AsksForSaves then Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', Doc + '}}')));
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}')));
    Pipe.CloseStdIn;
    var Last: TJSONObject:= Pipe.ReadFrame(WAIT_MS);
    while Last <> nil do
    begin
      if Last.GetValue<string>('method', '') = PUBLISH then Shown:= Last.ToString;
      Last.Free;
      Last:= Pipe.ReadFrame(WAIT_MS);
    end;
    Assert.DoesNotContain(Shown, HEX_RULE, 'the findings of the file before the save');
  finally
    Pipe.Free;
    Fx.Free;
  end;
end;
{ The actions for one finding of the rule on the line; pOnly = context.only as JSON, '' for none. The objects belong to the caller. }
function TDLTV313lspActionsTest.ActionsOf(const pRule, pLine, pOnly: string): TArray<TJSONObject>;
begin
  Result:= nil;
  var Fx: TC4Fx:= TC4Fx.Create('v313lspact');
  try
    Fx.Put('uAct.pas', SOURCE);
    var Uri: string:= TT4fRpc.JStr(TT4fRpc.FileUri(Fx.P('uAct.pas')));
    var First: Integer:= Pos(if pRule = HEX_RULE then '$' else 'A', pLine) - 1;
    var Range: string:= Format('{"start":{"line":%d,"character":%d},"end":{"line":%0:d,"character":%2:d}}', [LineOf(pLine), First, Length(pLine) - 1]);
    var Diagnostic: string:= '{"range":' + Range + ',"severity":2,"source":"drag-lint","code":"' + pRule + '","message":"m"}';
    var Context: string:= '{"diagnostics":[' + Diagnostic + ']' + (if pOnly = '' then '' else ',"only":' + pOnly) + '}';
    var Run: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, ['lsp'], TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT)) +
      TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + Uri + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(SOURCE) + '}}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(3, 'textDocument/codeAction', '{"textDocument":{"uri":' + Uri + '},"range":' + Range + ',"context":' + Context + '}')) +
      TT4fRpc.Frame(TT4fRpc.Msg(2, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}')), Fx.Work, True);
    try
      Assert.IsTrue(Run.ResultOf(3) is TJSONArray, 'an answer: ' + Run.Proc.StdErr);
      for var Action: TJSONValue in TJSONArray(Run.ResultOf(3)) do Result:= Result + [TJSONObject(Action.Clone)];
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

{ The titles in order; frees the actions. }
function TDLTV313lspActionsTest.Titles(const pActions: TArray<TJSONObject>): TArray<string>;
begin
  Result:= nil;
  for var Action: TJSONObject in pActions do
  begin
    Result:= Result + [Action.GetValue<string>('title', '')];
    Action.Free;
  end;
end;

procedure TDLTV313lspActionsTest.Repair_BeforeMarker;
begin
  var Shown: TArray<string>:= Titles(ActionsOf(HEX_RULE, HEX_LINE, ''));
  var All: string:= string.Join(' | ', Shown);
  Assert.IsTrue(Length(Shown) > 0);
  Assert.AreEqual('Fix: ' + HEX_RULE, Shown[0], All);
  Assert.IsTrue(IndexStr(MARK + HEX_RULE, Shown) > 0, All);
  Assert.StartsWith('drag-lint: disable ', Shown[High(Shown)], All);
end;

procedure TDLTV313lspActionsTest.NoRepair_MarkerIsNotPreferred;
begin
  var Marks: Integer:= 0;
  for var Action: TJSONObject in ActionsOf(SELF_RULE, SELF_LINE, '') do
    try
      if Action.GetValue<string>('title', '') = MARK + SELF_RULE then Inc(Marks);
      Assert.IsFalse(Action.GetValue<Boolean>('isPreferred', False), Action.ToString);
      Assert.IsFalse(Action.GetValue<string>('title', '').StartsWith('Fix'), Action.ToString);
    finally
      Action.Free;
    end;
  Assert.AreEqual(1, Marks, 'the marker is still offered');
end;

procedure TDLTV313lspActionsTest.FixAll_HasNoMarker;
begin
  for var Rule: string in [HEX_RULE, SELF_RULE] do
    for var Title: string in Titles(ActionsOf(Rule, if Rule = HEX_RULE then HEX_LINE else SELF_LINE, '["source.fixAll"]')) do
      Assert.IsFalse(Title.StartsWith(MARK) or Title.StartsWith('drag-lint: disable'), Title);
  { the control: asked for quick fixes, the marker is there }
  Assert.IsTrue(IndexStr(MARK + SELF_RULE, Titles(ActionsOf(SELF_RULE, SELF_LINE, '["quickfix"]'))) >= 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313lspActionsTest);

end.
