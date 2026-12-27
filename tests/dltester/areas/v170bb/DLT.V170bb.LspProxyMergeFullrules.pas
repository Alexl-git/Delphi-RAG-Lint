unit DLT.V170bb.LspProxyMergeFullrules;

/// <summary>Twin of run_lsp_proxy_merge_fullrules_guard.ps1 (1.52.3 MERGE-FULLRULES): `lsp --proxy --merge-diagnostics --full-rules` merges the
/// FULL `lint &lt;file&gt; --json` set into DelphiLSP's publishDiagnostics, as plain `lsp --full-rules` publishes it. Controls: `lint --json`
/// reports missing-inherited-ctor and the merge WITHOUT --full-rules lacks it. (a) the last publish carries the stub diagnostic and exactly the
/// rule ids `lint --json` reports; (b) stderr carries the "full-rules &lt;file&gt; &lt;ms&gt; ms &lt;n&gt; findings" cost line with that count.</summary>
/// <remarks>10 tests, 1:1 with the runner's Check lines (the (a) and (b) names carry a "case " prefix: DUnitX drops the dot after a test name that starts with a bracket). One scratch folder, the stub server built once per tester run (DLT.LspProxy), the
/// dirty fixture written there. Category v170bb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_merge_fullrules_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170bb')]
  TDLV170bbLspProxyMergeFullrulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspProxyMergeFullrulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.LspProxy,
  DLT.V170proxytwins.Common;

const
  ID_STUB = 'LspStubServer.exe built';
  ID_CTRL_LINT = 'CONTROL: `lint --json` reports missing-inherited-ctor';
  ID_CTRL_OFF1 = 'CONTROL: without --full-rules the publish arrives (the subset finds nothing here: forwarded as is)';
  ID_CTRL_OFF2 = 'CONTROL: without --full-rules the merged set lacks missing-inherited-ctor (subset)';
  ID_A1 = 'case (a) the last publish carries the stub diagnostic';
  ID_A2 = 'case (a) the last publish carries missing-inherited-ctor';
  ID_A3 = 'case (a) merged drag-lint count = `lint --json` count';
  ID_A4 = 'case (a) merged rule ids = `lint --json` rule ids';
  ID_B1 = 'case (b) stderr carries the full-rules cost line';
  ID_B2 = 'case (b) its count = `lint --json` count';
  TAG = 'stub-fullrules-4e1c';
  WANT_RULE = 'missing-inherited-ctor';
  BUDGET_MS = '20000';
  OFF_GAP_MS = 8000;
  ON_GAP_MS = 45000;
  INIT_JSON = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}';
  KEEP_JSON = '{"jsonrpc":"2.0","method":"$/setTrace","params":{"value":"off"}}';

type
  /// <summary>What the runner's Publishes keeps of one publishDiagnostics frame.</summary>
  TPub = record
    Sources: TArray<string>;
    Codes: TArray<string>;
  end;

/// <summary>Sorted ordinal join, the runner's `Sort-Object` + `-join ','`.</summary>
function SortedJoin(pList: TList<string>): string;
begin
  pList.Sort(TStringComparer.Ordinal);
  Result:= string.Join(',', pList.ToArray);
end;

/// <summary>The runner's Publishes: the publishDiagnostics frames whose body contains TAG, in stream order.</summary>
function Publishes(const pOut: TBytes): TArray<TPub>;
begin
  Result:= nil;
  for var F: TDLProxyFrame in TDLProxyWire.Split(pOut) do
  begin
    if not F.Body.Contains(TAG) then
      Continue;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(F.Body);
    try
      if (TPxJ.Str(TPxJ.At(J, ['method'])) <> 'textDocument/publishDiagnostics') then
        Continue;
      var D: TJSONArray:= TPxJ.Arr(TPxJ.At(J, ['params', 'diagnostics']));
      var P: TPub:= Default(TPub);
      if D <> nil then
        for var E: TJSONValue in D do
        begin
          var Src: string:= TPxJ.Str(TPxJ.At(E, ['source']));
          P.Sources:= P.Sources + [Src];
          if Src.StartsWith('drag-lint') then
            P.Codes:= P.Codes + [TPxJ.Str(TPxJ.At(E, ['code']))];
        end;
      Result:= Result + [P];
    finally
      J.Free;
    end;
  end;
end;

/// <summary>True when pArr holds pItem.</summary>
function Has(const pArr: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pArr do
    if S = pItem then
      Exit(True);
end;

/// <summary>Sorted comma list of pArr.</summary>
function Joined(const pArr: TArray<string>): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    L.AddRange(pArr);
    Result:= SortedJoin(L);
  finally
    L.Free;
  end;
end;

/// <summary>The rule ids `lint pFile --json` reports (field rule or rule_id), sorted.</summary>
function LintRules(pCtx: TPxCtx; const pFile: string): TArray<string>;
begin
  Result:= nil;
  TDLProcess.PlainDefaults:= True;  { the language server it is compared with runs with the defaults }
  var R: TDLProcResult:= TDLProcess.Run(pCtx.Exe, ['lint', pFile, '--json'], '', ON_GAP_MS);
  TDLProcess.PlainDefaults:= False;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    var A: TJSONArray:= TPxJ.Arr(J);
    if A = nil then
      Exit;
    var L: TList<string>:= TList<string>.Create;
    try
      for var E: TJSONValue in A do
      begin
        var Id: string:= TPxJ.Str(TPxJ.At(E, ['rule']));
        if Id = '' then
          Id:= TPxJ.Str(TPxJ.At(E, ['rule_id']));
        if Id <> '' then
          L.Add(Id);
      end;
      L.Sort(TStringComparer.Ordinal);
      Result:= L.ToArray;
    finally
      L.Free;
    end;
  finally
    J.Free;
  end;
end;

procedure TDLV170bbLspProxyMergeFullrulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170bbfr', FRec);
  try
    C.Check(ID_STUB, C.Stub <> '', C.Stub);
    if C.Stub = '' then
      Exit;
    // missing-inherited-ctor (OFF by default since 2.9, the config names it) and code-after-exit: built-ins that the subset does not run
    TFile.WriteAllText(C.P('drag-lint-lint.json'), '{ "enabled": ["missing-inherited-ctor"] }', TEncoding.ASCII);
    var Dirty: string:= C.P('FxDirty.pas');
    TFile.WriteAllText(Dirty, string.Join(#13#10, ['unit FxDirty;', '', 'interface', '', 'uses', '  System.Classes;', '', 'type', '  TA = class(TPersistent)', '    constructor Create;', '  end;', '',
      'implementation', '', 'constructor TA.Create;', 'begin', '  Writeln(1);', 'end;', '', 'procedure Go(const S: string);', 'begin', '  Exit;',
      '  Writeln(S);', 'end;', '', 'end.', '']), TEncoding.ASCII);
    var Want: TArray<string>:= LintRules(C, Dirty);
    C.Check(ID_CTRL_LINT, Has(Want, WANT_RULE), 'rules=' + string.Join(',', Want));
    var Push: string:= C.P('push.bin');
    var Body: string:= '{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"' + TDLProxyWire.Uri(Dirty) +
      '","diagnostics":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":4}},"severity":1,' +
      '"source":"delphilsp-stub","message":"' + TAG + '"}]}}';
    TFile.WriteAllBytes(Push, TDLProxyWire.Frame(Body));
    var Init: TBytes:= TDLProxyWire.Frame(INIT_JSON);
    var Keep: TBytes:= TDLProxyWire.Frame(KEEP_JSON);
    var Env: TArray<string>:= ['DRAGLINT_STUB_PUBLISH_FILE=' + Push];
    var Base: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
    // control: without --full-rules the merge is the subset
    var Off: TDLProxyRun:= C.Run(Base, Env, Init, Keep, OFF_GAP_MS);
    var OffP: TArray<TPub>:= Publishes(Off.Out);
    C.Check(ID_CTRL_OFF1, (Length(OffP) >= 1) and Has(OffP[High(OffP)].Sources, 'delphilsp-stub'), 'count=' + IntToStr(Length(OffP)));
    C.Check(ID_CTRL_OFF2, (Length(OffP) >= 1) and not Has(OffP[High(OffP)].Codes, WANT_RULE),
      'codes=' + (if Length(OffP) >= 1 then string.Join(',', OffP[High(OffP)].Codes) else ''));
    // (a) + (b) with --full-rules
    var On: TDLProxyRun:= C.Run(Base + ['--full-rules'], Env, Init, Keep, ON_GAP_MS);
    var OnP: TArray<TPub>:= Publishes(On.Out);
    var HasLast: Boolean:= Length(OnP) >= 1;
    var Last: TPub;
    if HasLast then
      Last:= OnP[High(OnP)];
    C.Check(ID_A1, HasLast and Has(Last.Sources, 'delphilsp-stub'), 'count=' + IntToStr(Length(OnP)));
    C.Check(ID_A2, HasLast and Has(Last.Codes, WANT_RULE), 'codes=' + (if HasLast then string.Join(',', Last.Codes) else ''));
    C.Check(ID_A3, HasLast and (Length(Last.Codes) = Length(Want)), Format('merged=%d lint=%d', [Length(Last.Codes), Length(Want)]));
    C.Check(ID_A4, HasLast and (Joined(Last.Codes) = Joined(Want)), 'merged=' + (if HasLast then Joined(Last.Codes) else '') + ' lint=' + Joined(Want));
    var M: TMatch:= TRegEx.Match(On.ErrText, 'full-rules (.+?) (\d+) ms (\d+) findings');
    C.Check(ID_B1, M.Success);
    C.Check(ID_B2, M.Success and (StrToIntDef(M.Groups[3].Value, -1) = Length(Want)), 'line=[' + M.Value + ']');
  finally
    C.Free;
  end;
end;

procedure TDLV170bbLspProxyMergeFullrulesTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170bbLspProxyMergeFullrulesTest.T1LspProxyMergeFullrulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspProxyMergeFullrulesCheck', [ID_STUB, ID_CTRL_LINT, ID_CTRL_OFF1, ID_CTRL_OFF2, ID_A1, ID_A2, ID_A3, ID_A4, ID_B1, ID_B2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170bbLspProxyMergeFullrulesTest);

end.
