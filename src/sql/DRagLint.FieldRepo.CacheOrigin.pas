unit DRagLint.FieldRepo.CacheOrigin;

{ drag-lint 1.71 -- lane LOOKUPCACHE (owner ruling 2026-12-20): the origin of a lookup cache. A lookup field may take its
  values from a memory table that code fills before use, "to get faster lookup or calculation results". Such a table has a
  dataset home (`@Form.Dataset`, DRagLint.FieldRepo.DatasetHome); this unit holds the rows that say where its rows come from: the source
  dataset, tables and SQL, the unit and routine that fills it, and the fill pattern. One DL_DATASET_ORIGINS row (schema 12)
  per fill.
  DRagLint.FieldRepo.CacheOriginTrace finds the rows. }

interface

uses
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

implementation

uses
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
  SQL_DELETE = 'DELETE FROM "DL_DATASET_ORIGINS" WHERE "HOME_NAME" = :H';
  SQL_INSERT = 'INSERT INTO "DL_DATASET_ORIGINS" ("HOME_NAME", "POSITION", "PATTERN", "SOURCE_DATASET", "SOURCE_TABLES", ' +
    '"SOURCE_SQL", "FILL_UNIT", "FILL_ROUTINE", "NOTE") VALUES (:H, :P, :A, NULLIF(:D, ''''), NULLIF(:T, ''''), ' +
    'NULLIF(:S, ''''), NULLIF(:U, ''''), NULLIF(:R, ''''), NULLIF(:N, ''''))';

{ ---- rows ---- }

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

function LoadCacheOrigins(pRepo: TFDConnection; const pHome: string): TArray<TFrCacheOrigin>;
const // the fields of SQL_LOAD
  C_PATTERN = 0;
  C_SOURCE_DATASET = 1;
  C_SOURCE_TABLES = 2;
  C_SOURCE_SQL = 3;
  C_FILL_UNIT = 4;
  C_FILL_ROUTINE = 5;
  C_NOTE = 6;
var
  VQuery: TFDQuery;
  VOrigin: TFrCacheOrigin;
begin
  Result := nil;
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_ORIGINS then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(SQL_LOAD, [pHome]);
    while not VQuery.Eof do
    begin
      VOrigin.Pattern := VQuery.Fields[C_PATTERN].AsString;
      VOrigin.SourceDataset := VQuery.Fields[C_SOURCE_DATASET].AsString;
      VOrigin.SourceTables := VQuery.Fields[C_SOURCE_TABLES].AsString;
      VOrigin.SourceSql := VQuery.Fields[C_SOURCE_SQL].AsString;
      VOrigin.FillUnit := VQuery.Fields[C_FILL_UNIT].AsString;
      VOrigin.FillRoutine := VQuery.Fields[C_FILL_ROUTINE].AsString;
      VOrigin.Note := VQuery.Fields[C_NOTE].AsString;
      Result := Result + [VOrigin];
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
  pRepo.ExecSQL(SQL_DELETE, [pHome]);
  for VI := 0 to High(pOrigins) do
    pRepo.ExecSQL(SQL_INSERT, [pHome, VI + 1, pOrigins[VI].Pattern, pOrigins[VI].SourceDataset, pOrigins[VI].SourceTables,  // dl:ok query-in-loop@b494 -- REVIEWED 2026-12-20 LOOKUPCACHE: one insert per place that fills one cache, a handful, in the transaction of the caller
      pOrigins[VI].SourceSql, pOrigins[VI].FillUnit, pOrigins[VI].FillRoutine, pOrigins[VI].Note],
      [ftWideString, ftInteger, ftWideString, ftWideString, ftWideMemo, ftWideMemo, ftWideString, ftWideString, ftWideMemo]);
end;

end.
