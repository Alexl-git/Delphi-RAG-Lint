unit DRagLint.FieldRepo.RegenVerifyFb;

{ drag-lint 1.64 -- lane RG-A, RG-VERIFY (SPEC-db-regeneration section 6): the Firebird half of regen-verify. Reads
  the source and the regenerated target -- each in ONE read-only SNAPSHOT transaction, never a write -- and hands
  both to DRagLint.FieldRepo.RegenVerify for the comparison against the plan directory. Row content is hashed on the
  client: per row SHA-256 over the canonical text of the columns both databases store (NULL marked, BLOBs hashed),
  per table SHA-256 over the row hashes in primary-key order (sorted for a table without a key). }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.RegenVerify;

type
  /// <summary>Raised for a refused connection or an unusable plan directory.</summary>
  ERgVerifyError = class(Exception);

  /// <summary>The outcome of RunRegenVerify.</summary>
  TRgVerifyResult = record
    /// <summary>The plan hash plan.json records.</summary>
    PlanHash: string;
    /// <summary>Tables whose rows were compared (loaded from the source).</summary>
    TablesCompared: Integer;
    /// <summary>Every finding; empty = equal under the plan (exit 0).</summary>
    Items: TArray<TRgVerifyItem>;
  end;

/// <summary>Reads one database for verify.</summary>
/// <param name="pConnection">An open Firebird connection; only read, in a read-only SNAPSHOT transaction started and
/// rolled back here.</param>
/// <param name="pTables">The tables to count and digest, each with the columns to hash (sorted by name) and its key
/// columns (empty = hash as a multiset).</param>
/// <returns>Schema, procedural extract, table data, sequence values, inactive key indices.</returns>
/// <remarks>A table that does not exist is left out of Data (verify reports it).</remarks>
function ReadDbFacts(pConnection: TFDConnection; const pTables: TArray<TArray<TArray<string>>>): TRgDbFacts;

/// <summary>repo regen-verify: checks a regenerated target against its plan and its source.</summary>
/// <param name="pPlanDir">The plan directory regen-plan wrote.</param>
/// <param name="pSourceConnection">FireDAC string of the source; DRagLint.Sql.FbConnString rules apply.</param>
/// <param name="pTargetConnection">FireDAC string of the target; the same rules apply.</param>
/// <returns>The findings.</returns>
/// <exception cref="ERgVerifyError">The plan directory does not match its plan hash (edited or stale), or source and
/// target name the same database.</exception>
/// <exception cref="EFbConnStringError">A connection string is refused.</exception>
/// <remarks>Read only on both databases. Not thread-safe.</remarks>
function RunRegenVerify(const pPlanDir, pSourceConnection, pTargetConnection: string): TRgVerifyResult;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Stan.Option,
  DRagLint.Sql.FbConnString,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.FbImport,
  DRagLint.FieldRepo.RegenProc,
  DRagLint.FieldRepo.RegenProcFb,
  DRagLint.FieldRepo.RegenSql,
  DRagLint.FieldRepo.RegenPlan;

const
  FIELD_SEP = #1;
  NULL_MARK = 'N';
  SQL_SEQUENCES = 'SELECT TRIM(RDB$GENERATOR_NAME) FROM RDB$GENERATORS WHERE COALESCE(RDB$SYSTEM_FLAG, 0) = 0 ' +
    'ORDER BY RDB$GENERATOR_NAME';
  SQL_INACTIVE_KEYS = 'SELECT TRIM(I.RDB$INDEX_NAME) FROM RDB$INDICES I INNER JOIN RDB$RELATION_CONSTRAINTS C ' +
    'ON C.RDB$INDEX_NAME = I.RDB$INDEX_NAME WHERE I.RDB$INDEX_INACTIVE = 1 ORDER BY I.RDB$INDEX_NAME';
  SQL_EXISTS = 'SELECT COUNT(*) FROM RDB$RELATIONS WHERE RDB$RELATION_NAME = :N';
  SLOT_COLUMNS = 1;
  SLOT_KEYS = 2;
  KIND_PK = 'PK';

function StartSnapshot(pConnection: TFDConnection): TFDTransaction;
begin
  Result := TFDTransaction.Create(nil);
  try
    Result.Connection := pConnection;
    Result.Options.ReadOnly := True;
    Result.Options.Isolation := xiSnapshot;
    Result.Options.AutoStart := False;
    Result.Options.AutoStop := False;
    Result.Options.AutoCommit := False;
    Result.Options.DisconnectAction := xdRollback;
    Result.StartTransaction;
  except
    Result.Free;
    raise;
  end;
end;

function NewQuery(pTransaction: TFDTransaction; const pSql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := pTransaction.Connection;
  Result.Transaction := pTransaction;
  Result.ResourceOptions.ParamCreate := pSql.Contains(':');
  Result.ResourceOptions.MacroCreate := False;
  Result.ResourceOptions.MacroExpand := False;
  Result.FetchOptions.Unidirectional := True;
  Result.SQL.Text := pSql;
end;

function FieldText(pField: TField): string;
var
  vHash: THashSHA2;
begin
  if pField.IsNull then
    Exit(NULL_MARK);
  if pField.IsBlob then
  begin
    vHash := THashSHA2.Create;
    vHash.Update(pField.AsBytes);
    Exit('B' + vHash.HashAsString);
  end;
  Result := 'V' + IntToStr(Length(pField.AsString)) + ':' + pField.AsString;
end;

{ count + digest of one table; pSpec = [[table], columns, keys] }
function TableData(pTransaction: TFDTransaction; const pSpec: TArray<TArray<string>>): TRgTableData;
var
  vQuery: TFDQuery;
  vCols: TArray<string>;
  vHashes: TList<string>;
  vRow: TStringBuilder;
  vHash: THashSHA2;
  vText: string;
  i: Integer;
begin
  Result := Default(TRgTableData);
  Result.Table := pSpec[0][0];
  SetLength(vCols, Length(pSpec[SLOT_COLUMNS]));
  for i := 0 to High(vCols) do
    vCols[i] := QuoteName(pSpec[SLOT_COLUMNS][i]);
  vText := 'SELECT ' + (if Length(vCols) = 0 then '1' else string.Join(', ', vCols)) + ' FROM ' + QuoteName(Result.Table);
  if Length(pSpec[SLOT_KEYS]) > 0 then
  begin
    SetLength(vCols, Length(pSpec[SLOT_KEYS]));
    for i := 0 to High(vCols) do
      vCols[i] := QuoteName(pSpec[SLOT_KEYS][i]);
    vText := vText + ' ORDER BY ' + string.Join(', ', vCols);
  end;
  vHashes := TList<string>.Create;
  try
    vRow := TStringBuilder.Create;
    vQuery := NewQuery(pTransaction, vText);
    try
      vQuery.Open;
      while not vQuery.Eof do
      begin
        vRow.Clear;
        for i := 0 to vQuery.FieldCount - 1 do
          vRow.Append(FieldText(vQuery.Fields[i])).Append(FIELD_SEP);
        vHashes.Add(THashSHA2.GetHashString(vRow.ToString));
        vQuery.Next;
      end;
      vQuery.Close;
    finally
      vQuery.Free;
      vRow.Free;
    end;
    Result.Rows := vHashes.Count;
    if Length(pSpec[SLOT_KEYS]) = 0 then
      vHashes.Sort(TStringComparer.Ordinal);
    vHash := THashSHA2.Create;
    for vText in vHashes do
      vHash.Update(vText);
    Result.Digest := vHash.HashAsString;
  finally
    vHashes.Free;
  end;
end;

function TableExists(pTransaction: TFDTransaction; const pTable: string): Boolean;
var
  vQuery: TFDQuery;
begin
  vQuery := NewQuery(pTransaction, SQL_EXISTS);
  try
    vQuery.ParamByName('N').AsString := pTable;
    vQuery.Open;
    Result := vQuery.Fields[0].AsInteger > 0;
    vQuery.Close;
  finally
    vQuery.Free;
  end;
end;

function FirstColumn(pTransaction: TFDTransaction; const pSql: string): TArray<string>;
var
  vQuery: TFDQuery;
begin
  Result := nil;
  vQuery := NewQuery(pTransaction, pSql);
  try
    vQuery.Open;
    while not vQuery.Eof do
    begin
      Result := Result + [Trim(vQuery.Fields[0].AsString)];
      vQuery.Next;
    end;
    vQuery.Close;
  finally
    vQuery.Free;
  end;
end;

{ GEN_ID(g, 0) reads the current value without changing it }
function SequenceValues(pTransaction: TFDTransaction): TArray<TRgSequenceValue>;
var
  vName: string;
  vValue: TRgSequenceValue;
  vQuery: TFDQuery;
begin
  Result := nil;
  for vName in FirstColumn(pTransaction, SQL_SEQUENCES) do
  begin
    vQuery := NewQuery(pTransaction, 'SELECT GEN_ID(' + QuoteName(vName) + ', 0) FROM RDB$DATABASE');
    try
      vQuery.Open;
      vValue.Name := vName;
      vValue.Value := vQuery.Fields[0].AsLargeInt;
      vQuery.Close;
    finally
      vQuery.Free;
    end;
    Result := Result + [vValue];
  end;
end;

function ReadSchema(pConnection: TFDConnection): TFbSchemaModel;
var
  vSources: TFbSchemaSources;
begin
  vSources := OpenFbSchemaSources(pConnection);
  try
    Result := ReadSchemaModel(vSources, 'live', '');
  finally
    FreeFbSchemaSources(vSources);
  end;
end;

function ReadDbFacts(pConnection: TFDConnection; const pTables: TArray<TArray<TArray<string>>>): TRgDbFacts;
var
  vTransaction: TFDTransaction;
  vSpec: TArray<TArray<string>>;
begin
  Result := Default(TRgDbFacts);
  Result.Schema := ReadSchema(pConnection);
  Result.Procedural := ReadProceduralObjects(pConnection, []);
  vTransaction := StartSnapshot(pConnection);
  try
    for vSpec in pTables do
      if TableExists(vTransaction, vSpec[0][0]) then
        Result.Data := Result.Data + [TableData(vTransaction, vSpec)];
    Result.Sequences := SequenceValues(vTransaction);
    Result.InactiveKeyIndices := FirstColumn(vTransaction, SQL_INACTIVE_KEYS);
  finally
    if vTransaction.Active then
      vTransaction.Rollback;
    vTransaction.Free;
  end;
end;

function StoredNames(const pColumns: TArray<TFbColumn>): TArray<string>;
var
  vCol: TFbColumn;
begin
  Result := nil;
  for vCol in pColumns do
    Result := Result + [vCol.ColumnName];
end;

function PkOf(const pModel: TFbSchemaModel; const pTable: string): TArray<string>;
var
  vCon: TFbConstraint;
begin
  Result := nil;
  for vCon in pModel.Constraints do
    if (vCon.TableName = pTable) and (vCon.Kind = KIND_PK) then
      Exit(vCon.Columns);
end;

function AllIn(const pNames, pIn: TArray<string>): Boolean;
var
  vName, vOther: string;
  vFound: Boolean;
begin
  Result := True;
  for vName in pNames do
  begin
    vFound := False;
    for vOther in pIn do
      vFound := vFound or (vOther = vName);
    Result := Result and vFound;
  end;
end;

{ per table of the load map: the columns both databases store (sorted), and the target key when the source has it all }
function DigestSpecs(const pLoads: TArray<TRgLoadEntry>; const pSource, pTarget: TFbSchemaModel): TArray<TArray<TArray<string>>>;
var
  vLoad: TRgLoadEntry;
  vSrc, vTgt, vBoth, vKeys: TArray<string>;
  vName: string;
begin
  Result := nil;
  for vLoad in pLoads do
  begin
    vSrc := StoredNames(TableColumns(pSource, vLoad.Table, False));
    vTgt := StoredNames(TableColumns(pTarget, vLoad.Table, False));
    vBoth := nil;
    for vName in vTgt do
      if AllIn([vName], vSrc) then
        vBoth := vBoth + [vName];
    TArray.Sort<string>(vBoth, TStringComparer.Ordinal);
    vKeys := PkOf(pTarget, vLoad.Table);
    if not AllIn(vKeys, vBoth) then
      vKeys := nil;
    Result := Result + [[[vLoad.Table], vBoth, vKeys]];
  end;
end;

function ReadPlanText(const pDir, pName: string): string;
begin
  Result := TEncoding.ASCII.GetString(TFile.ReadAllBytes(TPath.Combine(pDir, pName)));
end;

function RunRegenVerify(const pPlanDir, pSourceConnection, pTargetConnection: string): TRgVerifyResult;
var
  vSource, vTarget: TFDConnection;
  vSourceDb, vTargetDb: string;
  vLoads: TArray<TRgLoadEntry>;
  vSrcFacts, vTgtFacts: TRgDbFacts;
  vSpecs: TArray<TArray<TArray<string>>>;
  vLoad: TRgLoadEntry;
begin
  Result := Default(TRgVerifyResult);
  if not CheckPlanDir(pPlanDir, Result.PlanHash) then
    raise ERgVerifyError.CreateFmt('%s does not match the plan hash in its plan.json (a file was edited, or it is no ' +
      'plan directory): re-run repo regen-plan', [pPlanDir]);
  RequireFbConnectionSafe(pSourceConnection);
  RequireFbConnectionSafe(pTargetConnection);
  vLoads := ParseLoadMap(ReadPlanText(pPlanDir, RG_FILE_LOAD));
  vSource := OpenSourceConnection(pSourceConnection, vSourceDb);
  try
    vTarget := OpenSourceConnection(pTargetConnection, vTargetDb);
    try
      if SameText(ExpandFileName(vSourceDb), ExpandFileName(vTargetDb)) then
        raise ERgVerifyError.Create('--source and --target name the same database');
      vSrcFacts.Schema := ReadSchema(vSource);
      vTgtFacts.Schema := ReadSchema(vTarget);
      vSpecs := DigestSpecs(vLoads, vSrcFacts.Schema, vTgtFacts.Schema);
      vSrcFacts := ReadDbFacts(vSource, vSpecs);
      vTgtFacts := ReadDbFacts(vTarget, vSpecs);
    finally
      vTarget.Free;
    end;
  finally
    vSource.Free;
  end;
  for vLoad in vLoads do
    if vLoad.From = RG_FROM_SOURCE then
      Inc(Result.TablesCompared);
  Result.Items := VerifyAgainstPlan(ReadPlanText(pPlanDir, RG_FILE_FACTS), vLoads, vSrcFacts, vTgtFacts);
end;

end.
