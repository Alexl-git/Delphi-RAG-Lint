unit DLT.T2e1.DprOwnCalls;

/// <summary>Calls to routines DECLARED IN A .dpr resolve (main block, library exports), find-callers sees them as exact, and a program / library root is never listed by find-deadcode while genuinely uncalled .dpr routines still are.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (12 Checks -> 12 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_dpr_own_calls.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eDprOwnCallsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A1: program main-block call bound to X4Prog.X4ProgHelper.</summary>
    [Test] procedure A1ProgramMainBlockCallBound;
    /// <summary>A2: library main-block call bound to X4Lib.X4LibAdd.</summary>
    [Test] procedure A2LibraryMainBlockCallBound;
    /// <summary>A3: library exports entry bound to X4Lib.X4LibAdd, no call edge.</summary>
    [Test] procedure A3ExportsEntryBound;
    /// <summary>A4: find-callers X4ProgHelper is an exact caller at X4Prog.dpr:25.</summary>
    [Test] procedure A4FindCallersExact;
    /// <summary>Control: in-routine call still bound to X4Prog.X4ProgLocal.</summary>
    [Test] procedure ControlInRoutineCallBound;
    /// <summary>Control: cross-unit call still bound to uX4Unit.X4UnitTwice.</summary>
    [Test] procedure ControlCrossUnitCallBound;
    /// <summary>Control: no call edge targets X4ProgDead / X4LibDead.</summary>
    [Test] procedure ControlNoEdgeToDeadRoutines;
    /// <summary>B1: find-deadcode does not list the program root X4Prog.</summary>
    [Test] procedure B1ProgramRootNotDead;
    /// <summary>B1: find-deadcode does not list the library root X4Lib.</summary>
    [Test] procedure B1LibraryRootNotDead;
    /// <summary>B2: find-deadcode does not list a routine the root calls or exports.</summary>
    [Test] procedure B2CalledRoutinesNotDead;
    /// <summary>Control: find-deadcode still lists X4Prog.X4ProgDead.</summary>
    [Test] procedure ControlProgDeadStillListed;
    /// <summary>Control: find-deadcode still lists X4Lib.X4LibDead.</summary>
    [Test] procedure ControlLibDeadStillListed;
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

function Target(const pDb, pFile: string; pLine: Integer; const pName: string): string;
begin
  var Q: TDLSqlResult:= TT2e.Sql(pDb, 'SELECT (SELECT s.qualified_name FROM call_edges ce JOIN symbols s ON s.id=ce.target_symbol_id WHERE ce.ref_id=r.id) ' +
    'FROM refs r JOIN files f ON f.id=r.file_id WHERE f.path LIKE ''%\' + pFile + ''' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''call''');
  if Q.RowCount <> 1 then
    Exit('<' + IntToStr(Q.RowCount) + ' refs>');
  Result:= Q.Rows[0][0];
end;

procedure TDLT2eDprOwnCallsTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('dprown');
  var Db: string:= TPath.Combine(FWork, 'dprcalls.sqlite');
  var Ix: TDLRunResult:= TT2e.Idx(TDLPaths.Repo('tests\fixtures\x4-dpr-calls-150'), Db);
  Assert.AreEqual(0, Ix.ExitCode, 'fixture index exit: ' + Ix.Both);
  var T: string:= Target(Db, 'X4Prog.dpr', 25, 'X4ProgHelper');  // dl:ok large-magic-number@b8e3 -- REVIEWED 2026-12-04 DLINT: expected 1-based source line of the fixture routine passed to Target
  FO.Rec('A1ProgramMainBlockCallBound', T = 'X4Prog.X4ProgHelper', 'target=' + T);
  T:= Target(Db, 'X4Lib.dpr', 23, 'X4LibAdd');  // dl:ok large-magic-number@405d -- REVIEWED 2026-12-04 DLINT: expected 1-based source line of the fixture routine passed to Target
  FO.Rec('A2LibraryMainBlockCallBound', T = 'X4Lib.X4LibAdd', 'target=' + T);
  var X: TDLSqlResult:= TT2e.Sql(Db, 'SELECT s.qualified_name, (SELECT COUNT(*) FROM call_edges ce WHERE ce.ref_id=r.id) FROM refs r JOIN files f ON f.id=r.file_id ' +
    'LEFT JOIN symbols s ON s.id=r.symbol_id WHERE f.path LIKE ''%\X4Lib.dpr'' AND r.start_line=20 AND r.name_text=''X4LibAdd'' AND r.kind=''export''');
  FO.Rec('A3ExportsEntryBound', (X.RowCount = 1) and (X.Rows[0][0] = 'X4Lib.X4LibAdd') and (X.Rows[0][1] = '0'), 'rows=' + IntToStr(X.RowCount));
  var Fc: string:= TT2e.Eng(['query', 'find-callers', '--name', 'X4ProgHelper', '--db', Db]).StdOut;
  FO.Rec('A4FindCallersExact', Fc.Contains('X4Prog.dpr:25:') and Fc.Contains('1 caller(s) (1 exact)'), Fc);
  T:= Target(Db, 'X4Prog.dpr', 16, 'X4ProgLocal');
  FO.Rec('ControlInRoutineCallBound', T = 'X4Prog.X4ProgLocal', 'target=' + T);
  T:= Target(Db, 'X4Prog.dpr', 25, 'X4UnitTwice');  // dl:ok large-magic-number@ea89 -- REVIEWED 2026-12-04 DLINT: expected 1-based source line of the fixture routine passed to Target
  FO.Rec('ControlCrossUnitCallBound', T = 'uX4Unit.X4UnitTwice', 'target=' + T);
  var D: TDLSqlResult:= TT2e.Sql(Db, 'SELECT COUNT(*) FROM call_edges ce JOIN symbols s ON s.id=ce.target_symbol_id WHERE s.name IN (''X4ProgDead'',''X4LibDead'')');
  FO.Rec('ControlNoEdgeToDeadRoutines', (D.RowCount = 1) and (D.Rows[0][0] = '0'), 'rows=' + IntToStr(D.RowCount));
  var Dead: TList<string>:= TList<string>.Create;
  try
    for var L: string in TT2e.Eng(['find-deadcode', '--db', Db]).StdOut.Split([#10]) do
      if TRegEx.IsMatch(L, '\s\[\w+\]\s') then
        Dead.Add(TRegEx.Split(L.Trim, '\s+')[0]);
    var All: string:= string.Join(', ', Dead.ToArray);
    FO.Rec('B1ProgramRootNotDead', not Dead.Contains('X4Prog'), All);
    FO.Rec('B1LibraryRootNotDead', not Dead.Contains('X4Lib'), All);
    FO.Rec('B2CalledRoutinesNotDead', not (Dead.Contains('X4Prog.X4ProgHelper') or Dead.Contains('X4Prog.X4ProgLocal') or Dead.Contains('X4Lib.X4LibAdd')), All);
    FO.Rec('ControlProgDeadStillListed', Dead.Contains('X4Prog.X4ProgDead'), All);
    FO.Rec('ControlLibDeadStillListed', Dead.Contains('X4Lib.X4LibDead'), All);
  finally
    Dead.Free;
  end;
end;

procedure TDLT2eDprOwnCallsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eDprOwnCallsTest.A1ProgramMainBlockCallBound;
begin
  FO.Expect('A1ProgramMainBlockCallBound');
end;

procedure TDLT2eDprOwnCallsTest.A2LibraryMainBlockCallBound;
begin
  FO.Expect('A2LibraryMainBlockCallBound');
end;

procedure TDLT2eDprOwnCallsTest.A3ExportsEntryBound;
begin
  FO.Expect('A3ExportsEntryBound');
end;

procedure TDLT2eDprOwnCallsTest.A4FindCallersExact;
begin
  FO.Expect('A4FindCallersExact');
end;

procedure TDLT2eDprOwnCallsTest.ControlInRoutineCallBound;
begin
  FO.Expect('ControlInRoutineCallBound');
end;

procedure TDLT2eDprOwnCallsTest.ControlCrossUnitCallBound;
begin
  FO.Expect('ControlCrossUnitCallBound');
end;

procedure TDLT2eDprOwnCallsTest.ControlNoEdgeToDeadRoutines;
begin
  FO.Expect('ControlNoEdgeToDeadRoutines');
end;

procedure TDLT2eDprOwnCallsTest.B1ProgramRootNotDead;
begin
  FO.Expect('B1ProgramRootNotDead');
end;

procedure TDLT2eDprOwnCallsTest.B1LibraryRootNotDead;
begin
  FO.Expect('B1LibraryRootNotDead');
end;

procedure TDLT2eDprOwnCallsTest.B2CalledRoutinesNotDead;
begin
  FO.Expect('B2CalledRoutinesNotDead');
end;

procedure TDLT2eDprOwnCallsTest.ControlProgDeadStillListed;
begin
  FO.Expect('ControlProgDeadStillListed');
end;

procedure TDLT2eDprOwnCallsTest.ControlLibDeadStillListed;
begin
  FO.Expect('ControlLibDeadStillListed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eDprOwnCallsTest);

end.
