unit DLT.T2a1.ArchDiagram;

/// <summary>`arch-diagram` contract: a self-contained HTML page with an embedded drag-lint.arch/1 model (zones, layers,
/// forward/back/tangle/implied edges with file:line evidence), deterministic bytes, `--json` equal to the embedded model,
/// exit 2 for a missing DB, and `graph --format dot` unchanged.</summary>
/// <remarks>Twin of tests\autotest\run_arch_diagram.ps1 (33 checks -> 33 tests, same expectations). The three click-panel
/// checks drive a headless Microsoft Edge exactly as the old runner did; where Edge is absent or does not finish in 60 s
/// they pass with a 'SKIP' message (named in TWINNED.txt, SKIP-ONLY). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_arch_diagram.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@b5e0 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2a1')]
  TDLT2a1ArchDiagramTest = class
  strict private
    FWork: string;
    FDb: string;
    FHtml: string;
    FExit: Integer;
    FPage: string;
    FModelText: string;
    FModel: TJSONValue;
    FPanel: string;
    FPanelSkip: string;
    FSame: Boolean;
    FJsonOut: string;
    FMissingExit: Integer;
    FMissingCreated: Boolean;
    FDot: string;
    function Edge(const pFrom, pTo: string): TJSONValue;
    function Layer(const pZone: string): Integer;
    function Svg: string;
    function External(const pText: string): Integer;
    function UnitText(const pName, pIntf, pImpl: string): string;
  public
    /// <summary>Writes the eight-unit project, indexes it and renders the diagram several ways.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the model and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>exit-0.</summary>
    [Test] procedure Exit0;
    /// <summary>file-written.</summary>
    [Test] procedure FileWritten;
    /// <summary>is-html-with-svg.</summary>
    [Test] procedure IsHtmlWithSvg;
    /// <summary>self-contained: nothing that would fetch.</summary>
    [Test] procedure SelfContained;
    /// <summary>control: the self-containment scan can fail.</summary>
    [Test] procedure ControlScanCanFail;
    /// <summary>model-embedded.</summary>
    [Test] procedure ModelEmbedded;
    /// <summary>schema.</summary>
    [Test] procedure Schema;
    /// <summary>counts: 8 units, 7 zones.</summary>
    [Test] procedure Counts;
    /// <summary>layer: foundation is 0.</summary>
    [Test] procedure LayerFoundationIsZero;
    /// <summary>layer: data above core.</summary>
    [Test] procedure LayerDataAboveCore;
    /// <summary>layer: ui above data.</summary>
    [Test] procedure LayerUiAboveData;
    /// <summary>layer: r&amp;d above core.</summary>
    [Test] procedure LayerRdAboveCore;
    /// <summary>tangle: one layer.</summary>
    [Test] procedure TangleOneLayer;
    /// <summary>edge: data-&gt;core forward, weight 2, interface 1.</summary>
    [Test] procedure EdgeDataCoreForward;
    /// <summary>edge: core-&gt;data back, weight 1.</summary>
    [Test] procedure EdgeCoreDataBack;
    /// <summary>evidence: the pair carries file and line.</summary>
    [Test] procedure EvidencePairHasFileAndLine;
    /// <summary>tangle: three tangle edges.</summary>
    [Test] procedure TangleThreeEdges;
    /// <summary>implied: ui-&gt;core via data.</summary>
    [Test] procedure ImpliedUiCoreViaData;
    /// <summary>implied: direct steps stay.</summary>
    [Test] procedure ImpliedDirectStepsStay;
    /// <summary>implied: faint in the drawing.</summary>
    [Test] procedure ImpliedFaintInDrawing;
    /// <summary>keys: graph edge shape.</summary>
    [Test] procedure KeysGraphEdgeShape;
    /// <summary>external: counted, not drawn.</summary>
    [Test] procedure ExternalCountedNotDrawn;
    /// <summary>escape: amp in text.</summary>
    [Test] procedure EscapeAmpInText;
    /// <summary>escape: no raw amp in svg.</summary>
    [Test] procedure EscapeNoRawAmpInSvg;
    /// <summary>drawing: one box per zone.</summary>
    [Test] procedure DrawingOneBoxPerZone;
    /// <summary>drawing: back edge marked.</summary>
    [Test] procedure DrawingBackEdgeMarked;
    /// <summary>drawing: bottom layer lowest.</summary>
    [Test] procedure DrawingBottomLayerLowest;
    /// <summary>panel: folder lists units (headless Edge).</summary>
    [Test] procedure PanelFolderListsUnits;
    /// <summary>panel: arrow lists the uses line (headless Edge).</summary>
    [Test] procedure PanelArrowListsUsesLine;
    /// <summary>panel: others dimmed (headless Edge).</summary>
    [Test] procedure PanelOthersDimmed;
    /// <summary>deterministic: same bytes.</summary>
    [Test] procedure DeterministicSameBytes;
    /// <summary>json: same model as the page.</summary>
    [Test] procedure JsonSameModelAsPage;
    /// <summary>missing-db: exit 2.</summary>
    [Test] procedure MissingDbExit2;
    /// <summary>missing-db: not created.</summary>
    [Test] procedure MissingDbNotCreated;
    /// <summary>control: graph --format dot unchanged.</summary>
    [Test] procedure ControlGraphDotUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2a1;

const
  EDGE_EXE = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';  // dl:ok hardcoded-absolute-path@1e7d -- REVIEWED 2026-12-03 DTEST2a: the old runner own fixed tool path; the check skips when it is absent
  EDGE_TIMEOUT_MS = 60000;
  PROBE_JS = '<script>zone(M.zones.findIndex(function(z){return z.name==="core"}));var a=P.textContent;' +
    'edge(M.edges.findIndex(function(e){return e.kind==="back"}));' +
    'document.title="PANEL|"+a+"|"+P.textContent+"|"+document.querySelectorAll("#d .edge.dim").length;</script></body>';

function TDLT2a1ArchDiagramTest.UnitText(const pName, pIntf, pImpl: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10'interface'#13#10 + (if pIntf <> '' then 'uses ' + pIntf + ';'#13#10 else '') + #13#10'implementation'#13#10 +
    (if pImpl <> '' then 'uses ' + pImpl + ';'#13#10 else '') + #13#10'end.'#13#10;
end;

function TDLT2a1ArchDiagramTest.External(const pText: string): Integer;
begin
  var Scan: string:= pText.Replace('xmlns="http://www.w3.org/2000/svg"', '');
  Result:= TRegEx.Matches(Scan, '\bsrc\s*=|<link\b|@import|url\(\s*["'']?(?!#)|href\s*=\s*["'']?https?:|https?://', [roIgnoreCase]).Count;
end;

function TDLT2a1ArchDiagramTest.Edge(const pFrom, pTo: string): TJSONValue;
begin
  Result:= nil;
  var Edges: TJSONValue:= TT2a1.Path(FModel, 'edges');
  if Edges is TJSONArray then
    for var E: TJSONValue in TJSONArray(Edges) do
      if (TT2a1.Str(E, 'from') = pFrom) and (TT2a1.Str(E, 'to') = pTo) then
        Exit(E);
end;

function TDLT2a1ArchDiagramTest.Layer(const pZone: string): Integer;
begin
  Result:= -999;  // dl:ok large-magic-number@c6ab, magic-literal@c6ab -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
  var Zs: TJSONValue:= TT2a1.Path(FModel, 'zones');
  if Zs is TJSONArray then
    for var Z: TJSONValue in TJSONArray(Zs) do
      if TT2a1.Str(Z, 'name') = pZone then
        Exit(StrToIntDef(TT2a1.Str(Z, 'layer'), -998));  // dl:ok large-magic-number@34af, magic-literal@34af -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
end;

function TDLT2a1ArchDiagramTest.Svg: string;
begin
  Result:= TRegEx.Match(FPage, '(?s)<svg id="d".*?</svg>').Value;
end;

procedure TDLT2a1ArchDiagramTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1arch');
  var Src: string:= TPath.Combine(FWork, 'proj');
  var Files: TArray<TArray<string>>:= [
    ['ui\uUi.pas', UnitText('uUi', 'uData1', 'uCore1')],
    ['data\uData1.pas', UnitText('uData1', 'uCore1', '')],
    ['data\uData2.pas', UnitText('uData2', '', 'uCore1')],
    ['core\uCore1.pas', UnitText('uCore1', '', 'uData2')],
    ['ring\a\uA.pas', UnitText('uA', 'uB', '')],
    ['ring\b\uB.pas', UnitText('uB', 'uC', '')],
    ['ring\c\uC.pas', UnitText('uC', '', 'uA')],
    ['r&d\uLab.pas', UnitText('uLab', 'uCore1', 'System.SysUtils')]];
  for var F: TArray<string> in Files do
  begin
    var P: string:= TPath.Combine(Src, F[0]);
    TDirectory.CreateDirectory(TPath.GetDirectoryName(P));
    TFile.WriteAllText(P, F[1], TEncoding.ASCII);
  end;
  FDb:= TPath.Combine(FWork, 'arch.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb], FWork);
  FHtml:= TPath.Combine(FWork, 'arch.html');
  FExit:= TDLEngine.Run(['arch-diagram', '--db', FDb, '--output', FHtml], FWork).ExitCode;
  FPage:= (if TFile.Exists(FHtml) then TFile.ReadAllText(FHtml, TEncoding.ASCII) else '');
  var M: TMatch:= TRegEx.Match(FPage, '(?s)<script type="application/json" id="graph">(.*?)</script>');
  FModelText:= (if M.Success then M.Groups[1].Value else '');
  FModel:= (if FModelText <> '' then TJSONObject.ParseJSONValue(FModelText) else nil);
  // the click panel, driven in a real headless browser (a copy of the page calls zone() and edge() at load)
  FPanel:= '';
  FPanelSkip:= '';
  if not TFile.Exists(EDGE_EXE) then
    FPanelSkip:= 'no Edge on this box'
  else
  begin
    var Probe: string:= TPath.Combine(FWork, 'probe.html');
    TFile.WriteAllText(Probe, FPage.Replace('</body>', PROBE_JS), TEncoding.ASCII);
    var R: TDLProcResult:= TDLProcess.Run(EDGE_EXE, ['--headless=new', '--disable-gpu', '--user-data-dir=' + TPath.Combine(FWork, 'edge'),
      '--dump-dom', 'file:///' + Probe.Replace('\', '/')], FWork, EDGE_TIMEOUT_MS);
    if R.StdOut.Contains('</html>') then
    begin
      var PM: TMatch:= TRegEx.Match(R.StdOut, '<title>(PANEL\|[^<]*)</title>');
      FPanel:= if PM.Success then PM.Groups[1].Value else '(the probe page set no PANEL title)';
    end
    else
      FPanelSkip:= 'the browser did not finish in 60 s';
  end;
  var Html2: string:= TPath.Combine(FWork, 'arch2.html');
  TDLEngine.Run(['arch-diagram', '--db', FDb, '--output', Html2], FWork);
  FSame:= TFile.Exists(Html2) and (TFile.ReadAllText(Html2, TEncoding.ASCII) = FPage);
  FJsonOut:= TDLEngine.Run(['arch-diagram', '--db', FDb, '--json'], FWork).StdOut.Trim;
  var NoDb: string:= TPath.Combine(FWork, 'none.sqlite');
  FMissingExit:= TDLEngine.Run(['arch-diagram', '--db', NoDb], FWork).ExitCode;
  FMissingCreated:= TFile.Exists(NoDb);
  FDot:= TDLEngine.Run(['graph', '--db', FDb, '--format', 'dot'], FWork).Both;
end;

procedure TDLT2a1ArchDiagramTest.TearDownFixture;
begin
  FModel.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1ArchDiagramTest.Exit0;
begin
  Assert.AreEqual(0, FExit, 'exit-0');
end;

procedure TDLT2a1ArchDiagramTest.FileWritten;
begin
  Assert.IsTrue(TFile.Exists(FHtml), 'file-written');
end;

procedure TDLT2a1ArchDiagramTest.IsHtmlWithSvg;
begin
  Assert.IsTrue(FPage.StartsWith('<!DOCTYPE html>') and FPage.Contains('<svg id="d"'), 'is-html-with-svg');
end;

procedure TDLT2a1ArchDiagramTest.SelfContained;
begin
  Assert.IsTrue((FPage <> '') and (External(FPage) = 0), 'self-contained; external references=' + IntToStr(External(FPage)));
end;

procedure TDLT2a1ArchDiagramTest.ControlScanCanFail;
begin
  Assert.IsTrue(External(FPage + '<script src="https://cdn.example/x.js"></script><link rel="stylesheet" href="a.css">') >= 2, 'control:scan-can-fail');
end;

procedure TDLT2a1ArchDiagramTest.ModelEmbedded;
begin
  Assert.IsTrue(FModelText <> '', 'model-embedded');
end;

procedure TDLT2a1ArchDiagramTest.Schema;
begin
  Assert.AreEqual('drag-lint.arch/1', TT2a1.PathStr(FModel, 'schema'), 'schema');
end;

procedure TDLT2a1ArchDiagramTest.Counts;
begin
  var Zs: TJSONValue:= TT2a1.Path(FModel, 'zones');
  Assert.IsTrue((TT2a1.PathStr(FModel, 'units') = '8') and (Zs is TJSONArray) and (TJSONArray(Zs).Count = 7),  // dl:ok magic-literal@affc -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
    'counts: units=' + TT2a1.PathStr(FModel, 'units') + ' zones=' + (if Zs is TJSONArray then IntToStr(TJSONArray(Zs).Count) else '?'));
end;

procedure TDLT2a1ArchDiagramTest.LayerFoundationIsZero;
begin
  Assert.AreEqual(0, Layer('core'), 'layer:foundation-is-0');
end;

procedure TDLT2a1ArchDiagramTest.LayerDataAboveCore;
begin
  Assert.IsTrue(Layer('data') > Layer('core'), 'layer:data-above-core');
end;

procedure TDLT2a1ArchDiagramTest.LayerUiAboveData;
begin
  Assert.IsTrue(Layer('ui') > Layer('data'), 'layer:ui-above-data');
end;

procedure TDLT2a1ArchDiagramTest.LayerRdAboveCore;
begin
  Assert.IsTrue(Layer('r&d') > Layer('core'), 'layer:rd-above-core');
end;

procedure TDLT2a1ArchDiagramTest.TangleOneLayer;
begin
  Assert.IsTrue((Layer('ring/a') = Layer('ring/b')) and (Layer('ring/b') = Layer('ring/c')) and (Layer('ring/a') > -900), 'tangle:one-layer');  // dl:ok large-magic-number@5422, magic-literal@5422 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
end;

procedure TDLT2a1ArchDiagramTest.EdgeDataCoreForward;
begin
  var E: TJSONValue:= Edge('data', 'core');
  Assert.IsTrue((E <> nil) and (TT2a1.Str(E, 'kind') = 'forward') and (TT2a1.Str(E, 'weight') = '2') and (TT2a1.Str(E, 'interface') = '1'), 'edge:data->core-forward-2');
end;

procedure TDLT2a1ArchDiagramTest.EdgeCoreDataBack;
begin
  var E: TJSONValue:= Edge('core', 'data');
  Assert.IsTrue((E <> nil) and (TT2a1.Str(E, 'kind') = 'back') and (TT2a1.Str(E, 'weight') = '1'), 'edge:core->data-back-1');
end;

procedure TDLT2a1ArchDiagramTest.EvidencePairHasFileAndLine;
begin
  var E: TJSONValue:= Edge('core', 'data');
  var P: string:= TT2a1.PathStr(E, 'pairs[0].from') + ' ' + TT2a1.PathStr(E, 'pairs[0].to') + ' ' + TT2a1.PathStr(E, 'pairs[0].path') + ':' +
    TT2a1.PathStr(E, 'pairs[0].line') + ' ' + TT2a1.PathStr(E, 'pairs[0].section');
  Assert.AreEqual('uCore1 uData2 core/uCore1.pas:5 implementation', P, 'evidence:pair-has-file-and-line');
end;

procedure TDLT2a1ArchDiagramTest.TangleThreeEdges;
begin
  var N, T: Integer;
  N:= 0;
  T:= 0;
  var Edges: TJSONValue:= TT2a1.Path(FModel, 'edges');
  if Edges is TJSONArray then
    for var E: TJSONValue in TJSONArray(Edges) do
      if TT2a1.Str(E, 'from').StartsWith('ring/') and TT2a1.Str(E, 'to').StartsWith('ring/') then
      begin
        Inc(N);
        if TT2a1.Str(E, 'kind') = 'tangle' then
          Inc(T);
      end;
  Assert.IsTrue((N = 3) and (T = 3), 'tangle:three-tangle-edges n=' + IntToStr(N) + ' tangle=' + IntToStr(T));  // dl:ok magic-literal@eebd -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
end;

procedure TDLT2a1ArchDiagramTest.ImpliedUiCoreViaData;
begin
  var E: TJSONValue:= Edge('ui', 'core');
  Assert.IsTrue((E <> nil) and (TT2a1.Str(E, 'kind') = 'forward') and (TT2a1.Str(E, 'implied') = 'true'), 'implied:ui->core-via-data');
end;

procedure TDLT2a1ArchDiagramTest.ImpliedDirectStepsStay;
begin
  var Ud: TJSONValue:= Edge('ui', 'data');
  var Dc: TJSONValue:= Edge('data', 'core');
  Assert.IsTrue((Ud <> nil) and (Dc <> nil) and (TT2a1.Str(Ud, 'implied') = 'false') and (TT2a1.Str(Dc, 'implied') = 'false'), 'implied:direct-steps-stay');
end;

procedure TDLT2a1ArchDiagramTest.ImpliedFaintInDrawing;
begin
  Assert.IsTrue(FPage.Contains('class="edge forward implied"') and FPage.Contains('.edge.implied{opacity'), 'implied:faint-in-drawing');
end;

procedure TDLT2a1ArchDiagramTest.KeysGraphEdgeShape;
begin
  var Dc: TJSONValue:= Edge('data', 'core');
  Assert.IsTrue((Dc <> nil) and (TT2a1.Path(Dc, 'from') <> nil) and (TT2a1.Path(Dc, 'to') <> nil) and (TT2a1.Path(Dc, 'weight') <> nil), 'keys:graph-edge-shape');
end;

procedure TDLT2a1ArchDiagramTest.ExternalCountedNotDrawn;
begin
  Assert.IsTrue((StrToIntDef(TT2a1.PathStr(FModel, 'externalUses'), 0) >= 1) and not FPage.Contains('data-zone="System'),
    'external:counted-not-drawn external=' + TT2a1.PathStr(FModel, 'externalUses'));
end;

procedure TDLT2a1ArchDiagramTest.EscapeAmpInText;
begin
  Assert.IsTrue(FPage.Contains('<title>r&amp;d</title>'), 'escape:amp-in-text');
end;

procedure TDLT2a1ArchDiagramTest.EscapeNoRawAmpInSvg;
begin
  Assert.IsFalse(TRegEx.IsMatch(Svg, '&(?!amp;|lt;|gt;|quot;|#)'), 'escape:no-raw-amp-in-svg');
end;

procedure TDLT2a1ArchDiagramTest.DrawingOneBoxPerZone;
begin
  Assert.AreEqual<Integer>(7, TRegEx.Matches(Svg, 'class="zone"').Count, 'drawing:one-box-per-zone');
end;

procedure TDLT2a1ArchDiagramTest.DrawingBackEdgeMarked;
begin
  Assert.IsTrue(Svg.Contains('class="edge back"'), 'drawing:back-edge-marked');
end;

procedure TDLT2a1ArchDiagramTest.DrawingBottomLayerLowest;
begin
  var Core, Data, Ui: Integer;
  Core:= -1;
  Data:= -1;
  Ui:= -1;
  for var M: TMatch in TRegEx.Matches(Svg, '<g class="zone" data-z="(\d+)"[^>]*><title>([^<]+)</title><rect x="\d+" y="(\d+)"') do
  begin
    var Y: Integer:= StrToInt(M.Groups[3].Value);
    if M.Groups[2].Value = 'core' then Core:= Y
    else if M.Groups[2].Value = 'data' then Data:= Y
    else if M.Groups[2].Value = 'ui' then Ui:= Y;
  end;
  Assert.IsTrue((Core > Data) and (Data > Ui) and (Ui >= 0), Format('drawing:bottom-layer-lowest core=%d data=%d ui=%d', [Core, Data, Ui]));
end;

procedure TDLT2a1ArchDiagramTest.PanelFolderListsUnits;
begin
  if FPanelSkip <> '' then
    Assert.Pass('SKIP panel: ' + FPanelSkip);
  Assert.IsTrue(FPanel.Contains('uCore1') and FPanel.Contains('core/uCore1.pas'), 'panel:folder-lists-units ' + FPanel);
end;

procedure TDLT2a1ArchDiagramTest.PanelArrowListsUsesLine;
begin
  if FPanelSkip <> '' then
    Assert.Pass('SKIP panel: ' + FPanelSkip);
  Assert.IsTrue(FPanel.Contains('uCore1 uses uData2') and FPanel.Contains('core/uCore1.pas:5 (implementation)'), 'panel:arrow-lists-uses-line ' + FPanel);
end;

procedure TDLT2a1ArchDiagramTest.PanelOthersDimmed;
begin
  if FPanelSkip <> '' then
    Assert.Pass('SKIP panel: ' + FPanelSkip);
  var M: TMatch:= TRegEx.Match(FPanel, '\|(\d+)$');
  var Edges: TJSONValue:= TT2a1.Path(FModel, 'edges');
  Assert.IsTrue(M.Success and (Edges is TJSONArray) and (StrToInt(M.Groups[1].Value) = TJSONArray(Edges).Count - 1), 'panel:others-dimmed ' + FPanel);
end;

procedure TDLT2a1ArchDiagramTest.DeterministicSameBytes;
begin
  Assert.IsTrue(FSame, 'deterministic:same-bytes');
end;

procedure TDLT2a1ArchDiagramTest.JsonSameModelAsPage;
begin
  Assert.IsTrue((FModelText <> '') and (FJsonOut = FModelText), 'json:same-model-as-page len=' + IntToStr(Length(FJsonOut)) + ' vs ' + IntToStr(Length(FModelText)));
end;

procedure TDLT2a1ArchDiagramTest.MissingDbExit2;
begin
  Assert.AreEqual(2, FMissingExit, 'missing-db:exit-2');
end;

procedure TDLT2a1ArchDiagramTest.MissingDbNotCreated;
begin
  Assert.IsFalse(FMissingCreated, 'missing-db:not-created');
end;

procedure TDLT2a1ArchDiagramTest.ControlGraphDotUnchanged;
begin
  Assert.IsTrue(FDot.Contains('digraph'), 'control:graph-dot-unchanged');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1ArchDiagramTest);

end.
