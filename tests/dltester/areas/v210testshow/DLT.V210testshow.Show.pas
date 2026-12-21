unit DLT.V210testshow.Show;

/// <summary>Where imported coverage and test results show up: ask risk (with --coverage-db), ask tested-by, context.</summary>
/// <remarks>Fixtures in tests\fixtures\v210testshow. Category v210testshow. Rules under test: a number without its date is not shown; a missing import shows nothing, not 0 %.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>Show tests.</summary>
  [TestFixture]
  [Category('v210testshow')]
  TDLV210TestShowTest = class
  strict private
    FFx: TT4e7Fx;
    function Today: string;
    procedure ImportBoth(const pDb: string);
    function OutDot(const pSub: string): string;
    function AskDot(const pSub: string; const pArgs: array of string): string;
  public
    /// <summary>Makes the scratch folder and indexes the shop and its tests.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Pure rules: no date = no text; no counted line = no text (not 0 %); a real 0 % with a date is shown.</summary>
    [Test] procedure DateAndNoDataRules;
    /// <summary>ask risk names the date of the coverage and the last test result; positive control of the next test.</summary>
    [Test] procedure RiskShowsDatedCoverageAndTestResult;
    /// <summary>ask risk with no import shows neither a coverage date nor a test result.</summary>
    [Test] procedure RiskWithoutImportShowsNothing;
    /// <summary>--coverage-db: a production index takes the coverage of the test project index; without the flag the routines have no data.</summary>
    [Test] procedure RiskCoverageDbReadsTheOtherSidecar;
    /// <summary>ask tested-by: the failing test is marked failed with the import date, the passing one passed; no import marks nothing.</summary>
    [Test] procedure TestedByMarksOutcomes;
    /// <summary>context adds one line with the coverage and the last test result, both dated; with no import it adds none.</summary>
    [Test] procedure ContextLineIsDatedAndAbsentWithoutImport;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Charts.TestShow,
  DLT.Paths;

const
  FIXTURES = 'tests\fixtures\v210testshow\';
  FAILED_RED = '#B91C1C';

procedure TDLV210TestShowTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210testshow');
  FFx.Put('src\DLT.Shop.pas', TFile.ReadAllText(TDLPaths.Repo(FIXTURES + 'src\DLT.Shop.pas')));
  FFx.Put('src\DLT.ShopTests.pas', TFile.ReadAllText(TDLPaths.Repo(FIXTURES + 'src\DLT.ShopTests.pas')));
  FFx.Put('prod\DLT.Shop.pas', TFile.ReadAllText(TDLPaths.Repo(FIXTURES + 'src\DLT.Shop.pas')));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index of shop + tests');
end;

procedure TDLV210TestShowTest.TearDown;
begin
  FFx.Free;
end;

function TDLV210TestShowTest.Today: string;
begin
  Result:= FormatDateTime('yyyy"-"mm"-"dd', Now);
end;

procedure TDLV210TestShowTest.ImportBoth(const pDb: string);
begin
  Assert.AreEqual(0, FFx.Run(['import-coverage', '--in', TDLPaths.Repo(FIXTURES + 'coverage.xml'), '--db', pDb]).Code, 'import-coverage');
  Assert.AreEqual(0, FFx.Run(['import-tests', '--in', TDLPaths.Repo(FIXTURES + 'results.xml'), '--db', pDb]).Code, 'import-tests');
end;

function TDLV210TestShowTest.OutDot(const pSub: string): string;
begin
  Result:= '';
  for var F in TDirectory.GetFiles(FFx.P(pSub), '*.dot', TSearchOption.soAllDirectories) do
    Result:= Result + TFile.ReadAllText(F);
  Assert.IsTrue(Result <> '', 'a .dot file was written under ' + pSub);
end;

function TDLV210TestShowTest.AskDot(const pSub: string; const pArgs: array of string): string;
begin
  var Args: TArray<string>:= ['ask'];
  for var A in pArgs do
    Args:= Args + [A];
  Args:= Args + ['--plain', '--out-root', FFx.P(pSub)];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, 'ask: ' + R.Out);
  Result:= OutDot(pSub);
end;

procedure TDLV210TestShowTest.DateAndNoDataRules;
begin
  Assert.AreEqual('2026-12-19', ShowDate('2026-12-19T10:00:00'));
  Assert.AreEqual('', ShowDate(''));
  Assert.AreEqual('', ShowDate('garbage'));
  Assert.AreEqual('coverage 75 % (2026-12-19)', CoverageText(3, 4, '2026-12-19'));
  Assert.AreEqual('', CoverageText(3, 4, ''), 'a number without its date is not shown');
  Assert.AreEqual('', CoverageText(0, 0, '2026-12-19'), 'no counted line: nothing, not 0 %');
  Assert.AreEqual('coverage 0 % (2026-12-19)', CoverageText(0, 4, '2026-12-19'), 'a measured 0 % is shown');
  Assert.AreEqual('last test result 3 passed, 1 failed (2026-12-19)', TestResultText(3, 1, 4, '2026-12-19'));
  Assert.AreEqual('', TestResultText(3, 1, 4, ''));
  Assert.AreEqual('', TestResultText(0, 0, 0, '2026-12-19'), 'an empty import shows nothing');
  Assert.AreEqual('failed 2026-12-19', OutcomeNote('failed', '2026-12-19'));
  Assert.AreEqual('', OutcomeNote('failed', ''));
  Assert.AreEqual('', OutcomeNote('', '2026-12-19'), 'a test without a row stays grey');
end;

procedure TDLV210TestShowTest.RiskShowsDatedCoverageAndTestResult;
begin
  ImportBoth(FFx.Db);
  var Dot: string:= AskDot('risk', ['risk', '--target', 'project', '--db', FFx.Db]);
  Assert.Contains(Dot, 'coverage imported ' + Today);
  Assert.Contains(Dot, 'last test result 1 passed, 1 failed (' + Today + ')');
end;

procedure TDLV210TestShowTest.RiskWithoutImportShowsNothing;
begin
  var Dot: string:= AskDot('risk', ['risk', '--target', 'project', '--db', FFx.Db]);
  Assert.IsFalse(Dot.Contains('imported 20'), 'no coverage date without an import: ' + Dot);
  Assert.IsFalse(Dot.Contains('last test result'), 'no test result without an import: ' + Dot);
end;

procedure TDLV210TestShowTest.RiskCoverageDbReadsTheOtherSidecar;
begin
  var Prod: string:= FFx.P('prod.sqlite');
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('prod'), '--db', Prod]).Code, 'index of the production unit');
  ImportBoth(FFx.Db);
  AskDot('without', ['risk', '--target', 'project', '--db', Prod]);
  var Without: string:= TFile.ReadAllText(TDirectory.GetFiles(FFx.P('without'), 'risk.csv', TSearchOption.soAllDirectories)[0]);
  Assert.Contains(Without, 'false', 'positive control: without --coverage-db the production routines have no data');
  AskDot('with', ['risk', '--target', 'project', '--db', Prod, '--coverage-db', FFx.Db]);
  var WithCov: string:= TFile.ReadAllText(TDirectory.GetFiles(FFx.P('with'), 'risk.csv', TSearchOption.soAllDirectories)[0]);
  Assert.Contains(WithCov, 'true', 'with --coverage-db the routines have data: ' + WithCov);
  Assert.IsFalse(WithCov.Contains('false'), 'both routines matched: ' + WithCov);
end;

procedure TDLV210TestShowTest.TestedByMarksOutcomes;
begin
  var Bare: string:= AskDot('bare', ['tested-by', '--target', 'DLT.Shop.TShop.Refund', '--db', FFx.Db]);
  Assert.IsFalse(Bare.Contains('failed 20') or Bare.Contains('passed 20'), 'no import marks nothing: ' + Bare);
  Assert.IsFalse(Bare.Contains(FAILED_RED), 'no import colours nothing');
  ImportBoth(FFx.Db);
  var Refund: string:= AskDot('refund', ['tested-by', '--target', 'DLT.Shop.TShop.Refund', '--db', FFx.Db]);
  Assert.Contains(Refund, 'failed ' + Today);
  Assert.Contains(Refund, FAILED_RED);
  var Total: string:= AskDot('total', ['tested-by', '--target', 'DLT.Shop.TShop.Total', '--db', FFx.Db]);
  Assert.Contains(Total, 'passed ' + Today);
  Assert.IsFalse(Total.Contains(FAILED_RED), 'a passing fixture is not red');
end;

procedure TDLV210TestShowTest.ContextLineIsDatedAndAbsentWithoutImport;
begin
  var Bare: TC4Res:= FFx.Run(['context', '--task', 'modify DLT.Shop.TShop.Refund', '--db', FFx.Db]);
  Assert.AreEqual(0, Bare.Code, Bare.Out);
  Assert.IsFalse(Bare.Out.Contains('last test result'), 'no import, no test line');
  Assert.IsFalse(Bare.Out.Contains('coverage 50'), 'no import, no coverage line');
  ImportBoth(FFx.Db);
  var R: TC4Res:= FFx.Run(['context', '--task', 'modify DLT.Shop.TShop.Refund', '--db', FFx.Db]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'coverage 50 % (' + Today + ')');
  Assert.Contains(R.Out, 'last test result 1 passed, 1 failed (' + Today + ')');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210TestShowTest);

end.
