unit DLT.V311tails.Paths;

/// <summary>Where the engine and the plugin put what they write, and what is said about an index file without an index.</summary>
/// <remarks>Fixture tests\fixtures\v240\stalereidx24 (a program and one unit), copied to a private temp folder; no real index is opened.
/// Category v311tails.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>Paths with forward slashes, empty index files, the registry key of the chart window.</summary>
  [TestFixture]
  [Category('v311tails')]
  TDLTV311tailsPathsTest = class
  strict private
    FTemp: string;
    function Run(const pArgs: TArray<string>): TDLRunResult;
  public
    /// <summary>Copies the fixture into a fresh temp folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the temp folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>index --db with forward slashes makes the folder that is missing; control: the same with backslashes.</summary>
    [Test]
    [TestCase('Slash', '_D-RAG/a.sqlite')]
    [TestCase('Deep', 'one/two/a.sqlite')]
    [TestCase('Mixed', 'one\two/a.sqlite')]
    [TestCase('Control', '_D-RAG\a.sqlite')]
    procedure Index_MakesTheFolder(const pDb: string);

    /// <summary>A database file without tables is not called old: the message says that it holds no index and how to build it.</summary>
    [Test] procedure Query_EmptyFileIsNoOldIndex;
    /// <summary>The place of the chart window is kept below the key of the plugin's settings.</summary>
    [Test] procedure ChartPlace_BelowThePluginKey;
    /// <summary>The place 2.10 stored is still found; a newer one goes first; the old key is not written.</summary>
    [Test] procedure ChartPlace_OldKeyIsRead;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  System.Types,
  System.Win.Registry,
  DragLint.Plugin.ChartPlace,
  DragLint.Plugin.Settings,
  DLT.Paths,
  DLT.Temp;

const
  FIXTURE_DIR = 'tests\fixtures\v240\stalereidx24';
  PROJECT = 'StaleApp.dpr';
  EXIT_REFUSED = 2;
  TEST_KEY = 'Software\drag-lint\DelphiPlugin.TestTails311';

procedure TDLTV311tailsPathsTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v311tails', 'Paths');
  TDirectory.CreateDirectory(FTemp);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE_DIR)) do
    TFile.Copy(F, TPath.Combine(FTemp, TPath.GetFileName(F)));
end;

procedure TDLTV311tailsPathsTest.TearDown;
begin
  if TDirectory.Exists(FTemp) then
    TDirectory.Delete(FTemp, True);
end;

function TDLTV311tailsPathsTest.Run(const pArgs: TArray<string>): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, FTemp);
end;

procedure TDLTV311tailsPathsTest.Index_MakesTheFolder(const pDb: string);
begin
  var R: TDLRunResult:= Run(['index', '--project', PROJECT, '--db', pDb, '--library-db', 'none']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FTemp, pDb.Replace('/', '\'))), 'the index is where it was asked for');
end;

procedure TDLTV311tailsPathsTest.Query_EmptyFileIsNoOldIndex;
begin
  var Db: string:= TPath.Combine(FTemp, 'empty.sqlite');
  TFile.WriteAllBytes(Db, nil);
  var R: TDLRunResult:= Run(['query', '--name', 'TStaleThing', '--db', Db]);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
  Assert.IsFalse(R.Both.Contains('OLD SCHEMA') or R.Both.Contains('older drag-lint'), 'nothing older built it: ' + R.Both);
  Assert.IsTrue(R.Both.Contains('holds no index') and R.Both.Contains('Build it: drag-lint index'), 'what it is and what to do: ' + R.Both);
end;

procedure TDLTV311tailsPathsTest.ChartPlace_BelowThePluginKey;
begin
  Assert.StartsWith(PluginSettingsKey + '\', ChartPlaceKey);
  Assert.AreNotEqual(OLD_CHART_PLACE_KEY, ChartPlaceKey);
end;

procedure TDLTV311tailsPathsTest.ChartPlace_OldKeyIsRead;
const
  NEW_KEY = TEST_KEY + '\New';
  OLD_KEY = TEST_KEY + '\Old';
begin
  var Reg: TRegistry:= TRegistry.Create;
  try
    Reg.DeleteKey(TEST_KEY);
    Assert.IsTrue(LoadChartBoundsOrOld(NEW_KEY, OLD_KEY).IsEmpty, 'nothing stored yet');
    var Old: TRect:= Rect(300, 200, 1500, 900);
    SaveChartBounds(OLD_KEY, Old);
    Assert.IsTrue(LoadChartBoundsOrOld(NEW_KEY, OLD_KEY) = Old, 'the place of the earlier version');
    var Newer: TRect:= Rect(10, 20, 900, 700);
    SaveChartBounds(NEW_KEY, Newer);
    Assert.IsTrue(LoadChartBoundsOrOld(NEW_KEY, OLD_KEY) = Newer, 'the new place goes first');
    Assert.IsTrue(LoadChartBounds(OLD_KEY) = Old, 'the old key is left as it was');
  finally
    Reg.DeleteKey(TEST_KEY);
    Reg.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311tailsPathsTest);

end.
