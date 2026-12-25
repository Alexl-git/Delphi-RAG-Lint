unit DLT.V280idedpi28.Diagnose;

/// <summary>What Diagnose says about an index and about the graph viewer, and where the plugin logs while tests run (IDEDPI28, 2.8).</summary>
/// <remarks>Asks DragLint.Plugin.DiagnoseText and DragLint.Plugin.LogPaths themselves; the file count comes from a real `info --json`. Category v280idedpi28.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rows name the state, a time that fits the size, and the exact steps.</summary>
  [TestFixture]
  [Category('v280idedpi28')]
  TDLV280Idedpi28DiagnoseTest = class
  public
    /// <summary>The time follows the number of files; only a library is said to take up to an hour.</summary>
    /// <param name="pFiles">Files in the index.</param>
    /// <param name="pIsLibrary">True for a platform library.</param>
    /// <param name="pWanted">The expected text.</param>
    [Test]
    [TestCase('7 files', '7;False;7 files, a few seconds', ';')]
    [TestCase('one file', '1;False;1 file, a few seconds', ';')]
    [TestCase('200 files', '200;False;200 files, about a minute', ';')]
    [TestCase('2000 files', '2000;False;2000 files, about 9 minutes', ';')]
    [TestCase('not known', '0;False;seconds for a small project, minutes for a large one', ';')]
    [TestCase('library', '9000;True;up to an hour', ';')]
    procedure Estimate(pFiles: Integer; pIsLibrary: Boolean; const pWanted: string);
    /// <summary>An old index of a small project: seconds, the menu item and the command with project and index.</summary>
    [Test] procedure SmallProjectOwesSeconds;
    /// <summary>A library has no menu item; its command names the platform.</summary>
    [Test] procedure LibraryNamesItsCommand;
    /// <summary>An unfinished run is said, also when the engine's verdict is reparse-owed.</summary>
    [Test] procedure IncompleteIsSaid;
    /// <summary>The verdict incomplete shows the command that was interrupted.</summary>
    [Test] procedure IncompleteNamesTheInterruptedCommand;
    /// <summary>A healthy index has one row, and an index of a newer engine gets no command, because that would be refused.</summary>
    [Test] procedure NoStepsWhereNoneHelp;
    /// <summary>The plugin starts the viewer beside itself first; the row shows that one.</summary>
    [Test] procedure ViewerIsTheStartedOne;
    /// <summary>A warning only when the started viewer is older than the engine's.</summary>
    [Test] procedure ViewerWarnsOnlyWhenOlder;
    /// <summary>`info --json` says how many files an index has.</summary>
    [Test] procedure EngineSaysTheFileCount;
    /// <summary>In a test run the plugin and the programs it starts log into the folder of the run.</summary>
    [Test] procedure TestsLogIntoTheirOwnFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DragLint.Plugin.DiagnoseText,
  DragLint.Plugin.LogPaths;

const
  FIXTURE = 'V280Idedpi28Diagnose';
  DB      = 'X:\App\_D-RAG\App.sqlite';
  PRJ     = 'X:\App\App.dproj';

function State(const pVerdict: string; pFiles: Integer): TIndexState;
begin
  Result:= Default(TIndexState);
  Result.Verdict:= pVerdict;
  Result.Files  := pFiles;
end;

function ProjectPlace: TIndexPlace;
begin
  Result:= Default(TIndexPlace);
  Result.Db     := DB;
  Result.Project:= PRJ;
  Result.InMenu := True;
end;

function TextOf(const pRows: TArray<TDiagRow>): string;
begin
  Result:= '';
  for var R: TDiagRow in pRows do Result:= Result + R.Caption + ': ' + R.Value + sLineBreak;
end;

procedure TDLV280Idedpi28DiagnoseTest.Estimate(pFiles: Integer; pIsLibrary: Boolean; const pWanted: string);
begin
  Assert.AreEqual(pWanted, ReparseEstimate(pFiles, pIsLibrary));
end;

procedure TDLV280Idedpi28DiagnoseTest.SmallProjectOwesSeconds;
begin
  var Rows: TArray<TDiagRow>:= IndexStateRows(State('reparse-owed', 7), ProjectPlace);
  Assert.AreEqual<Integer>(3, Length(Rows), TextOf(Rows));
  Assert.IsTrue(Rows[0].Level = dlBad, 'stale answers are an error');
  Assert.Contains(Rows[0].Value, 'STALE');
  Assert.Contains(Rows[0].Value, '7 files, a few seconds');
  Assert.IsFalse(Rows[0].Value.Contains('hour'), Rows[0].Value);
  Assert.AreEqual('drag-lint > Index & Maintenance > Rebuild Index for This Project', Rows[1].Value);
  Assert.AreEqual(Format('drag-lint index --project "%s" --db "%s"', [PRJ, DB]), Rows[2].Value);
end;

procedure TDLV280Idedpi28DiagnoseTest.LibraryNamesItsCommand;
begin
  var Place: TIndexPlace:= Default(TIndexPlace);
  Place.IsLibrary:= True;
  Place.Platform := 'win32';
  var Rows: TArray<TDiagRow>:= IndexStateRows(State('reparse-owed', 9000), Place);
  Assert.Contains(Rows[0].Value, 'up to an hour');
  Assert.Contains(Rows[1].Value, 'none for a library');
  Assert.AreEqual('drag-lint index --all --only Library --platform win32 --force-reparse', Rows[2].Value);
end;

procedure TDLV280Idedpi28DiagnoseTest.IncompleteIsSaid;
begin
  var Owed: TIndexState:= State('reparse-owed', 7);
  Owed.Incomplete:= True;
  Owed.Reason    := 'at least 3 of 7 files';
  var Rows: TArray<TDiagRow>:= IndexStateRows(Owed, ProjectPlace);
  Assert.StartsWith('INCOMPLETE', Rows[0].Value);
  Assert.Contains(Rows[0].Value, 'reparse-owed');
  Assert.Contains(Rows[0].Value, 'at least 3 of 7 files');
  Owed.Incomplete:= False;
  Assert.IsFalse(IndexStateRows(Owed, ProjectPlace)[0].Value.Contains('INCOMPLETE'), 'control: a finished run is not called incomplete');
end;

procedure TDLV280Idedpi28DiagnoseTest.IncompleteNamesTheInterruptedCommand;
begin
  var Stopped: TIndexState:= State('incomplete', 7);
  Stopped.Incomplete:= True;
  Stopped.Remedy    := 'index --project "Other.dproj" --rebuild';
  var Rows: TArray<TDiagRow>:= IndexStateRows(Stopped, ProjectPlace);
  Assert.IsTrue(Rows[0].Level = dlBad);
  Assert.StartsWith('INCOMPLETE', Rows[0].Value);
  Assert.AreEqual('drag-lint index --project "Other.dproj" --rebuild', Rows[2].Value);
end;

procedure TDLV280Idedpi28DiagnoseTest.NoStepsWhereNoneHelp;
begin
  Assert.AreEqual<Integer>(1, Length(IndexStateRows(State('current', 7), ProjectPlace)));
  Assert.AreEqual<Integer>(1, Length(IndexStateRows(State('index-newer', 7), ProjectPlace)));
  Assert.AreEqual<Integer>(3, Length(IndexStateRows(State('resolve-owed', 7), ProjectPlace)), 'control: a state with steps has them');
end;

{ Three folders: a viewer of July, one of December, and none. Noon, so that daylight time does not change the day. }
procedure MakeViewers(const pTest: string; out pOld, pNew, pNone: string);
const
  VIEWER = 'drag_lint_graph.exe';
  NOON   = 0.5;
begin
  var Root: string:= TDLTemp.NewTestDir(FIXTURE, pTest);
  pOld := TPath.Combine(Root, 'old');
  pNew := TPath.Combine(Root, 'new');
  pNone:= TPath.Combine(Root, 'none');
  for var Folder: string in [pOld, pNew, pNone] do TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(pOld, VIEWER), 'old');
  TFile.WriteAllText(TPath.Combine(pNew, VIEWER), 'new');
  TFile.SetLastWriteTime(TPath.Combine(pOld, VIEWER), EncodeDate(2026, 7, 29) + NOON);
  TFile.SetLastWriteTime(TPath.Combine(pNew, VIEWER), EncodeDate(2026, 12, 25) + NOON);
end;

procedure TDLV280Idedpi28DiagnoseTest.ViewerIsTheStartedOne;
begin
  var Old, New, None: string;
  MakeViewers('started', Old, New, None);
  Assert.StartsWith(Old, FindGraphViewer([Old, New]));
  Assert.StartsWith(New, FindGraphViewer([None, '', New]));
  Assert.AreEqual('', FindGraphViewer([None]));
  Assert.StartsWith(Old, GraphViewerRow(FindGraphViewer([Old, New]), FindGraphViewer([New])).Value);
end;

procedure TDLV280Idedpi28DiagnoseTest.ViewerWarnsOnlyWhenOlder;
begin
  var Old, New, None: string;
  MakeViewers('older', Old, New, None);
  var Older: TDiagRow:= GraphViewerRow(FindGraphViewer([Old]), FindGraphViewer([New]));
  Assert.IsTrue(Older.Level = dlWarn, Older.Value);
  Assert.Contains(Older.Value, '2026-07-29');
  Assert.Contains(Older.Value, '2026-12-25');
  Assert.IsTrue(GraphViewerRow(FindGraphViewer([New]), FindGraphViewer([Old])).Level = dlOk, 'newer than the one of the engine');
  Assert.IsTrue(GraphViewerRow(FindGraphViewer([Old]), FindGraphViewer([Old])).Level = dlOk, 'the same one');
  Assert.IsTrue(GraphViewerRow(FindGraphViewer([Old]), '').Level = dlOk, 'the engine has none');
  Assert.IsTrue(GraphViewerRow('', FindGraphViewer([New])).Level = dlWarn, 'none is started');
end;

procedure TDLV280Idedpi28DiagnoseTest.EngineSaysTheFileCount;
const
  CRLF = #13#10;
begin
  var Work: string:= TDLTemp.NewTestDir(FIXTURE, 'files');
  TFile.WriteAllText(TPath.Combine(Work, 'uA.pas'), 'unit uA;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'end.' + CRLF);
  TFile.WriteAllText(TPath.Combine(Work, 'App.dpr'), 'program App;' + CRLF + 'uses' + CRLF + '  uA in ''uA.pas'';' + CRLF + 'begin' + CRLF + 'end.' + CRLF);
  var Index: string:= TPath.Combine(Work, 'App.sqlite');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Work, 'App.dpr'), '--db', Index], Work);
  var Text: string:= TDLProcess.Run(TDLPaths.EngineExe, ['info', '--json', '--db', Index], Work).StdOut;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Text);
  try
    Assert.IsNotNull(Root, Text);
    Assert.AreEqual<Integer>(2, Root.GetValue<Integer>('indexes[0].files', -1), Text);
  finally
    Root.Free;
  end;
end;

procedure TDLV280Idedpi28DiagnoseTest.TestsLogIntoTheirOwnFolder;
begin
  Assert.StartsWith(TDLTemp.Run.Root, PluginLogPath('drag-lint-plugin.log'), 'this process');
  Assert.StartsWith(TDLTemp.Run.Root, GetEnvironmentVariable('DRAGLINT_PLUGIN_LOG_DIR'), 'the programs it starts');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280Idedpi28DiagnoseTest);

end.
