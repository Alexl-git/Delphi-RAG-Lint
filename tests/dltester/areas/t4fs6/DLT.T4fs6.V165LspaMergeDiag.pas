unit DLT.T4fs6.V165LspaMergeDiag;

/// <summary>Twin of run_v165_LSPA_merge_diag_no_delphilsp_publish.ps1: `lsp --proxy --merge-diagnostics` shows drag-lint's findings for an opened or saved file even when DelphiLSP publishes NOTHING for it (1.65 LSP-A; before it the merge only rode on DelphiLSP's own publishDiagnostics frames).</summary>
/// <remarks>8 tests, 1:1 with the runner's Check lines (names kept): the two fixture controls (dirty file trips >= 1 lint finding, clean file none) and cases A (didOpen + later didSave), B (didOpen alone), C (clean file: nothing published), D (a later DelphiLSP publish carries both sources) and E (didSave + immediate publish: one merged frame, generous budget). Five live proxied sessions through DLT.LspProxy (piped, drained, job-scoped, the runner's write / sleep / tail / EOF timings); the stub DelphiLSP (echo mode, publishes nothing on its own) is built once per tester run by DLT.LspProxy. A failed stub build turns cases A..E red (the runner printed one FAIL line and stopped). Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_LSPA_merge_diag_no_delphilsp_publish.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6V165LspaMergeDiagTest = class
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
    procedure T1V165LspaMergeDiagCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Generics.Collections,
  DLT.LspProxy,
  DLT.Paths,
  DLT.Process;

const
  ID_PC1 = 'positive control: the dirty fixture trips >= 1 lint finding';
  ID_PC2 = 'control: the clean fixture trips none';
  ID_A1 = 'A: didOpen + didSave, no DelphiLSP publish -> drag-lint findings published for the URI';
  ID_A2 = 'A: control: the stub published nothing of its own';
  ID_B = 'B: didOpen alone -> drag-lint findings published for the URI';
  ID_C = 'C: control: didOpen of a clean file publishes nothing';
  ID_D = 'D: DelphiLSP publishes later -> its last frame carries both sources';
  ID_E = 'E: didSave + immediate publish -> exactly one frame, merged inline';
  SRC_DL = 'drag-lint';
  SRC_STUB = 'delphilsp-stub';
  MERGE_BUDGET_MS = '20000';
  OPEN_GAP_MS = 3000;
  OPEN_TAIL_MS = 8000;
  CLEAN_TAIL_MS = 6000;
  LATE_GAP_MS = 6000;
  LATE_TAIL_MS = 6000;
  DIRTY_TEXT = 'unit Dirty;'#13#10#13#10'interface'#13#10#13#10'procedure Foo;'#13#10#13#10'implementation'#13#10#13#10'procedure Foo;'#13#10'begin'#13#10 +
    '  try'#13#10'    Foo;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10#13#10'end.'#13#10;
  CLEAN_TEXT = 'unit Clean;'#13#10#13#10'interface'#13#10#13#10'/// <summary>Answer.</summary>'#13#10'function Answer: Integer;'#13#10#13#10'implementation'#13#10#13#10 +
    'function Answer: Integer;'#13#10'begin'#13#10'  Result := 0;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  /// <summary>One publishDiagnostics notification of a stdout stream (the runner's Publishes).</summary>
  TPub = record
    Uri: string;
    Sources: TArray<string>;
    Body: string;
  end;

/// <summary>The publishDiagnostics notifications of a proxy stdout stream.</summary>
/// <param name="pBytes">Raw stdout.</param>
/// <returns>One record per notification, in stream order.</returns>
function Publishes(const pBytes: TBytes): TArray<TPub>;
begin
  var L: TList<TPub>:= TList<TPub>.Create;
  try
    for var F: TDLProxyFrame in TDLProxyWire.Split(pBytes) do
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(F.Body);
      try
        if (J is TJSONObject) and (J.GetValue<string>('method', '') = 'textDocument/publishDiagnostics') then
        begin
          var P: TPub;
          P.Uri:= J.GetValue<string>('params.uri', '');
          P.Body:= F.Body;
          var Src: TList<string>:= TList<string>.Create;
          try
            var Diags: TJSONArray:= J.FindValue('params.diagnostics') as TJSONArray;
            if Diags <> nil then
              for var D: TJSONValue in Diags do
                Src.Add(D.GetValue<string>('source', ''));
            P.Sources:= Src.ToArray;
          finally
            Src.Free;
          end;
          L.Add(P);
        end;
      finally
        J.Free;
      end;
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>True when any of the sources equals pName.</summary>
function Has(const pSources: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var S: string in pSources do
    if S = pName then
      Exit(True);
end;

/// <summary>The publishes whose URI equals pUri (the runner's Where-Object Uri).</summary>
function ForUri(const pAll: TArray<TPub>; const pUri: string): TArray<TPub>;
begin
  var L: TList<TPub>:= TList<TPub>.Create;
  try
    for var P: TPub in pAll do
      if P.Uri = pUri then
        L.Add(P);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>The publishes whose body contains pMarker.</summary>
function WithMarker(const pAll: TArray<TPub>; const pMarker: string): TArray<TPub>;
begin
  var L: TList<TPub>:= TList<TPub>.Create;
  try
    for var P: TPub in pAll do
      if P.Body.Contains(pMarker) then
        L.Add(P);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>How many of the publishes carry pName among their sources.</summary>
function CountWith(const pAll: TArray<TPub>; const pName: string): Integer;
begin
  Result:= 0;
  for var P: TPub in pAll do
    if Has(P.Sources, pName) then
      Inc(Result);
end;

/// <summary>The sources of every publish, joined the way the runner prints them.</summary>
function JoinSources(const pAll: TArray<TPub>): string;
begin
  var Parts: TArray<string>;
  SetLength(Parts, Length(pAll));
  for var I: Integer:= 0 to High(pAll) do
    Parts[I]:= string.Join('+', pAll[I].Sources);
  Result:= string.Join(' | ', Parts);
end;

/// <summary>A textDocument didOpen / didSave notification frame (version 1).</summary>
function DocNote(const pMethod, pUri: string): TBytes;
begin
  Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"' + pMethod + '","params":{"textDocument":{"uri":"' + pUri + '","version":1}}}');
end;

/// <summary>A DelphiLSP publishDiagnostics frame from the stub's source naming pMessage.</summary>
function PublishFrame(const pUri, pMessage: string): TBytes;
begin
  Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"' + pUri +
    '","diagnostics":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":4}},"severity":1,"source":"' + SRC_STUB +
    '","message":"' + pMessage + '"}]}}');
end;

/// <summary>Number of lint findings with a start_line &gt; 0 for a file (the runner's `lint --json` count).</summary>
function LintFindings(const pExe, pFile: string): Integer;
begin
  Result:= 0;
  var R: TDLProcResult:= TDLProcess.Run(pExe, ['lint', pFile, '--json']);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        if E.GetValue<Integer>('start_line', 0) > 0 then
          Inc(Result);
  finally
    J.Free;
  end;
end;

/// <summary>One live proxied session: write pC1, pause pGapMs, write pC2 (when not empty), pause pTailMs, EOF, bounded exit.</summary>
function Session(const pExe: string; const pArgs: array of string; const pC1, pC2: TBytes; pGapMs, pTailMs: Integer): TDLProxyRun;
begin
  var S: TDLProxySession:= TDLProxySession.Create(pExe, pArgs, '', []);
  try
    S.Write(pC1);
    if pGapMs > 0 then
      Sleep(pGapMs);
    if Length(pC2) > 0 then
      S.Write(pC2);
    if pTailMs > 0 then
      Sleep(pTailMs);
    Result:= S.Finish(DLP_EXIT_MS);
  finally
    S.Free;
  end;
end;

procedure TDLT4fs6V165LspaMergeDiagTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6-lspa');
  try
    var Exe: string:= TDLPaths.EngineExe;
    var Stub: string:= TDLProxyWire.StubExe;
    var Dirty: string:= Fx.P('Dirty.pas');
    var Clean: string:= Fx.P('Clean.pas');
    Fx.Put('Dirty.pas', DIRTY_TEXT);
    Fx.Put('Clean.pas', CLEAN_TEXT);
    Fx.Put('drag-lint-lint.json', '{ "enabled": ["empty-except"] }'); { OFF by default since 2.9 }
    var Dl: Integer:= LintFindings(Exe, Dirty);
    var Cl: Integer:= LintFindings(Exe, Clean);
    FRec.Add(ID_PC1, Dl >= 1, Format('findings=%d', [Dl]));
    FRec.Add(ID_PC2, Cl = 0, Format('findings=%d', [Cl]));
    var DirtyUri: string:= TDLProxyWire.Uri(Dirty);
    var CleanUri: string:= TDLProxyWire.Uri(Clean);
    var NoStub: string:= 'LspStubServer.exe not built (rsvars.bat / dcc64)';
    var DefArgs: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--delphi-lsp', Stub];
    var BigArgs: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', MERGE_BUDGET_MS, '--delphi-lsp', Stub];
    if Stub = '' then
    begin
      for var Id: string in [ID_A1, ID_A2, ID_B, ID_C, ID_D, ID_E] do
        FRec.Add(Id, False, NoStub);
      Exit;
    end;

    // A: didOpen, later didSave; the stub never publishes
    var A: TDLProxyRun:= Session(Exe, DefArgs, DocNote('textDocument/didOpen', DirtyUri), DocNote('textDocument/didSave', DirtyUri), OPEN_GAP_MS, OPEN_TAIL_MS);
    var Ap: TArray<TPub>:= ForUri(Publishes(A.Out), DirtyUri);
    FRec.Add(ID_A1, CountWith(Ap, SRC_DL) >= 1, 'all=' + JoinSources(Ap) + ' err=' + A.ErrText);
    FRec.Add(ID_A2, CountWith(Ap, SRC_STUB) = 0, 'all=' + JoinSources(Ap));

    // B: didOpen alone
    var B: TDLProxyRun:= Session(Exe, DefArgs, DocNote('textDocument/didOpen', DirtyUri), nil, 0, OPEN_TAIL_MS);
    var Bp: TArray<TPub>:= ForUri(Publishes(B.Out), DirtyUri);
    FRec.Add(ID_B, CountWith(Bp, SRC_DL) >= 1, 'all=' + JoinSources(Bp));

    // C: clean file -> nothing to publish
    var C: TDLProxyRun:= Session(Exe, DefArgs, DocNote('textDocument/didOpen', CleanUri), nil, 0, CLEAN_TAIL_MS);
    var Cp: TArray<TPub>:= ForUri(Publishes(C.Out), CleanUri);
    FRec.Add(ID_C, Length(Cp) = 0, 'all=' + JoinSources(Cp));

    // D: a DelphiLSP publish after drag-lint's own one still carries both sources
    var D: TDLProxyRun:= Session(Exe, DefArgs, DocNote('textDocument/didOpen', DirtyUri), PublishFrame(DirtyUri, 'stub-after-open-d1d1'), LATE_GAP_MS, LATE_TAIL_MS);
    var Dp: TArray<TPub>:= WithMarker(Publishes(D.Out), 'stub-after-open-d1d1');
    FRec.Add(ID_D, (Length(Dp) >= 1) and Has(Dp[High(Dp)].Sources, SRC_STUB) and Has(Dp[High(Dp)].Sources, SRC_DL), 'all=' + JoinSources(Dp));

    // E: didSave + an immediate DelphiLSP publish: joined inline, one merged frame
    var E: TDLProxyRun:= Session(Exe, BigArgs, DocNote('textDocument/didOpen', DirtyUri),
      TDLProxyWire.Cat([DocNote('textDocument/didSave', DirtyUri), PublishFrame(DirtyUri, 'stub-after-save-e2e2')]), LATE_GAP_MS, LATE_TAIL_MS);
    var Ep: TArray<TPub>:= WithMarker(Publishes(E.Out), 'stub-after-save-e2e2');
    FRec.Add(ID_E, (Length(Ep) = 1) and Has(Ep[0].Sources, SRC_STUB) and Has(Ep[0].Sources, SRC_DL), Format('count=%d all=%s', [Length(Ep), JoinSources(Ep)]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs6V165LspaMergeDiagTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs6V165LspaMergeDiagTest.T1V165LspaMergeDiagCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V165LspaMergeDiagCheck', [ID_PC1, ID_PC2, ID_A1, ID_A2, ID_B, ID_C, ID_D, ID_E]);
  TDUnitX.RegisterTestFixture(TDLT4fs6V165LspaMergeDiagTest);

end.
