unit DRagLint.CLI.Tests;

{ drag-lint 2.1 -- lane N20: the `import-tests` and `tests` verbs (spec 2026-12-20-coverage-test-results-import-design.md, section 5).
  import-tests reads NUnit 2 (DUnitX) / NUnit 3 / JUnit result files with DRagLint.Report.TestResults, matches every test to
  the [Test] methods of the index (Namespace + Fixture + Method = unit + class + method), keeps the result beside the index
  and adds ONE summary line to a history file. tests reads that back: failed, slowest, and the [Test] methods that no
  imported result covers (--not-run: the test unit nobody registered).

  STORAGE: <db>.tests.json (the last import, replaced by the next one) and <db>.tests.jsonl (one summary line per import,
  appended; the `metrics --save` pattern). The index is opened read-only and never written. Same decision as
  import-coverage (DRagLint.CLI.Coverage): derived data is not an index table.
  PRIVACY: the reader drops machine, user and working folder; the sidecar names the result file by its base name only.
  A [Test] method is the nearest method at or after a [Test] / [TestCase] attribute of the same file (as ask tested-by). }

interface

uses
  System.Generics.Collections;

type
  /// <summary>The totals of the last test-result import of an index (v210 N21: what ask risk and context show).</summary>
  TTestsSummary = record
    /// <summary>When the import ran, `yyyy-mm-ddThh:nn:ss`; empty when the sidecar names no time.</summary>
    Imported: string;
    /// <summary>Test results in the import.</summary>
    Total: Integer;
    /// <summary>Results that passed.</summary>
    Passed: Integer;
    /// <summary>Results that failed or errored.</summary>
    Failed: Integer;
  end;

/// <summary>Reads the totals of the last import-tests of an index.</summary>
/// <param name="pDbPath">The index file; the sidecar is `pDbPath + '.tests.json'`.</param>
/// <param name="pSummary">The totals; defaulted when there is no import.</param>
/// <returns>False when the index has no (readable) test-result import: nothing is shown then, never zeros.</returns>
/// <remarks>Read-only.</remarks>
function LoadTestsSummary(const pDbPath: string; out pSummary: TTestsSummary): Boolean;

/// <summary>The key of one test in LoadTestOutcomes: fixture class and method, lower case.</summary>
/// <param name="pFixture">The test class name, without unit.</param>
/// <param name="pMethod">The method name.</param>
/// <returns>`fixture|method`, lower case.</returns>
function TestOutcomeKey(const pFixture, pMethod: string): string;

/// <summary>Reads the outcome of every imported test, by TestOutcomeKey.</summary>
/// <param name="pDbPath">The index file.</param>
/// <param name="pImported">When the import ran; see TTestsSummary.Imported.</param>
/// <returns>A new dictionary (the caller frees it) of `passed`, `failed`, `error` or `ignored`; a failed or errored case of a data-driven method wins over its passed ones. Nil when there is no import.</returns>
/// <remarks>Read-only.</remarks>
function LoadTestOutcomes(const pDbPath: string; out pImported: string): TDictionary<string, string>;

/// <summary>Runs the `import-tests` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = imported (unmatched tests are listed, not an error); 1 = a sidecar could not be written; 2 = usage error
/// or refusal (no --in / --db, a missing file, an unknown root element, an unreadable index); 3 = an unknown flag.</returns>
/// <remarks>Writes only <db>.tests.json and <db>.tests.jsonl. The summary goes to stdout (text, or one JSON document with --json).</remarks>
function RunImportTestsVerb: Integer;

/// <summary>Runs the `tests` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = answered; 1 = --fail-on-failed and a test failed or errored; 2 = usage error, no import yet or an unreadable
/// index; 3 = an unknown flag.</returns>
/// <remarks>Read-only. --not-run reads the index; the other answers read only the sidecar.</remarks>
function RunTestsVerb: Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Report.TestResults,
  System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.Generics.Defaults,
  System.DateUtils,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the verbs report an unknown flag with the shared cli_err_unknown_flag text every verb uses; the other CliError consts are other verbs' errors
  DRagLint.Charts.Index;

const
  CExitOk = 0;
  CExitFailure = 1;
  CExitUsage = 2;
  CExitUnknownFlag = 3;
  CFirstArg = 2; { ParamStr(1) is the verb }
  CSidecarSuffix = '.tests.json';
  CHistorySuffix = '.tests.jsonl';
  CSchema = 'tests/1';
  CHistorySchema = 'tests-history/1';
  CImportUsage = 'usage: drag-lint import-tests --in <results.xml> [--in <results.xml> ...] --db <file.sqlite> [--json]';
  CTestsUsage = 'usage: drag-lint tests --db <file.sqlite> [--failed] [--slowest <N>] [--not-run] [--fail-on-failed] [--json]';
  CFormatsLine = 'reads text XML: NUnit 2 (DUnitX), NUnit 3 or JUnit; the root element decides';
  CNoImport = 'no test results imported for this index; run import-tests first';
  CMissingValueFormat = '%s needs a value';
  CHistoryDateFormat = 'yyyy"-"mm"-"dd"T"hh":"nn":"ss';
  CQueryTests =
    'SELECT DISTINCT m.id AS mid, m.name AS mname, m.start_line AS mline,' + sLineBreak +
    '       (SELECT c.name FROM symbols c WHERE c.id = m.parent_id) AS cname,' + sLineBreak +
    '       (SELECT u.name FROM symbols u WHERE u.file_id = m.file_id AND u.kind IN (''unit'',''program'',''library'')' + sLineBreak +
    '         ORDER BY u.start_line LIMIT 1) AS uname,' + sLineBreak +
    '       (SELECT f.path FROM files f WHERE f.id = m.file_id) AS fpath' + sLineBreak +
    '  FROM symbols m' + sLineBreak +
    ' WHERE m.id IN (SELECT (SELECT n.id FROM symbols n WHERE n.file_id = r.file_id' + sLineBreak +
    '                          AND n.kind IN (''method'',''procedure'',''function'')' + sLineBreak +
    '                          AND n.start_line >= r.start_line ORDER BY n.start_line LIMIT 1)' + sLineBreak +
    '                     FROM refs r WHERE r.kind = ''attribute'' AND r.name_text IN (''Test'',''TestCase''))' + sLineBreak +
    ' ORDER BY fpath, mline';

  IMPORT_TESTS_FLAG_NAMES: array[0..4] of string = ('--in', '--db', '--json', '--help', '--output-encoding');
  TESTS_FLAG_NAMES: array[0..7] of string = ('--db', '--json', '--failed', '--slowest', '--not-run', '--fail-on-failed', '--help', '--output-encoding');

type
  /// <summary>A [Test] method of the index.</summary>
  TIndexedTest = record
    /// <summary>The unit that declares the test class.</summary>
    UnitName: string;
    /// <summary>The test class.</summary>
    ClassName: string;
    /// <summary>The method name.</summary>
    Method: string;
    /// <summary>The file as the index stores it.</summary>
    FilePath: string;
    /// <summary>The declaration line.</summary>
    Line: Integer;
  end;

  /// <summary>A test result with the place of its method.</summary>
  TStoredTest = record
    /// <summary>The result as read from the file.</summary>
    Row: TTestCaseRow;
    /// <summary>True when an indexed [Test] method matched; FilePath and Line are then set.</summary>
    Matched: Boolean;
    /// <summary>File of the matched method; empty when not matched.</summary>
    FilePath: string;
    /// <summary>Line of the matched method; 0 when not matched.</summary>
    Line: Integer;
  end;


  TTestsStore = record
    Sources: TArray<string>;
    Imported: string;
    Tests: TArray<TStoredTest>;
  end;

function TestsSidecarPath(const pDbPath: string): string;
begin
  Result:= pDbPath + CSidecarSuffix;
end;

function TestsHistoryPath(const pDbPath: string): string;
begin
  Result:= pDbPath + CHistorySuffix;
end;

function FullKey(const pUnit, pClass, pMethod: string): string;
begin
  Result:= (pUnit + '|' + pClass + '|' + pMethod).ToLowerInvariant;
end;

function ShortKey(const pClass, pMethod: string): string;
begin
  Result:= (pClass + '|' + pMethod).ToLowerInvariant;
end;

function MatchTestCases(const pCases: TArray<TTestCaseRow>; const pIndexed: TArray<TIndexedTest>): TArray<TStoredTest>;
begin
  var ByFull:= TDictionary<string, Integer>.Create;
  var ByShort:= TDictionary<string, Integer>.Create;
  var Ambiguous:= TDictionary<string, Boolean>.Create;
  try
    for var K:= 0 to High(pIndexed) do
    begin
      ByFull.TryAdd(FullKey(pIndexed[K].UnitName, pIndexed[K].ClassName, pIndexed[K].Method), K);
      var SKey:= ShortKey(pIndexed[K].ClassName, pIndexed[K].Method);
      if not ByShort.TryAdd(SKey, K) then
        Ambiguous.AddOrSetValue(SKey, True);
    end;
    SetLength(Result, Length(pCases));
    for var I:= 0 to High(pCases) do
    begin
      var Item:= Default(TStoredTest);
      Item.Row:= pCases[I];
      var Found:= -1;
      if pCases[I].Namespace <> '' then
      begin
        if not ByFull.TryGetValue(FullKey(pCases[I].Namespace, pCases[I].Fixture, pCases[I].Method), Found) then
          Found:= -1;
      end
      else
      begin
        var SKey:= ShortKey(pCases[I].Fixture, pCases[I].Method);
        if (not Ambiguous.ContainsKey(SKey)) and not ByShort.TryGetValue(SKey, Found) then
          Found:= -1;
        if Ambiguous.ContainsKey(SKey) then
          Found:= -1;
      end;
      if Found >= 0 then
      begin
        Item.Matched:= True;
        Item.FilePath:= pIndexed[Found].FilePath;
        Item.Line:= pIndexed[Found].Line;
      end;
      Result[I]:= Item;
    end;
  finally
    Ambiguous.Free;
    ByShort.Free;
    ByFull.Free;
  end;
end;

function NotRunTests(const pStored: TArray<TStoredTest>; const pIndexed: TArray<TIndexedTest>): TArray<TIndexedTest>;
begin
  var Full:= TDictionary<string, Boolean>.Create;
  var Short:= TDictionary<string, Boolean>.Create;
  try
    for var S in pStored do
    begin
      Full.AddOrSetValue(FullKey(S.Row.Namespace, S.Row.Fixture, S.Row.Method), True);
      if S.Row.Namespace = '' then
        Short.AddOrSetValue(ShortKey(S.Row.Fixture, S.Row.Method), True);
    end;
    Result:= [];
    for var T in pIndexed do
      if not (Full.ContainsKey(FullKey(T.UnitName, T.ClassName, T.Method)) or Short.ContainsKey(ShortKey(T.ClassName, T.Method))) then
        Result:= Result + [T];
  finally
    Short.Free;
    Full.Free;
  end;
end;

{ The [Test] methods of the index; raises on an unreadable index. }
function LoadIndexedTests(const pDbPath: string): TArray<TIndexedTest>;
begin
  Result:= [];
  var Index:= TChartsIndex.Create(pDbPath);
  try
    var Rows:= Index.Query(CQueryTests);
    try
      for var R in Rows do
      begin
        var T:= Default(TIndexedTest);
        T.UnitName:= R.S('uname');
        T.ClassName:= R.S('cname');
        T.Method:= R.S('mname');
        T.FilePath:= R.S('fpath');
        T.Line:= R.I('mline');
        Result:= Result + [T];
      end;
    finally
      Rows.Free;
    end;
  finally
    Index.Free;
  end;
end;

function OutcomeName(pOutcome: TTestOutcome): string;
begin
  case pOutcome of
    toPassed: Result:= 'passed';
    toFailed: Result:= 'failed';
    toError: Result:= 'error';
  else
    Result:= 'ignored';
  end;
end;

function OutcomeFromName(const pName: string): TTestOutcome;
begin
  Result:= toIgnored;
  for var O:= Low(TTestOutcome) to High(TTestOutcome) do
    if OutcomeName(O) = pName then
      Result:= O;
end;

function IsBad(pOutcome: TTestOutcome): Boolean;
begin
  Result:= pOutcome in [toFailed, toError];
end;

function DisplayName(const pRow: TTestCaseRow): string;
begin
  Result:= pRow.Method + pRow.CaseName;
  if pRow.Fixture <> '' then
    Result:= pRow.Fixture + '.' + Result;
  if pRow.Namespace <> '' then
    Result:= pRow.Namespace + '.' + Result;
end;

function IndexedName(const pTest: TIndexedTest): string;
begin
  Result:= pTest.UnitName + '.' + pTest.ClassName + '.' + pTest.Method;
end;

{ ---- sidecar ---- }

function StoredToJson(const pTest: TStoredTest): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('suite', pTest.Row.SuitePath);
  Result.AddPair('namespace', pTest.Row.Namespace);
  Result.AddPair('fixture', pTest.Row.Fixture);
  Result.AddPair('method', pTest.Row.Method);
  Result.AddPair('case', pTest.Row.CaseName);
  Result.AddPair('outcome', OutcomeName(pTest.Row.Outcome));
  Result.AddPair('seconds', TJSONNumber.Create(pTest.Row.Seconds));
  Result.AddPair('message', pTest.Row.Message);
  var Stack:= TJSONArray.Create;
  for var L in pTest.Row.StackLines do
    Stack.Add(L);
  Result.AddPair('stack', Stack);
  Result.AddPair('matched', TJSONBool.Create(pTest.Matched));
  Result.AddPair('file', pTest.FilePath);
  Result.AddPair('line', TJSONNumber.Create(pTest.Line));
end;

function SaveStore(const pDbPath: string; const pStore: TTestsStore; out pError: string): Boolean;
begin
  pError:= '';
  var Doc:= TJSONObject.Create;
  try
    Doc.AddPair('schema', CSchema);
    Doc.AddPair('imported', pStore.Imported);
    var Sources:= TJSONArray.Create;
    for var S in pStore.Sources do
      Sources.Add(S);
    Doc.AddPair('sources', Sources);
    var Tests:= TJSONArray.Create;
    for var T in pStore.Tests do
      Tests.AddElement(StoredToJson(T));
    Doc.AddPair('tests', Tests);
    try
      TFile.WriteAllText(TestsSidecarPath(pDbPath), Doc.ToJSON, TEncoding.UTF8);
    except
      on E: Exception do
      begin
        pError:= 'cannot write ' + TestsSidecarPath(pDbPath) + ': ' + E.Message;
        Exit(False);
      end;
    end;
  finally
    Doc.Free;
  end;
  Result:= True;
end;

function LoadStore(const pDbPath: string; out pStore: TTestsStore): Boolean;
begin
  pStore:= Default(TTestsStore);
  var Path:= TestsSidecarPath(pDbPath);
  if not FileExists(Path) then
    Exit(False);
  var Doc:= TJSONObject.ParseJSONValue(TSourceFile.ReadAllText(Path, TEncoding.UTF8));
  try
    if (Doc is not TJSONObject) or (TJSONObject(Doc).GetValue<string>('schema', '') <> CSchema) then
      Exit(False);
    pStore.Imported:= TJSONObject(Doc).GetValue<string>('imported', '');
    var Sources:= TJSONObject(Doc).GetValue('sources');
    if Sources is TJSONArray then
      for var S in TJSONArray(Sources) do
        pStore.Sources:= pStore.Sources + [S.Value];
    var Tests:= TJSONObject(Doc).GetValue('tests');
    if Tests is TJSONArray then
      for var V in TJSONArray(Tests) do
      begin
        var O:= TJSONObject(V);
        var T:= Default(TStoredTest);
        T.Row.SuitePath:= O.GetValue<string>('suite', '');
        T.Row.Namespace:= O.GetValue<string>('namespace', '');
        T.Row.Fixture:= O.GetValue<string>('fixture', '');
        T.Row.Method:= O.GetValue<string>('method', '');
        T.Row.CaseName:= O.GetValue<string>('case', '');
        T.Row.Outcome:= OutcomeFromName(O.GetValue<string>('outcome', ''));
        T.Row.Seconds:= O.GetValue<Double>('seconds', 0);
        T.Row.Message:= O.GetValue<string>('message', '');
        var Stack:= O.GetValue('stack');
        if Stack is TJSONArray then
          for var L in TJSONArray(Stack) do
            T.Row.StackLines:= T.Row.StackLines + [L.Value];
        T.Matched:= O.GetValue<Boolean>('matched', False);
        T.FilePath:= O.GetValue<string>('file', '');
        T.Line:= O.GetValue<Integer>('line', 0);
        pStore.Tests:= pStore.Tests + [T];
      end;
  finally
    Doc.Free;
  end;
  Result:= True;
end;

function TestOutcomeKey(const pFixture, pMethod: string): string;
begin
  Result:= (pFixture + '|' + pMethod).ToLowerInvariant;
end;

function LoadTestOutcomes(const pDbPath: string; out pImported: string): TDictionary<string, string>;
begin
  Result:= nil;
  pImported:= '';
  var Store: TTestsStore;
  if not LoadStore(pDbPath, Store) then
    Exit;
  pImported:= Store.Imported;
  Result:= TDictionary<string, string>.Create;
  for var T in Store.Tests do
  begin
    var Key:= TestOutcomeKey(T.Row.Fixture, T.Row.Method);
    var Name:= OutcomeName(T.Row.Outcome);
    var Old: string;
    if not Result.TryGetValue(Key, Old) or (IsBad(T.Row.Outcome) and (Old <> 'failed')) or ((Old = 'ignored') and (Name = 'passed')) then
      Result.AddOrSetValue(Key, Name);
  end;
end;

{ ---- counts ---- }

type
  TCounts = record
    Total, Passed, Failed, Errors, Ignored, Matched: Integer;
  end;

function CountsOf(const pTests: TArray<TStoredTest>): TCounts;
begin
  Result:= Default(TCounts);
  Result.Total:= Length(pTests);
  for var T in pTests do
  begin
    case T.Row.Outcome of
      toPassed: Inc(Result.Passed);
      toFailed: Inc(Result.Failed);
      toError: Inc(Result.Errors);
    else
      Inc(Result.Ignored);
    end;
    if T.Matched then
      Inc(Result.Matched);
  end;
end;

function LoadTestsSummary(const pDbPath: string; out pSummary: TTestsSummary): Boolean;
begin
  pSummary:= Default(TTestsSummary);
  var Store: TTestsStore;
  if not LoadStore(pDbPath, Store) then
    Exit(False);
  var Counts:= CountsOf(Store.Tests);
  pSummary.Imported:= Store.Imported;
  pSummary.Total:= Counts.Total;
  pSummary.Passed:= Counts.Passed;
  pSummary.Failed:= Counts.Failed + Counts.Errors;
  Result:= True;
end;

function NamesOf(const pTests: TArray<TStoredTest>; pBadOnly: Boolean; pMatchedFilter: Integer): TArray<string>;
begin
  { pMatchedFilter: 0 = any, 1 = matched only, -1 = unmatched only }
  Result:= [];
  for var T in pTests do
    if ((not pBadOnly) or IsBad(T.Row.Outcome))
      and ((pMatchedFilter = 0) or ((pMatchedFilter > 0) = T.Matched)) then
      Result:= Result + [DisplayName(T.Row)];
end;

function ListJson(const pItems: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var S in pItems do
    Result.Add(S);
end;

function CountsJson(const pCounts: TCounts): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('total', TJSONNumber.Create(pCounts.Total));
  Result.AddPair('passed', TJSONNumber.Create(pCounts.Passed));
  Result.AddPair('failed', TJSONNumber.Create(pCounts.Failed));
  Result.AddPair('errors', TJSONNumber.Create(pCounts.Errors));
  Result.AddPair('ignored', TJSONNumber.Create(pCounts.Ignored));
  Result.AddPair('matched', TJSONNumber.Create(pCounts.Matched));
end;

{ ---- flags ---- }

function NamesArray(const pNames: array of string): TArray<string>;
begin
  Result:= [];
  for var N in pNames do
    Result:= Result + [N];
end;

type
  /// <summary>The flags of one run: name to its values (a flag without a value has one empty value).</summary>
  TFlagValues = TDictionary<string, TArray<string>>;

{ Reads pArgs against the known names; pValueFlags are the names that take a value. False with pBadFlag set on an unknown flag. }
function ParseFlags(const pArgs, pNames, pValueFlags: TArray<string>; const pFlags: TFlagValues; out pError, pBadFlag: string): Boolean;
begin
  pError:= '';
  pBadFlag:= '';
  var I:= 0;
  while I <= High(pArgs) do
  begin
    var Tok:= pArgs[I];
    var Known:= False;
    for var N in pNames do
      if Tok = N then
        Known:= True;
    if (not Known) and ((Tok = '-h') or (Tok = '/?')) then
    begin
      Tok:= '--help';
      Known:= True;
    end;
    if not Known then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    var Value:= '';
    var TakesValue:= False;
    for var N in pValueFlags do
      if Tok = N then
        TakesValue:= True;
    if TakesValue then
    begin
      if (I + 1 > High(pArgs)) or pArgs[I + 1].StartsWith('--') then
      begin
        pError:= Format(CMissingValueFormat, [Tok]);
        Exit(False);
      end;
      Inc(I);
      Value:= pArgs[I];
    end;
    var Old: TArray<string>;
    if not pFlags.TryGetValue(Tok, Old) then
      Old:= [];
    pFlags.AddOrSetValue(Tok, Old + [Value]);
    Inc(I);
  end;
  Result:= True;
end;

function FirstValue(const pFlags: TFlagValues; const pName: string): string;
begin
  var Values: TArray<string>;
  Result:= if pFlags.TryGetValue(pName, Values) and (Length(Values) > 0) then Values[0] else '';
end;

function CommandArgs: TArray<string>;
begin
  Result:= [];
  for var I:= CFirstArg to ParamCount do
    Result:= Result + [ParamStr(I)];
end;

function Refuse(const pVerb, pUsage, pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + pVerb + ': ' + pWhy);
  Writeln(ErrOutput, pUsage);
  Result:= CExitUsage;
end;

function UnknownFlag(const pError, pBad: string): Integer;
begin
  WriteCliError(CLI_ERR_UNKNOWN_FLAG, pError, CommandLineWantsJson, 'flag', pBad);
  Result:= CExitUnknownFlag;
end;

{ ---- import-tests ---- }

procedure AppendHistory(const pDbPath: string; const pStore: TTestsStore; const pCounts: TCounts);
begin
  var Line:= TJSONObject.Create;
  try
    Line.AddPair('schema', CHistorySchema);
    Line.AddPair('date', pStore.Imported);
    Line.AddPair('total', TJSONNumber.Create(pCounts.Total));
    Line.AddPair('passed', TJSONNumber.Create(pCounts.Passed));
    Line.AddPair('failed', TJSONNumber.Create(pCounts.Failed));
    Line.AddPair('errors', TJSONNumber.Create(pCounts.Errors));
    Line.AddPair('ignored', TJSONNumber.Create(pCounts.Ignored));
    Line.AddPair('failed_names', ListJson(NamesOf(pStore.Tests, True, 0)));
    TFile.AppendAllText(TestsHistoryPath(pDbPath), Line.ToJSON + sLineBreak, TEncoding.UTF8);
  finally
    Line.Free;
  end;
end;

procedure WriteImportSummary(const pDbPath: string; pAsJson: Boolean; const pFormats: TArray<string>; const pStore: TTestsStore;
  const pCounts: TCounts);
begin
  var Unmatched:= NamesOf(pStore.Tests, False, -1);
  if pAsJson then
  begin
    var O:= TJSONObject.Create;
    try
      O.AddPair('formats', ListJson(pFormats));
      O.AddPair('sidecar', TestsSidecarPath(pDbPath));
      O.AddPair('history', TestsHistoryPath(pDbPath));
      O.AddPair('counts', CountsJson(pCounts));
      O.AddPair('unmatched_count', TJSONNumber.Create(Length(Unmatched)));
      O.AddPair('unmatched_tests', ListJson(Unmatched));
      O.AddPair('failed_tests', ListJson(NamesOf(pStore.Tests, True, 0)));
      Writeln(O.ToJSON);
    finally
      O.Free;
    end;
    Exit;
  end;
  Writeln(Format('import-tests: %d test(s) read (%s) -> %s', [pCounts.Total, string.Join(', ', pFormats), TestsSidecarPath(pDbPath)]));
  Writeln(Format('passed: %d; failed: %d; errors: %d; ignored: %d', [pCounts.Passed, pCounts.Failed, pCounts.Errors, pCounts.Ignored]));
  Writeln(Format('matched to a test method of the index: %d of %d', [pCounts.Matched, pCounts.Total]));
  Writeln(Format('unmatched test(s): %d', [Length(Unmatched)]));
  for var U in Unmatched do
    Writeln('  test ' + U);
end;

function ReadResultFiles(const pFiles: TArray<string>; out pCases: TArray<TTestCaseRow>; out pFormats: TArray<string>;
  out pError: string): Boolean;
begin
  pCases:= [];
  pFormats:= [];
  pError:= '';
  for var F in pFiles do
  begin
    if not FileExists(F) then
    begin
      pError:= 'results file not found: ' + F;
      Exit(False);
    end;
    var Model: TTestImport;
    var Why: string;
    var Text: string;
    try
      Text:= TSourceFile.ReadAllText(F);
    except
      on E: Exception do
      begin
        pError:= 'cannot read ' + F + ': ' + E.Message;
        Exit(False);
      end;
    end;
    if not ParseTestResults(Text, Model, Why) then
    begin
      pError:= TPath.GetFileName(F) + ': ' + Why;
      Exit(False);
    end;
    pCases:= pCases + Model.Cases;
    var Name:= TestFormatName(Model.Format);
    if not TArray.Contains<string>(pFormats, Name) then
      pFormats:= pFormats + [Name];
  end;
  Result:= True;
end;

function ExecuteImport(const pDbPath: string; const pFiles: TArray<string>; pAsJson: Boolean): Integer;
begin
  var Cases: TArray<TTestCaseRow>;
  var Formats: TArray<string>;
  var Err: string;
  if not ReadResultFiles(pFiles, Cases, Formats, Err) then
    Exit(Refuse('import-tests', CImportUsage, Err));
  var Indexed: TArray<TIndexedTest>;
  try
    Indexed:= LoadIndexedTests(pDbPath);
  except
    on E: Exception do
      Exit(Refuse('import-tests', CImportUsage, 'cannot read index ' + pDbPath + ': ' + E.Message));
  end;
  var Store:= Default(TTestsStore);
  for var F in pFiles do
    Store.Sources:= Store.Sources + [TPath.GetFileName(F)];
  Store.Imported:= FormatDateTime(CHistoryDateFormat, Now);
  Store.Tests:= MatchTestCases(Cases, Indexed);
  if not SaveStore(pDbPath, Store, Err) then
  begin
    Writeln(ErrOutput, 'ERROR: import-tests: ' + Err);
    Exit(CExitFailure);
  end;
  var Counts:= CountsOf(Store.Tests);
  try
    AppendHistory(pDbPath, Store, Counts);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'ERROR: import-tests: cannot write ' + TestsHistoryPath(pDbPath) + ': ' + E.Message);
      Exit(CExitFailure);
    end;
  end;
  WriteImportSummary(pDbPath, pAsJson, Formats, Store, Counts);
  Result:= CExitOk;
end;

function RunImportTestsVerb: Integer;
begin
  var Flags:= TFlagValues.Create;
  try
    var Err, Bad: string;
    if not ParseFlags(CommandArgs, NamesArray(IMPORT_TESTS_FLAG_NAMES), ['--in', '--db', '--output-encoding'], Flags, Err, Bad) then
    begin
      if Bad <> '' then
        Exit(UnknownFlag(Err, Bad));
      Exit(Refuse('import-tests', CImportUsage, Err));
    end;
    if Flags.ContainsKey('--help') then
    begin
      Writeln(CImportUsage);
      Writeln(CFormatsLine);
      Exit(CExitOk);
    end;
    var Files: TArray<string>:= [];
    var Given: TArray<string>;
    if Flags.TryGetValue('--in', Given) then
      for var G in Given do
        Files:= Files + [ExpandFileName(G)];
    if Length(Files) = 0 then
      Exit(Refuse('import-tests', CImportUsage, 'give --in <results.xml>'));
    if FirstValue(Flags, '--db') = '' then
      Exit(Refuse('import-tests', CImportUsage, 'give --db <file.sqlite>'));
    Result:= ExecuteImport(ExpandFileName(FirstValue(Flags, '--db')), Files, Flags.ContainsKey('--json'));
  finally
    Flags.Free;
  end;
end;

{ ---- tests ---- }

type
  TTestsOptions = record
    DbPath: string;
    AsJson: Boolean;
    FailedOnly: Boolean;
    Slowest: Integer;
    NotRun: Boolean;
    FailOnFailed: Boolean;
  end;

function SecondsText(pSeconds: Double): string;
begin
  Result:= FormatFloat('0.000', pSeconds);
end;

function PlaceText(const pTest: TStoredTest): string;
begin
  Result:= if pTest.Matched then pTest.FilePath + ':' + IntToStr(pTest.Line) else '(not in the index)';
end;

{ The rows to list: failed only, or the slowest N, or all; slowest first for --slowest. }
function SelectRows(const pStore: TTestsStore; const pOpts: TTestsOptions): TArray<TStoredTest>;
begin
  Result:= [];
  for var T in pStore.Tests do
    if (not pOpts.FailedOnly) or IsBad(T.Row.Outcome) then
      Result:= Result + [T];
  if pOpts.Slowest > 0 then
  begin
    TArray.Sort<TStoredTest>(Result, TComparer<TStoredTest>.Construct(
      function(const pLeft, pRight: TStoredTest): Integer
      begin
        Result:= TComparer<Double>.Default.Compare(pRight.Row.Seconds, pLeft.Row.Seconds);
        if Result = 0 then
          Result:= CompareStr(DisplayName(pLeft.Row), DisplayName(pRight.Row));
      end));
    if Length(Result) > pOpts.Slowest then
      SetLength(Result, pOpts.Slowest);
  end;
end;

function RowJson(const pTest: TStoredTest): TJSONObject;
begin
  Result:= StoredToJson(pTest);
  Result.AddPair('name', DisplayName(pTest.Row));
end;

procedure WriteTestsJson(const pStore: TTestsStore; const pRows: TArray<TStoredTest>;
  const pNotRun: TArray<TIndexedTest>; pWantNotRun: Boolean);
begin
  var O:= TJSONObject.Create;
  try
    O.AddPair('imported', pStore.Imported);
    O.AddPair('counts', CountsJson(CountsOf(pStore.Tests)));
    var Rows:= TJSONArray.Create;
    for var R in pRows do
      Rows.AddElement(RowJson(R));
    O.AddPair('tests', Rows);
    if pWantNotRun then
    begin
      var NotRun:= TJSONArray.Create;
      for var N in pNotRun do
      begin
        var Item:= TJSONObject.Create;
        Item.AddPair('name', IndexedName(N));
        Item.AddPair('file', N.FilePath);
        Item.AddPair('line', TJSONNumber.Create(N.Line));
        NotRun.AddElement(Item);
      end;
      O.AddPair('not_run', NotRun);
      O.AddPair('not_run_count', TJSONNumber.Create(Length(pNotRun)));
    end;
    Writeln(O.ToJSON);
  finally
    O.Free;
  end;
end;

procedure WriteTestsText(const pStore: TTestsStore; const pRows: TArray<TStoredTest>;
  const pNotRun: TArray<TIndexedTest>; pWantNotRun: Boolean);
begin
  var C:= CountsOf(pStore.Tests);
  Writeln(Format('tests: %d imported %s: passed %d, failed %d, errors %d, ignored %d', [C.Total, pStore.Imported, C.Passed, C.Failed,
    C.Errors, C.Ignored]));
  for var R in pRows do
  begin
    Writeln(Format('  %-8s %ss  %s  %s', [UpperCase(OutcomeName(R.Row.Outcome)), SecondsText(R.Row.Seconds), DisplayName(R.Row), PlaceText(R)]));
    if IsBad(R.Row.Outcome) and (R.Row.Message <> '') then
      Writeln('           ' + R.Row.Message);
  end;
  if pWantNotRun then
  begin
    Writeln(Format('not run: %d [Test] method(s) of the index have no result', [Length(pNotRun)]));
    for var N in pNotRun do
      Writeln(Format('  not-run %s  %s:%d', [IndexedName(N), N.FilePath, N.Line]));
  end;
end;

function ExecuteTests(const pOpts: TTestsOptions): Integer;
begin
  var Store: TTestsStore;
  if not LoadStore(pOpts.DbPath, Store) then
    Exit(Refuse('tests', CTestsUsage, CNoImport));
  var NotRun: TArray<TIndexedTest>:= [];
  if pOpts.NotRun then
    try
      NotRun:= NotRunTests(Store.Tests, LoadIndexedTests(pOpts.DbPath));
    except
      on E: Exception do
        Exit(Refuse('tests', CTestsUsage, 'cannot read index ' + pOpts.DbPath + ': ' + E.Message));
    end;
  var Rows: TArray<TStoredTest>:= [];
  if pOpts.FailedOnly or (pOpts.Slowest > 0) or not pOpts.NotRun then
    Rows:= SelectRows(Store, pOpts);
  if pOpts.AsJson then
    WriteTestsJson(Store, Rows, NotRun, pOpts.NotRun)
  else
    WriteTestsText(Store, Rows, NotRun, pOpts.NotRun);
  var Counts:= CountsOf(Store.Tests);
  Result:= if pOpts.FailOnFailed and (Counts.Failed + Counts.Errors > 0) then CExitFailure else CExitOk;
end;

function RunTestsVerb: Integer;
begin
  var Flags:= TFlagValues.Create;
  try
    var Err, Bad: string;
    if not ParseFlags(CommandArgs, NamesArray(TESTS_FLAG_NAMES), ['--db', '--slowest', '--output-encoding'], Flags, Err, Bad) then
    begin
      if Bad <> '' then
        Exit(UnknownFlag(Err, Bad));
      Exit(Refuse('tests', CTestsUsage, Err));
    end;
    if Flags.ContainsKey('--help') then
    begin
      Writeln(CTestsUsage);
      Exit(CExitOk);
    end;
    var Opts:= Default(TTestsOptions);
    Opts.DbPath:= FirstValue(Flags, '--db');
    if Opts.DbPath = '' then
      Exit(Refuse('tests', CTestsUsage, 'give --db <file.sqlite>'));
    Opts.DbPath:= ExpandFileName(Opts.DbPath);
    Opts.AsJson:= Flags.ContainsKey('--json');
    Opts.FailedOnly:= Flags.ContainsKey('--failed');
    Opts.NotRun:= Flags.ContainsKey('--not-run');
    Opts.FailOnFailed:= Flags.ContainsKey('--fail-on-failed');
    if Flags.ContainsKey('--slowest') then
    begin
      Opts.Slowest:= StrToIntDef(FirstValue(Flags, '--slowest'), 0);
      if Opts.Slowest <= 0 then
        Exit(Refuse('tests', CTestsUsage, '--slowest needs a whole number above 0'));
    end;
    Result:= ExecuteTests(Opts);
  finally
    Flags.Free;
  end;
end;

end.
