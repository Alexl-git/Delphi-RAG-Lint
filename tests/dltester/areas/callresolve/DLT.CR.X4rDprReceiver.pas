unit DLT.CR.X4rDprReceiver;

/// <summary>A bare call inside a routine that is not a method has NO receiver type (call_edges
/// receiver_type_symbol_id NULL) while still binding to the same target; method calls keep
/// their class receiver.</summary>
/// <remarks>Twin of tests\callresolve\run_x4r_dpr_receiver.ps1 (4 checks -> 4 tests, same
/// expectations, controls C1/C2 included). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_x4r_dpr_receiver.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrX4rDprReceiverTest = class
  strict private
    FWork: string;
    FDb: string;
    function Edge(const pFile: string; pLine: Integer; const pName: string): string;
  public
    /// <summary>Indexes tests\fixtures\x4r-dpr-receiver into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>R1 .dpr routine bare call: receiver NULL, bound to X4RProg.X4RLocal.</summary>
    [Test] procedure R1DprRoutineNoReceiver;
    /// <summary>R2 unit free routine bare call: receiver NULL, bound to uX4RUnit.X4RUnitPriv.</summary>
    [Test] procedure R2UnitRoutineNoReceiver;
    /// <summary>C1 CONTROL bare call in a method keeps the class receiver.</summary>
    [Test] procedure C1MethodKeepsClassReceiver;
    /// <summary>C2 CONTROL F.Bar keeps the class receiver.</summary>
    [Test] procedure C2QualifiedKeepsClassReceiver;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function TDLCrX4rDprReceiverTest.Edge(const pFile: string; pLine: Integer; const pName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE((SELECT kind||'':''||qualified_name FROM symbols WHERE id=ce.receiver_type_symbol_id),''-'') AS rcv, ' +
    'COALESCE((SELECT qualified_name FROM symbols WHERE id=ce.target_symbol_id),''-'') AS tgt ' +
    'FROM refs r JOIN files f ON f.id=r.file_id LEFT JOIN call_edges ce ON ce.ref_id=r.id ' +
    'WHERE f.path LIKE ''%\' + pFile + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''call''');
  if R.RowCount <> 1 then
    Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'rcv') + '|' + R.Cell(0, 'tgt');
end;

procedure TDLCrX4rDprReceiverTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('x4r');
  FDb:= TPath.Combine(FWork, 'x4r.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\x4r-dpr-receiver'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLCrX4rDprReceiverTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrX4rDprReceiverTest.R1DprRoutineNoReceiver;
begin
  var E: string:= Edge('X4RProg.dpr', 31, 'X4RLocal');  // dl:ok large-magic-number@0feb -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
  Assert.IsTrue(E = '-|X4RProg.X4RLocal', 'edge=' + E);
end;

procedure TDLCrX4rDprReceiverTest.R2UnitRoutineNoReceiver;
begin
  var E: string:= Edge('uX4RUnit.pas', 18, 'X4RUnitPriv');  // dl:ok large-magic-number@858a -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
  Assert.IsTrue(E = '-|uX4RUnit.X4RUnitPriv', 'edge=' + E);
end;

procedure TDLCrX4rDprReceiverTest.C1MethodKeepsClassReceiver;
begin
  var E: string:= Edge('X4RProg.dpr', 20, 'Bar');
  Assert.IsTrue(E = 'class:X4RProg.TX4RFoo|X4RProg.TX4RFoo.Bar', 'edge=' + E);
end;

procedure TDLCrX4rDprReceiverTest.C2QualifiedKeepsClassReceiver;
begin
  var E: string:= Edge('X4RProg.dpr', 33, 'Bar');  // dl:ok large-magic-number@be02 -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
  Assert.IsTrue(E = 'class:X4RProg.TX4RFoo|X4RProg.TX4RFoo.Bar', 'edge=' + E);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrX4rDprReceiverTest);

end.
