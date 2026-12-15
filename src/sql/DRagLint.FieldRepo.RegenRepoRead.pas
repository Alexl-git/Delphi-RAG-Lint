unit DRagLint.FieldRepo.RegenRepoRead;

{ drag-lint 1.64 -- lane RG-A (SPEC-db-regeneration section 2 input 1): reads the schema facts a field repository
  holds (schema 8, contract C3) back into the TFbSchemaModel of DRagLint.FieldRepo.FbSchemaRead -- the inverse of
  what DRagLint.FieldRepo.SchemaSeed writes -- so the regeneration planner compares the repository and a source
  database in one shape. Read only. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.FbSchemaRead;

type
  /// <summary>Raised when the repository cannot give the schema-8 facts the regeneration needs.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoRegen.RunRepoRegenPlan (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.FieldRepo.RegenRepoRead.Int32Of (DRagLint.FieldRepo.RegenRepoRead.pas), DRagLint.FieldRepo.RegenRepoRead.ReadRepoSchemaModel (DRagLint.FieldRepo.RegenRepoRead.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenRepoRead</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERgRepoReadError = class(Exception);

/// <summary>Reads the stored schema of a repository: domains, table columns, constraints, sequences, tables and
/// indices.</summary>
/// <param name="pRepo">An open repository connection (schema 8); only SELECTs are run.</param>
/// <returns>The model with Source 'repo', Database = the repository's schema_database meta value, every list sorted
/// as SortSchemaModel sorts it, FactsVersion 8.</returns>
/// <exception cref="ERgRepoReadError">The repository is older than schema 8, or DL_META schema_facts_version is not 8
/// (the facts were never captured: run repo refresh-schema first).</exception>
/// <remarks>
/// Columns are the DL_FIELDS_INFO rows of a real table column: FIELD_TYPE set, not calculated, not lookup,
/// FIELD_KIND 1 or NULL. DefaultSource is the column's own default, else its domain's. Identity generators are facts
/// of their column, not sequences. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoRegenPlan (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.FbSchemaRead.SortSchemaModel, DRagLint.FieldRepo.RegenRepoRead.ReadColumns, DRagLint.FieldRepo.RegenRepoRead.ReadConstraints, DRagLint.FieldRepo.RegenRepoRead.ReadDomains, DRagLint.FieldRepo.RegenRepoRead.ReadGenerators, DRagLint.FieldRepo.RegenRepoRead.ReadIndices, DRagLint.FieldRepo.RegenRepoRead.ReadTables, DRagLint.FieldRepo.Schema.GetRepoMeta, DRagLint.FieldRepo.Schema.RepoSchemaVersion, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, System.SysUtils.IntToStr/1</para>
/// <para>Returns: Default(TFbSchemaModel)</para>
/// <seealso cref="DRagLint.FieldRepo.FbSchemaRead.SortSchemaModel"/>
/// <seealso cref="DRagLint.FieldRepo.RegenRepoRead.ReadColumns"/>
/// <seealso cref="DRagLint.FieldRepo.RegenRepoRead.ReadConstraints"/>
/// <seealso cref="DRagLint.FieldRepo.RegenRepoRead.ReadDomains"/>
/// <seealso cref="DRagLint.FieldRepo.RegenRepoRead.ReadGenerators"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadRepoSchemaModel(pRepo: TFDConnection): TFbSchemaModel;

implementation

uses
  System.Generics.Collections,
  Data.DB,
  DRagLint.FieldRepo.Schema;

const
  META_DATABASE = 'schema_database';
  SOURCE_REPO = 'repo';
  IDENTITY_ALWAYS = 0;
  KIND_FK = 'FK';
  SQL_DOMAINS = 'SELECT * FROM "DL_DOMAINS" ORDER BY "DOMAIN_NAME"';
  SQL_COLUMNS = 'SELECT * FROM "DL_FIELDS_INFO" WHERE "FIELD_TYPE" IS NOT NULL AND COALESCE("ISCALCULATED", 0) = 0 ' +
    'AND COALESCE("ISLOOKUP", 0) = 0 AND COALESCE("FIELD_KIND", 1) = 1 ORDER BY "TABLE_NAME", "FIELD_NAME"';
  SQL_CONSTRAINTS = 'SELECT * FROM "DL_CONSTRAINTS" ORDER BY "CONSTRAINT_NAME"';
  SQL_CONSTRAINT_COLUMNS = 'SELECT * FROM "DL_CONSTRAINT_COLUMNS" ORDER BY "CONSTRAINT_NAME", "POSITION"';
  SQL_GENERATORS = 'SELECT * FROM "DL_GENERATORS" ORDER BY "GENERATOR_NAME"';
  SQL_TABLES = 'SELECT * FROM "DL_TABLES_INFO" ORDER BY "TABLE_NAME"';
  SQL_INDICES = 'SELECT * FROM "DL_INDICES" ORDER BY "INDEX_NAME"';
  SQL_SEGMENTS = 'SELECT * FROM "DL_INDEX_SEGMENTS" ORDER BY "INDEX_NAME", "POSITION"';

function Txt(pData: TDataSet; const pName: string): string;
var
  VField: TField;
begin
  VField := pData.FindField(pName);
  Result := '';
  if (VField <> nil) and not VField.IsNull then
    Result := Trim(VField.AsString);
end;

function Num(pData: TDataSet; const pName: string): Int64;
var
  VField: TField;
begin
  VField := pData.FindField(pName);
  Result := 0;
  if (VField = nil) or VField.IsNull then
    Exit;
  Result := if VField.DataType = ftBoolean then Ord(VField.AsBoolean) else VField.AsLargeInt;
end;

{ an Integer fact of the model; a stored value outside Integer is a damaged repository }
function Int32Of(pData: TDataSet; const pName: string): Integer;
var
  VValue: Int64;
begin
  VValue := Num(pData, pName);
  if (VValue < Low(Integer)) or (VValue > High(Integer)) then
    raise ERgRepoReadError.CreateFmt('%s = %d is outside the Integer range', [pName, VValue]);
  Result := Integer(VValue);
end;

function IsNullField(pData: TDataSet; const pName: string): Boolean;
var
  VField: TField;
begin
  VField := pData.FindField(pName);
  Result := (VField = nil) or VField.IsNull;
end;

function OpenQuery(pRepo: TFDConnection; const pSql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  try
    Result.Connection := pRepo;
    Result.SQL.Text := pSql;
    Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-02 RG-A: the open query IS the result; every caller frees it in its own try-finally (Free closes the cursor)
  except
    Result.Free;
    raise;
  end;
end;

procedure ReadDomains(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  VQuery: TFDQuery;
  VDomain: TFbDomain;
begin
  VQuery := OpenQuery(pRepo, SQL_DOMAINS);
  try
    while not VQuery.Eof do
    begin
      VDomain := Default(TFbDomain);
      VDomain.Name := Txt(VQuery, 'DOMAIN_NAME');
      VDomain.FieldType := Int32Of(VQuery, 'FIELD_TYPE');
      VDomain.SubType := Int32Of(VQuery, 'FIELD_SUBTYPE');
      VDomain.FieldLength := Int32Of(VQuery, 'FIELD_LENGTH');
      VDomain.CharLength := Int32Of(VQuery, 'CHAR_LENGTH');
      VDomain.Scale := Int32Of(VQuery, 'FIELD_SCALE');
      VDomain.Precision := Int32Of(VQuery, 'FIELD_PRECISION');
      VDomain.NullFlag := Int32Of(VQuery, 'NULL_FLAG');
      VDomain.DefaultSource := Txt(VQuery, 'DEFAULT_SOURCE');
      VDomain.CheckSource := Txt(VQuery, 'CHECK_SOURCE');
      VDomain.Charset := Txt(VQuery, 'CHARSET');
      VDomain.Collation := Txt(VQuery, REPO_COL_COLLATION);
      VDomain.Description := Txt(VQuery, REPO_COL_DB_DESCRIPTION);
      pModel.Domains := pModel.Domains + [VDomain];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function DomainDefault(const pModel: TFbSchemaModel; const pDomain: string): string;
var
  VDomain: TFbDomain;
begin
  Result := '';
  for VDomain in pModel.Domains do
    if VDomain.Name = pDomain then
      Exit(VDomain.DefaultSource);
end;

procedure ReadColumns(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  VQuery: TFDQuery;
  VColumn: TFbColumn;
begin
  VQuery := OpenQuery(pRepo, SQL_COLUMNS);
  try
    while not VQuery.Eof do
    begin
      VColumn := Default(TFbColumn);
      VColumn.TableName := Txt(VQuery, 'TABLE_NAME');
      VColumn.ColumnName := Txt(VQuery, 'FIELD_NAME');
      VColumn.DomainName := Txt(VQuery, 'DOMAIN_NAME');
      VColumn.FieldType := Int32Of(VQuery, 'FIELD_TYPE');
      VColumn.SubType := Int32Of(VQuery, 'FIELD_SUBTYPE');
      VColumn.FieldLength := Int32Of(VQuery, 'FIELD_LENGTH');
      VColumn.CharLength := Int32Of(VQuery, 'CHAR_LENGTH');
      VColumn.Scale := Int32Of(VQuery, 'FIELD_SCALE');
      VColumn.NullFlag := Int32Of(VQuery, 'NULL_FLAG');
      VColumn.Position := Int32Of(VQuery, REPO_COL_FIELD_POSITION);
      VColumn.OwnDefaultSource := Txt(VQuery, REPO_COL_DEFAULT_SOURCE);
      VColumn.DefaultSource := if VColumn.OwnDefaultSource <> '' then VColumn.OwnDefaultSource
        else DomainDefault(pModel, VColumn.DomainName);
      VColumn.ComputedSource := Txt(VQuery, REPO_COL_COMPUTED_SOURCE);
      if not IsNullField(VQuery, REPO_COL_IDENTITY_TYPE) then
      begin
        VColumn.Identity := if Num(VQuery, REPO_COL_IDENTITY_TYPE) = IDENTITY_ALWAYS then fiAlways else fiByDefault;
        VColumn.IdentityStart := Num(VQuery, REPO_COL_IDENTITY_START);
        VColumn.IdentityIncrement := Num(VQuery, REPO_COL_IDENTITY_INCREMENT);
      end;
      VColumn.Precision := Int32Of(VQuery, REPO_COL_FIELD_PRECISION);
      VColumn.Charset := Txt(VQuery, REPO_COL_CHARSET);
      VColumn.Collation := Txt(VQuery, REPO_COL_COLLATION);
      VColumn.Description := Txt(VQuery, REPO_COL_DB_DESCRIPTION);
      pModel.Columns := pModel.Columns + [VColumn];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function KeyColumns(pRepo: TFDConnection): TDictionary<string, TArray<string>>;
var
  VQuery: TFDQuery;
  VName: string;
  VList: TArray<string>;
begin
  Result := TDictionary<string, TArray<string>>.Create;
  VQuery := OpenQuery(pRepo, SQL_CONSTRAINT_COLUMNS);
  try
    while not VQuery.Eof do
    begin
      VName := Txt(VQuery, 'CONSTRAINT_NAME');
      if not Result.TryGetValue(VName, VList) then
        VList := nil;
      Result.AddOrSetValue(VName, VList + [Txt(VQuery, 'COLUMN_NAME')]);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

procedure ReadConstraints(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  VQuery: TFDQuery;
  VConstraint: TFbConstraint;
  VColumns: TDictionary<string, TArray<string>>;
begin
  VColumns := KeyColumns(pRepo);
  try
    VQuery := OpenQuery(pRepo, SQL_CONSTRAINTS);
    try
      while not VQuery.Eof do
      begin
        VConstraint := Default(TFbConstraint);
        VConstraint.Name := Txt(VQuery, 'CONSTRAINT_NAME');
        VConstraint.TableName := Txt(VQuery, 'TABLE_NAME');
        VConstraint.Kind := Txt(VQuery, 'KIND');
        VConstraint.RefTable := Txt(VQuery, 'REF_TABLE');
        VConstraint.RefConstraint := Txt(VQuery, 'REF_CONSTRAINT');
        VConstraint.UpdateRule := Txt(VQuery, 'UPDATE_RULE');
        VConstraint.DeleteRule := Txt(VQuery, 'DELETE_RULE');
        if not VColumns.TryGetValue(VConstraint.Name, VConstraint.Columns) then
          VConstraint.Columns := nil;
        VConstraint.CheckSource := Txt(VQuery, REPO_COL_CHECK_SOURCE);
        VConstraint.IndexName := Txt(VQuery, REPO_COL_INDEX_NAME);
        VConstraint.IndexDescending := Num(VQuery, REPO_COL_INDEX_DESCENDING) <> 0;
        if VConstraint.Kind <> KIND_FK then
        begin
          VConstraint.RefTable := '';
          VConstraint.RefConstraint := '';
        end;
        pModel.Constraints := pModel.Constraints + [VConstraint];
        VQuery.Next;
      end;
    finally
      VQuery.Free;
    end;
  finally
    VColumns.Free;
  end;
end;

procedure ReadGenerators(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  VQuery: TFDQuery;
  VGenerator: TFbGenerator;
begin
  VQuery := OpenQuery(pRepo, SQL_GENERATORS);
  try
    while not VQuery.Eof do
    begin
      VGenerator := Default(TFbGenerator);
      VGenerator.Name := Txt(VQuery, 'GENERATOR_NAME');
      VGenerator.InitialValue := Num(VQuery, REPO_COL_INITIAL_VALUE);
      VGenerator.IncrementBy := Num(VQuery, REPO_COL_INCREMENT_BY);
      VGenerator.Description := Txt(VQuery, REPO_COL_DB_DESCRIPTION);
      pModel.Generators := pModel.Generators + [VGenerator.Name];
      pModel.GeneratorFacts := pModel.GeneratorFacts + [VGenerator];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

procedure ReadTables(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  VQuery: TFDQuery;
  VTable: TFbTable;
begin
  VQuery := OpenQuery(pRepo, SQL_TABLES);
  try
    while not VQuery.Eof do
    begin
      VTable := Default(TFbTable);
      VTable.Name := Txt(VQuery, 'TABLE_NAME');
      VTable.RelationKind := Txt(VQuery, 'RELATION_KIND');
      VTable.ExternalFile := Txt(VQuery, 'EXTERNAL_FILE');
      VTable.Description := Txt(VQuery, REPO_COL_DB_DESCRIPTION);
      VTable.OwnerName := Txt(VQuery, 'OWNER_NAME');
      pModel.Tables := pModel.Tables + [VTable];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

procedure ReadIndices(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  VQuery: TFDQuery;
  VIndex: TFbIndex;
  VSegments: TDictionary<string, TArray<string>>;
  VList: TArray<string>;
  VName: string;
begin
  VSegments := TDictionary<string, TArray<string>>.Create;
  try
    VQuery := OpenQuery(pRepo, SQL_SEGMENTS);
    try
      while not VQuery.Eof do
      begin
        VName := Txt(VQuery, REPO_COL_INDEX_NAME);
        if not VSegments.TryGetValue(VName, VList) then
          VList := nil;
        VSegments.AddOrSetValue(VName, VList + [Txt(VQuery, 'COLUMN_NAME')]);
        VQuery.Next;
      end;
    finally
      VQuery.Free;
    end;
    VQuery := OpenQuery(pRepo, SQL_INDICES);
    try
      while not VQuery.Eof do
      begin
        VIndex := Default(TFbIndex);
        VIndex.Name := Txt(VQuery, REPO_COL_INDEX_NAME);
        VIndex.TableName := Txt(VQuery, 'TABLE_NAME');
        VIndex.Unique := Num(VQuery, 'UNIQUE_FLAG') <> 0;
        VIndex.Descending := Num(VQuery, 'DESCENDING') <> 0;
        VIndex.ExpressionSource := Txt(VQuery, 'EXPRESSION_SOURCE');
        VIndex.Inactive := Num(VQuery, 'INACTIVE') <> 0;
        VIndex.Description := Txt(VQuery, REPO_COL_DB_DESCRIPTION);
        if (VIndex.ExpressionSource <> '') or not VSegments.TryGetValue(VIndex.Name, VIndex.Segments) then
          VIndex.Segments := nil;
        pModel.Indices := pModel.Indices + [VIndex];
        VQuery.Next;
      end;
    finally
      VQuery.Free;
    end;
  finally
    VSegments.Free;
  end;
end;

function ReadRepoSchemaModel(pRepo: TFDConnection): TFbSchemaModel;
begin
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_REGEN then
    raise ERgRepoReadError.CreateFmt('the repository is schema %d; regeneration needs schema %d (run repo migrate)',
      [RepoSchemaVersion(pRepo), REPO_SCHEMA_VERSION_REGEN]);
  if GetRepoMeta(pRepo, REPO_META_SCHEMA_FACTS_VERSION) <> IntToStr(REPO_SCHEMA_VERSION_REGEN) then
    raise ERgRepoReadError.Create('the repository holds no schema-8 facts (DL_META schema_facts_version is not 8): ' +
      'run repo refresh-schema first');
  Result := Default(TFbSchemaModel);
  Result.Source := SOURCE_REPO;
  Result.Database := GetRepoMeta(pRepo, META_DATABASE);
  Result.FactsVersion := REPO_SCHEMA_VERSION_REGEN;
  ReadDomains(pRepo, Result);
  ReadColumns(pRepo, Result);
  ReadConstraints(pRepo, Result);
  ReadGenerators(pRepo, Result);
  ReadTables(pRepo, Result);
  ReadIndices(pRepo, Result);
  SortSchemaModel(Result);
end;

end.
