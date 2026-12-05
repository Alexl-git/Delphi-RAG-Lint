unit DLT.T2n1.Viewer;

/// <summary>Twin of run_v158_viewer.ps1: the `ask who-writes` page speaks the host bridge v1 (ready, open, recentre), has back/forward and recentre, keeps draglint:// without a host, fills its host and re-fits on resize; meta.json carries "viewer": 1 and nodes[] (one per draglint link, with the qualified name a recentre posts), the same list inline in the page; the page script parses (node --check).</summary>
/// <remarks>Same checks and expectations as the runner, with its positive controls (the page embeds the chart; the nodes check fails on a page whose node list is cut). The engine runs in-process (TDLEngine) with DRAGLINT_ASK_REPORT and DRAGLINT_DOT set around the calls; dot.exe is Graphviz at its fixed install path. Scratch folder from TC4Fx. SKIP-ONLY when node.exe is not on PATH: the node --check arm. Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v158_viewer.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1ViewerTest = class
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
    procedure N9ViewerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Engine,
  DLT.Process;

const
  AsciiMax = $7F;
  DotExe = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe';  // dl:ok hardcoded-absolute-path@8ac0 -- REVIEWED 2026-12-04 DTEST2n: Graphviz sits at this fixed path on every build box (the runner -Dot default)

/// <summary>Qualified names of the nodes of a JSON array, joined with a bar.</summary>
function QNames(pArr: TJSONValue): string;
begin
  Result:= '';
  if pArr is TJSONArray then
    for var V: TJSONValue in TJSONArray(pArr) do
      Result:= Result + (if Result = '' then '' else '|') + C4Str(V, 'qname');
end;

/// <summary>The runner's NodesAgree: one node per svg draglint link, the same list inline in the page and in meta.json.</summary>
function NodesAgree(const pHtml: string; pMeta: TJSONValue): Boolean;
begin
  Result:= False;
  var Svg: string:= TRegEx.Match(pHtml, '<svg .*?</svg>', [roSingleLine]).Value;
  var Links: Integer:= TRegEx.Matches(Svg, 'xlink:href="draglint://').Count;
  var InText: string:= TRegEx.Match(pHtml, '<script type="application/json" id="dl-nodes">(.*?)</script>', [roSingleLine]).Groups[1].Value;
  if InText = '' then
    Exit;
  var InArr: TJSONValue:= TJSONObject.ParseJSONValue(InText);
  try
    var MetaNodes: TJSONValue:= (if pMeta = nil then nil else pMeta.FindValue('nodes'));
    var InCount: Integer:= (if InArr is TJSONArray then TJSONArray(InArr).Count else 0);
    var MnCount: Integer:= (if MetaNodes is TJSONArray then TJSONArray(MetaNodes).Count else 0);
    Result:= (Links > 0) and (MnCount = Links) and (InCount = Links) and (QNames(InArr) = QNames(MetaNodes));
  finally
    InArr.Free;
  end;
end;

/// <summary>The node of meta.nodes with a qualified name; nil when absent.</summary>
function NodeOf(pMeta: TJSONValue; const pQName: string): TJSONValue;
begin
  Result:= nil;
  var Nodes: TJSONValue:= (if pMeta = nil then nil else pMeta.FindValue('nodes'));
  if Nodes is TJSONArray then
    for var V: TJSONValue in TJSONArray(Nodes) do
      if C4Str(V, 'qname') = pQName then
        Exit(V);
end;

procedure TDLT2n1ViewerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nviewer');
  try
    Fx.CopyFixture('tests\fixtures\compare-verb');
    var Proj: string:= Fx.P('Cmp.dproj');
    var Db: string:= Fx.P('cmp.sqlite');
    FRec.Add('dot.exe present', TFile.Exists(DotExe), DotExe);
    SetEnvironmentVariable('DRAGLINT_ASK_REPORT', PChar(Fx.P('no-such-Ask-Report.ps1')));
    SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotExe));
    var Rc: Integer;
    try
      TDLEngine.Run(['index', '--project', Proj, '--db', Db], Fx.Work);
      FRec.Add('fixture indexed', TFile.Exists(Db));
      var R: TDLRunResult:= TDLEngine.Run(['ask', 'who-writes', '--target', 'Unit1.TFoo.FName', '--project', Proj, '--db', Db, '--plain', '--out-root', Fx.P('out')], Fx.Work);
      Rc:= R.ExitCode;
      FRec.Add('ask who-writes exits 0', Rc = 0, 'exit=' + IntToStr(Rc) + ' err=' + R.StdErr);
    finally
      SetEnvironmentVariable('DRAGLINT_ASK_REPORT', nil);
      SetEnvironmentVariable('DRAGLINT_DOT', nil);
    end;
    var Pages: TArray<string>:= (if TDirectory.Exists(Fx.P('out')) then TDirectory.GetFiles(Fx.P('out'), 'index.html', TSearchOption.soAllDirectories) else nil);
    FRec.Add('page written', Length(Pages) > 0);
    if Length(Pages) = 0 then
      Exit;
    var H: string:= TFile.ReadAllText(Pages[0], TEncoding.UTF8);
    FRec.Add('POSITIVE CONTROL: page embeds the chart svg and its draglint links', H.Contains('<svg ') and H.Contains('draglint://open'));
    FRec.Add('host detection', H.Contains('window.chrome && window.chrome.webview'));
    FRec.Add('bridge message ready (v1)', H.Contains('kind: ''ready'''));
    FRec.Add('bridge message open with file + line', H.Contains('kind: ''open'''));
    FRec.Add('bridge message recentre', H.Contains('kind: ''recentre'''));
    FRec.Add('back and forward buttons', H.Contains('data-nav="back"') and H.Contains('data-nav="forward"'));
    FRec.Add('recentre button', H.Contains('data-zoom="recentre"'));
    FRec.Add('DOC-R1 kept: without a host the click is not cancelled', H.Contains('DOC-R1'));
    var Meta: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(TPath.GetDirectoryName(Pages[0]), 'meta.json'), TEncoding.UTF8));
    try
      FRec.Add('meta.json viewer = 1', (Meta <> nil) and (C4Str(Meta, 'viewer') = '1'), 'viewer=' + C4Str(Meta, 'viewer'));
      FRec.Add('old keys survive (question, regenerate)', (C4Str(Meta, 'question') = 'who-writes') and (Meta.FindValue('regenerate') <> nil) and (Meta.FindValue('regenerate') is not TJSONNull) and (C4Str(Meta, 'regenerate') <> '') and (C4Str(Meta, 'regenerate') <> 'false'));
      FRec.Add('meta.json nodes[] = one per svg draglint link, same list inline in the page', NodesAgree(H, Meta), 'nodes=' + IntToStr(C4Len(Meta, 'nodes')));
      var Cut: string:= TRegEx.Replace(H, '(<script type="application/json" id="dl-nodes">).*?(</script>)', '$1[]$2', [roSingleLine]);
      FRec.Add('POSITIVE CONTROL: the nodes check fails on a page whose node list is cut', not NodesAgree(Cut, Meta));
      var Load: TJSONValue:= NodeOf(Meta, 'Unit1.TFoo.Load');
      FRec.Add('a routine row resolves to its qualified name and recentres as butterfly', (Load <> nil) and (C4Str(Load, 'recentre.question') = 'butterfly') and (C4Str(Load, 'recentre.target') = 'Unit1.TFoo.Load') and (C4Int(Load, 'line') = 27), 'nodes=' + C4Str(Meta, 'nodes'));  // dl:ok large-magic-number@1f39, magic-literal@1f39 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
      var Target: TJSONValue:= NodeOf(Meta, 'Unit1.TFoo.FName');
      FRec.Add('the target row (a field, like the chart''s target) keeps the chart''s question', (Target <> nil) and (C4Str(Target, 'recentre.question') = 'who-writes'));
    finally
      Meta.Free;
    end;
    FRec.Add('recentre posts the node''s target, not an SVG title', H.Contains('n.recentre.target') and not TRegEx.IsMatch(H, 'querySelector\(''title''\); post'));
    FRec.Add('tab strip in the page (host sends tabs; page posts tab / close)', H.Contains('id="dl-tabs"') and H.Contains('kind: ''tab''') and H.Contains('kind: ''close''') and H.Contains('m.kind === ''tabs'''));
    FRec.Add('fills its host and re-fits on resize (spec 3.4.1)', H.Contains('html,body{height:100%;}') and H.Contains('ResizeObserver') and H.Contains('fitWindow') and H.Contains('xMidYMid meet'));
    var Parts: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(H, '<(script|style)>.*?</\1>', [roSingleLine]) do
      Parts:= Parts + [M.Value];
    var Code: string:= string.Join('', Parts);
    var Ascii: Boolean:= True;
    for var C: Char in Code do
      if Ord(C) > AsciiMax then
        Ascii:= False;
    FRec.Add('7-bit ASCII page script and style', Ascii);
    var Node: string:= FileSearch('node.exe', GetEnvironmentVariable('PATH'));
    if Node = '' then
      FRec.Add('page script parses (node --check)', True, 'SKIP: node not on PATH')
    else
    begin
      var Scripts: TArray<string>:= nil;
      for var M: TMatch in TRegEx.Matches(H, '<script>(.*?)</script>', [roSingleLine]) do
        Scripts:= Scripts + [M.Groups[1].Value];
      var Js: string:= string.Join(#10, Scripts);
      TFile.WriteAllText(Fx.P('page.js'), Js, TEncoding.UTF8);
      var N: TDLProcResult:= TDLProcess.Run(Node, ['--check', Fx.P('page.js')], Fx.Work);
      FRec.Add('page script parses (node --check)', N.ExitCode = 0, N.Both);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2n1ViewerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1ViewerTest.N9ViewerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('N9ViewerCheck', ['dot.exe present', 'fixture indexed', 'ask who-writes exits 0', 'page written', 'POSITIVE CONTROL: page embeds the chart svg and its draglint links', 'host detection',
    'bridge message ready (v1)', 'bridge message open with file + line', 'bridge message recentre', 'back and forward buttons', 'recentre button', 'DOC-R1 kept: without a host the click is not cancelled',
    'meta.json viewer = 1', 'old keys survive (question, regenerate)', 'meta.json nodes[] = one per svg draglint link, same list inline in the page',
    'POSITIVE CONTROL: the nodes check fails on a page whose node list is cut', 'a routine row resolves to its qualified name and recentres as butterfly',
    'the target row (a field, like the chart''s target) keeps the chart''s question', 'recentre posts the node''s target, not an SVG title',
    'tab strip in the page (host sends tabs; page posts tab / close)', 'fills its host and re-fits on resize (spec 3.4.1)', '7-bit ASCII page script and style', 'page script parses (node --check)']);
  TDUnitX.RegisterTestFixture(TDLT2n1ViewerTest);

end.
