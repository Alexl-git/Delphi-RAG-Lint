unit DLT.V210testverb.Verbs;

/// <summary>`import-tests` and `tests` on a small test unit, its result file, and a [Test] method nobody registered.</summary>
/// <remarks>Fixtures in tests\fixtures\v210testverb and v210testread. Category v210testverb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>Verb tests.</summary>
  [TestFixture]
  [Category('v210testverb')]
  TDLV210TestVerbTest = class
  strict private
    FFx: TT4e7Fx;
    function Import(const pFixtureFile: string): TC4Res;
    function Tests(const pArgs: array of string): TC4Res;
    function Sidecar: string;
  public
    /// <summary>Makes the scratch folder and indexes the test unit.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>6 results, 5 matched to a [Test] method (Sum(1,2) and Sum(3,4) both to Sum), Ghost listed as unmatched; the index file is not changed.</summary>
    [Test] procedure ImportMatchesAndListsUnmatched;
    /// <summary>The [Test] method Forgotten has no result row: it, and only it, is listed under --not-run.</summary>
    [Test] procedure NotRunListsTheUnregisteredTest;
    /// <summary>--failed lists the failing test with message and file:line; --fail-on-failed exits 1; an all-passed import exits 0 with it.</summary>
    [Test] procedure FailedAndExitCodes;
    /// <summary>--slowest 1 names the slowest test; the second import replaces the sidecar but adds a second history line with the failed names.</summary>
    [Test] procedure SlowestAndHistory;
    /// <summary>Machine, user and domain of the result file occur in neither the sidecar nor the history; an unknown root is refused by name; no import yet, and an unknown flag, have their own exit codes.</summary>
    [Test] procedure PrivacyRefusalsAndExitCodes;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

const
  FIXTURES = 'tests\fixtures\v210testverb\';
  EXIT_FAILED = 1;
  EXIT_REFUSED = 2;
  EXIT_UNKNOWN_FLAG = 3;
  MATCHED_OF_SIX = 5;
  TESTS_OF_SIX = 6;

procedure TDLV210TestVerbTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210testverb');
  FFx.Put('src\DLT.Calc.pas', TFile.ReadAllText(TDLPaths.Repo(FIXTURES + 'src\DLT.Calc.pas')));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index of the test unit');
end;

procedure TDLV210TestVerbTest.TearDown;
begin
  FFx.Free;
end;

function TDLV210TestVerbTest.Import(const pFixtureFile: string): TC4Res;
begin
  Result:= FFx.Run(['import-tests', '--in', pFixtureFile, '--db', FFx.Db, '--json']);
end;

function TDLV210TestVerbTest.Tests(const pArgs: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['tests', '--db', FFx.Db];
  for var A in pArgs do
    Args:= Args + [A];
  Result:= FFx.Run(Args);
end;

function TDLV210TestVerbTest.Sidecar: string;
begin
  Result:= FFx.Db + '.tests.json';
end;

procedure TDLV210TestVerbTest.ImportMatchesAndListsUnmatched;
begin
  var Before: TBytes:= TFile.ReadAllBytes(FFx.Db);
  var R: TC4Res:= Import(TDLPaths.Repo(FIXTURES + 'results.xml'));
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsNotNull(R.J, R.Out);
  Assert.AreEqual(TESTS_OF_SIX, R.J.GetValue<Integer>('counts.total', -1), R.Out);
  Assert.AreEqual(MATCHED_OF_SIX, R.J.GetValue<Integer>('counts.matched', -1), 'matched: ' + R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('unmatched_count', -1), R.Out);
  Assert.Contains(R.Out, 'DLT.Calc.TCalcTests.Ghost');
  Assert.AreEqual(1, R.J.GetValue<Integer>('counts.failed', -1), R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('counts.ignored', -1), R.Out);
  Assert.IsTrue(TFile.Exists(Sidecar), 'sidecar written');
  Assert.IsTrue(TFile.Exists(FFx.Db + '.tests.jsonl'), 'history written');
  var After: TBytes:= TFile.ReadAllBytes(FFx.Db);
  Assert.AreEqual(Integer(Length(Before)), Integer(Length(After)), 'the index file is not changed (size)');
  Assert.IsTrue(CompareMem(@Before[0], @After[0], Length(Before)), 'the index file is not changed (bytes)');
end;

procedure TDLV210TestVerbTest.NotRunListsTheUnregisteredTest;
begin
  Assert.AreEqual(0, Import(TDLPaths.Repo(FIXTURES + 'results.xml')).Code, 'import');
  var R: TC4Res:= Tests(['--not-run', '--json']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('not_run_count', -1), 'exactly one: ' + R.Out);
  Assert.Contains(R.Out, 'DLT.Calc.TCalcTests.Forgotten');
  Assert.IsFalse(R.Out.Contains('DLT.Calc.TCalcTests.AddWorks'), 'a registered test is not listed as not run: ' + R.Out);
  { positive control: with a result for Forgotten the list is empty }
  var Extra: string:= TFile.ReadAllText(TDLPaths.Repo(FIXTURES + 'results.xml')).Replace('DLT.Calc.TCalcTests.Ghost', 'DLT.Calc.TCalcTests.Forgotten');
  FFx.Put('with-forgotten.xml', Extra);
  Assert.AreEqual(0, Import(FFx.P('with-forgotten.xml')).Code, 'second import');
  R:= Tests(['--not-run', '--json']);
  Assert.AreEqual(0, R.J.GetValue<Integer>('not_run_count', -1), 'nothing left to list: ' + R.Out);
end;

procedure TDLV210TestVerbTest.FailedAndExitCodes;
begin
  Assert.AreEqual(0, Import(TDLPaths.Repo(FIXTURES + 'results.xml')).Code, 'import');
  var R: TC4Res:= Tests(['--failed']);
  Assert.AreEqual(0, R.Code, 'without --fail-on-failed: ' + R.Out);
  Assert.Contains(R.Out, 'DLT.Calc.TCalcTests.DivideByZero');
  Assert.Contains(R.Out, 'Expected 1 but was 2');
  Assert.Contains(R.Out, 'DLT.Calc.pas:');
  Assert.IsFalse(R.Out.Contains('AddWorks'), '--failed lists no passed test: ' + R.Out);
  Assert.AreEqual(EXIT_FAILED, Tests(['--failed', '--fail-on-failed']).Code, 'a failed test with --fail-on-failed');
  Assert.AreEqual(0, Import(TDLPaths.Repo(FIXTURES + 'allpassed.xml')).Code, 'second import');
  Assert.AreEqual(0, Tests(['--fail-on-failed']).Code, 'positive control: all passed exits 0');
end;

procedure TDLV210TestVerbTest.SlowestAndHistory;
begin
  Assert.AreEqual(0, Import(TDLPaths.Repo(FIXTURES + 'results.xml')).Code, 'import');
  var R: TC4Res:= Tests(['--slowest', '1', '--json']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(1, Integer(R.J.GetValue<TJSONArray>('tests').Count), R.Out);
  Assert.Contains(R.Out, 'Sum(1,2)');
  Assert.AreEqual(0, Import(TDLPaths.Repo(FIXTURES + 'allpassed.xml')).Code, 'second import');
  var History: TArray<string>:= TFile.ReadAllLines(FFx.Db + '.tests.jsonl');
  Assert.AreEqual(2, Integer(Length(History)), 'one summary line per import');
  Assert.Contains(History[0], 'DivideByZero');
  Assert.IsFalse(History[1].Contains('DivideByZero'), 'the second run had no failure: ' + History[1]);
  Assert.IsFalse(TFile.ReadAllText(Sidecar).Contains('Ghost'), 'the sidecar holds the last import only');
end;

procedure TDLV210TestVerbTest.PrivacyRefusalsAndExitCodes;
begin
  Assert.AreEqual(EXIT_REFUSED, Tests(['--failed']).Code, 'no import yet');
  Assert.AreEqual(0, Import(TDLPaths.Repo(FIXTURES + 'results.xml')).Code, 'import');
  for var Secret in ['SECRETHOST', 'SECRETUSER', 'SECRETDOM'] do
  begin
    Assert.IsFalse(TFile.ReadAllText(Sidecar).Contains(Secret), Secret + ' in the sidecar');
    Assert.IsFalse(TFile.ReadAllText(FFx.Db + '.tests.jsonl').Contains(Secret), Secret + ' in the history');
  end;
  var R: TC4Res:= Import(TDLPaths.Repo('tests\fixtures\v210testread\unknown-root.xml'));
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.Contains(R.Out, 'unknown-root.xml');
  R:= FFx.Run(['tests', '--db', FFx.Db, '--nonsense']);
  Assert.AreEqual(EXIT_UNKNOWN_FLAG, R.Code, R.Out);
  R:= FFx.Run(['import-tests', '--db', FFx.Db]);
  Assert.AreEqual(EXIT_REFUSED, R.Code, 'no --in: ' + R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210TestVerbTest);

end.