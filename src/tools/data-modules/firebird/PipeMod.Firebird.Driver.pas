unit PipeMod.Firebird.Driver;

{ drag-lint 1.67 lane PIPEMOD-FB (SPEC-PIPEMOD section 8.1): the driver behind dl-data-firebird.exe (Win64). The row
  code is COPIED from DRagLint.FieldRepo.RegenBuildFb (TFbRowSource / TFbRowSink / NewTx / NewQuery / WideType /
  IsStringType / IsBlobType / OpenFb); in 1.67 the engine keeps its own copy (regen-build without --via-modules) and
  the copy there is deleted when the default flips (1.68) -- one release with both is the parity proof (T-FB-PARITY).

  Read: ONE read-only SNAPSHOT transaction from open to close; SELECT <exprs> FROM "T" ORDER BY <key> OFFSET n ROWS;
  unidirectional fetch; text through AsString (a CHARACTER SET NONE column over the UTF8 connection, lesson 2); a
  zero-length BLOB is a VALUE (lesson 3).
  Write (write-new): ONE ROW PER EXECUTE of a prepared insert, never Array DML (lesson 1); text bound as a WIDE
  parameter (lesson 2); a zero-length BLOB as the literal '' with one prepared insert per pattern (lesson 3);
  OVERRIDING SYSTEM VALUE for identity ALWAYS; a REAL commit per batch (never CommitRetaining), so a crash loses at most
  the open batch. open write-new requires the job's INCOMPLETE mark in RDB$DESCRIPTION (S2); the module never creates
  or drops a database and never runs DDL. ARRAY columns are wire 'unsupported'. Zoned time types arrive as their
  legacy binding (FireDAC binds them WITHOUT zone, like the in-engine pump), so the module does not claim the tz cap. }

interface

uses
  System.JSON,
  Data.DB,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Driver;

const
  /// <summary>The start of RDB$DESCRIPTION of a regen-build target under construction; the plan hash follows.</summary>
  /// <remarks>Must equal INCOMPLETE_MARK of DRagLint.FieldRepo.RegenBuildFb (pinned by PipeModFirebirdTests).</remarks>
  FB_JOB_MARK = 'drag-lint regen-build INCOMPLETE plan ';

/// <summary>The factory of the Firebird driver.</summary>
/// <returns>The factory.</returns>
function FirebirdDriverFactory: TPipeModDriverFactory;

/// <summary>The FireDAC connection string a conn object of section 8.1 opens.</summary>
/// <param name="pConn">{database, server, port, user, password, role, charset, params:{key: value}}; client_library is
/// not part of the string.</param>
/// <returns>'DriverID=FB;Database=...;...' with CharacterSet=UTF8 unless charset is given.</returns>
/// <exception cref="EPipeModError">E_OPEN when database is missing or a forbidden key (OpenMode, CreateDatabase, ...) is
/// given.</exception>
function FbConnectionString(const pConn: TJSONObject): string;

/// <summary>The wire type of a FireDAC field type (section 3.5).</summary>
/// <param name="pType">The field type.</param>
/// <param name="pFixed">True for fixed-length text (CHAR).</param>
/// <returns>The wire type; pwUnsupported for a type no wire type holds without loss.</returns>
function FbWireOf(pType: TFieldType; out pFixed: Boolean): TPipeModWireType;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Variants,
  System.Generics.Collections,
  Data.FmtBcd,
  Data.SqlTimSt,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Param,
  FireDAC.Stan.Error,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.FB,
  FireDAC.DApt,
  FireDAC.Comp.Client,
  DRagLint.Core.Model,
  DRagLint.Sql.FbConnString,
  DRagLint.PipeMod.Wire;

const
  KIND_FIREBIRD = 'firebird';
  DIALECT_FIREBIRD = 'firebird';
  DRIVER_NAME = 'FireDAC FB';
  CHARSET_UTF8 = 'UTF8';
  QUOTE = '"';
  UNITS_PER_MS = 10;
  MS_PER_SEC = 1000;
  SEC_PER_MIN = 60;
  MIN_PER_HOUR = 60;
  KIND_TABLE = 'table';
  KIND_VIEW = 'view';
  NATIVE_ARRAY = 'ARRAY';
  EMPTY_LITERAL = '''''';
  { conn keys of section 8.1 and the FireDAC keys they become }
  CONN_KEYS: array[0..6] of string = ('database', 'server', 'port', 'user', 'password', 'role', 'charset');
  FD_KEYS: array[0..6] of string = ('Database', 'Server', 'Port', 'User_Name', 'Password', 'RoleName', 'CharacterSet');
  CONN_PARAMS = 'params';
  CONN_CLIENT_LIBRARY = 'client_library';
  SQL_TABLES = 'SELECT TRIM(RDB$RELATION_NAME), IIF(RDB$VIEW_BLR IS NULL, 0, 1) FROM RDB$RELATIONS ' +
    'WHERE COALESCE(RDB$SYSTEM_FLAG, 0) = 0 AND RDB$RELATION_TYPE IN (0, 1) ORDER BY 1';
  SQL_COLUMNS = 'SELECT TRIM(RF.RDB$FIELD_NAME), COALESCE(RF.RDB$NULL_FLAG, F.RDB$NULL_FLAG, 0), ' +
    'IIF(F.RDB$COMPUTED_BLR IS NULL, 0, 1), IIF(RF.RDB$IDENTITY_TYPE IS NULL, 0, 1), COALESCE(F.RDB$DIMENSIONS, 0), ' +
    'COALESCE(TRIM(CS.RDB$CHARACTER_SET_NAME), '''') FROM RDB$RELATION_FIELDS RF ' +
    'JOIN RDB$FIELDS F ON F.RDB$FIELD_NAME = RF.RDB$FIELD_SOURCE ' +
    'LEFT JOIN RDB$CHARACTER_SETS CS ON CS.RDB$CHARACTER_SET_ID = F.RDB$CHARACTER_SET_ID ' +
    'WHERE RF.RDB$RELATION_NAME = %s ORDER BY RF.RDB$FIELD_POSITION';
  SQL_KEY = 'SELECT TRIM(S.RDB$FIELD_NAME) FROM RDB$RELATION_CONSTRAINTS RC ' +
    'JOIN RDB$INDEX_SEGMENTS S ON S.RDB$INDEX_NAME = RC.RDB$INDEX_NAME ' +
    'WHERE RC.RDB$RELATION_NAME = %s AND RC.RDB$CONSTRAINT_TYPE = ''PRIMARY KEY'' ORDER BY S.RDB$FIELD_POSITION';
  SQL_DESCRIPTION = 'SELECT RDB$DESCRIPTION FROM RDB$DATABASE';
  COL_NAME = 0;
  COL_NOT_NULL = 1;
  COL_COMPUTED = 2;
  COL_IDENTITY = 3;
  COL_DIMENSIONS = 4;
  COL_CHARSET = 5;

type
  TFbDriver = class(TInterfacedObject, IPipeModDriver)
  private
    FContext: IPipeModContext;
    FLink: TFDPhysFBDriverLink;
    FConn: TFDConnection;
    FReadTx: TFDTransaction;
    FWriteTx: TFDTransaction;
    FWrite: Boolean;
    FQuery: TFDQuery;
    FReadWire: TArray<TPipeModWireType>;
    FTable: string;
    FIdentityAlways: Boolean;
    FNames: TArray<string>;
    FWriteWire: TArray<TPipeModWireType>;
    FInserts: TObjectDictionary<string, TFDQuery>;
    FRow: Int64;
    function NewTx(pReadOnly: Boolean): TFDTransaction;
    function NewQuery(pTx: TFDTransaction; const pSql: string; pParams: Boolean): TFDQuery;
    function Rows(const pSql: string): TArray<TArray<string>>;
    function AnyTx: TFDTransaction;
    function InsertFor(const pEmpty: string): TFDQuery;
    procedure StartWriteTx;
    procedure RequireJobMark(const pJob: TPipeModJob);
    function ValueOf(pField: TField; pWire: TPipeModWireType): TPipeModValue;
    procedure Bind(pParam: TFDParam; pWire: TPipeModWireType; const pValue: TPipeModValue);
  public
    constructor Create(const pContext: IPipeModContext);
    destructor Destroy; override;
    function Kind: string;
    function Caps: TArray<string>;
    function Info: TPipeModDriverInfo;
    function Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
    function ListTables: TArray<TPipeModTable>;
    function Describe(const pTable: string): TPipeModTableInfo;
    function Count(const pTable: string): Int64;
    procedure BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
    function ReadRow(out pRow: TPipeModRow): Boolean;
    procedure EndRead;
    procedure BeginWrite(const pRequest: TPipeModWrite);
    procedure WriteRow(const pRow: TPipeModRow);
    procedure CommitBatch;
    procedure RollbackBatch;
    procedure EndWrite;
    procedure Truncate(const pTable: string);
    procedure Close;
  end;

function FbQuote(const pName: string): string;
begin
  Result := QUOTE + StringReplace(pName, QUOTE, QUOTE + QUOTE, [rfReplaceAll]) + QUOTE;
end;

function FbLiteral(const pText: string): string;
begin
  Result := '''' + StringReplace(pText, '''', '''''', [rfReplaceAll]) + '''';
end;

function IsBlobType(pType: TFieldType): Boolean;
begin
  Result := pType in [ftBlob, ftMemo, ftWideMemo, ftGraphic, ftFmtMemo, ftOraBlob, ftOraClob];
end;

{ a driver message names what failed; the table / column words of Firebird's own text pick the code }
function DbError(const E: Exception; const pTable: string): EPipeModError;
var
  VCode: string;
begin
  if ContainsText(E.Message, 'Table unknown') then
    VCode := E_NO_TABLE
  else if ContainsText(E.Message, 'Column unknown') then
    VCode := E_NO_COLUMN
  else
    VCode := E_INTERNAL;
  Result := EPipeModError.CreateCode(VCode, PmAscii(VCode + ' on ' + pTable)).At(pTable, '', -1, -1).WithNative(E.Message);
end;

function FbConnectionString(const pConn: TJSONObject): string;
var
  VParts: TArray<string>;
  VCharset, VValue: string;
  VParams: TJSONObject;
begin
  if PmStr(pConn, CONN_KEYS[0]) = '' then
    raise EPipeModError.CreateCode(E_OPEN, 'the firebird conn object has no "database"');
  VParts := ['DriverID=FB'];
  for var i := 0 to High(CONN_KEYS) - 1 do
  begin
    VValue := PmStr(pConn, CONN_KEYS[i]);
    if VValue <> '' then
      VParts := VParts + [FD_KEYS[i] + '=' + VValue];
  end;
  VCharset := PmStr(pConn, CONN_KEYS[High(CONN_KEYS)]);
  VParts := VParts + [FD_KEYS[High(FD_KEYS)] + '=' + (if VCharset = '' then CHARSET_UTF8 else VCharset)];
  if pConn.TryGetValue<TJSONObject>(CONN_PARAMS, VParams) then
    for var VPair in VParams do
      VParts := VParts + [VPair.JsonString.Value + '=' + VPair.JsonValue.Value];
  Result := string.Join(';', VParts);
  if FbForbiddenKey(Result) <> '' then
    raise EPipeModError.CreateCode(E_OPEN, FbForbiddenKey(Result) + ' is not allowed in a firebird conn object: the ' +
      'module never creates, drops or re-opens a database');
end;

function FbWireOf(pType: TFieldType; out pFixed: Boolean): TPipeModWireType;
begin
  pFixed := pType in [ftFixedChar, ftFixedWideChar];
  case pType of
    ftBoolean:
      Result := pwBool;
    ftSmallint, ftShortint, ftByte:
      Result := pwI16;
    ftInteger, ftWord, ftAutoInc:
      Result := pwI32;
    ftLargeint, ftLongWord:
      Result := pwI64;
    ftSingle:
      Result := pwF32;
    ftFloat, ftExtended:
      Result := pwF64;
    ftBCD, ftFMTBcd, ftCurrency:
      Result := pwDec;
    ftDate:
      Result := pwDate;
    ftTime:
      Result := pwTime;
    ftDateTime, ftTimeStamp:
      Result := pwTs;
    ftString, ftWideString, ftFixedChar, ftFixedWideChar:
      Result := pwText;
    ftBytes, ftVarBytes, ftGuid:
      Result := pwBytes;
    ftBlob, ftGraphic, ftOraBlob:
      Result := pwBlob;
    ftMemo, ftWideMemo, ftFmtMemo, ftOraClob:
      Result := pwMemo;
  else
    Result := pwUnsupported;
  end;
end;

{ the field type a wire value is bound as on the sink: the type the in-engine pump's row batch would carry }
function BindType(pWire: TPipeModWireType): TFieldType;
begin
  case pWire of
    pwBool:
      Result := ftBoolean;
    pwI16:
      Result := ftSmallint;
    pwI32:
      Result := ftInteger;
    pwI64:
      Result := ftLargeint;
    pwF32:
      Result := ftSingle;
    pwF64:
      Result := ftFloat;
    pwDec:
      Result := ftFMTBcd;
    pwDate:
      Result := ftDate;
    pwTime:
      Result := ftTime;
    pwTs:
      Result := ftTimeStamp;
    pwText:
      Result := ftWideString;
    pwBytes:
      Result := ftVarBytes;
    pwBlob:
      Result := ftBlob;
    pwMemo:
      Result := ftWideMemo;
  else
    Result := ftUnknown;
  end;
end;

function UnitsOf(pHour, pMinute, pSecond, pMilli: Word): Cardinal;
begin
  Result := ((Cardinal(pHour) * MIN_PER_HOUR + pMinute) * SEC_PER_MIN + pSecond) * (MS_PER_SEC * UNITS_PER_MS) +
    Cardinal(pMilli) * UNITS_PER_MS;
end;

procedure SplitUnits(pUnits: Cardinal; out pHour, pMinute, pSecond, pMilli: Word);
var
  VMs: Cardinal;
begin
  VMs := pUnits div UNITS_PER_MS;
  pMilli := VMs mod MS_PER_SEC;
  VMs := VMs div MS_PER_SEC;
  pSecond := VMs mod SEC_PER_MIN;
  VMs := VMs div SEC_PER_MIN;
  pMinute := VMs mod MIN_PER_HOUR;
  pHour := VMs div MIN_PER_HOUR;
end;

function BlobBytesOf(const pValue: TPipeModValue): TBytes;
begin
  if pValue.Blob <> nil then
    Result := PmBlobBytes(pValue.Blob)
  else if pValue.AsBytes <> nil then
    Result := pValue.AsBytes
  else
    Result := TEncoding.UTF8.GetBytes(pValue.AsText);
end;

function MemoTextOf(const pValue: TPipeModValue): string;
begin
  if (pValue.Blob = nil) and (pValue.AsBytes = nil) then
    Result := pValue.AsText
  else
    Result := TEncoding.UTF8.GetString(BlobBytesOf(pValue));
end;

{ TFbDriver }

constructor TFbDriver.Create(const pContext: IPipeModContext);
begin
  inherited Create;
  FContext := pContext;
  FInserts := TObjectDictionary<string, TFDQuery>.Create([doOwnsValues]);
end;

destructor TFbDriver.Destroy;
begin
  Close;
  FInserts.Free;
  FLink.Free;
  inherited;
end;

function TFbDriver.Kind: string;
begin
  Result := KIND_FIREBIRD;
end;

function TFbDriver.Caps: TArray<string>;
begin
  Result := [PM_CAP_READ, PM_CAP_WRITE_NEW, PM_CAP_EXPR_SQL, PM_CAP_ORDER_BY, PM_CAP_SKIP_ROWS, PM_CAP_SNAPSHOT,
    PM_CAP_COUNT_EXACT, PM_CAP_TRUNCATE];
end;

function TFbDriver.Info: TPipeModDriverInfo;
begin
  Result := Default(TPipeModDriverInfo);
  Result.Name := DRIVER_NAME;
  Result.Version := DRAGLINT_VERSION;
  Result.Dialect := DIALECT_FIREBIRD;
end;

function TFbDriver.NewTx(pReadOnly: Boolean): TFDTransaction;
begin
  Result := TFDTransaction.Create(nil);
  Result.Connection := FConn;
  Result.Options.ReadOnly := pReadOnly;
  Result.Options.Isolation := if pReadOnly then xiSnapshot else xiReadCommitted;
  Result.Options.AutoStart := False;
  Result.Options.AutoStop := False;
  Result.Options.AutoCommit := False;
  Result.Options.DisconnectAction := xdRollback;
end;

function TFbDriver.NewQuery(pTx: TFDTransaction; const pSql: string; pParams: Boolean): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConn;
  Result.Transaction := pTx;
  Result.ResourceOptions.ParamCreate := pParams;
  Result.ResourceOptions.ParamExpand := pParams;
  Result.ResourceOptions.MacroCreate := False;
  Result.ResourceOptions.MacroExpand := False;
  Result.ResourceOptions.EscapeExpand := False;
  Result.FetchOptions.Unidirectional := True;
  Result.SQL.Text := pSql;
end;

{ read mode: the snapshot; write mode: the open batch transaction, or a short one for a catalogue query }
function TFbDriver.AnyTx: TFDTransaction;
begin
  Result := if FWrite then FWriteTx else FReadTx;
end;

function TFbDriver.Rows(const pSql: string): TArray<TArray<string>>;
var
  VQuery: TFDQuery;
  VRow: TArray<string>;
  VOwnTx: Boolean;
begin
  Result := nil;
  VOwnTx := not AnyTx.Active;
  if VOwnTx then
    AnyTx.StartTransaction;
  VQuery := NewQuery(AnyTx, pSql, False);
  try
    VQuery.Open;
    while not VQuery.Eof do
    begin
      VRow := nil;
      for var i := 0 to VQuery.FieldCount - 1 do
        VRow := VRow + [VQuery.Fields[i].AsString];
      Result := Result + [VRow];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
    if VOwnTx and AnyTx.Active then
      AnyTx.Commit;
  end;
end;

procedure TFbDriver.RequireJobMark(const pJob: TPipeModJob);
var
  VDescription: string;
  VInfo: TArray<TArray<string>>;
begin
  VInfo := Rows(SQL_DESCRIPTION);
  VDescription := if Length(VInfo) > 0 then Trim(VInfo[0][0]) else '';
  if (pJob.PlanHash = '') or (VDescription <> FB_JOB_MARK + pJob.PlanHash) then
    raise EPipeModError.CreateCode(E_TARGET_NOT_JOB_OWNED, 'the target database does not carry the INCOMPLETE mark ' +
      'of plan ' + PmAscii(pJob.PlanHash) + ': write-new only goes into a target this job created');
end;

function TFbDriver.Open(const pConn: TJSONObject; pWrite: Boolean; const pJob: TPipeModJob): TPipeModOpenInfo;
var
  VLibrary, VConnection: string;
begin
  if pWrite and pJob.CreateNew then
    raise EPipeModError.CreateCode(E_UNSUPPORTED, 'the firebird module never creates a database (import --new): ' +
      'regen-build creates the target, the module only fills it');
  VConnection := FbConnectionString(pConn);
  VLibrary := PmStr(pConn, CONN_CLIENT_LIBRARY);
  if (VLibrary <> '') and not FileExists(VLibrary) then
    raise EPipeModError.CreateCode(E_DRIVER_MISSING, 'the Firebird client library is not there: ' + PmAscii(VLibrary));
  if (VLibrary <> '') and (FLink = nil) then
  begin
    FLink := TFDPhysFBDriverLink.Create(nil);
    FLink.VendorLib := VLibrary;
  end;
  FConn := TFDConnection.Create(nil);
  try
    for var VPair in VConnection.Split([';'], TStringSplitOptions.ExcludeEmpty) do
      FConn.Params.Add(Trim(Copy(VPair, 1, Pos('=', VPair) - 1)) + '=' + Trim(Copy(VPair, Pos('=', VPair) + 1, MaxInt)));
    FConn.LoginPrompt := False;
    FConn.ResourceOptions.MacroCreate := False;
    FConn.ResourceOptions.MacroExpand := False;
    FConn.ResourceOptions.EscapeExpand := False;
    FConn.ResourceOptions.ParamCreate := False;
    FConn.ResourceOptions.ParamExpand := False;
    FConn.Open;
  except
    on E: Exception do
    begin
      FreeAndNil(FConn);
      if ContainsText(E.Message, 'vendor library') then
        raise EPipeModError.CreateCode(E_DRIVER_MISSING, 'the Firebird client library cannot be loaded (' +
          (if VLibrary = '' then 'fbclient.dll on the search path' else PmAscii(VLibrary)) + ')').WithNative(E.Message);
      if FbDialectRefusal(E.Message, PmStr(pConn, CONN_KEYS[0])) <> '' then
        raise EPipeModError.CreateCode(E_OPEN, PmAscii(FbDialectRefusal(E.Message, PmStr(pConn, CONN_KEYS[0]))));
      raise EPipeModError.CreateCode(E_OPEN, 'cannot open the Firebird database ' +
        PmAscii(PmStr(pConn, CONN_KEYS[0]))).WithNative(E.Message);
    end;
  end;
  FWrite := pWrite;
  FReadTx := NewTx(True);
  FWriteTx := NewTx(False);
  if pWrite then
    RequireJobMark(pJob)
  else
    FReadTx.StartTransaction; { S1: one read-only SNAPSHOT from open to close }
  Result := Default(TPipeModOpenInfo);
  Result.ReadOnly := not pWrite;
  Result.Server := KIND_FIREBIRD + ':' + PmStr(pConn, CONN_KEYS[1]) + (if PmStr(pConn, CONN_KEYS[1]) = '' then '' else ':') +
    PmStr(pConn, CONN_KEYS[0]);
  Result.Charset := FConn.Params.Values[FD_KEYS[High(FD_KEYS)]];
end;

function TFbDriver.ListTables: TArray<TPipeModTable>;
var
  VTable: TPipeModTable;
begin
  Result := nil;
  for var VRow in Rows(SQL_TABLES) do
  begin
    VTable := Default(TPipeModTable);
    VTable.Name := VRow[0];
    VTable.Kind := if VRow[1] = '1' then KIND_VIEW else KIND_TABLE;
    VTable.Rows := -1;
    Result := Result + [VTable];
  end;
end;

function TFbDriver.Describe(const pTable: string): TPipeModTableInfo;
var
  VQuery: TFDQuery;
  VColumns: TArray<TArray<string>>;
  VColumn: TPipeModColumn;
  VFixed, VOwnTx: Boolean;
  VField: TField;
begin
  Result := Default(TPipeModTableInfo);
  VColumns := Rows(Format(SQL_COLUMNS, [FbLiteral(pTable)]));
  if VColumns = nil then
    raise EPipeModError.CreateCode(E_NO_TABLE, 'no table ' + PmAscii(pTable)).At(pTable, '', -1, -1);
  for var VKey in Rows(Format(SQL_KEY, [FbLiteral(pTable)])) do
    Result.Key := Result.Key + [VKey[0]];
  VOwnTx := not AnyTx.Active;
  if VOwnTx then
    AnyTx.StartTransaction;
  VQuery := NewQuery(AnyTx, 'SELECT * FROM ' + FbQuote(pTable) + ' WHERE 1 = 0', False);
  try
    VQuery.Open;
    for var VRow in VColumns do
    begin
      VColumn := Default(TPipeModColumn);
      VColumn.Name := VRow[COL_NAME];
      VColumn.Nullable := VRow[COL_NOT_NULL] = '0';
      VColumn.Computed := VRow[COL_COMPUTED] = '1';
      VColumn.Identity := VRow[COL_IDENTITY] = '1';
      VColumn.Charset := VRow[COL_CHARSET];
      VColumn.Key := IndexStr(VColumn.Name, Result.Key) >= 0;
      VField := VQuery.FindField(VColumn.Name);
      if (VRow[COL_DIMENSIONS] <> '0') or (VField = nil) then
      begin
        VColumn.Wire := pwUnsupported;
        VColumn.Native := NATIVE_ARRAY;
      end
      else
      begin
        VColumn.Wire := FbWireOf(VField.DataType, VFixed);
        VColumn.Fixed := VFixed;
        VColumn.Native := FieldTypeNames[VField.DataType];
        VColumn.Size := if VColumn.Wire in [pwText, pwBytes] then VField.Size else 0;
        if VField is TFMTBCDField then
        begin
          VColumn.Precision := TFMTBCDField(VField).Precision;
          VColumn.Scale := TFMTBCDField(VField).Size;
        end
        else if VField is TBCDField then
        begin
          VColumn.Precision := TBCDField(VField).Precision;
          VColumn.Scale := TBCDField(VField).Size;
        end;
      end;
      Result.Columns := Result.Columns + [VColumn];
    end;
  finally
    VQuery.Free;
    if VOwnTx and AnyTx.Active then
      AnyTx.Commit;
  end;
  Result.Rows := -1;
end;

function TFbDriver.Count(const pTable: string): Int64;
var
  VRows: TArray<TArray<string>>;
begin
  try
    VRows := Rows('SELECT COUNT(*) FROM ' + FbQuote(pTable));
  except
    on E: EFDDBEngineException do
      raise DbError(E, pTable);
  end;
  Result := StrToInt64(VRows[0][0]);
end;

procedure TFbDriver.BeginRead(const pRequest: TPipeModRead; out pColumns: TArray<TPipeModColumn>);
var
  VExprs, VOrder: TArray<string>;
  VColumn: TPipeModColumn;
  VFixed: Boolean;
  VSql: string;
begin
  if FWrite then
    raise EPipeModError.CreateCode(E_UNSUPPORTED, 'read on a write-new connection');
  VExprs := nil;
  for var VReadColumn in pRequest.Columns do
    VExprs := VExprs + [if VReadColumn.Expr = '' then FbQuote(VReadColumn.Name) else VReadColumn.Expr];
  if VExprs = nil then
    VExprs := ['*'];
  VOrder := nil;
  for var VKey in pRequest.OrderBy do
    VOrder := VOrder + [FbQuote(VKey)];
  VSql := 'SELECT ' + string.Join(', ', VExprs) + ' FROM ' + FbQuote(pRequest.Table) +
    (if VOrder = nil then '' else ' ORDER BY ' + string.Join(', ', VOrder)) +
    (if pRequest.SkipRows > 0 then ' OFFSET ' + IntToStr(pRequest.SkipRows) + ' ROWS' else '');
  FreeAndNil(FQuery);
  FQuery := NewQuery(FReadTx, VSql, False);
  try
    FQuery.Open;  // dl:ok dataset-open-without-close@0000 -- REVIEWED 2026-12-05 v167 PIPEMOD-FB: the query lives across driver calls: BeginRead opens it, EndRead / Close free it (the IPipeModDriver read contract)
  except
    on E: EFDDBEngineException do
    begin
      FreeAndNil(FQuery);
      raise DbError(E, pRequest.Table);
    end;
  end;
  pColumns := nil;
  FReadWire := nil;
  for var i := 0 to FQuery.FieldCount - 1 do
  begin
    VColumn := Default(TPipeModColumn);
    VColumn.Name := if i < Length(pRequest.Columns) then pRequest.Columns[i].Name else FQuery.Fields[i].FieldName;
    VColumn.Wire := FbWireOf(FQuery.Fields[i].DataType, VFixed);
    VColumn.Fixed := VFixed;
    VColumn.Native := FieldTypeNames[FQuery.Fields[i].DataType];
    VColumn.Nullable := True;
    VColumn.Size := if VColumn.Wire in [pwText, pwBytes] then FQuery.Fields[i].Size else 0;
    pColumns := pColumns + [VColumn];
    FReadWire := FReadWire + [VColumn.Wire];
  end;
  FTable := pRequest.Table;
  FRow := 0;
end;

function TFbDriver.ValueOf(pField: TField; pWire: TPipeModWireType): TPipeModValue;
var
  VStamp: TSQLTimeStamp;
  VHour, VMinute, VSecond, VMilli: Word;
begin
  if pField.IsNull then
    Exit(TPipeModValue.Null);
  case pWire of
    pwBool:
      Result := TPipeModValue.OfBool(pField.AsBoolean);
    pwI16, pwI32, pwI64:
      Result := TPipeModValue.OfInt(pField.AsLargeInt);
    pwF32, pwF64:
      Result := TPipeModValue.OfFloat(pField.AsFloat);
    pwDec:
      if pField is TBCDField then
        Result := TPipeModValue.OfText(CurrToStr(pField.AsCurrency, TFormatSettings.Invariant))
      else
        Result := TPipeModValue.OfText(BcdToStr(pField.AsBCD, TFormatSettings.Invariant));
    pwDate:
      Result := TPipeModValue.OfStamp(PmDaysOf(pField.AsDateTime), 0);
    pwTime:
      begin
        DecodeTime(pField.AsDateTime, VHour, VMinute, VSecond, VMilli);
        Result := TPipeModValue.OfStamp(0, UnitsOf(VHour, VMinute, VSecond, VMilli));
      end;
    pwTs:
      begin
        VStamp := pField.AsSQLTimeStamp;
        Result := TPipeModValue.OfStamp(PmDaysOf(EncodeDate(VStamp.Year, VStamp.Month, VStamp.Day)),
          UnitsOf(VStamp.Hour, VStamp.Minute, VStamp.Second, VStamp.Fractions));
      end;
    pwText:
      { text through AsString: TField.Value of a CHARACTER SET NONE column over the UTF8 connection handed back its
        bytes as UTF-16 (rehearsal 2026-12-02, SALARY_HISTORY.UPDATER_ID) }
      Result := TPipeModValue.OfText(pField.AsString);
    pwBytes, pwBlob:
      Result := TPipeModValue.OfBytes(pField.AsBytes); { a zero-length BLOB stays a VALUE (lesson 3) }
    pwMemo:
      Result := TPipeModValue.OfBytes(TEncoding.UTF8.GetBytes(pField.AsString));
  else
    raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, 'column ' + PmAscii(pField.FieldName) + ' has no wire type')
      .At(FTable, pField.FieldName, -1, FRow);
  end;
end;

function TFbDriver.ReadRow(out pRow: TPipeModRow): Boolean;
begin
  Result := (FQuery <> nil) and not FQuery.Eof;
  if not Result then
    Exit;
  SetLength(pRow, FQuery.FieldCount);
  for var i := 0 to FQuery.FieldCount - 1 do
    pRow[i] := ValueOf(FQuery.Fields[i], FReadWire[i]);
  Inc(FRow);
  FQuery.Next;
end;

procedure TFbDriver.EndRead;
begin
  FreeAndNil(FQuery);
end;

procedure TFbDriver.StartWriteTx;
begin
  if not FWriteTx.Active then
    FWriteTx.StartTransaction;
end;

procedure TFbDriver.BeginWrite(const pRequest: TPipeModWrite);
begin
  if not FWrite then
    raise EPipeModError.CreateCode(E_READ_ONLY, 'write on a read connection');
  FTable := pRequest.Table;
  FIdentityAlways := pRequest.IdentityAlways;
  FNames := nil;
  FWriteWire := nil;
  for var VColumn in pRequest.Columns do
  begin
    if VColumn.Wire = pwUnsupported then
      raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, 'column ' + PmAscii(VColumn.Name) + ' has no wire type')
        .At(FTable, VColumn.Name, -1, -1);
    FNames := FNames + [FbQuote(VColumn.Name)];
    FWriteWire := FWriteWire + [VColumn.Wire];
  end;
  FInserts.Clear;
  FRow := 0;
  StartWriteTx;
end;

{ pEmpty: one character per column, '1' = a zero-length BLOB in this row; '' = none. Such a column gets the literal ''
  instead of a parameter: FireDAC's Firebird wrapper binds a parameter whose data pointer is nil (no bytes) as NULL
  (rehearsal 2026-12-03, ORM3 TOOLS.IMAGE: 80 zero-length BLOBs came back NULL). The literal takes the column's own
  sub-type and character set, so no other parameter changes its described type. }
function TFbDriver.InsertFor(const pEmpty: string): TFDQuery;
var
  VValues: TArray<string>;
begin
  if FInserts.TryGetValue(pEmpty, Result) then
    Exit;
  VValues := nil;
  for var i := 0 to High(FNames) do
    VValues := VValues + [if (pEmpty <> '') and (pEmpty[i + 1] = '1') then EMPTY_LITERAL else ':P' + IntToStr(i)];
  Result := NewQuery(FWriteTx, 'INSERT INTO ' + FbQuote(FTable) + ' (' + string.Join(', ', FNames) + ')' +
    (if FIdentityAlways then ' OVERRIDING SYSTEM VALUE' else '') + ' VALUES (' + string.Join(', ', VValues) + ')', True);
  FInserts.Add(pEmpty, Result);
end;

procedure TFbDriver.Bind(pParam: TFDParam; pWire: TPipeModWireType; const pValue: TPipeModValue);
var
  VStamp: TSQLTimeStamp;
  VHour, VMinute, VSecond, VMilli: Word;
begin
  if pValue.IsNull then
  begin
    pParam.DataType := BindType(pWire);
    pParam.Clear;
    Exit;
  end;
  case pWire of
    pwBool:
      pParam.AsBoolean := pValue.AsInt <> 0;
    pwI16:
      pParam.AsSmallInt := pValue.AsInt;
    pwI32:
      pParam.AsInteger := pValue.AsInt;
    pwI64:
      pParam.AsLargeInt := pValue.AsInt;
    pwF32:
      pParam.AsSingle := pValue.AsFloat;
    pwF64:
      pParam.AsFloat := pValue.AsFloat;
    pwDec:
      pParam.AsFMTBCD := StrToBcd(pValue.AsText, TFormatSettings.Invariant);
    pwDate:
      pParam.AsDate := PmDateTimeOf(pValue.Days, 0);
    pwTime:
      begin
        SplitUnits(pValue.TimeUnits, VHour, VMinute, VSecond, VMilli);
        pParam.AsTime := EncodeTime(VHour, VMinute, VSecond, VMilli);
      end;
    pwTs:
      begin
        VStamp := DateTimeToSQLTimeStamp(PmDateTimeOf(pValue.Days, 0));
        SplitUnits(pValue.TimeUnits, VStamp.Hour, VStamp.Minute, VStamp.Second, VMilli);
        VStamp.Fractions := VMilli;
        pParam.AsSQLTimeStamp := VStamp;
      end;
    pwText:
      pParam.AsWideString := pValue.AsText; { lesson 2: text as a WIDE parameter with a UnicodeString value }
    pwBytes:
      begin
        pParam.DataType := ftVarBytes;
        pParam.Value := pValue.AsBytes; { a variant byte array, as the in-engine pump binds TField.Value }
      end;
    pwBlob:
      begin
        pParam.DataType := ftBlob;
        pParam.Value := BlobBytesOf(pValue);
      end;
    pwMemo:
      pParam.AsWideMemo := MemoTextOf(pValue);
  else
    raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, 'wire type ' + PmWireName(pWire) + ' cannot be written');
  end;
end;

procedure TFbDriver.WriteRow(const pRow: TPipeModRow);
var
  VEmpty: string;
  VQuery: TFDQuery;
begin
  { ONE ROW PER EXECUTE of the prepared insert, never Array DML (lesson 1, RegenBuildTests L30) }
  if Length(pRow) <> Length(FWriteWire) then
    raise EPipeModError.CreateCode(E_PROTOCOL, Format('a row of %d value(s) for %d column(s)', [Length(pRow),
      Length(FWriteWire)])).At(FTable, '', -1, FRow);
  StartWriteTx;
  VEmpty := StringOfChar('0', Length(pRow));
  for var i := 0 to High(pRow) do
    if (FWriteWire[i] in [pwBlob, pwMemo]) and not pRow[i].IsNull and (Length(BlobBytesOf(pRow[i])) = 0) then
      VEmpty[i + 1] := '1';
  if not VEmpty.Contains('1') then
    VEmpty := '';
  VQuery := InsertFor(VEmpty);
  VQuery.Params.ArraySize := 1;
  try
    for var i := 0 to High(pRow) do
      if (VEmpty = '') or (VEmpty[i + 1] <> '1') then
        Bind(VQuery.ParamByName('P' + IntToStr(i)), FWriteWire[i], pRow[i]);
    VQuery.ExecSQL;
  except
    on E: EPipeModError do
      raise;
    on E: Exception do
      raise EPipeModError.CreateCode(E_ROW, 'the target refused row ' + IntToStr(FRow) + ' of ' + PmAscii(FTable))
        .At(FTable, '', -1, FRow).WithNative(E.Message);
  end;
  Inc(FRow);
end;

procedure TFbDriver.CommitBatch;
begin
  { a REAL commit (CommitRetaining is not enough): a crash after it loses nothing of this batch }
  if FWriteTx.Active then
    FWriteTx.Commit;
end;

procedure TFbDriver.RollbackBatch;
begin
  if FWriteTx.Active then
    FWriteTx.Rollback;
end;

procedure TFbDriver.EndWrite;
begin
  if FWriteTx.Active then
    FWriteTx.Commit;
  FInserts.Clear;
end;

procedure TFbDriver.Truncate(const pTable: string);
begin
  if not FWrite then
    raise EPipeModError.CreateCode(E_READ_ONLY, 'truncate on a read connection');
  StartWriteTx;
  try
    FConn.ExecSQL('DELETE FROM ' + FbQuote(pTable));
    FWriteTx.Commit;
  except
    on E: EFDDBEngineException do
    begin
      if FWriteTx.Active then
        FWriteTx.Rollback;
      raise DbError(E, pTable);
    end;
  end;
end;

procedure TFbDriver.Close;
begin
  FreeAndNil(FQuery);
  FInserts.Clear;
  if (FWriteTx <> nil) and FWriteTx.Active then
    FWriteTx.Rollback; { nothing uncommitted stays }
  if (FReadTx <> nil) and FReadTx.Active then
    FReadTx.Rollback; { read only: nothing to commit }
  FreeAndNil(FWriteTx);
  FreeAndNil(FReadTx);
  FreeAndNil(FConn);
end;

function FirebirdDriverFactory: TPipeModDriverFactory;
begin
  Result :=
    function(const pContext: IPipeModContext): IPipeModDriver
    begin
      FDManager.SilentMode := True; { no wait cursor, nothing on stdout }
      Result := TFbDriver.Create(pContext);
    end;
end;

end.
