unit DRagLint.FieldRepo.ModuleImport;

{ drag-lint 2.4 lane FIELDIMP24 (field-import spec 2026-12-22 sections 3 and 4, owner rulings O-ORM1..9 of
  2026-12-22): `repo import-fields` without the module -- the described tables of a data module become a
  TFbSchemaModel (Source 'module', FactsVersion 0) plus the per-field hints and the delete scope that
  DRagLint.FieldRepo.SchemaSeed plans with. Names, the wire -> FIELD_TYPE table, the scope / ownership checks and the
  DL_META provenance keys live here. No row data moves; nothing here talks to a module. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Driver,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.SchemaSeed;

const
  /// <summary>DL_META key prefix of an imported table's provenance ('import:' + TABLE_NAME).</summary>
  IMPORT_META_PREFIX = 'import:';
  /// <summary>Longest imported table name: DL_META keys are VARCHAR(63) and carry the 7-character prefix.</summary>
  IMPORT_MAX_TABLE_NAME = 56;
  /// <summary>Longest normalised name (the Firebird 4 identifier limit).</summary>
  IMPORT_MAX_NAME = 63;
  /// <summary>The none-date of the no-NULL rule (owner ruling O-ORM1): date / timestamp columns default to it.</summary>
  IMPORT_NONE_DATE = '1899-12-30';
  /// <summary>Longest UTF8 VARCHAR of an import, in characters.</summary>
  IMPORT_MAX_TEXT_CHARS = 8191;
  /// <summary>Start of the warning about an unsized text column nobody measured (after 'TABLE.FIELD: ').</summary>
  IMPORT_UNSIZED_TEXT = 'unsized text without a measured maximum';
  /// <summary>Warning: an existing generator does not have the name GEN_&lt;TABLE&gt;_&lt;FIELD&gt;.</summary>
  W_GENERATOR_NAME = 'W_GENERATOR_NAME';

type
  /// <summary>One table as the module described it (describe with "meta": true).</summary>
  TModuleImportSource = record
    /// <summary>The table name as list-tables gave it (what describe was asked for).</summary>
    SourceName: string;
    /// <summary>The description with meta.</summary>
    Meta: TPipeModTableMeta;
  end;

  /// <summary>The run-wide facts of an import.</summary>
  TModuleImportOptions = record
    /// <summary>The module kind (csv, excel, paradox, fake, ...).</summary>
    Kind: string;
    /// <summary>opened.server of the module (scrubbed; never a credential): the import's connection identity.</summary>
    Server: string;
    /// <summary>--table-prefix (prepended to every normalised table name).</summary>
    TablePrefix: string;
    /// <summary>The time zone the import assigns to zone-less timestamps (owner ruling O-ORM4).</summary>
    Zone: string;
    /// <summary>UTC ISO 8601 stamp written into the provenance value.</summary>
    StampUtc: string;
  end;

  /// <summary>One imported table.</summary>
  TModuleImportTable = record
    /// <summary>Repository table name.</summary>
    Name: string;
    /// <summary>The module's table name.</summary>
    SourceName: string;
    /// <summary>table_meta.source.</summary>
    Source: string;
    /// <summary>table_meta.label (else SourceName).</summary>
    SourceLabel: string;
    /// <summary>'' or the reason every change of the table is BLOCKED ('wire unsupported: COL (NATIVE)').</summary>
    Blocked: string;
    /// <summary>Generator names this table's identity columns plan (GEN_&lt;T&gt;_&lt;F&gt;).</summary>
    Generators: TArray<string>;
  end;

  /// <summary>Everything BuildModuleImport derives; RefusalCode &lt;&gt; '' = the import is refused, nothing to plan.</summary>
  TModuleImportPlan = record
    /// <summary>The schema model (Source 'module').</summary>
    Model: TFbSchemaModel;
    /// <summary>For each Model.Columns item the characters the source text needs: the measured maximum, else the
    /// declared size; -1 when unknown or not text.</summary>
    TextChars: TArray<Integer>;
    /// <summary>Per-field hints and (after CheckImportScope) the delete scope.</summary>
    Hints: TModuleFieldHints;
    /// <summary>The imported tables in source order.</summary>
    Tables: TArray<TModuleImportTable>;
    /// <summary>W_... lines ('W_NAME_SUFFIXED T.F: ...').</summary>
    Warnings: TArray<string>;
    /// <summary>E_NAME_COLLISION / E_NAME_TOO_LONG / E_TABLE_OWNED; '' when accepted.</summary>
    RefusalCode: string;
    /// <summary>The table the refusal names.</summary>
    RefusalTable: string;
    /// <summary>The refusal text.</summary>
    RefusalMessage: string;
  end;

/// <summary>Normalises a source name into a repository identifier (spec 3.2).</summary>
/// <param name="pText">The name as the source shows it.</param>
/// <param name="pIndex">1-based position, used for an empty result (COLUMN_n / TABLE_n).</param>
/// <param name="pIsTable">True for a table (prefix T_ before a leading digit), False for a field (F_).</param>
/// <returns>Trimmed, upper-case, every character outside A-Z 0-9 _ $ replaced by _, runs of _ collapsed, leading /
/// trailing _ stripped, at most 63 characters.</returns>
function NormaliseImportName(const pText: string; pIndex: Integer; pIsTable: Boolean): string;

/// <summary>Builds the model, the hints and the table list of an import (spec 3.2 - 3.3, section 4 as amended by the
/// owner rulings O-ORM1..9).</summary>
/// <param name="pSources">The described tables, in source order.</param>
/// <param name="pOptions">Kind, server, prefix, zone, stamp.</param>
/// <returns>The plan; RefusalCode E_NAME_COLLISION (two tables normalise to one name) or E_NAME_TOO_LONG (a table name
/// over 56 characters) when refused.</returns>
/// <remarks>Type rules (FIELD_TYPE codes, so FbTypes derives FIELD_AS_TYPE / VAR_TYPE as for Firebird): bool BOOLEAN
/// NOT NULL DEFAULT FALSE; i16/i32/i64 SMALLINT/INTEGER/BIGINT; f32 FLOAT; f64 DOUBLE; dec NUMERIC(p,s) / INT128 /
/// DECFLOAT(34) when the precision is unknown, a native Money column NUMERIC(18,4) typed Currency; date DATE and
/// ts / tstz TIMESTAMP WITH TIME ZONE, all NOT NULL DEFAULT the none-date; time TIME; timetz TIME WITH TIME ZONE;
/// sized text VARCHAR(n) / CHAR(n) UTF8 up to 8191; unsized text VARCHAR(10/20/35/50/100/200) over the measured maximum,
/// BLOB SUB_TYPE TEXT above 200 or when not measured; bytes VARCHAR OCTETS; blob BLOB typed TBytes (TPicture only for
/// an image native); memo BLOB SUB_TYPE TEXT; an identity column becomes BIGINT with a planned GEN_T_F sequence;
/// unsupported BLOCKS its table. A key gives a PK_T constraint.</remarks>
function BuildModuleImport(const pSources: TArray<TModuleImportSource>;
  const pOptions: TModuleImportOptions): TModuleImportPlan;

/// <summary>True for a type --text-size can change: CHAR / VARCHAR that is not OCTETS, or BLOB SUB_TYPE TEXT.</summary>
/// <param name="pFieldType">Firebird type code.</param>
/// <param name="pSubType">Its sub-type.</param>
/// <returns>True for text.</returns>
function IsImportText(pFieldType, pSubType: Integer): Boolean;

/// <summary>Sets the type facts of a column or domain to UTF8 VARCHAR(pChars), or to BLOB SUB_TYPE TEXT.</summary>
/// <param name="pFieldType">Receives the type code.</param>
/// <param name="pSubType">Receives the sub-type.</param>
/// <param name="pLength">Receives the length in bytes.</param>
/// <param name="pCharLength">Receives the length in characters (0 for the BLOB).</param>
/// <param name="pCharset">Receives UTF8.</param>
/// <param name="pChars">Characters, 1..IMPORT_MAX_TEXT_CHARS; 0 = BLOB SUB_TYPE TEXT.</param>
procedure SetImportTextType(var pFieldType, pSubType, pLength, pCharLength: Integer; var pCharset: string;  // dl:ok primitive-obsession@f66f -- REVIEWED 2026-12-24 SELFLZ26: sets the five system-table numbers of a text column
  pChars: Integer);

/// <summary>Reports the generators of the repository that do not have the name GEN_&lt;TABLE&gt;_&lt;FIELD&gt; (report only:
/// nothing is renamed).</summary>
/// <param name="pRepo">An open repository connection; only SELECTs run.</param>
/// <param name="pPlan">The plan, before PlanSchemaChanges. One W_GENERATOR_NAME warning per finding. When the identity
/// field's row already names another generator, the planned one is taken out, so the stored name stays and no second
/// generator is added; a name in DL_GENERATORS that only looks like the table's is a warning alone.</param>
procedure ReportForeignGenerators(pRepo: TFDConnection; var pPlan: TModuleImportPlan);

/// <summary>The DL_META value of an imported table: 'kind=..;conn=..;source=..;label=..;zone=..;at=..'.</summary>
/// <param name="pOptions">The run options.</param>
/// <param name="pTable">The table.</param>
/// <returns>The value (never a credential: conn is the module's scrubbed server text, source a path).</returns>
function ImportProvenanceValue(const pOptions: TModuleImportOptions; const pTable: TModuleImportTable): string;

/// <summary>Ownership check and delete scope (spec 3.4), run BEFORE planning; only SELECTs.</summary>
/// <param name="pRepo">An open repository connection.</param>
/// <param name="pOptions">The run options (kind + server identify "this import").</param>
/// <param name="pPlan">The plan: on success Hints.ScopeTables gets every table whose import: key names this kind and
/// connection (with pWholeSource False only those among the plan's tables); on refusal RefusalCode is E_TABLE_OWNED.</param>
/// <param name="pWholeSource">True when every table of the source was described (no --table): then a table whose
/// key names this import but that the source no longer lists is in scope too (its rows become unchecked deletes).
/// False for a --table run: the tables it did not ask for are left alone.</param>
/// <returns>False when refused.</returns>
function CheckImportScope(pRepo: TFDConnection; const pOptions: TModuleImportOptions;
  var pPlan: TModuleImportPlan; pWholeSource: Boolean): Boolean;

/// <summary>Marks every change of a table with an unsupported column as BLOCKED (its reason); other tables go on.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pSet">The change set PlanSchemaChanges returned.</param>
procedure BlockUnsupportedTables(const pPlan: TModuleImportPlan; var pSet: TFrChangeSet);

/// <summary>After an apply: writes / refreshes the import: key of every table with an applied field change and removes
/// the key of an in-scope table that has no DL_FIELDS_INFO row left.</summary>
/// <param name="pRepo">An open read-write repository connection.</param>
/// <param name="pOptions">The run options.</param>
/// <param name="pPlan">The plan.</param>
/// <param name="pApplied">The changes that were applied.</param>
procedure WriteImportProvenance(pRepo: TFDConnection; const pOptions: TModuleImportOptions;
  const pPlan: TModuleImportPlan; const pApplied: TArray<TFrChange>);

implementation

uses
  DRagLint.Sql.WideBind,
  System.Classes,
  System.StrUtils,
  System.Character,
  System.Math,
  System.Variants,
  System.Generics.Collections,
  DRagLint.FieldRepo.Schema;

const
  KEY_SEP = '|';
  FIELDS_TABLE = 'DL_FIELDS_INFO';
  { Firebird type codes (RDB$FIELD_TYPE) and sub-types }
  FB_SMALLINT = 7;
  FB_INTEGER = 8;
  FB_FLOAT = 10;
  FB_DATE = 12;
  FB_TIME = 13;
  FB_CHAR = 14;
  FB_BIGINT = 16;
  FB_BOOLEAN = 23;
  FB_DECFLOAT34 = 25;
  FB_INT128 = 26;
  FB_DOUBLE = 27;
  FB_TIME_TZ = 28;
  FB_TIMESTAMP_TZ = 29;
  FB_VARCHAR = 37;
  FB_BLOB = 261;
  FB_SUB_NUMERIC = 1;
  FB_SUB_TEXT = 1;
  FB_SUB_OCTETS = 1;
  { byte lengths }
  LEN_BOOL = 1;
  LEN_SMALLINT = 2;
  LEN_INTEGER = 4;
  LEN_BIGINT = 8;
  LEN_FLOAT = 4;
  LEN_DOUBLE = 8;
  LEN_DATE = 4;
  LEN_TIME = 4;
  LEN_TIME_TZ = 8;
  LEN_TIMESTAMP_TZ = 12;
  LEN_INT128 = 16;
  LEN_DECFLOAT34 = 16;
  LEN_BLOB = 8;
  UTF8_BYTES = 4;
  MAX_OCTETS = 32765;
  MAX_NUMERIC64_PRECISION = 18;
  MAX_NUMERIC_PRECISION = 38;
  MONEY_PRECISION = 18;
  MONEY_SCALE = 4;
  { owner ruling O-ORM2: unsized text buckets; data over 200 characters is BLOB SUB_TYPE TEXT }
  TEXT_BUCKETS: array[0..5] of Integer = (10, 20, 35, 50, 100, 200);
  { repository column lengths of the hint columns (field-repository schema) }
  MAX_DISPLAY_LABEL = 40;
  MAX_EDIT_FORMAT = 20;
  MAX_DOCUMENTATION = 220;
  CHARSET_UTF8 = 'UTF8';
  DEFAULT_PREFIX = 'DEFAULT ';
  DEFAULT_FALSE = 'DEFAULT FALSE';
  NONE_TS_SUFFIX = ' 00:00:00';
  VAR_TBYTES = 'TBytes';
  VAR_TBCD = 'TBCD';
  VAR_CURRENCY = 'Currency';
  NATIVE_MONEY: array[0..1] of string = ('MONEY', '$');
  NATIVE_IMAGE: array[0..3] of string = ('GRAPHIC', 'IMAGE', 'PICTURE', 'BITMAP');
  PK_PREFIX = 'PK_';
  GEN_PREFIX = 'GEN_';
  PREFIX_TABLE_DIGIT = 'T_';
  PREFIX_FIELD_DIGIT = 'F_';
  EMPTY_TABLE = 'TABLE_';
  EMPTY_FIELD = 'COLUMN_';
  SUFFIX_SEP = '_';
  { provenance value keys }
  PV_KIND = 'kind';
  PV_CONN = 'conn';
  PV_SOURCE = 'source';
  PV_LABEL = 'label';
  PV_ZONE = 'zone';
  PV_AT = 'at';
  PV_SEP = ';';
  { Excel formatCode -> Delphi DisplayFormat (spec 3.5); 0% is deliberately absent }
  EXCEL_FORMATS: array[0..9, 0..1] of string = (('0', '0'), ('0.00', '0.00'), ('#,##0', '#,##0'),
    ('#,##0.00', '#,##0.00'), ('yyyy-mm-dd', 'yyyy-mm-dd'), ('dd.mm.yyyy', 'dd.mm.yyyy'),
    ('dd/mm/yyyy', 'dd/mm/yyyy'), ('hh:mm', 'hh:nn'), ('hh:mm:ss', 'hh:nn:ss'),
    ('yyyy-mm-dd hh:mm:ss', 'yyyy-mm-dd hh:nn:ss'));
  DIALECT_EXCEL = 'excel';

function NormaliseImportName(const pText: string; pIndex: Integer; pIsTable: Boolean): string;
var
  VBuilder: TStringBuilder;
  VChar: Char;
  VLastUnderscore: Boolean;
begin
  VBuilder := TStringBuilder.Create;
  try
    VLastUnderscore := False;
    for VChar in Trim(pText).ToUpperInvariant do
      if CharInSet(VChar, ['A'..'Z', '0'..'9', '$']) then
      begin
        VBuilder.Append(VChar);
        VLastUnderscore := False;
      end
      else if not VLastUnderscore then
      begin
        VBuilder.Append('_');
        VLastUnderscore := True;
      end;
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
  while Result.StartsWith('_') do
    Delete(Result, 1, 1);
  while Result.EndsWith('_') do
    SetLength(Result, Length(Result) - 1);
  if Result = '' then
    Result := (if pIsTable then EMPTY_TABLE else EMPTY_FIELD) + IntToStr(pIndex)
  else if Result[1].IsDigit then
    Result := (if pIsTable then PREFIX_TABLE_DIGIT else PREFIX_FIELD_DIGIT) + Result;
  if Length(Result) > IMPORT_MAX_NAME then
    SetLength(Result, IMPORT_MAX_NAME);
end;

function Cut(const pText: string; pMax: Integer; const pWhat: string; var pWarnings: TArray<string>): string;
begin
  Result := pText;
  if Length(Result) > pMax then
  begin
    pWarnings := pWarnings + [Format('%s %s: %d characters cut to %d', [W_VALUE_CUT, pWhat, Length(Result), pMax])];
    SetLength(Result, pMax);
  end;
end;

function IsNative(const pNative: string; const pNames: array of string): Boolean;
var
  VUpper: string;
begin
  VUpper := UpperCase(pNative);
  for var VName in pNames do
    if VUpper.Contains(VName) then
      Exit(True);
  Result := False;
end;

function TextBucket(pMaxChars: Integer): Integer;
begin
  for var VBucket in TEXT_BUCKETS do
    if pMaxChars <= VBucket then
      Exit(VBucket);
  Result := -1;
end;

function DefaultSourceOf(const pText: string): string;
var
  VNumber: Double;
begin
  if pText = '' then
    Exit('');
  Result := DEFAULT_PREFIX + (if TryStrToFloat(pText, VNumber, TFormatSettings.Invariant) or
    MatchText(pText, ['TRUE', 'FALSE', 'NULL']) then pText else QuotedStr(pText));
end;

function ExcelDisplayFormat(const pMeta: TPipeModColumnMeta): string;
begin
  Result := '';
  if not SameText(pMeta.FormatDialect, DIALECT_EXCEL) then
    Exit;
  for var i := Low(EXCEL_FORMATS) to High(EXCEL_FORMATS) do
    if EXCEL_FORMATS[i, 0] = pMeta.DisplayFormat then
      Exit(EXCEL_FORMATS[i, 1]);
end;

procedure SetText(var pCol: TFbColumn; pChars: Integer; pFixed: Boolean);
begin
  pCol.FieldType := if pFixed then FB_CHAR else FB_VARCHAR;
  pCol.FieldLength := pChars * UTF8_BYTES;
  pCol.CharLength := pChars;
  pCol.Charset := CHARSET_UTF8;
end;

function IsImportText(pFieldType, pSubType: Integer): Boolean;
begin
  Result := (((pFieldType = FB_CHAR) or (pFieldType = FB_VARCHAR)) and (pSubType <> FB_SUB_OCTETS)) or
    ((pFieldType = FB_BLOB) and (pSubType = FB_SUB_TEXT));
end;

procedure SetImportTextType(var pFieldType, pSubType, pLength, pCharLength: Integer; var pCharset: string;  // dl:ok data-clump@f66f -- REVIEWED 2026-12-24 SELFLZ26: the shape of a Firebird text column, passed to one small setter
  pChars: Integer);
begin
  pFieldType := if pChars > 0 then FB_VARCHAR else FB_BLOB;
  pSubType := if pChars > 0 then 0 else FB_SUB_TEXT;
  pLength := if pChars > 0 then pChars * UTF8_BYTES else LEN_BLOB;
  pCharLength := pChars;
  pCharset := CHARSET_UTF8;
end;

procedure SetBlobText(var pCol: TFbColumn);
begin
  SetImportTextType(pCol.FieldType, pCol.SubType, pCol.FieldLength, pCol.CharLength, pCol.Charset, 0);
end;

{ Section 4 + O-ORM1..9 for one column; pVarType gets an override ('' = the dictionary's). False = unsupported. }
function MapWire(const pIn: TPipeModColumn; const pMeta: TPipeModColumnMeta; const pWhat: string;
  var pCol: TFbColumn; out pVarType: string; var pWarnings: TArray<string>): Boolean;
var
  VChars: Integer;
begin
  Result := True;
  pVarType := '';
  pCol.NullFlag := if pIn.Nullable then 0 else 1;
  pCol.DefaultSource := DefaultSourceOf(pMeta.DefaultText);
  case pIn.Wire of
    pwBool:
      begin
        pCol.FieldType := FB_BOOLEAN;
        pCol.FieldLength := LEN_BOOL;
        pCol.NullFlag := 1; { O-ORM7: BOOLEAN NOT NULL DEFAULT FALSE }
        if pCol.DefaultSource = '' then
          pCol.DefaultSource := DEFAULT_FALSE;
      end;
    pwI16:
      begin
        pCol.FieldType := FB_SMALLINT;
        pCol.FieldLength := LEN_SMALLINT;
      end;
    pwI32:
      begin
        pCol.FieldType := FB_INTEGER;
        pCol.FieldLength := LEN_INTEGER;
      end;
    pwI64:
      begin
        pCol.FieldType := FB_BIGINT;
        pCol.FieldLength := LEN_BIGINT;
      end;
    pwF32:
      begin
        pCol.FieldType := FB_FLOAT;
        pCol.FieldLength := LEN_FLOAT;
      end;
    pwF64:
      begin
        pCol.FieldType := FB_DOUBLE;
        pCol.FieldLength := LEN_DOUBLE;
      end;
    pwDec:
      if IsNative(pIn.Native, NATIVE_MONEY) then
      begin
        { O-ORM5: money -> NUMERIC(18,4) typed Currency }
        pCol.FieldType := FB_BIGINT;
        pCol.SubType := FB_SUB_NUMERIC;
        pCol.FieldLength := LEN_BIGINT;
        pCol.Precision := MONEY_PRECISION;
        pCol.Scale := -MONEY_SCALE;
        pVarType := VAR_CURRENCY;
      end
      else if InRange(pIn.Precision, 1, MAX_NUMERIC_PRECISION) then
      begin
        pCol.FieldType := if pIn.Precision <= MAX_NUMERIC64_PRECISION then FB_BIGINT else FB_INT128;
        pCol.SubType := FB_SUB_NUMERIC;
        pCol.FieldLength := if pIn.Precision <= MAX_NUMERIC64_PRECISION then LEN_BIGINT else LEN_INT128;
        pCol.Precision := pIn.Precision;
        pCol.Scale := -pIn.Scale;
        { FbTypes knows sub-type 1 / 2 only for the 7 / 8 / 16 integers: an INT128 NUMERIC gets its VAR_TYPE here }
        if pCol.FieldType = FB_INT128 then
          pVarType := VAR_TBCD;
      end
      else
      begin
        pCol.FieldType := FB_DECFLOAT34;
        pCol.FieldLength := LEN_DECFLOAT34;
      end;
    pwDate:
      begin
        pCol.FieldType := FB_DATE;
        pCol.FieldLength := LEN_DATE;
        pCol.NullFlag := 1; { O-ORM1: no-NULL, the none-date }
        if pCol.DefaultSource = '' then
          pCol.DefaultSource := DEFAULT_PREFIX + QuotedStr(IMPORT_NONE_DATE);
      end;
    pwTime:
      begin
        pCol.FieldType := FB_TIME;
        pCol.FieldLength := LEN_TIME;
      end;
    pwTs, pwTsTz:
      begin
        { O-ORM4: zone-less timestamps become TIMESTAMP WITH TIME ZONE (the zone is recorded in the provenance);
          O-ORM1: NOT NULL DEFAULT the none-date }
        pCol.FieldType := FB_TIMESTAMP_TZ;
        pCol.FieldLength := LEN_TIMESTAMP_TZ;
        pCol.NullFlag := 1;
        if pCol.DefaultSource = '' then
          pCol.DefaultSource := DEFAULT_PREFIX + QuotedStr(IMPORT_NONE_DATE + NONE_TS_SUFFIX);
      end;
    pwTimeTz:
      begin
        pCol.FieldType := FB_TIME_TZ;
        pCol.FieldLength := LEN_TIME_TZ;
      end;
    pwText:
      if pIn.Size > 0 then
      begin
        if pIn.Size > IMPORT_MAX_TEXT_CHARS then
          SetBlobText(pCol)
        else
          SetText(pCol, pIn.Size, pIn.Fixed);
      end
      else
      begin
        { O-ORM2: unsized text -> VARCHAR bucket up to 200 characters, else BLOB SUB_TYPE TEXT }
        VChars := if pMeta.MaxChars < 0 then -1 else TextBucket(pMeta.MaxChars);
        if VChars < 0 then
        begin
          SetBlobText(pCol);
          if pMeta.MaxChars < 0 then
            pWarnings := pWarnings + [Format('%s: %s: BLOB SUB_TYPE TEXT', [pWhat, IMPORT_UNSIZED_TEXT])];
        end
        else
          SetText(pCol, VChars, False);
      end;
    pwBytes:
      if InRange(pIn.Size, 1, MAX_OCTETS) then
      begin
        pCol.FieldType := FB_VARCHAR;
        pCol.SubType := FB_SUB_OCTETS;
        pCol.FieldLength := pIn.Size;
        pCol.CharLength := pIn.Size;
      end
      else
      begin
        pCol.FieldType := FB_BLOB;
        pCol.FieldLength := LEN_BLOB;
        pVarType := VAR_TBYTES;
      end;
    pwBlob:
      begin
        pCol.FieldType := FB_BLOB;
        pCol.FieldLength := LEN_BLOB;
        { O-ORM3: TBytes unless the column is known to hold an image }
        if not IsNative(pIn.Native, NATIVE_IMAGE) then
          pVarType := VAR_TBYTES;
      end;
    pwMemo:
      SetBlobText(pCol);
  else
    Result := False;
  end;
end;

function TableNameIndex(const pTables: TArray<TModuleImportTable>; const pName: string): Integer;
begin
  for var i := 0 to High(pTables) do
    if SameText(pTables[i].Name, pName) then
      Exit(i);
  Result := -1;
end;

procedure Refuse(var pPlan: TModuleImportPlan; const pCode, pTable, pMessage: string);
begin
  pPlan.RefusalCode := pCode;
  pPlan.RefusalTable := pTable;
  pPlan.RefusalMessage := pMessage;
end;

{ One table: normalised field names (suffixed on a collision), columns, hints, key, identity generators. }
procedure AddTable(var pPlan: TModuleImportPlan; var pTable: TModuleImportTable; const pSource: TModuleImportSource);
var
  VNames: TDictionary<string, string>;
  VUsed: TDictionary<string, Boolean>;
  VInfo: TPipeModTableInfo;
  VMeta: TPipeModColumnMeta;
  VCol: TFbColumn;
  VHint: TModuleFieldHint;
  VLabel, VBase, VName, VVarType, VGen: string;
  VKeys: TArray<string>;
  VSuffix: Integer;
  VCon: TFbConstraint;
begin
  VInfo := pSource.Meta.Info;
  VNames := TDictionary<string, string>.Create;
  VUsed := TDictionary<string, Boolean>.Create;
  try
    for var i := 0 to High(VInfo.Columns) do
    begin
      VMeta := if i <= High(pSource.Meta.Columns) then pSource.Meta.Columns[i] else TPipeModColumnMeta.Empty;
      VLabel := if VMeta.SourceLabel <> '' then VMeta.SourceLabel else VInfo.Columns[i].Name;
      VBase := NormaliseImportName(VLabel, i + 1, False);
      VName := VBase;
      VSuffix := 1;
      while VUsed.ContainsKey(VName) do
      begin
        Inc(VSuffix);
        VName := Copy(VBase, 1, IMPORT_MAX_NAME - Length(SUFFIX_SEP + IntToStr(VSuffix))) + SUFFIX_SEP + IntToStr(VSuffix);
      end;
      if VSuffix > 1 then
        pPlan.Warnings := pPlan.Warnings + [Format('%s %s.%s: "%s" normalises to %s, taken: named %s',
          [W_NAME_SUFFIXED, pTable.Name, VName, PmAscii(VLabel), VBase, VName])];
      VUsed.Add(VName, True);
      VNames.AddOrSetValue(VInfo.Columns[i].Name, VName);

      VCol := Default(TFbColumn);
      VCol.TableName := pTable.Name;
      VCol.ColumnName := VName;
      VCol.Position := i;
      if not MapWire(VInfo.Columns[i], VMeta, pTable.Name + '.' + VName, VCol, VVarType, pPlan.Warnings) then
      begin
        if pTable.Blocked = '' then
          pTable.Blocked := Format('wire unsupported: %s (%s)', [VInfo.Columns[i].Name, PmAscii(VInfo.Columns[i].Native)]);
        Continue;
      end;
      if VInfo.Columns[i].Identity then
      begin
        { O-ORM9: autoinc -> BIGINT + sequence GEN_<TABLE>_<FIELD> }
        VCol.FieldType := FB_BIGINT;
        VCol.SubType := 0;
        VCol.FieldLength := LEN_BIGINT;
        VCol.Scale := 0;
        VGen := GEN_PREFIX + pTable.Name + '_' + VName;
        if Length(VGen) <= IMPORT_MAX_NAME then
          pTable.Generators := pTable.Generators + [VGen]
        else
          pPlan.Warnings := pPlan.Warnings + [Format('%s.%s: sequence name %s is longer than %d characters: not planned',
            [pTable.Name, VName, VGen, IMPORT_MAX_NAME])];
      end;
      pPlan.Model.Columns := pPlan.Model.Columns + [VCol];
      pPlan.TextChars := pPlan.TextChars + [if not IsImportText(VCol.FieldType, VCol.SubType) then -1
        else if VMeta.MaxChars >= 0 then VMeta.MaxChars else if VInfo.Columns[i].Size > 0 then VInfo.Columns[i].Size else -1];

      VHint := Default(TModuleFieldHint);
      VHint.Table := pTable.Name;
      VHint.Field := VName;
      VHint.DisplayWidth := -1;
      if VLabel <> VName then
        VHint.DisplayLabel := Cut(VLabel, MAX_DISPLAY_LABEL, pTable.Name + '.' + VName + ' DISPLAY_LABEL', pPlan.Warnings);
      VHint.DisplayFormat := ExcelDisplayFormat(VMeta);
      if VMeta.DisplayWidth >= 0 then
        VHint.DisplayWidth := VMeta.DisplayWidth;
      VHint.EditFormat := Cut(VMeta.EditMask, MAX_EDIT_FORMAT, pTable.Name + '.' + VName + ' EDIT_FORMAT', pPlan.Warnings);
      VHint.Documentation := Cut(VMeta.Description, MAX_DOCUMENTATION, pTable.Name + '.' + VName + ' DOCUMENTATION',
        pPlan.Warnings);
      VHint.VarType := VVarType;
      pPlan.Hints.Fields := pPlan.Hints.Fields + [VHint];
    end;
    VKeys := nil;
    for var VKey in VInfo.Key do
      if VNames.TryGetValue(VKey, VName) then
        VKeys := VKeys + [VName];
    if VKeys <> nil then
    begin
      VCon := Default(TFbConstraint);
      VCon.Name := Copy(PK_PREFIX + pTable.Name, 1, IMPORT_MAX_NAME);
      VCon.TableName := pTable.Name;
      VCon.Kind := 'PK';
      VCon.Columns := VKeys;
      pPlan.Model.Constraints := pPlan.Model.Constraints + [VCon];
    end;
    pPlan.Model.Generators := pPlan.Model.Generators + pTable.Generators;
  finally
    VUsed.Free;
    VNames.Free;
  end;
end;

function BuildModuleImport(const pSources: TArray<TModuleImportSource>;
  const pOptions: TModuleImportOptions): TModuleImportPlan;
var
  VTable: TModuleImportTable;
  VOther: Integer;
begin
  Result := Default(TModuleImportPlan);
  Result.Model.Source := SCHEMA_SOURCE_MODULE;
  Result.Model.Database := pOptions.Kind + ':' + pOptions.Server;
  Result.Model.FactsVersion := 0;
  for var i := 0 to High(pSources) do
  begin
    VTable := Default(TModuleImportTable);
    VTable.SourceName := pSources[i].SourceName;
    VTable.Source := pSources[i].Meta.Source;
    VTable.SourceLabel := if pSources[i].Meta.TableLabel <> '' then pSources[i].Meta.TableLabel else
      pSources[i].SourceName;
    VTable.Name := NormaliseImportName(pOptions.TablePrefix + VTable.SourceLabel, i + 1, True);
    if Length(VTable.Name) > IMPORT_MAX_TABLE_NAME then
    begin
      Refuse(Result, E_NAME_TOO_LONG, VTable.Name, Format('table %s ("%s") is %d characters; an imported table name is ' +
        'at most %d (DL_META key import:<name>): use a shorter --table-prefix or source name', [VTable.Name,
        PmAscii(VTable.SourceLabel), Length(VTable.Name), IMPORT_MAX_TABLE_NAME]));
      Exit;
    end;
    VOther := TableNameIndex(Result.Tables, VTable.Name);
    if VOther >= 0 then
    begin
      Refuse(Result, E_NAME_COLLISION, VTable.Name, Format('"%s" and "%s" both normalise to %s: pick one with --table',
        [PmAscii(Result.Tables[VOther].SourceName), PmAscii(VTable.SourceName), VTable.Name]));
      Exit;
    end;
    AddTable(Result, VTable, pSources[i]);
    Result.Tables := Result.Tables + [VTable];
  end;
  TArray.Sort<string>(Result.Model.Generators);
end;

function ImportProvenanceValue(const pOptions: TModuleImportOptions; const pTable: TModuleImportTable): string;
begin
  Result := Format('%s=%s%s%s=%s%s%s=%s%s%s=%s%s%s=%s%s%s=%s', [PV_KIND, pOptions.Kind, PV_SEP, PV_CONN,
    PmAscii(pOptions.Server), PV_SEP, PV_SOURCE, PmAscii(pTable.Source), PV_SEP, PV_LABEL, PmAscii(pTable.SourceLabel),
    PV_SEP, PV_ZONE, PmAscii(pOptions.Zone), PV_SEP, PV_AT, pOptions.StampUtc]);
end;

function ProvenancePart(const pValue, pKey: string): string;
begin
  for var VPart in pValue.Split([PV_SEP]) do
    if VPart.StartsWith(pKey + '=') then
      Exit(Copy(VPart, Length(pKey) + 2, MaxInt));
  Result := '';
end;

function IsThisImport(const pValue: string; const pOptions: TModuleImportOptions): Boolean;
begin
  Result := SameText(ProvenancePart(pValue, PV_KIND), pOptions.Kind) and
    SameText(ProvenancePart(pValue, PV_CONN), PmAscii(pOptions.Server));
end;

function FieldRowCount(pRepo: TFDConnection; const pTable: string): Integer;
begin
  Result := ScalarWide(pRepo, 'SELECT COUNT(*) FROM ' + QuoteRepoIdent(FIELDS_TABLE) + ' WHERE "TABLE_NAME" = :T',
    [pTable]);
end;

function CheckImportScope(pRepo: TFDConnection; const pOptions: TModuleImportOptions;
  var pPlan: TModuleImportPlan; pWholeSource: Boolean): Boolean;
var
  VQuery: TFDQuery;
  VKeys: TDictionary<string, string>;
  VValue: string;
begin
  VKeys := TDictionary<string, string>.Create;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, 'SELECT "META_KEY", "META_VALUE" FROM ' + QuoteRepoIdent(REPO_META_TABLE) +
      ' WHERE "META_KEY" LIKE :P ORDER BY 1', [IMPORT_META_PREFIX + '%']);
    while not VQuery.Eof do
    begin
      VKeys.AddOrSetValue(Copy(VQuery.Fields[0].AsString, Length(IMPORT_META_PREFIX) + 1, MaxInt),
        VQuery.Fields[1].AsString);
      VQuery.Next;
    end;
    for var VTable in pPlan.Tables do
    begin
      if VKeys.TryGetValue(VTable.Name, VValue) then
      begin
        if not IsThisImport(VValue, pOptions) then
        begin
          Refuse(pPlan, E_TABLE_OWNED, VTable.Name, Format('table %s was imported from %s %s; use --table-prefix to ' +
            'import this source under another name', [VTable.Name, ProvenancePart(VValue, PV_KIND),
            ProvenancePart(VValue, PV_CONN)]));
          Exit(False);
        end;
      end
      else if FieldRowCount(pRepo, VTable.Name) > 0 then
      begin
        Refuse(pPlan, E_TABLE_OWNED, VTable.Name, Format('table %s already has repository rows from another source ' +
          '(Firebird, read-dfm or a hand edit); use --table-prefix to import this source under another name',
          [VTable.Name]));
        Exit(False);
      end;
    end;
    pPlan.Hints.ScopeTables := nil;
    for var VPair in VKeys do
      if IsThisImport(VPair.Value, pOptions) and (pWholeSource or (TableNameIndex(pPlan.Tables, VPair.Key) >= 0)) then
        pPlan.Hints.ScopeTables := pPlan.Hints.ScopeTables + [VPair.Key];
    TArray.Sort<string>(pPlan.Hints.ScopeTables);
    Result := True;
  finally
    VQuery.Free;
    VKeys.Free;
  end;
end;

{ GEN_<T>_<F> aside: does the name read as a generator of table pTable (T_SEQ, GEN_T, T_ID_GEN ...)? Every part
  beside the table name must be a generator word or a part of the field name, so GEN_T_LINE_ID of T_LINE does not. }
function LooksLikeGeneratorOf(const pName, pTable, pField: string): Boolean;
const
  WORDS: array[0..6] of string = ('GEN', 'G', 'SEQ', 'S', 'SEQUENCE', 'GENERATOR', 'ID');
var
  VText: string;
  VAt: Integer;
begin
  VText := SUFFIX_SEP + UpperCase(pName) + SUFFIX_SEP;
  VAt := Pos(SUFFIX_SEP + UpperCase(pTable) + SUFFIX_SEP, VText);
  if VAt = 0 then
    Exit(False);
  Delete(VText, VAt, Length(pTable) + 1);
  for var VPart: string in VText.Split([SUFFIX_SEP], TStringSplitOptions.ExcludeEmpty) do
    if (IndexText(VPart, WORDS) < 0) and (IndexText(VPart, pField.Split([SUFFIX_SEP])) < 0) then
      Exit(False);
  Result := True;
end;

function ReadNames(pRepo: TFDConnection; const pSql: string): TArray<string>;
var
  VQuery: TFDQuery;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(pSql);
    while not VQuery.Eof do
    begin
      Result := Result + [Trim(VQuery.Fields[0].AsString)];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function Without(const pNames: TArray<string>; const pName: string): TArray<string>;
begin
  Result := nil;
  for var VName: string in pNames do
    if not SameText(VName, pName) then
      Result := Result + [VName];
end;

procedure ReportForeignGenerators(pRepo: TFDConnection; var pPlan: TModuleImportPlan);
var
  VKnown  : TArray<string>;
  VUsed   : TArray<string>;
  VPlanned: TArray<string>;
  VField : string;
  VStored: string;
begin
  VKnown := ReadNames(pRepo, 'SELECT "GENERATOR_NAME" FROM ' + QuoteRepoIdent(REPO_TABLE_GENERATORS) + ' ORDER BY 1');
  VUsed := ReadNames(pRepo, 'SELECT DISTINCT "SEQUENCE_NAME" FROM ' + QuoteRepoIdent(FIELDS_TABLE) +
    ' WHERE COALESCE("SEQUENCE_NAME", '''') <> ''''');
  for var i: Integer := 0 to High(pPlan.Tables) do
  begin
    VPlanned := pPlan.Tables[i].Generators; { the loop replaces the table's array }
    for var VGen: string in VPlanned do
    begin
      VField := Copy(VGen, Length(GEN_PREFIX + pPlan.Tables[i].Name + '_') + 1, MaxInt);
      VStored := Trim(VarToStr(ScalarWide(pRepo, 'SELECT "SEQUENCE_NAME" FROM ' + QuoteRepoIdent(FIELDS_TABLE) +
        ' WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F', [pPlan.Tables[i].Name, VField])));
      if (VStored <> '') and not SameText(VStored, VGen) then
      begin
        pPlan.Warnings := pPlan.Warnings + [Format('%s %s.%s: the repository names generator %s, not %s: kept as it is, ' +
          'no second generator planned', [W_GENERATOR_NAME, pPlan.Tables[i].Name, VField, VStored, VGen])];
        pPlan.Tables[i].Generators := Without(pPlan.Tables[i].Generators, VGen);
        pPlan.Model.Generators := Without(pPlan.Model.Generators, VGen);
      end
      else
        for var VName: string in VKnown do
          if not SameText(VName, VGen) and (IndexText(VName, VUsed) < 0) and
            LooksLikeGeneratorOf(VName, pPlan.Tables[i].Name, VField) then
            pPlan.Warnings := pPlan.Warnings + [Format('%s %s.%s: the repository also has generator %s, which looks like ' +
              'this table''s; the import uses %s and renames nothing', [W_GENERATOR_NAME, pPlan.Tables[i].Name, VField,
              VName, VGen])];
    end;
  end;
end;

{ The first key component of a change target 'TABLE key1|key2'. }
function TargetKey(const pTarget: string): string;
var
  VAt: Integer;
begin
  VAt := Pos(' ', pTarget);
  Result := if VAt > 0 then Copy(pTarget, VAt + 1, MaxInt) else pTarget;
  VAt := Pos(KEY_SEP, Result);
  if VAt > 0 then
    Result := Copy(Result, 1, VAt - 1);
end;

procedure BlockUnsupportedTables(const pPlan: TModuleImportPlan; var pSet: TFrChangeSet);
var
  VKey: string;
begin
  for var VTable in pPlan.Tables do
    if VTable.Blocked <> '' then
      for var i := 0 to High(pSet.Changes) do
      begin
        VKey := TargetKey(pSet.Changes[i].Target);
        if SameText(VKey, VTable.Name) or SameText(VKey, Copy(PK_PREFIX + VTable.Name, 1, IMPORT_MAX_NAME)) or
          (IndexText(VKey, VTable.Generators) >= 0) then
          pSet.Changes[i].Blocked := VTable.Blocked;
      end;
end;

procedure WriteImportProvenance(pRepo: TFDConnection; const pOptions: TModuleImportOptions;
  const pPlan: TModuleImportPlan; const pApplied: TArray<TFrChange>);
var
  VTouched: TDictionary<string, Boolean>;
  VKey: string;
begin
  VTouched := TDictionary<string, Boolean>.Create;
  try
    for var VChange in pApplied do
      if VChange.Target.StartsWith(FIELDS_TABLE + ' ') then
        VTouched.AddOrSetValue(UpperCase(TargetKey(VChange.Target)), True);
    for var VTable in pPlan.Tables do
      if VTouched.ContainsKey(UpperCase(VTable.Name)) and (FieldRowCount(pRepo, VTable.Name) > 0) then
        SetRepoMeta(pRepo, IMPORT_META_PREFIX + VTable.Name, ImportProvenanceValue(pOptions, VTable));
    for var VTable in pPlan.Hints.ScopeTables do
    begin
      VKey := IMPORT_META_PREFIX + VTable;
      if FieldRowCount(pRepo, VTable) = 0 then
        ExecWide(pRepo, 'DELETE FROM ' + QuoteRepoIdent(REPO_META_TABLE) + ' WHERE "META_KEY" = :K', [VKey]);
    end;
  finally
    VTouched.Free;
  end;
end;

end.
