unit DragLint.Plugin.ExtractSuperclassSpec;

{ Pure part of the Extract Superclass command (2.1 row F19): the dialog fields, the member query of a class and its
  parser. No ToolsAPI and no VCL, so DLTester links it; the command unit DragLint.Plugin.Cmd.ExtractSuperclass holds
  the IDE glue. }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The engine verb of Extract Superclass.</summary>
  EXTRACT_SUPERCLASS_VERB = 'extract-superclass';
  /// <summary>The command as the user knows it; names it in the dialog title and the unsaved-buffer refusal.</summary>
  EXTRACT_SUPERCLASS_WHAT = 'Extract Superclass';
  /// <summary>The menu caption under drag-lint > Refactor.</summary>
  EXTRACT_SUPERCLASS_CAPTION = 'Extract Superclass...';

/// <summary>The fields of the Extract Superclass dialog: Class (--class), Base class (--name) and a Members check list (--members).</summary>
/// <param name="pClass">The class to pre-fill (unit.TFoo or a bare name; '' when the caret is on nothing).</param>
/// <param name="pBaseName">The new base class name to pre-fill.</param>
/// <param name="pMembers">The members offered in the check list (may be empty; the engine then refuses the empty selection).</param>
/// <returns>The field list for TRefactorDialogSpec.Fields, in command-line order. All three are required; no member is pre-ticked.</returns>
/// <remarks>Preview (--preview-json) shows the new base class, the moved members and the changed class head, or the
/// engine's refusal; Apply is the preview's own apply_cmd (compile gate, backups), never a Save All.</remarks>
function ExtractSuperclassFields(const pClass, pBaseName: string; const pMembers: TArray<string>): TArray<TRefactorField>;

/// <summary>The suggested name of the new base class.</summary>
/// <param name="pClass">The class reference (unit.TFoo or TFoo).</param>
/// <returns>The bare class name plus 'Base' (TFoo gives TFooBase); '' for an empty reference.</returns>
function DefaultBaseName(const pClass: string): string;

/// <summary>The bare class name of a class reference.</summary>
/// <param name="pClass">unit.TFoo or TFoo.</param>
/// <returns>The part after the last dot.</returns>
function BareClassName(const pClass: string): string;

/// <summary>The read-only SQL that lists the pull-up candidates (fields, methods, properties) of a class of the project database.</summary>
/// <param name="pClass">The class reference; only its bare name is used.</param>
/// <returns>One SELECT in declaration order, free of double quotes so it survives a quoted argument; '' when the bare name is not an identifier.</returns>
function ClassMembersSql(const pClass: string): string;

/// <summary>Reads the output of `drag-lint sql --json` for ClassMembersSql.</summary>
/// <param name="pJson">The engine output (rows are positional arrays; column 0 is the member name).</param>
/// <param name="pMembers">The distinct, non-empty member names in row order (overloads once); empty when False.</param>
/// <returns>False when pJson is not a JSON object with a rows array.</returns>
function ParseClassMembers(const pJson: string; out pMembers: TArray<string>): Boolean;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections;

function BareClassName(const pClass: string): string;
begin
  var P: Integer:= pClass.LastIndexOf('.');
  Result:= pClass.Substring(P + 1).Trim;
end;

function DefaultBaseName(const pClass: string): string;
begin
  Result:= BareClassName(pClass);
  if Result <> '' then Result:= Result + 'Base';
end;

function ExtractSuperclassFields(const pClass, pBaseName: string; const pMembers: TArray<string>): TArray<TRefactorField>;
begin
  var Members: TRefactorField:= TRefactorField.Edit('Members', '--members', '', True);
  Members.Kind:= rfkChecklist;
  Members.Items:= pMembers;
  Result:= [TRefactorField.Edit('Class', '--class', pClass, True),
    TRefactorField.Edit('Base class', '--name', pBaseName, True), Members];
end;

function IsIdentifier(const pName: string): Boolean;
begin
  Result:= pName <> '';
  for var C: Char in pName do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Exit(False);
  if Result and CharInSet(pName[1], ['0'..'9']) then Result:= False;
end;

function ClassMembersSql(const pClass: string): string;
begin
  var Bare: string:= BareClassName(pClass);
  if not IsIdentifier(Bare) then Exit('');
  Result:= 'SELECT m.name FROM symbols m JOIN symbols c ON c.id = m.parent_id WHERE c.kind = ''class'' AND c.name = ''' +
    Bare + ''' AND m.kind IN (''field'', ''method'', ''property'') ORDER BY c.id, m.start_line';
end;

function ParseClassMembers(const pJson: string; out pMembers: TArray<string>): Boolean;
var
  LDoc : TJSONValue;
  LRows: TJSONArray;
  LRow : TJSONValue;
  LSeen: TList<string>;
begin
  SetLength(pMembers, 0);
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
      pMembers:= LSeen.ToArray;
    finally
      LSeen.Free;
    end;
  finally
    LDoc.Free;
  end;
end;

end.