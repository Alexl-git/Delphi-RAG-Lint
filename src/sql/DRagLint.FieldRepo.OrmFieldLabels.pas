unit DRagLint.FieldRepo.OrmFieldLabels;

{ 2.16 FIELDREPO316: the labels of the repository as attributes of the generated row classes:

    [FieldLabel('Qty', 'Quantity ordered')]
    property QTY: Integer read GetQTY write SetQTY;

  The attribute class stands in uMicFieldLabels, which the generator writes when it is absent. An attribute whose unit is missing in
  the uses clause is dropped by the compiler with a warning only (W1074), so the unit is always listed with it. }

interface

const
  /// <summary>The DL_META key of the stored --field-labels value; '' = each unit keeps what it has.</summary>
  ORM_FIELD_LABELS_META_KEY = 'field_labels';
  /// <summary>Unit (and file stem) of the attribute and of the function that reads it.</summary>
  ORM_FIELD_LABELS_UNIT = 'uMicFieldLabels';
  /// <summary>The attribute as the generated code spells it.</summary>
  ORM_FIELD_LABEL_NAME = 'FieldLabel';
  /// <summary>The routine of ORM_FIELD_LABELS_UNIT that code of the project can call.</summary>
  ORM_FIELD_LABEL_ROUTINE = 'FieldLabelOf';

/// <summary>The attribute line of one property.</summary>
/// <param name="pShort">DISPLAY_LABEL; '' = none.</param>
/// <param name="pLong">LONG_LABEL; '' = none.</param>
/// <returns>`[FieldLabel('short')]` or `[FieldLabel('short', 'long')]` without indent; '' when both are empty. Pure ASCII: another
/// letter is written as its number (#228).</returns>
function OrmFieldLabelLine(const pShort, pLong: string): string;

/// <summary>True when a unit has label attributes.</summary>
/// <param name="pText">Text of the unit.</param>
/// <returns>False when the name stands in a comment only.</returns>
function OrmHasFieldLabels(const pText: string): Boolean;

/// <summary>What a new text of a unit changes in its labels.</summary>
/// <param name="pOld">Text of the unit as it is.</param>
/// <param name="pNew">Text as planned.</param>
/// <returns>One line per property in the order of the new text, then those that lose theirs:
/// `label QTY: 'Qty' -> 'Qty', 'Quantity ordered'`; `(none)` stands for a missing attribute. nil when the old text has no label or
/// nothing differs.</returns>
function OrmFieldLabelChanges(const pOld, pNew: string): TArray<string>;

/// <summary>The unit ORM_FIELD_LABELS_UNIT.</summary>
/// <returns>Its lines.</returns>
function OrmFieldLabelsUnit: TArray<string>;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.Generics.Collections;

const
  { the attribute and the property behind it; a doc region or another attribute can stand between them }
  LABELLED = '^[ \t]*\[' + ORM_FIELD_LABEL_NAME + '\((?<label>.*)\)\][ \t]*\r?\n[ \t]*property[ \t]+(?<name>\w+)';
  LAST_ASCII = #126;
  FIRST_PRINTABLE = ' ';
  NO_LABEL = '(none)';

  TEXT_UNIT: TArray<string> = [
    'unit uMicFieldLabels;',
    '',
    '{ Written by drag-lint (repo gen-orm / update-orm --field-labels on) when a generated unit uses it, and kept when it exists. }',
    '',
    'interface',
    '',
    'type',
    '  /// <summary>The labels of a column, as the field repository holds them.</summary>',
    '  FieldLabelAttribute = class(TCustomAttribute)',
    '  strict private',
    '    FShortText: string;',
    '    FLongText: string;',
    '  public',
    '    /// <summary>Called by the compiler for [FieldLabel(...)] in front of a property.</summary>',
    '    /// <param name="pShort">The caption of grids and forms.</param>',
    '    /// <param name="pLong">The text for places with room, such as a hint; '''' = none.</param>',
    '    constructor Create(const pShort: string; const pLong: string = '''');',
    '    /// <summary>The caption of grids and forms; '''' = none.</summary>',
    '    property ShortText: string read FShortText;',
    '    /// <summary>The text for places with room; '''' = none.</summary>',
    '    property LongText: string read FLongText;',
    '  end;',
    '',
    '/// <summary>Reads the labels of a property.</summary>',
    '/// <param name="pClass">A generated row class.</param>',
    '/// <param name="pProperty">Name of the property; case does not count.</param>',
    '/// <param name="pShort">The short label; '''' = none.</param>',
    '/// <param name="pLong">The long label, else the short one.</param>',
    '/// <returns>True when the property has a label.</returns>',
    'function FieldLabelOf(pClass: TClass; const pProperty: string; out pShort, pLong: string): Boolean;',
    '',
    'implementation',
    '',
    'uses',
    '  System.Rtti;',
    '',
    'constructor FieldLabelAttribute.Create(const pShort, pLong: string);',
    'begin',
    '  inherited Create;',
    '  FShortText := pShort;',
    '  FLongText := pLong;',
    'end;',
    '',
    'function FieldLabelOf(pClass: TClass; const pProperty: string; out pShort, pLong: string): Boolean;',
    'var',
    '  VContext: TRttiContext;',
    '  VProperty: TRttiProperty;',
    '  VAttribute: TCustomAttribute;',
    'begin',
    '  pShort := '''';',
    '  pLong := '''';',
    '  Result := False;',
    '  VContext := TRttiContext.Create;',
    '  try',
    '    VProperty := VContext.GetType(pClass).GetProperty(pProperty);',
    '    if VProperty = nil then',
    '    begin',
    '      Exit;',
    '    end;',
    '    for VAttribute in VProperty.GetAttributes do',
    '    begin',
    '      if VAttribute is FieldLabelAttribute then',
    '      begin',
    '        pShort := FieldLabelAttribute(VAttribute).ShortText;',
    '        pLong := FieldLabelAttribute(VAttribute).LongText;',
    '        if pLong = '''' then',
    '        begin',
    '          pLong := pShort;',
    '        end;',
    '        Exit(True);',
    '      end;',
    '    end;',
    '  finally',
    '    VContext.Free;',
    '  end;',
    'end;',
    '',
    'end.'];

{ A Pascal string constant in 7-bit ASCII: 'Stra'#223'e'. }
function Literal(const pText: string): string;
var
  VText: TStringBuilder;
  VChar: Char;
  VIsOpen: Boolean;
begin
  VText := TStringBuilder.Create;
  try
    VIsOpen := False;
    for VChar in pText do
    begin
      if ((VChar >= FIRST_PRINTABLE) and (VChar <= LAST_ASCII)) <> VIsOpen then
      begin
        VText.Append('''');
        VIsOpen := not VIsOpen;
      end;
      if not VIsOpen then
        VText.Append('#').Append(Ord(VChar))
      else if VChar = '''' then
        VText.Append('''''')
      else
        VText.Append(VChar);
    end;
    if VIsOpen then
      VText.Append('''');
    Result := if VText.Length = 0 then '''''' else VText.ToString;
  finally
    VText.Free;
  end;
end;

function OrmFieldLabelLine(const pShort, pLong: string): string;
begin
  if (pShort = '') and (pLong = '') then
    Exit('');
  Result := '[' + ORM_FIELD_LABEL_NAME + '(' + Literal(pShort) + (if pLong = '' then '' else ', ' + Literal(pLong)) + ')]';
end;

{ Property name in upper case -> its label as written. }
function LabelsOf(const pText: string; pOrder: TList<string>): TDictionary<string, string>;
var
  VMatch: TMatch;
begin
  Result := TDictionary<string, string>.Create;
  for VMatch in TRegEx.Matches(pText, LABELLED, [roIgnoreCase, roMultiLine]) do
  begin
    Result.AddOrSetValue(VMatch.Groups['name'].Value.ToUpper, VMatch.Groups['label'].Value);
    if not pOrder.Contains(VMatch.Groups['name'].Value.ToUpper) then
      pOrder.Add(VMatch.Groups['name'].Value.ToUpper);
  end;
end;

function OrmHasFieldLabels(const pText: string): Boolean;
begin
  Result := TRegEx.IsMatch(pText, LABELLED, [roIgnoreCase, roMultiLine]);
end;

function OrmFieldLabelChanges(const pOld, pNew: string): TArray<string>;
var
  VOld, VNew: TDictionary<string, string>;
  VOrder: TList<string>;
  VName, VBefore, VAfter: string;
begin
  Result := nil;
  if not OrmHasFieldLabels(pOld) then
    Exit;
  VOld := nil;
  VNew := nil;
  VOrder := TList<string>.Create;
  try
    VNew := LabelsOf(pNew, VOrder);
    VOld := LabelsOf(pOld, VOrder);
    for VName in VOrder do
    begin
      if not VOld.TryGetValue(VName, VBefore) then
        VBefore := NO_LABEL;
      if not VNew.TryGetValue(VName, VAfter) then
        VAfter := NO_LABEL;
      if VBefore <> VAfter then
        Result := Result + [Format('label %s: %s -> %s', [VName, VBefore, VAfter])];
    end;
  finally
    VNew.Free;
    VOld.Free;
    VOrder.Free;
  end;
end;

function OrmFieldLabelsUnit: TArray<string>;
begin
  Result := TEXT_UNIT;
end;

end.