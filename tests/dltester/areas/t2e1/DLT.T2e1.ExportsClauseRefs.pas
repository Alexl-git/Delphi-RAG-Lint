unit DLT.T2e1.ExportsClauseRefs;

/// <summary>A library .dpr `exports` clause emits `export` refs bound to the exported routine (no call edge), so unused-public-symbol does not flag an exported routine while a genuinely unused one is still flagged.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (7 Checks -> 7 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_exports_clause_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eExportsClauseRefsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>E1: two refs on the exports lines.</summary>
    [Test] procedure E1TwoRefsOnExportsLines;
    /// <summary>E1: X1LibAdd export is an export ref at line 16.</summary>
    [Test] procedure E1X1LibAddExportRef;
    /// <summary>E1: X1Twice export is an export ref at line 17.</summary>
    [Test] procedure E1X1TwiceExportRef;
    /// <summary>E2: X1Twice export bound to uX1LibUnit.X1Twice, no call edge.</summary>
    [Test] procedure E2X1TwiceBoundNoEdge;
    /// <summary>Control: X1Unused has no ref.</summary>
    [Test] procedure ControlX1UnusedNoRef;
    /// <summary>E3: unused-public-symbol does not flag X1Twice.</summary>
    [Test] procedure E3NotFlaggedUnused;
    /// <summary>Control: unused-public-symbol still flags X1Unused.</summary>
    [Test] procedure ControlX1UnusedStillFlagged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

procedure TDLT2eExportsClauseRefsTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('exportsrefs');
  var Db: string:= TPath.Combine(FWork, 'x1.sqlite');
  var Fx: string:= TDLPaths.Repo('tests\fixtures\x1-exports-150');
  TT2e.Idx(Fx, Db);
  var Q: TDLSqlResult:= TT2e.Sql(Db, 'SELECT r.kind, r.name_text, r.start_line, (SELECT s.qualified_name FROM symbols s WHERE s.id=r.symbol_id), (SELECT COUNT(*) FROM call_edges ce WHERE ce.ref_id=r.id) ' +
    'FROM refs r JOIN files f ON f.id=r.file_id WHERE f.path LIKE ''%\X1Lib.dpr'' AND r.start_line IN (16,17) ORDER BY r.start_line');
  FO.Rec('E1TwoRefsOnExportsLines', Q.RowCount = 2, 'got ' + IntToStr(Q.RowCount) + ' row(s)');
  var Add: Boolean:= False;
  var Tw: Boolean:= False;
  var TwBound: Boolean:= False;
  for var Row: TArray<string> in Q.Rows do
  begin
    if (Row[1] = 'X1LibAdd') and (Row[2] = '16') and (Row[0] = 'export') then
      Add:= True;
    if (Row[1] = 'X1Twice') and (Row[2] = '17') and (Row[0] = 'export') then
    begin
      Tw:= True;
      TwBound:= (Row[3] = 'uX1LibUnit.X1Twice') and (Row[4] = '0');
    end;
  end;
  FO.Rec('E1X1LibAddExportRef', Add, 'no export ref for X1LibAdd at line 16');
  FO.Rec('E1X1TwiceExportRef', Tw, 'no export ref for X1Twice at line 17');
  FO.Rec('E2X1TwiceBoundNoEdge', Tw and TwBound, 'X1Twice not bound to uX1LibUnit.X1Twice or has a call edge');
  var U: TDLSqlResult:= TT2e.Sql(Db, 'SELECT COUNT(*) FROM refs WHERE name_text=''X1Unused''');
  FO.Rec('ControlX1UnusedNoRef', (U.RowCount = 1) and (U.Rows[0][0] = '0'), 'rows=' + IntToStr(U.RowCount));
  var F: TDLFindings:= TDLJson.Findings(TT2e.Eng(['lint-all', '--db', Db, '--json'], FWork).StdOut);
  var NTwice: Integer:= 0;
  var NUnused: Integer:= 0;
  for var Fi: TDLFinding in F.Items do
    if Fi.Rule = 'unused-public-symbol' then
    begin
      if TRegEx.IsMatch(Fi.Message, '\bX1Twice\b') then
        Inc(NTwice);
      if TRegEx.IsMatch(Fi.Message, '\bX1Unused\b') then
        Inc(NUnused);
    end;
  FO.Rec('E3NotFlaggedUnused', NTwice = 0, 'flagged ' + IntToStr(NTwice));
  FO.Rec('ControlX1UnusedStillFlagged', NUnused = 1, 'got ' + IntToStr(NUnused));
end;

procedure TDLT2eExportsClauseRefsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eExportsClauseRefsTest.E1TwoRefsOnExportsLines;
begin
  FO.Expect('E1TwoRefsOnExportsLines');
end;

procedure TDLT2eExportsClauseRefsTest.E1X1LibAddExportRef;
begin
  FO.Expect('E1X1LibAddExportRef');
end;

procedure TDLT2eExportsClauseRefsTest.E1X1TwiceExportRef;
begin
  FO.Expect('E1X1TwiceExportRef');
end;

procedure TDLT2eExportsClauseRefsTest.E2X1TwiceBoundNoEdge;
begin
  FO.Expect('E2X1TwiceBoundNoEdge');
end;

procedure TDLT2eExportsClauseRefsTest.ControlX1UnusedNoRef;
begin
  FO.Expect('ControlX1UnusedNoRef');
end;

procedure TDLT2eExportsClauseRefsTest.E3NotFlaggedUnused;
begin
  FO.Expect('E3NotFlaggedUnused');
end;

procedure TDLT2eExportsClauseRefsTest.ControlX1UnusedStillFlagged;
begin
  FO.Expect('ControlX1UnusedStillFlagged');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eExportsClauseRefsTest);

end.
