unit DRagLint.FieldRepo.FbTypes;

{ drag-lint 1.52 -- lane TTS: Firebird type-code dictionaries.

  Port of the two dictionaries TableTools builds in TableTool.GlobalObject.pas
  (TGlobalObject.Create: FFieldAsType / FFieldVarType) and of the lookup rules of
  FieldsInfo.Model.pas GetFieldAccessor / GetFieldVarType. A key is the
  RDB$FIELDS.RDB$FIELD_TYPE code; sub_type 1 adds FB_SUBTYPE_ADD to it. No other
  sub_type has an entry. Pure data: no Firebird, no FireDAC. }

interface

const
  /// <summary>Offset TableTools adds to a type code for RDB$FIELD_SUB_TYPE = 1
  /// (TableTool.Interfaces.SUBTYPE_ADD).</summary>
  FB_SUBTYPE_ADD = 10000;

type
  /// <summary>One dictionary entry: the key and the two strings TableTools maps it to.</summary>
  /// <remarks>
  /// Key = RDB$FIELD_TYPE, or RDB$FIELD_TYPE + FB_SUBTYPE_ADD for sub_type 1.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FbTypes.pas) ?, DRagLint.FieldRepo.FbTypes.Entry (DRagLint.FieldRepo.FbTypes.pas) ?, DRagLint.FieldRepo.FbTypes.FbTypeEntries (DRagLint.FieldRepo.FbTypes.pas) ?, DRagLint.FieldRepo.FbTypes.FindEntry (DRagLint.FieldRepo.FbTypes.pas), DRagLint.FieldRepo.FbTypes.TryFbFieldAccessor (DRagLint.FieldRepo.FbTypes.pas) ? (+2 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.FbTypes</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbTypeEntry = record
    Key: Integer;
    Accessor: string;
    VarType: string;
  end;

/// <summary>Every entry of the TableTools dictionaries, in key order.</summary>
/// <returns>20 entries: codes 7, 8, 10, 12, 13, 14, 16, 23..29, 35, 37, 261 and the
/// sub_type-1 keys of 14, 37 and 261.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.FbTypes.FbIsHandVarType (DRagLint.FieldRepo.FbTypes.pas), DRagLint.FieldRepo.FbTypes.FindEntry (DRagLint.FieldRepo.FbTypes.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.FbTypes.Entry</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.FieldRepo.FbTypes.Entry"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FbTypeEntries: TArray<TFbTypeEntry>;

/// <summary>The TField accessor TableTools writes into FIELD_AS_TYPE ('AsInteger' ...).</summary>
/// <param name="pType">RDB$FIELD_TYPE.</param>
/// <param name="pSubType">RDB$FIELD_SUB_TYPE; NULL is passed as 0.</param>
/// <param name="pAccessor">The accessor; '' when the result is False.</param>
/// <returns>False when the sub_type is not 0 or 1 or the key has no entry (TableTools
/// raised in both cases). Exception (v220 SCHEMANUM): the integer types 7 / 8 / 16 / 26 with sub_type
/// 1 (NUMERIC) or 2 (DECIMAL) are scaled decimals and give True with accessor 'AsBCD'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.AddColumn.ColumnTypeCells (DRagLint.FieldRepo.AddColumn.pas), DRagLint.FieldRepo.SchemaSeed.TSeedRun.ComputeValues (DRagLint.FieldRepo.SchemaSeed.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.FbTypes.FindEntry</para>
/// <para>Returns: FindEntry(pType, pSubType, Item)</para>
/// <para>Mutates: pAccessor (out)</para>
/// <seealso cref="DRagLint.FieldRepo.FbTypes.FindEntry"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TryFbFieldAccessor(pType, pSubType: Integer; out pAccessor: string): Boolean;

/// <summary>The Delphi type TableTools writes into VAR_TYPE ('integer', 'string' ...).</summary>
/// <param name="pType">RDB$FIELD_TYPE.</param>
/// <param name="pSubType">RDB$FIELD_SUB_TYPE; NULL is passed as 0.</param>
/// <param name="pLength">RDB$FIELD_LENGTH; a CHAR(1) OCTETS (type 14, sub_type 1,
/// length 1) maps to 'Byte' instead of 'TBytes'.</param>
/// <param name="pVarType">The Delphi type; '' when the result is False; 'TBCD' for NUMERIC / DECIMAL
/// (types 7 / 8 / 16 / 26, sub_type 1 / 2).</param>
/// <returns>False under the same conditions as TryFbFieldAccessor.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.AddColumn.ColumnTypeCells (DRagLint.FieldRepo.AddColumn.pas), DRagLint.FieldRepo.SchemaSeed.TSeedRun.ComputeValues (DRagLint.FieldRepo.SchemaSeed.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.FbTypes.FindEntry</para>
/// <para>Returns: FindEntry(pType, pSubType, Item)</para>
/// <para>Mutates: pVarType (out)</para>
/// <seealso cref="DRagLint.FieldRepo.FbTypes.FindEntry"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TryFbFieldVarType(pType, pSubType, pLength: Integer; out pVarType: string): Boolean;

/// <summary>Whether a VAR_TYPE was chosen by hand: no version of drag-lint writes it for a column of that type.</summary>
/// <param name="pVarType">VAR_TYPE of the repository row; '' is not chosen.</param>
/// <param name="pType">RDB$FIELD_TYPE of the column.</param>
/// <param name="pSubType">RDB$FIELD_SUB_TYPE of the column.</param>
/// <param name="pLength">RDB$FIELD_LENGTH of the column; 0 when the row does not know it.</param>
/// <param name="pAccessor">FIELD_AS_TYPE of the repository row.</param>
/// <returns>True for a type of the project (TColour, TABZMemoryStream), for a Boolean in a number or text column, for TBytes in a CHAR or
/// VARCHAR, whatever its character set (2.14), and for a type of the dictionary that is not the one of this column when the accessor
/// gives it (2.20: Int64 for an INTEGER, double with AsFloat for a NUMERIC, TDateTime with AsDateTime for a TIMESTAMP). False for a type
/// the accessor cannot give (double with AsString), with which a unit does not compile, and for TBytes of a text BLOB, whose bytes
/// FireDAC returns as UTF-16.</returns>
function FbIsHandVarType(const pVarType: string; pType, pSubType, pLength: Integer; const pAccessor: string): Boolean;

/// <summary>Whether a VAR_TYPE is a name of the type dictionary and not one of the project (2.20).</summary>
/// <param name="pVarType">The Delphi type; letter case does not matter.</param>
/// <returns>True for integer, string, TBytes and so on, and for Byte.</returns>
function FbIsDictionaryVarType(const pVarType: string): Boolean;

const
  /// <summary>The pSubType of FbIsHandVarType for a row that holds none.</summary>
  FB_SUBTYPE_UNKNOWN = -1;

/// <summary>Whether a TFDParam setter gives the prepared parameter of a column another data type, which FireDAC refuses when the
/// statement is executed (-338 "Param type changed").</summary>
/// <param name="pType">RDB$FIELD_TYPE; 0 when the repository does not know it.</param>
/// <param name="pAccessor">The TFDParam property, e.g. AsInteger.</param>
/// <returns>True for AsDateTime on DATE (12), TIME (13) and TIME WITH TIME ZONE (28), AsInteger on SMALLINT (7), AsString on a
/// BLOB (261) and AsFMTBCD on a NUMERIC / DECIMAL of up to 9 digits (7, 8). 2.20, for a type set by hand: AsDateTime on TIMESTAMP (35), and
/// AsInteger, AsLargeInt, AsFloat and AsFMTBCD on a number column of another type. False for every other pair.</returns>
/// <remarks>Not the whole list of pairs FireDAC refuses: tests\dltester\KNOWN-ISSUES-2.5.md names the others.</remarks>
function FbAccessorRetypes(pType: Integer; const pAccessor: string): Boolean;

/// <summary>2.6 ORMSAVE26: whether a column is a CHAR / VARCHAR in character set OCTETS. FireDAC types its parameter ftBytes / ftVarBytes
/// and its field TBytesField / TVarBytesField, whatever the Delphi type of the property is.</summary>
/// <param name="pType">RDB$FIELD_TYPE.</param>
/// <param name="pSubType">RDB$FIELD_SUB_TYPE: 1 for BINARY / VARBINARY; Firebird 4 stores 0 for CHARACTER SET OCTETS.</param>
/// <param name="pCharset">The character set name; empty when the repository does not know it.</param>
/// <returns>True for type 14 or 37 with sub type 1 or character set OCTETS.</returns>
function FbIsOctets(pType, pSubType: Integer; const pCharset: string): Boolean;

/// <summary>2.6 ORMSAVE26: whether the column is a VARCHAR / VARBINARY (type 37), whose OCTETS parameter FireDAC types ftVarBytes.</summary>
/// <param name="pType">RDB$FIELD_TYPE; 0 when the repository does not know it.</param>
/// <returns>True for 37; False for a CHAR / BINARY and for every other type.</returns>
function FbIsVarying(pType: Integer): Boolean;

/// <summary>2.20: whether the column is a BLOB of any sub type.</summary>
/// <param name="pType">RDB$FIELD_TYPE.</param>
/// <returns>True for 261.</returns>
function FbIsBlob(pType: Integer): Boolean;

/// <summary>2.11: whether the column is a DECFLOAT.</summary>
/// <param name="pType">RDB$FIELD_TYPE.</param>
/// <returns>True for 24 (DECFLOAT(16)) and 25 (DECFLOAT(34)).</returns>
function FbIsDecFloat(pType: Integer): Boolean;

/// <summary>2.11: the significant digits of a DECFLOAT column.</summary>
/// <param name="pType">RDB$FIELD_TYPE.</param>
/// <returns>16 or 34; 0 for another type.</returns>
function FbDecFloatDigits(pType: Integer): Integer;

/// <summary>2.11: the largest number a NUMERIC, DECIMAL or whole number column holds; the smallest is one unit further from 0.</summary>
/// <param name="pType">RDB$FIELD_TYPE.</param>
/// <param name="pScale">The digits behind the point.</param>
/// <returns>The number with pScale digits behind the point, for example 327.67; '' for a type that is none of these.</returns>
function FbLargestNumber(pType, pScale: Integer): string;

/// <summary>2.11: whether the column is a FLOAT (REAL), which holds less than a Double.</summary>
/// <param name="pType">RDB$FIELD_TYPE.</param>
/// <returns>True for 10.</returns>
function FbIsSingle(pType: Integer): Boolean;

/// <summary>2.11: whether the column is a DATE.</summary>
/// <param name="pType">RDB$FIELD_TYPE.</param>
/// <returns>True for 12.</returns>
function FbIsDate(pType: Integer): Boolean;

implementation

uses
  System.StrUtils,
  System.SysUtils;

const
  BYTE_NAME = 'Byte';
  BYTES_NAME = 'TBytes';
  FB_TYPE_SHORT = 7;
  FB_TYPE_LONG = 8;
  FB_TYPE_FLOAT = 10;
  FB_TYPE_DATE = 12;
  FB_TYPE_TIME = 13;
  FB_TYPE_CHAR = 14;
  FB_TYPE_INT64 = 16;
  FB_TYPE_BOOLEAN = 23;
  FB_TYPE_DEC16 = 24;
  FB_TYPE_DEC34 = 25;
  FB_TYPE_INT128 = 26;
  FB_TYPE_DOUBLE = 27;
  FB_TYPE_TIME_TZ = 28;
  FB_TYPE_TIMESTAMP_TZ = 29;
  FB_TYPE_TIMESTAMP = 35;
  FB_TYPE_VARCHAR = 37;
  FB_TYPE_BLOB = 261;

function Entry(pKey: Integer; const pAccessor, pVarType: string): TFbTypeEntry;
begin
  Result.Key := pKey;
  Result.Accessor := pAccessor;
  Result.VarType := pVarType;
end;

function FbTypeEntries: TArray<TFbTypeEntry>;
begin
  Result := [
    Entry(FB_TYPE_SHORT, 'AsInteger', 'integer'),
    Entry(FB_TYPE_LONG, 'AsInteger', 'integer'),
    Entry(FB_TYPE_FLOAT, 'AsSingle', 'double'),
    Entry(FB_TYPE_DATE, 'AsDateTime', 'TDateTime'),
    Entry(FB_TYPE_TIME, 'AsDateTime', 'TDateTime'),
    Entry(FB_TYPE_CHAR, 'AsString', 'string'),
    Entry(FB_TYPE_INT64, 'AsLargeInt', 'Int64'),
    Entry(FB_TYPE_BOOLEAN, 'AsBoolean', 'Boolean'),
    Entry(FB_TYPE_DEC16, 'AsBCD', 'TBCD'),
    Entry(FB_TYPE_DEC34, 'AsBCD', 'TBCD'),
    Entry(FB_TYPE_INT128, 'AsBCD', 'TBCD'),
    Entry(FB_TYPE_DOUBLE, 'AsFloat', 'double'),
    Entry(FB_TYPE_TIME_TZ, 'AsDateTime', 'TDateTime'),
    Entry(FB_TYPE_TIMESTAMP_TZ, 'AsSQLTimeStampOffset', 'TSQLTimeStampOffset'),
    Entry(FB_TYPE_TIMESTAMP, 'AsSQLTimeStamp', 'TSQLTimeStamp'),
    Entry(FB_TYPE_VARCHAR, 'AsString', 'string'),
    Entry(FB_TYPE_BLOB, 'AsBlob', 'TPicture'),
    Entry(FB_TYPE_CHAR + FB_SUBTYPE_ADD, 'AsByte', 'TBytes'),
    Entry(FB_TYPE_VARCHAR + FB_SUBTYPE_ADD, 'AsByte', 'TBytes'),
    Entry(FB_TYPE_BLOB + FB_SUBTYPE_ADD, 'AsString', 'TStringList')];
end;

{ Finds the entry for (pType, pSubType); False for any sub_type other than 0 / 1, except that the integer types
  7 / 8 / 16 with sub_type 1 (NUMERIC) or 2 (DECIMAL) are scaled decimals and map to the BCD entry. }
function FindEntry(pType, pSubType: Integer; out pEntry: TFbTypeEntry): Boolean;
var
  Key: Integer;
  Item: TFbTypeEntry;
begin
  Result := False;
  pEntry := Default(TFbTypeEntry);
  if (pType in [FB_TYPE_SHORT, FB_TYPE_LONG, FB_TYPE_INT64, FB_TYPE_INT128]) and (pSubType in [1, 2]) then
  begin
    pEntry := Entry(pType + pSubType * FB_SUBTYPE_ADD, 'AsBCD', 'TBCD');
    Exit(True);
  end;
  if (pSubType <> 0) and (pSubType <> 1) then
    Exit;
  Key := if pSubType = 1 then pType + FB_SUBTYPE_ADD else pType;
  for Item in FbTypeEntries do
    if Item.Key = Key then
    begin
      pEntry := Item;
      Exit(True);
    end;
end;

function TryFbFieldAccessor(pType, pSubType: Integer; out pAccessor: string): Boolean;
var
  Item: TFbTypeEntry;
begin
  Result := FindEntry(pType, pSubType, Item);
  pAccessor := Item.Accessor;
end;

function TryFbFieldVarType(pType, pSubType, pLength: Integer; out pVarType: string): Boolean;
var
  Item: TFbTypeEntry;
begin
  Result := FindEntry(pType, pSubType, Item);
  pVarType := Item.VarType;
  if Result and (pType = FB_TYPE_CHAR) and (pSubType = 1) and (pLength = 1) then
    pVarType := BYTE_NAME;
end;

function FbIsDictionaryVarType(const pVarType: string): Boolean;
begin
  Result := SameText(pVarType, BYTE_NAME);
  for var Item: TFbTypeEntry in FbTypeEntries do
    Result := Result or SameText(Item.VarType, pVarType);
end;

{ the accessor gives a value of that type: a generated unit with the pair compiles (each pair was compiled, 2.20) }
function AccessorGives(const pAccessor, pVarType: string): Boolean;
const
  NUMBER_TYPES: array [0 .. 2] of string = ('integer', 'Int64', 'double');
  TEXT_TYPES: array [0 .. 1] of string = ('string', 'TStringList');
  GIVES: array [0 .. 8, 0 .. 1] of string = (('AsFloat', 'double'), ('AsFloat', 'TBCD'), ('AsSingle', 'double'), ('AsBCD', 'TBCD'),
    ('AsDateTime', 'TDateTime'), ('AsSQLTimeStamp', 'TSQLTimeStamp'), ('AsSQLTimeStampOffset', 'TSQLTimeStampOffset'),
    ('AsBlob', 'TStringList'), ('AsBlob', 'TPicture'));
begin
  if MatchText(pAccessor, ['AsInteger', 'AsLargeInt']) then
    Exit(MatchText(pVarType, NUMBER_TYPES));
  if MatchText(pAccessor, ['AsString', 'AsWideString']) then
    Exit(MatchText(pVarType, TEXT_TYPES));
  Result := MatchText(pAccessor, ['AsByte', 'AsBytes', 'AsBlob']) and SameText(pVarType, BYTES_NAME);
  for var I: Integer := Low(GIVES) to High(GIVES) do
    Result := Result or SameText(pAccessor, GIVES[I, 0]) and SameText(pVarType, GIVES[I, 1]);
end;

function FbIsHandVarType(const pVarType: string; pType, pSubType, pLength: Integer; const pAccessor: string): Boolean;
const
  BOOLEAN_NAME = 'Boolean';
  SUBTYPE_TEXT = 1;
var
  OfColumn: string;
begin
  if pVarType = '' then
    Exit(False);
  if SameText(pVarType, BOOLEAN_NAME) then
    Exit(pType <> FB_TYPE_BOOLEAN);
  if SameText(pVarType, BYTES_NAME) and (pSubType <= 0) and ((pType = FB_TYPE_CHAR) or (pType = FB_TYPE_VARCHAR)) then
    Exit(True);
  if SameText(pVarType, BYTES_NAME) and FbIsBlob(pType) and (pSubType = SUBTYPE_TEXT) then
    Exit(False);
  if not FbIsDictionaryVarType(pVarType) then
    Exit(True);
  { without the sub type nobody can say what the column would have got }
  Result := (pSubType <> FB_SUBTYPE_UNKNOWN) and TryFbFieldVarType(pType, pSubType, pLength, OfColumn) and not SameText(OfColumn, pVarType)
    and AccessorGives(pAccessor, pVarType);
end;

function FbAccessorRetypes(pType: Integer; const pAccessor: string): Boolean;
begin
  case pType of
    FB_TYPE_DATE, FB_TYPE_TIME, FB_TYPE_TIME_TZ, FB_TYPE_TIMESTAMP: Result := SameText(pAccessor, 'AsDateTime');
    FB_TYPE_SHORT: Result := MatchText(pAccessor, ['AsInteger', 'AsLargeInt', 'AsFloat', 'AsFMTBCD']);
    FB_TYPE_LONG: Result := MatchText(pAccessor, ['AsLargeInt', 'AsFloat', 'AsFMTBCD']);
    FB_TYPE_INT64: Result := MatchText(pAccessor, ['AsInteger', 'AsFloat']);
    FB_TYPE_INT128, FB_TYPE_DEC16, FB_TYPE_DEC34: Result := MatchText(pAccessor, ['AsInteger', 'AsLargeInt', 'AsFloat']);
    FB_TYPE_FLOAT, FB_TYPE_DOUBLE: Result := MatchText(pAccessor, ['AsInteger', 'AsLargeInt', 'AsFMTBCD']);
    FB_TYPE_BLOB: Result := SameText(pAccessor, 'AsString');
  else
    Result := False;
  end;
end;

function FbIsOctets(pType, pSubType: Integer; const pCharset: string): Boolean;
const
  SUB_TYPE_BINARY = 1;
  CHARSET_OCTETS = 'OCTETS';
begin
  Result := (pType in [FB_TYPE_CHAR, FB_TYPE_VARCHAR]) and ((pSubType = SUB_TYPE_BINARY) or SameText(pCharset, CHARSET_OCTETS));
end;

function FbIsVarying(pType: Integer): Boolean;
begin
  Result := pType = FB_TYPE_VARCHAR;
end;

function FbIsBlob(pType: Integer): Boolean;
begin
  Result := pType = FB_TYPE_BLOB;
end;

function FbIsDecFloat(pType: Integer): Boolean;
begin
  Result := FbDecFloatDigits(pType) > 0;
end;

function FbDecFloatDigits(pType: Integer): Integer;
const
  DIGITS_DEC16 = 16;
  DIGITS_DEC34 = 34;
begin
  case pType of
    FB_TYPE_DEC16: Result := DIGITS_DEC16;
    FB_TYPE_DEC34: Result := DIGITS_DEC34;
  else
    Result := 0;
  end;
end;

function FbLargestNumber(pType, pScale: Integer): string;
const
  LARGEST_INT128 = '170141183460469231731687303715884105727';
begin
  case pType of
    FB_TYPE_SHORT: Result := High(SmallInt).ToString;
    FB_TYPE_LONG: Result := High(Integer).ToString;
    FB_TYPE_INT64: Result := High(Int64).ToString;
    FB_TYPE_INT128: Result := LARGEST_INT128;
  else
    Exit('');
  end;
  if pScale <= 0 then
    Exit;
  Result := Result.PadLeft(pScale + 1, '0');
  Result := Result.Substring(0, Result.Length - pScale) + '.' + Result.Substring(Result.Length - pScale);
end;

function FbIsSingle(pType: Integer): Boolean;
begin
  Result := pType = FB_TYPE_FLOAT;
end;

function FbIsDate(pType: Integer): Boolean;
begin
  Result := pType = FB_TYPE_DATE;
end;

end.
