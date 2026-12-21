unit DLT.V1691cycapply.Plugin;

/// <summary>1.69.1 CYCAPPLY, plugin: after an engine run that wrote files, the open editors are reloaded whatever the exit code,
/// an editor with unsaved changes is never reloaded, and every command that writes source files does it the same way.</summary>
/// <remarks>The decisions (DragLint.Plugin.ApplyReload, DragLint.Plugin.DiagList) run in-process on scratch files; that each
/// command uses them is read from the plugin sources, because the IDE half needs ToolsAPI. Category v1691cycapply.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The reload decisions.</summary>
  [TestFixture]
  [Category('v1691cycapply')]
  TDLV1691ApplyReloadTest = class
  strict private
    FWork: string;
    function P(const pName: string): string;
    procedure Put(const pName, pText: string);
  public
    /// <summary>Makes the scratch folder with a.pas, b.pas and c.pas.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A changed file is reloaded, an untouched one is not; a file named in written[] that was not stamped is.</summary>
    [Test] procedure ChangedFilesAreReloaded;
    /// <summary>A changed file whose editor has unsaved changes is kept, and the note names it.</summary>
    [Test] procedure UnsavedEditorsAreKept;
    /// <summary>A rollback (same content written back) asks for nothing.</summary>
    [Test] procedure ARollbackReloadsNothing;
    /// <summary>A file the run created, and one it deleted, count as changed.</summary>
    [Test] procedure CreatedAndDeletedFilesCount;
    /// <summary>FirstUnsaved names the first unsaved file, '' when all are saved.</summary>
    [Test] procedure FirstUnsavedBlocks;
    /// <summary>The note of the live case (exit 1, written, not verified) says the fix was written but not verified.</summary>
    [Test] procedure TheNoteSaysWrittenButNotVerified;
  end;

  /// <summary>Every writing command takes stamps before the run and reloads after it.</summary>
  [TestFixture]
  [Category('v1691cycapply')]
  TDLV1691ApplyWiringTest = class
  public
    /// <summary>The routine stamps the open files and calls ReloadAfterRun, not under a test of the exit code.</summary>
    /// <param name="pUnit">Plugin unit, without the DragLint.Plugin. prefix.</param>
    /// <param name="pRoutine">The routine's name as in its implementation.</param>
    [Test]
    [TestCase('cycle fix, Structure tree', 'StructureForm,EnqueueCycleFixApply')]
    [TestCase('lint / uses fixes, Structure tree', 'StructureForm,EnqueueFixJob')]
    [TestCase('allow / document / enum helper', 'StructureForm,EnqueueVerbJob')]
    [TestCase('Uses and Deps tab', 'UsesDepsFrame,TUsesDepsSection.HandleApply')]
    [TestCase('Circular uses tab', 'UsesDepsFrame,TCircularUsesSection.RunFix')]
    [TestCase('strip bookmarks', 'Bookmarks,InvokeBookmarksStrip')]
    [TestCase('restore bookmarks', 'Bookmarks,InvokeBookmarksRestore')]
    { 2.1 F06: Extract Constant applies through the shared refactor dialog (InvokeExtractConst ->
      ShowIdeRefactorDialog); the stamps and the reload are there, for every dialog user. }
    [TestCase('extract constant', 'RefactorDialogIde,ShowIdeRefactorDialog')]
    [TestCase('fix at cursor', 'Cmd.FixMarker,InvokeFixMarker')]
    [TestCase('disable rule', 'Cmd.DisableRule,InvokeDisableRule')]
    [TestCase('extract method', 'Keyboard,InvokeExtractMethod')]
    [TestCase('rename symbol', 'Editor,RenameDialog')]
    [TestCase('reports with --apply', 'Editor,DLRunReport')]
    [TestCase('auto-document', 'Editor,InvokeAutoDocumentProject')]
    [TestCase('format unit', 'Editor,InvokeFormatYadf')]
    [TestCase('format project', 'Editor,InvokeFormatProjectYadf')]
    [TestCase('field repository', 'Cmd.FieldRepo,RunDryThenApply')]
    procedure ReloadsWhateverTheExitCode(const pUnit, pRoutine: string);
    /// <summary>Both cycle-fix paths refuse or ask while a file to be written has unsaved changes.</summary>
    [Test] procedure CycleFixBlocksOnUnsavedFiles;
    /// <summary>The package contains both units.</summary>
    [Test] procedure PackageHoldsTheUnits;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DragLint.Plugin.ApplyReload,
  DragLint.Plugin.DiagList,
  DLT.Paths,
  DLT.WorkDir;

const
  A_PAS = 'a.pas';
  B_PAS = 'b.pas';
  C_PAS = 'c.pas';
  { the live document of 2026-12-16, shortened }
  WRITTEN_NOT_VERIFIED = '{"schema":"cycle-fix/1","mode":"apply","cycles":[{"n":1,"units":["reports","appmain"],"verdict":"mechanical",' +
    '"recipe":"hub-surface","edge":"","refusals":[],"edits":[],"compile":{"status":"ok","errors":[],"seconds":1.08},' +
    '"written":["a.pas","b.pas"],"new_files":["b.pas"],"rolled_back":false,"verified":false,' +
    '"verify_reason":"the cycles output differs from the prediction"}],"refusals":[],"ok":false,"exit_code":1}';

function NoneModified: TIsModified;
begin
  Result:=
    function(const pPath: string): Boolean
    begin
      Result:= False;
    end;
end;

function OnlyModified(const pName: string): TIsModified;
begin
  var Name: string:= pName;
  Result:=
    function(const pPath: string): Boolean
    begin
      Result:= SameText(ExtractFileName(pPath), Name);
    end;
end;

function TDLV1691ApplyReloadTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV1691ApplyReloadTest.Put(const pName, pText: string);
begin
  TFile.WriteAllText(P(pName), pText, TEncoding.ASCII);
end;

procedure TDLV1691ApplyReloadTest.Setup;
begin
  FWork:= TDLWorkDir.New('v1691-applyreload');
  for var N in [A_PAS, B_PAS, C_PAS] do Put(N, 'old ' + N);
end;

procedure TDLV1691ApplyReloadTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV1691ApplyReloadTest.ChangedFilesAreReloaded;
begin
  var Before: TDiskStamps:= StampFiles([P(A_PAS), P(B_PAS), UpperCase(P(A_PAS)), '']);
  Assert.AreEqual(2, Integer(Length(Before)), 'distinct paths');
  Put(A_PAS, 'new a');
  var Plan: TReloadPlan:= PlanReload(Before, [P(A_PAS), P(C_PAS)], NoneModified());
  Assert.AreEqual(P(A_PAS) + '|' + P(C_PAS), string.Join('|', Plan.Reload));
  Assert.AreEqual(0, Integer(Length(Plan.Keep)));
  Assert.IsTrue(Plan.Any);
  Assert.AreEqual('', KeptNote(Plan.Keep));
end;

procedure TDLV1691ApplyReloadTest.UnsavedEditorsAreKept;
begin
  var Before: TDiskStamps:= StampFiles([P(A_PAS), P(B_PAS)]);
  Put(A_PAS, 'new a');
  Put(B_PAS, 'new b');
  var Plan: TReloadPlan:= PlanReload(Before, nil, OnlyModified(B_PAS));
  Assert.AreEqual(P(A_PAS), string.Join('|', Plan.Reload));
  Assert.AreEqual(P(B_PAS), string.Join('|', Plan.Keep));
  var Note: string:= KeptNote(Plan.Keep);
  Assert.IsTrue(Note.StartsWith(B_PAS) and Note.Contains('NOT reloaded') and Note.Contains('overwrites'), Note);
end;

procedure TDLV1691ApplyReloadTest.ARollbackReloadsNothing;
begin
  var Before: TDiskStamps:= StampFiles([P(A_PAS)]);
  Put(A_PAS, 'new a');
  Put(A_PAS, 'old ' + A_PAS);
  Assert.IsFalse(PlanReload(Before, [P(A_PAS)], OnlyModified(A_PAS)).Any);
end;

procedure TDLV1691ApplyReloadTest.CreatedAndDeletedFilesCount;
begin
  var Before: TDiskStamps:= StampFiles([P(A_PAS), P('new.pas')]);
  Put('new.pas', 'x');
  TFile.Delete(P(A_PAS));
  Assert.AreEqual(P(A_PAS) + '|' + P('new.pas'), string.Join('|', ChangedSince(Before)));
end;

procedure TDLV1691ApplyReloadTest.FirstUnsavedBlocks;
begin
  Assert.AreEqual('', FirstUnsaved(['', P(A_PAS), P(B_PAS)], NoneModified()));
  Assert.AreEqual(P(B_PAS), FirstUnsaved([P(A_PAS), P(B_PAS)], OnlyModified(B_PAS)));
end;

procedure TDLV1691ApplyReloadTest.TheNoteSaysWrittenButNotVerified;
begin
  var Note: string:= CycleFixSummary(WRITTEN_NOT_VERIFIED);
  Assert.IsTrue(Note.Contains('2 file(s) written'), Note);
  Assert.IsTrue(Note.Contains('the fix is written but not verified: the cycles output differs from the prediction'), Note);
end;

function Source(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\' + pFile), TEncoding.ANSI).Replace(#13#10, #10);
end;

{ The implementation of pRoutine: from its last header to the `end;` in column 1. }
function RoutineBody(const pSource, pRoutine: string): string;
begin
  Result:= '';
  var Code: string:= pSource.Substring(pSource.IndexOf(#10'implementation'));
  for var M in TRegEx.Matches(Code, '(?ms)^(?:procedure|function) ' + TRegEx.Escape(pRoutine) + '\b.*?^end;') do Result:= M.Value;
end;

procedure TDLV1691ApplyWiringTest.ReloadsWhateverTheExitCode(const pUnit, pRoutine: string);
const
  EXIT_GUARD = '(?i)if [^\n]*exit\w*\s*(=|<>)\s*0[^\n]*then\s*(begin\s*)?(Exit;|[^;]*ReloadAfterRun)';
begin
  var Body: string:= RoutineBody(Source('DragLint.Plugin.' + pUnit + '.pas'), pRoutine);
  Assert.AreNotEqual('', Body, 'routine not found');
  Assert.IsTrue(Body.Contains('OpenFileStamps'), 'no stamps before the run');
  var At: Integer:= Body.LastIndexOf('ReloadAfterRun(');
  Assert.IsTrue(At > Body.IndexOf('OpenFileStamps'), 'no reload after the run');
  var AfterStamps: string:= Body.Substring(Body.LastIndexOf('OpenFileStamps'), At + Length('ReloadAfterRun(') - Body.LastIndexOf('OpenFileStamps'));
  Assert.IsFalse(TRegEx.IsMatch(AfterStamps, EXIT_GUARD), 'the reload depends on the exit code: ' + AfterStamps);
end;

procedure TDLV1691ApplyWiringTest.CycleFixBlocksOnUnsavedFiles;
begin
  var Dry: string:= RoutineBody(Source('DragLint.Plugin.StructureForm.pas'), 'EnqueueCycleFixJob');
  var Block: Integer:= Dry.IndexOf('FirstUnsaved(CycleFixTargetFiles(AOutput), BufferIsModified)');
  Assert.IsTrue((Block > 0) and (Block < Dry.IndexOf('MessageDlg(')), 'Structure tree: checked before the question');
  var Tab: string:= RoutineBody(Source('DragLint.Plugin.UsesDepsFrame.pas'), 'TCircularUsesSection.RunFix');
  { 1.70: SaveAllModules itself asks (ModuleReload.SaveUnsavedAfterAsking) and the run stops on No }
  var Ask: Integer:= Tab.IndexOf('if not SaveAllModules(');
  Assert.IsTrue((Ask > 0) and (Ask < Tab.IndexOf('Job:= TDragLintJob.Create')), 'Circular uses tab: asked before saving');
end;

procedure TDLV1691ApplyWiringTest.PackageHoldsTheUnits;
begin
  for var U in ['DragLint.Plugin.ApplyReload', 'DragLint.Plugin.ModuleReload'] do
  begin
    Assert.IsTrue(Source('dclDragLintWizard.dpk').Contains(U + ' in '''), U);
    Assert.IsTrue(Source('dclDragLintWizard.dproj').Contains('Include="' + U + '.pas"'), U);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV1691ApplyReloadTest);
  TDUnitX.RegisterTestFixture(TDLV1691ApplyWiringTest);

end.