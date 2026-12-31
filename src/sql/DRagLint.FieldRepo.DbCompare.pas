unit DRagLint.FieldRepo.DbCompare;

{ drag-lint 2.14 -- lane REPOCHECK314: compares the structure of two Firebird databases. Each database is read into a picture
  (named objects with named facts, all text); the comparison works on two pictures and knows no database. Read only: there is no
  script that would make one database like the other. }

interface

uses
  DRagLint.FieldRepo.CheckAll;

type
  /// <summary>What is compared, in the order of the report.</summary>
  TFrDbKind = (fdkTables, fdkColumns, fdkDomains, fdkKeys, fdkIndexes, fdkSequences, fdkViews, fdkProcedures, fdkFunctions, fdkPackages,
    fdkTriggers, fdkExceptions);

  /// <summary>One named property of an object.</summary>
  TFrDbFact = record
    /// <summary>For example `type`, `not null`, `source`.</summary>
    Name: string;
    /// <summary>The value as text; '' = none.</summary>
    Value: string;
  end;

  /// <summary>One table, column, key, ...</summary>
  TFrDbObject = record
    /// <summary>Name in the report and for the match: TABLE, TABLE.COLUMN, or the content of a key without a name of its own.</summary>
    Name: string;
    /// <summary>The table or view it belongs to; '' = none.</summary>
    Owner: string;
    /// <summary>Place in the owner (columns).</summary>
    Position: Integer;
    /// <summary>Keys: what it is without its name, for the match of a renamed one; '' = match by name only.</summary>
    Content: string;
    /// <summary>The database keeps no source text of it, so its body cannot be compared.</summary>
    NoSource: Boolean;
    /// <summary>The properties.</summary>
    Facts: TArray<TFrDbFact>;
    /// <summary>Adds a property.</summary>
    /// <param name="pName">Its name.</param>
    /// <param name="pValue">Its value.</param>
    procedure Fact(const pName, pValue: string);
  end;

  /// <summary>The structure of one database.</summary>
  TFrDbPicture = record
    /// <summary>Server and Database of the connection (FbPlaceOf); never a password.</summary>
    Database: string;
    /// <summary>The objects by kind.</summary>
    Objects: array[TFrDbKind] of TArray<TFrDbObject>;
  end;

const
  /// <summary>The names of the kinds in the report and for --skip.</summary>
  DB_KIND_NAMES: array[TFrDbKind] of string = ('tables', 'columns', 'domains', 'keys', 'indexes', 'sequences', 'views', 'procedures', 'functions',
    'packages', 'triggers', 'exceptions');

/// <summary>Reads the structure of a live database in read-only transactions.</summary>
/// <param name="pConnection">FireDAC-style Firebird connection string.</param>
/// <returns>The picture.</returns>
/// <exception cref="Exception">The connection is refused, or the database cannot be read (Firebird 4 or later).</exception>
function ReadDatabasePicture(const pConnection: string): TFrDbPicture;

/// <summary>Compares two pictures.</summary>
/// <param name="pFirst">One database.</param>
/// <param name="pSecond">The other one.</param>
/// <param name="pSkip">Names of DB_KIND_NAMES that are left out.</param>
/// <returns>One part per kind with the differences only-in-first, only-in-second and changed. An object of both sides without source text
/// is a problem of its part (exit code 2), and so are two databases without a table.</returns>
/// <remarks>Pure. A key whose name the database made (INTEG_1) is compared by its content. The columns, keys, indexes and triggers of a
/// table that is only on one side are not listed one by one; a note says so. The order of columns is compared for the common ones.</remarks>
function CompareDatabases(const pFirst, pSecond: TFrDbPicture; const pSkip: TArray<string>): TFrAgreementReport;

/// <summary>What a table trigger is for.</summary>
/// <param name="pType">RDB$TRIGGER_TYPE.</param>
/// <returns>`BEFORE INSERT OR UPDATE`; `type N` for a trigger of the database or of DDL.</returns>
function TriggerEvents(pType: Int64): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Comp.Client,
  DRagLint.Sql.FbConnString,
  DRagLint.FieldRepo.DbProvider,
  DRagLint.FieldRepo.DbProviderFb,
  DRagLint.FieldRepo.FbImport,
  DRagLint.FieldRepo.FbSchemaRead;

const
  IN_FIRST = 'only-in-first';
  IN_SECOND = 'only-in-second';
  CHANGED = 'changed';
  F_TYPE = 'type';
  F_SOURCE = 'source';
  YES = 'yes';
  NO_VALUE = '(none)';
  BY_DATABASE = '(made by the database)';
  SYSTEM_KEY = 'INTEG_';
  SYSTEM_NAME = 'RDB$';
  { RDB$TRIGGER_TYPE of a trigger of a table is below this }
  FIRST_DATABASE_TRIGGER = 8192;
  { columns of the queries below: the object, its owner, 1 = the source text is missing; facts named by their alias follow }
  C_NAME = 0;
  C_OWNER = 1;
  C_NO_SOURCE = 2;
  C_FACTS = 3;
  { every query only sees objects of the user }
  USER_OBJECT = 'COALESCE(X.RDB$SYSTEM_FLAG, 0) = 0';
  SQL_VIEWS = 'SELECT TRIM(X.RDB$RELATION_NAME), '''', IIF(X.RDB$VIEW_SOURCE IS NULL, 1, 0), X.RDB$VIEW_SOURCE AS "source" FROM RDB$RELATIONS X '
    + 'WHERE X.RDB$VIEW_BLR IS NOT NULL AND ' + USER_OBJECT + ' ORDER BY 1';
  SQL_PROCEDURES = 'SELECT TRIM(X.RDB$PROCEDURE_NAME), '''', IIF(X.RDB$PROCEDURE_SOURCE IS NULL AND X.RDB$ENTRYPOINT IS NULL, 1, 0), '
    + 'TRIM(X.RDB$ENGINE_NAME) AS "engine", TRIM(X.RDB$ENTRYPOINT) AS "entry point", '
    + 'CASE X.RDB$SQL_SECURITY WHEN TRUE THEN ''DEFINER'' WHEN FALSE THEN ''INVOKER'' END AS "sql security", X.RDB$PROCEDURE_SOURCE AS "source" '
    + 'FROM RDB$PROCEDURES X WHERE X.RDB$PACKAGE_NAME IS NULL AND ' + USER_OBJECT + ' ORDER BY 1';
  SQL_FUNCTIONS = 'SELECT TRIM(X.RDB$FUNCTION_NAME), '''', IIF(X.RDB$FUNCTION_SOURCE IS NULL AND X.RDB$ENTRYPOINT IS NULL, 1, 0), '
    + 'TRIM(X.RDB$ENGINE_NAME) AS "engine", TRIM(X.RDB$MODULE_NAME) AS "module", TRIM(X.RDB$ENTRYPOINT) AS "entry point", '
    + 'IIF(X.RDB$DETERMINISTIC_FLAG = 1, ''yes'', '''') AS "deterministic", '
    + 'CASE X.RDB$SQL_SECURITY WHEN TRUE THEN ''DEFINER'' WHEN FALSE THEN ''INVOKER'' END AS "sql security", X.RDB$FUNCTION_SOURCE AS "source" '
    + 'FROM RDB$FUNCTIONS X WHERE X.RDB$PACKAGE_NAME IS NULL AND ' + USER_OBJECT + ' ORDER BY 1';
  SQL_PACKAGES = 'SELECT TRIM(X.RDB$PACKAGE_NAME), '''', IIF(X.RDB$PACKAGE_HEADER_SOURCE IS NULL, 1, 0), '
    + 'CASE X.RDB$SQL_SECURITY WHEN TRUE THEN ''DEFINER'' WHEN FALSE THEN ''INVOKER'' END AS "sql security", '
    + 'X.RDB$PACKAGE_HEADER_SOURCE AS "header", X.RDB$PACKAGE_BODY_SOURCE AS "body" FROM RDB$PACKAGES X WHERE ' + USER_OBJECT + ' ORDER BY 1';
  SQL_TRIGGERS = 'SELECT TRIM(X.RDB$TRIGGER_NAME), TRIM(X.RDB$RELATION_NAME), IIF(X.RDB$TRIGGER_SOURCE IS NULL AND X.RDB$ENTRYPOINT IS NULL, 1, 0), '
    + 'TRIM(X.RDB$RELATION_NAME) AS "table", X.RDB$TRIGGER_TYPE AS "event", X.RDB$TRIGGER_SEQUENCE AS "position", '
    + 'IIF(COALESCE(X.RDB$TRIGGER_INACTIVE, 0) = 0, '''', ''yes'') AS "inactive", TRIM(X.RDB$ENGINE_NAME) AS "engine", '
    + 'TRIM(X.RDB$ENTRYPOINT) AS "entry point", '
    + 'CASE X.RDB$SQL_SECURITY WHEN TRUE THEN ''DEFINER'' WHEN FALSE THEN ''INVOKER'' END AS "sql security", X.RDB$TRIGGER_SOURCE AS "source" '
    + 'FROM RDB$TRIGGERS X WHERE ' + USER_OBJECT + ' ORDER BY 1';
  SQL_EXCEPTIONS = 'SELECT TRIM(X.RDB$EXCEPTION_NAME), '''', 0, X.RDB$MESSAGE AS "message" FROM RDB$EXCEPTIONS X WHERE ' + USER_OBJECT + ' ORDER BY 1';
  { parameters and columns: the object, its name, IN / OUT, then the type }
  P_OBJECT = 0;
  P_NAME = 1;
  P_DIRECTION = 2;
  P_DOMAIN = 3;
  P_DEFAULT = 4;
  P_NOT_NULL = 5;
  P_TYPE = 6;
  P_SUB_TYPE = 7;
  P_LENGTH = 8;
  P_CHARS = 9;
  P_SCALE = 10;
  P_PRECISION = 11;
  P_CHARSET = 12;
  TYPE_COLUMNS = 'IIF(L.RDB$FIELD_NAME STARTING WITH ''RDB$'', '''', TRIM(L.RDB$FIELD_NAME)), X.RDB$DEFAULT_SOURCE, '
    + 'IIF(X.RDB$NULL_FLAG = 1, 1, 0), L.RDB$FIELD_TYPE, L.RDB$FIELD_SUB_TYPE, L.RDB$FIELD_LENGTH, L.RDB$CHARACTER_LENGTH, L.RDB$FIELD_SCALE, '
    + 'L.RDB$FIELD_PRECISION, (SELECT TRIM(CS.RDB$CHARACTER_SET_NAME) FROM RDB$CHARACTER_SETS CS WHERE CS.RDB$CHARACTER_SET_ID = L.RDB$CHARACTER_SET_ID) ';
  SQL_VIEW_COLUMNS = 'SELECT TRIM(X.RDB$RELATION_NAME), TRIM(X.RDB$FIELD_NAME), '''', ' + TYPE_COLUMNS
    + 'FROM RDB$RELATION_FIELDS X JOIN RDB$RELATIONS R ON R.RDB$RELATION_NAME = X.RDB$RELATION_NAME AND R.RDB$VIEW_BLR IS NOT NULL '
    + 'JOIN RDB$FIELDS L ON L.RDB$FIELD_NAME = X.RDB$FIELD_SOURCE WHERE ' + USER_OBJECT + ' ORDER BY 1, X.RDB$FIELD_POSITION';
  SQL_PROCEDURE_PARAMETERS = 'SELECT TRIM(X.RDB$PROCEDURE_NAME), TRIM(X.RDB$PARAMETER_NAME), IIF(X.RDB$PARAMETER_TYPE = 0, ''IN'', ''OUT''), ' + TYPE_COLUMNS
    + 'FROM RDB$PROCEDURE_PARAMETERS X JOIN RDB$FIELDS L ON L.RDB$FIELD_NAME = X.RDB$FIELD_SOURCE WHERE X.RDB$PACKAGE_NAME IS NULL AND ' + USER_OBJECT
    + ' ORDER BY 1, X.RDB$PARAMETER_TYPE, X.RDB$PARAMETER_NUMBER';
  { an argument of an old external function has its type in its own row }
  SQL_FUNCTION_ARGUMENTS = 'SELECT TRIM(X.RDB$FUNCTION_NAME), TRIM(COALESCE(X.RDB$ARGUMENT_NAME, '''')), '
    + 'IIF(X.RDB$ARGUMENT_POSITION = F.RDB$RETURN_ARGUMENT, ''RETURNS'', ''IN''), '
    + 'IIF(X.RDB$FIELD_SOURCE STARTING WITH ''RDB$'', '''', TRIM(X.RDB$FIELD_SOURCE)), X.RDB$DEFAULT_SOURCE, IIF(X.RDB$NULL_FLAG = 1, 1, 0), '
    + 'COALESCE(L.RDB$FIELD_TYPE, X.RDB$FIELD_TYPE), COALESCE(L.RDB$FIELD_SUB_TYPE, X.RDB$FIELD_SUB_TYPE), COALESCE(L.RDB$FIELD_LENGTH, X.RDB$FIELD_LENGTH), '
    + 'COALESCE(L.RDB$CHARACTER_LENGTH, X.RDB$CHARACTER_LENGTH), COALESCE(L.RDB$FIELD_SCALE, X.RDB$FIELD_SCALE), '
    + 'COALESCE(L.RDB$FIELD_PRECISION, X.RDB$FIELD_PRECISION), (SELECT TRIM(CS.RDB$CHARACTER_SET_NAME) FROM RDB$CHARACTER_SETS CS '
    + 'WHERE CS.RDB$CHARACTER_SET_ID = COALESCE(L.RDB$CHARACTER_SET_ID, X.RDB$CHARACTER_SET_ID)) '
    + 'FROM RDB$FUNCTION_ARGUMENTS X JOIN RDB$FUNCTIONS F ON F.RDB$FUNCTION_NAME = X.RDB$FUNCTION_NAME AND F.RDB$PACKAGE_NAME IS NULL '
    + 'LEFT JOIN RDB$FIELDS L ON L.RDB$FIELD_NAME = X.RDB$FIELD_SOURCE WHERE X.RDB$PACKAGE_NAME IS NULL AND ' + USER_OBJECT
    + ' ORDER BY 1, X.RDB$ARGUMENT_POSITION';

{ TFrDbObject }

procedure TFrDbObject.Fact(const pName, pValue: string);
var
  VFact: TFrDbFact;
begin
  VFact.Name := pName;
  VFact.Value := pValue;
  Facts := Facts + [VFact];
end;

function TriggerEvents(pType: Int64): string;
const
  EVENTS: array[1..3] of string = ('INSERT', 'UPDATE', 'DELETE');
  { bits 1-2, 3-4 and 5-6 of type + 1 hold one event each, bit 0 is clear for BEFORE }
  SHIFTS: array[0..2] of Integer = (1, 3, 5);
  EVENT_MASK = 3;
var
  VCode, VEvent: Int64;
  VShift: Integer;
begin
  if (pType <= 0) or (pType >= FIRST_DATABASE_TRIGGER) then
    Exit('type ' + IntToStr(pType));
  VCode := pType + 1;
  Result := '';
  for VShift in SHIFTS do
  begin
    VEvent := (VCode shr VShift) and EVENT_MASK;
    if VEvent > 0 then
      Result := Result + (if Result = '' then '' else ' OR ') + EVENTS[VEvent];
  end;
  Result := (if Odd(VCode) then 'AFTER ' else 'BEFORE ') + Result;
end;

{ --- reading --- }

{ Line ends and blanks at the end of a line are no difference. }
function CleanText(const pText: string): string;
var
  VLines: TArray<string>;
  VI: Integer;
begin
  VLines := pText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  for VI := 0 to High(VLines) do
    VLines[VI] := TrimRight(VLines[VI]);
  Result := Trim(string.Join(#10, VLines));
end;

function TypeName(const pType: TFrTypeFacts): string;
begin
  Result := FirebirdDialect.TypeClause(pType, True);
  if Result = '' then
    Result := Format('type %d sub type %d length %d scale %d', [pType.FieldType, pType.SubType, pType.ByteLength, pType.Scale]);
  if pType.Collation <> '' then
    Result := Result + ' COLLATE ' + pType.Collation;
end;

function OpenQuery(pConnection: TFDConnection; const pSql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  try
    Result.Connection := pConnection;
    { the text goes to the server as it is }
    Result.ResourceOptions.MacroCreate := False;
    Result.ResourceOptions.MacroExpand := False;
    Result.ResourceOptions.EscapeExpand := False;
    Result.ResourceOptions.ParamCreate := False;
    Result.Open(pSql);
  except
    Result.Free;
    raise;
  end;
end;

procedure ReadObjects(pConnection: TFDConnection; const pSql: string; var pObjects: TArray<TFrDbObject>);
var
  VQuery: TFDQuery;
  VItem: TFrDbObject;
  VI: Integer;
begin
  VQuery := OpenQuery(pConnection, pSql);
  try
    while not VQuery.Eof do
    begin
      VItem := Default(TFrDbObject);
      VItem.Name := VQuery.Fields[C_NAME].AsString;
      VItem.Owner := VQuery.Fields[C_OWNER].AsString;
      VItem.NoSource := VQuery.Fields[C_NO_SOURCE].AsInteger = 1;
      for VI := C_FACTS to VQuery.FieldCount - 1 do
        VItem.Fact(VQuery.Fields[VI].FieldName, CleanText(VQuery.Fields[VI].AsString));
      pObjects := pObjects + [VItem];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function ParameterText(pQuery: TFDQuery): string;
var
  VType: TFrTypeFacts;
begin
  VType := Default(TFrTypeFacts);
  VType.FieldType := pQuery.Fields[P_TYPE].AsInteger;
  VType.SubType := pQuery.Fields[P_SUB_TYPE].AsInteger;
  VType.ByteLength := pQuery.Fields[P_LENGTH].AsInteger;
  VType.CharLength := pQuery.Fields[P_CHARS].AsInteger;
  VType.Scale := pQuery.Fields[P_SCALE].AsInteger;
  VType.Precision := pQuery.Fields[P_PRECISION].AsInteger;
  VType.Charset := pQuery.Fields[P_CHARSET].AsString;
  Result := Trim(pQuery.Fields[P_DIRECTION].AsString.Trim + ' ' + pQuery.Fields[P_NAME].AsString) + ' '
    + (if pQuery.Fields[P_DOMAIN].AsString = '' then TypeName(VType) else pQuery.Fields[P_DOMAIN].AsString)
    + (if pQuery.Fields[P_NOT_NULL].AsInteger = 1 then ' NOT NULL' else '');
  if not pQuery.Fields[P_DEFAULT].IsNull then
    Result := Result + ' ' + CleanText(pQuery.Fields[P_DEFAULT].AsString);
end;

{ One fact with one line per parameter or column, before the source. }
procedure ReadParameters(pConnection: TFDConnection; const pSql, pFact: string; var pObjects: TArray<TFrDbObject>);
var
  VQuery: TFDQuery;
  VTexts: TDictionary<string, string>;
  VName, VText: string;
  VI: Integer;
begin
  VTexts := TDictionary<string, string>.Create;
  try
    VQuery := OpenQuery(pConnection, pSql);
    try
      while not VQuery.Eof do
      begin
        VName := VQuery.Fields[P_OBJECT].AsString;
        if not VTexts.TryGetValue(VName, VText) then
          VText := '';
        VTexts.AddOrSetValue(VName, VText + (if VText = '' then '' else #10) + ParameterText(VQuery));
        VQuery.Next;
      end;
    finally
      VQuery.Free;
    end;
    for VI := 0 to High(pObjects) do
      if VTexts.TryGetValue(pObjects[VI].Name, VText) then
        pObjects[VI].Fact(pFact, VText)
      else
        pObjects[VI].Fact(pFact, '');
  finally
    VTexts.Free;
  end;
end;

procedure AddTables(const pModel: TFbSchemaModel; var pPicture: TFrDbPicture);
var
  VTable: TFbTable;
  VItem: TFrDbObject;
begin
  for VTable in pModel.Tables do
  begin
    VItem := Default(TFrDbObject);
    VItem.Name := VTable.Name;
    VItem.Fact('kind', VTable.RelationKind);
    VItem.Fact('external file', VTable.ExternalFile);
    pPicture.Objects[fdkTables] := pPicture.Objects[fdkTables] + [VItem];
  end;
end;

function ColumnType(const pColumn: TFbColumn): string;
var
  VType: TFrTypeFacts;
begin
  if pColumn.DomainName <> '' then
    Exit(pColumn.DomainName);
  VType := Default(TFrTypeFacts);
  VType.FieldType := pColumn.FieldType;
  VType.SubType := pColumn.SubType;
  VType.ByteLength := pColumn.FieldLength;
  VType.CharLength := pColumn.CharLength;
  VType.Scale := pColumn.Scale;
  VType.Precision := pColumn.Precision;
  VType.Charset := pColumn.Charset;
  VType.Collation := pColumn.Collation;
  Result := TypeName(VType);
end;

procedure AddColumns(const pModel: TFbSchemaModel; var pPicture: TFrDbPicture);
const
  IDENTITIES: array[TFbIdentity] of string = ('', 'ALWAYS', 'BY DEFAULT');
var
  VColumn: TFbColumn;
  VItem: TFrDbObject;
  VList: TArray<TFrDbObject>;
  VI: Integer;
begin
  SetLength(VList, Length(pModel.Columns));
  for VI := 0 to High(VList) do
  begin
    VColumn := pModel.Columns[VI];
    VItem := Default(TFrDbObject);
    VItem.Name := VColumn.TableName + '.' + VColumn.ColumnName;
    VItem.Owner := VColumn.TableName;
    VItem.Position := VColumn.Position;
    VItem.Fact(F_TYPE, ColumnType(VColumn));
    VItem.Fact('not null', if VColumn.NullFlag = 1 then YES else '');
    VItem.Fact('default', CleanText(VColumn.OwnDefaultSource));
    VItem.Fact('computed by', CleanText(VColumn.ComputedSource));
    VItem.Fact('identity', if VColumn.Identity = fiNone then '' else Format('%s START WITH %d INCREMENT BY %d', [IDENTITIES[VColumn.Identity],
      VColumn.IdentityStart, VColumn.IdentityIncrement]));
    VList[VI] := VItem;
  end;
  pPicture.Objects[fdkColumns] := VList;
end;

procedure AddDomains(const pModel: TFbSchemaModel; var pPicture: TFrDbPicture);
var
  VDomain: TFbDomain;
  VItem: TFrDbObject;
  VType: TFrTypeFacts;
begin
  for VDomain in pModel.Domains do
  begin
    VType := Default(TFrTypeFacts);
    VType.FieldType := VDomain.FieldType;
    VType.SubType := VDomain.SubType;
    VType.ByteLength := VDomain.FieldLength;
    VType.CharLength := VDomain.CharLength;
    VType.Scale := VDomain.Scale;
    VType.Precision := VDomain.Precision;
    VType.Charset := VDomain.Charset;
    VType.Collation := VDomain.Collation;
    VItem := Default(TFrDbObject);
    VItem.Name := VDomain.Name;
    VItem.Fact(F_TYPE, TypeName(VType));
    VItem.Fact('not null', if VDomain.NullFlag = 1 then YES else '');
    VItem.Fact('default', CleanText(VDomain.DefaultSource));
    VItem.Fact('check', CleanText(VDomain.CheckSource));
    pPicture.Objects[fdkDomains] := pPicture.Objects[fdkDomains] + [VItem];
  end;
end;

function KeyText(const pKey: TFbConstraint; const pModel: TFbSchemaModel): string;
var
  VOther: TFbConstraint;
begin
  if pKey.Kind = 'CHECK' then
    Exit(CleanText(pKey.CheckSource));
  Result := Format('%s (%s)', [pKey.Kind, string.Join(', ', pKey.Columns)]);
  if pKey.Kind <> 'FK' then
    Exit;
  Result := Result + ' REFERENCES ' + pKey.RefTable;
  for VOther in pModel.Constraints do
    if VOther.Name = pKey.RefConstraint then
      Exit(Result + Format(' (%s)', [string.Join(', ', VOther.Columns)]));
end;

procedure AddKeys(const pModel: TFbSchemaModel; var pPicture: TFrDbPicture);
var
  VKey: TFbConstraint;
  VItem: TFrDbObject;
  VText: string;
begin
  for VKey in pModel.Constraints do
  begin
    VItem := Default(TFrDbObject);
    VItem.Owner := VKey.TableName;
    VText := KeyText(VKey, pModel);
    VItem.Content := VKey.TableName + ': ' + VText;
    VItem.Name := if VKey.Name.StartsWith(SYSTEM_KEY) then VItem.Content else VKey.TableName + '.' + VKey.Name;
    VItem.Fact('definition', VText);
    VItem.Fact('on update', if VKey.Kind = 'FK' then VKey.UpdateRule else '');
    VItem.Fact('on delete', if VKey.Kind = 'FK' then VKey.DeleteRule else '');
    { Firebird gives the index the name of the key when nobody names it }
    VItem.Fact('index', if VKey.IndexName.StartsWith(SYSTEM_NAME) or (VKey.IndexName = VKey.Name) then '' else VKey.IndexName);
    VItem.Fact('descending', if VKey.IndexDescending then YES else '');
    pPicture.Objects[fdkKeys] := pPicture.Objects[fdkKeys] + [VItem];
  end;
end;

procedure AddIndexes(const pModel: TFbSchemaModel; var pPicture: TFrDbPicture);
var
  VIndex: TFbIndex;
  VItem: TFrDbObject;
begin
  for VIndex in pModel.Indices do
  begin
    VItem := Default(TFrDbObject);
    VItem.Name := VIndex.TableName + '.' + VIndex.Name;
    VItem.Owner := VIndex.TableName;
    VItem.Fact('columns', string.Join(', ', VIndex.Segments));
    VItem.Fact('computed by', CleanText(VIndex.ExpressionSource));
    VItem.Fact('unique', if VIndex.Unique then YES else '');
    VItem.Fact('descending', if VIndex.Descending then YES else '');
    VItem.Fact('inactive', if VIndex.Inactive then YES else '');
    pPicture.Objects[fdkIndexes] := pPicture.Objects[fdkIndexes] + [VItem];
  end;
end;

procedure AddSequences(const pModel: TFbSchemaModel; var pPicture: TFrDbPicture);
var
  VSequence: TFbGenerator;
  VItem: TFrDbObject;
begin
  for VSequence in pModel.GeneratorFacts do
  begin
    VItem := Default(TFrDbObject);
    VItem.Name := VSequence.Name;
    VItem.Fact('start with', IntToStr(VSequence.InitialValue));
    VItem.Fact('increment by', IntToStr(VSequence.IncrementBy));
    pPicture.Objects[fdkSequences] := pPicture.Objects[fdkSequences] + [VItem];
  end;
end;

{ The number of the event as words. }
procedure NameEvents(var pTriggers: TArray<TFrDbObject>);
var
  VI, VJ: Integer;
begin
  for VI := 0 to High(pTriggers) do
    for VJ := 0 to High(pTriggers[VI].Facts) do
      if pTriggers[VI].Facts[VJ].Name = 'event' then
        pTriggers[VI].Facts[VJ].Value := TriggerEvents(StrToInt64Def(pTriggers[VI].Facts[VJ].Value, 0));
end;

{ Two keys without a name and with the same content are two keys. }
procedure MakeUnique(var pObjects: TArray<TFrDbObject>);
var
  VSeen: TDictionary<string, Integer>;
  VI, VCount: Integer;
begin
  VSeen := TDictionary<string, Integer>.Create;
  try
    for VI := 0 to High(pObjects) do
    begin
      if not VSeen.TryGetValue(pObjects[VI].Name, VCount) then
        VCount := 0;
      Inc(VCount);
      VSeen.AddOrSetValue(pObjects[VI].Name, VCount);
      if VCount > 1 then
        pObjects[VI].Name := Format('%s (%d)', [pObjects[VI].Name, VCount]);
    end;
  finally
    VSeen.Free;
  end;
end;

procedure ReadPicture(pConnection: TFDConnection; var pPicture: TFrDbPicture);
var
  VSources: TFbSchemaSources;
  VModel: TFbSchemaModel;
begin
  VSources := OpenFbSchemaSources(pConnection);
  try
    VModel := ReadSchemaModel(VSources, 'live', pPicture.Database);
  finally
    FreeFbSchemaSources(VSources);
  end;
  AddTables(VModel, pPicture);
  AddColumns(VModel, pPicture);
  AddDomains(VModel, pPicture);
  AddKeys(VModel, pPicture);
  MakeUnique(pPicture.Objects[fdkKeys]);
  AddIndexes(VModel, pPicture);
  AddSequences(VModel, pPicture);
  ReadObjects(pConnection, SQL_VIEWS, pPicture.Objects[fdkViews]);
  ReadParameters(pConnection, SQL_VIEW_COLUMNS, 'columns', pPicture.Objects[fdkViews]);
  ReadObjects(pConnection, SQL_PROCEDURES, pPicture.Objects[fdkProcedures]);
  ReadParameters(pConnection, SQL_PROCEDURE_PARAMETERS, 'parameters', pPicture.Objects[fdkProcedures]);
  ReadObjects(pConnection, SQL_FUNCTIONS, pPicture.Objects[fdkFunctions]);
  ReadParameters(pConnection, SQL_FUNCTION_ARGUMENTS, 'parameters', pPicture.Objects[fdkFunctions]);
  ReadObjects(pConnection, SQL_PACKAGES, pPicture.Objects[fdkPackages]);
  ReadObjects(pConnection, SQL_TRIGGERS, pPicture.Objects[fdkTriggers]);
  NameEvents(pPicture.Objects[fdkTriggers]);
  ReadObjects(pConnection, SQL_EXCEPTIONS, pPicture.Objects[fdkExceptions]);
end;

function ReadDatabasePicture(const pConnection: string): TFrDbPicture;
var
  VConnection: TFDConnection;
  VDatabase: string;
begin
  Result := Default(TFrDbPicture);
  RequireFbConnectionSafe(pConnection);
  RequireFbDriver(pConnection);
  Result.Database := FbPlaceOf(pConnection);
  VConnection := OpenSourceConnection(pConnection, VDatabase);
  try
    ReadPicture(VConnection, Result);
  finally
    VConnection.Free;
  end;
end;

{ --- comparing --- }

type
  { One kind of the two databases. }
  TKindCompare = class
  strict private
    FFirst: TArray<TFrDbObject>;
    FSecond: TArray<TFrDbObject>;
    FByName: TDictionary<string, Integer>;
    FByContent: TDictionary<string, Integer>;
    FTaken: TArray<Boolean>;
    function FindRenamed(const pItem: TFrDbObject; out pIndex: Integer): Boolean;
  public
    constructor Create(const pFirst, pSecond: TArray<TFrDbObject>);
    destructor Destroy; override;
    procedure Run(var pPart: TFrAgreementPart);
  end;

function Shown(const pValue: string): string;
begin
  Result := if pValue = '' then NO_VALUE else pValue;
end;

{ Two texts of several lines: the first line that differs. }
function DifferenceText(const pName, pFirst, pSecond: string): string;
var
  VFirst, VSecond: TArray<string>;
  VLine: Integer;
begin
  if not (pFirst + pSecond).Contains(#10) then
    Exit(Format('%s: first %s, second %s', [pName, Shown(pFirst), Shown(pSecond)]));
  VFirst := pFirst.Split([#10]);
  VSecond := pSecond.Split([#10]);
  VLine := 0;
  while (VLine < Length(VFirst)) and (VLine < Length(VSecond)) and (VFirst[VLine] = VSecond[VLine]) do
    Inc(VLine);
  Result := Format('%s, line %d: first %s, second %s', [pName, VLine + 1, Shown(if VLine < Length(VFirst) then Trim(VFirst[VLine]) else ''),
    Shown(if VLine < Length(VSecond) then Trim(VSecond[VLine]) else '')]);
end;

constructor TKindCompare.Create(const pFirst, pSecond: TArray<TFrDbObject>);
var
  VI: Integer;
begin
  inherited Create;
  FFirst := pFirst;
  FSecond := pSecond;
  FByName := TDictionary<string, Integer>.Create;
  FByContent := TDictionary<string, Integer>.Create;
  SetLength(FTaken, Length(FSecond));
  for VI := 0 to High(FSecond) do
    FByName.AddOrSetValue(FSecond[VI].Name, VI);
end;

destructor TKindCompare.Destroy;
begin
  FByContent.Free;
  FByName.Free;
  inherited;
end;

{ Two objects that belong together. }
procedure CompareObjects(const pFirst, pSecond: TFrDbObject; var pPart: TFrAgreementPart);
var
  VI: Integer;
begin
  Inc(pPart.Compared);
  if pFirst.NoSource or pSecond.NoSource then
    pPart.Problem(Format('%s: the %s database keeps no source text of it, its body was not compared', [pFirst.Name,
      if not pSecond.NoSource then 'first' else if pFirst.NoSource then 'first and the second' else 'second']));
  { both sides are made by the same code: the same facts in the same order }
  for VI := 0 to High(pFirst.Facts) do
    if (pFirst.Facts[VI].Value <> pSecond.Facts[VI].Value) and not ((pFirst.Facts[VI].Name = F_SOURCE) and (pFirst.NoSource or pSecond.NoSource)) then
      pPart.Differ(CHANGED, pFirst.Name, DifferenceText(pFirst.Facts[VI].Name, pFirst.Facts[VI].Value, pSecond.Facts[VI].Value));
end;

function TKindCompare.FindRenamed(const pItem: TFrDbObject; out pIndex: Integer): Boolean;
begin
  Result := (pItem.Content <> '') and FByContent.TryGetValue(pItem.Content, pIndex) and not FTaken[pIndex];
end;

procedure TKindCompare.Run(var pPart: TFrAgreementPart);
var
  VI, VJ: Integer;
  VLeft: TArray<TFrDbObject>;
  VItem: TFrDbObject;

  function NameOf(const pObject: TFrDbObject): string;
  begin
    Result := if pObject.Name.StartsWith(pObject.Content) then BY_DATABASE else pObject.Name;
  end;

begin
  VLeft := nil;
  for VItem in FFirst do
    if FByName.TryGetValue(VItem.Name, VJ) then
    begin
      FTaken[VJ] := True;
      CompareObjects(VItem, FSecond[VJ], pPart);
    end
    else
      VLeft := VLeft + [VItem];
  for VI := 0 to High(FSecond) do
    if not FTaken[VI] and (FSecond[VI].Content <> '') then
      FByContent.AddOrSetValue(FSecond[VI].Content, VI);
  for VItem in VLeft do
    if FindRenamed(VItem, VJ) then
    begin
      FTaken[VJ] := True;
      pPart.Differ(CHANGED, VItem.Content, Format('name: first %s, second %s', [NameOf(VItem), NameOf(FSecond[VJ])]));
      CompareObjects(VItem, FSecond[VJ], pPart);
    end
    else
    begin
      Inc(pPart.Compared);
      pPart.Differ(IN_FIRST, VItem.Name, Shown(VItem.Facts[0].Value));
    end;
  for VI := 0 to High(FSecond) do
    if not FTaken[VI] then
    begin
      Inc(pPart.Compared);
      pPart.Differ(IN_SECOND, FSecond[VI].Name, Shown(FSecond[VI].Facts[0].Value));
    end;
end;

procedure FillNames(pSet: TDictionary<string, Boolean>; const pPicture: TFrDbPicture);
var
  VItem: TFrDbObject;
begin
  for VItem in pPicture.Objects[fdkTables] + pPicture.Objects[fdkViews] do
    pSet.AddOrSetValue(VItem.Name, True);
end;

type
  { The tables and views of both databases. }
  TOwners = class
  strict private
    FInFirst: TDictionary<string, Boolean>;
    FInSecond: TDictionary<string, Boolean>;
  public
    constructor Create(const pFirst, pSecond: TFrDbPicture);
    destructor Destroy; override;
    { The objects whose table is on both sides, and those without one. }
    function Common(const pObjects: TArray<TFrDbObject>; var pLeft: Integer): TArray<TFrDbObject>;
  end;

constructor TOwners.Create(const pFirst, pSecond: TFrDbPicture);
begin
  inherited Create;
  FInFirst := TDictionary<string, Boolean>.Create;
  FInSecond := TDictionary<string, Boolean>.Create;
  FillNames(FInFirst, pFirst);
  FillNames(FInSecond, pSecond);
end;

destructor TOwners.Destroy;
begin
  FInSecond.Free;
  FInFirst.Free;
  inherited;
end;

function TOwners.Common(const pObjects: TArray<TFrDbObject>; var pLeft: Integer): TArray<TFrDbObject>;
var
  VItem: TFrDbObject;
  VCount: Integer;
begin
  SetLength(Result, Length(pObjects));
  VCount := 0;
  for VItem in pObjects do
    if (VItem.Owner = '') or (FInFirst.ContainsKey(VItem.Owner) and FInSecond.ContainsKey(VItem.Owner)) then
    begin
      Result[VCount] := VItem;
      Inc(VCount);
    end;
  pLeft := pLeft + Length(pObjects) - VCount;
  SetLength(Result, VCount);
end;

{ TABLE -> the columns both databases have, in the order of pObjects' database. }
function OrderOfColumns(const pObjects, pOther: TArray<TFrDbObject>): TDictionary<string, string>;
var
  VSorted: TArray<TFrDbObject>;
  VOther: TDictionary<string, Boolean>;
  VItem: TFrDbObject;
  VText: string;
begin
  VSorted := Copy(pObjects);
  TArray.Sort<TFrDbObject>(VSorted, TComparer<TFrDbObject>.Construct(
    function(const pLeft, pRight: TFrDbObject): Integer
    begin
      Result := CompareStr(pLeft.Owner, pRight.Owner);
      if Result = 0 then
        Result := pLeft.Position - pRight.Position;
    end));
  VOther := TDictionary<string, Boolean>.Create;
  Result := TDictionary<string, string>.Create;
  try
    for VItem in pOther do
      VOther.AddOrSetValue(VItem.Name, True);
    for VItem in VSorted do
      if VOther.ContainsKey(VItem.Name) then
      begin
        if not Result.TryGetValue(VItem.Owner, VText) then
          VText := '';
        Result.AddOrSetValue(VItem.Owner, VText + (if VText = '' then '' else ', ') + VItem.Name.Substring(Length(VItem.Owner) + 1));
      end;
  finally
    VOther.Free;
  end;
end;

procedure CompareOrder(const pFirst, pSecond: TFrDbPicture; var pPart: TFrAgreementPart);
var
  VFirst, VSecond: TDictionary<string, string>;
  VTable: TFrDbObject;
  VLeft, VRight: string;
begin
  VSecond := nil;
  VFirst := OrderOfColumns(pFirst.Objects[fdkColumns], pSecond.Objects[fdkColumns]);
  try
    VSecond := OrderOfColumns(pSecond.Objects[fdkColumns], pFirst.Objects[fdkColumns]);
    for VTable in pFirst.Objects[fdkTables] do
      if VFirst.TryGetValue(VTable.Name, VLeft) and VSecond.TryGetValue(VTable.Name, VRight) and (VLeft <> VRight) then
        pPart.Differ(CHANGED, VTable.Name, Format('column order: first %s; second %s', [VLeft, VRight]));
  finally
    VSecond.Free;
    VFirst.Free;
  end;
end;

function CompareKind(pKind: TFrDbKind; const pFirst, pSecond: TFrDbPicture; pOwners: TOwners): TFrAgreementPart;
var
  VCompare: TKindCompare;
  VLeft: Integer;
  VFirst, VSecond: TArray<TFrDbObject>;
begin
  Result := NewAgreementPart(DB_KIND_NAMES[pKind], DB_KIND_NAMES[pKind]);
  Result.MayBeEmpty := pKind <> fdkTables;
  VLeft := 0;
  VFirst := pOwners.Common(pFirst.Objects[pKind], VLeft);
  VSecond := pOwners.Common(pSecond.Objects[pKind], VLeft);
  VCompare := TKindCompare.Create(VFirst, VSecond);
  try
    VCompare.Run(Result);
  finally
    VCompare.Free;
  end;
  if VLeft > 0 then
    Result.Notes := [Format('%d not listed, their table or view is only in one database', [VLeft])];
  if pKind = fdkColumns then
    CompareOrder(pFirst, pSecond, Result);
  if (pKind = fdkTables) and (Result.Compared = 0) then
    Result.Problem('neither database has a table');
end;

function CompareDatabases(const pFirst, pSecond: TFrDbPicture; const pSkip: TArray<string>): TFrAgreementReport;
var
  VKind: TFrDbKind;
  VPart: TFrAgreementPart;
  VOwners: TOwners;
begin
  Result := Default(TFrAgreementReport);
  Result.Verb := VERB_COMPARE_DB;
  Result.Repository := pFirst.Database;
  Result.Second := pSecond.Database;
  VOwners := TOwners.Create(pFirst, pSecond);
  try
    for VKind := Low(TFrDbKind) to High(TFrDbKind) do
    begin
      if MatchText(DB_KIND_NAMES[VKind], pSkip) then
      begin
        VPart := NewAgreementPart(DB_KIND_NAMES[VKind], DB_KIND_NAMES[VKind]);
        VPart.Skipped := True;
      end
      else
        VPart := CompareKind(VKind, pFirst, pSecond, VOwners);
      Result.Parts := Result.Parts + [VPart];
    end;
  finally
    VOwners.Free;
  end;
end;

end.
