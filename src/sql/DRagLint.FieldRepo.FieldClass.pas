unit DRagLint.FieldRepo.FieldClass;

{ 2.14 FIELDCLASS314: which TField class a column has in a dataset.

  FireDAC compares the class of a persistent field with the type it reads from the database and raises
  `Type mismatch for field` when the dataset is opened, so a wrong class compiles and stops the program. The classes of
  FireDacFieldClass are measured, not derived: tests\fieldrepo\FieldClassMeasure.dpr makes a Firebird 4.0 database, opens
  every type and tries every class; tests\fixtures\fieldrepo\class314\measured.txt is its result.

  The class a form states is kept in DL_FIELDS_INFO.FIELD_PROPS as the line `ClassName = TCurrencyField`. FIELD_AS_TYPE and
  VAR_TYPE, which carry the class of a calculated field, belong to the schema for a column: the ORM generator takes the type of
  its property from them, and repo refresh-schema writes them again. }

interface

const
  /// <summary>Name of the FIELD_PROPS line that holds the class of a data field; no TField publishes a property of this name.</summary>
  FR_CLASS_LINE = 'ClassName';

/// <summary>True for a FireDAC dataset class (TFDQuery, TFDTable, TFDStoredProc, TFDMemTable ...).</summary>
/// <param name="pDatasetClass">Class name as the DFM has it.</param>
/// <returns>True when the name starts with TFD.</returns>
function IsFireDacDataset(const pDatasetClass: string): Boolean;

/// <summary>True for a FireDAC dataset that gets its field types from the database, so that a wrong class stops it at
/// Open.</summary>
/// <param name="pDatasetClass">Class name as the DFM has it.</param>
/// <returns>IsFireDacDataset without TFDMemTable, whose persistent fields make the types themselves.</returns>
function IsFireDacQuery(const pDatasetClass: string): Boolean;

/// <summary>The class FireDAC gives a Firebird column when FormatOptions has its default values.</summary>
/// <param name="pFieldType">RDB$FIELD_TYPE.</param>
/// <param name="pSubType">RDB$FIELD_SUB_TYPE.</param>
/// <param name="pScale">RDB$FIELD_SCALE (zero or negative).</param>
/// <param name="pCharset">Character set of the column; '' = not known.</param>
/// <returns>A class name; '' = unknown type code. Strings and text blobs: the narrow class.</returns>
/// <remarks>A NUMERIC or DECIMAL with decimals: up to 9 digits (SMALLINT, INTEGER) TCurrencyField for 1 to 4 decimals;
/// BIGINT with exactly 4 decimals TBCDField; everything else TFMTBCDField.</remarks>
function FireDacFieldClass(pFieldType, pSubType, pScale: Integer; const pCharset: string): string;

/// <summary>The class write-dfm gave every column up to 2.13.1; still the one for datasets that are not FireDAC.</summary>
/// <param name="pFieldType">RDB$FIELD_TYPE.</param>
/// <param name="pSubType">RDB$FIELD_SUB_TYPE.</param>
/// <param name="pScale">RDB$FIELD_SCALE (zero or negative).</param>
/// <returns>A class name; '' = unknown type code.</returns>
function PlainFieldClass(pFieldType, pSubType, pScale: Integer): string;

/// <summary>True when a FireDAC form states the class write-dfm gave the column up to 2.13.1 and FireDAC refuses it by
/// default.</summary>
/// <param name="pStated">Class the form states.</param>
/// <param name="pFieldType">RDB$FIELD_TYPE.</param>
/// <param name="pSubType">RDB$FIELD_SUB_TYPE.</param>
/// <param name="pScale">RDB$FIELD_SCALE.</param>
/// <param name="pCharset">Character set of the column.</param>
/// <returns>True for example for a TBCDField on NUMERIC(15,2). Such a form opens only when FormatOptions maps the type.</returns>
function IsDoubtfulClass(const pStated: string; pFieldType, pSubType, pScale: Integer; const pCharset: string): Boolean;

/// <summary>True when two classes differ only in what the dataset decides: narrow or wide string, narrow or wide memo.</summary>
/// <param name="pA">A class name.</param>
/// <param name="pB">A class name.</param>
/// <returns>True for the same class too.</returns>
function IsSameFieldClass(const pA, pB: string): Boolean;

/// <summary>True when both classes hold the same sort of value: number, text or bytes, date and time, Boolean.</summary>
/// <param name="pA">A class name.</param>
/// <param name="pB">A class name.</param>
/// <returns>False for a class this unit does not know. A stored class is not used any more when the column has got another
/// sort of type.</returns>
function IsSameFieldSort(const pA, pB: string): Boolean;

/// <summary>The class a FIELD_PROPS text holds.</summary>
/// <param name="pProps">DL_FIELDS_INFO.FIELD_PROPS.</param>
/// <returns>The class name, '' = none.</returns>
function StoredFieldClass(const pProps: string): string;

/// <summary>A FIELD_PROPS text with the class set.</summary>
/// <param name="pProps">DL_FIELDS_INFO.FIELD_PROPS.</param>
/// <param name="pClass">Class name; '' = without a class.</param>
/// <returns>The other lines unchanged, the class as the last line.</returns>
function WithFieldClass(const pProps, pClass: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.FieldRepo.FbTypes;

const
  CLASS_STRING = 'TStringField';
  CLASS_MEMO = 'TMemoField';
  CLASS_BYTES = 'TBytesField';
  CLASS_VAR_BYTES = 'TVarBytesField';
  CLASS_CURRENCY = 'TCurrencyField';
  CLASS_BCD = 'TBCDField';
  CLASS_FMTBCD = 'TFMTBCDField';
  CLASS_OFFSET = 'TSQLTimeStampOffsetField';
  CLASS_TIME = 'TTimeField';
  FIREDAC_PREFIX = 'TFD';
  FIREDAC_MEMORY = 'TFDMemTable';
  LINE_BREAK = #13#10;
  CLASS_LINE_START = FR_CLASS_LINE + ' = ';
  CURRENCY_DECIMALS = 4; // TFDFormatOptions.MaxBcdScale, and the decimals of the type Currency

  FB_SHORT = 7;
  FB_LONG = 8;
  FB_FLOAT = 10;
  FB_DATE = 12;
  FB_TIME = 13;
  FB_CHAR = 14;
  FB_INT64 = 16;
  FB_BOOLEAN = 23;
  FB_DEC16 = 24;
  FB_DEC34 = 25;
  FB_INT128 = 26;
  FB_DOUBLE = 27;
  FB_TIME_TZ = 28;
  FB_TIMESTAMP_TZ = 29;
  FB_TIMESTAMP = 35;
  FB_VARCHAR = 37;
  FB_BLOB = 261;
  SUBTYPE_TEXT_BLOB = 1;
  SUBTYPE_OCTETS = 1;

  { classes that hold the same sort of value }
  FIELD_SORTS: array[0..3] of string = (
    ';TIntegerField;TSmallintField;TShortintField;TByteField;TWordField;TAutoIncField;TFDAutoIncField;TLongWordField;TLargeintField;' +
      'TFloatField;TCurrencyField;TSingleField;TExtendedField;TBCDField;TFMTBCDField;',
    ';TStringField;TWideStringField;TGuidField;TMemoField;TWideMemoField;TBlobField;TGraphicField;TBinaryField;TBytesField;TVarBytesField;',
    ';TDateField;TTimeField;TDateTimeField;TSQLTimeStampField;TSQLTimeStampOffsetField;',
    ';TBooleanField;');

function IsFireDacDataset(const pDatasetClass: string): Boolean;
begin
  Result := StartsText(FIREDAC_PREFIX, pDatasetClass);
end;

function IsFireDacQuery(const pDatasetClass: string): Boolean;
begin
  Result := IsFireDacDataset(pDatasetClass) and not SameText(pDatasetClass, FIREDAC_MEMORY);
end;

function PlainFieldClass(pFieldType, pSubType, pScale: Integer): string;

  function Exact(const pPlain: string): string;
  begin
    Result := if pScale = 0 then pPlain else if -pScale > CURRENCY_DECIMALS then CLASS_FMTBCD else CLASS_BCD;
  end;

begin
  case pFieldType of
    FB_SHORT: Result := Exact('TSmallintField');
    FB_LONG: Result := Exact('TIntegerField');
    FB_INT64: Result := Exact('TLargeintField');
    FB_FLOAT: Result := 'TSingleField';
    FB_DOUBLE: Result := 'TFloatField';
    FB_DATE: Result := 'TDateField';
    FB_TIME: Result := CLASS_TIME;
    FB_TIMESTAMP: Result := 'TSQLTimeStampField';
    FB_TIME_TZ, FB_TIMESTAMP_TZ: Result := CLASS_OFFSET;
    FB_BOOLEAN: Result := 'TBooleanField';
    FB_DEC16, FB_DEC34, FB_INT128: Result := CLASS_FMTBCD;
    FB_CHAR: Result := if pSubType = SUBTYPE_OCTETS then CLASS_BYTES else CLASS_STRING;
    FB_VARCHAR: Result := if pSubType = SUBTYPE_OCTETS then CLASS_VAR_BYTES else CLASS_STRING;
    FB_BLOB: Result := if pSubType = SUBTYPE_TEXT_BLOB then CLASS_MEMO else 'TBlobField';
  else
    Result := '';
  end;
end;

function FireDacFieldClass(pFieldType, pSubType, pScale: Integer; const pCharset: string): string;
begin
  Result := PlainFieldClass(pFieldType, pSubType, pScale);
  if pFieldType = FB_TIME_TZ then
    Result := CLASS_TIME
  else if FbIsOctets(pFieldType, pSubType, pCharset) then
    Result := if FbIsVarying(pFieldType) then CLASS_VAR_BYTES else CLASS_BYTES
  else if Result = CLASS_BCD then
    if pFieldType <> FB_INT64 then
      Result := CLASS_CURRENCY
    else if -pScale <> CURRENCY_DECIMALS then
      Result := CLASS_FMTBCD;
end;

function IsSameFieldClass(const pA, pB: string): Boolean;
begin
  Result := SameText(pA.Replace('TWide', 'T', [rfIgnoreCase]), pB.Replace('TWide', 'T', [rfIgnoreCase]));
end;

function IsDoubtfulClass(const pStated: string; pFieldType, pSubType, pScale: Integer; const pCharset: string): Boolean;
begin
  Result := IsSameFieldClass(pStated, PlainFieldClass(pFieldType, pSubType, pScale))
    and not IsSameFieldClass(pStated, FireDacFieldClass(pFieldType, pSubType, pScale, pCharset));
end;

function IsSameFieldSort(const pA, pB: string): Boolean;
var
  VSort: string;
begin
  Result := False;
  for VSort in FIELD_SORTS do
    if ContainsText(VSort, ';' + pA + ';') then
      Result := ContainsText(VSort, ';' + pB + ';');
end;

function StoredFieldClass(const pProps: string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pProps.Split([#10]) do
    if StartsText(CLASS_LINE_START, VLine) then
      Result := Trim(VLine.Substring(Length(CLASS_LINE_START)));
end;

function WithFieldClass(const pProps, pClass: string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pProps.Replace(#13, '').Split([#10]) do
    if (VLine <> '') and not StartsText(CLASS_LINE_START, VLine) then
      Result := Result + (if Result = '' then '' else LINE_BREAK) + VLine;
  if pClass <> '' then
    Result := Result + (if Result = '' then '' else LINE_BREAK) + CLASS_LINE_START + pClass;
end;

end.
