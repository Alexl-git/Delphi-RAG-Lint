unit DLT.V250chartsdir25.ChartsDir;

/// <summary>2.5 CHARTSDIR25 (found by COMPAREFIXTURE25). (1) report-pairs.json: the engine read the %APPDATA% copy
/// FIRST and the copy shipped with it (charts\report-pairs.json beside the scripts folder) second, so a stale per-user
/// copy silently beat the shipped one; Ask-Report.ps1 had the same order but ignored DRAGLINT_CHARTS_DIR, so an engine
/// outside the repo and the script gave different refusal texts. One order now, in both: an explicit scripts path, else
/// DRAGLINT_CHARTS_DIR, else the layout beside the exe -- that charts home's report-pairs.json when it exists; else the
/// %APPDATA% copy; else the path a user is told to create. (2) A "crosses-boundary" answer with no rows prints
/// "(no anchored result rows -- open [bundle]\index.html)"; the bundle path differs on every run, so two identical
/// empty answers always compared as different. The path is no part of the comparison key now.</summary>
/// <remarks>Category v250chartsdir25. In-process: the PROCESS environment (APPDATA, DRAGLINT_CHARTS_DIR) is pointed at a
/// scratch folder per test and restored after it; the real %APPDATA% folder is never read or written.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The report-pairs.json lookup order and the empty crosses-boundary compare.</summary>
  [TestFixture]
  [Category('v250chartsdir25')]
  TDLV250ChartsDirTest = class
  strict private
    FWork: string;
    FSavedAppData: string;
    FSavedChartsDir: string;
    function MakeCharts(const pName: string; pWithPairs: Boolean): string;
    function MakeAppData(pWithPairs: Boolean): string;
  public
    /// <summary>Creates the scratch folder and remembers the two environment variables.</summary>
    [Setup] procedure Setup;
    /// <summary>Restores the environment and drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>RED on 2.4: a stale %APPDATA% report-pairs.json beats the charts home's shipped copy.</summary>
    [Test] procedure StaleAppDataDoesNotBeatShippedCopy;
    /// <summary>Control: with no shipped copy the %APPDATA% copy is still used.</summary>
    [Test] procedure AppDataUsedWhenNoShippedCopy;
    /// <summary>Control: with neither file, the %APPDATA% path (where a user is told to create it) comes back.</summary>
    [Test] procedure NeitherCopyNamesAppDataPath;
    /// <summary>Control: DRAGLINT_CHARTS_DIR picks the charts home; a second charts folder is not used.</summary>
    [Test] procedure ChartsDirOverrideWins;
    /// <summary>Control: an explicit scripts path beats DRAGLINT_CHARTS_DIR.</summary>
    [Test] procedure ExplicitScriptsPathBeatsEnvironment;
    /// <summary>RED on 2.4: two empty crosses-boundary answers that differ only in the bundle path compare equal.</summary>
    [Test] procedure EmptyCrossesBoundaryComparesEqual;
    /// <summary>Control: an empty answer against one with a row is still a difference.</summary>
    [Test] procedure EmptyVersusRowIsDifference;
    /// <summary>Control: two answers with different rows are still a difference (the bundle path leaves the key only).</summary>
    [Test] procedure DifferentRowsAreDifference;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.WorkDir,
  DRagLint.Charts.Pairs,
  DRagLint.Charts.Diff,
  DRagLint.Charts.Adapter.Text;

const
  ENV_APPDATA = 'APPDATA';
  ENV_CHARTS_DIR = 'DRAGLINT_CHARTS_DIR';
  PAIRS_NAME = 'report-pairs.json';
  PAIRS_BODY = '[]';

function Differs(const pOld, pNew: string): Boolean;
begin
  var Eq, Del, Ins: Integer;
  Result:= CountEdits(MyersDiff(ReportItems(pOld), ReportItems(pNew)), Eq, Del, Ins);
end;

function Report(const pBundle: string; const pRows: TArray<string>): string;
begin
  Result:= 'Who crosses the boundary (drag-lint report crosses-boundary) for Foo.Bar, engine 2.4.0.' + #13#10 +
    'BUNDLE ' + pBundle + #13#10 + '  TARGET Foo.Bar @Foo.pas:10' + #13#10;
  if Length(pRows) = 0 then
    Result:= Result + '  (no anchored result rows -- open ' + pBundle + '\index.html)' + #13#10
  else
    Result:= Result + '  ' + string.Join(#13#10 + '  ', pRows) + #13#10;
end;

procedure TDLV250ChartsDirTest.Setup;
begin
  FWork:= TDLWorkDir.New('chartsdir25');
  FSavedAppData:= GetEnvironmentVariable(ENV_APPDATA);
  FSavedChartsDir:= GetEnvironmentVariable(ENV_CHARTS_DIR);
end;

procedure TDLV250ChartsDirTest.TearDown;
begin
  SetEnvironmentVariable(PChar(ENV_APPDATA), PChar(FSavedAppData));
  if FSavedChartsDir = '' then
    SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), nil)
  else
    SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), PChar(FSavedChartsDir));
  TDLWorkDir.Drop(FWork);
end;

{ A charts home <work>\<name>\charts with its scripts folder src; returns the scripts folder. }
function TDLV250ChartsDirTest.MakeCharts(const pName: string; pWithPairs: Boolean): string;
begin
  var Root:= TPath.Combine(TPath.Combine(FWork, pName), 'charts');
  Result:= TPath.Combine(Root, 'src');
  TDirectory.CreateDirectory(Result);
  if pWithPairs then
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Root, PAIRS_NAME), PAIRS_BODY);
end;

{ A scratch %APPDATA%; the process environment points at it. }
function TDLV250ChartsDirTest.MakeAppData(pWithPairs: Boolean): string;
begin
  Result:= TPath.Combine(FWork, 'appdata');
  TDirectory.CreateDirectory(TPath.Combine(Result, 'drag-lint'));
  if pWithPairs then
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(TPath.Combine(Result, 'drag-lint'), PAIRS_NAME), PAIRS_BODY);
  SetEnvironmentVariable(PChar(ENV_APPDATA), PChar(Result));
end;

procedure TDLV250ChartsDirTest.StaleAppDataDoesNotBeatShippedCopy;
begin
  var App:= MakeAppData(True);
  var Scripts:= MakeCharts('shipped', True);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), PChar(Scripts));
  Assert.AreEqual(TPath.Combine(ExtractFileDir(Scripts), PAIRS_NAME), ResolveReportPairsFile,
    'the copy shipped in the charts home wins over the stale %APPDATA% copy ' + App);
end;

procedure TDLV250ChartsDirTest.AppDataUsedWhenNoShippedCopy;
begin
  var App:= MakeAppData(True);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), PChar(MakeCharts('shipped', False)));
  Assert.AreEqual(TPath.Combine(TPath.Combine(App, 'drag-lint'), PAIRS_NAME), ResolveReportPairsFile);
end;

procedure TDLV250ChartsDirTest.NeitherCopyNamesAppDataPath;
begin
  var App:= MakeAppData(False);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), PChar(MakeCharts('shipped', False)));
  Assert.AreEqual(TPath.Combine(TPath.Combine(App, 'drag-lint'), PAIRS_NAME), ResolveReportPairsFile);
end;

procedure TDLV250ChartsDirTest.ChartsDirOverrideWins;
begin
  MakeAppData(True);
  var Other:= MakeCharts('other', True);
  var Chosen:= MakeCharts('chosen', True);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), PChar(Chosen));
  var Got:= ResolveReportPairsFile;
  Assert.AreEqual(TPath.Combine(ExtractFileDir(Chosen), PAIRS_NAME), Got, 'DRAGLINT_CHARTS_DIR names the charts home');
  Assert.AreNotEqual(TPath.Combine(ExtractFileDir(Other), PAIRS_NAME), Got);
end;

procedure TDLV250ChartsDirTest.ExplicitScriptsPathBeatsEnvironment;
begin
  MakeAppData(True);
  var FromEnv:= MakeCharts('fromenv', True);
  var Explicit:= MakeCharts('explicit', True);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), PChar(FromEnv));
  Assert.AreEqual(TPath.Combine(ExtractFileDir(Explicit), PAIRS_NAME), ResolveReportPairsFile(Explicit));
end;

procedure TDLV250ChartsDirTest.EmptyCrossesBoundaryComparesEqual;
begin
  Assert.IsFalse(Differs(Report('run1\bundle', []), Report('run2\other-bundle', [])),
    'identical empty answers differ only in the bundle path');
end;

procedure TDLV250ChartsDirTest.EmptyVersusRowIsDifference;
begin
  Assert.IsTrue(Differs(Report('run1\bundle', []), Report('run2\bundle', ['TFoo.Run @Foo.pas:12'])));
end;

procedure TDLV250ChartsDirTest.DifferentRowsAreDifference;
begin
  Assert.IsTrue(Differs(Report('run1\bundle', ['TFoo.Run @Foo.pas:12']), Report('run1\bundle', ['TFoo.Stop @Foo.pas:30'])));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250ChartsDirTest);

end.
