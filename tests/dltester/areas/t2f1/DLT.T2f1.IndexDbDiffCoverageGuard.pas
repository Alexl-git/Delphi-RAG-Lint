unit DLT.T2f1.IndexDbDiffCoverageGuard;

/// <summary>Every table the index schema creates (CREATE TABLE literals in src\storage\*.pas) has a comparison entry (a quoted word)
/// in tools\measure\index_db_diff.py; two in-memory positive controls prove the check can fail: a removed entry and a synthetic
/// new schema table are both reported.</summary>
/// <remarks>Twin of tests\autotest\run_index_db_diff_coverage_guard.ps1 (5 checks -> 5 tests, same expectations; the two
/// GUARD BROKEN exits are the first two tests). A static read: no engine, no database. Category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_index_db_diff_coverage_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexDbDiffCoverageGuardTest = class
  public
    /// <summary>The script and the schema files exist and the schema pattern still finds at least 20 tables.</summary>
    [Test] procedure GuardInputsAreIntact;
    /// <summary>Control 1: a schema table with its comparison entry removed is reported.</summary>
    [Test] procedure RemovedEntryIsReported;
    /// <summary>Control 2: a new schema table with no entry is reported.</summary>
    [Test] procedure NewTableWithoutEntryIsReported;
    /// <summary>The real inputs: every schema table has a comparison entry.</summary>
    [Test] procedure EverySchemaTableIsCovered;
    /// <summary>The control table named by the runner is still in the schema and quoted in the script.</summary>
    [Test] procedure ControlTableIsStillPresent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths;

const
  VICTIM = 'data_flows';
  MIN_SCHEMA_TABLES = 20;

function DiffText: string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tools\measure\index_db_diff.py'));
end;

function SchemaText: string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('src\storage'), '*.pas');
  TArray.Sort<string>(Files);
  Result:= '';
  for var F: string in Files do
    Result:= Result + (if Result = '' then '' else #10) + TFile.ReadAllText(F);
end;

function SchemaTables(const pText: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pText, '''\s*CREATE TABLE (?:IF NOT EXISTS )?([A-Za-z_][A-Za-z0-9_]*)') do
      if not L.Contains(M.Groups[1].Value) then
        L.Add(M.Groups[1].Value);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function Uncovered(const pSchema, pDiff: string): TArray<string>;
begin
  var Quoted: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pDiff, '[''"]([A-Za-z_][A-Za-z0-9_]*)[''"]') do
      Quoted.Add(M.Groups[1].Value);
    Result:= nil;
    for var T: string in SchemaTables(pSchema) do
      if not Quoted.Contains(T) then
        Result:= Result + [T];
  finally
    Quoted.Free;
  end;
end;

function Join(const pItems: TArray<string>): string;
begin
  Result:= string.Join(', ', pItems);
end;

function IndexOfStr(const pItems: TArray<string>; const pValue: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pItems) do
    if pItems[I] = pValue then
      Exit(I);
end;

procedure TDLT2f1IndexDbDiffCoverageGuardTest.GuardInputsAreIntact;
begin
  Assert.IsTrue(TFile.Exists(TDLPaths.Repo('tools\measure\index_db_diff.py')), 'GUARD BROKEN: missing tools\measure\index_db_diff.py');
  Assert.IsTrue(TDirectory.Exists(TDLPaths.Repo('src\storage')), 'GUARD BROKEN: missing src\storage');
  var N: Integer:= Length(SchemaTables(SchemaText));
  Assert.IsTrue(N >= MIN_SCHEMA_TABLES, Format('GUARD BROKEN: the schema pattern found only %d table(s); the DDL shape changed', [N]));
end;

procedure TDLT2f1IndexDbDiffCoverageGuardTest.ControlTableIsStillPresent;
begin
  Assert.IsTrue(IndexOfStr(SchemaTables(SchemaText), VICTIM) >= 0, 'GUARD BROKEN: control table ' + VICTIM + ' is no longer in the schema');
  Assert.IsTrue(TRegEx.IsMatch(DiffText, '[''"]' + VICTIM + '[''"]'), 'GUARD BROKEN: ' + VICTIM + ' was not quoted in index_db_diff.py, nothing to remove');
end;

procedure TDLT2f1IndexDbDiffCoverageGuardTest.RemovedEntryIsReported;
begin
  var Strip: string:= TRegEx.Replace(DiffText, '[''"]' + VICTIM + '[''"]', '"x_removed"');
  var U: TArray<string>:= Uncovered(SchemaText, Strip);
  Assert.IsTrue(IndexOfStr(U, VICTIM) >= 0, 'control 1: a table with its entry removed (' + VICTIM + ') was not reported (reported: ' + Join(U) + ')');
end;

procedure TDLT2f1IndexDbDiffCoverageGuardTest.NewTableWithoutEntryIsReported;
begin
  var U: TArray<string>:= Uncovered(SchemaText + #10'  TryExec(''CREATE TABLE IF NOT EXISTS zz_new_derived_table (id INTEGER)'');', DiffText);
  Assert.IsTrue(IndexOfStr(U, 'zz_new_derived_table') >= 0, 'control 2: zz_new_derived_table was not reported (reported: ' + Join(U) + ')');
end;

procedure TDLT2f1IndexDbDiffCoverageGuardTest.EverySchemaTableIsCovered;
begin
  var U: TArray<string>:= Uncovered(SchemaText, DiffText);
  Assert.AreEqual<Integer>(0, Length(U), 'schema tables without a comparison entry in index_db_diff.py: ' + Join(U) +
    ' (add each to TABLES, GENERIC or FILE_GENERIC, or SKIP with a reason)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2f1IndexDbDiffCoverageGuardTest);

end.
