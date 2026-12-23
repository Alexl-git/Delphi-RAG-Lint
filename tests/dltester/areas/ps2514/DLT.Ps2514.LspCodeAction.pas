unit DLT.Ps2514.LspCodeAction;

/// <summary>Twin of run_lsp_codeaction_endtoend.ps1: drives the real LSP server over stdio and asks it for a code action; E4 (a diagnostic from another source yields NO action) is the negative control that keeps E3 honest.</summary>
/// <remarks>Same four checks as the runner: E1 the initialize handshake is answered, E2 codeActionProvider is advertised, E3 a drag-lint diagnostic in range yields a CodeAction whose WorkspaceEdit `changes` names a file, E4 a diagnostic from source 'some-other-linter' yields no action. The fixture unit and the request are the runner's (line 13, code uninitialized-local). Every read is bounded (READ_MS) and the server is killed with its job in the end, so a silent server fails instead of hanging. The engine is TDLPaths.EngineExe; the index is built by a spawned `index` call. Category ps2514.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_codeaction_endtoend.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2514')]
  TDLPs2514LspCodeActionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole LSP session once and records E1..E4.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2514LspCodeActionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.Ps2514.Common;

const
  ID_E1 = 'E1 the server answers an LSP initialize handshake';
  ID_E2 = 'E2 it advertises codeActionProvider';
  ID_E3 = 'E3 a drag-lint diagnostic yields a CodeAction with a WorkspaceEdit';
  ID_E4 = 'E4 a diagnostic from another source yields NO action';
  READ_MS = 20000;
  ACTION_LINE = 13;
  SHUTDOWN_ID = 99;
  UNIT_SRC = 'unit uTarget;'#10#10'interface'#10#10'function Widen(AValue: Integer): Integer;'#10#10'implementation'#10#10 +
    'function Widen(AValue: Integer): Integer;'#10'var'#10'  Scratch: Integer;'#10'begin'#10'  if AValue > 0 then'#10 +
    '    Scratch := AValue * 2;'#10'  Result := Scratch;'#10'end;'#10#10'end.'#10;

/// <summary>Reads frames until one carries an id (a response), the runner's Request-CodeAction loop.</summary>
/// <param name="pPipe">The live session.</param>
/// <returns>The response object (caller frees); nil on timeout or EOF.</returns>
function ReadResponse(pPipe: TT4fPipe): TJSONObject;
begin
  repeat
    Result:= pPipe.ReadFrame(READ_MS);
    if (Result = nil) or (Result.GetValue('id') <> nil) then
      Exit;
    Result.Free;
  until False;
end;

/// <summary>Sends textDocument/codeAction for the runner's diagnostic with the given source.</summary>
/// <param name="pPipe">The live session.</param>
/// <param name="pUri">file URI of the fixture unit.</param>
/// <param name="pSource">Diagnostic source.</param>
/// <returns>The response (caller frees); nil on timeout.</returns>
function RequestCodeAction(pPipe: TT4fPipe; const pUri, pSource: string): TJSONObject;
begin
  var Pos1: string:= Format('{"line":%d,"character":4},"end":{"line":%d,"character":20}', [ACTION_LINE, ACTION_LINE]);
  var Params: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '},"range":{"start":{"line":' + IntToStr(ACTION_LINE) +
    ',"character":0},"end":{"line":' + IntToStr(ACTION_LINE) + ',"character":20}},"context":{"diagnostics":[{"range":{"start":' + Pos1 +
    '},"severity":2,"code":"uninitialized-local","source":' + TT4fRpc.JStr(pSource) +
    ',"message":"Local \"Scratch\" may be read before assignment"}]}}';
  pPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(2, 'textDocument/codeAction', Params)));
  Result:= ReadResponse(pPipe);
end;

/// <summary>The non-null entries of a codeAction response's result array.</summary>
/// <param name="pResp">Response object or nil.</param>
/// <returns>The action objects.</returns>
function ActionsOf(pResp: TJSONObject): TArray<TJSONValue>;
begin
  Result:= nil;
  var R: TJSONValue:= (if pResp = nil then nil else pResp.GetValue('result'));
  if R is TJSONArray then
    for var A: TJSONValue in TJSONArray(R) do
      if A is not TJSONNull then
        Result:= Result + [A];
end;

procedure TDLPs2514LspCodeActionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2514lsp');
  try
    Fx.Put('src\uTarget.pas', UNIT_SRC);
    var Db: string:= Fx.P('e2e.sqlite');
    Eng(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uTarget.pas'));
    var Pipe: TT4fPipe:= TT4fPipe.Create(TDLPaths.EngineExe, ['lsp', '--db', Db, '--stdio'], Fx.Work);
    try
      Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":' + IntToStr(GetCurrentProcessId) + ',"rootUri":null,"capabilities":{}}')));
      var Init: TJSONObject:= ReadResponse(Pipe);
      try
        FRec.Add(ID_E1, Init <> nil, 'no framed response within ' + IntToStr(READ_MS) + 'ms -- stderr: ' + Pipe.StdErr.Trim);
        if Init = nil then
        begin
          FRec.Add(ID_E2, False, 'no handshake');
          FRec.Add(ID_E3, False, 'no handshake');
          FRec.Add(ID_E4, False, 'no handshake');
          Exit;
        end;
        var Cap: TJSONValue:= Init.FindValue('result.capabilities.codeActionProvider');
        var Kinds: TJSONValue:= Init.FindValue('result.capabilities.codeActionProvider.codeActionKinds');
        var Adv: Boolean:= (Cap is TJSONTrue) or ((Kinds is TJSONArray) and Kinds.ToString.Contains('"quickfix"'));
        FRec.Add(ID_E2, Adv, 'codeActionProvider = ' + (if Cap = nil then '(absent)' else Cap.ToString));
      finally
        Init.Free;
      end;
      Pipe.Send(TT4fRpc.Frame('{"jsonrpc":"2.0","method":"initialized","params":{}}'));
      var Raw3: TJSONObject:= RequestCodeAction(Pipe, Uri, 'drag-lint');
      try
        var Acts: TArray<TJSONValue>:= ActionsOf(Raw3);
        var Ok3: Boolean:= False;
        var Why3: string:= 'no response';
        if Raw3 <> nil then
        begin
          Why3:= 'result was empty: ' + Raw3.ToString;
          if Length(Acts) > 0 then
          begin
            var Ch: TJSONValue:= Acts[0].FindValue('edit.changes');
            Ok3:= (Ch is TJSONObject) and (TJSONObject(Ch).Count > 0);
            Why3:= 'action=' + Acts[0].ToString;
          end;
        end;
        FRec.Add(ID_E3, Ok3, Why3);
      finally
        Raw3.Free;
      end;
      var Raw4: TJSONObject:= RequestCodeAction(Pipe, Uri, 'some-other-linter');
      try
        FRec.Add(ID_E4, (Raw4 <> nil) and (Length(ActionsOf(Raw4)) = 0), 'expected no actions: ' + (if Raw4 = nil then 'no response' else Raw4.ToString));
      finally
        Raw4.Free;
      end;
      Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(SHUTDOWN_ID, 'shutdown', '{}')));
    finally
      Pipe.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2514LspCodeActionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2514LspCodeActionTest.TPs2514LspCodeActionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2514LspCodeActionCheck', [ID_E1, ID_E2, ID_E3, ID_E4]);
  TDUnitX.RegisterTestFixture(TDLPs2514LspCodeActionTest);

end.
