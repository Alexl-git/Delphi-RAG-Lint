unit DLT.V280viewer28.Tests;

/// <summary>Which graph viewer is started, the library rebuild item, the re-parse time of `info` and the filter bar of the rules
/// editor (VIEWER28, 2.8).</summary>
/// <remarks>BarHarness.dpr builds the rules editor on a desktop of its own and measures its filter bar. Category v280viewer28.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The four repairs of VIEWER28.</summary>
  [TestFixture]
  [Category('v280viewer28')]
  TDLV280Viewer28Test = class
  public
    /// <summary>Engine and plugin in different folders: the viewer of the engine, although the one beside the BPL exists.</summary>
    [Test] procedure ViewerOfTheEngineWins;
    /// <summary>An installed copy (one folder), an engine without a viewer, and no engine path.</summary>
    [Test] procedure ViewerFallsBackToThePlugin;
    /// <summary>`info` names the estimate of the Diagnose page for an index that owes a re-parse.</summary>
    [Test] procedure InfoSaysTheSameEstimate;
    /// <summary>Only win32 and win64 have a library index; the question names the time.</summary>
    [Test] procedure LibraryRebuildCommandAndQuestion;
    /// <summary>Diagnose names the menu item, and the menu registers it under that caption.</summary>
    [Test] procedure LibraryMenuItemIsTheOneDiagnoseNames;
    /// <summary>In a narrow window every control of the filter bar stays inside the bar, at 96 and 192 dpi.</summary>
    [Test] procedure FilterBarWraps;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.T4e.Dcc,
  DLT.T4e9.Common,
  DragLint.Plugin.DiagnoseText;

const
  FIXTURE  = 'V280Viewer28';
  VIEWER   = 'drag_lint_graph.exe';
  FIXTURES = 'tests\dltester\areas\v280viewer28\fixtures;';
  CRLF     = #13#10;
  RUN_MS   = 300000;
  CASES    = 4;

function MakeFolder(const pRoot, pName: string; pWithViewer: Boolean): string;
begin
  Result:= TPath.Combine(pRoot, pName);
  TDirectory.CreateDirectory(Result);
  if pWithViewer then TFile.WriteAllText(TPath.Combine(Result, VIEWER), pName);
  Result:= IncludeTrailingPathDelimiter(Result);
end;

procedure TDLV280Viewer28Test.ViewerOfTheEngineWins;
begin
  var Root: string:= TDLTemp.NewTestDir(FIXTURE, 'split');
  var Engine: string:= MakeFolder(Root, 'engine', True);
  var Plugin: string:= MakeFolder(Root, 'plugin', True);
  Assert.AreEqual(Engine + VIEWER, StartedGraphViewer(Engine + 'drag-lint.exe', Plugin));
end;

procedure TDLV280Viewer28Test.ViewerFallsBackToThePlugin;
begin
  var Root: string:= TDLTemp.NewTestDir(FIXTURE, 'fallback');
  var Installed: string:= MakeFolder(Root, 'installed', True);
  var Bare: string:= MakeFolder(Root, 'bare', False);
  Assert.AreEqual(Installed + VIEWER, StartedGraphViewer(Installed + 'drag-lint.exe', Installed), 'installed copy');
  Assert.AreEqual(Installed + VIEWER, StartedGraphViewer(Bare + 'drag-lint.exe', Installed), 'the engine has none');
  Assert.AreEqual(Installed + VIEWER, StartedGraphViewer('', Installed), 'no engine');
  Assert.AreEqual(Installed + VIEWER, StartedGraphViewer('drag-lint.exe', Installed), 'engine found on PATH only');
  Assert.AreEqual('', StartedGraphViewer(Bare + 'drag-lint.exe', Bare));
  Assert.IsTrue(GraphViewerRow('').Level = dlWarn, 'none is started');
  Assert.Contains(GraphViewerRow(Installed + VIEWER).Value, Installed + VIEWER);
end;

procedure TDLV280Viewer28Test.InfoSaysTheSameEstimate;
begin
  var Work: string:= TDLTemp.NewTestDir(FIXTURE, 'info');
  TFile.WriteAllText(TPath.Combine(Work, 'uA.pas'), 'unit uA;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'end.' + CRLF);
  TFile.WriteAllText(TPath.Combine(Work, 'App.dpr'), 'program App;' + CRLF + 'uses' + CRLF + '  uA in ''uA.pas'';' + CRLF + 'begin' + CRLF + 'end.' + CRLF);
  var Index: string:= TPath.Combine(Work, 'App.sqlite');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Work, 'App.dpr'), '--db', Index], Work);
  var Db: TFDConnection:= TFDConnection.Create(nil);
  try
    Db.Params.DriverID:= 'SQLite';
    Db.Params.Database:= Index;
    Db.Open;
    Assert.AreEqual<Integer>(1, Db.ExecSQL('update schema_meta set value = ''v=0.0.1;'' where key = ''indexer_fingerprint'''));
  finally
    Db.Free;
  end;
  var Text: string:= TDLProcess.Run(TDLPaths.EngineExe, ['info', '--db', Index], Work).Both;
  Assert.Contains(Text, '(a re-parse: 2 files, a few seconds)');
  Assert.IsFalse(Text.Contains('across the box'), Text);
end;

procedure TDLV280Viewer28Test.LibraryRebuildCommandAndQuestion;
begin
  Assert.AreEqual('index --all --only Library --platform win64 --force-reparse', LibraryRebuildArgs('Win64'));
  Assert.AreEqual('index --all --only Library --platform win32 --force-reparse', LibraryRebuildArgs('Win32'));
  Assert.AreEqual('', LibraryRebuildArgs('Android64'));
  Assert.Contains(LibraryRebuildQuestion('Win64'), 'up to an hour');
  Assert.Contains(LibraryRebuildQuestion('Win64'), 'Win64');
end;

procedure TDLV280Viewer28Test.LibraryMenuItemIsTheOneDiagnoseNames;
begin
  var Place: TIndexPlace:= Default(TIndexPlace);
  Place.IsLibrary:= True;
  Place.InMenu   := True;
  Place.Platform := 'win64';
  var State: TIndexState:= Default(TIndexState);
  State.Verdict:= 'reparse-owed';
  Assert.AreEqual('drag-lint > Index & Maintenance > Rebuild Library Index', IndexStateRows(State, Place)[1].Value);
  var Editor: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Editor.pas'), TEncoding.ANSI);
  Assert.IsTrue(TRegEx.IsMatch(Editor, 'AddWrappedItem\(SubMaint, ''Rebuild Library Index''\s*, InvokeRebuildLibraryIndex\)'));
end;

procedure TDLV280Viewer28Test.FilterBarWraps;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  var Work: string:= TDLTemp.NewTestDir(FIXTURE, 'bar');
  var Units: string:= '';
  for var Dir: string in TDirectory.GetDirectories(TDLPaths.Repo('src'), '*', TSearchOption.soAllDirectories) do
    if not Dir.Contains('\src\tools') and (Length(TDirectory.GetFiles(Dir, '*.pas')) > 0) then Units:= Units + Dir + ';';
  { FitMeasure is the measuring unit of the IDEDPI28 harnesses }
  Units:= Units + TDLPaths.Repo('src\tools\convrules-editor') + ';' + TDLPaths.Repo('tests\dltester\areas\v280idedpi28\fixtures');
  var B: TDLProcResult:= TT4e9.GatedBat(Work, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES.TrimRight([';'])) + '"',
    'dcc64 -Q -B -DDRAGLINT_TEST_REGROOT -NSSystem;Winapi;System.Win;Vcl;Vcl.Imaging;Data;FireDAC -U"' + Units + '" -E"' + Work +
    '" -N0"' + Work + '" BarHarness.dpr']);
  Assert.IsTrue(TT4e9.BuildOk(B), TT4e9.Tail(B.StdOut, 15));
  var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(Work, 'BarHarness.exe'), [Work], Work, RUN_MS);
  Assert.AreEqual<Integer>(CASES, TRegEx.Matches(R.Both, '(?m)^\[PASS\]').Count, R.Both);
  Assert.IsFalse(R.Both.Contains('[FAIL]'), R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280Viewer28Test);

end.
