unit DLT.CR.ChainedReceiverBind;

/// <summary>A member reached through a CHAINED receiver binds: the leaf K of `R.Inner.K := 1`
/// (value chain through a record field, a property, a call); an untypable segment leaves it unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_chained_receiver_bind.ps1 (11 checks -> 11 tests, same
/// expectations; three classes declare a K so a name join cannot pass C1-C3 by accident). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_chained_receiver_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrChainedReceiverBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FSrc: string;
    FIndexExit: Integer;
    function LineOf(const pNeedle: string): Integer;
    function BoundTo(pLine: Integer; const pName, pRcv: string): string;
  public
    /// <summary>Stages and indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>fixture statements located.</summary>
    [Test] procedure FixtureStatementsLocated;
    /// <summary>positive control: L.K -> TLeaf.K.</summary>
    [Test] procedure PositiveControlSingleSegment;
    /// <summary>C1 R.Inner.K -> TInner.K.</summary>
    [Test] procedure C1RecordFieldChain;
    /// <summary>C2 O.Inner.K (property segment) -> TInner.K.</summary>
    [Test] procedure C2PropertySegment;
    /// <summary>C3a O.Inner.Leaf -> TInner.Leaf.</summary>
    [Test] procedure C3aLeafSegment;
    /// <summary>C3b O.Inner.Leaf.K -> TLeaf.K.</summary>
    [Test] procedure C3bThreeSegments;
    /// <summary>C4 O.Inner.Ping forms a call edge to TInner.Ping.</summary>
    [Test] procedure C4CallEdge;
    /// <summary>NEG1 O.Missing.K stays unbound.</summary>
    [Test] procedure Neg1UntypableMiddleUnbound;
    /// <summary>NEG2a XUndeclared.Inner stays unbound.</summary>
    [Test] procedure Neg2aUntypableHeadInnerUnbound;
    /// <summary>NEG2b XUndeclared.Inner.K stays unbound.</summary>
    [Test] procedure Neg2bUntypableHeadLeafUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G1,
  DLT.Json,
  DLT.WorkDir;

function TDLCrChainedReceiverBindTest.LineOf(const pNeedle: string): Integer;
begin
  Result:= TG1.LineOfTrimmed(TPath.Combine(FSrc, 'uChainRcv.pas'), pNeedle);
end;

function TDLCrChainedReceiverBindTest.BoundTo(pLine: Integer; const pName, pRcv: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT s.qualified_name AS q FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''member-access'' AND r.start_line = ' + pLine.ToString + ' AND r.name_text = ''' + pName +
    ''' AND r.receiver_text = ''' + pRcv + '''');
  Result:= if R.RowCount <> 1 then '<' + R.RowCount.ToString + ' refs>' else R.Cell(0, 'q');
end;

procedure TDLCrChainedReceiverBindTest.SetupFixture;
begin
  FWork:= TG1.StageFolder('chainrecv', 'chainrecv', FSrc);
  FDb:= TPath.Combine(FWork, 'chainrecv.sqlite');
  FIndexExit:= TCR.Index(FSrc, FDb, FWork).ExitCode;
end;

procedure TDLCrChainedReceiverBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrChainedReceiverBindTest.IndexExitsZero;
begin
  Assert.IsTrue(FIndexExit = 0, 'index exit ' + FIndexExit.ToString);
end;

procedure TDLCrChainedReceiverBindTest.FixtureStatementsLocated;
begin
  for var S: string in ['L.K := 9;', 'R.Inner.K := 1;', 'O.Inner.K := 2;', 'O.Inner.Leaf.K := 3;', 'O.Inner.Ping;',
    'O.Missing.K := 4;', 'XUndeclared.Inner.K := 5;'] do
    Assert.IsTrue(LineOf(S) <> -1, 'not located: ' + S);
end;

procedure TDLCrChainedReceiverBindTest.PositiveControlSingleSegment;
begin
  Assert.AreEqual('uChainRcv.TLeaf.K', BoundTo(LineOf('L.K := 9;'), 'K', 'L'));
end;

procedure TDLCrChainedReceiverBindTest.C1RecordFieldChain;
begin
  Assert.AreEqual('uChainRcv.TInner.K', BoundTo(LineOf('R.Inner.K := 1;'), 'K', 'R.Inner'));
end;

procedure TDLCrChainedReceiverBindTest.C2PropertySegment;
begin
  Assert.AreEqual('uChainRcv.TInner.K', BoundTo(LineOf('O.Inner.K := 2;'), 'K', 'O.Inner'));
end;

procedure TDLCrChainedReceiverBindTest.C3aLeafSegment;
begin
  Assert.AreEqual('uChainRcv.TInner.Leaf', BoundTo(LineOf('O.Inner.Leaf.K := 3;'), 'Leaf', 'O.Inner'));
end;

procedure TDLCrChainedReceiverBindTest.C3bThreeSegments;
begin
  Assert.AreEqual('uChainRcv.TLeaf.K', BoundTo(LineOf('O.Inner.Leaf.K := 3;'), 'K', 'O.Inner.Leaf'));
end;

procedure TDLCrChainedReceiverBindTest.C4CallEdge;
begin
  var E: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COUNT(*) AS n FROM call_edges ce JOIN symbols s ON s.id = ce.target_symbol_id ' +
    'WHERE s.qualified_name = ''uChainRcv.TInner.Ping''');
  Assert.IsTrue(StrToInt(E.Cell(0, 'n')) >= 1, 'edges=' + E.Cell(0, 'n'));
end;

procedure TDLCrChainedReceiverBindTest.Neg1UntypableMiddleUnbound;
begin
  Assert.AreEqual('', BoundTo(LineOf('O.Missing.K := 4;'), 'K', 'O.Missing'));
end;

procedure TDLCrChainedReceiverBindTest.Neg2aUntypableHeadInnerUnbound;
begin
  Assert.AreEqual('', BoundTo(LineOf('XUndeclared.Inner.K := 5;'), 'Inner', 'XUndeclared'));
end;

procedure TDLCrChainedReceiverBindTest.Neg2bUntypableHeadLeafUnbound;
begin
  Assert.AreEqual('', BoundTo(LineOf('XUndeclared.Inner.K := 5;'), 'K', 'XUndeclared.Inner'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrChainedReceiverBindTest);

end.
