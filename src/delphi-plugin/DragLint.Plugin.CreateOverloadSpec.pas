unit DragLint.Plugin.CreateOverloadSpec;

{ Pure part of the Create Overload command (2.1 row F16): the dialog fields and the fixed arguments. No ToolsAPI and no
  VCL, so DLTester links it; the command unit DragLint.Plugin.Cmd.CreateOverload holds the IDE glue (caret, menu row,
  dialog). }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The engine verb of Create Overload.</summary>
  CREATE_OVERLOAD_VERB = 'create-overload';
  /// <summary>The command as the user knows it; names it in the dialog title and the unsaved-buffer refusal.</summary>
  CREATE_OVERLOAD_WHAT = 'Create Overload';
  /// <summary>The text above the fields when the dialog opens.</summary>
  CREATE_OVERLOAD_NOTICE = 'Fill in the fields, then Preview. If the routine already has overloads, add the number of parameters (/2) or their types, (Integer, string), to its name.';

/// <summary>The fields of the Create Overload dialog: the routine (--name, required), the new parameter list
/// (--signature, required) and the arguments the new body passes to the original (--body-args, optional).</summary>
/// <param name="pQName">The qualified routine name to pre-fill ('' when the caret is on nothing); an overload set
/// needs a trailing /N or the types, which the user types (CREATE_OVERLOAD_NOTICE says how).</param>
/// <returns>The field list for TRefactorDialogSpec.Fields.</returns>
/// <remarks>Preview (--preview-json) shows the new declaration, its implementation and the added `overload;`, or the
/// engine's refusal; Apply is the preview's own apply_cmd, never a Save All (1.70 rule).</remarks>
function CreateOverloadFields(const pQName: string): TArray<TRefactorField>;

/// <summary>The arguments that precede the field arguments on every Create Overload run: the project index and the
/// project file, because the verb's compile-gated Apply refuses to pick a build by itself.</summary>
/// <param name="pDb">The project index (--db).</param>
/// <param name="pProject">The active .dproj, or '' when none is open (then no --project is passed).</param>
/// <returns>The FixedArgs list.</returns>
function CreateOverloadFixedArgs(const pDb, pProject: string): TArray<string>;

implementation

function CreateOverloadFields(const pQName: string): TArray<TRefactorField>;
begin
  Result:= [
    TRefactorField.Edit('Routine', '--name', pQName, True),
    TRefactorField.Edit('New parameter list', '--signature', '', True),
    TRefactorField.Edit('Body arguments', '--body-args', '', False)];
end;

function CreateOverloadFixedArgs(const pDb, pProject: string): TArray<string>;
begin
  Result:= ['--db', pDb];
  if pProject <> '' then Result:= Result + ['--project', pProject];
end;

end.
