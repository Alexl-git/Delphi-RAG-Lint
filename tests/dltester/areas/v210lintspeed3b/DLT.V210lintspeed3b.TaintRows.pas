unit DLT.V210lintspeed3b.TaintRows;

/// <summary>2.1 lane N26: the taint walk reads data_flows once per FILE (a prefetch grouped by routine; one
/// dst_kind is filtered from the routine's all-kinds rows), not once per routine and kind; and the purity-v2
/// rules share one symbol_facts snapshot per lint run (BeginPurityFactsScope).</summary>
/// <remarks>Fixture tests\lint-project\taint (15 units, 34 routines with data_flows rows), indexed once with
/// no library. RowQueriesPerFile is RED on a pre-N26 engine (its stats line has no "row queries" field; it
/// issued one query per routine and kind). The pinned taint findings and "rows read 93" are the pre-N26
/// engine's output on the same fixture: the speed-up must not change one of them. Category v210lintspeed3b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Taint row prefetch and the purity facts snapshot.</summary>
  [TestFixture]
  [Category('v210lintspeed3b')]
  TDLV210Lintspeed3bTaintRowsTest = class
  strict private
    FDir: string;
    FDb : string;
    FExcDb: string;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all under DRAGLINT_PROFILE: data_flows queries at least one per file and fewer than
    /// the routines with rows; rows read and every taint finding equal the pre-N26 answer.</summary>
    [Test] procedure RowQueriesPerFile;
    /// <summary>2.1 lane N26B: the exception-taint check's inner walk reads through the outer walk's store caches:
    /// on tests\lint-project\taintexc (5 handler findings joined to raises, 1 direct) the stats line reports 0
    /// data_flows queries for the inner walk and the findings are the pre-N26B engine's.</summary>
    [Test] procedure ExceptionWalkReusesCache;
    /// <summary>Inside a scope PurityAllFacts answers from its snapshot (a row deleted meanwhile is still
    /// there); after EndPurityFactsScope it reads the store again.</summary>
    [Test] procedure PurityFactsSnapshot;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  FireDAC.Comp.Client,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DRagLint.Lint.EffectRules,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\lint-project\taint';
  EXC_FIXTURE = 'tests\lint-project\taintexc';
  FILES_SQL = 'SELECT COUNT(*) FROM files';
  ROUTINES_SQL = 'SELECT COUNT(DISTINCT symbol_id) FROM data_flows';
  { the pre-N26 engine on this fixture }
  BASE_ROWS_READ = 93;
  { the pre-N26B engine on tests\lint-project\taintexc: 'rule|file|line|col' }
  BASE_EXC: array[0..5] of string = (
    'taint-sql-injection|uTaintExc.pas|185|9',
    'taint-sql-injection|uTaintExc.pas|82|13',
    'taint-sql-injection|uTaintExc.pas|92|13',
    'taint-sql-injection|uTaintExc.pas|102|13',
    'taint-sql-injection|uTaintExc.pas|112|13',
    'taint-sql-injection|uTaintExc.pas|126|13');
  { how much of a non-JSON stdout a failure message shows }
  SHOWN_CHARS = 300;
  BASE_TAINT: array[0..16] of string = (
    'taint-command-injection|uCmd.pas|18|3',
    'taint-command-injection|uOut.pas|22|3',
    'taint-command-injection|uSelf.pas|20|3',
    'taint-command-injection|uShellEx.pas|18|3',
    'taint-path-traversal|uGlobal.pas|25|3',
    'taint-path-traversal|uGlobal.pas|28|20',
    'taint-path-traversal|uSelf.pas|40|3',
    'taint-sql-injection|uCycle.pas|29|9',
    'taint-sql-injection|uDal.pas|32|9',
    'taint-sql-injection|uDal2.pas|21|9',
    'taint-sql-injection|uField.pas|31|9',
    'taint-sql-injection|uField.pas|36|9',
    'taint-sql-injection|uFieldUp.pas|25|9',
    'taint-sql-injection|uLambda.pas|20|13',
    'taint-sql-injection|uList.pas|19|9',
    'taint-sql-injection|uList.pas|21|9',
    'taint-sql-injection|uWeak.pas|20|9');

/// <summary>One scalar of a SELECT on the fixture DB.</summary>
/// <param name="pDb">The DB file.</param>
/// <param name="pSql">A SELECT of one value.</param>
/// <returns>The value.</returns>
function Scalar(const pDb, pSql: string): Int64;
begin
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(pDb, True);
  Result:= (LStore as TSQLiteSymbolStore).GetConnection.ExecSQLScalar(pSql);
end;

/// <summary>The taint findings of a lint-all JSON array as sorted 'rule|file name|line|col' lines.</summary>
/// <param name="pJson">The engine's stdout.</param>
/// <returns>The lines, sorted ordinally.</returns>
function TaintLines(const pJson: string): TArray<string>;
begin
  Result:= nil;
  var LVal: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(LVal is TJSONArray, 'lint-all --json printed no array: ' + Copy(pJson, 1, SHOWN_CHARS));
    for var LItem: TJSONValue in TJSONArray(LVal) do
    begin
      var LRule: string:= LItem.GetValue<string>('rule');
      if not LRule.StartsWith('taint-') then Continue;
      Result:= Result + [Format('%s|%s|%d|%d', [LRule, ExtractFileName(LItem.GetValue<string>('file_path')),
        LItem.GetValue<Integer>('start_line'), LItem.GetValue<Integer>('start_col')])];
    end;
  finally
    LVal.Free;
  end;
  TArray.Sort<string>(Result);
end;

procedure TDLV210Lintspeed3bTaintRowsTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v210lintspeed3b-taintrows');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  FDb:= TPath.Combine(FDir, 'fx.sqlite');
  var LRun: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx'), '--db', FDb, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index built no DB: ' + LRun.StdOut + LRun.StdErr);
  TDirectory.Copy(TDLPaths.Repo(EXC_FIXTURE), TPath.Combine(FDir, 'fxe'));
  FExcDb:= TPath.Combine(FDir, 'fxe.sqlite');
  LRun:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fxe'), '--db', FExcDb, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(FExcDb), 'index built no DB: ' + LRun.StdOut + LRun.StdErr);
end;

procedure TDLV210Lintspeed3bTaintRowsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV210Lintspeed3bTaintRowsTest.RowQueriesPerFile;
begin
  var LFiles: Int64:= Scalar(FDb, FILES_SQL);
  var LRoutines: Int64:= Scalar(FDb, ROUTINES_SQL);
  Assert.IsTrue(LRoutines > LFiles, Format('positive control: %d routine(s) with rows over %d file(s)', [LRoutines, LFiles]));
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  var LRun: TDLRunResult;
  try
    LRun:= TDLEngine.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--json', '--no-budget', '--no-stand-down'], FDir);
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
  var LStats: TMatch:= TRegEx.Match(LRun.StdErr, 'taint: sinks (\d+), keys \d+, rows read (\d+), .*row queries (\d+), ');
  Assert.IsTrue(LStats.Success, 'the taint stats line has no "row queries" field: ' + LRun.StdErr);
  Assert.IsTrue(StrToInt(LStats.Groups[1].Value) > 0, 'positive control: no sink examined');
  Assert.AreEqual<Integer>(BASE_ROWS_READ, StrToInt(LStats.Groups[2].Value), 'rows read differs from the pre-N26 engine');
  var LQueries: Integer:= StrToInt(LStats.Groups[3].Value);
  { one per file of the scope, plus one per routine the walk reaches before Run has visited its file --
    always fewer than the routines with rows (pre-N26: one per routine AND kind asked) }
  Assert.IsTrue(LQueries >= LFiles, Format('%d data_flows queries for %d file(s): a file was not read', [LQueries, LFiles]));
  Assert.IsTrue(LQueries < LRoutines, Format('%d data_flows queries for %d routine(s): still one per routine', [LQueries, LRoutines]));
  var LWant: TArray<string>:= nil;
  for var LLine: string in BASE_TAINT do LWant:= LWant + [LLine];
  TArray.Sort<string>(LWant);
  Assert.AreEqual(string.Join(#10, LWant), string.Join(#10, TaintLines(LRun.StdOut)), 'taint findings differ from the pre-N26 engine');
end;

procedure TDLV210Lintspeed3bTaintRowsTest.ExceptionWalkReusesCache;
begin
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  var LRun: TDLRunResult;
  try
    LRun:= TDLEngine.Run(['lint-all', '--db', FExcDb, '--library-db', 'none', '--json', '--no-budget', '--no-stand-down',
      '--rule', 'taint-sql-injection'], FDir);
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
  var LStats: TMatch:= TRegEx.Match(LRun.StdErr, 'row queries (\d+), exc queries (\d+), exc (\d+) ms');
  Assert.IsTrue(LStats.Success, 'the taint stats line has no "exc queries" field: ' + LRun.StdErr);
  { positive control: the handler findings exist, so the inner walk ran }
  var LGot: TArray<string>:= TaintLines(LRun.StdOut);
  var LWant: TArray<string>:= nil;
  for var LLine: string in BASE_EXC do LWant:= LWant + [LLine];
  TArray.Sort<string>(LWant);
  Assert.AreEqual(string.Join(#10, LWant), string.Join(#10, LGot), 'taint findings differ from the pre-N26B engine');
  Assert.IsTrue(StrToInt(LStats.Groups[1].Value) > 0, 'positive control: the outer walk read no rows');
  Assert.AreEqual<Integer>(0, StrToInt(LStats.Groups[2].Value), 'the inner walk queried data_flows again');
end;

procedure TDLV210Lintspeed3bTaintRowsTest.PurityFactsSnapshot;
begin
  { a private copy, opened for writing: the delete below goes through the store's own connection }
  var LDb: string:= TPath.Combine(FDir, 'purity.sqlite');
  TFile.Copy(FDb, LDb, True);
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(LDb, False);
  var LBefore: Integer:= Length(LStore.GetAllSymbolFacts);
  Assert.IsTrue(LBefore > 1, Format('positive control: %d symbol_facts row(s)', [LBefore]));
  BeginPurityFactsScope(LStore);
  try
    Assert.AreEqual<Integer>(LBefore, Length(PurityAllFacts(LStore)), 'first read in the scope');
    (LStore as TSQLiteSymbolStore).GetConnection.ExecSQL('DELETE FROM symbol_facts WHERE rowid = (SELECT MIN(rowid) FROM symbol_facts)');
    Assert.AreEqual<Integer>(LBefore - 1, Length(LStore.GetAllSymbolFacts), 'positive control: the store sees the delete');
    Assert.AreEqual<Integer>(LBefore, Length(PurityAllFacts(LStore)), 'the scope re-read the store instead of its snapshot');
  finally
    EndPurityFactsScope;
  end;
  Assert.AreEqual<Integer>(LBefore - 1, Length(PurityAllFacts(LStore)), 'after the scope the store is read again');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210Lintspeed3bTaintRowsTest);

end.