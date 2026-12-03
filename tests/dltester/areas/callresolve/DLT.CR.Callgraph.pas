unit DLT.CR.Callgraph;

/// <summary>`callgraph --qname X --direction callees|callers --depth N` prints an N-deep resolved call
/// tree over call_edges, honours the depth cap, emits a nested JSON tree, and TERMINATES on a cycle.</summary>
/// <remarks>Twin of tests\callresolve\run_callgraph.ps1 (15 checks -> 15 tests, same expectations).
/// The runner killed the cycle run after 15 s; in-process a hang cannot be killed, so the cycle run is
/// timed (ElapsedMs below the cap) and a true hang would stall the exe until the battery's per-driver
/// timeout. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_callgraph.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrCallgraphTest = class
  strict private
    FWork: string;
    FCycWork: string;
    FRc: Integer;
    FTxt2: string;
    FTxt3: string;
    FTxtC: string;
    FJson: string;
    FCycOut: string;
    FCycMs: Int64;
  public
    /// <summary>Indexes the chain and cycle fixtures and runs every callgraph call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops both scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>callgraph exit 0.</summary>
    [Test] procedure ExitsZero;
    /// <summary>tree root TChain.StepA present.</summary>
    [Test] procedure RootPresent;
    /// <summary>depth-1 callee TChainB.StepB present.</summary>
    [Test] procedure Depth1Present;
    /// <summary>depth-2 callee TChainC.StepC present.</summary>
    [Test] procedure Depth2Present;
    /// <summary>depth-3 callee TChainD.StepD ABSENT (depth cap).</summary>
    [Test] procedure Depth3AbsentUnderCap;
    /// <summary>depth-3 tree reaches TChainD.StepD.</summary>
    [Test] procedure Depth3ReachesStepD;
    /// <summary>callers direction: StepC calls into StepD.</summary>
    [Test] procedure CallersDirection;
    /// <summary>json root qname = TChain.StepA.</summary>
    [Test] procedure JsonRootQname;
    /// <summary>json root has 1 child.</summary>
    [Test] procedure JsonRootHasOneChild;
    /// <summary>json child = TChainB.StepB.</summary>
    [Test] procedure JsonChildQname;
    /// <summary>CYCLE terminates within 15 s (no infinite loop).</summary>
    [Test] procedure CycleTerminates;
    /// <summary>CYCLE output is bounded (below 200 lines).</summary>
    [Test] procedure CycleOutputBounded;
    /// <summary>CYCLE tree mentions PingP.</summary>
    [Test] procedure CycleMentionsPing;
    /// <summary>CYCLE tree mentions PongQ.</summary>
    [Test] procedure CycleMentionsPong;
    /// <summary>CYCLE marks the back-edge as a cycle.</summary>
    [Test] procedure CycleMarksBackEdge;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

const
  CYCLE_CAP_MS = 15000;  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: the runner's 15 s hard cap
  CYCLE_MAX_LINES = 200; // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: the runner's bounded-output cap

procedure TDLCrCallgraphTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('callgraph', ['callchain.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'cg.sqlite');
  TCR.Index(Src, Db, FWork);
  var CycSrc: string;
  FCycWork:= TCR.Stage('callgraph-cycle', ['callcycle.pas'], CycSrc);
  var CycDb: string:= TPath.Combine(FCycWork, 'cyc.sqlite');
  TCR.Index(CycSrc, CycDb, FCycWork);
  var R: TDLRunResult:= TDLEngine.Run(['callgraph', '--qname', 'StepA', '--direction', 'callees', '--depth', '2', '--db', Db], FWork);
  FRc:= R.ExitCode;
  FTxt2:= R.StdOut;
  FTxt3:= TDLEngine.Run(['callgraph', '--qname', 'StepA', '--direction', 'callees', '--depth', '3', '--db', Db], FWork).StdOut;
  FTxtC:= TDLEngine.Run(['callgraph', '--qname', 'StepD', '--direction', 'callers', '--depth', '3', '--db', Db], FWork).StdOut;
  FJson:= TDLEngine.Run(['callgraph', '--qname', 'StepA', '--direction', 'callees', '--depth', '2', '--json', '--db', Db], FWork).StdOut;
  var C: TDLRunResult:= TDLEngine.Run(['callgraph', '--qname', 'PingP', '--direction', 'callees', '--depth', '10', '--db', CycDb], FCycWork);
  FCycOut:= C.StdOut;
  FCycMs:= C.ElapsedMs;
end;

procedure TDLCrCallgraphTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FCycWork);
end;

procedure TDLCrCallgraphTest.ExitsZero;
begin
  Assert.IsTrue(FRc = 0, 'exit code ' + FRc.ToString);
end;

procedure TDLCrCallgraphTest.RootPresent;
begin
  Assert.IsTrue(FTxt2.Contains('callchain.TChain.StepA'), FTxt2);
end;

procedure TDLCrCallgraphTest.Depth1Present;
begin
  Assert.IsTrue(FTxt2.Contains('callchain.TChainB.StepB'), FTxt2);
end;

procedure TDLCrCallgraphTest.Depth2Present;
begin
  Assert.IsTrue(FTxt2.Contains('callchain.TChainC.StepC'), FTxt2);
end;

procedure TDLCrCallgraphTest.Depth3AbsentUnderCap;
begin
  Assert.IsFalse(FTxt2.Contains('callchain.TChainD.StepD'), FTxt2);
end;

procedure TDLCrCallgraphTest.Depth3ReachesStepD;
begin
  Assert.IsTrue(FTxt3.Contains('callchain.TChainD.StepD'), FTxt3);
end;

procedure TDLCrCallgraphTest.CallersDirection;
begin
  Assert.IsTrue(FTxtC.Contains('callchain.TChainC.StepC'), FTxtC);
end;

procedure TDLCrCallgraphTest.JsonRootQname;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.IsTrue(V is TJSONObject, 'not a JSON object: ' + FJson);
    Assert.AreEqual('callchain.TChain.StepA', (V as TJSONObject).GetValue<string>('qname'));
  finally
    V.Free;
  end;
end;

procedure TDLCrCallgraphTest.JsonRootHasOneChild;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.IsTrue(V is TJSONObject, 'not a JSON object: ' + FJson);
    Assert.IsTrue((V as TJSONObject).GetValue<TJSONArray>('children').Count = 1, 'children <> 1');
  finally
    V.Free;
  end;
end;

procedure TDLCrCallgraphTest.JsonChildQname;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.IsTrue(V is TJSONObject, 'not a JSON object: ' + FJson);
    var Kids: TJSONArray:= (V as TJSONObject).GetValue<TJSONArray>('children');
    Assert.IsTrue(Kids.Count > 0, 'no children');
    Assert.AreEqual('callchain.TChainB.StepB', (Kids.Items[0] as TJSONObject).GetValue<string>('qname'));
  finally
    V.Free;
  end;
end;

procedure TDLCrCallgraphTest.CycleTerminates;
begin
  Assert.IsTrue(FCycMs < CYCLE_CAP_MS, 'cycle run took ' + FCycMs.ToString + ' ms');
end;

procedure TDLCrCallgraphTest.CycleOutputBounded;
begin
  Assert.IsTrue(Length(FCycOut.Split([#10])) < CYCLE_MAX_LINES, 'lines=' + Length(FCycOut.Split([#10])).ToString);
end;

procedure TDLCrCallgraphTest.CycleMentionsPing;
begin
  Assert.IsTrue(FCycOut.Contains('callcycle.TCyc.PingP'), FCycOut);
end;

procedure TDLCrCallgraphTest.CycleMentionsPong;
begin
  Assert.IsTrue(FCycOut.Contains('callcycle.TCyc.PongQ'), FCycOut);
end;

procedure TDLCrCallgraphTest.CycleMarksBackEdge;
begin
  Assert.IsTrue(FCycOut.Contains('(cycle)') or FCycOut.Contains('(seen)'), FCycOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrCallgraphTest);

end.
