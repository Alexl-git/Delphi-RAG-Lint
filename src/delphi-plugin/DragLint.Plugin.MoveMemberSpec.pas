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
  /// <summary>Mode combo value: the member goes to another unit (--to-unit); the 2.1 behaviour.</summary>
  MOVE_MODE_UNIT = 'to unit';
  /// <summary>Mode combo value: the member goes to another class (--to-class, optionally --via).</summary>
  MOVE_MODE_CLASS = 'to class';

/// <summary>The fields of the Move Member dialog, in command-line order: a required Symbol edit (--name), a Mode combo
/// ('to unit' | 'to class', never passed on), a Target unit combo (--to-unit, on in mode 'to unit'), a Target class
/// combo (--to-class) and an optional Via edit (--via), both on in mode 'to class', and a Widen visibility check box
/// (--widen-visibility, unchecked, on in mode 'to class' only).</summary>
/// <param name="pQName">The qualified name to pre-fill ('' when the caret is on nothing).</param>
/// <param name="pUnits">The unit names of the project, offered in the Target unit combo (may be empty).</param>
/// <param name="pClasses">The candidate target classes (MoveMemberClassesSql), offered in the Target class combo (may be empty).</param>
/// <returns>The field list for TRefactorDialogSpec.Fields. With the Mode left at 'to unit' the command line is the one
/// the dialog always built (--name, --to-unit).</returns>
/// <remarks>Preview (--preview-json) shows the declaration leaving, the body arriving and every uses change, or the
/// engine's refusal; Apply is the preview's own apply_cmd (compile gate, backups), never a Save All.</remarks>
function MoveMemberFields(const pQName: string; const pUnits, pClasses: TArray<string>): TArray<TRefactorField>;

/// <summary>The read-only SQL that lists the classes a member of pQName may move to.</summary>
/// <param name="pQName">The member's qualified name, 'unit.TFoo.Member'.</param>
/// <returns>One SELECT of the ancestors of the member's class and the indexed class types of its fields, sorted, free of
/// double quotes; '' when pQName has no class part or holds a character outside identifiers, dots and generics.</returns>
function MoveMemberClassesSql(const pQName: string): string;

/// <summary>Reads the output of `drag-lint sql --json` for MoveMemberClassesSql.</summary>
/// <param name="pJson">The engine output (rows are positional arrays; column 0 is the class name).</param>
/// <param name="pClasses">The distinct, non-empty class names in row order; empty when False.</param>
/// <returns>False when pJson is not a JSON object with a rows array.</returns>
function ParseMoveMemberClasses(const pJson: string; out pClasses: TArray<string>): Boolean;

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

function MoveMemberFields(const pQName: string; const pUnits, pClasses: TArray<string>): TArray<TRefactorField>;
const
  MODE_FIELD = 2;  // 1-based index of the Mode field in the list below
begin
  var Mode: TRefactorField:= Default(TRefactorField);
  Mode.Caption:= 'Move';
  Mode.Kind:= rfkCombo;
  Mode.Items:= [MOVE_MODE_UNIT, MOVE_MODE_CLASS];
  Mode.Value:= MOVE_MODE_UNIT;
  Mode.NoArg:= True;
  var Target: TRefactorField:= Default(TRefactorField);
  Target.Caption:= 'Target unit';
  Target.Flag:= '--to-unit';
  Target.Kind:= rfkCombo;
  Target.Items:= pUnits;
  Target.Required:= True;
  Target.WhenField:= MODE_FIELD;
  Target.WhenValue:= MOVE_MODE_UNIT;
  var TargetClass: TRefactorField:= Default(TRefactorField);
  TargetClass.Caption:= 'Target class';
  TargetClass.Flag:= '--to-class';
  TargetClass.Kind:= rfkCombo;
  TargetClass.Items:= pClasses;
  TargetClass.Required:= True;
  TargetClass.WhenField:= MODE_FIELD;
  TargetClass.WhenValue:= MOVE_MODE_CLASS;
  var Via: TRefactorField:= TRefactorField.Edit('Via field (optional)', '--via', '', False);
  Via.WhenField:= MODE_FIELD;
  Via.WhenValue:= MOVE_MODE_CLASS;
  var Widen: TRefactorField:= TRefactorField.Check('Widen visibility', '--widen-visibility', False, False);
  Widen.WhenField:= MODE_FIELD;
  Widen.WhenValue:= MOVE_MODE_CLASS;
  Result:= [TRefactorField.Edit('Symbol', '--name', pQName, True), Mode, Target, TargetClass, Via, Widen];
end;

function MoveMemberClassesSql(const pQName: string): string;
const
  CLASS_SQL =
    'SELECT DISTINCT s.name FROM symbols s WHERE s.id IN (WITH RECURSIVE anc(sid) AS (' +
    'SELECT a.ancestor_symbol_id FROM type_ancestors a JOIN symbols c ON c.id = a.symbol_id WHERE c.qualified_name = ''%0:s'' ' +
    'UNION SELECT a.ancestor_symbol_id FROM type_ancestors a JOIN anc ON a.symbol_id = anc.sid) ' +
    'SELECT sid FROM anc WHERE sid IS NOT NULL) ' +
    'UNION SELECT DISTINCT f.signature FROM symbols f JOIN symbols c ON c.id = f.parent_id ' +
    'WHERE c.qualified_name = ''%0:s'' AND f.kind = ''field'' ' +
    'AND f.signature IN (SELECT name FROM symbols WHERE kind = ''class'') ORDER BY 1';
begin
  Result:= '';
  var Dot: Integer:= pQName.LastIndexOf('.');
  if Dot <= 0 then Exit;
  var ClassName: string:= pQName.Substring(0, Dot);
  for var Ch: Char in ClassName do
    if not (CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '<', '>', ',']) or (Ch > #127)) then Exit;
  Result:= Format(CLASS_SQL, [ClassName]);
end;

function MoveMemberUnitsSql: string;
begin
  Result:= 'SELECT DISTINCT name FROM symbols WHERE kind = ''unit'' ORDER BY name';
end;

function ParseMoveMemberClasses(const pJson: string; out pClasses: TArray<string>): Boolean;
begin
  Result:= ParseMoveMemberUnits(pJson, pClasses);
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
