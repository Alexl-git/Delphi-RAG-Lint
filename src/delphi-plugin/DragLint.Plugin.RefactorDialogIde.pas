unit DragLint.Plugin.RefactorDialogIde;

{ IDE wiring of the shared refactor dialog (2.1 row F02). Command units (F03-F12, F16, F19, F22) build a
  TRefactorDialogSpec with NewIdeRefactorSpec, add their fields, and call ShowIdeRefactorDialog:

    var Spec: TRefactorDialogSpec;
    var WhyNot: string;
    if not NewIdeRefactorSpec('Safe Delete', 'safe-delete', Spec, WhyNot) then
    begin
      ShowMessage('drag-lint: ' + WhyNot);
      Exit;
    end;
    Spec.Fields:= [TRefactorField.Edit('Symbol', '--name', QName, True)];
    ShowIdeRefactorDialog(Spec);

  The dialog runs the engine through RunRefactorCliAsync, refuses Apply while a target editor holds unsaved
  changes (BufferIsModified), stamps the open files before Apply and reloads what the run changed after it
  (ModuleReload). Nothing is ever saved by the dialog (1.70 rule). This unit uses ToolsAPI through
  ModuleReload / Editor, so it is NOT linked into DLTester; the dialog and its model are. }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

/// <summary>A spec for one refactoring with the engine exe and the active project index filled in.</summary>
/// <param name="pWhat">The command as the user knows it ('Safe Delete'); the title is 'drag-lint: ' + pWhat.</param>
/// <param name="pVerb">The engine verb ('safe-delete').</param>
/// <param name="pSpec">The spec: Title, What, Verb, ExePath, FixedArgs = ['--db', &lt;project index&gt;]; no fields.</param>
/// <param name="pWhyNot">Why there is no spec ('' on success).</param>
/// <returns>False when no engine or no project index is found.</returns>
function NewIdeRefactorSpec(const pWhat, pVerb: string; out pSpec: TRefactorDialogSpec; out pWhyNot: string): Boolean;

/// <summary>Shows the refactor dialog modally with the IDE hooks (runner, unsaved check, stamps, reload).</summary>
/// <param name="pSpec">The spec (NewIdeRefactorSpec plus the command's fields).</param>
/// <remarks>Main thread only. Returns when the user closes the dialog; the dialog cannot close during a run.</remarks>
procedure ShowIdeRefactorDialog(const pSpec: TRefactorDialogSpec);

/// <summary>ShowIdeRefactorDialog for a caller that must know whether files may have changed.</summary>
/// <param name="pSpec">The spec.</param>
/// <returns>True when an Apply ran, whatever its exit code.</returns>
/// <remarks>Main thread only.</remarks>
function RunIdeRefactorDialog(const pSpec: TRefactorDialogSpec): Boolean;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.ApplyReload,
  DragLint.Plugin.ModuleReload,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.Editor,
  DragLint.Plugin.RefactorDialog;

function NewIdeRefactorSpec(const pWhat, pVerb: string; out pSpec: TRefactorDialogSpec; out pWhyNot: string): Boolean;
begin
  pSpec:= Default(TRefactorDialogSpec);
  pWhyNot:= '';
  pSpec.What:= pWhat;
  pSpec.Title:= 'drag-lint: ' + pWhat;
  pSpec.Verb:= pVerb;
  pSpec.ExePath:= EngineExeOrEmpty;
  if pSpec.ExePath = '' then pWhyNot:= pWhat + ': no drag-lint engine found.';
  var Db: string:= ResolvePrimaryIndexDb;
  if (pWhyNot = '') and (Db = '') then pWhyNot:= pWhat + ': no project index -- index the project first.';
  pSpec.FixedArgs:= ['--db', Db];
  Result:= pWhyNot = '';
end;

procedure ShowIdeRefactorDialog(const pSpec: TRefactorDialogSpec);
begin
  RunIdeRefactorDialog(pSpec);
end;

function RunIdeRefactorDialog(const pSpec: TRefactorDialogSpec): Boolean;
var
  Before: TDiskStamps;
  Applied: Boolean;
begin
  Applied:= False;
  ShowSharedRefactorDialog(pSpec, DefaultRefactorRunner(), BufferIsModified,
    procedure(const pFiles: TArray<string>)
    begin
      Before:= OpenFileStamps(pFiles);
    end,
    function(pExitCode: Integer; const pOutput: string; const pFiles: TArray<string>): string
    begin
      { reload what changed on disk, whatever the exit code (1.69.1 ApplyReload rule) }
      Applied:= True;
      Result:= KeptNote(ReloadAfterRun(Before, pFiles).Keep);
    end);
  { the engine writes the source, not the index; a run that wrote nothing makes this an index job that skips every file }
  if Applied then ReindexAfterRefactor(pSpec.What);
  Result:= Applied;
end;

end.
