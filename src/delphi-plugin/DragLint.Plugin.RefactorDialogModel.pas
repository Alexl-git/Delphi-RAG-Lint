unit DragLint.Plugin.RefactorDialogModel;

{ The pure half of the shared refactor dialog (2.1 row F02): field spec -> command line, the refactor-preview/1
  parser, Apply enablement (a non-refused preview of the CURRENT field values), the refusal banner and the hunk
  text the dialog shows.

  No VCL and no ToolsAPI here: DLTester links it (area v210refdlg). The form is DragLint.Plugin.RefactorDialog;
  the IDE glue (caret, unsaved buffers, reload) is DragLint.Plugin.RefactorDialogIde.

  Contract read here: refactor-preview/1 (src\refactor\DRagLint.Refactor.Preview.pas, row F01). Every refactor
  verb prints it for --preview-json; its apply_cmd is the exact command line Apply runs. }

interface

type
  /// <summary>The control a refactor dialog field is shown with.</summary>
  TRefactorFieldKind = (
    /// <summary>One line of text (TEdit).</summary>
    rfkEdit,
    /// <summary>One of Items (TComboBox, drop-down list).</summary>
    rfkCombo,
    /// <summary>Any subset of Items (TCheckListBox); the value is the checked items joined by ValueSep.</summary>
    rfkChecklist,
    /// <summary>Rows of Columns cells (TStringGrid); the value is one line per row, cells joined by #9.</summary>
    rfkGrid,
    /// <summary>A check box that switches an edit on (F08 "own unit"); the value is the edit's text when checked, else ''.
    /// Items[0] (when present) is the text the edit shows once the box is checked and the edit is still empty.</summary>
    rfkToggleEdit,
    /// <summary>A check box (TCheckBox); the value is '1' when checked, '' when not.</summary>
    rfkCheck);

  /// <summary>One input field of a refactor dialog and the command-line argument it becomes.</summary>
  /// <remarks>
  /// Argument rule (RefactorArgs): an empty value adds nothing. Flag '' makes the value a positional argument.
  /// rfkEdit / rfkCombo: Flag value. rfkChecklist: Flag "item1,item2" (ValueSep, ',' when empty).
  /// rfkGrid: one Flag "cell1:cell2" per non-empty row (cells joined by ValueSep, ':' when empty).
  /// Value type, no ownership.
  /// </remarks>
  TRefactorField = record
    /// <summary>The label shown left of the control.</summary>
    Caption: string;
    /// <summary>The verb flag this field fills ('--new-name'); '' = positional.</summary>
    Flag: string;
    /// <summary>The control.</summary>
    Kind: TRefactorFieldKind;
    /// <summary>The initial value (see the argument rule for checklist and grid).</summary>
    Value: string;
    /// <summary>The choices of a combo or checklist.</summary>
    Items: TArray<string>;
    /// <summary>The column titles of a grid.</summary>
    Columns: TArray<string>;
    /// <summary>Checklist / grid cell separator on the command line ('' = the kind's default).</summary>
    ValueSep: string;
    /// <summary>Preview refuses to run while this field is empty (MissingRequiredField).</summary>
    Required: Boolean;
    /// <summary>rfkCheck only: the flag is added when the box is NOT checked (an opt-out flag such as --no-backup).</summary>
    Negate: Boolean;
    /// <summary>Grid only: Add / Remove / Up / Down / Reset buttons beside the grid (2.1 F12); the grid then has no
    /// spare empty rows, Add appends one.</summary>
    RowButtons: Boolean;
    /// <summary>Grid only: the rows present in Value cannot be edited (only the rows added later can).</summary>
    LockInitialRows: Boolean;
    /// <summary>The value steers the dialog only: it never becomes a command-line argument (a mode switch).</summary>
    NoArg: Boolean;
    /// <summary>1-based index of the field that switches this one on; 0 = always on.</summary>
    WhenField: Integer;
    /// <summary>The value WhenField must hold (case-insensitive) for this field to count; ignored when WhenField = 0.</summary>
    WhenValue: string;
    /// <summary>The dialog calls TRefactorDialogSpec.OnRefresh when this field changes (an edit: when it loses focus; D10B:
    /// the module of Split Data Module).</summary>
    RefreshOnChange: Boolean;
    /// <summary>An edit field (no Items) with a caption, flag, value and required flag.</summary>
    /// <param name="pCaption">The label.</param>
    /// <param name="pFlag">The verb flag; '' = positional.</param>
    /// <param name="pValue">The initial text.</param>
    /// <param name="pRequired">Preview needs a value.</param>
    /// <returns>The field.</returns>
    class function Edit(const pCaption, pFlag, pValue: string; pRequired: Boolean): TRefactorField; static;
    /// <summary>A check box field.</summary>
    /// <param name="pCaption">The text beside the box.</param>
    /// <param name="pFlag">The verb flag the box adds (no value).</param>
    /// <param name="pChecked">The initial state.</param>
    /// <param name="pNegate">True: the flag is added when the box is NOT checked (--no-backup for a 'write a backup' box).</param>
    /// <returns>The field; Value is '1' when pChecked.</returns>
    class function Check(const pCaption, pFlag: string; pChecked, pNegate: Boolean): TRefactorField; static;
  end;

  /// <summary>A row button of a grid field with RowButtons.</summary>
  TRowAction = (raAdd, raRemove, raUp, raDown, raReset);

  /// <summary>The row buttons that are enabled.</summary>
  TRowActions = set of TRowAction;

  /// <summary>Turns the field values into the command's arguments when the generic field rule is not enough
  /// (change-signature: the grid rows become ONE of --add / --remove / --order).</summary>
  /// <param name="pValues">The current values, one per field.</param>
  /// <param name="pArgs">The arguments (unquoted) after FixedArgs; empty when the result is an error.</param>
  /// <returns>'' when pArgs is a complete command; else one sentence for the banner (Preview runs nothing).</returns>
  TRefactorCompose = reference to function(const pValues: TArray<string>; out pArgs: TArray<string>): string;

  /// <summary>Why the files of a preview cannot be written now.</summary>
  /// <param name="pFiles">The files the run changes.</param>
  /// <returns>The reason, shown as it is; '' = they can.</returns>
  TRefactorApplyRefusal = reference to function(const pFiles: TArray<string>): string;

  /// <summary>What a refresh hands back: the new choices of one combo field and the banner line.</summary>
  /// <param name="pFieldIndex">The combo field to refill (its value is cleared).</param>
  /// <param name="pItems">The new choices.</param>
  /// <param name="pNotice">The new banner line ('' = the default 'Fill in the fields, then Preview.').</param>
  TRefactorRefreshDone = reference to procedure(pFieldIndex: Integer; const pItems: TArray<string>; const pNotice: string);

  /// <summary>Called when a RefreshOnChange field changed; answers (possibly later, on the main thread) through pDone.</summary>
  /// <param name="pValues">The current values, one per field.</param>
  /// <param name="pDone">Hands back the refilled picker and banner; the dialog ignores it once freed.</param>
  TRefactorRefresh = reference to procedure(const pValues: TArray<string>; const pDone: TRefactorRefreshDone);

  /// <summary>Which row buttons may be used now.</summary>
  /// <param name="pValues">The current values, one per field.</param>
  /// <param name="pRow">The selected data row (0-based among the non-empty rows); -1 when none or an empty row.</param>
  /// <returns>The enabled buttons.</returns>
  TRefactorRowActions = reference to function(const pValues: TArray<string>; pRow: Integer): TRowActions;

  /// <summary>Everything a refactor dialog needs to build its preview command line.</summary>
  /// <remarks>Value type. The preview line is `"ExePath" Verb FixedArgs... field args... --preview-json`.</remarks>
  TRefactorDialogSpec = record
    /// <summary>The window caption ('drag-lint: Safe Delete').</summary>
    Title: string;
    /// <summary>The command as the user knows it ('Safe Delete'); names it in the unsaved-buffer refusal.</summary>
    What: string;
    /// <summary>drag-lint.exe.</summary>
    ExePath: string;
    /// <summary>The verb ('safe-delete', 'lint').</summary>
    Verb: string;
    /// <summary>Arguments that never change in this dialog ('--db', path, ...), each one element, unquoted.</summary>
    FixedArgs: TArray<string>;
    /// <summary>The input fields, top to bottom; their arguments follow FixedArgs in this order.</summary>
    Fields: TArray<TRefactorField>;
    /// <summary>The line the banner shows when the dialog opens ('' = 'Fill in the fields, then Preview.').</summary>
    Notice: string;
    /// <summary>Stall budget of the preview run in ms (0 = the dialog's default).</summary>
    PreviewStallMs: Integer;
    /// <summary>Stall budget of the apply run in ms (0 = the dialog's default).</summary>
    ApplyStallMs: Integer;
    /// <summary>When non-empty Apply stays disabled and this text is shown as the reason after a preview.
    /// Preview still runs.</summary>
    ApplyBlockedReason: string;
    /// <summary>When non-empty Preview (and so Apply) stays disabled and the banner shows this text from the moment the
    /// dialog opens, before any engine run (PLUGINFIX24, F08: the engine refuses an Extract Interface preview without
    /// --project, so the reason must come before Preview, not as a late 'no-project' refusal).</summary>
    PreviewBlockedReason: string;
    /// <summary>The preview runs as soon as the dialog is shown: for a dialog without fields, where there is nothing to fill in.</summary>
    PreviewOnShow: Boolean;
    /// <summary>A Yes/No question asked before Apply runs, with No as the default ('' = none). It comes after the check for unsaved
    /// editors.</summary>
    ApplyQuestion: string;
    /// <summary>Asked with the files of the preview when Apply is pressed, before every other check: the reason why they cannot be
    /// written now, '' = go on (nil = never asked).</summary>
    ApplyRefusal: TRefactorApplyRefusal;
    /// <summary>Builds the field arguments itself (nil = the generic RefactorArgs rule).</summary>
    Compose: TRefactorCompose;
    /// <summary>Enables the row buttons of the RowButtons grid (nil = all but Reset).</summary>
    RowActions: TRefactorRowActions;
    /// <summary>Re-reads the data behind the fields when a RefreshOnChange field changes (nil = never).</summary>
    OnRefresh: TRefactorRefresh;
  end;

  /// <summary>One hunk of a parsed preview (refactor-preview/1 hunk object).</summary>
  TRefactorHunk = record
    /// <summary>old_start.</summary>
    OldStart: Integer;
    /// <summary>old_lines.</summary>
    OldLines: Integer;
    /// <summary>new_start.</summary>
    NewStart: Integer;
    /// <summary>new_lines.</summary>
    NewLines: Integer;
    /// <summary>The prefixed hunk body, lines joined by #10.</summary>
    Text: string;
  end;

  /// <summary>One file of a parsed preview.</summary>
  TRefactorPreviewFile = record
    /// <summary>The file's path.</summary>
    Path: string;
    /// <summary>"created": true -- the apply creates the file (2.2 D07); False when the key is absent.</summary>
    Created: Boolean;
    /// <summary>"moved_to" (2.13): the path the file gets; '' when it keeps its name.</summary>
    MovedTo: string;
    /// <summary>ansi | utf8 | utf8-bom | utf16-bom | binary-dfm.</summary>
    Encoding: string;
    /// <summary>crlf | lf.</summary>
    LineBreak: string;
    /// <summary>The hunks, top to bottom.</summary>
    Hunks: TArray<TRefactorHunk>;
  end;

  /// <summary>A parsed refactor-preview/1 document, or why the output was not one.</summary>
  /// <remarks>Value type. Valid = False: ParseError says why and every other field is empty.</remarks>
  TRefactorPreviewDoc = record
    /// <summary>The output held one refactor-preview/1 object.</summary>
    Valid: Boolean;
    /// <summary>Why Valid is False ('' when it is True).</summary>
    ParseError: string;
    /// <summary>verb.</summary>
    Verb: string;
    /// <summary>target.</summary>
    Target: string;
    /// <summary>The document has a "refused" object.</summary>
    Refused: Boolean;
    /// <summary>refused.code.</summary>
    RefusalCode: string;
    /// <summary>refused.reason.</summary>
    RefusalReason: string;
    /// <summary>files.</summary>
    Files: TArray<TRefactorPreviewFile>;
    /// <summary>The possible_reason of each entry of notes: what the reader should know before Apply.</summary>
    Notes: TArray<string>;
    /// <summary>apply_cmd.</summary>
    ApplyCmd: string;
    /// <summary>The paths of Files, in order (the targets the unsaved-buffer check and the reload use).</summary>
    /// <returns>One path per file.</returns>
    function Paths: TArray<string>;
  end;

  /// <summary>Receives one engine run's result on the main thread.</summary>
  /// <param name="pExitCode">The child's exit code (-1 = could not start).</param>
  /// <param name="pOutput">stdout and stderr, interleaved.</param>
  TRefactorRunnerDone = reference to procedure(pExitCode: Integer; const pOutput: string);

  /// <summary>Runs one engine command line and calls pDone exactly once on the main thread.</summary>
  /// <param name="pCmdLine">The full command line.</param>
  /// <param name="pStallMs">The stall budget in ms.</param>
  /// <param name="pDone">The result callback.</param>
  /// <remarks>Production: DefaultRefactorRunner (RunRefactorCliAsync, off the main thread). Tests: a stub that
  /// records the line and answers with a canned preview at once.</remarks>
  TRefactorRunner = reference to procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone);

/// <summary>The arguments the fields add, in field order (see TRefactorField for the rule).</summary>
/// <param name="pFields">The field specs (for Flag, Kind and ValueSep).</param>
/// <param name="pValues">The current values, one per field; a missing value counts as empty.</param>
/// <returns>The arguments, unquoted.</returns>
function RefactorArgs(const pFields: TArray<TRefactorField>; const pValues: TArray<string>): TArray<string>;  // dl:ok unused-public-symbol@b4eb -- REVIEWED 2026-12-20 public as the test seam: DLTester area v210refdlg calls it (not a member of this project)

/// <summary>The preview command line for the current field values.</summary>
/// <param name="pSpec">The dialog spec.</param>
/// <param name="pValues">The current values, one per field.</param>
/// <returns>`"exe" verb fixed... fields... --preview-json`, each argument through QuoteCmdArg (the exe always quoted).</returns>
function BuildPreviewCmdLine(const pSpec: TRefactorDialogSpec; const pValues: TArray<string>): string;

/// <summary>Why the current values cannot be previewed.</summary>
/// <param name="pSpec">The dialog spec.</param>
/// <param name="pValues">The current values.</param>
/// <returns>'Fill in X first.' for an empty required field, else the Compose error, else ''.</returns>
function ValuesError(const pSpec: TRefactorDialogSpec; const pValues: TArray<string>): string;
/// <summary>Whether a field currently counts: its WhenField (if any) holds its WhenValue.</summary>
/// <param name="pFields">The field specs.</param>
/// <param name="pValues">The current values, one per field.</param>
/// <param name="pIndex">0-based index of the field asked about.</param>
/// <returns>True when the field is always on or its controlling field has the wanted value. An inactive field adds no argument and is never required.</returns>
function RefactorFieldActive(const pFields: TArray<TRefactorField>; const pValues: TArray<string>; pIndex: Integer): Boolean;

/// <summary>The first required field without a value.</summary>
/// <param name="pFields">The field specs.</param>
/// <param name="pValues">The current values.</param>
/// <returns>Its caption; '' when every required field has a value.</returns>
function MissingRequiredField(const pFields: TArray<TRefactorField>; const pValues: TArray<string>): string;  // dl:ok unused-public-symbol@4d57 -- public as the test seam: DLTester area v210refdlg calls it (the dialog now asks ValuesError, which calls it)

/// <summary>Parses an engine's --preview-json output.</summary>
/// <param name="pOutput">stdout and stderr interleaved: the JSON object is found from the first line that starts with
/// '{' to the last '}', so engine notes before or after it are skipped.</param>
/// <returns>The document; Valid = False with ParseError for no JSON, broken JSON or another schema.</returns>
function ParseRefactorPreview(const pOutput: string): TRefactorPreviewDoc;

/// <summary>Whether Apply may run.</summary>
/// <param name="pDoc">The last preview.</param>
/// <param name="pPreviewedValues">The field values that preview was run with.</param>
/// <param name="pCurrentValues">The field values now.</param>
/// <returns>True only for a valid, not refused preview that changes at least one file, has an apply_cmd, and was run
/// with exactly the current values (editing a field after Preview makes the preview stale).</returns>
function CanApplyPreview(const pDoc: TRefactorPreviewDoc; const pPreviewedValues, pCurrentValues: TArray<string>): Boolean;

/// <summary>The one-line banner above the file list.</summary>
/// <param name="pDoc">The last preview.</param>
/// <param name="pExitCode">Its run's exit code.</param>
/// <returns>'Refused (code): reason' | 'Nothing to change.' | 'N file(s), M change(s). Check them, then Apply.' |
/// 'No preview: ...' for output that is not a preview.</returns>
function PreviewBanner(const pDoc: TRefactorPreviewDoc; pExitCode: Integer): string;

/// <summary>The one line about an apply run.</summary>
/// <param name="pExitCode">Its exit code.</param>
/// <param name="pOutput">What it printed.</param>
/// <returns>'Applied.' for 0. For a form command that wrote and could not read another form file, which ends with 2: what was written and the form files
/// that were not read, the first three with the reason. Else 'Apply ended with exit code N -- see the output.'</returns>
function ApplyBanner(pExitCode: Integer; const pOutput: string): string;

/// <summary>The file list row of one previewed file.</summary>
/// <param name="pFile">The file.</param>
/// <returns>'&lt;name&gt;  (N hunk(s), +A -R)'; a created file (2.2 D07): '&lt;name&gt;  (new, +A)'.</returns>
function PreviewFileCaption(const pFile: TRefactorPreviewFile): string;

/// <summary>The memo text of one previewed file: every hunk under its '@@ -os,ol +ns,nl @@' header.</summary>
/// <param name="pFile">The file.</param>
/// <returns>The text, lines joined by CRLF.</returns>
function PreviewHunkText(const pFile: TRefactorPreviewFile): string;


implementation

uses
  System.SysUtils,
  System.JSON,
  DragLint.Plugin.CmdQuote;

const
  PREVIEW_SCHEMA = 'refactor-preview/1';
  CLI_RESULT_SCHEMA = 'drag-lint/cli-result/1'; { how a verb answers --preview-json when it has no preview }
  PREVIEW_FLAG = '--preview-json';
  MAX_BANNER_NOTES = 3;
  DEFAULT_LIST_SEP = ',';
  DEFAULT_CELL_SEP = ':';
  GRID_CELL_SEP = #9;

class function TRefactorField.Edit(const pCaption, pFlag, pValue: string; pRequired: Boolean): TRefactorField;
begin
  Result:= Default(TRefactorField);
  Result.Caption:= pCaption;
  Result.Flag:= pFlag;
  Result.Kind:= rfkEdit;
  Result.Value:= pValue;
  Result.Required:= pRequired;
end;

class function TRefactorField.Check(const pCaption, pFlag: string; pChecked, pNegate: Boolean): TRefactorField;
begin
  Result:= Default(TRefactorField);
  Result.Caption:= pCaption;
  Result.Flag:= pFlag;
  Result.Kind:= rfkCheck;
  Result.Value:= if pChecked then '1' else '';
  Result.Negate:= pNegate;
end;

function TRefactorPreviewDoc.Paths: TArray<string>;
begin
  SetLength(Result, Length(Files));
  for var I: Integer:= 0 to High(Files) do Result[I]:= Files[I].Path;
end;

function ValueAt(const pValues: TArray<string>; pIndex: Integer): string;
begin
  Result:= if pIndex <= High(pValues) then pValues[pIndex] else '';
end;

function SepOf(const pField: TRefactorField): string;
begin
  if pField.ValueSep <> '' then Exit(pField.ValueSep);
  Result:= if pField.Kind = rfkGrid then DEFAULT_CELL_SEP else DEFAULT_LIST_SEP;
end;

procedure AddArg(var pArgs: TArray<string>; const pFlag, pValue: string);
begin
  if pFlag <> '' then pArgs:= pArgs + [pFlag];
  pArgs:= pArgs + [pValue];
end;

function RefactorFieldActive(const pFields: TArray<TRefactorField>; const pValues: TArray<string>; pIndex: Integer): Boolean;
begin
  if (pIndex < 0) or (pIndex > High(pFields)) then Exit(False);
  var W: Integer:= pFields[pIndex].WhenField;
  Result:= (W = 0) or SameText(ValueAt(pValues, W - 1), pFields[pIndex].WhenValue);
end;

function RefactorArgs(const pFields: TArray<TRefactorField>; const pValues: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pFields) do
  begin
    var V: string:= ValueAt(pValues, I);
    if pFields[I].NoArg or not RefactorFieldActive(pFields, pValues, I) then Continue;
    if pFields[I].Kind = rfkCheck then
    begin
      if (V <> '') <> pFields[I].Negate then Result:= Result + [pFields[I].Flag];
      Continue;
    end;
    if V = '' then Continue;
    case pFields[I].Kind of
      rfkChecklist:
        AddArg(Result, pFields[I].Flag, V.Replace(sLineBreak, SepOf(pFields[I])).Replace(#10, SepOf(pFields[I])));
      rfkGrid:
        for var Row: string in V.Split([#13#10, #10]) do
          if Row.Replace(GRID_CELL_SEP, '').Trim <> '' then
            AddArg(Result, pFields[I].Flag, Row.Replace(GRID_CELL_SEP, SepOf(pFields[I])));
    else
      AddArg(Result, pFields[I].Flag, V);
    end;
  end;
end;

function BuildPreviewCmdLine(const pSpec: TRefactorDialogSpec; const pValues: TArray<string>): string;
begin
  Result:= '"' + pSpec.ExePath + '" ' + QuoteCmdArg(pSpec.Verb);
  for var A: string in pSpec.FixedArgs do Result:= Result + ' ' + QuoteCmdArg(A);
  var Args: TArray<string>:= nil;
  if not Assigned(pSpec.Compose) then Args:= RefactorArgs(pSpec.Fields, pValues)
  else if pSpec.Compose(pValues, Args) <> '' then Args:= nil;
  for var A: string in Args do Result:= Result + ' ' + QuoteCmdArg(A);
  Result:= Result + ' ' + PREVIEW_FLAG;
end;

function ValuesError(const pSpec: TRefactorDialogSpec; const pValues: TArray<string>): string;
begin
  Result:= MissingRequiredField(pSpec.Fields, pValues);
  if Result <> '' then Exit('Fill in ' + Result + ' first.');
  if not Assigned(pSpec.Compose) then Exit('');
  var Args: TArray<string>:= nil;
  Result:= pSpec.Compose(pValues, Args);
end;

function MissingRequiredField(const pFields: TArray<TRefactorField>; const pValues: TArray<string>): string;
begin
  for var I: Integer:= 0 to High(pFields) do
    if pFields[I].Required and (Trim(ValueAt(pValues, I)) = '') and RefactorFieldActive(pFields, pValues, I) then
      Exit(pFields[I].Caption);
  Result:= '';
end;

function Invalid(const pWhy: string): TRefactorPreviewDoc;
begin
  Result:= Default(TRefactorPreviewDoc);
  Result.ParseError:= pWhy;
end;

// The JSON object in an interleaved output: from the first line that starts with an open brace to the last close brace.
function JsonSpan(const pOutput: string): string;
var
  First: Integer;
  Last : Integer;
begin
  Result:= '';
  First:= if pOutput.StartsWith('{') then 1 else Pos(#10'{', pOutput);
  if First = 0 then Exit;
  if pOutput[First] = #10 then Inc(First);
  Last:= pOutput.LastIndexOf('}') + 1;
  if Last > First then Result:= Copy(pOutput, First, Last - First + 1);
end;

function IntOf(const pObj: TJSONObject; const pName: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= pObj.GetValue(pName);
  if V is TJSONNumber then Result:= TJSONNumber(V).AsInt;
end;

function StrOf(const pObj: TJSONObject; const pName: string): string;
begin
  Result:= '';
  var V: TJSONValue:= pObj.GetValue(pName);
  if V is TJSONString then Result:= TJSONString(V).Value;
end;

function ParseFile(const pObj: TJSONObject): TRefactorPreviewFile;
begin
  Result:= Default(TRefactorPreviewFile);
  Result.Path:= StrOf(pObj, 'path');
  Result.Created:= pObj.GetValue('created') is TJSONTrue;
  Result.MovedTo:= StrOf(pObj, 'moved_to');
  Result.Encoding:= StrOf(pObj, 'encoding');
  Result.LineBreak:= StrOf(pObj, 'line_break');
  var Arr: TJSONValue:= pObj.GetValue('hunks');
  if Arr is not TJSONArray then Exit;
  for var V: TJSONValue in TJSONArray(Arr) do
  begin
    if V is not TJSONObject then Continue;
    var H: TRefactorHunk;
    H.OldStart:= IntOf(TJSONObject(V), 'old_start');
    H.OldLines:= IntOf(TJSONObject(V), 'old_lines');
    H.NewStart:= IntOf(TJSONObject(V), 'new_start');
    H.NewLines:= IntOf(TJSONObject(V), 'new_lines');
    H.Text:= StrOf(TJSONObject(V), 'text');
    Result.Hunks:= Result.Hunks + [H];
  end;
end;

// The message lines of a drag-lint/cli-result/1 document as one text.
function CliResultText(const pObj: TJSONObject): string;
begin
  var Parts: TArray<string>:= [];
  var Lines: TJSONValue:= pObj.GetValue('lines');
  if Lines is TJSONArray then
    for var Line: TJSONValue in TJSONArray(Lines) do Parts:= Parts + [Line.Value];
  Result:= string.Join(' ', Parts);
  if Result = '' then Result:= 'the engine gave no reason';
end;

function ParseRefactorPreview(const pOutput: string): TRefactorPreviewDoc;
var
  Root: TJSONValue;
begin
  var Span: string:= JsonSpan(pOutput);
  if Span = '' then Exit(Invalid('the engine printed no preview'));
  Root:= TJSONObject.ParseJSONValue(Span);
  try
    if Root is not TJSONObject then Exit(Invalid('the preview is not valid JSON'));
    var Obj: TJSONObject:= TJSONObject(Root);
    { The verb ended before it had a preview: the engine wraps its message lines. They are the answer. }
    if StrOf(Obj, 'schema') = CLI_RESULT_SCHEMA then Exit(Invalid(CliResultText(Obj)));
    if StrOf(Obj, 'schema') <> PREVIEW_SCHEMA then
      Exit(Invalid('not a ' + PREVIEW_SCHEMA + ' document (schema "' + StrOf(Obj, 'schema') + '")'));
    Result:= Default(TRefactorPreviewDoc);
    Result.Valid:= True;
    Result.Verb:= StrOf(Obj, 'verb');
    Result.Target:= StrOf(Obj, 'target');
    Result.ApplyCmd:= StrOf(Obj, 'apply_cmd');
    var Ref: TJSONValue:= Obj.GetValue('refused');
    Result.Refused:= Ref is TJSONObject;
    if Result.Refused then
    begin
      Result.RefusalCode:= StrOf(TJSONObject(Ref), 'code');
      Result.RefusalReason:= StrOf(TJSONObject(Ref), 'reason');
    end;
    var Arr: TJSONValue:= Obj.GetValue('files');
    if (Arr is TJSONArray) and not Result.Refused then
      for var V: TJSONValue in TJSONArray(Arr) do
        if V is TJSONObject then Result.Files:= Result.Files + [ParseFile(TJSONObject(V))];
    var NoteList: TJSONValue:= Obj.GetValue('notes');
    if NoteList is TJSONArray then
      for var V: TJSONValue in TJSONArray(NoteList) do
        if (V is TJSONObject) and (StrOf(TJSONObject(V), 'possible_reason') <> '') then Result.Notes:= Result.Notes + [StrOf(TJSONObject(V), 'possible_reason')];
  finally
    Root.Free;
  end;
end;

{ Equal length and equal strings, element by element (case-sensitive). }
function SameValues(const pA, pB: TArray<string>): Boolean;
begin
  if Length(pA) <> Length(pB) then Exit(False);
  for var I: Integer:= 0 to High(pA) do
    if pA[I] <> pB[I] then Exit(False);
  Result:= True;
end;

function CanApplyPreview(const pDoc: TRefactorPreviewDoc; const pPreviewedValues, pCurrentValues: TArray<string>): Boolean;
begin
  Result:= pDoc.Valid and not pDoc.Refused and (Length(pDoc.Files) > 0) and (Trim(pDoc.ApplyCmd) <> '')
    and SameValues(pPreviewedValues, pCurrentValues);
end;

function HunkCount(const pDoc: TRefactorPreviewDoc): Integer;
begin
  Result:= 0;
  for var F: TRefactorPreviewFile in pDoc.Files do Inc(Result, Length(F.Hunks));
end;

function ApplyBanner(pExitCode: Integer; const pOutput: string): string;
const
  FILES_NOT_READ = 2;
  WRITTEN = 'applied: ';
  { how form-realign, form-colours and font-replace begin the line about such a file }
  LEFT_OUT: array[0..1] of string = ('could not be read: ', 'not read to its end: ');
  NAMED = 3;
begin
  if pExitCode = 0 then Exit('Applied.');
  Result:= Format('Apply ended with exit code %d -- see the output.', [pExitCode]);
  if pExitCode <> FILES_NOT_READ then Exit;
  var Written_: string:= '';
  var Names: TArray<string>:= nil;
  var Count: Integer:= 0;
  for var Line in pOutput.Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
  begin
    if Line.StartsWith(WRITTEN) then Written_:= Line.Substring(WRITTEN.Length).TrimRight([' ', '.']);
    for var Head in LEFT_OUT do
      if Line.StartsWith(Head) then
      begin
        Inc(Count);
        if Count <= NAMED then Names:= Names + [Line];
      end;
  end;
  if (Written_ = '') or (Count = 0) then Exit;
  Result:= Format('Applied: %s. %d form file(s) could not be read, or not to the end: %s%s.', [Written_, Count, string.Join('; ', Names), if Count > NAMED then Format(' and %d more', [Count - NAMED]) else '']);
end;

function PreviewBanner(const pDoc: TRefactorPreviewDoc; pExitCode: Integer): string;
begin
  if not pDoc.Valid then Exit(Format('No preview: %s (exit code %d).', [pDoc.ParseError, pExitCode]));
  if pDoc.Refused then Exit(Format('Refused (%s): %s', [pDoc.RefusalCode, pDoc.RefusalReason]));
  if Length(pDoc.Files) = 0 then Exit('Nothing to change.');
  Result:= Format('%d file(s), %d change(s). Check them, then Apply.', [Length(pDoc.Files), HunkCount(pDoc)]);
  for var I: Integer:= 0 to High(pDoc.Notes) do
  begin
    if I = MAX_BANNER_NOTES then Exit(Result + sLineBreak + Format('... and %d more note(s)', [Length(pDoc.Notes) - I]));
    Result:= Result + sLineBreak + pDoc.Notes[I];
  end;
end;

function PreviewFileCaption(const pFile: TRefactorPreviewFile): string;
var
  Added  : Integer;
  Removed: Integer;
begin
  Added:= 0;
  Removed:= 0;
  for var H: TRefactorHunk in pFile.Hunks do
    for var L: string in H.Text.Split([#10]) do
      if L.StartsWith('+') then Inc(Added)
      else if L.StartsWith('-') then Inc(Removed);
  if pFile.Created then Exit(Format('%s  (new, +%d)', [ExtractFileName(pFile.Path), Added]));
  if pFile.MovedTo <> '' then
    Exit(Format('%s -> %s  (%d hunk(s), +%d -%d)', [ExtractFileName(pFile.Path), ExtractFileName(pFile.MovedTo), Length(pFile.Hunks), Added, Removed]));
  Result:= Format('%s  (%d hunk(s), +%d -%d)', [ExtractFileName(pFile.Path), Length(pFile.Hunks), Added, Removed]);
end;

function PreviewHunkText(const pFile: TRefactorPreviewFile): string;
begin
  Result:= if pFile.MovedTo = '' then pFile.Path else pFile.Path + sLineBreak + 'gets the name ' + pFile.MovedTo;
  for var H: TRefactorHunk in pFile.Hunks do
    Result:= Result + sLineBreak + Format('@@ -%d,%d +%d,%d @@', [H.OldStart, H.OldLines, H.NewStart, H.NewLines])
      + sLineBreak + H.Text.Replace(#10, sLineBreak);
end;

end.
