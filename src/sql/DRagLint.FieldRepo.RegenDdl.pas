unit DRagLint.FieldRepo.RegenDdl;

{ drag-lint 2.5 -- lane ORMDDL25: `repo ddl`, the DDL of a NEW empty Firebird 4 database from the field repository, in
  three phase files a loader can run around its own load: phase 1 domains, tables, computed columns and primary keys;
  phase 2 sequences; phase 3 unique keys, CHECK constraints, foreign keys, secondary indices and the comments. With
  constraints-late, NOT NULL, DEFAULT and domain CHECKs leave phase 1 and come back in phase 3 as ALTER DOMAIN /
  ALTER TABLE .. ALTER COLUMN statements (a primary-key column keeps NOT NULL: Firebird refuses a key on a nullable
  column). Pure: the regen-plan target model goes in, the three files come out; nothing here opens a database. The
  statements are the regen-plan ones (DRagLint.FieldRepo.RegenSql), so repo ddl and regen-plan cannot drift.
  2.6 ORMNONE26: the none records (DRagLint.FieldRepo.NoneRecord) are INSERT statements at the end of phase 2, before the
  foreign keys of phase 3. }

interface

uses
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.NoneRecord;  // dl:ok uses-global-census@bb58 -- REVIEWED 2026-12-24 ORMNONE26: the word off has one source, the unit that reads it; the refusal names it

const
  /// <summary>File name of phase 1 (domains, tables, computed columns, primary keys).</summary>
  RG_DDL_PHASE1 = 'ddl-1-tables.sql';
  /// <summary>File name of phase 2 (sequences, none records).</summary>
  RG_DDL_PHASE2 = 'ddl-2-sequences.sql';
  /// <summary>File name of phase 3 (late NOT NULL / DEFAULT, unique keys, checks, foreign keys, indices, comments).</summary>
  RG_DDL_PHASE3 = 'ddl-3-constraints.sql';

type
  /// <summary>One phase file of repo ddl.</summary>
  TRgDdlFile = record
    /// <summary>1, 2 or 3.</summary>
    Phase: Integer;
    /// <summary>RG_DDL_PHASE1 / 2 / 3.</summary>
    Name: string;
    /// <summary>The statements without terminator, in run order: SET AUTODDL OFF first, COMMIT last, so the file is one
    /// transaction (a failing statement leaves nothing of the phase behind and the file can run again).</summary>
    Statements: TArray<string>;
    /// <summary>The whole file: '-- ' header lines, then one statement per line ending in ';' (7-bit ASCII, CRLF).</summary>
    Text: string;
  end;

/// <summary>The model with every number written into a one-byte binary column as a byte: on a BINARY(1) /
/// CHAR(1) CHARACTER SET OCTETS domain or column, DEFAULT 0 becomes DEFAULT x'00' (Firebird stores the CHARACTER '0',
/// 48, for the bare number), and a CHECK that compares the column (or VALUE of such a domain) with a number --
/// =, &lt;&gt;, &lt;, &lt;=, &gt;, &gt;=, BETWEEN, IN -- compares ASCII_VAL(column) instead (the bare comparison
/// raises a conversion error on every insert).</summary>
/// <param name="pModel">The schema to write.</param>
/// <param name="pChanges">One line per rewritten default or check, e.g. "TOOLS.KIND: DEFAULT 0 -> DEFAULT x'00'".</param>
/// <returns>A copy of the model; pModel is not changed.</returns>
/// <remarks>A quoted literal ('A', '1') is left as written: it is a character by intent or by mistake, and only the
/// owner can tell (a quoted digit is listed in pChanges as "kept"). -1 .. -128 become x'FF' .. x'80'
/// (a one-byte enum that starts at -1). Numbers outside -128 .. 255 are left alone and listed.</remarks>
function ByteLiteralModel(const pModel: TFbSchemaModel; out pChanges: TArray<string>): TFbSchemaModel;

/// <summary>The three phase files of a NEW empty database for the schema model.</summary>
/// <param name="pModel">The schema to create: regen-plan's TARGET model (BuildRegenPlan without a source).</param>
/// <param name="pConstraintsLate">False: NOT NULL and DEFAULT stay in phase 1. True: they and the domain CHECKs move to
/// phase 3 as ALTER DOMAIN .. SET DEFAULT / SET NOT NULL / ADD CHECK and ALTER TABLE .. ALTER COLUMN .. SET DEFAULT /
/// SET NOT NULL (checks, NOT NULL, then defaults), placed before the keys of phase 3; a primary-key column keeps NOT NULL in phase 1.</param>
/// <param name="pRepoName">Repository path for the header lines.</param>
/// <param name="pByteNotes">Byte-literal rewrites already made on pModel (regen-plan's target is rewritten by
/// ByteLiteralModel before it gets here); listed in the phase 1 and phase 3 headers with this call's own.</param>
/// <param name="pNoneRecords">2.6: the none records in force (MergeNoneRecords), one INSERT each at the end of phase 2, in
/// table order: the given values, for every other stored column its default written out (with constraints-late the
/// defaults do not exist yet in phase 2), a nullable column without a default left out; nil = no INSERT.</param>
/// <returns>Exactly three files, phase 1, 2, 3; each is one transaction and runs on its own (phase 1 into an empty
/// database, phase 2 after it, phase 3 after the load).</returns>
/// <exception cref="ERgSqlError">A domain, column or constraint has no DDL clause (as regen-plan).</exception>
/// <exception cref="ENoneRecordError">A none record names a table or column the DDL does not create, or a computed column;
/// its table has no primary key; a key column is neither 0 nor 'N/A'; a NOT NULL column has no value and no default.</exception>
/// <remarks>Deterministic: the same model gives the same bytes. Triggers, procedures, views and grants are not part
/// of it (regen-plan reads them from a --source).</remarks>
function BuildPhasedDdl(const pModel: TFbSchemaModel; pConstraintsLate: Boolean; const pRepoName: string;
  const pByteNotes: TArray<string>; const pNoneRecords: TArray<TNoneRecord> = nil): TArray<TRgDdlFile>;  // dl:ok default-parameter@d975 -- REVIEWED 2026-12-24 ORMNONE26: a trailing default keeps every earlier caller; nil means what they had

type
  /// <summary>One none record as regen-plan writes it (2.9).</summary>
  TRgNoneInsert = record
    /// <summary>The table, as the model spells it.</summary>
    Table: string;
    /// <summary>The condition that finds the record, e.g. "ID" = 0 AND "CODE" = 'N/A'.</summary>
    KeyTest: string;
    /// <summary>INSERT INTO .. SELECT .. FROM RDB$DATABASE WHERE NOT EXISTS (..): adds the record unless a loaded row has
    /// its key.</summary>
    Statement: string;
  end;

/// <summary>The none records for a database whose tables may be loaded already.</summary>
/// <param name="pModel">regen-plan's TARGET model, after ByteLiteralModel.</param>
/// <param name="pRecords">The none records in force.</param>
/// <param name="pLeftOut">One line per record whose table is not in the model (its change was not selected, or the
/// table is gone from the repository).</param>
/// <returns>One entry per other record, in table order.</returns>
/// <exception cref="ENoneRecordError">As BuildPhasedDdl, except for a table that is not in the model.</exception>
function NoneRecordStatements(const pModel: TFbSchemaModel; const pRecords: TArray<TNoneRecord>;
  out pLeftOut: TArray<string>): TArray<TRgNoneInsert>;

/// <summary>The none records whose own foreign key finds no none record in the parent table.</summary>
/// <param name="pModel">The model BuildPhasedDdl gets; only read. Call this before BuildPhasedDdl.</param>
/// <param name="pRecords">The none records in force (MergeNoneRecords).</param>
/// <returns>One sentence per key, naming child, parent and key; nil when every key is met. A key with a NULL column
/// is not checked by Firebird and gives none.</returns>
/// <remarks>A warning, not a refusal: the load between phase 2 and 3 may bring the parent row.</remarks>
function NoneRecordGaps(const pModel: TFbSchemaModel; const pRecords: TArray<TNoneRecord>): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.FieldRepo.RegenProc,
  DRagLint.FieldRepo.RegenSql;

const
  KIND_PK = 'PK';
  KIND_UNIQUE = 'UNIQUE';
  KIND_FK = 'FK';
  KIND_CHECK = 'CHECK';
  DEFAULT_WORD = 'DEFAULT ';
  NULL_WORD = 'NULL';
  STMT_COMMIT = 'COMMIT';
  { one transaction per file (isql / TFDScript): a failing statement rolls the whole phase back, so the file can be
    run again after the data is fixed }
  STMT_ATOMIC = 'SET AUTODDL OFF';
  PHASE_ONE = 1;
  PHASE_TWO = 2;
  PHASE_THREE = 3;

function IsPkColumn(const pModel: TFbSchemaModel; const pTable, pColumn: string): Boolean;
var
  VConstraint: TFbConstraint;
  VName: string;
begin
  Result := False;
  for VConstraint in pModel.Constraints do
    if (VConstraint.TableName = pTable) and (VConstraint.Kind = KIND_PK) then  // dl:ok string-equality-comparison@26e7 -- REVIEWED 2026-12-23 Firebird identifiers from the repository are stored in capitals and quoted in the DDL: the match is meant to be exact
      for VName in VConstraint.Columns do
        if VName = pColumn then  // dl:ok string-equality-comparison@1deb -- REVIEWED 2026-12-23 Firebird identifiers from the repository are stored in capitals and quoted in the DDL: the match is meant to be exact
          Exit(True);
end;

function DomainNotNull(const pModel: TFbSchemaModel; const pDomain: string): Boolean;
var
  VDomain: TFbDomain;
begin
  Result := False;
  if pDomain <> '' then
    for VDomain in pModel.Domains do
      if VDomain.Name = pDomain then  // dl:ok string-equality-comparison@0e9d -- REVIEWED 2026-12-23 Firebird identifiers from the repository are stored in capitals and quoted in the DDL: the match is meant to be exact
        Exit(VDomain.NullFlag = 1);
end;

{ 'DEFAULT 0' -> 'SET DEFAULT 0' }
function SetDefault(const pSource: string): string;
begin
  Result := if pSource.ToUpper.StartsWith(DEFAULT_WORD) then 'SET ' + pSource else 'SET ' + DEFAULT_WORD + pSource;
end;

{ Strips NOT NULL / DEFAULT / domain CHECK from a copy of the model and returns the phase-3 statements that put them
  back: domain checks, then NOT NULL (domain, then column), then the defaults. NOT NULL goes BEFORE the defaults: once a
  domain has a DEFAULT, Firebird 4 accepts SET NOT NULL over rows that still hold NULL (it then reads them as the
  default while IS NULL stays true); without the default the NULL rows refuse the statement by name (ORMDDL25 proof). }
function MoveLate(var pModel: TFbSchemaModel): TArray<string>;
var
  VOrig: TFbSchemaModel;
  VDefaults, VChecks, VNotNull: TArray<string>;
  i: Integer;
  VColumn: TFbColumn;
  VTarget: string;
begin
  VOrig := pModel;
  pModel.Domains := Copy(VOrig.Domains);
  pModel.Columns := Copy(VOrig.Columns);
  VDefaults := nil;
  VChecks := nil;
  VNotNull := nil;
  for i := 0 to High(pModel.Domains) do
  begin
    VTarget := 'ALTER DOMAIN ' + QuoteName(pModel.Domains[i].Name) + ' ';
    if pModel.Domains[i].DefaultSource <> '' then
      VDefaults := VDefaults + [VTarget + SetDefault(pModel.Domains[i].DefaultSource)];
    if pModel.Domains[i].CheckSource <> '' then
      VChecks := VChecks + [VTarget + 'ADD ' + pModel.Domains[i].CheckSource];
    if pModel.Domains[i].NullFlag = 1 then
      VNotNull := VNotNull + [VTarget + 'SET NOT NULL'];
    pModel.Domains[i].DefaultSource := '';
    pModel.Domains[i].CheckSource := '';
    pModel.Domains[i].NullFlag := 0;
  end;
  for i := 0 to High(pModel.Columns) do
  begin
    VColumn := pModel.Columns[i];
    if (VColumn.ComputedSource <> '') or (VColumn.Identity <> fiNone) then
      Continue;
    VTarget := 'ALTER TABLE ' + QuoteName(VColumn.TableName) + ' ALTER COLUMN ' + QuoteName(VColumn.ColumnName) + ' ';
    if VColumn.OwnDefaultSource <> '' then
      VDefaults := VDefaults + [VTarget + SetDefault(VColumn.OwnDefaultSource)];
    pModel.Columns[i].OwnDefaultSource := '';
    if IsPkColumn(VOrig, VColumn.TableName, VColumn.ColumnName) then
      pModel.Columns[i].NullFlag := 1 { the key needs it now; the domain no longer says so }
    else
    begin
      if (VColumn.NullFlag = 1) and not DomainNotNull(VOrig, VColumn.DomainName) then
        VNotNull := VNotNull + [VTarget + 'SET NOT NULL'];
      pModel.Columns[i].NullFlag := 0;
    end;
  end;
  Result := VChecks + VNotNull + VDefaults;
end;

function ConstraintsOf(const pModel: TFbSchemaModel; const pKind: string): TArray<string>;
var
  VConstraint: TFbConstraint;
begin
  Result := nil;
  for VConstraint in pModel.Constraints do
    if VConstraint.Kind = pKind then  // dl:ok string-equality-comparison@5ef4 -- REVIEWED 2026-12-23 Firebird identifiers from the repository are stored in capitals and quoted in the DDL: the match is meant to be exact
      Result := Result + [ConstraintStatement(VConstraint, pModel)];
end;

function MakeFile(pPhase: Integer; const pName: string; const pHeader, pStatements: TArray<string>): TRgDdlFile;
begin
  Result.Phase := pPhase;
  Result.Name := pName;
  Result.Statements := [STMT_ATOMIC] + pStatements + [STMT_COMMIT];
  Result.Text := SqlFileText(pHeader, Result.Statements);
end;

function Header(const pTitle, pRepoName: string; pLate: Boolean; const pMore: TArray<string>): TArray<string>;
begin
  Result := ['drag-lint repo ddl: ' + pTitle, 'repository: ' + pRepoName,
    'NOT NULL / DEFAULT: ' + (if pLate then 'phase 3 (--constraints-late)' else 'phase 1'),
    'Firebird 4 or later, SQL dialect 3. Run once, into a NEW database: the statements are not idempotent.'] + pMore;
end;

const
  FB_CHAR_CODE = 14;
  FB_VARCHAR_CODE = 37;
  SUB_BINARY_CODE = 1;
  CHARSET_OCTETS = 'OCTETS';
  BYTE_MIN = -128;
  BYTE_MAX = 255;
  BYTE_WRAP = 256;
  { a number compared with the operand }
  CMP_TAIL = '\s*(=|<>|!=|<=|>=|<|>)\s*-?\d';

function IsByteType(pType, pSub, pLength, pChars: Integer; const pCharset: string): Boolean;
begin
  Result := ((pType = FB_CHAR_CODE) or (pType = FB_VARCHAR_CODE)) and
    ((pSub = SUB_BINARY_CODE) or SameText(pCharset, CHARSET_OCTETS)) and
    ((if pChars > 0 then pChars else pLength) = 1);
end;

function HexByte(pValue: Integer): string;
begin
  Result := 'x''' + IntToHex(if pValue < 0 then pValue + BYTE_WRAP else pValue, 2) + '''';
end;

{ DEFAULT <number>[ rest] -> DEFAULT x'NN'[ rest]; anything else is returned as it is }
function ByteDefault(const pSource, pWhat: string; var pChanges: TArray<string>): string;
var
  VMatch: TMatch;
  VValue: Integer;
begin
  Result := pSource;
  VMatch := TRegEx.Match(pSource, '^\s*DEFAULT\s+(-?\d+)\b(.*)$', [roIgnoreCase, roSingleLine]);
  if not VMatch.Success then
  begin
    if TRegEx.IsMatch(pSource, '^\s*DEFAULT\s+''\d+''', [roIgnoreCase]) then
      pChanges := pChanges + [pWhat + ': ' + pSource.Trim + ' kept (a quoted digit stores its character code)'];
    Exit;
  end;
  VValue := StrToIntDef(VMatch.Groups[1].Value, MaxInt);
  if (VValue < BYTE_MIN) or (VValue > BYTE_MAX) then
  begin
    pChanges := pChanges + [pWhat + ': ' + pSource.Trim + ' kept (not a byte value)'];
    Exit;
  end;
  Result := 'DEFAULT ' + HexByte(VValue) + VMatch.Groups[2].Value;
  pChanges := pChanges + [pWhat + ': ' + pSource.Trim + ' -> ' + Result.Trim];
end;

{ <operand> op n / BETWEEN n / IN (n -> ASCII_VAL(<operand>) ...; the operand is a bare or quoted name, or VALUE }
function ByteCheck(const pSource, pOperand, pWhat: string; var pChanges: TArray<string>): string;
var
  VName: string;
begin
  VName := '(?<![\w$."])(' + TRegEx.Escape(pOperand) + '|"' + TRegEx.Escape(pOperand) + '")(?![\w$"])';
  Result := TRegEx.Replace(pSource, '(?<!ASCII_VAL\()' + VName + '(?=' + CMP_TAIL +
    '|\s+(NOT\s+)?BETWEEN\s+-?\d|\s+(NOT\s+)?IN\s*\(\s*-?\d)', 'ASCII_VAL($1)', [roIgnoreCase]);
  if Result <> pSource then
    pChanges := pChanges + [pWhat + ': ' + pSource.Trim + ' -> ' + Result.Trim];
end;

function ByteLiteralModel(const pModel: TFbSchemaModel; out pChanges: TArray<string>): TFbSchemaModel;
var
  i, j: Integer;
  VByteDomains: TArray<string>;
  VDomain: TFbDomain;
  VColumn: TFbColumn;
  VIsByte: Boolean;
  VQuiet: TArray<string>;
begin
  VQuiet := nil;
  pChanges := nil;
  Result := pModel;
  Result.Domains := Copy(pModel.Domains);
  Result.Columns := Copy(pModel.Columns);
  Result.Constraints := Copy(pModel.Constraints);
  VByteDomains := nil;
  for i := 0 to High(Result.Domains) do
  begin
    VDomain := Result.Domains[i];
    if not IsByteType(VDomain.FieldType, VDomain.SubType, VDomain.FieldLength, VDomain.CharLength, VDomain.Charset) then
      Continue;
    VByteDomains := VByteDomains + [VDomain.Name];
    Result.Domains[i].DefaultSource := ByteDefault(VDomain.DefaultSource, 'domain ' + VDomain.Name, pChanges);
    if VDomain.CheckSource <> '' then
      Result.Domains[i].CheckSource := ByteCheck(VDomain.CheckSource, 'VALUE', 'domain ' + VDomain.Name, pChanges);
  end;
  for i := 0 to High(Result.Columns) do
  begin
    VColumn := Result.Columns[i];
    VIsByte := if VColumn.DomainName <> '' then MatchText(VColumn.DomainName, VByteDomains)
      else IsByteType(VColumn.FieldType, VColumn.SubType, VColumn.FieldLength, VColumn.CharLength, VColumn.Charset);
    if not VIsByte then
      Continue;
    if (VColumn.OwnDefaultSource = '') and (VColumn.DefaultSource <> '') then
      Result.Columns[i].DefaultSource := ByteDefault(VColumn.DefaultSource, '', VQuiet)
    else if VColumn.OwnDefaultSource <> '' then
    begin
      Result.Columns[i].OwnDefaultSource := ByteDefault(VColumn.OwnDefaultSource, VColumn.TableName + '.' + VColumn.ColumnName, pChanges);
      Result.Columns[i].DefaultSource := Result.Columns[i].OwnDefaultSource;
    end;
    for j := 0 to High(Result.Constraints) do
      if (Result.Constraints[j].Kind = KIND_CHECK) and SameText(Result.Constraints[j].TableName, VColumn.TableName) then
        Result.Constraints[j].CheckSource := ByteCheck(Result.Constraints[j].CheckSource, VColumn.ColumnName,
          'check ' + Result.Constraints[j].Name, pChanges);
  end;
end;

{ the table's primary key columns; nil without a key }
function KeyColumns(const pModel: TFbSchemaModel; const pTable: string): TArray<string>;
begin
  Result := nil;
  for var VConstraint: TFbConstraint in pModel.Constraints do
    if (VConstraint.Kind = KIND_PK) and SameText(VConstraint.TableName, pTable) then
      Exit(VConstraint.Columns);
end;

{ the default as an expression: the column's own, else the effective one, else the domain's; '' without one }
function DefaultValue(const pModel: TFbSchemaModel; const pColumn: TFbColumn): string;
begin
  Result := if pColumn.OwnDefaultSource <> '' then pColumn.OwnDefaultSource else pColumn.DefaultSource;
  if (Result = '') and (pColumn.DomainName <> '') then
    for var VDomain: TFbDomain in pModel.Domains do
      if SameText(VDomain.Name, pColumn.DomainName) then
        Result := VDomain.DefaultSource;
  Result := Result.Trim;
  if Result.ToUpper.StartsWith(DEFAULT_WORD) then
    Result := Result.Substring(Length(DEFAULT_WORD)).Trim;
end;

function IsByteColumn(const pModel: TFbSchemaModel; const pColumn: TFbColumn): Boolean;
begin
  if pColumn.DomainName <> '' then
    for var VDomain: TFbDomain in pModel.Domains do
      if SameText(VDomain.Name, pColumn.DomainName) then
        Exit(IsByteType(VDomain.FieldType, VDomain.SubType, VDomain.FieldLength, VDomain.CharLength, VDomain.Charset));
  Result := IsByteType(pColumn.FieldType, pColumn.SubType, pColumn.FieldLength, pColumn.CharLength, pColumn.Charset);
end;

{ the value of one column in the INSERT; '' leaves the column out }
function NoneValue(const pModel: TFbSchemaModel; const pRecord: TNoneRecord; const pColumn: TFbColumn): string;
var
  VNumber: Integer;
begin
  Result := pRecord.ValueOf(pColumn.ColumnName);
  if (Result = '') and (pColumn.Identity = fiNone) then
    Result := DefaultValue(pModel, pColumn);
  if TryStrToInt(Result, VNumber) and (VNumber >= BYTE_MIN) and (VNumber <= BYTE_MAX) and IsByteColumn(pModel, pColumn) then
    Result := HexByte(VNumber); { the bare number would store the character, see ByteLiteralModel }
end;

procedure RefuseNone(const pTable, pReason: string); noreturn;
begin
  raise ENoneRecordError.CreateFmt('none record of %s: %s', [pTable, pReason]);
end;

{ every given column is a stored column of the table }
procedure CheckNoneColumns(const pRecord: TNoneRecord; const pStored: TArray<TFbColumn>);
begin
  for var VName: string in pRecord.Columns do
  begin
    var VFound: Boolean := False;
    for var VColumn: TFbColumn in pStored do
      VFound := VFound or SameText(VColumn.ColumnName, VName);
    if not VFound then
      RefuseNone(pRecord.Table, 'the table has no stored column ' + VName + ' (a computed column takes no value)');
  end;
end;

type
  { the row of a none record, ready for an INSERT }
  TNoneRow = record
    { INSERT INTO "T" (columns) [OVERRIDING SYSTEM VALUE] }
    Head: string;
    { the values, comma separated }
    Values: string;
    { "K" = value AND .. }
    KeyTest: string;
  end;

{ the row of one none record; pTable is the table as the model spells it }
function NoneRow(const pModel: TFbSchemaModel; const pRecord: TNoneRecord; const pTable: string): TNoneRow;
var
  VNames: TArray<string>;
  VValues: TArray<string>;
  VTests: TArray<string>;
  VMissing: TArray<string>;
  VOverride: string;
begin
  var VStored: TArray<TFbColumn> := TableColumns(pModel, pTable, False);
  CheckNoneColumns(pRecord, VStored);
  var VKey: TArray<string> := KeyColumns(pModel, pTable);
  if VKey = nil then
    RefuseNone(pTable, 'the table has no primary key');
  VOverride := '';
  for var VColumn: TFbColumn in VStored do
  begin
    var VValue: string := NoneValue(pModel, pRecord, VColumn);
    var VIsKey: Boolean := MatchText(VColumn.ColumnName, VKey);
    var VRequired: Boolean := VIsKey or (VColumn.NullFlag = 1) or DomainNotNull(pModel, VColumn.DomainName);
    if VRequired and (SameText(VValue, NULL_WORD) or ((VValue = '') and (VIsKey or (VColumn.Identity = fiNone)))) then
      VMissing := VMissing + [VColumn.ColumnName]
    else if VValue <> '' then
    begin
      if VIsKey and not IsNoneKey(VValue) then
        RefuseNone(pTable, Format('the key column %s is %s; the key of a none record is 0 or ''N/A''', [VColumn.ColumnName, VValue]));
      if VColumn.Identity = fiAlways then
        VOverride := ' OVERRIDING SYSTEM VALUE';
      if VIsKey then
        VTests := VTests + [QuoteName(VColumn.ColumnName) + ' = ' + VValue];
      VNames := VNames + [QuoteName(VColumn.ColumnName)];
      VValues := VValues + [VValue];
    end;
  end;
  if VMissing <> nil then
    RefuseNone(pTable, 'NOT NULL column(s) without a value and without a default: ' + string.Join(', ', VMissing));
  Result.Head := Format('INSERT INTO %s (%s)%s', [QuoteName(pTable), string.Join(', ', VNames), VOverride]);
  Result.Values := string.Join(', ', VValues);
  Result.KeyTest := string.Join(' AND ', VTests);
end;

function NoneRecordStatements(const pModel: TFbSchemaModel; const pRecords: TArray<TNoneRecord>;
  out pLeftOut: TArray<string>): TArray<TRgNoneInsert>;
var
  VInsert: TRgNoneInsert;
begin
  Result := nil;
  pLeftOut := nil;
  for var VTable: TFbTable in pModel.Tables do
  begin
    var VIndex: Integer := NoneRecordIndex(pRecords, VTable.Name);
    if VIndex < 0 then
      Continue;
    var VRow: TNoneRow := NoneRow(pModel, pRecords[VIndex], VTable.Name);
    VInsert.Table := VTable.Name;
    VInsert.KeyTest := VRow.KeyTest;
    VInsert.Statement := Format('%s SELECT %s FROM RDB$DATABASE WHERE NOT EXISTS (SELECT 1 FROM %s WHERE %s)', [VRow.Head, VRow.Values,
      QuoteName(VTable.Name), VRow.KeyTest]);
    Result := Result + [VInsert];
  end;
  for var VRecord: TNoneRecord in pRecords do
  begin
    var VFound: Boolean := False;
    for VInsert in Result do
      VFound := VFound or SameText(VInsert.Table, VRecord.Table);
    if not VFound then
      pLeftOut := pLeftOut + ['none record of ' + VRecord.Table + ': the new database has no such table'];
  end;
end;

{ one INSERT per record, in the order of the model's tables; a record whose table is not created is refused }
function NoneInserts(const pModel: TFbSchemaModel; const pRecords: TArray<TNoneRecord>): TArray<string>;
begin
  Result := nil;
  for var VRecord: TNoneRecord in pRecords do
  begin
    var VFound: Boolean := False;
    for var VTable: TFbTable in pModel.Tables do
      VFound := VFound or SameText(VTable.Name, VRecord.Table);
    if not VFound then
      RefuseNone(VRecord.Table, Format('no such table in the DDL to write; remove a saved record with --none-record %s:%s --save',
        [VRecord.Table, NONE_RECORD_OFF]));
  end;
  for var VTable: TFbTable in pModel.Tables do
  begin
    var VIndex: Integer := NoneRecordIndex(pRecords, VTable.Name);
    if VIndex >= 0 then
    begin
      var VRow: TNoneRow := NoneRow(pModel, pRecords[VIndex], VTable.Name);
      Result := Result + [Format('%s VALUES (%s)', [VRow.Head, VRow.Values])];
    end;
  end;
end;

function NoneRecordGaps(const pModel: TFbSchemaModel; const pRecords: TArray<TNoneRecord>): TArray<string>;

  { True when the INSERT gives every column of the key a value: a key with a NULL column is not checked }
  function KeyIsSet(const pKey: TFbConstraint; const pRecord: TNoneRecord): Boolean;
  begin
    Result := True;
    for var VColumn: TFbColumn in TableColumns(pModel, pKey.TableName, False) do
      if MatchText(VColumn.ColumnName, pKey.Columns) then
      begin
        var VValue: string := NoneValue(pModel, pRecord, VColumn);
        if (VValue = '') or SameText(VValue, NULL_WORD) then
          Exit(False);
      end;
  end;

begin
  Result := nil;
  for var VKey: TFbConstraint in pModel.Constraints do
  begin
    if VKey.Kind <> KIND_FK then
      Continue;
    var VChild: Integer := NoneRecordIndex(pRecords, VKey.TableName);
    if (VChild < 0) or (NoneRecordIndex(pRecords, VKey.RefTable) >= 0) or not KeyIsSet(VKey, pRecords[VChild]) then
      Continue;
    Result := Result + [Format('the none record of %s points to %s through the foreign key %s, and %s has no none record: ' +
      'phase 3 stops at this key unless the load brings that row', [VKey.TableName, VKey.RefTable, VKey.Name, VKey.RefTable])];
  end;
end;

function BuildPhasedDdl(const pModel: TFbSchemaModel; pConstraintsLate: Boolean; const pRepoName: string;
  const pByteNotes: TArray<string>; const pNoneRecords: TArray<TNoneRecord>): TArray<TRgDdlFile>;
var
  VModel: TFbSchemaModel;
  VLate, VOne, VTwo, VThree: TArray<string>;
  VNone: TArray<string>;
  VNoneLine: TArray<string>;
  VDomain: TFbDomain;
  VTable: TFbTable;
  VGenerator: TFbGenerator;
  VIndex: TFbIndex;
  VBytes, VByteLines: TArray<string>;
  VLine: string;
begin
  VModel := ByteLiteralModel(pModel, VBytes);
  VByteLines := nil;
  for VLine in pByteNotes + VBytes do
    if not MatchStr('byte literal: ' + VLine, VByteLines) then
      VByteLines := VByteLines + ['byte literal: ' + VLine];
  VNone := NoneInserts(VModel, pNoneRecords); { before MoveLate takes the defaults out of the model }
  VNoneLine := if VNone = nil then nil else [Format('%d none record(s) (key 0 or ''N/A'') at the end: a loader must not load those keys again.',
    [Length(VNone)])];
  VLate := if pConstraintsLate then MoveLate(VModel) else nil;
  VOne := nil;
  for VDomain in VModel.Domains do
    VOne := VOne + [DomainStatement(VDomain)];
  for VTable in VModel.Tables do
    VOne := VOne + [CreateTableStatement(VTable, VModel)];
  for VTable in VModel.Tables do
    VOne := VOne + ComputedStatements(VTable.Name, VModel);
  VOne := VOne + ConstraintsOf(VModel, KIND_PK);
  VTwo := nil;
  for VGenerator in VModel.GeneratorFacts do
    VTwo := VTwo + [SequenceStatement(VGenerator)];
  VTwo := VTwo + VNone;
  VThree := VLate + ConstraintsOf(VModel, KIND_UNIQUE) + ConstraintsOf(VModel, KIND_CHECK) + ConstraintsOf(VModel, KIND_FK);
  for VIndex in VModel.Indices do
    VThree := VThree + IndexStatements(VIndex);
  VThree := VThree + SchemaCommentStatements(VModel);
  Result := [
    MakeFile(PHASE_ONE, RG_DDL_PHASE1, Header('phase 1 of 3 -- domains, tables (stored columns), computed columns, primary keys',
      pRepoName, pConstraintsLate, ['no foreign key, unique key, check or secondary index here (phase 3).',
      'create the database first, e.g. isql: CREATE DATABASE ''<file>'' USER ''<user>'' PASSWORD ''<pw>'' DEFAULT CHARACTER SET UTF8;'] + VByteLines), VOne),
    MakeFile(PHASE_TWO, RG_DDL_PHASE2, Header('phase 2 of 3 -- sequences (generators), starting values as in the repository' +
      (if VNone = nil then '' else '; none records'), pRepoName, pConstraintsLate, VNoneLine), VTwo),
    MakeFile(PHASE_THREE, RG_DDL_PHASE3, Header('phase 3 of 3 -- run after the load: ' +
      (if pConstraintsLate then 'defaults, domain checks and NOT NULL, then ' else '') +
      'unique keys, checks, foreign keys, secondary indices, comments', pRepoName, pConstraintsLate,
      ['a row that breaks a key stops the statement that adds it, naming the constraint: fix the row, run this file again ' +
      'from that statement.'] + VByteLines), VThree)];
end;

end.
