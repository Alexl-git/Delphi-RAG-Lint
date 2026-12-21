unit DragLint.Plugin.SafeDeleteSpec;

{ Pure part of the Safe Delete command (2.1 row F03): the dialog fields. No ToolsAPI and no VCL, so DLTester links it;
  the command unit DragLint.Plugin.Cmd.SafeDelete holds the IDE glue (caret, menu row, dialog). }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The engine verb of Safe Delete.</summary>
  SAFE_DELETE_VERB = 'safe-delete';
  /// <summary>The command as the user knows it; names it in the dialog title and the unsaved-buffer refusal.</summary>
  SAFE_DELETE_WHAT = 'Safe Delete';
  /// <summary>The menu caption under drag-lint > Refactor.</summary>
  SAFE_DELETE_CAPTION = 'Safe Delete Symbol...';

/// <summary>The fields of the Safe Delete dialog: one required edit "Symbol" that becomes --name.</summary>
/// <param name="pQName">The qualified name to pre-fill ('' when the caret is on nothing).</param>
/// <returns>The field list for TRefactorDialogSpec.Fields.</returns>
/// <remarks>Preview (--preview-json) shows the deleted span or the engine's refusal ("N references remain ...");
/// Apply is the preview's own apply_cmd, never a Save All (1.70 rule).</remarks>
function SafeDeleteFields(const pQName: string): TArray<TRefactorField>;

implementation

function SafeDeleteFields(const pQName: string): TArray<TRefactorField>;
begin
  Result:= [TRefactorField.Edit('Symbol', '--name', pQName, True)];
end;

end.
