unit DLT.D2b2.DocDriftProcedureMarker;

/// <summary>A comment on a parameterless procedure's declaration line does not turn it into a function for doc-drift (run_doc_drift_procedure_marker.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_procedure_marker.ps1 (10 checks -> 10 tests). Category d2b2.
/// Every check runs for both lint-all and `lint file --project-rules`; D is the positive control (a
/// parameterless FUNCTION with the same marker still reports a missing returns tag).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Procedure marker vs return-type parsing in doc-drift.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocDriftProcedureMarkerTest = class
  strict private
    FWork: string;
    FAllRows: Integer;
    FOneRows: Integer;
    FAll: array[0..3] of Integer;
    FOne: array[0..3] of Integer;
  public
    /// <summary>Stages, indexes and lints once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY lint-all: JSON parsed to rows.</summary>
    [Test] procedure SanityLintAll;
    /// <summary>A lint-all: no doc-drift on procedure Clean.</summary>
    [Test] procedure ALintAll;
    /// <summary>B lint-all: no doc-drift on procedure Clean4.</summary>
    [Test] procedure BLintAll;
    /// <summary>C lint-all: control, no doc-drift on Clean3.</summary>
    [Test] procedure CLintAll;
    /// <summary>D lint-all: positive control, function Val still reports.</summary>
    [Test] procedure DLintAll;
    /// <summary>SANITY lint: JSON parsed to rows.</summary>
    [Test] procedure SanityLint;
    /// <summary>A lint: no doc-drift on procedure Clean.</summary>
    [Test] procedure ALint;
    /// <summary>B lint: no doc-drift on procedure Clean4.</summary>
    [Test] procedure BLint;
    /// <summary>C lint: control, no doc-drift on Clean3.</summary>
    [Test] procedure CLint;
    /// <summary>D lint: positive control, function Val still reports.</summary>
    [Test] procedure DLint;
  end;

implementation

uses
  System.SysUtils,
  DLT.Json,
  DLT.WorkDir,
  DLT.Doc1.Util,
  DLT.Doc2.Util;

const
  LINE_CLEAN = 5;
  LINE_CLEAN3 = 8;
  LINE_CLEAN4 = 11;
  LINE_VAL = 14;
  FIXTURE = 'unit procmark;'#10#10'interface'#10#10'/// <summary>A parameterless procedure with a marker.</summary>'#10 +
    'procedure Clean;  // dl:ok unused-public-symbol'#10#10 +
    '/// <summary>A parameterless procedure, no comment.</summary>'#10'procedure Clean3;'#10#10 +
    '/// <summary>A parameterless procedure with a brace comment.</summary>'#10'procedure Clean4; { note: keep }'#10#10 +
    '/// <summary>A parameterless function, no returns tag.</summary>'#10 +
    'function Val: Integer;  // dl:ok unused-public-symbol'#10#10'implementation'#10#10 +
    'procedure Clean;'#10'begin'#10'  Clean3;'#10'end;'#10#10'procedure Clean3;'#10'begin'#10'  Clean4;'#10'end;'#10#10 +
    'procedure Clean4;'#10'begin'#10'  Clean;'#10'end;'#10#10'function Val: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10#10 +
    'end.'#10;

procedure Tally(const pF: TDLFindings; out pRows: Integer; var pHits: array of Integer);
begin
  pRows:= Length(pF.Items);
  for var I: Integer:= 0 to High(pHits) do
    pHits[I]:= 0;
  for var X: TDLFinding in pF.Items do
    if X.Rule = 'doc-drift' then
    begin
      if X.StartLine = LINE_CLEAN then
        Inc(pHits[0]);
      if X.StartLine = LINE_CLEAN4 then
        Inc(pHits[1]);
      if X.StartLine = LINE_CLEAN3 then
        Inc(pHits[2]);
      if (X.StartLine = LINE_VAL) and TD1.M(X.Message, 'returns a value but has no <returns>') then
        Inc(pHits[3]);
    end;
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('d2b2procmark', Dir);
  Dir:= FWork;
  var Src: string:= Dir + '\procmark.pas';
  var Db: string:= Dir + '\procmark.sqlite';
  TD1.Put(Src, FIXTURE);
  TD1.Spawn(['index', Dir, '--db', Db, '--library-db', 'none'], Dir);
  Tally(TD2.FindingsOf(TD1.Spawn(['lint-all', '--db', Db, '--json', '--library-db', 'none'], Dir).StdOut), FAllRows, FAll);
  Tally(TD2.FindingsOf(TD1.Spawn(['lint', Src, '--db', Db, '--project-rules', '--format', 'json', '--library-db', 'none'], Dir).StdOut), FOneRows, FOne);
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.SanityLintAll;
begin
  Assert.IsTrue(FAllRows >= 1, 'JSON parsed to no rows');
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.ALintAll;
begin
  Assert.AreEqual(0, FAll[0], 'doc-drift rows on procedure Clean (dl:ok on its decl line)');
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.BLintAll;
begin
  Assert.AreEqual(0, FAll[1], 'doc-drift rows on procedure Clean4 (brace comment with a colon)');
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.CLintAll;
begin
  Assert.AreEqual(0, FAll[2], 'doc-drift rows on procedure Clean3');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: slot index of the Clean3 tally
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.DLintAll;
begin
  Assert.IsTrue(FAll[3] >= 1, 'function Val must still report the missing <returns>');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: slot index of the Val tally
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.SanityLint;
begin
  Assert.IsTrue(FOneRows >= 1, 'JSON parsed to no rows');
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.ALint;
begin
  Assert.AreEqual(0, FOne[0], 'doc-drift rows on procedure Clean (dl:ok on its decl line)');
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.BLint;
begin
  Assert.AreEqual(0, FOne[1], 'doc-drift rows on procedure Clean4 (brace comment with a colon)');
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.CLint;
begin
  Assert.AreEqual(0, FOne[2], 'doc-drift rows on procedure Clean3');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: slot index of the Clean3 tally
end;

procedure TDLD2b2DocDriftProcedureMarkerTest.DLint;
begin
  Assert.IsTrue(FOne[3] >= 1, 'function Val must still report the missing <returns>');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: slot index of the Val tally
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocDriftProcedureMarkerTest);

end.
