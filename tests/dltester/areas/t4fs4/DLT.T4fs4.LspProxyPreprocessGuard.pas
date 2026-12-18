unit DLT.T4fs4.LspProxyPreprocessGuard;

/// <summary>Twin of run_lsp_proxy_preprocess_guard.ps1 (LSP-BACKLOG C14): `lsp --proxy --merge-diagnostics` merges findings linted from the
/// PREPROCESSED text, exactly as plain `lsp` and `lint` do. Fixtures: alt-bodies (two {$IFDEF} alternative bodies -> 0 parser-error),
/// dead-error (garbage in the INACTIVE POSIX branch -> 0) and live-error (the same garbage in the ACTIVE branch -> at least 1, the POSITIVE
/// CONTROL that the merge still publishes parser-error). Each case also checks parity with `lint --json` and that the stub's own diagnostic
/// survives in the merged frame; a setup check shows `lint --no-preprocess` DOES report parser-error on alt-bodies.</summary>
/// <remarks>12 tests, 1:1 with the runner's Check lines (names kept; the three per-case names carry the case name). The stub DelphiLSP
/// pushes one publishDiagnostics per run (DRAGLINT_STUB_PUBLISH_FILE); every proxied run goes through DLT.LspProxy (piped, drained,
/// job-scoped). The stub is built once per tester run. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_preprocess_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspProxyPreprocessGuardTest = class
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
    procedure T1LspProxyPreprocessGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  DLT.LspProxy,
  DLT.Paths;

const
  ID_STUB = 'LspStubServer.exe built';
  ID_RAW = 'lint --no-preprocess reports parser-error on the alternative bodies';
  ID_PRE = 'lint (preprocessed) reports none';
  CASE_NAMES: array[0..2] of string = ('alt-bodies', 'dead-error (inactive branch)', 'live-error (POSITIVE CONTROL)');
  SUF_FRAME = ' : one merged frame keeps the stub diagnostic';
  SUF_COUNT = ' : drag-lint parser-error count';
  SUF_PARITY = ' : parity with lint --json';
  NO_PUBLISH = 'NO-PUBLISH';
  NO_STUB = 'NO-STUB';
  PROXY_TIMEOUT_MS = 60000;
  LINT_TIMEOUT_MS = 120000;
  GOOD = '  Result := ''C:\'';';
  GARBAGE = '  Result := := ) ;';
  STUB_BODY_HEAD = '{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":';
  STUB_BODY_TAIL = ',"diagnostics":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":4}},"severity":1,' +
    '"source":"delphilsp-stub","message":"stub-c14"}]}}';

type
  { One twin run: scratch folder, engine, stub, the three fixtures. }
  TPpCtx = class
  strict private
    FFx: TC4Fx;
    FExe: string;
    FStub: string;
    FPush: Integer;
    FFiles: array[0..2] of string;
    function NewFixture(const pName, pWinBody, pPosixBody: string): string;
  public
    /// <summary>Makes the scratch folder, finds the engine and the stub and writes the three fixtures.</summary>
    constructor Create;
    /// <summary>Drops the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>The runner's CliLines: start_line of every parser-error of `lint --json`.</summary>
    /// <param name="pFile">The unit.</param>
    /// <param name="pNoPre">Add --no-preprocess.</param>
    /// <returns>The lines as text.</returns>
    function CliLines(const pFile: string; pNoPre: Boolean): TArray<string>;
    /// <summary>The runner's ProxyLines: the 1-based lines of the drag-lint parser-error diagnostics of the one merged publish, or
    /// NO-PUBLISH / NO-STUB when the frame is missing or lost the stub's own diagnostic.</summary>
    /// <param name="pFile">The unit.</param>
    /// <returns>The lines as text.</returns>
    function ProxyLines(const pFile: string): TArray<string>;
    /// <summary>The stub server ('' when it could not be built).</summary>
    property Stub: string read FStub;
    /// <summary>The fixture file of case 0 (alt-bodies), 1 (dead-error) or 2 (live-error).</summary>
    /// <param name="pIndex">The case.</param>
    /// <returns>The path.</returns>
    function CaseFile(pIndex: Integer): string;
  end;

constructor TPpCtx.Create;
begin
  inherited Create;
  FFx:= TC4Fx.Create('t4fs4proxypp');
  FExe:= TDLPaths.EngineExe;
  FStub:= TDLProxyWire.StubExe;
  FFiles[0]:= NewFixture('alt', GOOD, GOOD);
  FFiles[1]:= NewFixture('dead', GOOD, GARBAGE);
  FFiles[2]:= NewFixture('live', GARBAGE, GOOD);
end;

destructor TPpCtx.Destroy;
begin
  FFx.Free;
  inherited;
end;

function TPpCtx.CaseFile(pIndex: Integer): string;
begin
  Result:= '';
  if InRange(pIndex, Low(FFiles), High(FFiles)) then
    Result:= FFiles[pIndex];
end;

function TPpCtx.NewFixture(const pName, pWinBody, pPosixBody: string): string;
begin
  var Lines: TArray<string>:= ['unit uPp;', '', 'interface', '', 'function CurDir: string;', 'procedure Other(X: TObject);', '', 'implementation', '',
    'function CurDir: string;', '{$IFDEF MSWINDOWS}', 'begin', pWinBody, 'end;', '{$ENDIF}', '{$IFDEF POSIX}', 'begin', pPosixBody, 'end;', '{$ENDIF}', '',
    'procedure Other(X: TObject);', 'begin', '  X.Free;', '  X := nil;', 'end;', '', 'end.'];
  Result:= TPath.Combine(pName, 'uPp.pas');
  FFx.Put(Result, string.Join(#13#10, Lines));
  Result:= FFx.P(Result);
end;

function TPpCtx.CliLines(const pFile: string; pNoPre: Boolean): TArray<string>;
begin
  Result:= nil;
  FFx.OutOnly:= True;
  var R: TC4Res;
  if pNoPre then
    R:= FFx.Run(['lint', pFile, '--json', '--no-preprocess'])
  else
    R:= FFx.Run(['lint', pFile, '--json']);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.Out);
  try
    if V is not TJSONArray then
      Exit;
    for var Item: TJSONValue in TJSONArray(V) do
      if (Item is TJSONObject) and (TJSONObject(Item).GetValue<string>('rule', '') = 'parser-error') then
        Result:= Result + [IntToStr(TJSONObject(Item).GetValue<Integer>('start_line', 0))];
  finally
    V.Free;
  end;
end;

function TPpCtx.ProxyLines(const pFile: string): TArray<string>;
begin
  Inc(FPush);
  var Uri: string:= TDLProxyWire.JStr(TDLProxyWire.Uri(pFile));
  var PushFile: string:= FFx.P('push' + IntToStr(FPush) + '.bin');
  TFile.WriteAllBytes(PushFile, TDLProxyWire.Frame(STUB_BODY_HEAD + Uri + STUB_BODY_TAIL));
  var Run: TDLProxyRun:= TDLProxyWire.Invoke(FExe, ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '20000', '--delphi-lsp', FStub],
    FFx.Work, ['DRAGLINT_STUB_PUBLISH_FILE=' + PushFile], nil, nil, 0, 0, PROXY_TIMEOUT_MS);
  var Pubs: TArray<TJSONObject>:= nil;
  var Keep: TArray<TJSONValue>:= nil;
  try
    for var F: TDLProxyFrame in TDLProxyWire.Split(Run.Out) do
    begin
      var V: TJSONValue:= TJSONObject.ParseJSONValue(F.Body);
      if V = nil then
        Continue;
      Keep:= Keep + [V];
      if (V is TJSONObject) and (TJSONObject(V).GetValue<string>('method', '') = 'textDocument/publishDiagnostics') then
        Pubs:= Pubs + [TJSONObject(V)];
    end;
    if Length(Pubs) <> 1 then
    begin
      Result:= [NO_PUBLISH];
      Exit;
    end;
    var Diags: TJSONArray:= Pubs[0].GetValue<TJSONArray>('params.diagnostics', nil);
    var HasStub: Boolean:= False;
    Result:= nil;
    if Diags <> nil then
      for var D: TJSONValue in Diags do
      begin
        var Src: string:= D.GetValue<string>('source', '');
        if Src = 'delphilsp-stub' then
          HasStub:= True;
        if (Src = 'drag-lint') and (D.GetValue<string>('code', '') = 'parser-error') then
          Result:= Result + [IntToStr(D.GetValue<Integer>('range.start.line', 0) + 1)];
      end;
    if not HasStub then
      Result:= [NO_STUB];
  finally
    for var V: TJSONValue in Keep do
      V.Free;
  end;
end;

function Show(const pItems: TArray<string>): string;
begin
  Result:= string.Join(',', pItems);
end;

procedure TDLT4fs4LspProxyPreprocessGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var C: TPpCtx:= TPpCtx.Create;
  try
    FRec.Add(ID_STUB, C.Stub <> '', C.Stub);
    if C.Stub = '' then
      Exit;
    // SETUP: the fixture needs the preprocessor
    var Raw: TArray<string>:= C.CliLines(C.CaseFile(0), True);
    FRec.Add(ID_RAW, Length(Raw) >= 1, 'cli=[' + Show(Raw) + ']');
    var Pre: TArray<string>:= C.CliLines(C.CaseFile(0), False);
    FRec.Add(ID_PRE, Length(Pre) = 0, 'cli=[' + Show(Pre) + ']');
    // lsp --proxy --merge-diagnostics merges preprocessed findings
    for var I: Integer:= 0 to High(CASE_NAMES) do
    begin
      var Px: TArray<string>:= C.ProxyLines(C.CaseFile(I));
      var Cli: TArray<string>:= C.CliLines(C.CaseFile(I), False);
      var Detail: string:= 'proxy=[' + Show(Px) + '] cli=[' + Show(Cli) + ']';
      var Framed: Boolean:= not ((Length(Px) = 1) and ((Px[0] = NO_PUBLISH) or (Px[0] = NO_STUB)));
      FRec.Add(CASE_NAMES[I] + SUF_FRAME, Framed, Detail);
      var CountOk: Boolean:= Framed and (if I < High(CASE_NAMES) then Length(Px) = 0 else Length(Px) >= 1);
      FRec.Add(CASE_NAMES[I] + SUF_COUNT, CountOk, Detail);
      FRec.Add(CASE_NAMES[I] + SUF_PARITY, Show(Px) = Show(Cli), Detail);
    end;
  finally
    C.Free;
  end;
end;

procedure TDLT4fs4LspProxyPreprocessGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspProxyPreprocessGuardTest.T1LspProxyPreprocessGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspProxyPreprocessGuardCheck', [ID_STUB, ID_RAW, ID_PRE, 'alt-bodies' + SUF_FRAME, 'alt-bodies' + SUF_COUNT, 'alt-bodies' + SUF_PARITY,
    'dead-error (inactive branch)' + SUF_FRAME, 'dead-error (inactive branch)' + SUF_COUNT, 'dead-error (inactive branch)' + SUF_PARITY,
    'live-error (POSITIVE CONTROL)' + SUF_FRAME, 'live-error (POSITIVE CONTROL)' + SUF_COUNT, 'live-error (POSITIVE CONTROL)' + SUF_PARITY]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspProxyPreprocessGuardTest);

end.
