unit DRagLint.FieldRepo.CacheOrigin;

{ drag-lint 1.71 -- lane LOOKUPCACHE (owner ruling 2026-12-20): the origin of a lookup cache. A lookup field may take its
  values from a memory table that code fills before use, "to get faster lookup or calculation results". Such a table has a
  dataset home (`@Form.Dataset`, DRagLint.FieldRepo.DatasetHome); this unit holds the rows that say where its rows come from: the source
  dataset, tables and SQL, the unit and routine that fills it, and the fill pattern. One DL_DATASET_ORIGINS row (schema 12)
  per fill.
  DRagLint.FieldRepo.CacheOriginTrace finds the rows.
  2.2 (lane LSPSORIG): repo read-origins records the fills of the memory tables a class owns as a field under the home
  `@Class.Field`; CacheOriginTable is the one table such a table is filled from, the link the schema rules read it through. }

interface

uses
  System.Generics.Collections,
  FireDAC.Comp.Client;

const
  /// <summary>DL_DATASET_ORIGINS.PATTERN values: rows copied from a dataset (CopyDataSet, LoadFromDataSet, CopyData,
  /// AppendData); `Data := X.Data`; the data of another dataset shared (AttachTable, CloneCursor, AttachedTo);
  /// LoadFromStream; LoadFromFile; Append / Insert in a loop; AppendRecord / InsertRecord outside a loop; the dataset's own
  /// TableName or SQL set in code; not known.</summary>
  FR_ORIGIN_COPY = 'copy-dataset';
  FR_ORIGIN_DATA = 'data-assign';
  FR_ORIGIN_SHARED = 'shared-data';
  FR_ORIGIN_STREAM = 'stream';
  FR_ORIGIN_FILE = 'file';
  FR_ORIGIN_LOOP = 'append-loop';
  FR_ORIGIN_ROWS = 'append-rows';
  FR_ORIGIN_CODE = 'code-source';
  FR_ORIGIN_UNKNOWN = 'unknown';
  /// <summary>Between two names of SOURCE_TABLES.</summary>
  FR_ORIGIN_TABLE_SEPARATOR = ';';

type
  /// <summary>One DL_DATASET_ORIGINS row without its key: one place that fills a cache.</summary>
  TFrCacheOrigin = record
    /// <summary>PATTERN: one of FR_ORIGIN_*.</summary>
    Pattern: string;
    /// <summary>SOURCE_DATASET: the dataset the rows come from, `Form.Component`, `TClass.Field` or the name of a local;
    /// '' = none or not known.</summary>
    SourceDataset: string;
    /// <summary>SOURCE_TABLES: the tables the rows come from, upper case, separated by a semicolon; '' = not known.</summary>
    SourceTables: string;
    /// <summary>SOURCE_SQL: the SELECT of the source dataset; '' = it reads a table or is not known.</summary>
    SourceSql: string;
    /// <summary>FILL_UNIT: the unit of the filling routine; '' = not known.</summary>
    FillUnit: string;
    /// <summary>FILL_ROUTINE: the filling routine, `TClass.Method`; '' = not known.</summary>
    FillRoutine: string;
    /// <summary>NOTE: what the other columns cannot say: the caller that passes the cache, or why something is not
    /// known.</summary>
    Note: string;
    /// <summary>Is the source of the rows recorded (a table or an SQL text)?</summary>
    /// <returns>False for the pattern unknown, and for a fill whose rows come from a place the code does not name.</returns>
    function SourceKnown: Boolean;
    /// <summary>The row as one line for a change set.</summary>
    /// <returns>`PATTERN=...; SOURCE_TABLES=...; ...`, empty cells left out.</returns>
    function Text: string;
  end;

/// <summary>The stored origins of a dataset home.</summary>
/// <param name="pRepo">An open repository; a schema below 12 holds none.</param>
/// <param name="pHome">HOME_NAME, exact.</param>
/// <returns>The rows in POSITION order; nil = none.</returns>
function LoadCacheOrigins(pRepo: TFDConnection; const pHome: string): TArray<TFrCacheOrigin>;

/// <summary>Replaces the stored origins of a dataset home.</summary>
/// <param name="pRepo">An open repository of schema 12 or later; the caller owns the transaction.</param>
/// <param name="pHome">HOME_NAME.</param>
/// <param name="pOrigins">The rows; POSITION is their 1-based place.</param>
procedure SaveCacheOrigins(pRepo: TFDConnection; const pHome: string; const pOrigins: TArray<TFrCacheOrigin>);

/// <summary>Several origins as one text, to compare and to show.</summary>
/// <param name="pOrigins">The rows.</param>
/// <returns>One TFrCacheOrigin.Text per row, joined with ` | `.</returns>
function CacheOriginsText(const pOrigins: TArray<TFrCacheOrigin>): string;

/// <summary>The tables a cache is filled from, over all its origins.</summary>
/// <param name="pOrigins">The rows.</param>
/// <returns>The names, each once, in row order; nil = not known.</returns>
function CacheSourceTables(const pOrigins: TArray<TFrCacheOrigin>): TArray<string>;

/// <summary>Is every row of the pattern unknown?</summary>
/// <param name="pOrigins">The rows.</param>
/// <returns>True for an empty list too.</returns>
function CacheOriginsUnknown(const pOrigins: TArray<TFrCacheOrigin>): Boolean;

/// <summary>The one table a dataset is filled from: the link the schema rules read a memory table through (2.2).</summary>
/// <param name="pOrigins">The rows of one home.</param>
/// <returns>The table, upper case, when there is at least one row and every row names that same one table and no SQL
/// text; '' otherwise (no row, a row of the pattern unknown, a fill from a SELECT, two tables). Never a guess.</returns>
function CacheOriginTable(const pOrigins: TArray<TFrCacheOrigin>): string;

/// <summary>HOME_NAME of a memory table a class owns as a field (2.2, repo read-origins): `@Class.Field`, the shape of a DFM home.</summary>
/// <param name="pClass">The class that declares the field.</param>
/// <param name="pField">The field name.</param>
/// <returns>`@` + class + `.` + field, as written.</returns>
function MemberHomeName(const pClass, pField: string): string;

/// <summary>Why a repository cannot hold origin rows (2.2, repo read-origins).</summary>
/// <param name="pRepo">An open repository.</param>
/// <param name="pPath">Its file, for the fix in the text.</param>
/// <returns>'' at schema 12 or later; else the schema it has, the one it needs and the migrate command.</returns>
function OriginsSchemaNote(pRepo: TFDConnection; const pPath: string): string;

/// <summary>CacheOriginTable of every home with origin rows.</summary>
/// <param name="pRepo">An open repository; a schema below 12 holds none.</param>
/// <returns>HOME_NAME (upper case) to table, only the homes with a table; the caller owns it.</returns>
function LoadOriginTables(pRepo: TFDConnection): TDictionary<string, string>;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  Data.DB,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DRagLint.FieldRepo.Schema;  // dl:ok uses-global-census@7cd7 -- REVIEWED 2026-12-20 LOOKUPCACHE: the column names of DL_DATASET_ORIGINS belong to the schema unit

const
  ORIGIN_SEPARATOR = ' | ';
  SQL_LOAD = 'SELECT "PATTERN", "SOURCE_DATASET", "SOURCE_TABLES", "SOURCE_SQL", "FILL_UNIT", "FILL_ROUTINE", "NOTE" ' +
    'FROM "DL_DATASET_ORIGINS" WHERE "HOME_NAME" = :H ORDER BY "POSITION"';
  SQL_LOAD_ALL = 'SELECT "HOME_NAME", "PATTERN", "SOURCE_DATASET", "SOURCE_TABLES", "SOURCE_SQL", "FILL_UNIT", "FILL_ROUTINE", ' +
    '"NOTE" FROM "DL_DATASET_ORIGINS" ORDER BY "HOME_NAME", "POSITION"';
  SQL_DELETE = 'DELETE FROM "DL_DATASET_ORIGINS" WHERE "HOME_NAME" = :H';
  SQL_INSERT = 'INSERT INTO "DL_DATASET_ORIGINS" ("HOME_NAME", "POSITION", "PATTERN", "SOURCE_DATASET", "SOURCE_TABLES", ' +
    '"SOURCE_SQL", "FILL_UNIT", "FILL_ROUTINE", "NOTE") VALUES (:H, :P, :A, NULLIF(:D, ''''), NULLIF(:T, ''''), ' +
    'NULLIF(:S, ''''), NULLIF(:U, ''''), NULLIF(:R, ''''), NULLIF(:N, ''''))';

{ ---- rows ---- }

{ One row of SQL_LOAD (pFirst 0) or SQL_LOAD_ALL (pFirst 1): the seven columns from PATTERN to NOTE. }
function OriginOfRow(pQuery: TFDQuery; pFirst: Integer): TFrCacheOrigin;
const // offsets from PATTERN
  C_PATTERN = 0;
  C_SOURCE_DATASET = 1;
  C_SOURCE_TABLES = 2;
  C_SOURCE_SQL = 3;
  C_FILL_UNIT = 4;
  C_FILL_ROUTINE = 5;
  C_NOTE = 6;
begin
  Result.Pattern := pQuery.Fields[pFirst + C_PATTERN].AsString;
  Result.SourceDataset := pQuery.Fields[pFirst + C_SOURCE_DATASET].AsString;
  Result.SourceTables := pQuery.Fields[pFirst + C_SOURCE_TABLES].AsString;
  Result.SourceSql := pQuery.Fields[pFirst + C_SOURCE_SQL].AsString;
  Result.FillUnit := pQuery.Fields[pFirst + C_FILL_UNIT].AsString;
  Result.FillRoutine := pQuery.Fields[pFirst + C_FILL_ROUTINE].AsString;
  Result.Note := pQuery.Fields[pFirst + C_NOTE].AsString;
end;
function TFrCacheOrigin.SourceKnown: Boolean;
begin
  Result := (SourceTables <> '') or (SourceSql <> '');
end;

function TFrCacheOrigin.Text: string;
var
  VCells: TArray<string>;

  procedure Cell(const pName, pValue: string);
  begin
    if pValue <> '' then
      VCells := VCells + [pName + '=' + pValue];
  end;

begin
  VCells := nil;
  Cell(REPO_COL_PATTERN, Pattern);
  Cell(REPO_COL_SOURCE_DATASET, SourceDataset);
  Cell(REPO_COL_SOURCE_TABLES, SourceTables);
  Cell(REPO_COL_SOURCE_SQL, SourceSql);
  Cell(REPO_COL_FILL_UNIT, FillUnit);
  Cell(REPO_COL_FILL_ROUTINE, FillRoutine);
  Cell(REPO_COL_NOTE, Note);
  Result := string.Join('; ', VCells);
end;

function CacheOriginsText(const pOrigins: TArray<TFrCacheOrigin>): string;
var
  VOrigin: TFrCacheOrigin;
  VTexts: TArray<string>;
begin
  VTexts := nil;
  for VOrigin in pOrigins do
    VTexts := VTexts + [VOrigin.Text];
  Result := string.Join(ORIGIN_SEPARATOR, VTexts);
end;

function CacheOriginsUnknown(const pOrigins: TArray<TFrCacheOrigin>): Boolean;
var
  VOrigin: TFrCacheOrigin;
begin
  for VOrigin in pOrigins do
    if VOrigin.Pattern <> FR_ORIGIN_UNKNOWN then
      Exit(False);
  Result := True;
end;

function CacheSourceTables(const pOrigins: TArray<TFrCacheOrigin>): TArray<string>;
var
  VOrigin: TFrCacheOrigin;
  VTable: string;
begin
  Result := nil;
  for VOrigin in pOrigins do
    for VTable in VOrigin.SourceTables.Split([FR_ORIGIN_TABLE_SEPARATOR], TStringSplitOptions.ExcludeEmpty) do
      if not MatchText(VTable, Result) then
        Result := Result + [VTable];
end;

function CacheOriginTable(const pOrigins: TArray<TFrCacheOrigin>): string;
var
  VOrigin: TFrCacheOrigin;
  VOneTable, VOther: Boolean;
begin
  Result := '';
  for VOrigin in pOrigins do
  begin
    VOneTable := (VOrigin.SourceTables <> '') and not VOrigin.SourceTables.Contains(FR_ORIGIN_TABLE_SEPARATOR);
    VOther := (Result <> '') and not SameText(Result, VOrigin.SourceTables);
    if (VOrigin.Pattern = FR_ORIGIN_UNKNOWN) or (VOrigin.SourceSql <> '') or (not VOneTable) or VOther then
      Exit('');
    Result := UpperCase(VOrigin.SourceTables);
  end;
end;

function MemberHomeName(const pClass, pField: string): string;
begin
  Result := '@' + pClass + '.' + pField;
end;

function OriginsSchemaNote(pRepo: TFDConnection; const pPath: string): string;
begin
  Result := '';
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_ORIGINS then
    Result := Format('the repository is schema %d; DL_DATASET_ORIGINS needs %d -- run repo migrate --apply --repo "%s"',
      [RepoSchemaVersion(pRepo), REPO_SCHEMA_VERSION_ORIGINS, pPath]);
end;

function LoadOriginTables(pRepo: TFDConnection): TDictionary<string, string>;
const // the fields of SQL_LOAD_ALL
  C_HOME = 0;
var
  VQuery: TFDQuery;
  VHome: string;
  VRows: TArray<TFrCacheOrigin>;

  procedure Take;
  begin
    if (VHome <> '') and (CacheOriginTable(VRows) <> '') then
      Result.AddOrSetValue(UpperCase(VHome), CacheOriginTable(VRows));
  end;

begin
  Result := TDictionary<string, string>.Create;
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_ORIGINS then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(SQL_LOAD_ALL);
    VHome := '';
    VRows := nil;
    while not VQuery.Eof do
    begin
      if not SameText(VHome, VQuery.Fields[C_HOME].AsString) then
      begin
        Take;
        VHome := VQuery.Fields[C_HOME].AsString;
        VRows := nil;
      end;
      VRows := VRows + [OriginOfRow(VQuery, 1)];
      VQuery.Next;
    end;
    Take;
  finally
    VQuery.Free;
  end;
end;

function LoadCacheOrigins(pRepo: TFDConnection; const pHome: string): TArray<TFrCacheOrigin>;
var
  VQuery: TFDQuery;
begin
  Result := nil;
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_ORIGINS then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, SQL_LOAD, [pHome]);
    while not VQuery.Eof do
    begin
      Result := Result + [OriginOfRow(VQuery, 0)];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

procedure SaveCacheOrigins(pRepo: TFDConnection; const pHome: string; const pOrigins: TArray<TFrCacheOrigin>);
var
  VI: Integer;
begin
  ExecWide(pRepo, SQL_DELETE, [pHome]);
  for VI := 0 to High(pOrigins) do
    pRepo.ExecSQL(SQL_INSERT, [pHome, VI + 1, pOrigins[VI].Pattern, pOrigins[VI].SourceDataset, pOrigins[VI].SourceTables,  // dl:ok query-in-loop@b494 -- REVIEWED 2026-12-20 LOOKUPCACHE: one insert per place that fills one cache, a handful, in the transaction of the caller
      pOrigins[VI].SourceSql, pOrigins[VI].FillUnit, pOrigins[VI].FillRoutine, pOrigins[VI].Note],
      [ftWideString, ftInteger, ftWideString, ftWideString, ftWideMemo, ftWideMemo, ftWideString, ftWideString, ftWideMemo]);
end;

end.
