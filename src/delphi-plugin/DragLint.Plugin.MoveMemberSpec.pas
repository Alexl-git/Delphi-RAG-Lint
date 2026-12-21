unit DragLint.Plugin.MoveMemberSpec;

{ Pure part of the Move Member command (2.1 row F22): the dialog fields, the project-unit query and its parser. No
  ToolsAPI and no VCL, so DLTester links it; the command unit DragLint.Plugin.Cmd.MoveMember holds the IDE glue. }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The engine verb of Move Member.</summary>
  MOVE_MEMBER_VERB = 'move-member';
  /// <summary>The command as the user knows it; names it in the dialog title and the unsaved-buffer refusal.</summary>
  MOVE_MEMBER_WHAT = 'Move Member';
  /// <summary>The menu caption under drag-lint > Refactor.</summary>
  MOVE_MEMBER_CAPTION = 'Move Member...';

/// <summary>The fields of the Move Member dialog: a required Symbol edit (--name) and a required Target unit combo (--to-unit).</summary>
/// <param name="pQName">The qualified name to pre-fill ('' when the caret is on nothing).</param>
/// <param name="pUnits">The unit names of the project, offered in the combo (may be empty; the combo is then editable text only by the dialog's choice).</param>
/// <returns>The field list for TRefactorDialogSpec.Fields, in command-line order.</returns>
/// <remarks>Preview (--preview-json) shows the declaration leaving, the body arriving and every uses change, or the
/// engine's refusal; Apply is the preview's own apply_cmd (compile gate, backups), never a Save All.</remarks>
function MoveMemberFields(const pQName: string; const pUnits: TArray<string>): TArray<TRefactorField>;

/// <summary>The read-only SQL that lists the unit names of the project database.</summary>
/// <returns>One SELECT of the names of the kind 'unit' symbols, sorted; free of double quotes so it survives a quoted argument.</returns>
function MoveMemberUnitsSql: string;

/// <summary>Reads the output of `drag-lint sql --json` for MoveMemberUnitsSql.</summary>
/// <param name="pJson">The engine output (rows are positional arrays; column 0 is the unit name).</param>
/// <param name="pUnits">The distinct, non-empty unit names in row order; empty when False.</param>
/// <returns>False when pJson is not a JSON object with a rows array.</returns>
function ParseMoveMemberUnits(const pJson: string; out pUnits: TArray<string>): Boolean;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections;

function MoveMemberFields(const pQName: string; const pUnits: TArray<string>): TArray<TRefactorField>;
begin
  var Target: TRefactorField:= Default(TRefactorField);
  Target.Caption:= 'Target unit';
  Target.Flag:= '--to-unit';
  Target.Kind:= rfkCombo;
  Target.Items:= pUnits;
  Target.Required:= True;
  Result:= [TRefactorField.Edit('Symbol', '--name', pQName, True), Target];
end;

function MoveMemberUnitsSql: string;
begin
  Result:= 'SELECT DISTINCT name FROM symbols WHERE kind = ''unit'' ORDER BY name';
end;

function ParseMoveMemberUnits(const pJson: string; out pUnits: TArray<string>): Boolean;  // dl:ok duplicate-code@0379 -- measured 189 tokens; sibling spec builder of ExtractSuperclassSpec with the same field walk, a shared helper is outside this cleanup
var
  LDoc : TJSONValue;
  LRows: TJSONArray;
  LRow : TJSONValue;
  LSeen: TList<string>;
begin
  SetLength(pUnits, 0);
  Result:= False;
  LDoc:= TJSONObject.ParseJSONValue(pJson);
  try
    if LDoc is not TJSONObject then Exit;
    if not TJSONObject(LDoc).TryGetValue<TJSONArray>('rows', LRows) then Exit;
    Result:= True;
    LSeen:= TList<string>.Create;
    try
      for LRow in LRows do
        if (LRow is TJSONArray) and (TJSONArray(LRow).Count > 0) then
        begin
          var LName: string:= TJSONArray(LRow).Items[0].Value;
          if (LName <> '') and not LSeen.Contains(LName) then LSeen.Add(LName);
        end;
      pUnits:= LSeen.ToArray;
    finally
      LSeen.Free;
    end;
  finally
    LDoc.Free;
  end;
end;

end.
