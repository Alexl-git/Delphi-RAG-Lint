unit ChartsTests.Viewer;

{ Cases for DRagLint.Charts.Viewer (G-77 S1): the node list a chart page's recentre reads -- one node per
  draglint:// link of the SVG, in document order; the recentre question per symbol family; the JSON that
  meta.json "nodes" and the page's <script id="dl-nodes"> carry. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TViewerTests = class
  public
    [Test] procedure LinkNodesFollowTheSvgLinksInOrder;
    [Test] procedure LinkNodesSkipAnchorsWithoutADraglintHref;
    [Test] procedure RecentreKeepsTheQuestionWithinAFamily;
    [Test] procedure RecentreFallsBackToTheFamilyDefault;
    [Test] procedure NodesJsonIsScriptSafe;
    [Test] procedure EdgeLabelsFollowTheInkOnTheDarkTheme;
  end;

implementation

uses
  System.SysUtils, DRagLint.Charts.Viewer;

const
  SVG_TWO_LINKS =
    '<g id="node1" class="node"><title>nw</title>' + #10 +
    '<g id="a_node1_0"><a xlink:href="draglint://open?file=x%5CUnit1.pas&amp;line=27" xlink:title="1 write site">' + #10 +
    '<text>TFoo.Load</text></a></g>' + #10 +
    '<g id="a_node1_1"><a xlink:title="a tooltip only"><text>note</text></a></g>' + #10 +
    '<a xlink:href="draglint://open?file=x%5CUnit%202.pas&amp;line=3"><text>bare</text></a>' + #10 +
    '</g>';
  LINE_LOAD = 27;
  LINE_BARE = 3;

procedure TViewerTests.LinkNodesFollowTheSvgLinksInOrder;
begin
  var N:= SvgLinkNodes(SVG_TWO_LINKS);
  Assert.AreEqual<Integer>(2, Length(N), 'one node per draglint link');
  Assert.AreEqual('a_node1_0', N[0].Id, 'the Graphviz group id of the link');
  Assert.AreEqual('x\Unit1.pas', N[0].FileName, 'file decoded');
  Assert.AreEqual(LINE_LOAD, N[0].Line);
  Assert.AreEqual('link2', N[1].Id, 'a link outside a group is named by its ordinal');
  Assert.AreEqual('x\Unit 2.pas', N[1].FileName, '%20 decoded');
  Assert.AreEqual(LINE_BARE, N[1].Line);
  Assert.AreEqual('', N[0].QName, 'unresolved until ResolveViewerNodes');
end;

procedure TViewerTests.LinkNodesSkipAnchorsWithoutADraglintHref;
begin
  Assert.AreEqual<Integer>(0, Length(SvgLinkNodes('<a xlink:title="t"><text>x</text></a><a xlink:href="https://x"></a>')));
end;

procedure TViewerTests.RecentreKeepsTheQuestionWithinAFamily;
begin
  Assert.AreEqual('who-calls', RecentreQuestion('method', 'who-calls', 'procedure'), 'routine on a routine chart');
  Assert.AreEqual('who-reads', RecentreQuestion('property', 'who-reads', 'field'), 'data on a data chart');
end;

procedure TViewerTests.RecentreFallsBackToTheFamilyDefault;
begin
  Assert.AreEqual('butterfly', RecentreQuestion('method', 'who-writes', 'field'), 'a routine row on a field chart');
  Assert.AreEqual('class-diagram', RecentreQuestion('class', 'architecture', ''), 'a type on a project chart');
  Assert.AreEqual('deps', RecentreQuestion('unit', 'architecture', ''), 'a unit on a project chart');
  Assert.AreEqual('', RecentreQuestion('param', 'butterfly', 'method'), 'no question for a kind outside the families');
end;

procedure TViewerTests.NodesJsonIsScriptSafe;
var
  N: TArray<TViewerNode>;
begin
  Assert.AreEqual('[]', ViewerNodesJson(nil, '', #10));
  SetLength(N, 2);
  N[0].Id:= 'a_1';
  N[0].QName:= 'U.TList<T>.Add';
  N[0].Kind:= 'method';
  N[0].FileName:= 'u.pas';
  N[0].Line:= LINE_LOAD;
  N[0].Question:= 'butterfly';
  N[1].Id:= 'link2';
  N[1].FileName:= 'v.pas';
  N[1].Line:= LINE_BARE;
  var J:= ViewerNodesJson(N, '', #10);
  Assert.IsFalse(J.Contains('<'), 'no raw < inside a script element');
  Assert.IsTrue(J.Contains('"target": "U.TList\u003cT>.Add"'), J);
  Assert.IsTrue(J.Contains('"recentre": {"question": "butterfly"'), J);
  Assert.IsTrue(J.Contains('"qname": "", "kind": "", "file": "v.pas", "line": 3, "recentre": null'), J);
end;

procedure TViewerTests.EdgeLabelsFollowTheInkOnTheDarkTheme;
begin
  { CHART-LABELS (1.70): Graphviz writes a default-black edge label without a fill attribute ("escapes to depth N" on the
    exception-paths chart); on the dark panel it was black on dark. A label that carries its own fill keeps it. }
  Assert.IsTrue(VIEWER_CSS.Contains('.edge text:not([fill]){fill:var(--ink)}'), 'unfilled edge labels take the ink colour');
end;
end.
