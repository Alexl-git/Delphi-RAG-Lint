unit DLT.CR.B1ResidualTyping;

/// <summary>Receiver typing residuals: a receiver in a PROGRAM main block (.dpr) and `inherited`
/// inside a class helper bind to the right member; an untyped head stays unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_b1_residual_typing.ps1 (7 checks -> 7 tests, same
/// expectations; sources in tests\callresolve\fixtures\b1res). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_b1_residual_typing.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrB1ResidualTypingTest = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    FIndexOut: string;
    function RefAt(const pFile, pMarker, pKind, pName: string): TDLSqlResult;
  public
    /// <summary>Stages the fixture and indexes the project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>W1: the enum-values reconciliation agrees (a record-field initializer is not an enum value).</summary>
    [Test] procedure EnumValuesReconciliationAgrees;
    /// <summary>P1: .dpr COne.Alpha (program-level typed const) binds uP.TPoint2.Alpha.</summary>
    [Test] procedure ProgramConstBindsRecordField;
    /// <summary>P2: .dpr GRun.Go (program-level var) binds uP.TRunHelper.Go.</summary>
    [Test] procedure ProgramVarBindsMethod;
    /// <summary>P3: .dpr GLib.Alpha (used unit var) binds uP.TPoint2.Alpha.</summary>
    [Test] procedure UsedUnitVarBindsRecordField;
    /// <summary>H1: inherited Go in a class helper binds the helped uP.TRun.Go.</summary>
    [Test] procedure InheritedInHelperBindsHelpedMethod;
    /// <summary>N1: .dpr Application.Run stays unbound in the project.</summary>
    [Test] procedure UnknownReceiverStaysUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G1,
  DLT.WorkDir;

function TDLCrB1ResidualTypingTest.RefAt(const pFile, pMarker, pKind, pName: string): TDLSqlResult;
begin
  var Ln: Integer:= TG1.LineOfMarker(TPath.Combine(FSrc, pFile), pMarker);
  Result:= TCR.Sql(FDb, FWork,
    'SELECT r.id, r.receiver_text AS rt, r.receiver_type_text AS rtt, s.qualified_name AS sq, ' +
    '(SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id) AS tq ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' AND r.start_line = ' + Ln.ToString +
    ' AND f.path LIKE ''%\' + pFile + '''');
end;

procedure TDLCrB1ResidualTypingTest.SetupFixture;
begin
  FWork:= TG1.StageFolder('b1res', 'b1res', FSrc);
  FDb:= TPath.Combine(FWork, 'App.sqlite');
  FIndexOut:= TG1.IndexProject(TPath.Combine(FSrc, 'App.dpr'), FDb, FWork).Both;
end;

procedure TDLCrB1ResidualTypingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrB1ResidualTypingTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'no db: ' + FDb);
end;

procedure TDLCrB1ResidualTypingTest.EnumValuesReconciliationAgrees;
begin
  var Ev: TArray<string>:= TG1.LinesWith(FIndexOut, 'enum-values');
  var Warn: Integer:= 0;
  var Agree: Integer:= 0;
  for var L: string in Ev do
  begin
    if L.Contains('WARNING') then
      Inc(Warn);
    if L.Contains('resolver and store agree') then
      Inc(Agree);
  end;
  Assert.IsTrue((Warn = 0) and (Agree = 1), 'warnings=' + Warn.ToString + ' agree=' + Agree.ToString + ' ' + TCR.Show(Ev));
end;

procedure TDLCrB1ResidualTypingTest.ProgramConstBindsRecordField;
begin
  var R: TDLSqlResult:= RefAt('App.dpr', 'P1', 'member-access', 'Alpha');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'sq') = 'uP.TPoint2.Alpha'), 'rows=' + R.RowCount.ToString);
end;

procedure TDLCrB1ResidualTypingTest.ProgramVarBindsMethod;
begin
  var R: TDLSqlResult:= RefAt('App.dpr', 'P2', 'call', 'Go');
  { 2.9: the class helper of TRun has a Go too, and dcc64 calls that one (compiled proof in lane RESOLVE29) }
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'tq') = 'uP.TRunHelper.Go'), 'rows=' + R.RowCount.ToString);
end;

procedure TDLCrB1ResidualTypingTest.UsedUnitVarBindsRecordField;
begin
  var R: TDLSqlResult:= RefAt('App.dpr', 'P3', 'member-access', 'Alpha');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'sq') = 'uP.TPoint2.Alpha'), 'rows=' + R.RowCount.ToString);
end;

procedure TDLCrB1ResidualTypingTest.InheritedInHelperBindsHelpedMethod;
begin
  var R: TDLSqlResult:= RefAt('uP.pas', 'H1', 'call', 'Go');
  { 2.9: the class helper of TRun has a Go too, and dcc64 calls that one (compiled proof in lane RESOLVE29) }
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'tq') = 'uP.TRunHelper.Go'), 'rows=' + R.RowCount.ToString);
end;

procedure TDLCrB1ResidualTypingTest.UnknownReceiverStaysUnbound;
begin
  var R: TDLSqlResult:= RefAt('App.dpr', 'N1', 'call', 'Run');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'tq') = '') and (R.Cell(0, 'sq') = ''), 'rows=' + R.RowCount.ToString);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrB1ResidualTypingTest);

end.
