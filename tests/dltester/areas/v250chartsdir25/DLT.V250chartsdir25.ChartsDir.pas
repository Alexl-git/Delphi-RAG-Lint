unit DLT.V250chartsdir25.ChartsDir;

/// <summary>2.5 CHARTSDIR25 (found by COMPAREFIXTURE25). (1) report-pairs.json: the engine and Ask-Report.ps1 looked in
/// different places -- the script ignored DRAGLINT_CHARTS_DIR -- so refusal texts differed. One order now, in both,
/// after --pairs-file: report-pairs.json in the charts home DRAGLINT_CHARTS_DIR names (explicit override); the user's
/// %APPDATA%\drag-lint\report-pairs.json (pairs are user data, the installer ships only the .example.json); the copy in
/// the charts home (scripts path, else the layout beside the exe); else the %APPDATA% path. (2) A "crosses-boundary"
/// answer with no rows prints "(no anchored result rows -- open [bundle]\index.html)"; the bundle path differs on
/// every run, so two identical empty answers always compared as different. The path is no part of the key now.</summary>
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
    function ScriptPick(const pScripts: string): string;
  public
    /// <summary>Creates the scratch folder and remembers the two environment variables.</summary>
    [Setup] procedure Setup;
    /// <summary>Restores the environment and drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>RED on 441274ffd: a user's own %APPDATA% file beats the charts-home copy.</summary>
    [Test] procedure UserFileBeatsChartsHomeCopy;
    /// <summary>Control: with no user file the charts-home copy is used.</summary>
    [Test] procedure ChartsHomeCopyUsedWhenNoUserFile;
    /// <summary>Control: with neither file, the %APPDATA% path (where a user is told to create it) comes back.</summary>
    [Test] procedure NeitherCopyNamesAppDataPath;
    /// <summary>DRAGLINT_CHARTS_DIR's copy beats the user file, and a charts home named by a script path does not.</summary>
    [Test] procedure ChartsDirOverrideBeatsUserFile;
    /// <summary>Control: DRAGLINT_CHARTS_DIR naming a charts home without the file falls through to the user file.</summary>
    [Test] procedure ChartsDirWithoutFileFallsToUserFile;
    /// <summary>The engine and Ask-Report.ps1 (Resolve-ReportPairsFile) pick the same file in all four cases.</summary>
    [Test] procedure EngineAndScriptPickTheSameFile;    /// <summary>RED on 2.4: two empty crosses-boundary answers that differ only in the bundle path compare equal.</summary>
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
  DLT.Paths,
  DLT.Process,
  DRagLint.Charts.Pairs,
  DRagLint.Charts.Diff,
  DRagLint.Charts.Adapter.Text;

const
  ENV_APPDATA = 'APPDATA';
  ENV_CHARTS_DIR = 'DRAGLINT_CHARTS_DIR';
  PAIRS_NAME = 'report-pairs.json';
  PAIRS_BODY = '[]';
  PWSH_TIMEOUT_MS = 60000;

function Differs(const pOld, pNew: string): Boolean;
begin
  var Eq, Del, Ins: Integer;
  Result:= CountEdits(MyersDiff(ReportItems(pOld), ReportItems(pNew)), Eq, Del, Ins);
end;

function Report(const pBundle: string; const pRows: TArray<string>): string;
begin
  var Rows:= if Length(pRows) = 0 then '(no anchored result rows -- open ' + pBundle + '\index.html)'
    else string.Join(#13#10 + '  ', pRows);
  Result:= 'Who crosses the boundary (drag-lint report crosses-boundary) for Foo.Bar, engine 2.4.0.' + #13#10 +
    'BUNDLE ' + pBundle + #13#10 + '  TARGET Foo.Bar @Foo.pas:10' + #13#10 + '  ' + Rows + #13#10;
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

procedure TDLV250ChartsDirTest.UserFileBeatsChartsHomeCopy;
begin
  var App:= MakeAppData(True);
  var Scripts:= MakeCharts('home', True);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), nil);
  Assert.AreEqual(TPath.Combine(TPath.Combine(App, 'drag-lint'), PAIRS_NAME), ResolveReportPairsFile(Scripts));
end;

procedure TDLV250ChartsDirTest.ChartsHomeCopyUsedWhenNoUserFile;
begin
  MakeAppData(False);
  var Scripts:= MakeCharts('home', True);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), nil);
  Assert.AreEqual(TPath.Combine(ExtractFileDir(Scripts), PAIRS_NAME), ResolveReportPairsFile(Scripts));
end;

procedure TDLV250ChartsDirTest.NeitherCopyNamesAppDataPath;
begin
  var App:= MakeAppData(False);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), nil);
  Assert.AreEqual(TPath.Combine(TPath.Combine(App, 'drag-lint'), PAIRS_NAME), ResolveReportPairsFile(MakeCharts('home', False)));
end;

procedure TDLV250ChartsDirTest.ChartsDirOverrideBeatsUserFile;
begin
  MakeAppData(True);
  var Other:= MakeCharts('other', True);
  var Chosen:= MakeCharts('chosen', True);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), PChar(Chosen));
  Assert.AreEqual(TPath.Combine(ExtractFileDir(Chosen), PAIRS_NAME), ResolveReportPairsFile(Other),
    'DRAGLINT_CHARTS_DIR names the charts home and beats the user file and the script path');
end;

procedure TDLV250ChartsDirTest.ChartsDirWithoutFileFallsToUserFile;
begin
  var App:= MakeAppData(True);
  SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), PChar(MakeCharts('empty', False)));
  Assert.AreEqual(TPath.Combine(TPath.Combine(App, 'drag-lint'), PAIRS_NAME), ResolveReportPairsFile(MakeCharts('home', True)));
end;

{ What Resolve-ReportPairsFile (charts\src\Emit-Common.ps1) returns in a spawned pwsh: it inherits the process
  environment (APPDATA, DRAGLINT_CHARTS_DIR) this test set. }
function TDLV250ChartsDirTest.ScriptPick(const pScripts: string): string;
begin
  var Cmd:= '. ''' + TDLPaths.Repo('charts\src\Emit-Common.ps1') + '''; Resolve-ReportPairsFile -ScriptDir ''' + pScripts + '''';
  var R:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command', Cmd], FWork, PWSH_TIMEOUT_MS);
  var Lines:= R.Both.Trim.Split([#10]);
  Result:= Lines[High(Lines)].Trim;
end;

procedure TDLV250ChartsDirTest.EngineAndScriptPickTheSameFile;
begin
  var Home:= MakeCharts('home', True);
  var Chosen:= MakeCharts('chosen', True);
  var Empty:= MakeCharts('empty', False);
  { 1 override; 2 user file; 3 charts-home copy; 4 where to create it }
  var Cases: TArray<TArray<string>>:= [['1', Chosen, 'y', Home], ['2', '', 'y', Home], ['3', '', 'n', Home], ['4', '', 'n', Empty]];
  for var C in Cases do
  begin
    MakeAppData(C[2] = 'y');
    if C[1] = '' then
      SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), nil)
    else
      SetEnvironmentVariable(PChar(ENV_CHARTS_DIR), PChar(C[1]));
    var Engine:= ResolveReportPairsFile(C[3]);
    Assert.IsTrue(SameText(Engine, ScriptPick(C[3])), 'case ' + C[0] + ': engine ' + Engine + ' vs script ' + ScriptPick(C[3]));
  end;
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
