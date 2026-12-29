unit DRagLint.FieldRepo.SchemaFacts;

{ drag-lint 1.53 -- lane FR-SCHEMA: read API over the schema facts a field repository holds
  (design 2026-11-22-field-repository-v2-design.md section 5). Used by schema-aware lint and the
  generators. Read-only: nothing here writes; the facts are written by the DB-to-repository
  change set (DRagLint.FieldRepo.SchemaSeed). API FROZEN in the first FR-SCHEMA commit. }

interface

uses
  FireDAC.Comp.Client;

type
  /// <summary>Where and when the schema facts of a repository were read.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.SchemaFacts.pas) ?, declaration (DRagLint.FieldRepo.SchemaFactsEx.pas) ?, DRagLint.FieldRepo.SchemaFacts.SchemaInfo (DRagLint.FieldRepo.SchemaFacts.pas), DRagLint.FieldRepo.SchemaFactsEx.TSchemaFacts.Info (DRagLint.FieldRepo.SchemaFactsEx.pas) ?, DRagLint.Lint.SchemaRules.SchemaFactsBanner (DRagLint.Lint.SchemaRules.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.SchemaFacts, DRagLint.FieldRepo.SchemaFactsEx, DRagLint.Lint.SchemaRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSchemaInfo = record
    /// <summary>UTC ISO-8601 time of the last applied schema read; '' when none.</summary>
    ReadAtUtc: string;
    /// <summary>'live' (Firebird RDB$ tables) or 'ddl' (offline DDL file); '' when none.</summary>
    Source: string;
    /// <summary>The Database value of the source connection (never a password); '' when none.</summary>
    Database: string;
  end;

/// <summary>True when schema facts were ever applied to the repository.</summary>
/// <param name="pRepo">An open repository connection (any schema version).</param>
/// <returns>False on a schema-1 repository and on a v2 repository that never had a schema read applied.</returns>
/// <remarks>
/// Read-only; the test is DL_META schema_read_at_utc, so a repository whose schema read legitimately
/// found zero tables still reports True.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoHandlers.PlanLengths (DRagLint.CLI.RepoHandlers.pas), DRagLint.CLI.RepoPaths.RunRepoPathsVerb (DRagLint.CLI.RepoPaths.pas), DRagLint.FieldRepo.AlterFacts.ReadRepoTable (DRagLint.FieldRepo.AlterFacts.pas), DRagLint.FieldRepo.ColumnChanges.TChangeLines.RepoTable (DRagLint.FieldRepo.ColumnChanges.pas), DRagLint.FieldRepo.SchemaFactsEx.LoadSchemaFacts (DRagLint.FieldRepo.SchemaFactsEx.pas) (+2 more)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.GetRepoMeta, DRagLint.FieldRepo.SchemaFacts.IsV2</para>
/// <para>Returns: IsV2(pRepo) and (GetRepoMeta(pRepo, META_READ_AT) &lt;&gt; '')</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.GetRepoMeta"/>
/// <seealso cref="DRagLint.FieldRepo.SchemaFacts.IsV2"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HasSchema(pRepo: TFDConnection): Boolean;

/// <summary>The provenance of the schema facts.</summary>
/// <param name="pRepo">An open repository connection.</param>
/// <returns>A record with empty strings when no schema was applied.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.AlterFacts.ReadRepoTable (DRagLint.FieldRepo.AlterFacts.pas), DRagLint.FieldRepo.SchemaFactsEx.TSchemaFacts.Create (DRagLint.FieldRepo.SchemaFactsEx.pas), DRagLint.Lint.SchemaRules.SchemaFactsBanner (DRagLint.Lint.SchemaRules.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Schema.GetRepoMeta, DRagLint.FieldRepo.SchemaFacts.IsV2</para>
/// <para>Returns: Default(TSchemaInfo)</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.GetRepoMeta"/>
/// <seealso cref="DRagLint.FieldRepo.SchemaFacts.IsV2"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SchemaInfo(pRepo: TFDConnection): TSchemaInfo;

/// <summary>Declared character length of a column.</summary>
/// <param name="pRepo">An open repository connection.</param>
/// <param name="pTable">Table name (case-insensitive).</param>
/// <param name="pColumn">Column name (case-insensitive).</param>
/// <returns>The field's own CHAR_LENGTH, else its domain's CHAR_LENGTH, else -1 (unknown, or not a
/// character column, or no schema facts).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanWidthAndSize (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.SizeOfRow (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.Handlers.PlanMaxLen (DRagLint.FieldRepo.Handlers.pas), DRagLint.Lint.SchemaRules.TSchemaScan.CharLength (DRagLint.Lint.SchemaRules.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.SchemaFacts.IsV2, DRagLint.Sql.WideBind.OpenWide</para>
/// <para>Returns: CHAR_LENGTH_UNKNOWN; VQuery.Fields[0].AsInteger; VQuery.Fields[1].AsInteger</para>
/// <seealso cref="DRagLint.FieldRepo.SchemaFacts.IsV2"/>
/// <seealso cref="DRagLint.Sql.WideBind.OpenWide"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ColumnCharLength(pRepo: TFDConnection; const pTable, pColumn: string): Integer;

/// <summary>Primary key columns of a table, in key order.</summary>
/// <param name="pRepo">An open repository connection.</param>
/// <param name="pTable">Table name (case-insensitive).</param>
/// <returns>The column names; an empty array when the table has no primary key or no schema facts.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadLookup (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmWritePlan.LookupKeyColumn (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.SchemaFacts.IsV2, DRagLint.Sql.WideBind.OpenWide</para>
/// <seealso cref="DRagLint.FieldRepo.SchemaFacts.IsV2"/>
/// <seealso cref="DRagLint.Sql.WideBind.OpenWide"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PrimaryKey(pRepo: TFDConnection; const pTable: string): TArray<string>;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.Schema;

const
  META_READ_AT = 'schema_read_at_utc';
  META_SOURCE = 'schema_source';
  META_DATABASE = 'schema_database';
  CHAR_LENGTH_UNKNOWN = -1;
  SQL_FIELD_LEN =
    'SELECT F."CHAR_LENGTH", D."CHAR_LENGTH" FROM "DL_FIELDS_INFO" F ' +
    'LEFT JOIN "DL_DOMAINS" D ON D."DOMAIN_NAME" = F."DOMAIN_NAME" ' +
    'WHERE UPPER(F."TABLE_NAME") = UPPER(:T) AND UPPER(F."FIELD_NAME") = UPPER(:F)';
  SQL_PK =
    'SELECT CC."COLUMN_NAME" FROM "DL_CONSTRAINTS" C ' +
    'JOIN "DL_CONSTRAINT_COLUMNS" CC ON CC."CONSTRAINT_NAME" = C."CONSTRAINT_NAME" ' +
    'WHERE UPPER(C."TABLE_NAME") = UPPER(:T) AND C."KIND" = ''PK'' ORDER BY CC."POSITION"';

function IsV2(pRepo: TFDConnection): Boolean;
begin
  Result := RepoSchemaVersion(pRepo) >= 2;
end;

function HasSchema(pRepo: TFDConnection): Boolean;
begin
  Result := IsV2(pRepo) and (GetRepoMeta(pRepo, META_READ_AT) <> '');
end;

function SchemaInfo(pRepo: TFDConnection): TSchemaInfo;
begin
  Result := Default(TSchemaInfo);
  if not IsV2(pRepo) then
    Exit;
  Result.ReadAtUtc := GetRepoMeta(pRepo, META_READ_AT);
  Result.Source := GetRepoMeta(pRepo, META_SOURCE);
  Result.Database := GetRepoMeta(pRepo, META_DATABASE);
end;

function ColumnCharLength(pRepo: TFDConnection; const pTable, pColumn: string): Integer;
var
  VQuery: TFDQuery;
begin
  Result := CHAR_LENGTH_UNKNOWN;
  if not IsV2(pRepo) then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, SQL_FIELD_LEN, [pTable, pColumn]);
    if VQuery.Eof then
      Exit;
    if not VQuery.Fields[0].IsNull then
      Result := VQuery.Fields[0].AsInteger
    else if not VQuery.Fields[1].IsNull then
      Result := VQuery.Fields[1].AsInteger;
  finally
    VQuery.Free;
  end;
end;

function PrimaryKey(pRepo: TFDConnection; const pTable: string): TArray<string>;
var
  VQuery: TFDQuery;
begin
  Result := nil;
  if not IsV2(pRepo) then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, SQL_PK, [pTable]);
    while not VQuery.Eof do
    begin
      Result := Result + [VQuery.Fields[0].AsString];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

end.
