unit DLT.T4fs17.MarkdownTextNodes;

/// <summary>Twin of run_markdown_text_nodes.ps1 (E-PARITY-GRAPHIFY, wave 147 B2 / 148 TN): a project index admits the README.md beside the project file as text nodes (string_literals source 'md', kinds md-heading / md-text, owner_name = the enclosing heading); fenced code and front matter are no text nodes, no directive preprocessing touches Markdown, directory walks admit no .md; `graph --format json` carries text_nodes and text_edges, `--format html` draws the text layer (note boxes, dashed edges, toggle, legend); lint-all anchors no finding in a .md.</summary>
/// <remarks>Twin of run_markdown_text_nodes.ps1; 21 checks as the runner (1:1, same labels, same conditions, case-insensitive compares as PowerShell -eq / -like / -match). The fixture is the runner's verbatim, written under a scratch folder; every --db goes through TT4fDb.Guard. The runner's 7e counts @($GJ.edges), which is 1 when the graph JSON did not parse (@($null) has one element): the twin keeps that condition. The runner never starts node; the "node" tag of the slice was a keyword hit. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_markdown_text_nodes.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17MarkdownTextNodesTest = class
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
    procedure T1S17MarkdownCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  DprSrc = '''
    program MdDemo;
    uses
      uMdA in 'uMdA.pas';
    begin
      TWidget.Create.Run;
    end.
    ''';
  UnitSrc = '''
    unit uMdA;
    interface
    type
      TWidget = class
        procedure Run;
      end;
    implementation
    procedure TWidget.Run;
    begin
    end;
    end.
    ''';
  ReadmeSrc = '''
    ---
    title: FrontMatterTitle
    ---
    # Widget guide

    The `TWidget` class lives in `uMdA` and
    wraps the RunAll flow.

    ```pascal
    SecretInFence := 1;
    ```

    ## Notes

    A literal {$IFDEF NEVER} in prose.

    AfterIfdef stays a text node.

    - ListItemOne
    - ListItemTwo mentions `NoSuchSymbolAnywhere`
    ''';
  DeepSrc = '''
    # DeepDocHeading

    DeepDocText
    ''';
  LineHeading = 4;
  LineParagraph = 6;
  LineList = 6;
  DetailLen = 400;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function CountMatching(const pRows: TTwinRows; const pCol, pSuffix: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if pRows.Cell(I, pCol).EndsWith(pSuffix, True) then
      Inc(Result);
end;

function CountArr(pDoc: TJSONValue; const pKey, pA, pAVal, pB, pBVal: string): Integer;
begin
  Result:= 0;
  var Arr: TJSONValue:= if pDoc <> nil then pDoc.FindValue(pKey) else nil;
  if Arr is TJSONArray then
    for var V: TJSONValue in TJSONArray(Arr) do
      if SameText(C4Str(V, pA), pAVal) and ((pB = '') or SameText(C4Str(V, pB), pBVal)) then
        Inc(Result);
end;

procedure TDLT4fs17MarkdownTextNodesTest.SetupFixture;  // dl:ok cyclomatic-complexity@e26b -- REVIEWED 2026-12-09 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-mdnodes');
  var Gj: TJSONValue:= nil;
  try
    Fx.Put('src\MdDemo.dpr', DprSrc + #10);
    Fx.Put('src\uMdA.pas', UnitSrc + #10);
    Fx.Put('src\README.md', ReadmeSrc + #10);
    Fx.Put('src\docs\deep.md', DeepSrc + #10);
    var Db: string:= TT4fDb.Guard(Fx.P('proj.sqlite'));
    TT3.Go(Fx, ['index', '--project', Fx.P('src\MdDemo.dpr'), '--db', Db]);
    Assert.IsTrue(FileExists(Db), 'FATAL: index --project produced no DB');

    var Files: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT path, language FROM files');
    FRec.Add('0 control: the project unit is indexed', CountMatching(Files, 'path', 'uMdA.pas') = 1, 'files=' + IntToStr(Files.Count));
    var MdIdx: TArray<Integer>:= nil;
    for var I: Integer:= 0 to Files.Count - 1 do
      if Files.Cell(I, 'path').EndsWith('README.md', True) then
        MdIdx:= MdIdx + [I];
    FRec.Add('1 README.md beside the project is a file row, language markdown', (Length(MdIdx) = 1) and SameText(Files.Cell(MdIdx[0], 'language'), 'markdown'), 'md rows=' + IntToStr(Length(MdIdx)));

    var Lits: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT kind, owner_name, text, start_line FROM string_literals WHERE source = ''md'' ORDER BY start_line');
    var H: TArray<Integer>:= Lits.Idx(['kind', 'md-heading', 'text', 'Widget guide']);
    FRec.Add('2 heading node (line 4)', (Length(H) = 1) and (StrToIntDef(Lits.Cell(H[0], 'start_line'), -1) = LineHeading), 'lits=' + IntToStr(Lits.Count));
    var P: TArray<Integer>:= nil;
    for var I: Integer:= 0 to Lits.Count - 1 do
      if SameText(Lits.Cell(I, 'kind'), 'md-text') and Lits.Cell(I, 'text').Contains('`TWidget` class lives in `uMdA` and wraps the RunAll flow.') then
        P:= P + [I];
    FRec.Add('3 paragraph node joins its lines, owned by its heading', (Length(P) = 1) and SameText(Lits.Cell(P[0], 'owner_name'), 'Widget guide') and (StrToIntDef(Lits.Cell(P[0], 'start_line'), -1) = LineParagraph), 'matches=' + IntToStr(Length(P)));
    var Leaks: Integer:= 0;
    for var I: Integer:= 0 to Lits.Count - 1 do
      if Lits.Cell(I, 'text').ToLower.Contains('secretinfence') or Lits.Cell(I, 'text').ToLower.Contains('frontmattertitle') then
        Inc(Leaks);
    FRec.Add('4 fenced code and front matter are not text nodes', (Leaks = 0) and (Lits.Count > 0), 'leaks=' + IntToStr(Leaks) + ' nodes=' + IntToStr(Lits.Count));
    FRec.Add('5 no directive preprocessing: text after {$IFDEF NEVER} survives', Lits.CountWhere(['text', 'AfterIfdef stays a text node.', 'owner_name', 'Notes']) = 1);
    FRec.Add('5b list items are their own nodes', Lits.CountWhere(['text', 'ListItemOne']) = 1);
    FRec.Add('6 a .md in a subfolder is not admitted', CountMatching(Files, 'path', 'deep.md') = 0);

    var Q: string:= TT3.Go(Fx, ['query', '--text', 'AfterIfdef', '--source', 'md', '--db', Db]).StdOut;
    FRec.Add('7a query --text --source md finds the node', Rx(Q, 'README\.md:17:'), Q);

    var G: string:= TT3.Go(Fx, ['graph', '--db', Db, '--format', 'json']).StdOut;
    if G.IndexOf('{') >= 0 then
      Gj:= TJSONObject.ParseJSONValue(G.Substring(G.IndexOf('{')));
    var Nodes: Integer:= 0;
    var NodeArr: TJSONValue:= if Gj <> nil then Gj.FindValue('text_nodes') else nil;
    if NodeArr is TJSONArray then
      for var V: TJSONValue in TJSONArray(NodeArr) do
        if SameText(C4Str(V, 'file'), 'README.md') and (C4Int(V, 'line') = LineList) then
          Inc(Nodes);
    FRec.Add('7b graph json has the README text nodes', Nodes = 1, 'nodes=' + IntToStr(Nodes) + ' ' + Copy(G, 1, DetailLen));
    var E1: Integer:= CountArr(Gj, 'text_edges', 'to', 'uMdA', 'name', 'TWidget');
    var E2: Integer:= CountArr(Gj, 'text_edges', 'to', 'uMdA', 'name', 'uMdA');
    FRec.Add('7c text_edges link `TWidget` and `uMdA` to unit uMdA', (E1 = 1) and (E2 = 1), 'edges to uMdA: TWidget=' + IntToStr(E1) + ' uMdA=' + IntToStr(E2));
    FRec.Add('7d an unknown backticked name makes no edge', CountArr(Gj, 'text_edges', 'name', 'NoSuchSymbolAnywhere', '', '') = 0);
    var EdgeCount: Integer:= 1;
    var EdgeArr: TJSONValue:= if Gj <> nil then Gj.FindValue('edges') else nil;
    if EdgeArr is TJSONArray then
      EdgeCount:= TJSONArray(EdgeArr).Count;
    FRec.Add('7e the unit edges are still there', EdgeCount >= 1, 'edges=' + IntToStr(EdgeCount));

    var Html: string:= TT3.Go(Fx, ['graph', '--db', Db, '--format', 'html']).StdOut;
    FRec.Add('7f graph html lists the text nodes', Rx(Html, 'Widget guide') and Rx(Html, 'text node'));
    FRec.Add('7g html draws a note box per text node (ids in the svg)', Rx(Html, '<svg[^>]*id="dl-tn-svg"') and Rx(Html, 'class="dl-tn-note" data-id="README\.md:6"') and Rx(Html, 'data-id="README\.md:4"'));
    FRec.Add('7h html draws a dashed edge README.md:6 -> uMdA', Rx(Html, 'class="dl-tn-edge" data-from="README\.md:6" data-to="uMdA"') and Rx(Html, 'stroke-dasharray') and Rx(Html, 'class="dl-tn-unit" data-unit="uMdA"'));
    FRec.Add('7i html has the text-node toggle, checked', Rx(Html, '<input type="checkbox" id="dl-tn-toggle" checked>'));
    FRec.Add('7j html has the legend (note, dashed link, unit)', Rx(Html, 'class="dl-tn-legend"') and Rx(Html, 'Markdown text node') and Rx(Html, 'mentions by name'));

    var DirDb: string:= TT4fDb.Guard(Fx.P('dir.sqlite'));
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', DirDb]);
    var Html0: string:= TT3.Go(Fx, ['graph', '--db', DirDb, '--format', 'html']).StdOut;
    FRec.Add('7k control: no text nodes -> no toggle, no text layer', Rx(Html0, 'drag-lint unit graph') and not Rx(Html0, 'dl-tn-toggle') and not Rx(Html0, 'dl-tn-svg'));

    var DF: TTwinRows:= TT3.Sql(Fx, DirDb, 'SELECT path FROM files');
    FRec.Add('8 control: a directory walk still admits no .md', (CountMatching(DF, 'path', '.md') = 0) and (CountMatching(DF, 'path', 'uMdA.pas') = 1), 'files=' + IntToStr(DF.Count));

    var La: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--json']).StdOut);
    var InMd: Integer:= 0;
    for var F: TTwinFind in La do
      if F.FileName.EndsWith('.md', True) then
        Inc(InMd);
    FRec.Add('9 control: lint-all anchors no finding in a .md', InMd = 0, 'findings: ' + IntToStr(Length(La)));
  finally
    Gj.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs17MarkdownTextNodesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17MarkdownTextNodesTest.T1S17MarkdownCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17MarkdownCheck', ['0 control: the project unit is indexed', '1 README.md beside the project is a file row, language markdown',
    '2 heading node (line 4)', '3 paragraph node joins its lines, owned by its heading', '4 fenced code and front matter are not text nodes',
    '5 no directive preprocessing: text after {$IFDEF NEVER} survives', '5b list items are their own nodes', '6 a .md in a subfolder is not admitted',
    '7a query --text --source md finds the node', '7b graph json has the README text nodes', '7c text_edges link `TWidget` and `uMdA` to unit uMdA',
    '7d an unknown backticked name makes no edge', '7e the unit edges are still there', '7f graph html lists the text nodes',
    '7g html draws a note box per text node (ids in the svg)', '7h html draws a dashed edge README.md:6 -> uMdA', '7i html has the text-node toggle, checked',
    '7j html has the legend (note, dashed link, unit)', '7k control: no text nodes -> no toggle, no text layer', '8 control: a directory walk still admits no .md',
    '9 control: lint-all anchors no finding in a .md']);
  TDUnitX.RegisterTestFixture(TDLT4fs17MarkdownTextNodesTest);

end.
