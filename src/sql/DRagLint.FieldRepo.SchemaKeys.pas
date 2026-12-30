unit DRagLint.FieldRepo.SchemaKeys;

{ drag-lint 2.14, repository rules: the keys and indexes a field repository holds, read once for a lint run. }

interface

uses
  FireDAC.Comp.Client
  ;

type
  /// <summary>A foreign key.</summary>
  /// <remarks>Columns and RefColumns have the same length and order. A value type; no ownership.</remarks>
  TSchemaForeignKey = record
    /// <summary>The constraint.</summary>
    Name: string;
    /// <summary>The table that has the key, upper case.</summary>
    Table: string;
    /// <summary>Its columns, upper case.</summary>
    Columns: TArray<string>;
    /// <summary>The table the key points to, upper case.</summary>
    RefTable: string;
    /// <summary>The columns there.</summary>
    RefColumns: TArray<string>;
  end;

  /// <summary>The keys and indexes of one field repository at the time it was read.</summary>
  /// <remarks>Immutable, so it may be shared between threads.</remarks>
  ISchemaKeys = interface
    ['{0B4C7C64-6B1F-4B0E-8E55-7D6B2B0E3A12}']
    /// <summary>The foreign keys of a table.</summary>
    /// <param name="pTable">Table name, any case.</param>
    /// <returns>Those whose columns on both sides are known; empty for an unknown table.</returns>
    function ForeignKeysOf(const pTable: string): TArray<TSchemaForeignKey>;
    /// <summary>The primary key and the unique constraints of a table.</summary>
    /// <param name="pTable">Table name, any case.</param>
    /// <returns>The columns of each, upper case.</returns>
    function UniqueKeysOf(const pTable: string): TArray<TArray<string>>;
    /// <summary>True when the repository holds the indexes of the table.</summary>
    /// <param name="pTable">Table name, any case.</param>
    /// <returns>False in a repository before schema 8 and for a table that was read before it: whether such a table has other
    /// indexes than those of its keys is not known.</returns>
    function KnowsIndexes(const pTable: string): Boolean;
    /// <summary>True when an active index or a key of the table starts with the column.</summary>
    /// <param name="pTable">Table name, any case.</param>
    /// <param name="pColumn">Column name, any case.</param>
    /// <returns>True also when an expression index names the column.</returns>
    function IndexStartsWith(const pTable, pColumn: string): Boolean;
    /// <summary>True when the table has an index on an expression.</summary>
    /// <param name="pTable">Table name, any case.</param>
    /// <returns>False when it has none or they are not known.</returns>
    function HasExpressionIndex(const pTable: string): Boolean;
  end;

/// <summary>Reads the keys and indexes of a repository.</summary>
/// <param name="pRepo">An open repository connection; not used after return.</param>
/// <returns>Never nil. What the repository is too old to hold is empty.</returns>
function LoadSchemaKeys(pRepo: TFDConnection): ISchemaKeys;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections;

const
  KIND_FOREIGN = 'FK';
  KIND_CHECK = 'CHECK';
  T_INDICES = 'DL_INDICES';
  SQL_HAS_TABLE = 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = ''%s''';
  SQL_KEY_COLUMNS = 'SELECT "CONSTRAINT_NAME", "COLUMN_NAME" FROM "DL_CONSTRAINT_COLUMNS" ORDER BY "CONSTRAINT_NAME", "POSITION"';
  SQL_KEYS = 'SELECT "CONSTRAINT_NAME", "TABLE_NAME", "KIND", "REF_TABLE", "REF_CONSTRAINT" FROM "DL_CONSTRAINTS" ORDER BY "CONSTRAINT_NAME"';
  SQL_TABLES = 'SELECT "TABLE_NAME" FROM "DL_TABLES_INFO"';
  SQL_FIRST_SEGMENTS = 'SELECT I."TABLE_NAME", S."COLUMN_NAME", I."EXPRESSION_SOURCE" FROM "DL_INDICES" I LEFT JOIN "DL_INDEX_SEGMENTS" S ' +
    'ON S."INDEX_NAME" = I."INDEX_NAME" AND S."POSITION" = 0 WHERE COALESCE(I."INACTIVE", 0) = 0';
  { columns of SQL_KEYS and SQL_FIRST_SEGMENTS }
  C_NAME = 0;
  C_TABLE = 1;
  C_KIND = 2;
  C_REF_TABLE = 3;
  C_REF_KEY = 4;
  C_INDEX_TABLE = 0;
  C_FIRST = 1;
  C_EXPRESSION = 2;
  NAMES_IN_EXPRESSION = '[A-Za-z_][A-Za-z0-9_$]*';

type
  TSchemaKeys = class(TInterfacedObject, ISchemaKeys)
  strict private
    FForeign: TDictionary<string, TArray<TSchemaForeignKey>>;
    FUnique: TDictionary<string, TArray<TArray<string>>>;
    FKnown: TDictionary<string, Boolean>;
    FFirst: TDictionary<string, Boolean>; // table|column an index starts with
    FExpression: TDictionary<string, Boolean>;
    procedure LoadKeys(pRepo: TFDConnection);
    procedure LoadIndexes(pRepo: TFDConnection);
    procedure AddForeign(const pKey: TSchemaForeignKey);
    procedure AddUnique(const pTable: string; const pColumns: TArray<string>);
    procedure AddExpression(const pTable, pSource: string);
  public
    constructor Create(pRepo: TFDConnection);
    destructor Destroy; override;
    function ForeignKeysOf(const pTable: string): TArray<TSchemaForeignKey>;
    function UniqueKeysOf(const pTable: string): TArray<TArray<string>>;
    function KnowsIndexes(const pTable: string): Boolean;
    function IndexStartsWith(const pTable, pColumn: string): Boolean;
    function HasExpressionIndex(const pTable: string): Boolean;
  end;

function NameIn(pQuery: TFDQuery; pColumn: Integer): string;
begin
  Result := UpperCase(Trim(pQuery.Fields[pColumn].AsString));
end;

function PlaceOf(const pTable, pColumn: string): string;
begin
  Result := UpperCase(pTable) + '|' + UpperCase(pColumn);
end;

constructor TSchemaKeys.Create(pRepo: TFDConnection);
begin
  inherited Create;
  FForeign := TDictionary<string, TArray<TSchemaForeignKey>>.Create;
  FUnique := TDictionary<string, TArray<TArray<string>>>.Create;
  FKnown := TDictionary<string, Boolean>.Create;
  FFirst := TDictionary<string, Boolean>.Create;
  FExpression := TDictionary<string, Boolean>.Create;
  LoadKeys(pRepo);
  LoadIndexes(pRepo);
end;

destructor TSchemaKeys.Destroy;
begin
  FExpression.Free;
  FFirst.Free;
  FKnown.Free;
  FUnique.Free;
  FForeign.Free;
  inherited;
end;

procedure TSchemaKeys.AddForeign(const pKey: TSchemaForeignKey);
var
  VKeys: TArray<TSchemaForeignKey>;
begin
  if not FForeign.TryGetValue(pKey.Table, VKeys) then
    VKeys := nil;
  FForeign.AddOrSetValue(pKey.Table, VKeys + [pKey]);
end;

procedure TSchemaKeys.AddUnique(const pTable: string; const pColumns: TArray<string>);
var
  VKeys: TArray<TArray<string>>;
begin
  if not FUnique.TryGetValue(pTable, VKeys) then
    VKeys := nil;
  FUnique.AddOrSetValue(pTable, VKeys + [pColumns]);
end;

{ Every constraint but a CHECK has an index of its own, also where the repository does not name it. }
procedure TSchemaKeys.LoadKeys(pRepo: TFDConnection);
var
  VQuery: TFDQuery;
  VColumns: TDictionary<string, TArray<string>>;
  VList: TArray<string>;
  VKey: TSchemaForeignKey;
  VTable: string;
begin
  VColumns := TDictionary<string, TArray<string>>.Create;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(SQL_KEY_COLUMNS);
    while not VQuery.Eof do
    begin
      if not VColumns.TryGetValue(NameIn(VQuery, C_NAME), VList) then
        VList := nil;
      VColumns.AddOrSetValue(NameIn(VQuery, C_NAME), VList + [NameIn(VQuery, 1)]);
      VQuery.Next;
    end;
    VQuery.Open(SQL_KEYS);
    while not VQuery.Eof do
    begin
      VTable := NameIn(VQuery, C_TABLE);
      if VColumns.TryGetValue(NameIn(VQuery, C_NAME), VList) and (NameIn(VQuery, C_KIND) <> KIND_CHECK) then
      begin
        FFirst.AddOrSetValue(PlaceOf(VTable, VList[0]), True);
        if NameIn(VQuery, C_KIND) <> KIND_FOREIGN then
          AddUnique(VTable, VList)
        else
        begin
          VKey := Default(TSchemaForeignKey);
          VKey.Name := NameIn(VQuery, C_NAME);
          VKey.Table := VTable;
          VKey.Columns := VList;
          VKey.RefTable := NameIn(VQuery, C_REF_TABLE);
          if VColumns.TryGetValue(NameIn(VQuery, C_REF_KEY), VKey.RefColumns) and (Length(VKey.RefColumns) = Length(VList)) then
            AddForeign(VKey);
        end;
      end;
      VQuery.Next;
    end;
  finally
    VQuery.Free;
    VColumns.Free;
  end;
end;

procedure TSchemaKeys.AddExpression(const pTable, pSource: string);
var
  VMatch: TMatch;
begin
  FExpression.AddOrSetValue(pTable, True);
  for VMatch in TRegEx.Matches(pSource, NAMES_IN_EXPRESSION) do
    FFirst.AddOrSetValue(PlaceOf(pTable, VMatch.Value), True);
end;

{ DL_TABLES_INFO, DL_INDICES and DL_INDEX_SEGMENTS are filled by the same read, so a table in the first has all its indexes in
  the others. }
procedure TSchemaKeys.LoadIndexes(pRepo: TFDConnection);
var
  VQuery: TFDQuery;
begin
  if Integer(pRepo.ExecSQLScalar(Format(SQL_HAS_TABLE, [T_INDICES]))) = 0 then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(SQL_TABLES);
    while not VQuery.Eof do
    begin
      FKnown.AddOrSetValue(NameIn(VQuery, 0), True);
      VQuery.Next;
    end;
    VQuery.Open(SQL_FIRST_SEGMENTS);
    while not VQuery.Eof do
    begin
      if NameIn(VQuery, C_FIRST) <> '' then
        FFirst.AddOrSetValue(PlaceOf(NameIn(VQuery, C_INDEX_TABLE), NameIn(VQuery, C_FIRST)), True);
      if Trim(VQuery.Fields[C_EXPRESSION].AsString) <> '' then
        AddExpression(NameIn(VQuery, C_INDEX_TABLE), VQuery.Fields[C_EXPRESSION].AsString);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function TSchemaKeys.ForeignKeysOf(const pTable: string): TArray<TSchemaForeignKey>;
begin
  if not FForeign.TryGetValue(UpperCase(pTable), Result) then
    Result := nil;
end;

function TSchemaKeys.UniqueKeysOf(const pTable: string): TArray<TArray<string>>;
begin
  if not FUnique.TryGetValue(UpperCase(pTable), Result) then
    Result := nil;
end;

function TSchemaKeys.KnowsIndexes(const pTable: string): Boolean;
begin
  Result := FKnown.ContainsKey(UpperCase(pTable));
end;

function TSchemaKeys.IndexStartsWith(const pTable, pColumn: string): Boolean;
begin
  Result := FFirst.ContainsKey(PlaceOf(pTable, pColumn));
end;

function TSchemaKeys.HasExpressionIndex(const pTable: string): Boolean;
begin
  Result := FExpression.ContainsKey(UpperCase(pTable));
end;

function LoadSchemaKeys(pRepo: TFDConnection): ISchemaKeys;
begin
  Result := TSchemaKeys.Create(pRepo);
end;

end.