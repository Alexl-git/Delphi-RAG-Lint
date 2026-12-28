unit DRagLint.FieldRepo.ImportTextSize;

{ drag-lint 2.6 lane FIELDIMP26: the --text-size setting of `repo import-fields` -- a chosen size for a text column, by
  TABLE.FIELD or by domain, in place of the measured bucket. The setting is repository data (DL_META), so an import
  without the flag keeps it:
    tsize:<TABLE>    'FIELD=500;OTHER=text'
    tsize_domains    'D_NOTE=300;D_MEMO=text'
  Nothing here writes DL_FIELDS_INFO: the sizes change the import's schema model, and the ordinary change set carries
  them. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ModuleImport;

const
  /// <summary>Refusal: the value, the column's type or the column's use does not allow the size.</summary>
  E_TEXT_SIZE = 'E_TEXT_SIZE';
  /// <summary>Refusal: the repository has no such domain.</summary>
  E_NO_DOMAIN = 'E_NO_DOMAIN';
  /// <summary>Warning about an accepted size (shorter than the data, unused, shared domain).</summary>
  W_TEXT_SIZE = 'W_TEXT_SIZE';

type
  /// <summary>One size: a target and what its text columns become.</summary>
  TImportTextSize = record
    /// <summary>Repository table name, upper-case; '' for a domain.</summary>
    Table: string;
    /// <summary>Repository field name, or the domain name; upper-case.</summary>
    Name: string;
    /// <summary>Characters of the VARCHAR; TEXT_SIZE_BLOB = BLOB SUB_TYPE TEXT; TEXT_SIZE_NONE = remove the saved
    /// size.</summary>
    Chars: Integer;
    /// <summary>True when it came from the command line, False when it was saved by an earlier import.</summary>
    FromFlag: Boolean;
    /// <summary>The target as the user writes it: TABLE.FIELD or DOMAIN.</summary>
    /// <returns>The text.</returns>
    function Target: string;
    /// <summary>The value as the user writes it: a number, text or none.</summary>
    /// <returns>The text.</returns>
    function Value: string;
  end;

const
  /// <summary>TImportTextSize.Chars of the value 'text'.</summary>
  TEXT_SIZE_BLOB = 0;
  /// <summary>TImportTextSize.Chars of the value 'none'.</summary>
  TEXT_SIZE_NONE = -1;

/// <summary>Parses the --text-size values: TABLE.FIELD=n, TABLE.FIELD=text, DOMAIN=n, DOMAIN=text or ...=none.</summary>
/// <param name="pValues">The values, comma lists already split.</param>
/// <param name="pSizes">The sizes, FromFlag set; a later value of the same target replaces an earlier one.</param>
/// <param name="pBad">The first value that is not of that form ('' when all are).</param>
/// <returns>False when a value is malformed or its number is outside 1..8191.</returns>
function ParseTextSizes(const pValues: TArray<string>; out pSizes: TArray<TImportTextSize>; out pBad: string): Boolean;

/// <summary>Checks the TABLE.FIELD sizes of the command line against the import; needs no repository.</summary>
/// <param name="pPlan">The plan; on refusal its RefusalCode is E_NO_TABLE, E_NO_COLUMN or E_TEXT_SIZE (not a text
/// column, or BLOB text on a key column) and the message names the target.</param>
/// <param name="pSizes">The parsed sizes; domains are left to ApplyTextSizes.</param>
/// <returns>False when refused.</returns>
function CheckTextSizes(var pPlan: TModuleImportPlan; const pSizes: TArray<TImportTextSize>): Boolean;

/// <summary>Merges the command line with the saved sizes and applies the result to the plan's model.</summary>
/// <param name="pRepo">An open repository connection; only SELECTs run.</param>
/// <param name="pPlan">The plan, before PlanSchemaChanges. Text columns get their size, TABLE.FIELD before domain; a
/// column sized by its domain keeps DOMAIN_NAME, and the domain joins the model with the same type. Warnings are
/// added. On refusal: E_NO_DOMAIN, or E_TEXT_SIZE (a domain that is not text, or too many sizes to store).</param>
/// <param name="pFlags">The sizes of the command line.</param>
/// <param name="pMerged">What SaveTextSizes has to store.</param>
/// <returns>False when refused.</returns>
/// <remarks>A saved size whose column is gone or no longer text is a warning, not a refusal: the source changed, not the
/// command.</remarks>
function ApplyTextSizes(pRepo: TFDConnection; var pPlan: TModuleImportPlan; const pFlags: TArray<TImportTextSize>;
  out pMerged: TArray<TImportTextSize>): Boolean;

/// <summary>Stores the sizes after an apply; the tables of other imports are not touched.</summary>
/// <param name="pRepo">An open read-write repository connection.</param>
/// <param name="pPlan">The plan (its tables are the ones rewritten).</param>
/// <param name="pMerged">The sizes ApplyTextSizes returned.</param>
procedure SaveTextSizes(pRepo: TFDConnection; const pPlan: TModuleImportPlan; const pMerged: TArray<TImportTextSize>);

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  DRagLint.PipeMod.Protocol,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.Schema;

const
  META_TABLE_PREFIX = 'tsize:';
  META_DOMAINS = 'tsize_domains';
  { DL_META.META_VALUE is VARCHAR(1000) }
  MAX_META_VALUE = 1000;
  VALUE_BLOB = 'text';
  VALUE_NONE = 'none';
  ITEM_SEP = ';';
  FIELDS_TABLE = 'DL_FIELDS_INFO';

function TImportTextSize.Target: string;
begin
  Result := if Table = '' then Name else Table + '.' + Name;
end;

function TImportTextSize.Value: string;
begin
  Result := if Chars = TEXT_SIZE_NONE then VALUE_NONE else if Chars = TEXT_SIZE_BLOB then VALUE_BLOB else IntToStr(Chars);
end;

function IndexOfTarget(const pSizes: TArray<TImportTextSize>; const pTable, pName: string): Integer;
begin
  for var i: Integer := 0 to High(pSizes) do
    if SameText(pSizes[i].Table, pTable) and SameText(pSizes[i].Name, pName) then
      Exit(i);
  Result := -1;
end;

procedure Put(var pSizes: TArray<TImportTextSize>; const pSize: TImportTextSize);
var
  VAt: Integer;
begin
  VAt := IndexOfTarget(pSizes, pSize.Table, pSize.Name);
  if VAt >= 0 then
    pSizes[VAt] := pSize
  else
    pSizes := pSizes + [pSize];
end;

function ParseOne(const pText: string; out pSize: TImportTextSize): Boolean;
var
  VAt : Integer;
  VDot: Integer;
  VTarget: string;
  VValue : string;
begin
  pSize := Default(TImportTextSize);
  VAt := Pos('=', pText);
  if VAt = 0 then
    Exit(False);
  VTarget := Trim(Copy(pText, 1, VAt - 1)).ToUpperInvariant;
  VValue := Trim(Copy(pText, VAt + 1, MaxInt));
  VDot := Pos('.', VTarget);
  pSize.Table := Copy(VTarget, 1, VDot - 1);
  pSize.Name := Copy(VTarget, VDot + 1, MaxInt);
  if (pSize.Name = '') or ((VDot > 0) and (pSize.Table = '')) then
    Exit(False);
  if SameText(VValue, VALUE_BLOB) then
    pSize.Chars := TEXT_SIZE_BLOB
  else if SameText(VValue, VALUE_NONE) then
    pSize.Chars := TEXT_SIZE_NONE
  else
    Exit(TryStrToInt(VValue, pSize.Chars) and InRange(pSize.Chars, 1, IMPORT_MAX_TEXT_CHARS));
  Result := True;
end;

function ParseTextSizes(const pValues: TArray<string>; out pSizes: TArray<TImportTextSize>; out pBad: string): Boolean;
var
  VSize: TImportTextSize;
begin
  pSizes := nil;
  pBad := '';
  for var VText: string in pValues do
  begin
    if not ParseOne(VText, VSize) then
    begin
      pBad := VText;
      Exit(False);
    end;
    VSize.FromFlag := True;
    Put(pSizes, VSize);
  end;
  Result := True;
end;

function TableIsInPlan(const pPlan: TModuleImportPlan; const pTable: string): Boolean;
begin
  for var VTable: TModuleImportTable in pPlan.Tables do
    if SameText(VTable.Name, pTable) then
      Exit(True);
  Result := False;
end;

function ColumnIndex(const pPlan: TModuleImportPlan; const pTable, pField: string): Integer;
begin
  for var i: Integer := 0 to High(pPlan.Model.Columns) do
    if SameText(pPlan.Model.Columns[i].TableName, pTable) and SameText(pPlan.Model.Columns[i].ColumnName, pField) then
      Exit(i);
  Result := -1;
end;

function IsKeyColumn(const pPlan: TModuleImportPlan; const pColumn: TFbColumn): Boolean;
begin
  for var VCon: TFbConstraint in pPlan.Model.Constraints do
    if SameText(VCon.TableName, pColumn.TableName) and (IndexText(pColumn.ColumnName, VCon.Columns) >= 0) then
      Exit(True);
  Result := False;
end;

{ '' or why the column cannot take the size }
function WhyNot(const pPlan: TModuleImportPlan; pColumn: Integer; const pSize: TImportTextSize): string;
begin
  if not IsImportText(pPlan.Model.Columns[pColumn].FieldType, pPlan.Model.Columns[pColumn].SubType) then
    Exit('not a text column');
  Result := if (pSize.Chars = TEXT_SIZE_BLOB) and IsKeyColumn(pPlan, pPlan.Model.Columns[pColumn]) then
    'a key column cannot be BLOB SUB_TYPE TEXT' else '';
end;

function RefuseSize(var pPlan: TModuleImportPlan; const pCode: string; const pSize: TImportTextSize;
  const pWhy: string): Boolean;
begin
  pPlan.RefusalCode := pCode;
  pPlan.RefusalTable := if pSize.Table = '' then pSize.Name else pSize.Table;
  pPlan.RefusalMessage := Format('--text-size %s=%s: %s', [PmAscii(pSize.Target), pSize.Value, pWhy]);
  Result := False;
end;

function CheckTextSizes(var pPlan: TModuleImportPlan; const pSizes: TArray<TImportTextSize>): Boolean;
var
  VAt: Integer;
  VWhy: string;
begin
  for var VSize: TImportTextSize in pSizes do
    if VSize.Table <> '' then
    begin
      if not TableIsInPlan(pPlan, VSize.Table) then
        Exit(RefuseSize(pPlan, E_NO_TABLE, VSize, 'this import has no table ' + PmAscii(VSize.Table) +
          ' (repository name, --table-prefix included)'));
      { a saved size can be removed after its column is gone }
      if VSize.Chars = TEXT_SIZE_NONE then
        Continue;
      VAt := ColumnIndex(pPlan, VSize.Table, VSize.Name);
      if VAt < 0 then
        Exit(RefuseSize(pPlan, E_NO_COLUMN, VSize, 'table ' + PmAscii(VSize.Table) + ' has no field ' +
          PmAscii(VSize.Name) + ' (repository name)'));
      VWhy := WhyNot(pPlan, VAt, VSize);
      if VWhy <> '' then
        Exit(RefuseSize(pPlan, E_TEXT_SIZE, VSize, VWhy));
    end;
  Result := True;
end;

procedure ReadSaved(pRepo: TFDConnection; const pKey, pTable: string; var pSizes: TArray<TImportTextSize>);
var
  VSize: TImportTextSize;
begin
  for var VItem: string in GetRepoMeta(pRepo, pKey).Split([ITEM_SEP], TStringSplitOptions.ExcludeEmpty) do
    if ParseOne((if pTable = '' then '' else pTable + '.') + VItem, VSize) then
      Put(pSizes, VSize);
end;

{ the stored value of one table (or of the domains, pTable '') }
function StoredValue(const pSizes: TArray<TImportTextSize>; const pTable: string): string;
begin
  Result := '';
  for var VSize: TImportTextSize in pSizes do
    if SameText(VSize.Table, pTable) and (VSize.Chars <> TEXT_SIZE_NONE) then
      Result := Result + (if Result = '' then '' else ITEM_SEP) + VSize.Name + '=' + VSize.Value;
end;

function CountOf(pRepo: TFDConnection; const pSql, pArg: string): Integer;
begin
  Result := ScalarWide(pRepo, pSql, [pArg]);
end;

{ the DL_DOMAINS row; False when there is none }
function ReadDomain(pRepo: TFDConnection; const pName: string; out pDomain: TFbDomain): Boolean;
var
  VQuery: TFDQuery;
begin
  pDomain := Default(TFbDomain);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, 'SELECT * FROM ' + QuoteRepoIdent(REPO_TABLE_DOMAINS) + ' WHERE "DOMAIN_NAME" = :D', [pName]);
    Result := not VQuery.Eof;
    if not Result then
      Exit;
    pDomain.Name := VQuery.FieldByName('DOMAIN_NAME').AsString;
    pDomain.FieldType := VQuery.FieldByName('FIELD_TYPE').AsInteger;
    pDomain.SubType := VQuery.FieldByName('FIELD_SUBTYPE').AsInteger;
    pDomain.FieldLength := VQuery.FieldByName('FIELD_LENGTH').AsInteger;
    pDomain.CharLength := VQuery.FieldByName('CHAR_LENGTH').AsInteger;
    pDomain.Scale := VQuery.FieldByName('FIELD_SCALE').AsInteger;
    pDomain.Precision := VQuery.FieldByName('FIELD_PRECISION').AsInteger;
    pDomain.NullFlag := VQuery.FieldByName('NULL_FLAG').AsInteger;
    pDomain.DefaultSource := VQuery.FieldByName('DEFAULT_SOURCE').AsString;
    pDomain.CheckSource := VQuery.FieldByName('CHECK_SOURCE').AsString;
    pDomain.Charset := VQuery.FieldByName('CHARSET').AsString;
  finally
    VQuery.Free;
  end;
end;

{ E_NO_DOMAIN / E_TEXT_SIZE for the domains of the command line }
function CheckDomains(pRepo: TFDConnection; var pPlan: TModuleImportPlan; const pFlags: TArray<TImportTextSize>): Boolean;
var
  VDomain: TFbDomain;
begin
  for var VSize: TImportTextSize in pFlags do
    if (VSize.Table = '') and (VSize.Chars <> TEXT_SIZE_NONE) then
      if ReadDomain(pRepo, VSize.Name, VDomain) then
      begin
        if not IsImportText(VDomain.FieldType, VDomain.SubType) then
          Exit(RefuseSize(pPlan, E_TEXT_SIZE, VSize, 'not a text domain'));
      end
      else if CountOf(pRepo, 'SELECT COUNT(*) FROM ' + QuoteRepoIdent(FIELDS_TABLE) + ' WHERE "DOMAIN_NAME" = :D',
        VSize.Name) = 0 then
        Exit(RefuseSize(pPlan, E_NO_DOMAIN, VSize, 'the repository has no domain ' + PmAscii(VSize.Name) +
          ' (a column is written TABLE.FIELD)'));
  Result := True;
end;

{ 'TABLE.FIELD' -> DOMAIN_NAME of the plan's tables, as the repository holds them now }
procedure ReadColumnDomains(pRepo: TFDConnection; const pPlan: TModuleImportPlan; const pMap: TDictionary<string, string>);
var
  VQuery: TFDQuery;
begin
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    for var VTable: TModuleImportTable in pPlan.Tables do
    begin
      OpenWide(VQuery, 'SELECT "FIELD_NAME", "DOMAIN_NAME" FROM ' + QuoteRepoIdent(FIELDS_TABLE) +
        ' WHERE "TABLE_NAME" = :T AND COALESCE("DOMAIN_NAME", '''') <> ''''', [VTable.Name]);
      while not VQuery.Eof do
      begin
        pMap.AddOrSetValue(VTable.Name + '.' + VQuery.Fields[0].AsString, VQuery.Fields[1].AsString);
        VQuery.Next;
      end;
      VQuery.Close;
    end;
  finally
    VQuery.Free;
  end;
end;

{ gives one model column its size and says what the user should know }
procedure SizeColumn(var pPlan: TModuleImportPlan; pColumn: Integer; const pSize: TImportTextSize);
var
  VWhat: string;
  VKept: TArray<string>;
begin
  VWhat := pPlan.Model.Columns[pColumn].TableName + '.' + pPlan.Model.Columns[pColumn].ColumnName;
  SetImportTextType(pPlan.Model.Columns[pColumn].FieldType, pPlan.Model.Columns[pColumn].SubType,
    pPlan.Model.Columns[pColumn].FieldLength, pPlan.Model.Columns[pColumn].CharLength,
    pPlan.Model.Columns[pColumn].Charset, pSize.Chars);
  { the "no measured maximum" line speaks about a type that is no longer planned }
  VKept := nil;
  for var VLine: string in pPlan.Warnings do
    if not VLine.StartsWith(VWhat + ': ' + IMPORT_UNSIZED_TEXT) then
      VKept := VKept + [VLine];
  pPlan.Warnings := VKept;
  if (pSize.Chars > 0) and (pPlan.TextChars[pColumn] > pSize.Chars) then
    pPlan.Warnings := pPlan.Warnings + [Format('%s %s: VARCHAR(%d) is shorter than the source text (%d characters)',
      [W_TEXT_SIZE, VWhat, pSize.Chars, pPlan.TextChars[pColumn]])];
end;

{ the domain itself gets the size its columns got, so the DDL of the two agrees }
procedure SizeDomain(pRepo: TFDConnection; var pPlan: TModuleImportPlan; const pSize: TImportTextSize);
var
  VDomain: TFbDomain;
  VQuery: TFDQuery;
  VOther: TArray<string>;
begin
  if not ReadDomain(pRepo, pSize.Name, VDomain) then
    Exit;
  SetImportTextType(VDomain.FieldType, VDomain.SubType, VDomain.FieldLength, VDomain.CharLength, VDomain.Charset,
    pSize.Chars);
  pPlan.Model.Domains := pPlan.Model.Domains + [VDomain];
  if not pSize.FromFlag then
    Exit;
  VOther := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, 'SELECT DISTINCT "TABLE_NAME" FROM ' + QuoteRepoIdent(FIELDS_TABLE) + ' WHERE "DOMAIN_NAME" = :D ' +
      'ORDER BY 1', [pSize.Name]);
    while not VQuery.Eof do
    begin
      if not TableIsInPlan(pPlan, VQuery.Fields[0].AsString) then
        VOther := VOther + [VQuery.Fields[0].AsString];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
  if VOther <> nil then
    pPlan.Warnings := pPlan.Warnings + [Format('%s %s: tables outside this run use the domain too: %s', [W_TEXT_SIZE,
      pSize.Name, string.Join(' ', VOther)])];
end;

{ the size in force for a target, -1 when there is none (or it is being removed) }
function ActiveSize(const pSizes: TArray<TImportTextSize>; const pTable, pName: string): Integer;
begin
  Result := IndexOfTarget(pSizes, pTable, pName);
  if (Result >= 0) and (pSizes[Result].Chars = TEXT_SIZE_NONE) then
    Result := -1;
end;

procedure SizeColumns(pRepo: TFDConnection; var pPlan: TModuleImportPlan; const pSizes: TArray<TImportTextSize>);
var
  VDomains: TDictionary<string, string>;
  VUsed: TArray<Boolean>;
  VDomain: string;
  VWhy   : string;
  VAt: Integer;
begin
  SetLength(VUsed, Length(pSizes));
  VDomains := TDictionary<string, string>.Create;
  try
    ReadColumnDomains(pRepo, pPlan, VDomains);
    for var i: Integer := 0 to High(pPlan.Model.Columns) do  // dl:ok multiple-loop-jumps@a375 -- REVIEWED 2026-12-24 SELFLZ26: two guards at the head of the step
    begin
      VAt := ActiveSize(pSizes, pPlan.Model.Columns[i].TableName, pPlan.Model.Columns[i].ColumnName);
      VDomain := '';
      if (VAt < 0) and VDomains.TryGetValue(pPlan.Model.Columns[i].TableName + '.' + pPlan.Model.Columns[i].ColumnName,
        VDomain) then
        VAt := ActiveSize(pSizes, '', VDomain);
      if VAt < 0 then
        Continue;
      VWhy := WhyNot(pPlan, i, pSizes[VAt]);
      if VWhy <> '' then
      begin
        pPlan.Warnings := pPlan.Warnings + [Format('%s %s.%s: size %s of %s not used: %s', [W_TEXT_SIZE,
          pPlan.Model.Columns[i].TableName, pPlan.Model.Columns[i].ColumnName, pSizes[VAt].Value, pSizes[VAt].Target, VWhy])];
        Continue;
      end;
      VUsed[VAt] := True;
      SizeColumn(pPlan, i, pSizes[VAt]);
      pPlan.Model.Columns[i].DomainName := VDomain;
    end;
  finally
    VDomains.Free;
  end;
  for var i: Integer := 0 to High(pSizes) do
    if (pSizes[i].Table = '') and VUsed[i] then
      SizeDomain(pRepo, pPlan, pSizes[i])
    else if (pSizes[i].Table = '') and pSizes[i].FromFlag and (pSizes[i].Chars <> TEXT_SIZE_NONE) then
      pPlan.Warnings := pPlan.Warnings + [Format('%s %s: no text column of this run uses the domain', [W_TEXT_SIZE,
        pSizes[i].Name])]
    else if (pSizes[i].Table <> '') and (pSizes[i].Chars <> TEXT_SIZE_NONE) and (ColumnIndex(pPlan, pSizes[i].Table, pSizes[i].Name) < 0) then
      pPlan.Warnings := pPlan.Warnings + [Format('%s %s: a size is saved, but the source has no such column now',
        [W_TEXT_SIZE, pSizes[i].Target])];
end;

function ApplyTextSizes(pRepo: TFDConnection; var pPlan: TModuleImportPlan; const pFlags: TArray<TImportTextSize>;
  out pMerged: TArray<TImportTextSize>): Boolean;
begin
  pMerged := nil;
  if not CheckDomains(pRepo, pPlan, pFlags) then
    Exit(False);
  ReadSaved(pRepo, META_DOMAINS, '', pMerged);
  for var VTable: TModuleImportTable in pPlan.Tables do
    ReadSaved(pRepo, META_TABLE_PREFIX + VTable.Name, VTable.Name, pMerged);
  for var VSize: TImportTextSize in pFlags do
  begin
    if (VSize.Chars = TEXT_SIZE_NONE) and (IndexOfTarget(pMerged, VSize.Table, VSize.Name) < 0) then
      pPlan.Warnings := pPlan.Warnings + [Format('%s %s: no size was saved, nothing to remove', [W_TEXT_SIZE,
        PmAscii(VSize.Target)])];
    Put(pMerged, VSize);
  end;
  { refused before anything is written: a longer value would not fit DL_META }
  for var VSize: TImportTextSize in pFlags do
    if Length(StoredValue(pMerged, VSize.Table)) > MAX_META_VALUE then
      Exit(RefuseSize(pPlan, E_TEXT_SIZE, VSize, Format('too many sizes to store for one table (over %d characters)',
        [MAX_META_VALUE])));
  SizeColumns(pRepo, pPlan, pMerged);
  Result := True;
end;

procedure StoreValue(pRepo: TFDConnection; const pKey, pValue: string);
begin
  if pValue <> '' then
    SetRepoMeta(pRepo, pKey, pValue)
  else
    ExecWide(pRepo, 'DELETE FROM ' + QuoteRepoIdent(REPO_META_TABLE) + ' WHERE "META_KEY" = :K', [pKey]);
end;

procedure SaveTextSizes(pRepo: TFDConnection; const pPlan: TModuleImportPlan; const pMerged: TArray<TImportTextSize>);
begin
  for var VTable: TModuleImportTable in pPlan.Tables do
    StoreValue(pRepo, META_TABLE_PREFIX + VTable.Name, StoredValue(pMerged, VTable.Name));
  StoreValue(pRepo, META_DOMAINS, StoredValue(pMerged, ''));
end;

end.