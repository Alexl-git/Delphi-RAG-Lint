unit DLT.CR.ImplementsDelegation;

/// <summary>A property `implements IJob` records a `delegates` dispatch edge (certain) from the interface
/// to the property, adds no implements edge to a same-named trap method, and the implementors report
/// lists host and implementor.</summary>
/// <remarks>Twin of tests\callresolve\run_implements_delegation.ps1 (7 checks -> 7 tests, same
/// expectations). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_implements_delegation.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrImplementsDelegationTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    function Edges(const pKind, pBase: string): string;
  public
    /// <summary>Stages and indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>DIR property directives = implements IJob.</summary>
    [Test] procedure PropertyDirectiveRecorded;
    /// <summary>DL1 delegates IJob -> TJobHost.Job certain.</summary>
    [Test] procedure DelegatesEdgeCertain;
    /// <summary>DL2 no implements edge to the TJobHost.Execute trap.</summary>
    [Test] procedure NoEdgeToTrapMethod;
    /// <summary>PC IJob.Execute -> TJobImpl.Execute implements certain.</summary>
    [Test] procedure PositiveControlImplementsEdge;
    /// <summary>DL3 implements IA, IB -> two delegates edges to TBothHost.Both.</summary>
    [Test] procedure TwoInterfacesTwoDelegatesEdges;
    /// <summary>RPT implementors of IJob = TJobHost, TJobImpl.</summary>
    [Test] procedure ImplementorsReport;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G1,
  DLT.Json,
  DLT.WorkDir;

function TDLCrImplementsDelegationTest.Edges(const pKind, pBase: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT i.qualified_name AS q, d.confidence AS c FROM dispatch_edges d ' +
    'JOIN symbols b ON b.id = d.base_symbol_id JOIN symbols i ON i.id = d.impl_symbol_id ' +
    'WHERE d.kind = ''' + pKind + ''' AND b.qualified_name = ''' + pBase + ''' ORDER BY i.qualified_name');
  Result:= '';
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + (if I = 0 then '' else ',') + R.Cell(I, 'q') + '|' + R.Cell(I, 'c');
end;

procedure TDLCrImplementsDelegationTest.SetupFixture;
begin
  var Src: string;
  FWork:= TG1.StageFolder('implsdeleg', 'implsdeleg', Src);
  FDb:= TPath.Combine(FWork, 'implsdeleg.sqlite');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
end;

procedure TDLCrImplementsDelegationTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrImplementsDelegationTest.IndexExitsZero;
begin
  Assert.IsTrue(FIndexExit = 0, 'exit ' + FIndexExit.ToString);
end;

procedure TDLCrImplementsDelegationTest.PropertyDirectiveRecorded;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(directives, '''') AS d FROM symbols WHERE qualified_name = ''uDeleg.TJobHost.Job''');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'd') = 'implements IJob'), 'rows=' + R.RowCount.ToString);
end;

procedure TDLCrImplementsDelegationTest.DelegatesEdgeCertain;
begin
  Assert.AreEqual('uDeleg.TJobHost.Job|certain', Edges('delegates', 'uDeleg.IJob'));
end;

procedure TDLCrImplementsDelegationTest.NoEdgeToTrapMethod;
begin
  Assert.IsFalse(Edges('implements', 'uDeleg.IJob.Execute').Contains('uDeleg.TJobHost.'), Edges('implements', 'uDeleg.IJob.Execute'));
end;

procedure TDLCrImplementsDelegationTest.PositiveControlImplementsEdge;
begin
  Assert.AreEqual('uDeleg.TJobImpl.Execute|certain', Edges('implements', 'uDeleg.IJob.Execute'));
end;

procedure TDLCrImplementsDelegationTest.TwoInterfacesTwoDelegatesEdges;
begin
  Assert.AreEqual('uDeleg.TBothHost.Both|certain', Edges('delegates', 'uDeleg.IA'), 'IA');
  Assert.AreEqual('uDeleg.TBothHost.Both|certain', Edges('delegates', 'uDeleg.IB'), 'IB');
end;

procedure TDLCrImplementsDelegationTest.ImplementorsReport;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT DISTINCT c.qualified_name AS q FROM dispatch_edges d JOIN symbols i ON i.id = d.impl_symbol_id ' +
    'JOIN symbols c ON c.id = i.parent_id JOIN symbols b ON b.id = d.base_symbol_id ' +
    'WHERE (d.kind = ''implements'' AND b.parent_id = (SELECT id FROM symbols WHERE qualified_name = ''uDeleg.IJob'')) ' +
    'OR (d.kind = ''delegates'' AND b.qualified_name = ''uDeleg.IJob'') ORDER BY c.qualified_name');
  var Names: string:= '';
  for var I: Integer:= 0 to R.RowCount - 1 do
    Names:= Names + (if I = 0 then '' else ',') + R.Cell(I, 'q');
  Assert.AreEqual('uDeleg.TJobHost,uDeleg.TJobImpl', Names);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrImplementsDelegationTest);

end.
