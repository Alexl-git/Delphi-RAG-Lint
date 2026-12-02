unit DRagLint.FieldRepo.RegenPlan;

{ drag-lint 1.64 -- lane RG-A, RG-PLAN (SPEC-db-regeneration sections 2, 3, 4, 5.2 - 5.4): the regeneration planner.
  Pure: the repository's schema model (authority for tables, columns, types, keys, indices, sequences) and, when a
  source database is given, its schema model, row counts and procedural extract go in; the plan comes out -- the
  change list with BLOCKED data-loss changes, the TARGET schema model, the load map and the plan directory files
  with their plan hash. Nothing here touches a database; regen-build (RG-PUMP, 1.65) executes a plan. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.RegenProc;

const
  /// <summary>The plan manifest; it carries the plan hash of every other file.</summary>
  RG_FILE_PLAN = 'plan.json';
  /// <summary>The canonical schema facts of the target, one per line (what regen-verify compares against).</summary>
  RG_FILE_FACTS = 'schema.facts';
  /// <summary>The load map (spec section 3).</summary>
  RG_FILE_LOAD = '30-load.json';
  /// <summary>The human summary (spec section 3).</summary>
  RG_FILE_REPORT = 'report.txt';
  /// <summary>Written by regen-build into the plan directory; its presence means a build started from the plan.</summary>
  RG_FILE_JOURNAL = 'journal.txt';
  /// <summary>Load source of a table read from the source database.</summary>
  RG_FROM_SOURCE = 'source';
  /// <summary>Load source of a table read from its seed CSV.</summary>
  RG_FROM_SEED = 'seed';
  /// <summary>A table that starts empty.</summary>
  RG_FROM_EMPTY = 'empty';

type
  /// <summary>Raised for an unusable selection or plan directory.</summary>
  ERgPlanError = class(Exception);

  /// <summary>What a change does to the source shape. rgcObject = a domain / sequence / constraint / index that
  /// differs; those follow the repository and are listed, never blocked, never selectable.</summary>
  TRgChangeKind = (rgcAddTable, rgcDropTable, rgcAddColumn, rgcDropColumn, rgcWidenColumn, rgcChangeColumn,
    rgcAlterColumn, rgcObject);

  /// <summary>One difference between the source and the repository.</summary>
  TRgChange = record
    /// <summary>Stable id: kind word, ':', TABLE or TABLE.COLUMN (object: 'object:' + the facts key).</summary>
    Id: string;
    /// <summary>The kind.</summary>
    Kind: TRgChangeKind;
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>Column name; '' for a table or object change.</summary>
    Column: string;
    /// <summary>Source shape, then repository shape ('' when absent).</summary>
    Detail: string;
    /// <summary>True when applying it would lose source data (spec 5.3): it needs its own id in the selection.</summary>
    Blocked: Boolean;
    /// <summary>Why it is blocked; '' when not.</summary>
    Reason: string;
    /// <summary>True when the target takes the repository shape for it.</summary>
    Selected: Boolean;
  end;

  /// <summary>The row count of one source table (from a read-only count at plan time).</summary>
  TRgTableCount = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>Rows.</summary>
    Rows: Int64;
    /// <summary>Makes a count.</summary>
    /// <param name="pTable">Table name.</param>
    /// <param name="pRows">Rows.</param>
    constructor Create(const pTable: string; pRows: Int64);
  end;

  /// <summary>Everything the planner reads.</summary>
  TRgPlanInput = record
    /// <summary>The repository's schema (DRagLint.FieldRepo.RegenRepoRead).</summary>
    Repo: TFbSchemaModel;
    /// <summary>The repository file, as shown in plan.json.</summary>
    RepoName: string;
    /// <summary>False = no source database: every repository table is created and loaded from its seed or left empty.</summary>
    HasSource: Boolean;
    /// <summary>The source database's schema (live reader).</summary>
    Source: TFbSchemaModel;
    /// <summary>The source Database value, never a password.</summary>
    SourceName: string;
    /// <summary>True when Procedural holds the source's procedural objects (files 70 / 80 / 90).</summary>
    HasProcedural: Boolean;
    /// <summary>The source's procedural extract (DRagLint.FieldRepo.RegenProcFb.ReadProceduralObjects).</summary>
    Procedural: TRgExtract;
    /// <summary>Source row counts; a table not listed has an unknown count (-1 in the load map).</summary>
    RowCounts: TArray<TRgTableCount>;
    /// <summary>Tables that have a seed CSV (any case).</summary>
    SeedTables: TArray<string>;
    /// <summary>'' or 'all' = every change that is not BLOCKED; otherwise a comma list of change ids, optionally with
    /// 'all'. A BLOCKED change is selected only by its own id.</summary>
    Select: string;
  end;

  /// <summary>One file of the plan directory.</summary>
  TRgPlanFile = record
    /// <summary>File name inside the plan directory.</summary>
    Name: string;
    /// <summary>File text: 7-bit ASCII, CRLF.</summary>
    Text: string;
    /// <summary>The statements of a SQL file, without terminator (empty for the other files).</summary>
    Statements: TArray<string>;
  end;

  /// <summary>How one target column is filled by the load.</summary>
  TRgLoadColumn = record
    /// <summary>Target column name.</summary>
    Name: string;
    /// <summary>Select expression over the source row (a quoted name or a CAST); '' = the column default / NULL.</summary>
    Expression: string;
  end;

  /// <summary>The load of one target table (one entry of 30-load.json).</summary>
  TRgLoad = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>RG_FROM_SOURCE, RG_FROM_SEED or RG_FROM_EMPTY.</summary>
    From: string;
    /// <summary>Stored columns in position order; empty for RG_FROM_EMPTY.</summary>
    Columns: TArray<TRgLoadColumn>;
    /// <summary>Primary key columns (the load order); empty when the table has none.</summary>
    OrderBy: TArray<string>;
    /// <summary>Source row count; -1 when not known or not loaded from the source.</summary>
    ExpectedRows: Int64;
    /// <summary>True when an identity column is GENERATED ALWAYS (the insert needs OVERRIDING SYSTEM VALUE).</summary>
    IdentityAlways: Boolean;
  end;

  /// <summary>A regeneration plan.</summary>
  TRgPlan = record
    /// <summary>Every difference, sorted by id.</summary>
    Changes: TArray<TRgChange>;
    /// <summary>Changes with Blocked set (selected or not).</summary>
    BlockedCount: Integer;
    /// <summary>The schema the new database gets.</summary>
    Target: TFbSchemaModel;
    /// <summary>The load map, by table name.</summary>
    Loads: TArray<TRgLoad>;
    /// <summary>Report lines for what is left out (external tables, constraints onto absent tables or columns).</summary>
    Skipped: TArray<string>;
    /// <summary>The plan directory files, sorted by name, plan.json included.</summary>
    Files: TArray<TRgPlanFile>;
    /// <summary>PlanHashOf(Files): SHA-256, lower-case hex.</summary>
    Hash: string;
  end;

/// <summary>The id word of a change kind (add-table, drop-column, widen-column, ...).</summary>
/// <param name="pKind">The kind.</param>
/// <returns>The word.</returns>
function ChangeKindText(pKind: TRgChangeKind): string;

/// <summary>Builds the plan.</summary>
/// <param name="pInput">Repository, optional source and selection.</param>
/// <returns>The plan; deterministic: the same input gives the same files and hash.</returns>
/// <exception cref="ERgPlanError">The selection names an id that is not in the change list.</exception>
/// <exception cref="ERgSqlError">A schema fact cannot be written as DDL.</exception>
/// <remarks>Blocked (spec 5.3): dropping a table that holds data, dropping a stored column, a type change that is not
/// a widening (same family, larger length / precision / integer size), NOT NULL on a column that has none, a new NOT
/// NULL column without default. An unselected change keeps the source shape. External tables are left out (reported).
/// A FOREIGN KEY whose referenced table or key is not in the target is left out (reported).</remarks>
function BuildRegenPlan(const pInput: TRgPlanInput): TRgPlan;

/// <summary>The canonical schema facts of a model: one line per domain, sequence, table, column, constraint and index,
/// key TAB value, sorted; source texts whitespace-normalised, column positions renumbered per table.</summary>
/// <param name="pModel">The model.</param>
/// <returns>The lines, each ending with CRLF.</returns>
/// <remarks>Owner names and reader stamps are left out, so a live read and a repository read of the same schema give
/// the same text.</remarks>
function SchemaFactsText(const pModel: TFbSchemaModel): string;

/// <summary>The plan hash: SHA-256 over name, LF, text, LF of every file except plan.json, in name order.</summary>
/// <param name="pFiles">The files.</param>
/// <returns>Lower-case hex.</returns>
function PlanHashOf(const pFiles: TArray<TRgPlanFile>): string;

/// <summary>Finds a plan file by name.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pName">File name.</param>
/// <param name="pFile">The file when found.</param>
/// <returns>True when found.</returns>
function FindPlanFile(const pPlan: TRgPlan; const pName: string; out pFile: TRgPlanFile): Boolean;

/// <summary>Writes the plan files into a directory (created when missing); files of an older plan are replaced.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pDir">The plan directory.</param>
/// <exception cref="ERgPlanError">The directory holds journal.txt: a build has started from it.</exception>
procedure WriteRegenPlan(const pPlan: TRgPlan; const pDir: string);

/// <summary>Checks a plan directory against the hash its plan.json records.</summary>
/// <param name="pDir">The plan directory.</param>
/// <param name="pHash">The recorded hash ('' when plan.json is missing or has none).</param>
/// <returns>True when plan.json and every file it hashes exist and the recomputed hash equals the recorded one.</returns>
function CheckPlanDir(const pDir: string; out pHash: string): Boolean;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.RegenSql;

const
  KIND_WORDS: array[TRgChangeKind] of string = ('add-table', 'drop-table', 'add-column', 'drop-column', 'widen-column',
    'change-column', 'alter-column', 'object');
  KIND_PK = 'PK';
  KIND_UNIQUE = 'UNIQUE';
  KIND_FK = 'FK';
  KIND_CHECK = 'CHECK';
  SELECT_ALL = 'all';
  CRLF = #13#10;
  FB_SMALLINT = 7;
  FB_INTEGER = 8;
  FB_BIGINT = 16;
  FB_INT128 = 26;
  FB_CHAR = 14;
  FB_VARCHAR = 37;
  RANK_SMALLINT = 1;
  RANK_INTEGER = 2;
  RANK_BIGINT = 3;
  RANK_INT128 = 4;
  UNKNOWN_ROWS = -1;
  { the plan files of spec section 3 }
  F_DATABASE = '00-database.sql';
  F_DOMAINS = '10-domains.sql';
  F_TABLES = '20-tables.sql';
  F_GENERATORS = '25-generators.sql';
  F_KEYS = '40-keys.sql';
  F_COMPUTED = '45-computed.sql';
  F_CHECKS = '50-checks.sql';
  F_FKS = '55-fks.sql';
  F_INDICES = '57-indices.sql';
  F_RESTART = '60-generators.sql';
  F_PROCEDURAL = '70-procedural.sql';
  F_GRANTS = '80-grants.sql';
  F_COMMENTS = '90-comments.sql';
  HASHED_FILES: array[0..15] of string = (F_DATABASE, F_DOMAINS, F_TABLES, F_GENERATORS, RG_FILE_LOAD, F_KEYS,
    F_COMPUTED, F_CHECKS, F_FKS, F_INDICES, F_RESTART, F_PROCEDURAL, F_GRANTS, F_COMMENTS, RG_FILE_REPORT, RG_FILE_FACTS);
  HASH_KEY = '"plan_hash": "';

constructor TRgTableCount.Create(const pTable: string; pRows: Int64);
begin
  Table := pTable;
  Rows := pRows;
end;

function ChangeKindText(pKind: TRgChangeKind): string;
begin
  Result := KIND_WORDS[pKind];
end;

{ ---- canonical facts ------------------------------------------------------------------------------------------------ }

function TypeKey(const pColumn: TFbColumn): string;
begin
  try
    Result := ColumnTypeText(pColumn);
  except
    on ERgSqlError do
      Result := Format('type %d/%d/%d', [pColumn.FieldType, pColumn.SubType, pColumn.FieldLength]);
  end;
end;

function DomainTypeKey(const pDomain: TFbDomain): string;
var
  vColumn: TFbColumn;
begin
  vColumn := Default(TFbColumn);
  vColumn.FieldType := pDomain.FieldType;
  vColumn.SubType := pDomain.SubType;
  vColumn.FieldLength := pDomain.FieldLength;
  vColumn.CharLength := pDomain.CharLength;
  vColumn.Scale := pDomain.Scale;
  vColumn.Precision := pDomain.Precision;
  vColumn.Charset := pDomain.Charset;
  Result := TypeKey(vColumn);
end;

function Flag(pValue: Boolean): string;
begin
  Result := if pValue then '1' else '0';
end;

function ColumnValue(const pColumn: TFbColumn; pRank: Integer): string;
begin
  Result := Format('pos=%d type=%s null=%d default=%s computed=%s identity=%d/%d/%d collate=%s desc=%s',
    [pRank, TypeKey(pColumn), pColumn.NullFlag, NormaliseSource(pColumn.OwnDefaultSource),
    NormaliseSource(pColumn.ComputedSource), Ord(pColumn.Identity), pColumn.IdentityStart, pColumn.IdentityIncrement,
    pColumn.Collation, NormaliseSource(pColumn.Description)]);
end;

{ a system index name (RDB$PRIMARY7 ...) is not a fact: Firebird gives a new one in the target }
function UserIndexName(const pName: string): string;
begin
  Result := if pName.StartsWith('RDB$') then '' else pName;
end;

function ConstraintValue(const pConstraint: TFbConstraint): string;
begin
  Result := Format('table=%s kind=%s cols=%s ref=%s/%s upd=%s del=%s check=%s index=%s desc=%s', [pConstraint.TableName,
    pConstraint.Kind, string.Join(',', pConstraint.Columns), pConstraint.RefTable, pConstraint.RefConstraint,
    pConstraint.UpdateRule, pConstraint.DeleteRule, NormaliseSource(pConstraint.CheckSource), UserIndexName(pConstraint.IndexName),
    Flag(pConstraint.IndexDescending)]);
end;

function IndexValue(const pIndex: TFbIndex): string;
begin
  Result := Format('table=%s unique=%s desc=%s inactive=%s expr=%s cols=%s description=%s', [pIndex.TableName,
    Flag(pIndex.Unique), Flag(pIndex.Descending), Flag(pIndex.Inactive), NormaliseSource(pIndex.ExpressionSource),
    string.Join(',', pIndex.Segments), NormaliseSource(pIndex.Description)]);
end;

{ key -> value of every fact; keys 'DOMAIN D', 'SEQUENCE G', 'TABLE T', 'COLUMN T.C', 'CONSTRAINT N', 'INDEX I' }
function FactMap(const pModel: TFbSchemaModel): TDictionary<string, string>;
var
  vDomain: TFbDomain;
  vGenerator: TFbGenerator;
  vTable: TFbTable;
  vColumn: TFbColumn;
  vConstraint: TFbConstraint;
  vIndex: TFbIndex;
  vTables: TList<string>;
  vName: string;
  vAll: TArray<TFbColumn>;
  i: Integer;
begin
  Result := TDictionary<string, string>.Create;
  for vDomain in pModel.Domains do
    Result.AddOrSetValue('DOMAIN ' + vDomain.Name, Format('type=%s null=%d default=%s check=%s collate=%s desc=%s',
      [DomainTypeKey(vDomain), vDomain.NullFlag, NormaliseSource(vDomain.DefaultSource), NormaliseSource(vDomain.CheckSource),
      vDomain.Collation, NormaliseSource(vDomain.Description)]));
  for vGenerator in pModel.GeneratorFacts do
    Result.AddOrSetValue('SEQUENCE ' + vGenerator.Name, Format('start=%d inc=%d desc=%s', [vGenerator.InitialValue,
      vGenerator.IncrementBy, NormaliseSource(vGenerator.Description)]));
  vTables := TList<string>.Create;
  try
    for vTable in pModel.Tables do
    begin
      Result.AddOrSetValue('TABLE ' + vTable.Name, Format('kind=%s external=%s desc=%s', [vTable.RelationKind,
        vTable.ExternalFile, NormaliseSource(vTable.Description)]));
      vTables.Add(vTable.Name);
    end;
    for vColumn in pModel.Columns do
      if not vTables.Contains(vColumn.TableName) then
        vTables.Add(vColumn.TableName);
    for vName in vTables do
    begin
      vAll := TableColumns(pModel, vName, False) + TableColumns(pModel, vName, True);
      TArray.Sort<TFbColumn>(vAll, TComparer<TFbColumn>.Construct(
        function(const pLeft, pRight: TFbColumn): Integer
        begin
          Result := pLeft.Position - pRight.Position;
          if Result = 0 then
            Result := CompareStr(pLeft.ColumnName, pRight.ColumnName);
        end));
      for i := 0 to High(vAll) do
        Result.AddOrSetValue('COLUMN ' + vName + '.' + vAll[i].ColumnName, ColumnValue(vAll[i], i));
    end;
  finally
    vTables.Free;
  end;
  for vConstraint in pModel.Constraints do
    Result.AddOrSetValue('CONSTRAINT ' + vConstraint.Name, ConstraintValue(vConstraint));
  for vIndex in pModel.Indices do
    Result.AddOrSetValue('INDEX ' + vIndex.Name, IndexValue(vIndex));
end;

function SortedKeys(pMap: TDictionary<string, string>): TArray<string>;
begin
  Result := pMap.Keys.ToArray;
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

function SchemaFactsText(const pModel: TFbSchemaModel): string;
var
  vMap: TDictionary<string, string>;
  vKey: string;
  vBuilder: TStringBuilder;
begin
  vMap := FactMap(pModel);
  vBuilder := TStringBuilder.Create;
  try
    for vKey in SortedKeys(vMap) do
      vBuilder.Append(vKey).Append(#9).Append(vMap[vKey]).Append(CRLF);
    Result := vBuilder.ToString;
  finally
    vBuilder.Free;
    vMap.Free;
  end;
end;

{ ---- model lookups -------------------------------------------------------------------------------------------------- }

function FindTable(const pModel: TFbSchemaModel; const pName: string; out pTable: TFbTable): Boolean;
var
  vTable: TFbTable;
begin
  for vTable in pModel.Tables do
    if vTable.Name = pName then
    begin
      pTable := vTable;
      Exit(True);
    end;
  pTable := Default(TFbTable);
  Result := False;
end;

function FindColumn(const pModel: TFbSchemaModel; const pTable, pColumn: string; out pCol: TFbColumn): Boolean;
var
  vCol: TFbColumn;
begin
  for vCol in pModel.Columns do
    if (vCol.TableName = pTable) and (vCol.ColumnName = pColumn) then
    begin
      pCol := vCol;
      Exit(True);
    end;
  pCol := Default(TFbColumn);
  Result := False;
end;

function DomainDefault(const pModel: TFbSchemaModel; const pDomain: string): string;
var
  vDomain: TFbDomain;
begin
  Result := '';
  for vDomain in pModel.Domains do
    if vDomain.Name = pDomain then
      Exit(vDomain.DefaultSource);
end;

function IsExternal(const pTable: TFbTable): Boolean;
begin
  Result := pTable.RelationKind = REPO_RELKIND_EXTERNAL;
end;

function IsTemporary(const pTable: TFbTable): Boolean;
begin
  Result := (pTable.RelationKind = REPO_RELKIND_GTT_PRESERVE) or (pTable.RelationKind = REPO_RELKIND_GTT_DELETE);
end;

function TableNames(const pModel: TFbSchemaModel): TArray<string>;
var
  vTable: TFbTable;
begin
  Result := nil;
  for vTable in pModel.Tables do
    Result := Result + [vTable.Name];
end;

function ColumnNames(const pModel: TFbSchemaModel; const pTable: string): TArray<string>;
var
  vCol: TFbColumn;
begin
  Result := nil;
  for vCol in pModel.Columns do
    if vCol.TableName = pTable then
      Result := Result + [vCol.ColumnName];
end;

function UnionSorted(const pLeft, pRight: TArray<string>): TArray<string>;
var
  vList: TStringList;
  vName: string;
begin
  vList := TStringList.Create;
  try
    vList.Sorted := True;
    vList.Duplicates := dupIgnore;
    vList.CaseSensitive := True;
    for vName in pLeft do
      vList.Add(vName);
    for vName in pRight do
      vList.Add(vName);
    Result := vList.ToStringArray;
  finally
    vList.Free;
  end;
end;

function Contains(const pList: TArray<string>; const pName: string): Boolean;
var
  vName: string;
begin
  Result := False;
  for vName in pList do
    if vName = pName then
      Exit(True);
end;

{ ---- column classification ------------------------------------------------------------------------------------------ }

function IntRank(pType: Integer): Integer;
begin
  case pType of
    FB_SMALLINT: Result := RANK_SMALLINT;
    FB_INTEGER: Result := RANK_INTEGER;
    FB_BIGINT: Result := RANK_BIGINT;
    FB_INT128: Result := RANK_INT128;
  else
    Result := 0;
  end;
end;

function CharsOf(const pColumn: TFbColumn): Integer;
begin
  Result := if pColumn.CharLength > 0 then pColumn.CharLength else pColumn.FieldLength;
end;

{ True when every source value fits the repository type unchanged (spec 5.3 "widened -> CAST"). }
function IsWidening(const pSource, pRepo: TFbColumn): Boolean;
begin
  Result := False;
  if (pSource.DomainName <> '') or (pRepo.DomainName <> '') then
    Exit;
  if (IntRank(pSource.FieldType) > 0) and (IntRank(pRepo.FieldType) > 0) then
    Exit((IntRank(pRepo.FieldType) >= IntRank(pSource.FieldType)) and (pRepo.Scale = pSource.Scale)
      and ((pSource.Precision = 0) or (pRepo.Precision >= pSource.Precision)));
  if (pSource.FieldType = pRepo.FieldType) and ((pRepo.FieldType = FB_CHAR) or (pRepo.FieldType = FB_VARCHAR)) then
    Result := (pSource.Charset = pRepo.Charset) and (pSource.SubType = pRepo.SubType) and (CharsOf(pRepo) > CharsOf(pSource));
end;

function NeedsValue(const pColumn: TFbColumn; const pModel: TFbSchemaModel): Boolean;
begin
  Result := (pColumn.NullFlag = 1) and (pColumn.Identity = fiNone) and (pColumn.ComputedSource = '')
    and (pColumn.OwnDefaultSource = '') and (DomainDefault(pModel, pColumn.DomainName) = '');
end;

function ShapeOf(const pColumn: TFbColumn): string;
begin
  Result := TypeKey(pColumn) + (if pColumn.NullFlag = 1 then ' NOT NULL' else '')
    + (if pColumn.OwnDefaultSource <> '' then ' ' + pColumn.OwnDefaultSource else '')
    + (if pColumn.ComputedSource <> '' then ' COMPUTED BY ' + pColumn.ComputedSource else '');
end;

{ ---- the planner ---------------------------------------------------------------------------------------------------- }

type
  TPlanner = class
  private
    FIn: TRgPlanInput;
    FChanges: TList<TRgChange>;
    FSkipped: TList<string>;
    FDropped: TList<string>;
    FSelectAll: Boolean;
    FSelected: TArray<string>;
    FTarget: TFbSchemaModel;
    procedure ParseSelection;
    procedure AddChange(pKind: TRgChangeKind; const pTable, pColumn, pDetail, pReason: string; pBlocked: Boolean);
    function IsSelected(const pId: string; pBlocked: Boolean): Boolean;
    function ChangeId(pKind: TRgChangeKind; const pTable, pColumn: string): string;
    procedure PlanTable(const pName: string);
    procedure PlanBothColumns(const pTable: string);
    procedure TakeTableFrom(const pModel: TFbSchemaModel; const pName: string; pWithColumns: Boolean);
    procedure TakeColumn(const pColumn: TFbColumn);
    procedure TakeObjects;
    procedure PlanObjectChanges;
    procedure CheckSelection;
  public
    constructor Create(const pInput: TRgPlanInput);
    destructor Destroy; override;
    function Run: TRgPlan;
  end;

constructor TPlanner.Create(const pInput: TRgPlanInput);
begin
  inherited Create;
  FIn := pInput;
  FChanges := TList<TRgChange>.Create;
  FSkipped := TList<string>.Create;
  FDropped := TList<string>.Create;
  FTarget := Default(TFbSchemaModel);
  FTarget.Source := 'plan';
  FTarget.Database := pInput.RepoName;
  FTarget.FactsVersion := pInput.Repo.FactsVersion;
end;

destructor TPlanner.Destroy;
begin
  FChanges.Free;
  FSkipped.Free;
  FDropped.Free;
  inherited;
end;

procedure TPlanner.ParseSelection;
var
  vToken: string;
begin
  FSelectAll := Trim(FIn.Select) = '';
  FSelected := nil;
  for vToken in FIn.Select.Split([',']) do
    if SameText(Trim(vToken), SELECT_ALL) then
      FSelectAll := True
    else if Trim(vToken) <> '' then
      FSelected := FSelected + [Trim(vToken)];
end;

function TPlanner.ChangeId(pKind: TRgChangeKind; const pTable, pColumn: string): string;
begin
  Result := ChangeKindText(pKind) + ':' + pTable + (if pColumn <> '' then '.' + pColumn else '');
end;

function TPlanner.IsSelected(const pId: string; pBlocked: Boolean): Boolean;
begin
  Result := Contains(FSelected, pId) or (FSelectAll and not pBlocked);
end;

procedure TPlanner.AddChange(pKind: TRgChangeKind; const pTable, pColumn, pDetail, pReason: string; pBlocked: Boolean);
var
  vChange: TRgChange;
begin
  vChange := Default(TRgChange);
  vChange.Kind := pKind;
  vChange.Table := pTable;
  vChange.Column := pColumn;
  vChange.Id := if pKind = rgcObject then 'object:' + pTable else ChangeId(pKind, pTable, pColumn);
  vChange.Detail := pDetail;
  vChange.Blocked := pBlocked;
  vChange.Reason := pReason;
  vChange.Selected := (pKind = rgcObject) or IsSelected(vChange.Id, pBlocked);
  FChanges.Add(vChange);
end;

procedure TPlanner.TakeColumn(const pColumn: TFbColumn);
begin
  FTarget.Columns := FTarget.Columns + [pColumn];
end;

procedure TPlanner.TakeTableFrom(const pModel: TFbSchemaModel; const pName: string; pWithColumns: Boolean);
var
  vTable: TFbTable;
  vColumn: TFbColumn;
begin
  if FindTable(pModel, pName, vTable) then
    FTarget.Tables := FTarget.Tables + [vTable];
  if pWithColumns then
    for vColumn in pModel.Columns do
      if vColumn.TableName = pName then
        TakeColumn(vColumn);
end;

procedure TPlanner.PlanBothColumns(const pTable: string);
var
  vName, vReason: string;
  vSrc, vRepo: TFbColumn;
  vInSrc, vInRepo, vBlocked: Boolean;
  vKind: TRgChangeKind;
begin
  for vName in UnionSorted(ColumnNames(FIn.Source, pTable), ColumnNames(FIn.Repo, pTable)) do
  begin
    vInSrc := FindColumn(FIn.Source, pTable, vName, vSrc);
    vInRepo := FindColumn(FIn.Repo, pTable, vName, vRepo);
    if vInRepo and not vInSrc then
    begin
      vBlocked := NeedsValue(vRepo, FIn.Repo);
      AddChange(rgcAddColumn, pTable, vName, ' -> ' + ShapeOf(vRepo),
        if vBlocked then 'NOT NULL without a default: the existing rows have no value for it' else '', vBlocked);
      if FChanges.Last.Selected then
        TakeColumn(vRepo);
    end
    else if vInSrc and not vInRepo then
    begin
      vBlocked := vSrc.ComputedSource = '';
      AddChange(rgcDropColumn, pTable, vName, ShapeOf(vSrc) + ' -> ',
        if vBlocked then 'the column holds data that would be lost' else '', vBlocked);
      if FChanges.Last.Selected then
      begin
        if vBlocked then
          FDropped.Add(pTable + '.' + vName);
      end
      else
        TakeColumn(vSrc);
    end
    else if ColumnValue(vSrc, 0) = ColumnValue(vRepo, 0) then
      TakeColumn(vRepo)
    else
    begin
      vReason := '';
      if TypeKey(vSrc) <> TypeKey(vRepo) then
      begin
        vKind := if IsWidening(vSrc, vRepo) then rgcWidenColumn else rgcChangeColumn;
        if vKind = rgcChangeColumn then
          vReason := 'the type change is not a widening: values may not fit (pre-scan by regen-build)';
      end
      else
      begin
        vKind := rgcAlterColumn;
        if (vRepo.NullFlag = 1) and (vSrc.NullFlag = 0) and (vRepo.Identity = fiNone) then
          vReason := 'NOT NULL on a column that allows NULL: existing NULLs would fail the load';
      end;
      AddChange(vKind, pTable, vName, ShapeOf(vSrc) + ' -> ' + ShapeOf(vRepo), vReason, vReason <> '');
      if FChanges.Last.Selected then
        TakeColumn(vRepo)
      else
        TakeColumn(vSrc);
    end;
  end;
end;

procedure TPlanner.PlanTable(const pName: string);
var
  vSrcTable, vRepoTable: TFbTable;
  vInSrc, vInRepo, vBlocked: Boolean;
begin
  vInSrc := FIn.HasSource and FindTable(FIn.Source, pName, vSrcTable);
  vInRepo := FindTable(FIn.Repo, pName, vRepoTable);
  if (vInRepo and IsExternal(vRepoTable)) or (vInSrc and IsExternal(vSrcTable)) then
  begin
    FSkipped.Add('external table ' + pName + ': not recreated (external files are refused)');
    Exit;
  end;
  if not FIn.HasSource then
    TakeTableFrom(FIn.Repo, pName, True)
  else if vInRepo and not vInSrc then
  begin
    AddChange(rgcAddTable, pName, '', ' -> ' + vRepoTable.RelationKind, '', False);
    if FChanges.Last.Selected then
      TakeTableFrom(FIn.Repo, pName, True);
  end
  else if vInSrc and not vInRepo then
  begin
    vBlocked := not IsTemporary(vSrcTable);
    AddChange(rgcDropTable, pName, '', vSrcTable.RelationKind + ' -> ',
      if vBlocked then 'the table holds data that would be lost' else '', vBlocked);
    if FChanges.Last.Selected then
    begin
      if vBlocked then
        FDropped.Add(pName);
    end
    else
      TakeTableFrom(FIn.Source, pName, True);
  end
  else
  begin
    TakeTableFrom(FIn.Repo, pName, False);
    PlanBothColumns(pName);
  end;
end;

{ Constraints and indices: a table whose definition came from the repository takes the repository's, a table kept from
  the source keeps the source's. Anything that names a column or table the target lacks is left out and reported. }
procedure TPlanner.TakeObjects;
var
  vTable: TFbTable;
  vFromSource: TDictionary<string, Boolean>;
  vConstraint, vFk: TFbConstraint;
  vIndex: TFbIndex;
  vCol: TFbColumn;
  vName: string;
  vOk: Boolean;
  vKeys: TList<TFbConstraint>;
  vFks: TList<TFbConstraint>;
  vDomains: TArray<string>;
  vDomain: TFbDomain;
  vGenerator: TFbGenerator;
  vRepoTable: TFbTable;

  function ColumnsExist(const pTable: string; const pNames: TArray<string>): Boolean;
  var
    vN: string;
  begin
    Result := True;
    for vN in pNames do
      Result := Result and FindColumn(FTarget, pTable, vN, vCol);
  end;

  { the referenced key by name; else (a DDL-read repository could not resolve it) the primary key of the table }
  function ResolveKey(var pFk: TFbConstraint): Boolean;
  var
    vK: TFbConstraint;
  begin
    for vK in vKeys do
      if (vK.Name = pFk.RefConstraint) and (vK.TableName = pFk.RefTable) then
        Exit(True);
    for vK in vKeys do
      if (vK.TableName = pFk.RefTable) and (vK.Kind = KIND_PK) then
      begin
        pFk.RefConstraint := vK.Name;
        Exit(True);
      end;
    Result := False;
  end;

begin
  vFromSource := TDictionary<string, Boolean>.Create;
  vKeys := TList<TFbConstraint>.Create;
  vFks := TList<TFbConstraint>.Create;
  try
    for vTable in FTarget.Tables do
      vFromSource.Add(vTable.Name, FIn.HasSource and not FindTable(FIn.Repo, vTable.Name, vRepoTable));
    for vTable in FTarget.Tables do
    begin
      for vConstraint in (if vFromSource[vTable.Name] then FIn.Source.Constraints else FIn.Repo.Constraints) do
        if vConstraint.TableName = vTable.Name then
        begin
          vOk := ColumnsExist(vTable.Name, vConstraint.Columns);
          if not vOk then
            FSkipped.Add(Format('constraint %s on %s: a key column is not in the target', [vConstraint.Name, vTable.Name]))
          else if vConstraint.Kind = KIND_FK then
            vFks.Add(vConstraint)
          else
            vKeys.Add(vConstraint);
        end;
      for vIndex in (if vFromSource[vTable.Name] then FIn.Source.Indices else FIn.Repo.Indices) do
        if vIndex.TableName = vTable.Name then
        begin
          if ColumnsExist(vTable.Name, vIndex.Segments) then
            FTarget.Indices := FTarget.Indices + [vIndex]
          else
            FSkipped.Add(Format('index %s on %s: a segment column is not in the target', [vIndex.Name, vTable.Name]));
        end;
    end;
    for vFk in vFks do
    begin
      vConstraint := vFk;
      if vFromSource.ContainsKey(vConstraint.RefTable) and ResolveKey(vConstraint) then
        vKeys.Add(vConstraint)
      else
        FSkipped.Add(Format('foreign key %s on %s: the referenced %s (%s) is not in the target', [vConstraint.Name,
          vConstraint.TableName, vConstraint.RefTable, vConstraint.RefConstraint]));
    end;
    FTarget.Constraints := vKeys.ToArray;
  finally
    vFks.Free;
    vKeys.Free;
    vFromSource.Free;
  end;
  { domains: the repository's, plus the source domains a kept source column still uses }
  FTarget.Domains := FIn.Repo.Domains;
  vDomains := nil;
  for vDomain in FIn.Repo.Domains do
    vDomains := vDomains + [vDomain.Name];
  for vCol in FTarget.Columns do
    if (vCol.DomainName <> '') and not Contains(vDomains, vCol.DomainName) then
      for vDomain in FIn.Source.Domains do
        if vDomain.Name = vCol.DomainName then
        begin
          FTarget.Domains := FTarget.Domains + [vDomain];
          vDomains := vDomains + [vDomain.Name];
        end;
  { sequences: the repository's, plus the source's it does not have (procedural code may use them) }
  FTarget.GeneratorFacts := FIn.Repo.GeneratorFacts;
  for vName in FIn.Repo.Generators do
    FTarget.Generators := FTarget.Generators + [vName];
  if FIn.HasSource then
    for vGenerator in FIn.Source.GeneratorFacts do
      if not Contains(FTarget.Generators, vGenerator.Name) then
      begin
        FTarget.GeneratorFacts := FTarget.GeneratorFacts + [vGenerator];
        FTarget.Generators := FTarget.Generators + [vGenerator.Name];
      end;
  SortSchemaModel(FTarget);
end;

procedure TPlanner.PlanObjectChanges;
var
  vSrc, vRepo: TDictionary<string, string>;
  vKey, vLeft, vRight: string;
  vKeys: TArray<string>;
begin
  vSrc := FactMap(FIn.Source);
  vRepo := FactMap(FIn.Repo);
  try
    vKeys := UnionSorted(SortedKeys(vSrc), SortedKeys(vRepo));
    for vKey in vKeys do
    begin
      if vKey.StartsWith('TABLE ') or vKey.StartsWith('COLUMN ') then
        Continue;
      if not vSrc.TryGetValue(vKey, vLeft) then
        vLeft := '';
      if not vRepo.TryGetValue(vKey, vRight) then
        vRight := '';
      if vLeft <> vRight then
        AddChange(rgcObject, vKey, '', if vLeft = '' then 'added' else if vRight = '' then 'dropped' else 'changed', '', False);
    end;
  finally
    vSrc.Free;
    vRepo.Free;
  end;
end;

procedure TPlanner.CheckSelection;
var
  vId: string;
  vChange: TRgChange;
  vFound: Boolean;
begin
  for vId in FSelected do
  begin
    vFound := False;
    for vChange in FChanges do
      vFound := vFound or ((vChange.Kind <> rgcObject) and (vChange.Id = vId));
    if not vFound then
      raise ERgPlanError.CreateFmt('--select names %s, which is not a change of this plan', [vId]);
  end;
end;

{ ---- files ---------------------------------------------------------------------------------------------------------- }

function JsonStr(const pText: string): string;
var
  vChar: Char;
begin
  Result := '"';
  for vChar in pText do
    case vChar of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #0..#31: Result := Result + Format('\u%.4x', [Ord(vChar)]);
    else
      Result := Result + vChar;
    end;
  Result := Result + '"';
end;

function JsonBool(pValue: Boolean): string;
begin
  Result := if pValue then 'true' else 'false';
end;

function JsonList(const pItems: TArray<string>): string;
var
  vParts: TArray<string>;
  i: Integer;
begin
  SetLength(vParts, Length(pItems));
  for i := 0 to High(pItems) do
    vParts[i] := JsonStr(pItems[i]);
  Result := '[' + string.Join(', ', vParts) + ']';
end;

function AsciiOnly(const pText: string): string;
var
  vBuilder: TStringBuilder;
  vChar: Char;
begin
  vBuilder := TStringBuilder.Create;
  try
    for vChar in pText do
      if Ord(vChar) > Ord(High(AnsiChar)) div 2 then
        vBuilder.Append('?')
      else
        vBuilder.Append(vChar);
    Result := vBuilder.ToString;
  finally
    vBuilder.Free;
  end;
end;

function MakeFile(const pName, pText: string; const pStatements: TArray<string>): TRgPlanFile;
begin
  Result.Name := pName;
  Result.Text := AsciiOnly(AdjustLineBreaks(pText, tlbsCRLF));
  Result.Statements := pStatements;
end;

function SqlFile(const pName, pTitle: string; const pStatements: TArray<string>): TRgPlanFile;
begin
  Result := MakeFile(pName, SqlFileText(['drag-lint repo regen-plan: ' + pTitle], pStatements), pStatements);
end;

function PkColumns(const pModel: TFbSchemaModel; const pTable: string): TArray<string>;
var
  vConstraint: TFbConstraint;
begin
  Result := nil;
  for vConstraint in pModel.Constraints do
    if (vConstraint.TableName = pTable) and (vConstraint.Kind = KIND_PK) then
      Exit(vConstraint.Columns);
end;

function ConstraintsOfKind(const pModel: TFbSchemaModel; const pKind: string): TArray<string>;
var
  vConstraint: TFbConstraint;
begin
  Result := nil;
  for vConstraint in pModel.Constraints do
    if vConstraint.Kind = pKind then
      Result := Result + [ConstraintStatement(vConstraint, pModel)];
end;

function TPlanner.Run: TRgPlan;
var
  vName: string;
  vChanges: TArray<TRgChange>;
begin
  ParseSelection;
  for vName in UnionSorted(if FIn.HasSource then TableNames(FIn.Source) else nil, TableNames(FIn.Repo)) do
    PlanTable(vName);
  if FIn.HasSource then
    PlanObjectChanges;
  CheckSelection;
  TakeObjects;
  vChanges := FChanges.ToArray;
  TArray.Sort<TRgChange>(vChanges, TComparer<TRgChange>.Construct(
    function(const pLeft, pRight: TRgChange): Integer
    begin
      Result := CompareStr(pLeft.Id, pRight.Id);
    end));
  Result := Default(TRgPlan);
  Result.Changes := vChanges;
  for var vChange in vChanges do
    if vChange.Blocked then
      Inc(Result.BlockedCount);
  Result.Target := FTarget;
  Result.Skipped := FSkipped.ToArray;
end;

function BuildLoads(const pInput: TRgPlanInput; const pPlan: TRgPlan): TArray<TRgLoad>;
var
  vTable, vSrcTable: TFbTable;
  vLoad: TRgLoad;
  vCol, vSrc: TFbColumn;
  vLoadCol: TRgLoadColumn;
  vCount: TRgTableCount;
  vAdded: Boolean;
  vSeed: string;
begin
  Result := nil;
  for vTable in pPlan.Target.Tables do
  begin
    if IsTemporary(vTable) then
      Continue;
    vLoad := Default(TRgLoad);
    vLoad.Table := vTable.Name;
    vLoad.ExpectedRows := UNKNOWN_ROWS;
    vAdded := not (pInput.HasSource and FindTable(pInput.Source, vTable.Name, vSrcTable));
    vLoad.From := RG_FROM_EMPTY;
    if not vAdded then
      vLoad.From := RG_FROM_SOURCE
    else
      for vSeed in pInput.SeedTables do
        if SameText(vSeed, vTable.Name) then
          vLoad.From := RG_FROM_SEED;
    vLoad.OrderBy := PkColumns(pPlan.Target, vTable.Name);
    for vCol in TableColumns(pPlan.Target, vTable.Name, False) do
    begin
      vLoad.IdentityAlways := vLoad.IdentityAlways or (vCol.Identity = fiAlways);
      if vLoad.From = RG_FROM_EMPTY then
        Continue;
      vLoadCol.Name := vCol.ColumnName;
      vLoadCol.Expression := QuoteName(vCol.ColumnName);
      if vLoad.From = RG_FROM_SOURCE then
      begin
        if not FindColumn(pInput.Source, vTable.Name, vCol.ColumnName, vSrc) or (vSrc.ComputedSource <> '') then
          vLoadCol.Expression := ''
        else if TypeKey(vSrc) <> TypeKey(vCol) then
          vLoadCol.Expression := 'CAST(' + QuoteName(vCol.ColumnName) + ' AS ' + ColumnTypeText(vCol) + ')';
      end;
      vLoad.Columns := vLoad.Columns + [vLoadCol];
    end;
    if vLoad.From = RG_FROM_SOURCE then
      for vCount in pInput.RowCounts do
        if vCount.Table = vTable.Name then
          vLoad.ExpectedRows := vCount.Rows;
    Result := Result + [vLoad];
  end;
end;

function LoadJson(const pLoads: TArray<TRgLoad>): string;
var
  vLoad: TRgLoad;
  vCol: TRgLoadColumn;
  vLines, vCols: TArray<string>;
begin
  vLines := nil;
  for vLoad in pLoads do
  begin
    vCols := nil;
    for vCol in vLoad.Columns do
      vCols := vCols + ['{"name": ' + JsonStr(vCol.Name) + ', "expr": ' + (if vCol.Expression = '' then 'null'
        else JsonStr(vCol.Expression)) + '}'];
    vLines := vLines + ['    {"table": ' + JsonStr(vLoad.Table) + ', "from": ' + JsonStr(vLoad.From) + ', "expected_rows": '
      + (if vLoad.ExpectedRows < 0 then 'null' else IntToStr(vLoad.ExpectedRows)) + ', "order_by": ' + JsonList(vLoad.OrderBy)
      + ', "identity_always": ' + JsonBool(vLoad.IdentityAlways) + ',' + CRLF + '     "columns": [' + string.Join(', ', vCols) + ']}'];
  end;
  Result := '{' + CRLF + '  "format": "drag-lint regen-load 1",' + CRLF + '  "tables": [' + CRLF
    + string.Join(',' + CRLF, vLines) + (if Length(vLines) > 0 then CRLF else '') + '  ]' + CRLF + '}' + CRLF;
end;

function RestartLines(const pModel: TFbSchemaModel): TArray<string>;
var
  vGenerator: TFbGenerator;
  vCol: TFbColumn;
begin
  Result := ['drag-lint repo regen-plan: 60-generators -- values are computed by regen-build after the load, so this',
    'file holds the formula only (spec section 3): RESTART WITH max(source current value, highest value already used)'];
  for vGenerator in pModel.GeneratorFacts do
    Result := Result + [Format('ALTER SEQUENCE %s RESTART WITH max(source current value of %s)', [QuoteName(vGenerator.Name),
      vGenerator.Name])];
  for vCol in pModel.Columns do
    if vCol.Identity <> fiNone then
      Result := Result + [Format('ALTER TABLE %s ALTER COLUMN %s RESTART WITH max(%s) (identity)', [QuoteName(vCol.TableName),
        QuoteName(vCol.ColumnName), QuoteName(vCol.ColumnName)])];
end;

function ProceduralFile(const pInput: TRgPlanInput; const pName, pTitle: string; const pStatements: TArray<string>): TRgPlanFile;
var
  vHeader: string;
begin
  vHeader := '-- drag-lint repo regen-plan: ' + pTitle + CRLF;
  if not pInput.HasProcedural then
    Exit(MakeFile(pName, vHeader + '-- no procedural extract: no --source was given' + CRLF, nil));
  Result := MakeFile(pName, vHeader + ScriptText(pStatements), pStatements);
end;

function CommentStatementsOf(const pInput: TRgPlanInput; const pModel: TFbSchemaModel): TArray<string>;
var
  vStatement: string;
begin
  Result := SchemaCommentStatements(pModel);
  if pInput.HasProcedural then
    for vStatement in CommentStatements(pInput.Procedural) do
      if not Contains(Result, vStatement) then
        Result := Result + [vStatement];
end;

function ComputedOf(const pModel: TFbSchemaModel): TArray<string>;
var
  vTable: TFbTable;
begin
  Result := nil;
  for vTable in pModel.Tables do
    Result := Result + ComputedStatements(vTable.Name, pModel);
end;

function DomainStatementsOf(const pModel: TFbSchemaModel): TArray<string>;
var
  vDomain: TFbDomain;
begin
  Result := nil;
  for vDomain in pModel.Domains do
    Result := Result + [DomainStatement(vDomain)];
end;

function TableStatementsOf(const pModel: TFbSchemaModel): TArray<string>;
var
  vTable: TFbTable;
begin
  Result := nil;
  for vTable in pModel.Tables do
    Result := Result + [CreateTableStatement(vTable, pModel)];
end;

function SequenceStatementsOf(const pModel: TFbSchemaModel): TArray<string>;
var
  vGenerator: TFbGenerator;
begin
  Result := nil;
  for vGenerator in pModel.GeneratorFacts do
    Result := Result + [SequenceStatement(vGenerator)];
end;

function IndexStatementsOf(const pModel: TFbSchemaModel): TArray<string>;
var
  vIndex: TFbIndex;
begin
  Result := nil;
  for vIndex in pModel.Indices do
    Result := Result + IndexStatements(vIndex);
end;

function ReportText(const pInput: TRgPlanInput; const pPlan: TRgPlan; const pDropped: TArray<string>): string;
var
  vLines: TArray<string>;
  vChange: TRgChange;
  vLoad: TRgLoad;
  vText: string;
begin
  vText := '(none: tables are created from the repository and loaded from seeds)';
  if pInput.HasSource then
    vText := pInput.SourceName;
  vLines := ['drag-lint repo regen-plan report', '', 'repository: ' + pInput.RepoName, 'source: ' + vText,
    Format('changes: %d, BLOCKED: %d', [Length(pPlan.Changes), pPlan.BlockedCount]), ''];
  for vChange in pPlan.Changes do
    if vChange.Blocked then
    begin
      vText := 'not selected: the source shape is kept';
      if vChange.Selected then
        vText := 'SELECTED: applied';
      vLines := vLines + [Format('BLOCKED %s -- %s; %s (%s)', [vChange.Id, vChange.Reason, vText, vChange.Detail])];
    end;
  for vChange in pPlan.Changes do
    if not vChange.Blocked then
    begin
      vText := 'skip';
      if vChange.Selected then
        vText := 'apply';
      vLines := vLines + [Format('%s %s (%s)', [vText, vChange.Id, vChange.Detail])];
    end;
  if Length(pDropped) > 0 then
  begin
    vLines := vLines + ['', 'dropped data, written by regen-build before the build (spec 5.3):'];
    for vText in pDropped do
      vLines := vLines + ['  dropped\' + vText + '.csv'];
  end;
  if Length(pPlan.Skipped) > 0 then
  begin
    vLines := vLines + ['', 'left out:'];
    for vText in pPlan.Skipped do
      vLines := vLines + ['  ' + vText];
  end;
  vLines := vLines + ['', 'load:'];
  for vLoad in pPlan.Loads do
  begin
    vText := '';
    if vLoad.ExpectedRows >= 0 then
      vText := Format(', %d rows', [vLoad.ExpectedRows]);
    vLines := vLines + [Format('  %s from %s%s', [vLoad.Table, vLoad.From, vText])];
  end;
  vLines := vLines + ['', 'users and other server-level objects are not created (spec 3, 80-grants); the hook statements',
    'and the dropped-data CSV files are written by regen-build (RG-PUMP).'];
  Result := string.Join(CRLF, vLines) + CRLF;
end;

function PlanJson(const pInput: TRgPlanInput; const pPlan: TRgPlan; const pHash: string): string;
var
  vLines, vSteps: TArray<string>;
  vChange: TRgChange;
  vFile: TRgPlanFile;
  vStep: Integer;
begin
  vLines := nil;
  for vChange in pPlan.Changes do
    vLines := vLines + [Format('    {"id": %s, "kind": %s, "blocked": %s, "selected": %s, "reason": %s, "detail": %s}',
      [JsonStr(vChange.Id), JsonStr(ChangeKindText(vChange.Kind)), JsonBool(vChange.Blocked), JsonBool(vChange.Selected),
      JsonStr(vChange.Reason), JsonStr(vChange.Detail)])];
  vSteps := nil;
  vStep := 0;
  for vFile in pPlan.Files do
    if vFile.Name.EndsWith('.sql') or (vFile.Name = RG_FILE_LOAD) then
    begin
      Inc(vStep);
      vSteps := vSteps + [Format('    {"step": %d, "file": %s, "statements": %d}', [vStep, JsonStr(vFile.Name),
        Length(vFile.Statements)])];
    end;
  Result := '{' + CRLF + '  "format": "drag-lint regen-plan 1",' + CRLF + '  ' + HASH_KEY + pHash + '",' + CRLF
    + '  "repository": ' + JsonStr(pInput.RepoName) + ',' + CRLF
    + '  "repository_facts_hash": ' + JsonStr(THashSHA2.GetHashString(SchemaFactsText(pInput.Repo))) + ',' + CRLF
    + '  "source": ' + (if pInput.HasSource then JsonStr(pInput.SourceName) else 'null') + ',' + CRLF
    + '  "source_facts_hash": ' + (if pInput.HasSource then JsonStr(THashSHA2.GetHashString(SchemaFactsText(pInput.Source)))
      else 'null') + ',' + CRLF
    + '  "selection": ' + JsonStr(if Trim(pInput.Select) = '' then SELECT_ALL else pInput.Select) + ',' + CRLF
    + '  "blocked": ' + IntToStr(pPlan.BlockedCount) + ',' + CRLF
    + '  "changes": [' + CRLF + string.Join(',' + CRLF, vLines) + (if Length(vLines) > 0 then CRLF else '') + '  ],' + CRLF
    + '  "steps": [' + CRLF + string.Join(',' + CRLF, vSteps) + CRLF + '  ]' + CRLF + '}' + CRLF;
end;

function PlanHashOf(const pFiles: TArray<TRgPlanFile>): string;
var
  vFile: TRgPlanFile;
  vSorted: TArray<TRgPlanFile>;
  vHash: THashSHA2;
begin
  vSorted := Copy(pFiles);
  TArray.Sort<TRgPlanFile>(vSorted, TComparer<TRgPlanFile>.Construct(
    function(const pLeft, pRight: TRgPlanFile): Integer
    begin
      Result := CompareStr(pLeft.Name, pRight.Name);
    end));
  vHash := THashSHA2.Create;
  for vFile in vSorted do
    if vFile.Name <> RG_FILE_PLAN then
      vHash.Update(TEncoding.ASCII.GetBytes(vFile.Name + #10 + vFile.Text + #10));
  Result := LowerCase(vHash.HashAsString);
end;

function BuildRegenPlan(const pInput: TRgPlanInput): TRgPlan;
var
  vPlanner: TPlanner;
  vDropped: TArray<string>;
  vFiles: TArray<TRgPlanFile>;
begin
  vPlanner := TPlanner.Create(pInput);
  try
    Result := vPlanner.Run;
    vDropped := vPlanner.FDropped.ToArray;
  finally
    vPlanner.Free;
  end;
  Result.Loads := BuildLoads(pInput, Result);
  vFiles := [
    MakeFile(F_DATABASE, SqlFileText(['drag-lint repo regen-plan: 00-database -- options as comments only, regen-build',
      'creates the database through the provider, never by script.', 'source: ' + (if pInput.HasSource then pInput.SourceName
      else '(none)'), 'SQL dialect 3, page size and default character set: those of the source, read at build time.'], nil), nil),
    SqlFile(F_DOMAINS, '10-domains', DomainStatementsOf(Result.Target)),
    SqlFile(F_TABLES, '20-tables (stored columns only: keys, checks and computed columns come later)', TableStatementsOf(Result.Target)),
    SqlFile(F_GENERATORS, '25-generators (values are set in step 60)', SequenceStatementsOf(Result.Target)),
    MakeFile(RG_FILE_LOAD, LoadJson(Result.Loads), nil),
    SqlFile(F_KEYS, '40-keys (primary keys, then unique)', ConstraintsOfKind(Result.Target, KIND_PK)
      + ConstraintsOfKind(Result.Target, KIND_UNIQUE)),
    SqlFile(F_COMPUTED, '45-computed', ComputedOf(Result.Target)),
    SqlFile(F_CHECKS, '50-checks', ConstraintsOfKind(Result.Target, KIND_CHECK)),
    SqlFile(F_FKS, '55-fks', ConstraintsOfKind(Result.Target, KIND_FK)),
    SqlFile(F_INDICES, '57-indices', IndexStatementsOf(Result.Target)),
    MakeFile(F_RESTART, SqlFileText(RestartLines(Result.Target), nil), nil),
    ProceduralFile(pInput, F_PROCEDURAL, '70-procedural (empty-body pass first)', ProceduralStatements(pInput.Procedural)),
    ProceduralFile(pInput, F_GRANTS, '80-grants (roles, grants; users are server-level)', GrantStatements(pInput.Procedural)),
    SqlFile(F_COMMENTS, '90-comments', CommentStatementsOf(pInput, Result.Target)),
    MakeFile(RG_FILE_REPORT, ReportText(pInput, Result, vDropped), nil),
    MakeFile(RG_FILE_FACTS, SchemaFactsText(Result.Target), nil)];
  TArray.Sort<TRgPlanFile>(vFiles, TComparer<TRgPlanFile>.Construct(
    function(const pLeft, pRight: TRgPlanFile): Integer
    begin
      Result := CompareStr(pLeft.Name, pRight.Name);
    end));
  Result.Files := vFiles;
  Result.Hash := PlanHashOf(vFiles);
  Result.Files := Result.Files + [MakeFile(RG_FILE_PLAN, PlanJson(pInput, Result, Result.Hash), nil)];
end;

function FindPlanFile(const pPlan: TRgPlan; const pName: string; out pFile: TRgPlanFile): Boolean;
var
  vFile: TRgPlanFile;
begin
  for vFile in pPlan.Files do
    if vFile.Name = pName then
    begin
      pFile := vFile;
      Exit(True);
    end;
  pFile := Default(TRgPlanFile);
  Result := False;
end;

procedure WriteRegenPlan(const pPlan: TRgPlan; const pDir: string);
var
  vFile: TRgPlanFile;
begin
  if TFile.Exists(TPath.Combine(pDir, RG_FILE_JOURNAL)) then
    raise ERgPlanError.CreateFmt('%s holds %s: a build has started from this plan; write the new plan elsewhere',
      [pDir, RG_FILE_JOURNAL]);
  TDirectory.CreateDirectory(pDir);
  for vFile in pPlan.Files do
    TFile.WriteAllBytes(TPath.Combine(pDir, vFile.Name), TEncoding.ASCII.GetBytes(vFile.Text));
end;

function CheckPlanDir(const pDir: string; out pHash: string): Boolean;
var
  vPlanText, vName, vPath: string;
  vStart, vEnd: Integer;
  vFiles: TArray<TRgPlanFile>;
begin
  pHash := '';
  vPath := TPath.Combine(pDir, RG_FILE_PLAN);
  if not TFile.Exists(vPath) then
    Exit(False);
  vPlanText := TEncoding.ASCII.GetString(TFile.ReadAllBytes(vPath));
  vStart := Pos(HASH_KEY, vPlanText);
  if vStart = 0 then
    Exit(False);
  Inc(vStart, Length(HASH_KEY));
  vEnd := PosEx('"', vPlanText, vStart);
  pHash := Copy(vPlanText, vStart, vEnd - vStart);
  vFiles := nil;
  for vName in HASHED_FILES do
  begin
    vPath := TPath.Combine(pDir, vName);
    if not TFile.Exists(vPath) then
      Exit(False);
    vFiles := vFiles + [MakeFile(vName, TEncoding.ASCII.GetString(TFile.ReadAllBytes(vPath)), nil)];
  end;
  Result := (pHash <> '') and (PlanHashOf(vFiles) = pHash);
end;

end.
