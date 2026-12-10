unit DLT.T5as5.IndexCoverage;

/// <summary>Twin of tests\autodoc\run_doc_p3_indexcoverage.ps1: a symbol whose doc block holds ONLY an example, a seealso or a since
/// tag still gets its symbol_docs row (the Task 3c HasContent gap); a symbol without a comment gets none.</summary>
/// <remarks>12 checks -> 12 tests. The runner reads the DB with DlSqlite (sqlite3.dll loaded into pwsh); the twin asks the same two
/// SELECTs through `sql --json` on a spawned lane engine. Not blocked: the scan's "LSP" is a comment. Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_doc_p3_indexcoverage.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5IndexCoverageTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure IndexCoverageCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T5as5.Common;

type
  /// <summary>The runner's Get-Row hash.</summary>
  TDocRow = record
    SymFound: Boolean;
    HasRow: Boolean;
    Example: string;
    SeeAlso: string;
    Since: string;
  end;

function GetRow(const pDb, pName, pWork: string): TDocRow;
begin
  Result:= Default(TDocRow);
  var S: TDLSqlResult:= T5S5.Sql(pDb, 'SELECT id FROM symbols WHERE name = ''' + pName.Replace('''', '''''') + '''', pWork);
  if S.RowCount = 0 then
    Exit;
  Result.SymFound:= True;
  var D: TDLSqlResult:= T5S5.Sql(pDb, 'SELECT example_text, seealso_json, since_text FROM symbol_docs WHERE symbol_id = ' + S.Rows[0][0], pWork);
  Result.HasRow:= D.RowCount > 0;
  if Result.HasRow then
  begin
    Result.Example:= D.Rows[0][0];
    Result.SeeAlso:= D.Rows[0][1];
    Result.Since:= D.Rows[0][2];
  end;
end;

function Has(const pText, pLiteral: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, TRegEx.Escape(pLiteral), [roIgnoreCase]);
end;

procedure TDLT5as5IndexCoverageTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Scratch: string:= TDLWorkDir.New('t5as5idxcov');
  try
    var Cwd: string:= TPath.Combine(Scratch, 'cwd');
    var Src: string:= TPath.Combine(Scratch, 'src');
    TDirectory.CreateDirectory(Cwd);
    TDirectory.CreateDirectory(Src);
    TFile.Copy(TDLPaths.Repo('tests\autodoc\fixtures\docp3\indexcoverage.pas'), TPath.Combine(Src, 'indexcoverage.pas'));
    var Db: string:= TPath.Combine(Src, 'indexcoverage.sqlite');
    FRec.Add('index exits 0', T5S5.Eng(['index', Src, '--db', Db], Cwd).ExitCode = 0);
    var R: TDocRow:= GetRow(Db, 'ExampleOnlySymbol', Cwd);
    FRec.Add('ExampleOnlySymbol: symbol found', R.SymFound);
    FRec.Add('ExampleOnlySymbol: symbol_docs row EXISTS', R.HasRow, '(the Task 3c gap -- FAILS before the HasContent fix)');
    FRec.Add('ExampleOnlySymbol: example_text populated', Has(R.Example, 'WriteLn(''example only'');'), R.Example);
    R:= GetRow(Db, 'SeeAlsoOnlySymbol', Cwd);
    FRec.Add('SeeAlsoOnlySymbol: symbol found', R.SymFound);
    FRec.Add('SeeAlsoOnlySymbol: symbol_docs row EXISTS', R.HasRow, '(the Task 3c gap -- FAILS before the HasContent fix)');
    FRec.Add('SeeAlsoOnlySymbol: seealso_json populated', Has(R.SeeAlso, 'Other.RelatedThing'), R.SeeAlso);
    R:= GetRow(Db, 'SinceOnlySymbol', Cwd);
    FRec.Add('SinceOnlySymbol: symbol found', R.SymFound);
    FRec.Add('SinceOnlySymbol: symbol_docs row EXISTS', R.HasRow, '(the Task 3c gap -- FAILS before the HasContent fix)');
    FRec.Add('SinceOnlySymbol: since_text populated', Has(R.Since, '1.0'), R.Since);
    R:= GetRow(Db, 'NoCommentControl', Cwd);
    FRec.Add('NoCommentControl: symbol found', R.SymFound);
    FRec.Add('NoCommentControl: NO symbol_docs row (control)', R.SymFound and not R.HasRow);
  finally
    TDLWorkDir.Drop(Scratch);
  end;
end;

procedure TDLT5as5IndexCoverageTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5IndexCoverageTest.IndexCoverageCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('IndexCoverageCheck', [
    'index exits 0',
    'ExampleOnlySymbol: symbol found', 'ExampleOnlySymbol: symbol_docs row EXISTS', 'ExampleOnlySymbol: example_text populated',
    'SeeAlsoOnlySymbol: symbol found', 'SeeAlsoOnlySymbol: symbol_docs row EXISTS', 'SeeAlsoOnlySymbol: seealso_json populated',
    'SinceOnlySymbol: symbol found', 'SinceOnlySymbol: symbol_docs row EXISTS', 'SinceOnlySymbol: since_text populated',
    'NoCommentControl: symbol found', 'NoCommentControl: NO symbol_docs row (control)']);
  TDUnitX.RegisterTestFixture(TDLT5as5IndexCoverageTest);

end.
