unit DLT.V230lspproxysrc23.ProxyUnitSource;

/// <summary>2.3 LSPPROXYSRC23: `lsp --proxy --merge-diagnostics --db A --db B` lints each file with the used-unit
/// source of the DB that OWNS it. Project A declares `Ver = 1`, project B `Ver = 3`, both in a unit uConsts; each
/// uIfc.pas puts garbage in the branch its own Ver makes inactive. On base the merge linter used the startup source
/// (A first), so B's `{$IF Ver &gt;= 2}` was answered from A's uConsts and B published a parser-error that
/// `lint --db B` does not.</summary>
/// <remarks>Checks: B clean in `lint --json` (baseline), B clean in the two-DB proxy (the RED), parity, A clean in the
/// same proxy (control), B clean in a one-DB proxy (control). The stub DelphiLSP pushes one publishDiagnostics per run.
/// Category v230lspproxysrc23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Per-file used-unit source in the proxy's merge lint.</summary>
  [TestFixture]
  [Category('v230lspproxysrc23')]
  TDLV230lspproxysrc23ProxyUnitSourceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds both projects and runs the proxies once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ProxyUnitSourceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.LspProxy,
  DLT.Paths;

const
  Good = '  Result := 1;';
  Garbage = '  Result := := ) ;';
  NoPublish = 'NO-PUBLISH';
  NoStub = 'NO-STUB';
  StubHead = '{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":';
  StubTail = ',"diagnostics":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":4}},"severity":1,' +
    '"source":"delphilsp-stub","message":"stub-lpsrc"}]}}';
  ProxyTimeoutMs = 60000;
  PushTwoB = 1;
  PushTwoA = 2;
  PushOne = 3;

/// <summary>uConsts declaring Ver = pVer.</summary>
function ConstsSrc(const pVer: string): string;
begin
  Result:= 'unit uConsts;'#10'interface'#10'const'#10'  Ver = ' + pVer + ';'#10'implementation'#10'end.'#10;
end;

/// <summary>The uIfc unit: {$IF Ver >= 2} pIf {$ELSE} pElse {$ENDIF}.</summary>
function IfcSrc(const pIf, pElse: string): string;
begin
  Result:= 'unit uIfc;'#10#10'interface'#10#10'function Pick: Integer;'#10#10'implementation'#10#10'uses uConsts;'#10#10 +
    'function Pick: Integer;'#10'begin'#10'{$IF Ver >= 2}'#10 + pIf + #10'{$ELSE}'#10 + pElse + #10'{$ENDIF}'#10'end;'#10#10'end.'#10;
end;

/// <summary>Writes one project folder and indexes it into fx.sqlite there.</summary>
procedure NewProject(pFx: TC4Fx; const pName, pVer, pIf, pElse: string);
begin
  pFx.Put(pName + '\uIfc.pas', IfcSrc(pIf, pElse));
  pFx.Put(pName + '\uConsts.pas', ConstsSrc(pVer));
  TT4s1.Idx(pFx, pFx.P(pName), pFx.P(pName + '\fx.sqlite'));
end;

/// <summary>Runs `lsp --proxy --merge-diagnostics` over pDbs with the stub pushing one publish for pPas; returns the
/// parser-error lines (1-based, ',') of drag-lint's diagnostics in the merged publish, NO-PUBLISH or NO-STUB.</summary>
function ProxyLines(pFx: TC4Fx; const pStub: string; const pDbs: TArray<string>; const pPas: string; pN: Integer): string;
begin
  var Uri: string:= TDLProxyWire.JStr(TDLProxyWire.Uri(pPas));
  var PushFile: string:= pFx.P('push' + IntToStr(pN) + '.bin');
  TFile.WriteAllBytes(PushFile, TDLProxyWire.Frame(StubHead + Uri + StubTail));
  var Args: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '20000', '--delphi-lsp', pStub];
  for var D: string in pDbs do
    Args:= Args + ['--db', TT4fDb.Guard(D)];
  var Run: TDLProxyRun:= TDLProxyWire.Invoke(TDLPaths.EngineExe, Args, pFx.Work, ['DRAGLINT_STUB_PUBLISH_FILE=' + PushFile],
    nil, nil, 0, 0, ProxyTimeoutMs);
  var Keep: TArray<TJSONValue>:= nil;
  var Pubs: TArray<TJSONObject>:= nil;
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
      Exit(NoPublish);
    var Lines: TArray<string>:= nil;
    var HasStub: Boolean:= False;
    var Diags: TJSONArray:= Pubs[0].GetValue<TJSONArray>('params.diagnostics', nil);
    if Diags <> nil then
      for var D: TJSONValue in Diags do
      begin
        var Src: string:= D.GetValue<string>('source', '');
        if Src = 'delphilsp-stub' then
          HasStub:= True;
        if (Src = 'drag-lint') and (D.GetValue<string>('code', '') = 'parser-error') then
          Lines:= Lines + [IntToStr(D.GetValue<Integer>('range.start.line', 0) + 1)];
      end;
    if not HasStub then
      Exit(NoStub);
    Result:= string.Join(',', Lines);
  finally
    for var V: TJSONValue in Keep do
      V.Free;
  end;
end;

/// <summary>`lint --json` start_line values of parser-error for one file against one DB, joined by ','.</summary>
function CliLines(pFx: TC4Fx; const pPas, pDb: string): string;
begin
  var Keep: TJSONValue;
  var Lines: TArray<string>:= nil;
  var Rows: TArray<TJSONValue>:= TT4s1.Rows(TT3.Go(pFx, ['lint', pPas, '--json', '--db', TT4fDb.Guard(pDb)]).StdOut, Keep);
  try
    for var V: TJSONValue in Rows do
      if TT4s1.Str(V, 'rule') = 'parser-error' then
        Lines:= Lines + [TT4s1.Str(V, 'start_line')];
  finally
    Keep.Free;
  end;
  Result:= string.Join(',', Lines);
end;

procedure TDLV230lspproxysrc23ProxyUnitSourceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230lspproxysrc23');
  try
    var Stub: string:= TDLProxyWire.StubExe;
    FRec.Add('LspStubServer.exe built', Stub <> '', Stub);
    if Stub = '' then
      Exit;
    NewProject(Fx, 'a', '1', Garbage, Good);
    NewProject(Fx, 'b', '3', Good, Garbage);
    var PasA: string:= Fx.P('a\uIfc.pas');
    var PasB: string:= Fx.P('b\uIfc.pas');
    var DbA: string:= Fx.P('a\fx.sqlite');
    var DbB: string:= Fx.P('b\fx.sqlite');
    var CliB: string:= CliLines(Fx, PasB, DbB);
    FRec.Add('lint --db B reports no parser-error on B', CliB = '', 'cli=[' + CliB + ']');
    var PxB: string:= ProxyLines(Fx, Stub, [DbA, DbB], PasB, PushTwoB);
    var PxA: string:= ProxyLines(Fx, Stub, [DbA, DbB], PasA, PushTwoA);
    var Det: string:= 'proxyA=[' + PxA + '] proxyB=[' + PxB + '] cli=[' + CliB + ']';
    FRec.Add('two-DB proxy: B linted with B''s unit source (no parser-error)', PxB = '', Det);
    FRec.Add('two-DB proxy: B parity with lint --json', PxB = CliB, Det);
    FRec.Add('two-DB proxy: A linted with A''s unit source (CONTROL)', PxA = '', Det);
    var One: string:= ProxyLines(Fx, Stub, [DbB], PasB, PushOne);
    FRec.Add('one-DB proxy: B unchanged (CONTROL)', One = '', 'proxyB=[' + One + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLV230lspproxysrc23ProxyUnitSourceTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV230lspproxysrc23ProxyUnitSourceTest.T1ProxyUnitSourceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ProxyUnitSourceCheck', ['LspStubServer.exe built', 'lint --db B reports no parser-error on B',
    'two-DB proxy: B linted with B''s unit source (no parser-error)', 'two-DB proxy: B parity with lint --json',
    'two-DB proxy: A linted with A''s unit source (CONTROL)', 'one-DB proxy: B unchanged (CONTROL)']);
  TDUnitX.RegisterTestFixture(TDLV230lspproxysrc23ProxyUnitSourceTest);

end.
