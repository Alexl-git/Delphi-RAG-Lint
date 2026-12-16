unit DLT.V169ChartReport.Analysis;

/// <summary>1.69 CHART-REPORT: the pure analysis of `drag-lint report` (DRagLint.Report.Health) on an in-memory graph --
/// the god threshold (mean + 3 sd, floor 10), roles, distinct edges, god units, the two surprise reasons and their
/// guards (small folder, nested folder), and the text / JSON / DOT renderings.</summary>
/// <remarks>The graph (BuildInput):
/// <para>core: Ping (called by u1.C1..u12.C12), Mid (called by C1..C6, calls C7..C12), Orch (calls C1..C12) -- three
/// routines of degree 12: widely-used, hub, orchestrator. Each Ci in its own unit u&lt;i&gt; (cluster ui), so unit
/// core has 12 calling and 12 called units: a god unit.</para>
/// <para>base: B1..B10, Ci -> Bi (10 edges ui -> base) and ONE edge B1 -> u12.C12: against the flow. app / lowlib:
/// A1..A30 -> L1..L30 and three back calls L1..L3 -> A2..A4: against the flow too (no cap on the minor count).</para>
/// <para>left / right: five routines each in pairs, ONE edge left.L1 -> right.R1: a rare link. left\sub (five
/// routines) -> left.L2 is nested, tiny (two routines) -> right.R2 is too small: neither is reported.</para>
/// <para>misc: 30 isolated caller/callee pairs (degree 1) that keep the threshold at its floor. Plus a self-call and a
/// duplicate edge that must not count.</para></remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Pure analysis tests.</summary>
  [TestFixture]
  [Category('v169chartreport')]
  TDLV169ChartReportAnalysisTest = class
  public
    /// <summary>Degrees all 2: sd 0, the floor 10 wins; zeros are not connected.</summary>
    [Test] procedure ThresholdFloor;
    /// <summary>99 x 1 and one 100: mean 1.99, sd 9.85, ceil(mean + 3 sd) = 32, one god.</summary>
    [Test] procedure ThresholdSigma;
    /// <summary>Roles: both sides &gt;= 3 = hub; small fan-out = widely-used; small fan-in = orchestrator.</summary>
    [Test] procedure Roles;
    /// <summary>God nodes: Mid, Orch, Ping (degree 12 each, by name), roles hub / orchestrator / widely-used; the
    /// self-call and the duplicate edge do not raise Ping above 12.</summary>
    [Test] procedure GodNodesRankedDistinct;
    /// <summary>God units: core alone, 12 calling + 12 called units, role hub.</summary>
    [Test] procedure GodUnits;
    /// <summary>Surprises: against-flow low.L1..L3 -> app (pair 3, reverse 30) and B1 -> u12.C12 (pair 1, reverse 10),
    /// then rare-link L1 -> R1; the nested and the too-small pair are not reported.</summary>
    [Test] procedure SurprisesReasonsAndGuards;
    /// <summary>Text: the sections, a cut section's "omitted by cap" line, the excluded counts.</summary>
    [Test] procedure TextSectionsAndCap;
    /// <summary>JSON report/1: the god node rows, the surprise reason, the excluded block.</summary>
    [Test] procedure JsonShape;
    /// <summary>DOT through the shared writer: one node per folder, the surprising pair red with its text.</summary>
    [Test] procedure DotFolderMap;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DRagLint.Report.Health;

type
  /// <summary>Builds a THealthInput by name.</summary>
  TGraphBuilder = class
  strict private
    FNodes: TList<THealthNode>;
    FEdges: TList<THealthEdge>;
    FIds: TDictionary<string, Int64>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Node(const pQName, pUnit, pCluster: string);
    procedure Edge(const pFrom, pTo: string);
    function Input: THealthInput;
  end;

constructor TGraphBuilder.Create;
begin
  inherited Create;
  FNodes:= TList<THealthNode>.Create;
  FEdges:= TList<THealthEdge>.Create;
  FIds:= TDictionary<string, Int64>.Create;
end;

destructor TGraphBuilder.Destroy;
begin
  FIds.Free;
  FEdges.Free;
  FNodes.Free;
  inherited Destroy;
end;

procedure TGraphBuilder.Node(const pQName, pUnit, pCluster: string);
var
  N: THealthNode;
begin
  N:= Default(THealthNode);
  N.Id:= FNodes.Count + 1;
  N.QName:= pQName;
  N.UnitName:= pUnit;
  N.Cluster:= pCluster;
  N.Path:= 'C:\fx\' + pCluster + '\' + pUnit + '.pas';  // dl:ok hardcoded-absolute-path@edc1 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened
  N.Line:= FNodes.Count + 1;
  FIds.Add(pQName, N.Id);
  FNodes.Add(N);
end;

procedure TGraphBuilder.Edge(const pFrom, pTo: string);
var
  E: THealthEdge;
begin
  E.FromId:= FIds[pFrom];  // dl:ok dictionary-get-without-check@ba05 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a missing node is a mistake in the test graph and must fail the test
  E.ToId:= FIds[pTo];
  E.Line:= FEdges.Count + 100;  // dl:ok magic-literal@cd12 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  FEdges.Add(E);
end;

function TGraphBuilder.Input: THealthInput;
begin
  Result:= Default(THealthInput);
  Result.Nodes:= FNodes.ToArray;
  Result.Edges:= FEdges.ToArray;
  Result.OwnFiles:= 7;
  Result.ScopeRule:= 'test graph';
  Result.Root:= 'C:\fx\';  // dl:ok hardcoded-absolute-path@6e5b -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened
  Result.Excluded.LibraryFiles:= 3;
  Result.Excluded.LibraryRoutines:= 40;
  Result.Excluded.CallsIntoLibrary:= 12;
  Result.Excluded.ExternalCalls:= 5;
end;

function C(pI: Integer): string;
begin
  Result:= Format('u%d.C%d', [pI, pI]);
end;

function BuildInput: THealthInput;
var
  G: TGraphBuilder;
  I: Integer;
begin
  G:= TGraphBuilder.Create;
  try
    G.Node('core.Ping', 'core', 'core');
    G.Node('core.Mid', 'core', 'core');
    G.Node('core.Orch', 'core', 'core');
    for I:= 1 to 12 do G.Node(C(I), 'u' + IntToStr(I), 'ui');  // dl:ok magic-literal@1d7d -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    for I:= 1 to 10 do G.Node('base.B' + IntToStr(I), 'base', 'base');  // dl:ok magic-literal@288b -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    for I:= 1 to 5 do G.Node('left.L' + IntToStr(I), 'left', 'left');  // dl:ok magic-literal@c88b -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    for I:= 1 to 5 do G.Node('right.R' + IntToStr(I), 'right', 'right');  // dl:ok magic-literal@1fd4 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    for I:= 1 to 5 do G.Node('sub.S' + IntToStr(I), 'sub', 'left\sub');  // dl:ok magic-literal@b333 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    for I:= 1 to 30 do G.Node('app.A' + IntToStr(I), 'app', 'app');  // dl:ok magic-literal@414f -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    for I:= 1 to 30 do G.Node('low.L' + IntToStr(I), 'low', 'lowlib');  // dl:ok magic-literal@2db9 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    G.Node('tiny.T1', 'tiny', 'tiny');
    G.Node('tiny.T2', 'tiny', 'tiny');
    for I:= 1 to 30 do  // dl:ok magic-literal@a066 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    begin
      G.Node('misc.A' + IntToStr(I), 'misc', 'misc');
      G.Node('misc.Z' + IntToStr(I), 'misc', 'misc');
      G.Edge('misc.A' + IntToStr(I), 'misc.Z' + IntToStr(I));
    end;
    for I:= 1 to 12 do  // dl:ok magic-literal@da01 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    begin
      G.Edge(C(I), 'core.Ping');
      G.Edge('core.Orch', C(I));
      if I <= 6 then G.Edge(C(I), 'core.Mid') else G.Edge('core.Mid', C(I));  // dl:ok magic-literal@0d75 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    end;
    G.Edge('core.Ping', 'core.Ping');   { self-call: not an edge }
    G.Edge(C(1), 'core.Ping');          { duplicate: counted once }
    for I:= 1 to 10 do G.Edge(C(I), 'base.B' + IntToStr(I));  // dl:ok magic-literal@09a2 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    G.Edge('base.B1', C(12));           { against the flow ui -> base }  // dl:ok magic-literal@1f46 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    for I:= 1 to 30 do G.Edge('app.A' + IntToStr(I), 'low.L' + IntToStr(I));  // dl:ok magic-literal@261f -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    for I:= 1 to 3 do G.Edge('low.L' + IntToStr(I), 'app.A' + IntToStr(I + 1)); { 3 against 30: no cap on n }  // dl:ok magic-literal@323d -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    G.Edge('left.L2', 'left.L3');
    G.Edge('left.L4', 'left.L5');
    G.Edge('right.R2', 'right.R3');
    G.Edge('right.R4', 'right.R5');
    G.Edge('sub.S1', 'sub.S2');
    G.Edge('sub.S3', 'sub.S4');
    G.Edge('sub.S5', 'sub.S1');
    G.Edge('left.L1', 'right.R1');      { rare link }
    G.Edge('sub.S1', 'left.L2');        { nested: not reported }
    G.Edge('tiny.T1', 'tiny.T2');
    G.Edge('tiny.T1', 'right.R2');      { tiny folder: not reported }
    Result:= G.Input;
  finally
    G.Free;
  end;
end;

procedure TDLV169ChartReportAnalysisTest.ThresholdFloor;
begin
  var T:= HealthThreshold([0, 2, 2, 2]);
  Assert.AreEqual(3, T.Connected);  // dl:ok magic-literal@6472 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(Double(2), T.Mean, 1E-9);  // dl:ok magic-literal@69a3 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(Double(0), T.Sd, 1E-9);  // dl:ok magic-literal@7bd2 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(HEALTH_MIN_DEGREE, T.Value);
  Assert.AreEqual(0, T.Gods);
end;

procedure TDLV169ChartReportAnalysisTest.ThresholdSigma;
var
  D: TArray<Integer>;
  I: Integer;
begin
  SetLength(D, 100);  // dl:ok magic-literal@c315 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  for I:= 0 to 98 do D[I]:= 1;  // dl:ok large-magic-number@bfda, magic-literal@bfda -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  D[99]:= 100;  // dl:ok magic-literal@fc87 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  var T:= HealthThreshold(D);
  Assert.AreEqual(Double(1.99), T.Mean, 1E-9);  // dl:ok magic-literal@d240 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(Double(9.85037), T.Sd, 1E-4);  // dl:ok magic-literal@e2df -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(32, T.Value);  // dl:ok magic-literal@a2b6 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(1, T.Gods);
end;

procedure TDLV169ChartReportAnalysisTest.Roles;
begin
  Assert.AreEqual(ROLE_HUB, HealthRole(6, 6));  // dl:ok magic-literal@3974 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(ROLE_HUB, HealthRole(3, 3));  // dl:ok magic-literal@ba07 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(ROLE_WIDELY_USED, HealthRole(12, 0));  // dl:ok magic-literal@6ac3 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(ROLE_WIDELY_USED, HealthRole(3, 2));  // dl:ok magic-literal@2d47 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(ROLE_ORCHESTRATOR, HealthRole(0, 12));  // dl:ok magic-literal@169d -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual(ROLE_ORCHESTRATOR, HealthRole(2, 3));  // dl:ok magic-literal@416c -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
end;

procedure TDLV169ChartReportAnalysisTest.GodNodesRankedDistinct;
begin
  var R:= AnalyzeHealth(BuildInput);
  try
    Assert.AreEqual(HEALTH_MIN_DEGREE, R.NodeThreshold.Value, 'floor threshold');
    Assert.AreEqual(3, Integer(R.GodNodes.Count), 'gods');
    Assert.AreEqual('core.Mid', R.GodNodes[0].Name);
    Assert.AreEqual(ROLE_HUB, R.GodNodes[0].Role);
    Assert.AreEqual(6, R.GodNodes[0].FanIn);  // dl:ok magic-literal@5809 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    Assert.AreEqual(6, R.GodNodes[0].FanOut);  // dl:ok magic-literal@84e3 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    Assert.AreEqual('core.Orch', R.GodNodes[1].Name);
    Assert.AreEqual(ROLE_ORCHESTRATOR, R.GodNodes[1].Role);
    Assert.AreEqual('core.Ping', R.GodNodes[2].Name);
    Assert.AreEqual(ROLE_WIDELY_USED, R.GodNodes[2].Role);
    Assert.AreEqual(12, R.GodNodes[2].FanIn, 'duplicate edge counted once, self-call ignored');
    Assert.AreEqual(0, R.GodNodes[2].FanOut, 'self-call is not a callee');
    Assert.AreEqual('C:\fx\core\core.pas', R.GodNodes[2].Path);  // dl:ok hardcoded-absolute-path@cdc5 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened
  finally
    R.Free;
  end;
end;

procedure TDLV169ChartReportAnalysisTest.GodUnits;
begin
  var R:= AnalyzeHealth(BuildInput);
  try
    Assert.AreEqual(1, Integer(R.GodUnits.Count), 'god units');
    Assert.AreEqual('core', R.GodUnits[0].Name);
    Assert.AreEqual(12, R.GodUnits[0].FanIn);  // dl:ok magic-literal@1abd -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    Assert.AreEqual(12, R.GodUnits[0].FanOut);  // dl:ok magic-literal@ef1e -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    Assert.AreEqual(ROLE_HUB, R.GodUnits[0].Role);
  finally
    R.Free;
  end;
end;

procedure TDLV169ChartReportAnalysisTest.SurprisesReasonsAndGuards;
begin
  var R:= AnalyzeHealth(BuildInput);
  try
    Assert.AreEqual(5, Integer(R.Surprises.Count), 'surprises');
    var S:= R.Surprises[0];
    Assert.AreEqual(REASON_AGAINST_FLOW, S.Reason, 'three back calls against thirty');
    Assert.AreEqual('lowlib', S.FromCluster);
    Assert.AreEqual('low.L1', S.Caller);
    Assert.AreEqual('app.A2', S.Callee);
    Assert.AreEqual(3, S.PairCalls);  // dl:ok magic-literal@10e9 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    Assert.AreEqual(30, S.ReverseCalls);  // dl:ok magic-literal@02d7 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    Assert.AreEqual('low.L3', R.Surprises[2].Caller);
    S:= R.Surprises[3];
    Assert.AreEqual(REASON_AGAINST_FLOW, S.Reason);
    Assert.AreEqual('base', S.FromCluster);
    Assert.AreEqual('ui', S.ToCluster);
    Assert.AreEqual('base.B1', S.Caller);
    Assert.AreEqual(C(12), S.Callee);  // dl:ok magic-literal@1e97 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    Assert.AreEqual(1, S.PairCalls);
    Assert.AreEqual(10, S.ReverseCalls);  // dl:ok magic-literal@bf83 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    S:= R.Surprises[4];
    Assert.AreEqual(REASON_RARE_LINK, S.Reason);
    Assert.AreEqual('left.L1', S.Caller);
    Assert.AreEqual('right.R1', S.Callee);
    Assert.AreEqual(0, S.ReverseCalls);
    Assert.AreEqual(5, R.ClusterSizes['left']);  // dl:ok magic-literal@4985 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  finally
    R.Free;
  end;
end;

procedure TDLV169ChartReportAnalysisTest.TextSectionsAndCap;
begin
  var R:= AnalyzeHealth(BuildInput);
  try
    var T:= HealthToText(R, 1);
    Assert.IsTrue(T.Contains('god nodes'), T);
    Assert.IsTrue(T.Contains('god units'), T);
    Assert.IsTrue(T.Contains('surprising connections'), T);
    Assert.IsTrue(T.Contains('core.Mid'), T);
    Assert.IsFalse(T.Contains('core.Orch'), 'cut by --limit 1: ' + T);
    Assert.IsTrue(T.Contains('-- 2 omitted by cap 1; rerun with --limit 3'), T);
    Assert.IsTrue(T.Contains('3 library files'), T);
    Assert.IsTrue(T.Contains('12 calls into them'), T);
    Assert.IsTrue(T.Contains(REASON_AGAINST_FLOW), T);
    Assert.IsTrue(T.Contains(sLineBreak), 'CRLF lines');
  finally
    R.Free;
  end;
end;

procedure TDLV169ChartReportAnalysisTest.JsonShape;
begin
  var R:= AnalyzeHealth(BuildInput);
  try
    var V:= TJSONObject.ParseJSONValue(HealthToJson(R, 10));  // dl:ok magic-literal@07a9 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    try
      Assert.IsNotNull(V, 'parses');
      var O:= V as TJSONObject;
      Assert.AreEqual('report/1', O.GetValue<string>('schema'));
      Assert.AreEqual(3, O.GetValue<Integer>('excluded.library_files'));  // dl:ok magic-literal@e16e -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
      Assert.AreEqual(12, O.GetValue<Integer>('excluded.calls_into_library'));  // dl:ok magic-literal@3c7c -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
      Assert.AreEqual(10, O.GetValue<Integer>('god_nodes.threshold'));  // dl:ok magic-literal@cdc6 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
      Assert.AreEqual(3, O.GetValue<Integer>('god_nodes.total'));  // dl:ok magic-literal@8d8a -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
      Assert.AreEqual('core.Mid', O.GetValue<string>('god_nodes.rows[0].name'));
      Assert.AreEqual(12, O.GetValue<Integer>('god_nodes.rows[0].degree'));  // dl:ok magic-literal@1320 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
      Assert.AreEqual('core', O.GetValue<string>('god_units.rows[0].name'));
      Assert.AreEqual(REASON_AGAINST_FLOW, O.GetValue<string>('surprising.rows[0].reason'));
      Assert.AreEqual(30, O.GetValue<Integer>('surprising.rows[0].reverse_calls'));  // dl:ok magic-literal@306b -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    finally
      V.Free;
    end;
  finally
    R.Free;
  end;
end;

procedure TDLV169ChartReportAnalysisTest.DotFolderMap;
begin
  var R:= AnalyzeHealth(BuildInput);
  try
    var D:= HealthToDot(R);
    Assert.IsTrue(D.Contains('shared report DOT writer'), D);
    Assert.IsTrue(D.Contains('"core" [label='), D);
    Assert.IsTrue(D.Contains('"base" -> "ui" [label="surprising", color="#d62728"'), D);
    Assert.IsTrue(D.Contains('"ui" -> "base" [label="x10", weight=10];'), 'plain weighted pair: ' + D);
  finally
    R.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ChartReportAnalysisTest);

end.
