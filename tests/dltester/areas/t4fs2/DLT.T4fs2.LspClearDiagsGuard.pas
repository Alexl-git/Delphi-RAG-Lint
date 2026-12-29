unit DLT.T4fs2.LspClearDiagsGuard;

/// <summary>Twin of run_lsp_clear_diags_guard.ps1: the LSP server must CLEAR what it published (VS Code keeps a closed or deleted file's
/// warnings in Problems forever otherwise). PC: didOpen of a file with a with-statement finding publishes a non-empty diagnostics array;
/// A: didClose publishes an empty array for the same uri string; B: workspace/didChangeWatchedFiles type 3 (Deleted) does too; NEG: type 2
/// (Changed) publishes no empty array for that uri.</summary>
/// <remarks>4 tests, 1:1 with the runner's Check lines. Three scripted `lsp` sessions (stdin from a file, no --db, as the runner, on the engine
/// copy that has no manifest; DRAGLINT_CONTEXT_DEFAULTS points at a missing scratch file so no real index can be picked up), each spawned.
/// Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_clear_diags_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2LspClearDiagsGuardTest = class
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
    procedure T1LspClearDiagsGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Winapi.Windows,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  ENV_DEFAULTS = 'DRAGLINT_CONTEXT_DEFAULTS';
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';
  SOURCE = '''
    unit uClear;

    interface

    procedure A(X: TObject);

    implementation

    procedure A(X: TObject);
    begin
      with X do
        Free;
    end;

    end.
    ''';
  ID_PC = 'PC: didOpen publishes a non-empty diagnostics array';
  ID_A = 'A: didClose publishes an empty array for the same uri';
  ID_B = 'B: type 3 publishes an empty array for the same uri';
  ID_NEG = 'NEG: type 2 publishes no empty array';

/// <summary>Run-Session: initialize, didOpen, the extra frames, shutdown, exit; the publishDiagnostics params in order.</summary>
function RunSession(pFx: TC4Fx; const pUri, pText, pExtra: string): TArray<TJSONObject>;
begin
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + ',"languageId":"pascal","version":1,"text":' +
      TT4fRpc.JStr(pText) + '}}')) + pExtra + TT4fRpc.Frame(TT4fRpc.Msg(99, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));  // dl:ok large-magic-number@17dd -- REVIEWED 2026-12-08 DTEST4F: JSON-RPC request id 99 copied from the runner session
  var R: TT4fRpcResult:= TT4fRpc.Script(TS2.Exe, ['lsp'], Stdin, pFx.Work, True);
  try
    Result:= nil;
    for var N: TJSONObject in R.Notifications('textDocument/publishDiagnostics') do
      Result:= Result + [TJSONObject(N.GetValue('params').Clone)];
  finally
    R.Free;
  end;
end;

/// <summary>How many publishes carry exactly pUri (case-sensitive, -ceq) and an empty diagnostics array.</summary>
function EmptyFor(const pPubs: TArray<TJSONObject>; const pUri: string): Integer;
begin
  Result:= 0;
  for var P: TJSONObject in pPubs do
    if (P.GetValue<string>('uri', '') = pUri) and (P.GetValue<TJSONArray>('diagnostics', nil) <> nil) and (P.GetValue<TJSONArray>('diagnostics').Count = 0) then
      Inc(Result);
end;

procedure FreeAll(const pPubs: TArray<TJSONObject>);
begin
  for var P: TJSONObject in pPubs do
    P.Free;
end;

procedure TDLT4fs2LspClearDiagsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2clr');
  SetEnvironmentVariable(ENV_DEFAULTS, PChar(Fx.P('no-defaults.json')));
  try
    Fx.Put('src\uClear.pas', SOURCE);
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["with-statement"] }'); { OFF by default since 2.12 }
    var Uri: string:= 'file:///' + Fx.P('src\uClear.pas').Replace('\', '/').Replace(' ', '%20');
    var Text: string:= Fx.Text('src\uClear.pas');
    var Close: string:= TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didClose', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}}'));
    var A: TArray<TJSONObject>:= RunSession(Fx, Uri, Text, Close);
    var NonEmpty: Integer:= 0;
    for var P: TJSONObject in A do
      if (P.GetValue<TJSONArray>('diagnostics', nil) <> nil) and (P.GetValue<TJSONArray>('diagnostics').Count >= 1) then
        Inc(NonEmpty);
    FRec.Add(ID_PC, NonEmpty >= 1, 'publishes=' + IntToStr(Length(A)));
    FRec.Add(ID_A, EmptyFor(A, Uri) >= 1);
    FreeAll(A);
    var Del: TArray<TJSONObject>:= RunSession(Fx, Uri, Text, TT4fRpc.Frame(TT4fRpc.Msg(0, 'workspace/didChangeWatchedFiles',
      '{"changes":[{"uri":' + TT4fRpc.JStr(Uri) + ',"type":3}]}')));
    FRec.Add(ID_B, EmptyFor(Del, Uri) >= 1);
    FreeAll(Del);
    var Chg: TArray<TJSONObject>:= RunSession(Fx, Uri, Text, TT4fRpc.Frame(TT4fRpc.Msg(0, 'workspace/didChangeWatchedFiles',
      '{"changes":[{"uri":' + TT4fRpc.JStr(Uri) + ',"type":2}]}')));
    FRec.Add(ID_NEG, EmptyFor(Chg, Uri) = 0);
    FreeAll(Chg);
  finally
    SetEnvironmentVariable(ENV_DEFAULTS, nil);
    Fx.Free;
  end;
end;

procedure TDLT4fs2LspClearDiagsGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2LspClearDiagsGuardTest.T1LspClearDiagsGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspClearDiagsGuardCheck', [ID_PC, ID_A, ID_B, ID_NEG]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2LspClearDiagsGuardTest);

end.
