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
  ERgRepoReadError = class(Exception);

/// <summary>Reads the stored schema of a repository: domains, table columns, constraints, sequences, tables and
/// indices.</summary>
/// <param name="pRepo">An open repository connection (schema 8); only SELECTs are run.</param>
/// <returns>The model with Source 'repo', Database = the repository's schema_database meta value, every list sorted
/// as SortSchemaModel sorts it, FactsVersion 8.</returns>
/// <exception cref="ERgRepoReadError">The repository is older than schema 8, or DL_META schema_facts_version is not 8
/// (the facts were never captured: run repo refresh-schema first).</exception>
/// <remarks>Columns are the DL_FIELDS_INFO rows of a real table column: FIELD_TYPE set, not calculated, not lookup,
/// FIELD_KIND 1 or NULL. DefaultSource is the column's own default, else its domain's. Identity generators are facts
/// of their column, not sequences. Not thread-safe.</remarks>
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
  vField: TField;
begin
  vField := pData.FindField(pName);
  Result := '';
  if (vField <> nil) and not vField.IsNull then
    Result := Trim(vField.AsString);
end;

function Num(pData: TDataSet; const pName: string): Int64;
var
  vField: TField;
begin
  vField := pData.FindField(pName);
  Result := 0;
  if (vField = nil) or vField.IsNull then
    Exit;
  if vField.DataType = ftBoolean then
    Result := Ord(vField.AsBoolean)
  else
    Result := vField.AsLargeInt;
end;

function IsNullField(pData: TDataSet; const pName: string): Boolean;
var
  vField: TField;
begin
  vField := pData.FindField(pName);
  Result := (vField = nil) or vField.IsNull;
end;

function OpenQuery(pRepo: TFDConnection; const pSql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  try
    Result.Connection := pRepo;
    Result.SQL.Text := pSql;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

procedure ReadDomains(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  vQuery: TFDQuery;
  vDomain: TFbDomain;
begin
  vQuery := OpenQuery(pRepo, SQL_DOMAINS);
  try
    while not vQuery.Eof do
    begin
      vDomain := Default(TFbDomain);
      vDomain.Name := Txt(vQuery, 'DOMAIN_NAME');
      vDomain.FieldType := Num(vQuery, 'FIELD_TYPE');
      vDomain.SubType := Num(vQuery, 'FIELD_SUBTYPE');
      vDomain.FieldLength := Num(vQuery, 'FIELD_LENGTH');
      vDomain.CharLength := Num(vQuery, 'CHAR_LENGTH');
      vDomain.Scale := Num(vQuery, 'FIELD_SCALE');
      vDomain.Precision := Num(vQuery, 'FIELD_PRECISION');
      vDomain.NullFlag := Num(vQuery, 'NULL_FLAG');
      vDomain.DefaultSource := Txt(vQuery, 'DEFAULT_SOURCE');
      vDomain.CheckSource := Txt(vQuery, 'CHECK_SOURCE');
      vDomain.Charset := Txt(vQuery, 'CHARSET');
      vDomain.Collation := Txt(vQuery, REPO_COL_COLLATION);
      vDomain.Description := Txt(vQuery, REPO_COL_DB_DESCRIPTION);
      pModel.Domains := pModel.Domains + [vDomain];
      vQuery.Next;
    end;
  finally
    vQuery.Free;
  end;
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

procedure ReadColumns(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  vQuery: TFDQuery;
  vColumn: TFbColumn;
begin
  vQuery := OpenQuery(pRepo, SQL_COLUMNS);
  try
    while not vQuery.Eof do
    begin
      vColumn := Default(TFbColumn);
      vColumn.TableName := Txt(vQuery, 'TABLE_NAME');
      vColumn.ColumnName := Txt(vQuery, 'FIELD_NAME');
      vColumn.DomainName := Txt(vQuery, 'DOMAIN_NAME');
      vColumn.FieldType := Num(vQuery, 'FIELD_TYPE');
      vColumn.SubType := Num(vQuery, 'FIELD_SUBTYPE');
      vColumn.FieldLength := Num(vQuery, 'FIELD_LENGTH');
      vColumn.CharLength := Num(vQuery, 'CHAR_LENGTH');
      vColumn.Scale := Num(vQuery, 'FIELD_SCALE');
      vColumn.NullFlag := Num(vQuery, 'NULL_FLAG');
      vColumn.Position := Num(vQuery, REPO_COL_FIELD_POSITION);
      vColumn.OwnDefaultSource := Txt(vQuery, REPO_COL_DEFAULT_SOURCE);
      vColumn.DefaultSource := if vColumn.OwnDefaultSource <> '' then vColumn.OwnDefaultSource
        else DomainDefault(pModel, vColumn.DomainName);
      vColumn.ComputedSource := Txt(vQuery, REPO_COL_COMPUTED_SOURCE);
      if not IsNullField(vQuery, REPO_COL_IDENTITY_TYPE) then
      begin
        vColumn.Identity := if Num(vQuery, REPO_COL_IDENTITY_TYPE) = IDENTITY_ALWAYS then fiAlways else fiByDefault;
        vColumn.IdentityStart := Num(vQuery, REPO_COL_IDENTITY_START);
        vColumn.IdentityIncrement := Num(vQuery, REPO_COL_IDENTITY_INCREMENT);
      end;
      vColumn.Precision := Num(vQuery, REPO_COL_FIELD_PRECISION);
      vColumn.Charset := Txt(vQuery, REPO_COL_CHARSET);
      vColumn.Collation := Txt(vQuery, REPO_COL_COLLATION);
      vColumn.Description := Txt(vQuery, REPO_COL_DB_DESCRIPTION);
      pModel.Columns := pModel.Columns + [vColumn];
      vQuery.Next;
    end;
  finally
    vQuery.Free;
  end;
end;

function KeyColumns(pRepo: TFDConnection): TDictionary<string, TArray<string>>;
var
  vQuery: TFDQuery;
  vName: string;
  vList: TArray<string>;
begin
  Result := TDictionary<string, TArray<string>>.Create;
  vQuery := OpenQuery(pRepo, SQL_CONSTRAINT_COLUMNS);
  try
    while not vQuery.Eof do
    begin
      vName := Txt(vQuery, 'CONSTRAINT_NAME');
      if not Result.TryGetValue(vName, vList) then
        vList := nil;
      Result.AddOrSetValue(vName, vList + [Txt(vQuery, 'COLUMN_NAME')]);
      vQuery.Next;
    end;
  finally
    vQuery.Free;
  end;
end;

procedure ReadConstraints(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  vQuery: TFDQuery;
  vConstraint: TFbConstraint;
  vColumns: TDictionary<string, TArray<string>>;
begin
  vColumns := KeyColumns(pRepo);
  try
    vQuery := OpenQuery(pRepo, SQL_CONSTRAINTS);
    try
      while not vQuery.Eof do
      begin
        vConstraint := Default(TFbConstraint);
        vConstraint.Name := Txt(vQuery, 'CONSTRAINT_NAME');
        vConstraint.TableName := Txt(vQuery, 'TABLE_NAME');
        vConstraint.Kind := Txt(vQuery, 'KIND');
        vConstraint.RefTable := Txt(vQuery, 'REF_TABLE');
        vConstraint.RefConstraint := Txt(vQuery, 'REF_CONSTRAINT');
        vConstraint.UpdateRule := Txt(vQuery, 'UPDATE_RULE');
        vConstraint.DeleteRule := Txt(vQuery, 'DELETE_RULE');
        if not vColumns.TryGetValue(vConstraint.Name, vConstraint.Columns) then
          vConstraint.Columns := nil;
        vConstraint.CheckSource := Txt(vQuery, REPO_COL_CHECK_SOURCE);
        vConstraint.IndexName := Txt(vQuery, REPO_COL_INDEX_NAME);
        vConstraint.IndexDescending := Num(vQuery, REPO_COL_INDEX_DESCENDING) <> 0;
        if vConstraint.Kind <> KIND_FK then
        begin
          vConstraint.RefTable := '';
          vConstraint.RefConstraint := '';
        end;
        pModel.Constraints := pModel.Constraints + [vConstraint];
        vQuery.Next;
      end;
    finally
      vQuery.Free;
    end;
  finally
    vColumns.Free;
  end;
end;

procedure ReadGenerators(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  vQuery: TFDQuery;
  vGenerator: TFbGenerator;
begin
  vQuery := OpenQuery(pRepo, SQL_GENERATORS);
  try
    while not vQuery.Eof do
    begin
      vGenerator := Default(TFbGenerator);
      vGenerator.Name := Txt(vQuery, 'GENERATOR_NAME');
      vGenerator.InitialValue := Num(vQuery, REPO_COL_INITIAL_VALUE);
      vGenerator.IncrementBy := Num(vQuery, REPO_COL_INCREMENT_BY);
      vGenerator.Description := Txt(vQuery, REPO_COL_DB_DESCRIPTION);
      pModel.Generators := pModel.Generators + [vGenerator.Name];
      pModel.GeneratorFacts := pModel.GeneratorFacts + [vGenerator];
      vQuery.Next;
    end;
  finally
    vQuery.Free;
  end;
end;

procedure ReadTables(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  vQuery: TFDQuery;
  vTable: TFbTable;
begin
  vQuery := OpenQuery(pRepo, SQL_TABLES);
  try
    while not vQuery.Eof do
    begin
      vTable := Default(TFbTable);
      vTable.Name := Txt(vQuery, 'TABLE_NAME');
      vTable.RelationKind := Txt(vQuery, 'RELATION_KIND');
      vTable.ExternalFile := Txt(vQuery, 'EXTERNAL_FILE');
      vTable.Description := Txt(vQuery, REPO_COL_DB_DESCRIPTION);
      vTable.OwnerName := Txt(vQuery, 'OWNER_NAME');
      pModel.Tables := pModel.Tables + [vTable];
      vQuery.Next;
    end;
  finally
    vQuery.Free;
  end;
end;

procedure ReadIndices(pRepo: TFDConnection; var pModel: TFbSchemaModel);
var
  vQuery: TFDQuery;
  vIndex: TFbIndex;
  vSegments: TDictionary<string, TArray<string>>;
  vList: TArray<string>;
  vName: string;
begin
  vSegments := TDictionary<string, TArray<string>>.Create;
  try
    vQuery := OpenQuery(pRepo, SQL_SEGMENTS);
    try
      while not vQuery.Eof do
      begin
        vName := Txt(vQuery, REPO_COL_INDEX_NAME);
        if not vSegments.TryGetValue(vName, vList) then
          vList := nil;
        vSegments.AddOrSetValue(vName, vList + [Txt(vQuery, 'COLUMN_NAME')]);
        vQuery.Next;
      end;
    finally
      vQuery.Free;
    end;
    vQuery := OpenQuery(pRepo, SQL_INDICES);
    try
      while not vQuery.Eof do
      begin
        vIndex := Default(TFbIndex);
        vIndex.Name := Txt(vQuery, REPO_COL_INDEX_NAME);
        vIndex.TableName := Txt(vQuery, 'TABLE_NAME');
        vIndex.Unique := Num(vQuery, 'UNIQUE_FLAG') <> 0;
        vIndex.Descending := Num(vQuery, 'DESCENDING') <> 0;
        vIndex.ExpressionSource := Txt(vQuery, 'EXPRESSION_SOURCE');
        vIndex.Inactive := Num(vQuery, 'INACTIVE') <> 0;
        vIndex.Description := Txt(vQuery, REPO_COL_DB_DESCRIPTION);
        if (vIndex.ExpressionSource <> '') or not vSegments.TryGetValue(vIndex.Name, vIndex.Segments) then
          vIndex.Segments := nil;
        pModel.Indices := pModel.Indices + [vIndex];
        vQuery.Next;
      end;
    finally
      vQuery.Free;
    end;
  finally
    vSegments.Free;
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
