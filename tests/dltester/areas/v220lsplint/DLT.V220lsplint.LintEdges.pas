unit DLT.V220lsplint.LintEdges;

/// <summary>2.2 LSPLINT (owner decision 2026-12-21): lint, lint-all and charts read DL + LSP call edges, with the four
/// guards -- the edge census line, [lsp] / "via":"lsp" on a finding only an lsp edge made, baselines and pr-report
/// bundles that compare like with like (a mixed-mode comparison is refused), and --dl-only on lint, lint-all and ask.</summary>
/// <remarks>The project: FooDecl declares TFoo.Check: HRESULT. FxUnit tests Boolean(F.Check) (the DL resolver binds F.Check:
/// a hresult-tested-wrongly finding without facts) and Boolean(GetIt.Check) twice, where Helper's GetIt returns TObject so
/// the DL resolver cannot bind it. A fact written straight into the sidecar (no DelphiLSP) says those sites are TFoo.Check:
/// the lsp edge then makes the finding. Category v220lsplint.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The four guards end to end through the engine.</summary>
  [TestFixture]
  [Category('v220lsplint')]
  TDLV220LsplintLintEdgesTest = class
  strict private
    FFx: TC4Fx;
    procedure Index;
    procedure PutFact(pLine: Integer);
    function Run(const pArgs: array of string; pStdoutOnly: Boolean; out pCode: Integer): string;
    function LintArgs(const pExtra: array of string): TArray<string>;
    function LintAllArgs(const pExtra: array of string): TArray<string>;
    function JsonOf(const pArgs: TArray<string>): string;
    class function LineWith(const pText, pNeedle: string): string; static;
    class function JsonRowAt(const pJson: string; pLine: Integer): string; static;
    class function JsonWithoutEdgesRow(const pJson: string; pRows: Integer): string; static;
  public
    /// <summary>The project and its index (no sidecar).</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Positive control, no facts: lint and lint-all print the census (dl N, lsp 0, facts coverage 0 %) on stderr,
    /// their --json document has no lint-edges row (unchanged for row-counting consumers) while --dl-only adds one of mode dl;
    /// the findings are those of --dl-only, byte for byte; the DL finding is untagged.</summary>
    [Test] procedure T1_NoFactsBannerOnly;
    /// <summary>A fact binds GetIt.Check: the census counts the lsp edge, the finding it makes ends in [lsp] (text) and
    /// carries "via":"lsp" (JSON), on lint and on lint-all; the DL finding stays untagged.</summary>
    [Test] procedure T2_LspFindingTagged;
    /// <summary>--dl-only on lint and lint-all: the lsp finding is gone, the census says the lsp edges were not used, and
    /// the findings equal those of the index before the fact.</summary>
    [Test] procedure T3_DlOnlyOnLintAndLintAll;
    /// <summary>A baseline records the edge mode; a --baseline of the other mode is refused (exit 2), the same mode is
    /// compared (positive control).</summary>
    [Test] procedure T4_BaselineComparesLikeWithLike;
    /// <summary>ask (charts) prints the census and, with --dl-only, draws the callers of DL edges alone.</summary>
    [Test] procedure T5_ChartsCensusAndDlOnly;
    /// <summary>pr-report --previous: a bundle of the other edge mode is refused before anything else; a bundle of the same
    /// mode passes that check (positive control: the run goes on to --base, which has no repository here).</summary>
    [Test] procedure T6_PrReportPreviousModeGuard;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore,
  DRagLint.Report.TeamBundle;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  FACTS = '_D-RAG\Fx.typefacts.sqlite';
  RULE = 'hresult-tested-wrongly';
  DL_LINE = 12;
  LSP_LINE = 13;
  LSP_ONLY_LINE = 18;
  LSP_COL = 20;
  CHECK_DECL_LINE = 6;
  SRC_DECL = 'unit FooDecl;' + LF + 'interface' + LF + 'type' + LF + '  TFoo = class' + LF + '  public' + LF +
    '    function Check: HRESULT;' + LF + '  end;' + LF + 'implementation' + LF + 'function TFoo.Check: HRESULT;' + LF +
    'begin' + LF + '  Result:= 0;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_HELPER = 'unit Helper;' + LF + 'interface' + LF + 'function GetIt: TObject;' + LF + 'implementation' + LF +
    'function GetIt: TObject;' + LF + 'begin' + LF + '  Result:= nil;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'procedure Run;' + LF + 'procedure Run2;' + LF + 'implementation' + LF +
    'uses FooDecl, Helper; { the HRESULT tests }' + LF + 'procedure Run;' + LF + 'var' + LF + '  F: TFoo;' + LF + 'begin' + LF + '  F:= TFoo.Create;' + LF +
    '  if Boolean(F.Check()) then Exit;' + LF + '  if Boolean(GetIt.Check()) then Exit;' + LF + '  F.Free;' + LF + 'end;' + LF +
    'procedure Run2;' + LF + 'begin' + LF + '  if Boolean(GetIt.Check()) then Exit;' + LF + '  GetIt;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FooDecl in ''FooDecl.pas'',' + LF + '  Helper in ''Helper.pas'',' + LF +
    '  FxUnit in ''FxUnit.pas'';' + LF + 'begin' + LF + '  Run;' + LF + '  Run2;' + LF + 'end.' + LF;

procedure TDLV220LsplintLintEdgesTest.Setup;
begin
  FFx:= TC4Fx.Create('v220-lsplint');
  FFx.Put('FooDecl.pas', SRC_DECL);
  FFx.Put('Helper.pas', SRC_HELPER);
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Fx.dpr', SRC_DPR);
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  Index;
end;

procedure TDLV220LsplintLintEdgesTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV220LsplintLintEdgesTest.Index;
begin
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index; ' + R.Out);
end;

{ The fact DelphiLSP would give for GetIt.Check at pLine: TFoo.Check, declared in FooDecl.pas line 6. }
procedure TDLV220LsplintLintEdgesTest.PutFact(pLine: Integer);
begin
  var F: TTypeFact:= Default(TTypeFact);
  F.FilePath:= FFx.P('FxUnit.pas');
  F.FileHash:= FileContentHash(F.FilePath);
  F.Line:= pLine;
  F.Col:= LSP_COL;
  F.Name:= 'Check';
  F.Signature:= 'function TFoo.Check: HRESULT';
  F.DeclKind:= 'function';
  F.OwnerQName:= 'TFoo';
  F.MemberName:= 'Check';
  F.DeclPath:= FFx.P('FooDecl.pas');
  F.DeclLine:= CHECK_DECL_LINE;
  F.DeclHash:= FileContentHash(F.DeclPath);
  F.Outcome:= tfoAnswered;
  var S: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    S.Put(F);
  finally
    S.Free;
  end;
end;

function TDLV220LsplintLintEdgesTest.Run(const pArgs: array of string; pStdoutOnly: Boolean; out pCode: Integer): string;
begin
  FFx.OutOnly:= pStdoutOnly;
  try
    var R: TC4Res:= FFx.Run(pArgs);
    pCode:= R.Code;
    Result:= R.Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function TDLV220LsplintLintEdgesTest.LintArgs(const pExtra: array of string): TArray<string>;
begin
  Result:= ['lint', FFx.P('FxUnit.pas'), '--db', FFx.P(DB), '--library-db', 'none'];
  for var X: string in pExtra do Result:= Result + [X];
end;

function TDLV220LsplintLintEdgesTest.LintAllArgs(const pExtra: array of string): TArray<string>;
begin
  Result:= ['lint-all', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none', '--output', FFx.P('report.txt')];
  for var X: string in pExtra do Result:= Result + [X];
end;

{ The --json document: stdout, or the --output file of lint-all (EmitFindingsDoc writes it there). }
function TDLV220LsplintLintEdgesTest.JsonOf(const pArgs: TArray<string>): string;
var
  Code: Integer;
begin
  var Report: string:= FFx.P('report.txt');
  if TFile.Exists(Report) then TFile.Delete(Report);
  Result:= Run(pArgs + ['--json', '--notices-in-findings'], True, Code).Trim;
  if (Result = '') and TFile.Exists(Report) then Result:= TFile.ReadAllText(Report);
end;

class function TDLV220LsplintLintEdgesTest.LineWith(const pText, pNeedle: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if L.Contains(pNeedle) then Exit(L.Trim);
end;

{ The JSON finding of RULE at pLine ('' when there is none). }
class function TDLV220LsplintLintEdgesTest.JsonRowAt(const pJson: string; pLine: Integer): string;
begin
  Result:= '';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(V is TJSONArray, 'a JSON array: ' + pJson);
    for var E: TJSONValue in TJSONArray(V) do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('rule', '') = RULE) and
         (TJSONObject(E).GetValue<Integer>('start_line', 0) = pLine) then Exit(E.ToJSON);
  finally
    V.Free;
  end;
end;

{ The document without its lint-edges row, which must be there exactly pRows times. }
class function TDLV220LsplintLintEdgesTest.JsonWithoutEdgesRow(const pJson: string; pRows: Integer): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(V is TJSONArray, 'a JSON array: ' + pJson);
    var Kept: TJSONArray:= TJSONArray.Create;
    try
      var Rows: Integer:= 0;
      for var E: TJSONValue in TJSONArray(V) do
        if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('rule', '') = 'lint-edges') then Inc(Rows)
        else Kept.AddElement(E.Clone as TJSONValue);
      Assert.AreEqual(pRows, Rows, 'lint-edges rows: ' + pJson);
      Result:= Kept.ToJSON;
    finally
      Kept.Free;
    end;
  finally
    V.Free;
  end;
end;

procedure TDLV220LsplintLintEdgesTest.T1_NoFactsBannerOnly;
var
  Code: Integer;
begin
  for var Verb: Integer:= 0 to 1 do
  begin
    var A: TArray<string>:= if Verb = 0 then LintArgs([]) else LintAllArgs([]);
    var ADl: TArray<string>:= if Verb = 0 then LintArgs(['--dl-only']) else LintAllArgs(['--dl-only']);
    var Both: string:= Run(A, False, Code);
    Assert.Contains(Both, 'lsp 0, facts coverage 0 %', 'census line; ' + Both);
    Assert.Contains(LineWith(Both, 'edges: dl '), 'edges: dl ', 'census; ' + Both);
    var Txt: string:= Run(A, True, Code);
    Assert.Contains(LineWith(Txt, Format('FxUnit.pas:%d:', [DL_LINE])), RULE, 'positive control: the DL finding; ' + Txt);
    Assert.IsFalse(LineWith(Txt, Format('FxUnit.pas:%d:', [DL_LINE])).Contains('[lsp]'), 'DL finding untagged; ' + Txt);
    Assert.AreEqual('', LineWith(Txt, Format('FxUnit.pas:%d:', [LSP_LINE])), 'no edge, no finding at GetIt.Check; ' + Txt);
    Assert.IsFalse(Txt.Contains('edges: dl'), 'the census is not on stdout; ' + Txt);
    Assert.AreEqual(Txt, Run(ADl, True, Code), 'no facts: --dl-only answers byte for byte the same');
    var J: string:= JsonOf(A);
    Assert.IsFalse(J.Contains('"lint-edges"'), 'no facts: the JSON document is unchanged; ' + J);
    var JDl: string:= JsonOf(ADl);
    Assert.Contains(JDl, '"mode": "dl"', 'JSON census row under --dl-only; ' + JDl);
    Assert.AreEqual(JsonWithoutEdgesRow(J, 0), JsonWithoutEdgesRow(JDl, 1), 'JSON findings identical');
  end;
end;

procedure TDLV220LsplintLintEdgesTest.T2_LspFindingTagged;
var
  Code: Integer;
begin
  PutFact(LSP_LINE);
  Index;
  for var Verb: Integer:= 0 to 1 do
  begin
    var A: TArray<string>:= if Verb = 0 then LintArgs([]) else LintAllArgs([]);
    var Both: string:= Run(A, False, Code);
    Assert.Contains(Both, 'lsp 1, facts coverage 100 %', 'census counts the lsp edge; ' + Both);
    var Txt: string:= Run(A, True, Code);
    var LspRow: string:= LineWith(Txt, Format('FxUnit.pas:%d:', [LSP_LINE]));
    Assert.Contains(LspRow, RULE, 'the lsp edge makes the finding; ' + Txt);
    Assert.IsTrue(LspRow.EndsWith('[lsp]'), 'text tag; ' + LspRow);
    Assert.IsFalse(LineWith(Txt, Format('FxUnit.pas:%d:', [DL_LINE])).Contains('[lsp]'), 'DL finding untagged; ' + Txt);
    var J: string:= JsonOf(A);
    Assert.Contains(JsonRowAt(J, LSP_LINE), '"via":"lsp"', 'JSON tag; ' + J);
    Assert.IsFalse(JsonRowAt(J, DL_LINE).Contains('"via"'), 'DL row has no via; ' + J);
    Assert.Contains(J, '"mode": "dl+lsp"', 'JSON mode; ' + J);
  end;
end;

procedure TDLV220LsplintLintEdgesTest.T3_DlOnlyOnLintAndLintAll;
var
  Code: Integer;
begin
  var BeforeLint: string:= Run(LintArgs([]), True, Code);
  var BeforeAll: string:= Run(LintAllArgs([]), True, Code);
  PutFact(LSP_LINE);
  Index;
  Assert.AreNotEqual(BeforeLint, Run(LintArgs([]), True, Code), 'positive control: the fact changes the default answer');
  Assert.AreEqual(BeforeLint, Run(LintArgs(['--dl-only']), True, Code), 'lint --dl-only = the answer without facts');
  Assert.AreEqual(BeforeAll, Run(LintAllArgs(['--dl-only']), True, Code), 'lint-all --dl-only = the answer without facts');
  var Both: string:= Run(LintAllArgs(['--dl-only']), False, Code);
  Assert.Contains(Both, 'lsp 0, facts coverage 100 % (--dl-only: 1 lsp edge(s) not used)', 'census under --dl-only; ' + Both);
  var J: string:= JsonOf(LintArgs(['--dl-only']));
  Assert.AreEqual('', JsonRowAt(J, LSP_LINE), 'no lsp finding in JSON; ' + J);
  Assert.Contains(J, '"lsp_not_used": 1', 'JSON census; ' + J);
end;

procedure TDLV220LsplintLintEdgesTest.T4_BaselineComparesLikeWithLike;
var
  Code: Integer;
begin
  PutFact(LSP_LINE);
  Index;
  var DlBase: string:= FFx.P('dl-base.json');
  var MixBase: string:= FFx.P('mix-base.json');
  Run(LintAllArgs(['--dl-only', '--write-baseline', DlBase]), False, Code);
  Assert.AreEqual(0, Code, 'write the dl baseline');
  Assert.Contains(TFile.ReadAllText(DlBase), '"mode": "dl"', 'the dl baseline records its mode');
  Run(LintAllArgs(['--write-baseline', MixBase]), False, Code);
  Assert.Contains(TFile.ReadAllText(MixBase), '"mode": "dl+lsp"', 'the mixed baseline records its mode');
  var Refused: string:= Run(LintAllArgs(['--baseline', DlBase]), False, Code);
  Assert.AreEqual(2, Code, 'a dl baseline against a dl+lsp run is refused; ' + Refused);
  Assert.Contains(Refused, 'refused', 'says why; ' + Refused);
  Assert.Contains(Refused, '--dl-only', 'names the way out; ' + Refused);
  Run(LintAllArgs(['--dl-only', '--baseline', MixBase]), False, Code);
  Assert.AreEqual(2, Code, 'a dl+lsp baseline against a --dl-only run is refused');
  var Same: string:= Run(LintAllArgs(['--dl-only', '--baseline', DlBase]), True, Code);
  Assert.AreEqual(0, Code, 'positive control: like with like is compared, nothing new; ' + Same);
  Run(LintAllArgs(['--baseline', MixBase]), True, Code);
  Assert.AreEqual(0, Code, 'positive control: dl+lsp against dl+lsp');
  Run(LintArgs(['--baseline', DlBase]), False, Code);
  Assert.AreEqual(2, Code, 'lint <file> refuses a mixed-mode baseline too');
end;

procedure TDLV220LsplintLintEdgesTest.T5_ChartsCensusAndDlOnly;
var
  Code: Integer;

  { The chart's answer without the lines that name the time or the census. }
  function Answer(const pText: string): string;
  begin
    Result:= '';
    for var L: string in pText.Split([#10]) do
      if not (L.Contains('asked on') or L.Contains('edges: dl')) then Result:= Result + L.Trim + #10;
  end;

begin
  var Ask: TArray<string>:= ['ask', 'change-impact', '--target', 'FooDecl.TFoo.Check', '--db', FFx.P(DB), '--plain',
    '--out-root', FFx.P('charts')];
  var Before: string:= Run(Ask, False, Code);
  Assert.AreEqual(0, Code, 'ask answered; ' + Before);
  Assert.Contains(Before, 'edges: dl ', 'chart census; ' + Before);
  PutFact(LSP_LINE);
  PutFact(LSP_ONLY_LINE);
  Index;
  var Mixed: string:= Run(Ask, False, Code);
  Assert.AreEqual(0, Code, 'ask answered; ' + Mixed);
  Assert.Contains(Mixed, 'lsp 2, facts coverage 100 %', 'chart census counts the lsp edges; ' + Mixed);
  Assert.AreNotEqual(Answer(Before), Answer(Mixed), 'positive control: the lsp edges change the chart');
  var DlOnly: string:= Run(Ask + ['--dl-only'], False, Code);
  Assert.AreEqual(0, Code, 'ask --dl-only answered; ' + DlOnly);
  Assert.Contains(DlOnly, '(--dl-only: 2 lsp edge(s) not used)', 'census under --dl-only; ' + DlOnly);
  Assert.AreEqual(Answer(Before), Answer(DlOnly), '--dl-only draws the chart of the index without facts');
end;
procedure TDLV220LsplintLintEdgesTest.T6_PrReportPreviousModeGuard;
var
  Code: Integer;
begin
  PutFact(LSP_LINE);
  Index;
  var B: TTeamBundle:= Default(TTeamBundle);
  B.Project:= 'Fx';
  B.Revision:= 'r1';
  B.CommitTime:= '2026-12-21T00:00:00Z';
  B.EdgeMode:= 'dl';
  B.FactsCoverage:= 0;
  var Zip: string:= SaveTeamBundle(FFx.P('store'), B);
  var Loaded: TTeamBundle;
  var Why: string;
  Assert.IsTrue(LoadTeamBundle(Zip, True, Loaded, Why), 'bundle reads back; ' + Why);
  Assert.AreEqual('dl', Loaded.EdgeMode, 'the bundle records its edge mode');
  var Pr: TArray<string>:= ['pr-report', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none',
    '--base', 'HEAD', '--output', FFx.P('pr.md'), '--previous', Zip];
  var Refused: string:= Run(Pr, False, Code);
  Assert.AreEqual(2, Code, 'refused; ' + Refused);
  Assert.Contains(Refused, 'a comparison across edge modes is refused', 'mode guard; ' + Refused);
  var Same: string:= Run(Pr + ['--dl-only'], False, Code);
  Assert.IsFalse(Same.Contains('across edge modes'), 'positive control: same mode passes the guard; ' + Same);
  Assert.Contains(Same, '--base', 'and stops at --base (no repository here); ' + Same);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220LsplintLintEdgesTest);

end.
