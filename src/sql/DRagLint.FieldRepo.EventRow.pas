unit DRagLint.FieldRepo.EventRow;

{ drag-lint 2.9 -- lane FEV29-B: what the generated units need to run stored event code without a form.

  Stored event code works on TField components. A row object of the ORM has typed properties and no fields, so the generated
  units put its values into a dataset with one row, run the code on that and take the changed columns back. The code then is
  the same text on both sides, and a conversion such as AsFloat gives the same result.

  This unit knows how a column of each type gets into that row and back, and it holds the text of the unit uMicFieldEvents. }

interface

uses
  DRagLint.FieldRepo.OrmGen; // dl:unit DRagLint.FieldRepo.OrmGen accepted -- the columns come from that generator

const
  /// <summary>The unit with TMicEventRow. It is written once and kept when it exists.</summary>
  EVENT_ROW_UNIT = 'uMicFieldEvents';

type
  /// <summary>One field of the generated row.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFevField = record
    /// <summary>FIELD_NAME, the name stored code uses in a macro.</summary>
    Column: string;
    /// <summary>The name as an identifier of the generated unit.</summary>
    Ident: string;
    /// <summary>The arguments of TMicEventRow.Add behind the name, e.g. `ftWideString, 8000`; '' = no field can hold it.</summary>
    FieldType: string;
    /// <summary>The TField property that has the value, e.g. AsInteger.</summary>
    Accessor: string;
    /// <summary>The Delphi type of the value.</summary>
    ValueType: string;
    /// <summary>The statement that puts the property into the row, %0:s = the field, %1:s = the object.</summary>
    Load: string;
    /// <summary>The statement that takes it back; it stands in a method of the row class.</summary>
    Store: string;
    /// <summary>True when an object value without content is NULL in the row, so that IsNull can be true.</summary>
    KnowsNull: Boolean;
  end;

/// <summary>The row field of a column of the table.</summary>
/// <param name="pColumn">The column, from TOrmGenerator.BinFields.</param>
/// <param name="pAsType">FIELD_AS_TYPE; decides how an enumeration is stored.</param>
/// <param name="pFbType">FIELD_TYPE, the Firebird type number; tells a date from a time of day.</param>
/// <param name="pSize">FIELD_SIZE.</param>
/// <returns>The field; FieldType is '' for a picture, a stream or an unknown type.</returns>
function RowFieldOf(const pColumn: TOrmBinField; const pAsType: string; pFbType, pSize: Integer): TFevField;

/// <summary>The row field of a calculated field.</summary>
/// <param name="pName">FIELD_NAME.</param>
/// <param name="pVarType">VAR_TYPE.</param>
/// <param name="pAsType">FIELD_AS_TYPE, used when pVarType is ''.</param>
/// <param name="pFbType">FIELD_TYPE.</param>
/// <param name="pSize">FIELD_SIZE.</param>
/// <returns>The field, without Load and Store; FieldType is '' when the type is not known.</returns>
function CalcFieldOf(const pName, pVarType, pAsType: string; pFbType, pSize: Integer): TFevField;

/// <summary>The text of the unit EVENT_ROW_UNIT.</summary>
/// <returns>The lines.</returns>
function EventRowUnitLines: TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  DRagLint.FieldRepo.OrmNames;

type
  { How a value of some Delphi types gets into a field. %0:s = field, %1:s = object value. }
  TValueRule = record
    VarTypes: string; // ;-separated, upper case
    FieldType: string;
    Accessor: string;
    Filled: string; // when it goes into the row; '' = always
  end;

const
  TEXT_SIZE = 8000; // characters of a string field: longer than a column, so code sees what the user typed
  TEXT_SIZE_MAX = 32000;
  FB_TIME = 13;
  FB_DATE = 12;
  ASBYTE = 'AsByte';
  RULES: array[0..10] of TValueRule = (
    (VarTypes: ';INTEGER;INT32;SMALLINT;WORD;BYTE;SHORTINT;CARDINAL;'; FieldType: 'ftInteger'; Accessor: 'AsInteger'; Filled: ''),
    (VarTypes: ';INT64;UINT64;LARGEINT;'; FieldType: 'ftLargeint'; Accessor: 'AsLargeInt'; Filled: ''),
    (VarTypes: ';BOOLEAN;'; FieldType: 'ftBoolean'; Accessor: 'AsBoolean'; Filled: ''),
    (VarTypes: ';DOUBLE;SINGLE;EXTENDED;REAL;'; FieldType: 'ftFloat'; Accessor: 'AsFloat'; Filled: ''),
    (VarTypes: ';CURRENCY;'; FieldType: 'ftCurrency'; Accessor: 'AsCurrency'; Filled: ''),
    (VarTypes: ';TBCD;'; FieldType: 'ftFMTBcd'; Accessor: 'AsBCD'; Filled: ''),
    (VarTypes: ';STRING;'; FieldType: 'ftWideString'; Accessor: 'AsString'; Filled: '%1:s <> '''''),
    (VarTypes: ';TDATETIME;TDATE;TTIME;'; FieldType: 'ftDateTime'; Accessor: 'AsDateTime'; Filled: '%1:s <> 0'),
    (VarTypes: ';TSQLTIMESTAMP;'; FieldType: 'ftTimeStamp'; Accessor: 'AsSQLTimeStamp'; Filled: '%1:s.Year <> 0'),
    (VarTypes: ';TSQLTIMESTAMPOFFSET;'; FieldType: 'ftTimeStampOffset'; Accessor: 'AsSQLTimeStampOffset'; Filled: '%1:s.Year <> 0'),
    (VarTypes: ';TBYTES;'; FieldType: 'ftBlob'; Accessor: 'AsBytes'; Filled: 'Length(%1:s) > 0'));
  { FIELD_AS_TYPE of a calculated field without VAR_TYPE -> its type }
  AS_TYPES: array[0..8, 0..1] of string = (('AsInteger', 'Integer'), ('AsLargeInt', 'Int64'), ('AsBoolean', 'Boolean'),
    ('AsFloat', 'Double'), ('AsCurrency', 'Currency'), ('AsBCD', 'TBcd'), ('AsString', 'string'), ('AsDateTime', 'TDateTime'),
    ('AsSQLTimeStamp', 'TSQLTimeStamp'));
  UNIT_LINES: array[0..102] of string = (
    'unit uMicFieldEvents;',
    '',
    '{ Written once by drag-lint (repo gen-orm / update-orm --field-events on) and kept when it exists: change it freely.',
    '  The one-row dataset stored field events and calculations run on when there is no form. }',
    '',
    'interface',
    '',
    'uses',
    '  System.Classes,',
    '  Data.DB,',
    '  FireDAC.Comp.Client;',
    '',
    'type',
    '  /// <summary>One row of a table in memory. The generated EventRow fills it from a row object.</summary>',
    '  /// <remarks>Belongs to the method that creates it, so several threads can run field events at once. One instance is not',
    '  /// thread-safe.</remarks>',
    '  TMicEventRow = class(TFDMemTable)',
    '  strict private',
    '    FKept: TArray<Variant>;',
    '    function SameBytes(const pLeft, pRight: Variant): Boolean;',
    '  public',
    '    /// <summary>An empty dataset without fields.</summary>',
    '    /// <param name="AOwner">Its owner; may be nil.</param>',
    '    constructor Create(AOwner: TComponent); override;',
    '    /// <summary>Adds a field; only before Start.</summary>',
    '    /// <param name="pName">The column.</param>',
    '    /// <param name="pType">Its type.</param>',
    '    /// <param name="pSize">The size of a text.</param>',
    '    procedure Add(const pName: string; pType: TFieldType; pSize: Integer = 0);',
    '    /// <summary>Creates the fields and one row in which every field is NULL.</summary>',
    '    procedure Start;',
    '    /// <summary>Remembers the values as they are now.</summary>',
    '    procedure Keep;',
    '    /// <summary>Whether a field has another value than at the time of Keep.</summary>',
    '    /// <param name="pName">The column.</param>',
    '    /// <returns>True when it has.</returns>',
    '    function Changed(const pName: string): Boolean;',
    '  end;',
    '',
    'implementation',
    '',
    'uses',
    '  System.Variants;',
    '',
    'const',
    '  BCD_PRECISION = 64;',
    '  BCD_SCALE = 24;',
    '',
    'constructor TMicEventRow.Create(AOwner: TComponent);',
    'begin',
    '  inherited Create(AOwner);',
    '  ResourceOptions.SilentMode:= True;',
    'end;',
    '',
    'procedure TMicEventRow.Add(const pName: string; pType: TFieldType; pSize: Integer);',
    'var',
    '  Def: TFieldDef;',
    'begin',
    '  Def:= FieldDefs.AddFieldDef;',
    '  Def.Name:= pName;',
    '  Def.DataType:= pType;',
    '  if pType = ftFMTBcd then',
    '  begin',
    '    Def.Precision:= BCD_PRECISION;',
    '    Def.Size:= BCD_SCALE;',
    '  end',
    '  else if pSize > 0 then',
    '    Def.Size:= pSize;',
    'end;',
    '',
    'procedure TMicEventRow.Start;',
    'begin',
    '  CreateDataSet;',
    '  Append;',
    'end;',
    '',
    'procedure TMicEventRow.Keep;',
    'begin',
    '  SetLength(FKept, FieldCount);',
    '  for var I: Integer:= 0 to FieldCount - 1 do',
    '    FKept[I]:= Fields[I].Value;',
    'end;',
    '',
    'function TMicEventRow.SameBytes(const pLeft, pRight: Variant): Boolean;',
    'begin',
    '  Result:= VarArrayHighBound(pLeft, 1) = VarArrayHighBound(pRight, 1);',
    '  for var I: Integer:= 0 to VarArrayHighBound(pLeft, 1) do',
    '    if Result then',
    '      Result:= pLeft[I] = pRight[I];',
    'end;',
    '',
    'function TMicEventRow.Changed(const pName: string): Boolean;',
    'begin',
    '  var Field: TField:= FieldByName(pName);',
    '  var Old: Variant:= FKept[Field.Index];',
    '  var Now: Variant:= Field.Value;',
    '  if VarIsNull(Old) or VarIsNull(Now) then',
    '    Result:= VarIsNull(Old) <> VarIsNull(Now)',
    '  else if VarIsArray(Old) and VarIsArray(Now) then',
    '    Result:= not SameBytes(Old, Now)',
    '  else',
    '    Result:= Old <> Now;',
    'end;');

function EventRowUnitLines: TArray<string>;
var
  VI: Integer;
begin
  SetLength(Result, Length(UNIT_LINES));
  for VI := 0 to High(UNIT_LINES) do
    Result[VI] := UNIT_LINES[VI];
  Result := Result + ['', 'end.'];
end;

{ The rule for a type; '' in FieldType when there is none. }
function RuleOf(const pVarType: string; pFbType, pSize: Integer): TValueRule;
var
  VRule: TValueRule;
begin
  Result := Default(TValueRule);
  for VRule in RULES do
    if ContainsStr(VRule.VarTypes, ';' + UpperCase(pVarType) + ';') then
      Result := VRule;
  if Result.FieldType = 'ftWideString' then
    Result.FieldType := if pSize > TEXT_SIZE_MAX then 'ftWideMemo' else 'ftWideString, ' + IntToStr(Max(TEXT_SIZE, pSize))
  else if (Result.FieldType = 'ftDateTime') and (pFbType = FB_DATE) then
    Result.FieldType := 'ftDate'
  else if (Result.FieldType = 'ftDateTime') and (pFbType = FB_TIME) then
  begin
    Result.FieldType := 'ftTime';
    Result.Filled := ''; // midnight is a time of day
  end;
end;

function RowFieldOf(const pColumn: TOrmBinField; const pAsType: string; pFbType, pSize: Integer): TFevField;
var
  VRule: TValueRule;
  VProp, VStored, VRead: string;
begin
  Result := Default(TFevField);
  Result.Column := pColumn.Column;
  Result.Ident := pColumn.Name;
  Result.ValueType := pColumn.VarType;
  VProp := '%1:s.' + pColumn.StoredName;
  if pColumn.Kind = obkEnumByte then
  begin
    { the field of a form has the stored number }
    VStored := if SameText(pAsType, ASBYTE) then 'Byte' else 'Integer';
    Result.FieldType := 'ftInteger';
    Result.Accessor := 'AsInteger';
    Result.Load := '%0:s.AsInteger:= ' + VProp + '.To' + VStored + ';';
    Result.Store := VProp + ':= ' + pColumn.EnumType + '.From' + VStored + '(%0:s.AsInteger);';
    Exit;
  end;
  if pColumn.Kind = obkStrings then
  begin
    Result.FieldType := 'ftWideMemo';
    Result.Accessor := 'AsString';
    Result.Load := 'if ' + VProp + '.Count > 0 then %0:s.AsString:= ' + VProp + '.Text;';
    { a change inside the list does not reach a setter }
    Result.Store := 'begin ' + VProp + '.Text:= %0:s.AsString; fModified:= True; end;';
    Result.KnowsNull := True;
    Exit;
  end;
  VRule := RuleOf(pColumn.VarType, pFbType, pSize);
  Result.FieldType := VRule.FieldType;
  if VRule.FieldType = '' then
    Exit;
  Result.Accessor := VRule.Accessor;
  Result.KnowsNull := VRule.Filled <> '';
  Result.Load := (if VRule.Filled = '' then '' else 'if ' + VRule.Filled.Replace('%1:s', VProp) + ' then ') +
    '%0:s.' + VRule.Accessor + ':= ' + VProp + ';';
  VRead := '%0:s.' + VRule.Accessor;
  Result.Store := VProp + ':= ' + VRead + ';';
end;

function CalcFieldOf(const pName, pVarType, pAsType: string; pFbType, pSize: Integer): TFevField;
var
  VRule: TValueRule;
  VI: Integer;
begin
  Result := Default(TFevField);
  Result.Column := pName;
  Result.Ident := OrmIdentifier(pName);
  Result.ValueType := pVarType;
  if pVarType = '' then
    for VI := 0 to High(AS_TYPES) do
      if SameText(AS_TYPES[VI, 0], pAsType) then
        Result.ValueType := AS_TYPES[VI, 1];
  VRule := RuleOf(Result.ValueType, pFbType, pSize);
  Result.FieldType := VRule.FieldType;
  Result.Accessor := VRule.Accessor;
  Result.KnowsNull := True;
end;

end.
