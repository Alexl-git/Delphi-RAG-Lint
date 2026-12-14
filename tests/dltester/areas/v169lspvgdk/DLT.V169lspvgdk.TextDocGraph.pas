unit DLT.V169lspvgdk.TextDocGraph;

/// <summary>1.69 GDK-1 / CHART-LINKS: `graph --format json|html` links the .ini / .json / .pdf text nodes and the
/// tables of a .sql script to units -- via 'name' (a code-like token resolving to one declaring file), 'key' (a unit
/// string literal equals the config key) and 'table' (a unit string literal names the table as a whole word).</summary>
/// <remarks>Fixture DLT.V169lspvgdk.Fixture. Every negative check has its positive control. Category v169lspvgdk.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The graph text layer over the GDK-1 fixture project.</summary>
  [TestFixture]
  [Category('v169lspvgdk')]
  TDLV169GdkTextDocGraphTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FDoc: TJSONValue;
    FHtml: string;
    function NodeKind(const pId: string): string;
    function HasEdge(const pFrom, pTo, pName, pVia: string): Boolean;
    function EdgesFrom(const pFrom: string): Integer;
    function EdgeDump: string;
  public
    /// <summary>Writes and indexes the fixture project, renders graph json and html.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the JSON and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: index exit 0 and the graph JSON parses with text_nodes / text_edges arrays.</summary>
    [Test] procedure I1_GraphJson;
    /// <summary>settings.ini:3 (GdkDbPath=...) -> uGdkCfg via key: the unit reads that key as a literal.</summary>
    [Test] procedure G1_IniKeyLinksReader;
    /// <summary>app.json:3 (class=TGdkWidget) -> uGdkWidget via name.</summary>
    [Test] procedure G2_JsonNameLinksDeclarer;
    /// <summary>manual.pdf:1 (The TGdkWidget manual ...) -> uGdkWidget via name, no backticks needed.</summary>
    [Test] procedure G3_PdfNameLinksDeclarer;
    /// <summary>orders.sql:1 is a sql-table node -> uGdkCfg via table GDK_ORDERS.</summary>
    [Test] procedure G4_SqlTableLinksUser;
    /// <summary>[Database] and Timeout link nowhere: no literal, no code-like name (their nodes exist: control).</summary>
    [Test] procedure X1_PlainWordsDoNotLink;
    /// <summary>CodeNames keeps camel case, underscores and dotted chains and drops plain words.</summary>
    [Test] procedure X2_CodeNames;
    /// <summary>The html layer draws the ini edge and the legend names the new node and link kinds.</summary>
    [Test] procedure G5_HtmlLayer;
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.V169lspvgdk.Fixture,
  DRagLint.Query.TextNodes;

const
  VIA_NAME = 'name';
  VIA_KEY = 'key';
  VIA_TABLE = 'table';
  DUMP_MAX = 2000;

procedure TDLV169GdkTextDocGraphTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169lspvgdk-graph');
  TGdkFixture.Write(FFx);
  FRc:= TTwinKit.Eng(FFx, ['index', '--project', FFx.P(GDK_PROJECT), '--db', FFx.Db, '--library-db', 'none']).ExitCode;
  FDoc:= TJSONObject.ParseJSONValue(TTwinKit.Eng(FFx, ['graph', '--db', FFx.Db, '--format', 'json']).StdOut);
  FHtml:= TTwinKit.Eng(FFx, ['graph', '--db', FFx.Db, '--format', 'html']).StdOut;
end;

procedure TDLV169GdkTextDocGraphTest.TearDownFixture;
begin
  FreeAndNil(FDoc);
  FreeAndNil(FFx);
end;

function Arr(pDoc: TJSONValue; const pName: string): TJSONArray;
begin
  Result:= nil;
  if pDoc is TJSONObject then
  begin
    var V:= TJSONObject(pDoc).GetValue(pName);
    if V is TJSONArray then Result:= TJSONArray(V);
  end;
end;

function Str(pItem: TJSONValue; const pName: string): string;
begin
  Result:= '';
  if pItem is TJSONObject then TJSONObject(pItem).TryGetValue<string>(pName, Result);
end;

function TDLV169GdkTextDocGraphTest.NodeKind(const pId: string): string;
begin
  Result:= '';
  var A:= Arr(FDoc, 'text_nodes');
  if A <> nil then
    for var N in A do
      if Str(N, 'id') = pId then Exit(Str(N, 'kind'));
end;

function TDLV169GdkTextDocGraphTest.HasEdge(const pFrom, pTo, pName, pVia: string): Boolean;
begin
  Result:= False;
  var A:= Arr(FDoc, 'text_edges');
  if A <> nil then
    for var E in A do
      if (Str(E, 'from') = pFrom) and (Str(E, 'to') = pTo) and SameText(Str(E, 'name'), pName) and (Str(E, 'via') = pVia) then
        Exit(True);
end;

function TDLV169GdkTextDocGraphTest.EdgesFrom(const pFrom: string): Integer;
begin
  Result:= 0;
  var A:= Arr(FDoc, 'text_edges');
  if A <> nil then
    for var E in A do
      if Str(E, 'from') = pFrom then Inc(Result);
end;

function TDLV169GdkTextDocGraphTest.EdgeDump: string;
begin
  var A:= Arr(FDoc, 'text_edges');
  Result:= if A = nil then '<no text_edges>' else Copy(A.ToJSON, 1, DUMP_MAX);
end;

procedure TDLV169GdkTextDocGraphTest.I1_GraphJson;
begin
  Assert.AreEqual(0, FRc, 'index exit code');
  Assert.IsNotNull(Arr(FDoc, 'text_nodes'), 'text_nodes array');
  Assert.IsNotNull(Arr(FDoc, 'text_edges'), 'text_edges array');
end;

procedure TDLV169GdkTextDocGraphTest.G1_IniKeyLinksReader;
begin
  Assert.AreEqual('ini-entry', NodeKind('settings.ini:3'), 'node settings.ini:3');
  Assert.IsTrue(HasEdge('settings.ini:3', 'uGdkCfg', GDK_INI_KEY, VIA_KEY), 'ini key -> uGdkCfg via key: ' + EdgeDump);
end;

procedure TDLV169GdkTextDocGraphTest.G2_JsonNameLinksDeclarer;
begin
  Assert.AreEqual('json-value', NodeKind('app.json:3'), 'node app.json:3');
  Assert.IsTrue(HasEdge('app.json:3', 'uGdkWidget', 'TGdkWidget', VIA_NAME), 'json -> uGdkWidget via name: ' + EdgeDump);
end;

procedure TDLV169GdkTextDocGraphTest.G3_PdfNameLinksDeclarer;
begin
  Assert.AreEqual('pdf-text', NodeKind('manual.pdf:1'), 'node manual.pdf:1');
  Assert.IsTrue(HasEdge('manual.pdf:1', 'uGdkWidget', 'TGdkWidget', VIA_NAME), 'pdf -> uGdkWidget via name: ' + EdgeDump);
end;

procedure TDLV169GdkTextDocGraphTest.G4_SqlTableLinksUser;
begin
  Assert.AreEqual('sql-table', NodeKind('orders.sql:1'), 'node orders.sql:1');
  Assert.IsTrue(HasEdge('orders.sql:1', 'uGdkCfg', 'GDK_ORDERS', VIA_TABLE), 'sql table -> uGdkCfg via table: ' + EdgeDump);
end;

procedure TDLV169GdkTextDocGraphTest.X1_PlainWordsDoNotLink;
begin
  Assert.AreEqual('ini-section', NodeKind('settings.ini:2'), 'control: node settings.ini:2 exists');
  Assert.AreEqual('ini-entry', NodeKind('settings.ini:4'), 'control: node settings.ini:4 exists');
  Assert.AreEqual(0, EdgesFrom('settings.ini:2'), '[Database] links nowhere: ' + EdgeDump);
  Assert.AreEqual(0, EdgesFrom('settings.ini:4'), 'Timeout links nowhere: ' + EdgeDump);
  Assert.IsTrue(EdgesFrom('settings.ini:3') > 0, 'control: the key line links');
end;

procedure TDLV169GdkTextDocGraphTest.X2_CodeNames;
begin
  var N:= CodeNames('The TGdkWidget manual for uGdkCfg, Order_Id and System.SysUtils; see Database or Run.');
  Assert.AreEqual('TGdkWidget|uGdkCfg|Order_Id|System.SysUtils', string.Join('|', N), 'code-like tokens only');
end;

procedure TDLV169GdkTextDocGraphTest.G5_HtmlLayer;
begin
  Assert.IsTrue(FHtml.Contains('class="dl-tn-edge" data-from="settings.ini:3" data-to="uGdkCfg"'), 'ini edge drawn');
  Assert.IsTrue(FHtml.Contains('Markdown text node') and FHtml.Contains('mentions by name'), 'legend keeps its marks');
  Assert.IsTrue(FHtml.Contains('reads the key') and FHtml.Contains('names the table'), 'legend names key and table links');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169GdkTextDocGraphTest);

end.
