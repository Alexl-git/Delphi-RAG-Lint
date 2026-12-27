unit DRagLint.FieldRepo.AddColumn;

{ drag-lint 2.9 -- lane FEV29-D: the Firebird column of a field that a form or an ORM unit has and the schema lacks. The
  two type tables are in docs\wiki\repo-read-dfm.md and docs\wiki\repo-read-orm.md. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.DbProvider,
  DRagLint.FieldRepo.DfmRead;

type
  /// <summary>The column a field would get, or why it gets none.</summary>
  /// <remarks>Nullable, without default, domain and character set: neither a form nor an ORM unit proves them.</remarks>
  TFrNewColumn = record
    /// <summary>The Firebird type; only when Problem = ''.</summary>
    DataType: TFrTypeFacts;
    /// <summary>'' or why no column type can be stated.</summary>
    Problem: string;
    /// <summary>What the type was taken from: `TStringField (uOrder.dfm tblOrderNOTE)`, `property NOTE: Integer`.</summary>
    Source: string;
    /// <summary>The type as Firebird DDL writes it: VARCHAR(40).</summary>
    /// <returns>'' with a Problem.</returns>
    function TypeText: string;
  end;

/// <summary>The column of a persistent data field: class, Size, Precision, FixedChar and BlobType decide.</summary>
/// <param name="pField">A field of kind data.</param>
/// <returns>A property the form does not state has the default of the field class (a TStringField without Size: 20).</returns>
function ColumnOfDatasetField(const pField: TDfmrField): TFrNewColumn;

/// <summary>The column of a property with a Delphi type.</summary>
/// <param name="pType">Type name as declared; a unit name in front does not count.</param>
/// <param name="pSize">Length of a string or byte array, precision of a TBCD; 0 = not given.</param>
/// <param name="pScale">Decimals of a TBCD.</param>
/// <returns>Without pSize a string and a TBCD have a Problem: the declaration does not hold it.</returns>
function ColumnOfDelphiType(const pType: string; pSize, pScale: Integer): TFrNewColumn;

/// <summary>Why a name cannot be the name of a new column.</summary>
/// <param name="pName">The field name.</param>
/// <returns>'' for upper or lower case letters, digits, _ and $, a letter first, at most 63 characters, not RDB$...</returns>
function NewColumnNameProblem(const pName: string): string;

/// <summary>The DL_FIELDS_INFO cells of the type, as `repo refresh-schema` writes them for such a column.</summary>
/// <param name="pRepo">Open repository; its schema decides whether FIELD_PRECISION is there.</param>
/// <param name="pType">The type.</param>
/// <returns>Column name and value; an empty value clears the cell.</returns>
function ColumnTypeCells(pRepo: TFDConnection; const pType: TFrTypeFacts): TArray<TDfmrPair>;

/// <summary>ColumnTypeCells plus the cells of a column that is new: nullable and in no primary key.</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pType">The type.</param>
/// <returns>Column name and value; an empty value clears the cell.</returns>
function NewColumnCells(pRepo: TFDConnection; const pType: TFrTypeFacts): TArray<TDfmrPair>;

/// <summary>Takes the precision away when the repository has no place for it (below schema 8), so that a plan shows the type
/// `alter-table` will write.</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pColumn">The column to change.</param>
procedure FitToRepository(pRepo: TFDConnection; var pColumn: TFrNewColumn);

/// <summary>FIELD_POSITION behind the last column of a table.</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pTable">TABLE_NAME.</param>
/// <returns>-1 = the repository has no positions (below schema 8).</returns>
function NextFieldPosition(pRepo: TFDConnection; const pTable: string): Integer;

/// <summary>Fills what a new column row needs besides its cells: the position and the empty default a schema read writes.</summary>
/// <param name="pQuery">A DL_FIELDS_INFO row in insert state; the caller posts it.</param>
/// <param name="pPosition">From NextFieldPosition, asked for before the row was opened.</param>
procedure CompleteNewRow(pQuery: TFDQuery; pPosition: Integer);

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.DbProviderFb,
  DRagLint.FieldRepo.FbTypes,
  DRagLint.FieldRepo.Schema;  // dl:ok uses-global-census@7cd7 -- REVIEWED 2026-12-25 FEV29-D: the names of the DL_FIELDS_INFO columns belong to the schema unit

const
  { RDB$FIELDS.RDB$FIELD_TYPE and the sub types used here }
  FB_SMALLINT = 7;
  FB_INTEGER = 8;
  FB_FLOAT = 10;
  FB_DATE = 12;
  FB_TIME = 13;
  FB_CHAR = 14;
  FB_BIGINT = 16;
  FB_BOOLEAN = 23;
  FB_INT128 = 26;
  FB_DOUBLE = 27;
  FB_TIMESTAMP_TZ = 29;
  FB_TIMESTAMP = 35;
  FB_VARCHAR = 37;
  FB_BLOB = 261;
  SUB_NUMERIC = 1;
  SUB_OCTETS = 1;
  SUB_TEXT = 1;
  { bytes of a value }
  BYTES_BOOLEAN = 1;
  BYTES_2 = 2;
  BYTES_4 = 4;
  BYTES_8 = 8;
  BYTES_TIMESTAMP_TZ = 12;
  BYTES_INT128 = 16;
  MAX_CHARS = 32765;       // of a VARCHAR with one byte per character
  MAX_SMALLINT_DIGITS = 4; // Firebird stores a NUMERIC in the smallest type that holds its digits
  MAX_INTEGER_DIGITS = 9;
  MAX_BIGINT_DIGITS = 18;
  MAX_DIGITS = 38;
  MAX_NAME = 63;
  { defaults of the VCL field classes }
  DEFAULT_STRING_SIZE = 20;
  DEFAULT_BYTES_SIZE = 16;
  DEFAULT_BCD_SCALE = 4;
  DEFAULT_FMTBCD_SCALE = 8;
  CURRENCY_SCALE = 4;
  NOT_STATED = -1;
  SQL_LAST_POSITION = 'SELECT COALESCE(MAX("FIELD_POSITION"), -1) FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T)';

type
  { One name of a type table; a class or type with a size of its own is not in it. }
  TPlainType = record
    Name: string;
    FieldType: Integer;
    SubType: Integer;
    Bytes: Integer;
  end;

const
  FIELD_CLASS_TYPES: array[0..18] of TPlainType = (
    (Name: 'TSmallintField'; FieldType: FB_SMALLINT; SubType: 0; Bytes: BYTES_2),
    (Name: 'TShortintField'; FieldType: FB_SMALLINT; SubType: 0; Bytes: BYTES_2),
    (Name: 'TByteField'; FieldType: FB_SMALLINT; SubType: 0; Bytes: BYTES_2),
    (Name: 'TIntegerField'; FieldType: FB_INTEGER; SubType: 0; Bytes: BYTES_4),
    (Name: 'TWordField'; FieldType: FB_INTEGER; SubType: 0; Bytes: BYTES_4),
    (Name: 'TLargeintField'; FieldType: FB_BIGINT; SubType: 0; Bytes: BYTES_8),
    (Name: 'TLongWordField'; FieldType: FB_BIGINT; SubType: 0; Bytes: BYTES_8),
    (Name: 'TBooleanField'; FieldType: FB_BOOLEAN; SubType: 0; Bytes: BYTES_BOOLEAN),
    (Name: 'TSingleField'; FieldType: FB_FLOAT; SubType: 0; Bytes: BYTES_4),
    (Name: 'TFloatField'; FieldType: FB_DOUBLE; SubType: 0; Bytes: BYTES_8),
    (Name: 'TExtendedField'; FieldType: FB_DOUBLE; SubType: 0; Bytes: BYTES_8),
    (Name: 'TDateField'; FieldType: FB_DATE; SubType: 0; Bytes: BYTES_4),
    (Name: 'TTimeField'; FieldType: FB_TIME; SubType: 0; Bytes: BYTES_4),
    (Name: 'TDateTimeField'; FieldType: FB_TIMESTAMP; SubType: 0; Bytes: BYTES_8),
    (Name: 'TSQLTimeStampField'; FieldType: FB_TIMESTAMP; SubType: 0; Bytes: BYTES_8),
    (Name: 'TSQLTimeStampOffsetField'; FieldType: FB_TIMESTAMP_TZ; SubType: 0; Bytes: BYTES_TIMESTAMP_TZ),
    (Name: 'TMemoField'; FieldType: FB_BLOB; SubType: SUB_TEXT; Bytes: BYTES_8),
    (Name: 'TWideMemoField'; FieldType: FB_BLOB; SubType: SUB_TEXT; Bytes: BYTES_8),
    (Name: 'TGraphicField'; FieldType: FB_BLOB; SubType: 0; Bytes: BYTES_8));

  DELPHI_TYPES: array[0..24] of TPlainType = (
    (Name: 'SmallInt'; FieldType: FB_SMALLINT; SubType: 0; Bytes: BYTES_2),
    (Name: 'ShortInt'; FieldType: FB_SMALLINT; SubType: 0; Bytes: BYTES_2),
    (Name: 'Integer'; FieldType: FB_INTEGER; SubType: 0; Bytes: BYTES_4),
    (Name: 'LongInt'; FieldType: FB_INTEGER; SubType: 0; Bytes: BYTES_4),
    (Name: 'Word'; FieldType: FB_INTEGER; SubType: 0; Bytes: BYTES_4),
    (Name: 'Cardinal'; FieldType: FB_BIGINT; SubType: 0; Bytes: BYTES_8),
    (Name: 'LongWord'; FieldType: FB_BIGINT; SubType: 0; Bytes: BYTES_8),
    (Name: 'Int64'; FieldType: FB_BIGINT; SubType: 0; Bytes: BYTES_8),
    (Name: 'Byte'; FieldType: FB_CHAR; SubType: SUB_OCTETS; Bytes: 1),
    (Name: 'Boolean'; FieldType: FB_BOOLEAN; SubType: 0; Bytes: BYTES_BOOLEAN),
    (Name: 'Single'; FieldType: FB_FLOAT; SubType: 0; Bytes: BYTES_4),
    (Name: 'Double'; FieldType: FB_DOUBLE; SubType: 0; Bytes: BYTES_8),
    (Name: 'Extended'; FieldType: FB_DOUBLE; SubType: 0; Bytes: BYTES_8),
    (Name: 'Real'; FieldType: FB_DOUBLE; SubType: 0; Bytes: BYTES_8),
    (Name: 'TDate'; FieldType: FB_DATE; SubType: 0; Bytes: BYTES_4),
    (Name: 'TTime'; FieldType: FB_TIME; SubType: 0; Bytes: BYTES_4),
    (Name: 'TDateTime'; FieldType: FB_TIMESTAMP; SubType: 0; Bytes: BYTES_8),
    (Name: 'TSQLTimeStamp'; FieldType: FB_TIMESTAMP; SubType: 0; Bytes: BYTES_8),
    (Name: 'TSQLTimeStampOffset'; FieldType: FB_TIMESTAMP_TZ; SubType: 0; Bytes: BYTES_TIMESTAMP_TZ),
    (Name: 'TStringList'; FieldType: FB_BLOB; SubType: SUB_TEXT; Bytes: BYTES_8),
    (Name: 'TStrings'; FieldType: FB_BLOB; SubType: SUB_TEXT; Bytes: BYTES_8),
    (Name: 'TPicture'; FieldType: FB_BLOB; SubType: 0; Bytes: BYTES_8),
    (Name: 'TBytes'; FieldType: FB_BLOB; SubType: 0; Bytes: BYTES_8),
    (Name: 'TStream'; FieldType: FB_BLOB; SubType: 0; Bytes: BYTES_8),
    (Name: 'TMemoryStream'; FieldType: FB_BLOB; SubType: 0; Bytes: BYTES_8));

{ TFrNewColumn }

function TFrNewColumn.TypeText: string;
begin
  Result := if Problem = '' then FirebirdDialect.TypeClause(DataType, True) else '';
end;

function Refused(const pProblem: string): TFrNewColumn;
begin
  Result := Default(TFrNewColumn);
  Result.Problem := pProblem;
end;

function FindPlain(const pTable: array of TPlainType; const pName: string; out pColumn: TFrNewColumn): Boolean;
var
  VItem: TPlainType;
begin
  pColumn := Default(TFrNewColumn);
  Result := False;
  for VItem in pTable do
    if SameText(VItem.Name, pName) then
    begin
      pColumn.DataType.FieldType := VItem.FieldType;
      pColumn.DataType.SubType := VItem.SubType;
      pColumn.DataType.ByteLength := VItem.Bytes;
      if VItem.FieldType = FB_CHAR then
        pColumn.DataType.CharLength := VItem.Bytes;
      Exit(True);
    end;
end;

function CharColumn(pFieldType, pSubType, pLength: Integer): TFrNewColumn;
begin
  if (pLength < 1) or (pLength > MAX_CHARS) then
    Exit(Refused(Format('a length of %d is not in 1..%d', [pLength, MAX_CHARS])));
  Result := Default(TFrNewColumn);
  Result.DataType.FieldType := pFieldType;
  Result.DataType.SubType := pSubType;
  Result.DataType.ByteLength := pLength;
  Result.DataType.CharLength := pLength;
end;

{ How Firebird 4 stores NUMERIC(precision, scale). }
function NumericColumn(pPrecision, pScale: Integer): TFrNewColumn;
begin
  if (pPrecision < 1) or (pPrecision > MAX_DIGITS) then
    Exit(Refused(Format('a precision of %d is not in 1..%d', [pPrecision, MAX_DIGITS])));
  if (pScale < 0) or (pScale > pPrecision) then
    Exit(Refused(Format('a scale of %d does not fit a precision of %d', [pScale, pPrecision])));
  Result := Default(TFrNewColumn);
  Result.DataType.FieldType := FB_INT128;
  Result.DataType.ByteLength := BYTES_INT128;
  if pPrecision <= MAX_SMALLINT_DIGITS then
  begin
    Result.DataType.FieldType := FB_SMALLINT;
    Result.DataType.ByteLength := BYTES_2;
  end
  else if pPrecision <= MAX_INTEGER_DIGITS then
  begin
    Result.DataType.FieldType := FB_INTEGER;
    Result.DataType.ByteLength := BYTES_4;
  end
  else if pPrecision <= MAX_BIGINT_DIGITS then
  begin
    Result.DataType.FieldType := FB_BIGINT;
    Result.DataType.ByteLength := BYTES_8;
  end;
  Result.DataType.SubType := SUB_NUMERIC;
  Result.DataType.Precision := pPrecision;
  Result.DataType.Scale := -pScale;
end;

{ ---- form fields ---- }

{ The value of a stated property (`Name = value` in the DFM lines); '' = not stated. }
function StatedValue(const pField: TDfmrField; const pName: string): string;
var
  VLine: string;
  VPair: TDfmrPair;
begin
  Result := '';
  for VLine in pField.Props.Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
    if VLine.StartsWith(pName + ' = ', True) then
      Exit(Trim(VLine.Substring(Length(pName + ' = '))));
  if SameText(pName, 'Size') then
    for VPair in pField.Typed do
      if VPair.Name = 'STRING_SIZE' then
        Exit(VPair.Value); // the Size of a string field is no line of Props
end;

function StatedNumber(const pField: TDfmrField; const pName: string; pDefault: Integer): Integer;
begin
  Result := StrToIntDef(StatedValue(pField, pName), pDefault);
end;

function ColumnOfClass(const pField: TDfmrField): TFrNewColumn;
var
  VPrecision: Integer;
begin
  VPrecision := StatedNumber(pField, 'Precision', 0);
  if VPrecision = 0 then
    VPrecision := MAX_BIGINT_DIGITS; // 0 = the default of the class: not limited
  if MatchText(pField.FieldClass, ['TStringField', 'TWideStringField']) then
    Result := CharColumn(if SameText(StatedValue(pField, 'FixedChar'), 'True') then FB_CHAR else FB_VARCHAR, 0,
      StatedNumber(pField, 'Size', DEFAULT_STRING_SIZE))
  else if SameText(pField.FieldClass, 'TBCDField') then
    Result := NumericColumn(VPrecision, StatedNumber(pField, 'Size', DEFAULT_BCD_SCALE))
  else if SameText(pField.FieldClass, 'TFMTBCDField') then
    Result := NumericColumn(VPrecision, StatedNumber(pField, 'Size', DEFAULT_FMTBCD_SCALE))
  else if SameText(pField.FieldClass, 'TCurrencyField') then
    Result := NumericColumn(MAX_BIGINT_DIGITS, CURRENCY_SCALE)
  else if MatchText(pField.FieldClass, ['TBytesField', 'TVarBytesField']) then
    Result := CharColumn(if SameText(pField.FieldClass, 'TBytesField') then FB_CHAR else FB_VARCHAR, SUB_OCTETS,
      StatedNumber(pField, 'Size', DEFAULT_BYTES_SIZE))
  else if SameText(pField.FieldClass, 'TBlobField') then
    FindPlain(FIELD_CLASS_TYPES, if MatchText(StatedValue(pField, 'BlobType'), ['ftMemo', 'ftWideMemo']) then 'TMemoField'
      else 'TGraphicField', Result)
  else if not FindPlain(FIELD_CLASS_TYPES, pField.FieldClass, Result) then
    Result := Refused(pField.FieldClass + ' names no Firebird type');
end;

function ColumnOfDatasetField(const pField: TDfmrField): TFrNewColumn;
begin
  Result := ColumnOfClass(pField);
end;

{ ---- properties ---- }

function ColumnOfDelphiType(const pType: string; pSize, pScale: Integer): TFrNewColumn;
var
  VName: string;
begin
  VName := Trim(pType);
  VName := VName.Substring(VName.LastIndexOf('.') + 1);
  if MatchText(VName, ['string', 'UnicodeString', 'AnsiString', 'WideString']) then
    Result := if pSize > 0 then CharColumn(FB_VARCHAR, 0, pSize) else Refused('the length of a ' + VName + ' is not declared')
  else if SameText(VName, 'TBCD') then
    Result := if pSize > 0 then NumericColumn(pSize, pScale) else Refused('precision and scale of a TBCD are not declared')
  else if SameText(VName, 'Currency') then
    Result := NumericColumn(MAX_BIGINT_DIGITS, CURRENCY_SCALE)
  else if SameText(VName, 'TBytes') and (pSize > 0) then
    Result := CharColumn(FB_VARCHAR, SUB_OCTETS, pSize)
  else if not FindPlain(DELPHI_TYPES, VName, Result) then
    Result := Refused(VName + ' names no Firebird type');
end;

{ ---- repository ---- }

function NewColumnNameProblem(const pName: string): string;
var
  VChar: Char;
  VPlain: Boolean;
begin
  VPlain := (pName <> '') and CharInSet(pName[1], ['A'..'Z', 'a'..'z']) and (Length(pName) <= MAX_NAME)
    and not StartsText('RDB$', pName);
  for VChar in pName do
    VPlain := VPlain and CharInSet(VChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '$']);
  Result := if VPlain then '' else Format('"%s" is no plain Firebird name', [pName]);
end;

function HoldsPrecision(pRepo: TFDConnection): Boolean;
begin
  Result := RepoSchemaVersion(pRepo) >= REPO_SCHEMA_VERSION_REGEN;
end;

function Pair(const pName, pValue: string): TDfmrPair;
begin
  Result.Name := pName;
  Result.Value := pValue;
end;

function ColumnTypeCells(pRepo: TFDConnection; const pType: TFrTypeFacts): TArray<TDfmrPair>;
var
  VAccessor, VVarType: string;
begin
  TryFbFieldAccessor(pType.FieldType, pType.SubType, VAccessor);
  TryFbFieldVarType(pType.FieldType, pType.SubType, pType.ByteLength, VVarType);
  Result := [Pair('FIELD_TYPE', IntToStr(pType.FieldType)), Pair('FIELD_SUBTYPE', IntToStr(pType.SubType)),
    Pair('FIELD_LENGTH', IntToStr(pType.ByteLength)), Pair('FIELD_SIZE', IntToStr(pType.ByteLength)),
    Pair('FIELD_SCALE', IntToStr(pType.Scale)), Pair('STRING_SIZE', IntToStr(pType.CharLength)),
    Pair('CHAR_LENGTH', if pType.CharLength > 0 then IntToStr(pType.CharLength) else ''),
    Pair('FIELD_AS_TYPE', VAccessor), Pair('VAR_TYPE', VVarType)];
  if HoldsPrecision(pRepo) then
    Result := Result + [Pair(REPO_COL_FIELD_PRECISION, if pType.Precision > 0 then IntToStr(pType.Precision) else '')];
end;

function NewColumnCells(pRepo: TFDConnection; const pType: TFrTypeFacts): TArray<TDfmrPair>;
begin
  Result := ColumnTypeCells(pRepo, pType) + [Pair('NULL_FLAG', '0'), Pair('PRIMARY_KEY', 'False')];
end;

procedure FitToRepository(pRepo: TFDConnection; var pColumn: TFrNewColumn);
begin
  if not HoldsPrecision(pRepo) then
    pColumn.DataType.Precision := 0;
end;

function NextFieldPosition(pRepo: TFDConnection; const pTable: string): Integer;
begin
  Result := if HoldsPrecision(pRepo) then Integer(ScalarWide(pRepo, SQL_LAST_POSITION, [pTable])) + 1 else NOT_STATED;
end;

procedure CompleteNewRow(pQuery: TFDQuery; pPosition: Integer);
begin
  pQuery.FieldByName('DEFAULTVAL').AsString := '';
  if pPosition <> NOT_STATED then
    pQuery.FieldByName(REPO_COL_FIELD_POSITION).AsInteger := pPosition;
end;

end.
