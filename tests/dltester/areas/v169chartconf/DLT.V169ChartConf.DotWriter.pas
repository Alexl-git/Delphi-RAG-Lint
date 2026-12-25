unit DLT.V169ChartConf.DotWriter;

/// <summary>1.69 CHART-CONF (GDK-3): the shared report DOT writer says, for every edge, whether it is EXTRACTED (a
/// resolved fact in the index) or INFERRED (name-only / heuristic) with a confidence. An extracted edge stays the plain
/// solid arrow (the graph-level edge tooltip names it); an inferred edge is dashed, lighter and labelled
/// "inferred 0.50"; one extracted site upgrades the merged edge; the legend explains both styles whenever an inferred
/// edge is drawn.</summary>
/// <remarks>White-box: links the engine unit, no store, no process. Category v169chartconf.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Edge provenance in TDotGraph and the shared mapping DotEdgeConfidence.</summary>
  [TestFixture]
  [Category('v169chartconf')]
  TDLV169ChartConfDotWriterTest = class
  public
    /// <summary>The index confidence words map to EXTRACTED 1.00 / INFERRED 0.50 / INFERRED 0.25.</summary>
    [Test] procedure ConfidenceMapping;
    /// <summary>An ambiguous edge is dashed, light, labelled and has an INFERRED tooltip.</summary>
    [Test] procedure InferredEdgeIsDashedAndLabelled;
    /// <summary>A certain edge stays a plain arrow; the graph-level edge tooltip says EXTRACTED (control).</summary>
    [Test] procedure ExtractedEdgeStaysPlain;
    /// <summary>One certain site on a pair upgrades an inferred site: the merged edge is extracted.</summary>
    [Test] procedure ExtractedSiteUpgradesInferredEdge;
    /// <summary>The xN count and the inferred label share one label.</summary>
    [Test] procedure InferredLabelKeepsCount;
    /// <summary>An inferred edge adds an "Edges:" legend; a graph without one has none (control).</summary>
    [Test] procedure LegendExplainsEdgeStyles;
    /// <summary>A call tree node's Confidence reaches its edge.</summary>
    [Test] procedure CallTreeCarriesConfidence;
    /// <summary>SetRoot makes its id a node: a root nobody added is drawn as the root, first, in an empty chart and in one with nodes; without a root none is marked.</summary>
    [Test] procedure RootIsAlwaysANode;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Report.RCallTree,
  DRagLint.Report.DotGraph;

const
  CONF_CERTAIN = 'certain';
  CONF_AMBIGUOUS = 'ambiguous';
  CONF_NAME_ONLY = 'name-only';
  INFERRED_LABEL = 'label="inferred 0.50"';
  DASHED = 'style=dashed';
  SCORE_EXTRACTED = 1.0;
  SCORE_AMBIGUOUS = 0.5;
  SCORE_NAME_ONLY = 0.25;
  EPS = 0.001;

procedure TDLV169ChartConfDotWriterTest.ConfidenceMapping;
var
  Inferred: Boolean;
begin
  Assert.AreEqual(SCORE_EXTRACTED, DotEdgeConfidence(CONF_CERTAIN, Inferred), EPS);
  Assert.IsFalse(Inferred, CONF_CERTAIN);
  Assert.AreEqual(SCORE_EXTRACTED, DotEdgeConfidence('', Inferred), EPS);
  Assert.IsFalse(Inferred, 'no confidence = a fact the caller drew (uses, implements)');
  Assert.AreEqual(SCORE_EXTRACTED, DotEdgeConfidence('resolved', Inferred), EPS);
  Assert.IsFalse(Inferred, 'indirect_edges resolved');
  Assert.AreEqual(SCORE_AMBIGUOUS, DotEdgeConfidence(CONF_AMBIGUOUS, Inferred), EPS);
  Assert.IsTrue(Inferred, CONF_AMBIGUOUS);
  Assert.AreEqual(SCORE_NAME_ONLY, DotEdgeConfidence(CONF_NAME_ONLY, Inferred), EPS);
  Assert.IsTrue(Inferred, CONF_NAME_ONLY);
  Assert.AreEqual('EXTRACTED', DotProvenanceName(False));
  Assert.AreEqual('INFERRED', DotProvenanceName(True));
end;

procedure TDLV169ChartConfDotWriterTest.InferredEdgeIsDashedAndLabelled;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddEdge('a', 'b', 'U:1', '', False, CONF_AMBIGUOUS);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('"a" -> "b" [' + INFERRED_LABEL), Dot);
    Assert.IsTrue(Dot.Contains(DASHED), Dot);
    Assert.IsTrue(Dot.Contains('tooltip="INFERRED 0.50'), Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ChartConfDotWriterTest.ExtractedEdgeStaysPlain;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddEdge('a', 'b', 'U:1', '', False, CONF_CERTAIN);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('"a" -> "b";'), Dot);
    Assert.IsFalse(Dot.Contains(DASHED), Dot);
    Assert.IsTrue(Dot.Contains('tooltip="EXTRACTED 1.00'), 'graph-level edge tooltip: ' + Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ChartConfDotWriterTest.ExtractedSiteUpgradesInferredEdge;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddEdge('a', 'b', 'U:1', '', False, CONF_AMBIGUOUS);
    G.AddEdge('a', 'b', 'U:2', '', False, CONF_CERTAIN);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('"a" -> "b" [label="x2", weight=2];'), Dot);
    Assert.IsFalse(Dot.Contains(DASHED), Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ChartConfDotWriterTest.InferredLabelKeepsCount;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddEdge('a', 'b', 'U:1', '', False, CONF_AMBIGUOUS);
    G.AddEdge('a', 'b', 'U:2', '', False, CONF_NAME_ONLY);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('"a" -> "b" [label="x2 inferred 0.50"'), 'max confidence of the sites: ' + Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ChartConfDotWriterTest.LegendExplainsEdgeStyles;
begin
  var G:= TDotGraph.Create('T');
  try
    G.AddEdge('a', 'b', '', '', False, CONF_AMBIGUOUS);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('<TD BORDER="0">Edges:</TD>'), Dot);
    Assert.IsTrue(Dot.Contains('solid = extracted'), Dot);
    Assert.IsTrue(Dot.Contains('dashed = inferred'), Dot);
  finally
    G.Free;
  end;
  G:= TDotGraph.Create('T');
  try
    G.AddEdge('a', 'b');
    Assert.IsFalse(G.Render.Contains('Edges:'), 'no inferred edge, no edge legend: ' + G.Render);
  finally
    G.Free;
  end;
end;

procedure TDLV169ChartConfDotWriterTest.CallTreeCarriesConfidence;
begin
  var Root:= Default(TRCallNode);
  Root.QName:= 'r';
  var Sure:= Default(TRCallNode);
  Sure.QName:= 'sure';
  Sure.Confidence:= CONF_CERTAIN;
  var Guess:= Default(TRCallNode);
  Guess.QName:= 'guess';
  Guess.Confidence:= CONF_AMBIGUOUS;
  Root.Callers:= [Sure, Guess];
  var G:= TDotGraph.Create('T');
  try
    G.AddCallTree(Root, True);
    var Dot:= G.Render;
    Assert.IsTrue(Dot.Contains('"r" -> "sure";'), Dot);
    Assert.IsTrue(Dot.Contains('"r" -> "guess" [' + INFERRED_LABEL), Dot);
  finally
    G.Free;
  end;
end;

procedure TDLV169ChartConfDotWriterTest.RootIsAlwaysANode;
const
  MARK = 'penwidth=3';

  function Drawn(const pNode, pRoot: string): string;
  begin
    var G:= TDotGraph.Create('T');
    try
      if pNode <> '' then G.AddNode(pNode);
      if pRoot <> '' then G.SetRoot(pRoot);
      Result:= G.Render;
    finally
      G.Free;
    end;
  end;

begin
  Assert.Contains(Drawn('', 'New'), MARK);
  var Both: string:= Drawn('Other', 'New');
  Assert.IsTrue((Both.IndexOf('"New"') > 0) and (Both.IndexOf('"New"') < Both.IndexOf(MARK)) and (Both.IndexOf(MARK) < Both.IndexOf('"Other"')), Both);
  Assert.DoesNotContain(Drawn('Other', ''), MARK);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ChartConfDotWriterTest);

end.
