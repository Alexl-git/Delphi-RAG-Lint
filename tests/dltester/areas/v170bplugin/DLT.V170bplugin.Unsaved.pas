unit DLT.V170bplugin.Unsaved;

/// <summary>1.70 PLUGIN170B item 1 (data safety): a command that rewrites files on disk never runs over unsaved editor
/// text and never saves it without asking. Rename stops while a file of its dry run is unsaved (as the cycle fix does);
/// Extract Constant and the Uses and Deps tab ask before they save, and stop on No.</summary>
/// <remarks>The decisions (DragLint.Plugin.ApplyReload, DragLint.Plugin.RefactorForm) run in-process; that each command
/// uses them is read from the plugin sources, because the IDE half needs ToolsAPI. Category v170bplugin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The pure decisions.</summary>
  [TestFixture]
  [Category('v170bplugin')]
  TDLV170bUnsavedDecisionTest = class
  public
    /// <summary>The rename targets are the `File:` lines of the dry run, in order; notes that name a file are not.</summary>
    [Test] procedure RenameTargetsAreTheDryRunFiles;
    /// <summary>The refusal names the command and the first unsaved target; '' when all are saved.</summary>
    [Test] procedure AnUnsavedTargetIsRefused;
    /// <summary>The save question names the count, the first file and the reason; '' with nothing unsaved.</summary>
    [Test] procedure TheSaveQuestionNamesTheFiles;
  end;

  /// <summary>Each command uses the decisions.</summary>
  [TestFixture]
  [Category('v170bplugin')]
  TDLV170bUnsavedWiringTest = class
  public
    /// <summary>The preview keeps the dry run's files; Apply refuses before its question; the menu passes the editor test.</summary>
    [Test] procedure RenameRefusesBeforeItAsks;
    /// <summary>Extract Constant asks before saving, and checks the file again before the apply.</summary>
    [Test] procedure ExtractConstantAsksAndRechecks;
    /// <summary>The Uses and Deps tab saves only after asking, and every caller stops on No.</summary>
    [Test] procedure UsesAndDepsNeverSavesSilently;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DragLint.Plugin.ApplyReload,
  DragLint.Plugin.RefactorForm,
  DLT.Paths;

const
  A_PAS = 'C:\x\a.pas';
  B_PAS = 'C:\y\b.pas';
  { the dry run of 2026-12-18 on the plugin index, shortened }
  DRY_RUN = 'drag-lint: note: C:\x\a.pas: refused [no-library]: the proof needs the platform library'#10 +
    'File: ' + A_PAS + #13#10 +
    '  L347:C17  Old -> New'#10 +
    'File: ' + B_PAS + #10 +
    '  L115:C10  Old -> New'#10 +
    #10'Dry run: 2 edit(s) across 2 file(s). Pass --apply --project <X.dproj> to write.';

function OnlyModified(const pName: string): TIsModified;
begin
  var Name: string:= pName;
  Result:=
    function(const pPath: string): Boolean
    begin
      Result:= SameText(ExtractFileName(pPath), Name);
    end;
end;

procedure TDLV170bUnsavedDecisionTest.RenameTargetsAreTheDryRunFiles;
begin
  Assert.AreEqual(A_PAS + '|' + B_PAS, string.Join('|', DLRenameTargetFiles(DRY_RUN)));
  Assert.AreEqual(0, Integer(Length(DLRenameTargetFiles('drag-lint: rename: nothing found'))));
end;

procedure TDLV170bUnsavedDecisionTest.AnUnsavedTargetIsRefused;
begin
  var Targets: TArray<string>:= DLRenameTargetFiles(DRY_RUN);
  var Why: string:= UnsavedTargetRefusal('Rename', Targets, OnlyModified('b.pas'));
  Assert.IsTrue(Why.StartsWith('Rename not run -- b.pas has unsaved changes; save it first'), Why);
  Assert.AreEqual('', UnsavedTargetRefusal('Rename', Targets, OnlyModified('c.pas')));
  Assert.AreEqual('', UnsavedTargetRefusal('Rename', nil, OnlyModified('b.pas')), 'no targets, nothing to refuse');
end;

procedure TDLV170bUnsavedDecisionTest.TheSaveQuestionNamesTheFiles;
begin
  var Q: string:= SaveFirstQuestion([A_PAS, B_PAS], 'The engine reads them on disk.');
  Assert.IsTrue(Q.StartsWith('2 open file(s) have unsaved changes (a.pas, ...).'), Q);
  Assert.IsTrue(Q.Contains('The engine reads them on disk.') and Q.EndsWith('Save them and continue?'), Q);
  Assert.IsTrue(SaveFirstQuestion([B_PAS], 'x').StartsWith('1 open file(s) have unsaved changes (b.pas).'));
  Assert.AreEqual('', SaveFirstQuestion(nil, 'x'));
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

procedure TDLV170bUnsavedWiringTest.RenameRefusesBeforeItAsks;
begin
  { 2.1 F05: Rename runs on the shared dialog, whose Apply checks the PREVIEW's files before it runs the apply command }
  var Form: string:= Source('DragLint.Plugin.RefactorForm.pas');
  Assert.IsTrue(RoutineBody(Form, 'ShowRefactorDialog').Contains('ShowSharedRefactorDialog(Spec, DefaultRefactorRunner(), AIsModified'), 'the editor test reaches the shared dialog');
  var Apply: string:= RoutineBody(Source('DragLint.Plugin.RefactorDialog.pas'), 'TRefactorDialog.ApplyClick');
  var Refuse: Integer:= Apply.IndexOf('UnsavedTargetRefusal(FSpec.What, Files, FIsModified)');
  Assert.IsTrue((Refuse > 0) and (Refuse < Apply.IndexOf('Run(Cmd,')),
    'Apply checks the preview''s files before it runs: ' + Apply);
  Assert.IsTrue(RoutineBody(Source('DragLint.Plugin.Editor.pas'), 'RenameDialog').Contains('BufferIsModified)'), 'the menu passes the editor test');
end;
procedure TDLV170bUnsavedWiringTest.ExtractConstantAsksAndRechecks;
begin
  var Body: string:= RoutineBody(Source('DragLint.Plugin.Cmd.ExtractConst.pas'), 'InvokeExtractConst');
  Assert.IsFalse(TRegEx.IsMatch(Body, '\.SaveAll\b'), 'no silent Save All');
  var Ask: Integer:= Body.IndexOf('if not SaveUnsavedAfterAsking([FileName], ');
  Assert.IsTrue((Ask > 0) and (Ask < Body.IndexOf('RunThen(')), 'asks before the plan reads the file');
  { 2.1 F02/F06: the name prompt, Apply and the second unsaved check moved into the shared dialog: the command hands
    over after the plan, and the dialog's Apply checks the PREVIEW's files before it runs the apply command }
  Assert.IsTrue(Body.IndexOf('ShowIdeRefactorDialog(ExtractConstDialogSpec(') > Body.IndexOf('RunThen('),
    'hands over to the shared dialog after the plan');
  var Apply: string:= RoutineBody(Source('DragLint.Plugin.RefactorDialog.pas'), 'TRefactorDialog.ApplyClick');
  var Recheck: Integer:= Apply.IndexOf('UnsavedTargetRefusal(FSpec.What, Files, FIsModified)');
  Assert.IsTrue((Recheck > 0) and (Recheck < Apply.IndexOf('FPreview.ApplyCmd')),
    'checks again at Apply, before the apply command');
end;

procedure TDLV170bUnsavedWiringTest.UsesAndDepsNeverSavesSilently;
begin
  var Src: string:= Source('DragLint.Plugin.UsesDepsFrame.pas');
  Assert.IsFalse(TRegEx.IsMatch(Src, '\.SaveAll\b'), 'no silent Save All anywhere in the tab');
  Assert.IsTrue(RoutineBody(Src, 'SaveAllModules').Contains('SaveUnsavedAfterAsking(nil, '), 'SaveAllModules asks');
  var Calls: Integer:= TRegEx.Matches(Src, '(?<!function )\bSaveAllModules\(').Count;
  var Guarded: Integer:= TRegEx.Matches(Src, 'if not SaveAllModules\(').Count;
  Assert.IsTrue(Calls >= 4, 'refresh, apply, cycle list, cycle fix: ' + Calls.ToString);
  Assert.AreEqual(Calls, Guarded, 'every caller stops when the user says No');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bUnsavedDecisionTest);
  TDUnitX.RegisterTestFixture(TDLV170bUnsavedWiringTest);

end.
