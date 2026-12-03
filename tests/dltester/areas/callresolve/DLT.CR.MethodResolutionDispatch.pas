unit DLT.CR.MethodResolutionDispatch;

/// <summary>A method resolution clause (`IJob.Execute = RunJob`) is stored as a resolution
/// symbol, produces `implements` dispatch edges to the clause target (never to a same-named
/// member), works for inherited targets, and the plain no-clause case still matches by name.</summary>
/// <remarks>Twin of tests\callresolve\run_method_resolution_dispatch.ps1 (10 checks -> 10
/// tests, same expectations; fixture fixtures\methres\uMethRes.pas). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_method_resolution_dispatch.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrMethodResolutionDispatchTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    function EdgesInto(const pBase, pCls: string): string;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>ROW: the clause is stored as IJob.Execute / '= RunJob' / resolution.</summary>
    [Test] procedure ResolutionRowStored;
    /// <summary>ROW: TJob has exactly one member named Execute (no phantom).</summary>
    [Test] procedure NoPhantomExecute;
    /// <summary>MR1: IJob.Execute -> TJob.RunJob certain, only.</summary>
    [Test] procedure MR1ExecuteToRunJob;
    /// <summary>MR2: IJob.Name -> TJob.JobName certain, only.</summary>
    [Test] procedure MR2NameToJobName;
    /// <summary>MR3: no edge IJob.Execute -> TJob.Execute.</summary>
    [Test] procedure MR3NoEdgeToSameNamed;
    /// <summary>MR5: inherited target IJob.Execute -> TBaseJob.BaseRun certain.</summary>
    [Test] procedure MR5InheritedExecute;
    /// <summary>MR5: inherited target IJob.Name -> TBaseJob.BaseName certain.</summary>
    [Test] procedure MR5InheritedName;
    /// <summary>PC: with no clause IJob.Execute -> TPlainJob.Execute certain.</summary>
    [Test] procedure PCNoClauseMatchesByName;
    /// <summary>RB5: J.Execute (J: IJob) binds IJob.Execute certain.</summary>
    [Test] procedure RB5InterfaceCallBinds;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.WorkDir;

const
  EXEC = 'uMethRes.IJob.Execute';
  NAME = 'uMethRes.IJob.Name';

procedure TDLCrMethodResolutionDispatchTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('methres', ['methres\uMethRes.pas'], Src);
  FDb:= TPath.Combine(FWork, 'methres.sqlite');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
end;

procedure TDLCrMethodResolutionDispatchTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrMethodResolutionDispatchTest.EdgesInto(const pBase, pCls: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT i.qualified_name AS q, d.confidence AS c FROM dispatch_edges d ' +
    'JOIN symbols b ON b.id = d.base_symbol_id JOIN symbols i ON i.id = d.impl_symbol_id ' +
    'WHERE d.kind = ''implements'' AND b.qualified_name = ''' + pBase + ''' AND i.qualified_name LIKE ''' + pCls + '.%'' ' +
    'ORDER BY i.qualified_name');
  Result:= '';
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + (if Result = '' then '' else ',') + R.Cell(I, 'q') + '|' + R.Cell(I, 'c');
end;

procedure TDLCrMethodResolutionDispatchTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrMethodResolutionDispatchTest.ResolutionRowStored;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT name AS n, COALESCE(signature, '''') AS s, COALESCE(directives, '''') AS d FROM symbols ' +
    'WHERE qualified_name = ''uMethRes.TJob.IJob.Execute''');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('IJob.Execute', R.Cell(0, 'n'), 'name');
  Assert.AreEqual('= RunJob', R.Cell(0, 's'), 'signature');
  Assert.AreEqual('resolution', R.Cell(0, 'd'), 'directives');
end;

procedure TDLCrMethodResolutionDispatchTest.NoPhantomExecute;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, 'SELECT id FROM symbols WHERE qualified_name = ''uMethRes.TJob.Execute''');
  Assert.AreEqual(1, R.RowCount, 'members named Execute');
end;

procedure TDLCrMethodResolutionDispatchTest.MR1ExecuteToRunJob;
begin
  Assert.AreEqual('uMethRes.TJob.RunJob|certain', EdgesInto(EXEC, 'uMethRes.TJob'), 'edges');
end;

procedure TDLCrMethodResolutionDispatchTest.MR2NameToJobName;
begin
  Assert.AreEqual('uMethRes.TJob.JobName|certain', EdgesInto(NAME, 'uMethRes.TJob'), 'edges');
end;

procedure TDLCrMethodResolutionDispatchTest.MR3NoEdgeToSameNamed;
begin
  var E: string:= EdgesInto(EXEC, 'uMethRes.TJob');
  Assert.IsFalse(E.Contains('uMethRes.TJob.Execute|'), 'edges: ' + E);
end;

procedure TDLCrMethodResolutionDispatchTest.MR5InheritedExecute;
begin
  Assert.AreEqual('uMethRes.TBaseJob.BaseRun|certain', EdgesInto(EXEC, 'uMethRes.TBaseJob'), 'edges');
end;

procedure TDLCrMethodResolutionDispatchTest.MR5InheritedName;
begin
  Assert.AreEqual('uMethRes.TBaseJob.BaseName|certain', EdgesInto(NAME, 'uMethRes.TBaseJob'), 'edges');
end;

procedure TDLCrMethodResolutionDispatchTest.PCNoClauseMatchesByName;
begin
  Assert.AreEqual('uMethRes.TPlainJob.Execute|certain', EdgesInto(EXEC, 'uMethRes.TPlainJob'), 'edges');
end;

procedure TDLCrMethodResolutionDispatchTest.RB5InterfaceCallBinds;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(t.qualified_name, '''') AS q, COALESCE(e.confidence, '''') AS c FROM refs r ' +
    'LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols t ON t.id = e.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''Execute'' AND r.receiver_text = ''J''');
  Assert.AreEqual(1, R.RowCount, 'call refs');
  Assert.AreEqual(EXEC, R.Cell(0, 'q'), 'target');
  Assert.AreEqual('certain', R.Cell(0, 'c'), 'confidence');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrMethodResolutionDispatchTest);

end.
