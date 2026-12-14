unit DLT.V169ShowGraph.DotWriter;

/// <summary>1.69 SHOW-GRAPH: the shared report DOT writer (DRagLint.Report.DotGraph) -- edge merge with an "xN"
/// label, Class.Method + unit labels, unit colours with a legend, the highlighted root, rings and highlighted
/// edges for cycles, and DOT escaping.</summary>
/// <remarks>White-box: links the engine unit, no store, no process. Category v169showgraph.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDotGraph unit tests.</summary>
  [TestFixture]
  [Category('v169showgraph')]
  TDLV169ShowGraphDotWriterTest = class
  public
    /// <summary>Two call sites of one caller -> one edge labelled x2.</summary>
    [Test] procedure TwoSitesMergeIntoOneEdgeX2;
    /// <summary>The same site added twice (a tree re-reaching an edge) stays one edge, no label.</summary>
    [Test] procedure SameSiteTwiceCountsOnce;
    /// <summary>A pair without sites counts once and has no label.</summary>
    [Test] procedure NoSiteEdgeHasNoLabel;
    /// <summary>The label is Class.Method, then the unit on a second line; the tooltip is the full name.</summary>
    [Test] procedure LabelIsShortNameThenUnit;
    /// <summary>DotShortLabel strips the unit prefix only when it is one.</summary>
    [Test] procedure ShortLabelStripsOnlyAPrefix;
    /// <summary>Two units -> two different fills and a legend naming both.</summary>
    [Test] procedure TwoUnitsTwoColoursAndLegend;
    /// <summary>One unit -> no legend (positive control of the legend test).</summary>
    [Test] procedure OneUnitNoLegend;
    /// <summary>The root is drawn first with the thick dark-red border; other nodes are not.</summary>
    [Test] procedure RootIsHighlighted;
    /// <summary>A callers tree from RCallTree: caller -> root, sites merged.</summary>
    [Test] procedure CallTreeCallersOrientationAndMerge;
    /// <summary>A callees tree: root -> callee.</summary>
    [Test] procedure CallTreeCalleesOrientation;
    /// <summary>A ring cluster and a red, bold highlighted edge.</summary>
    [Test] procedure RingAndHighlightedEdge;
    /// <summary>Weighted edges show xN and the Graphviz weight.</summary>
    [Test] procedure WeightedEdgeShowsCount;
    /// <summary>A unit name with HTML specials is escaped inside the HTML-like legend label.</summary>
    [Test] procedure LegendEscapesHtml;
    /// <summary>Quotes and backslashes are escaped.</summary>
    [Test] procedure EscapesQuotesAndBackslashes;
    /// <summary>UnitOf resolves a node added without a unit.</summary>
    [Test] procedure UnitOfResolverIsAsked;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Report.RCallTree,
  DRagLint.Report.DotGraph;

const
  U_A = 'Acme.Core';
  U_B = 'Acme.Ui';
  Q_ROOT = 'Acme.Core.TWorker.Leaf';
  Q_RUN = 'Acme.Ui.TCaller.Run';
  Q_HELP = 'Acme.Ui.Helper';

function CountOf(const pText, pSub: string): Integer;
var
  P: Integer;
begin
  Result:= 0;
  P:= pText.IndexOf(pSub);
  while P >= 0 do
  begin
    Inc(Result);
    P:= pText.IndexOf(pSub, P + 1);
  end;
end;

function Leaf(const pQName, pSite: string): TRCallNode;
begin
  Result:= Default(TRCallNode);
  Result.QName:= pQName;
  Result.Site:= pSite;
end;

procedure TDLV169ShowGraphDotWriterTest.TwoSitesMergeIntoOneEdgeX2;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddEdge(Q_RUN, Q_ROOT, 'Acme.Ui:10');
    G.AddEdge(Q_RUN, Q_ROOT, 'Acme.Ui:12');
    var Dot:= G.Render;
    Assert.AreEqual(1, G.EdgeCount, 'edge count');
    Assert.AreEqual(1, CountOf(Dot, '"' + Q_RUN + '" -> "' + Q_ROOT + '"'), Dot);
    Assert.IsTrue(Dot.Contains('"' + Q_RUN + '" -> "' + Q_ROOT + '" [label="x2", weight=2];'), Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.SameSiteTwiceCountsOnce;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddEdge(Q_RUN, Q_ROOT, 'Acme.Ui:10');
    G.AddEdge(Q_RUN, Q_ROOT, 'Acme.Ui:10');
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('"' + Q_RUN + '" -> "' + Q_ROOT + '";'), Dot);
    Assert.IsFalse(Dot.Contains('x2'), Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.NoSiteEdgeHasNoLabel;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddEdge('a', 'b');
    G.AddEdge('a', 'b');
    Assert.IsTrue(G.Render.Contains('"a" -> "b";'), G.Render);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.LabelIsShortNameThenUnit;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddNode(Q_ROOT, U_A);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('label="TWorker.Leaf\nAcme.Core"'), Dot);
    Assert.IsTrue(Dot.Contains('tooltip="' + Q_ROOT + '"'), Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.ShortLabelStripsOnlyAPrefix;
begin
  Assert.AreEqual('TWorker.Leaf', DotShortLabel(Q_ROOT, U_A));
  Assert.AreEqual(Q_ROOT, DotShortLabel(Q_ROOT, U_B), 'not a prefix');
  Assert.AreEqual(Q_ROOT, DotShortLabel(Q_ROOT, ''), 'no unit');
  Assert.AreEqual('Acme.CoreX.Foo', DotShortLabel('Acme.CoreX.Foo', U_A), 'prefix must end at a dot');
end;

procedure TDLV169ShowGraphDotWriterTest.TwoUnitsTwoColoursAndLegend;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddNode(Q_ROOT, U_A);
    G.AddNode(Q_RUN, U_B);
    G.AddEdge(Q_RUN, Q_ROOT);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('fillcolor="#8dd3c7"'), 'first unit colour: ' + Dot);
    Assert.IsTrue(Dot.Contains('fillcolor="#ffffb3"'), 'second unit colour: ' + Dot);
    { owner 2026-12-13: the legend is one compact row at the BOTTOM -- the graph label, labelloc=b }
    Assert.IsTrue(Dot.Contains('labelloc="b"'), Dot);
    Assert.IsTrue(Dot.Contains('<TD BGCOLOR="#8dd3c7">' + U_A + '</TD>'), Dot);
    Assert.IsTrue(Dot.Contains('<TD BGCOLOR="#ffffb3">' + U_B + '</TD>'), Dot);
    Assert.IsFalse(Dot.Contains('cluster_legend'), 'no legend cluster beside the graph: ' + Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.OneUnitNoLegend;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddNode(Q_RUN, U_B);
    G.AddNode(Q_HELP, U_B);
    Assert.IsFalse(G.Render.Contains('labelloc'), G.Render);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.RootIsHighlighted;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddNode(Q_RUN, U_B);
    G.SetRoot(Q_ROOT);
    var Dot:= G.Render;
    var RootAt:= Dot.IndexOf('  "' + Q_ROOT + '" [');
    var RunAt:= Dot.IndexOf('  "' + Q_RUN + '" [');
    Assert.IsTrue((RootAt > 0) and (RootAt < RunAt), 'root drawn first: ' + Dot);
    Assert.AreEqual(1, CountOf(Dot, 'penwidth=3'), Dot);
    Assert.IsTrue(Dot.Contains('color="#8b0000", penwidth=3'), Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.CallTreeCallersOrientationAndMerge;
begin
  var Root:= Leaf(Q_ROOT, '');
  Root.Callers:= [Leaf(Q_RUN, 'Acme.Ui:10'), Leaf(Q_RUN, 'Acme.Ui:12'), Leaf(Q_HELP, 'Acme.Ui:30')];
  var G:= TDotGraph.Create('T');
  try
    G.AddCallTree(Root, False);
    var Dot:= G.Render;
    Assert.AreEqual(2, G.EdgeCount, Dot);
    Assert.IsTrue(Dot.Contains('"' + Q_RUN + '" -> "' + Q_ROOT + '" [label="x2"'), Dot);
    Assert.IsTrue(Dot.Contains('"' + Q_HELP + '" -> "' + Q_ROOT + '";'), Dot);
    Assert.IsTrue(Dot.Contains('penwidth=3'), 'tree root becomes graph root');
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.CallTreeCalleesOrientation;
begin
  var Root:= Leaf(Q_RUN, '');
  Root.Callers:= [Leaf(Q_ROOT, 'Acme.Ui:10')];
  var G:= TDotGraph.Create('T');
  try
    G.AddCallTree(Root, True);
    Assert.IsTrue(G.Render.Contains('"' + Q_RUN + '" -> "' + Q_ROOT + '";'), G.Render);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.RingAndHighlightedEdge;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddCluster('cycle 1 (2 units)', ['ua', 'ub']);
    G.AddEdge('ua', 'ub', '', 'interface', True);
    G.AddEdge('ub', 'ua', '', 'implementation');
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('subgraph cluster_ring_1 {'), Dot);
    Assert.IsTrue(Dot.Contains('label="cycle 1 (2 units)";'), Dot);
    Assert.IsTrue(Dot.Contains('"ua" -> "ub" [label="interface", color="#d62728", penwidth=2.5, style=bold];'), Dot);
    Assert.IsTrue(Dot.Contains('"ub" -> "ua" [label="implementation"];'), 'unhighlighted control: ' + Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.WeightedEdgeShowsCount;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddWeightedEdge('ua', 'ub', 7);
    G.AddWeightedEdge('ub', 'ua', 1);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('"ua" -> "ub" [label="x7", weight=7];'), Dot);
    Assert.IsTrue(Dot.Contains('"ub" -> "ua";'), Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.LegendEscapesHtml;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddNode('a', 'U<1>&');
    G.AddNode('b', U_B);
    Assert.IsTrue(G.Render.Contains('>U&lt;1&gt;&amp;</TD>'), G.Render);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.EscapesQuotesAndBackslashes;
begin
  Assert.AreEqual('"a\"b\\c"', DotQuote('a"b\c'));
  var G:= TDotGraph.Create('T');
  try
    G.AddNode('x"y', 'U\1');
    Assert.IsTrue(G.Render.Contains('label="x\"y\nU\\1"'), G.Render);
  finally
    G.Free;
  end;
end;

procedure TDLV169ShowGraphDotWriterTest.UnitOfResolverIsAsked;
begin
  var G:= TDotGraph.Create('T');
  try
    G.UnitOf:= function(const pId: string): string
      begin
        Result:= if pId = Q_ROOT then U_A else '';
      end;
    G.AddEdge(Q_HELP, Q_ROOT);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('label="TWorker.Leaf\nAcme.Core"'), Dot);
    Assert.IsTrue(Dot.Contains('label="' + Q_HELP + '"'), 'unresolved node keeps its full name: ' + Dot);
  finally
    G.Free;
  end;
end;


initialization
  TDUnitX.RegisterTestFixture(TDLV169ShowGraphDotWriterTest);

end.
