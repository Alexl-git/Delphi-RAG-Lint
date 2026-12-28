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
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.RegenProc,
  DRagLint.FieldRepo.RegenPlan,
  DRagLint.FieldRepo.RegenVerify;

type
  /// <summary>Raised for a refused connection or an unusable plan directory.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoRegen.RunRepoRegenVerify (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.FieldRepo.RegenVerifyFb.RunRegenVerify (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERgVerifyError = class(Exception);

  /// <summary>The outcome of RunRegenVerify.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuildFb.pas) ?, declaration (DRagLint.FieldRepo.RegenVerifyFb.pas) ?, DRagLint.CLI.RepoRegen.PrintVerify (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.CLI.RepoRegen.RunRepoRegenVerify (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.FieldRepo.RegenVerifyFb.RunRegenVerify (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenBuildFb, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
/// <remarks>
/// A table that does not exist is left out of Data (verify reports it).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenVerifyFb.RunRegenVerify (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.RegenProcFb.ReadProceduralObjects, DRagLint.FieldRepo.RegenVerifyFb.FirstColumn, DRagLint.FieldRepo.RegenVerifyFb.ReadSchema, DRagLint.FieldRepo.RegenVerifyFb.SequenceValues, DRagLint.FieldRepo.RegenVerifyFb.StartSnapshot, DRagLint.FieldRepo.RegenVerifyFb.TableData, DRagLint.FieldRepo.RegenVerifyFb.TableExists</para>
/// <para>Returns: Default(TRgDbFacts)</para>
/// <para>Transaction: rolls back</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProcFb.ReadProceduralObjects"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerifyFb.FirstColumn"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerifyFb.ReadSchema"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerifyFb.SequenceValues"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerifyFb.StartSnapshot"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadDbFacts(pConnection: TFDConnection; const pTables: TArray<TArray<TArray<string>>>): TRgDbFacts;

/// <summary>What regen-plan reads from a source database: its live schema, its procedural extract and the row count
/// of every stored table.</summary>
/// <param name="pConnection">An open Firebird connection; only read (read-only SNAPSHOT transactions).</param>
/// <param name="pModel">The live schema model.</param>
/// <param name="pExtract">The procedural extract (DRagLint.FieldRepo.RegenProcFb.ReadProceduralObjects).</param>
/// <param name="pCounts">COUNT(*) of every persistent table.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.ReadSource (DRagLint.CLI.RepoRegen.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.ReadSource (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenPlan.RgTableCount, DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenProcFb.ReadProceduralObjects, DRagLint.FieldRepo.RegenVerifyFb.NewQuery, DRagLint.FieldRepo.RegenVerifyFb.ReadSchema, DRagLint.FieldRepo.RegenVerifyFb.StartSnapshot</para>
/// <para>Mutates: pModel (out), pExtract (out), pCounts (out)</para>
/// <para>Transaction: rolls back</para>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.RgTableCount"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProcFb.ReadProceduralObjects"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerifyFb.NewQuery"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerifyFb.ReadSchema"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReadSourceForPlan(pConnection: TFDConnection; out pModel: TFbSchemaModel; out pExtract: TRgExtract;
  out pCounts: TArray<TRgTableCount>);

/// <param name="pPlanDir"><!-- drag-lint:auto type -->const string</param>
/// <param name="pSourceConnection">FireDAC string of the source; DRagLint.Sql.FbConnString rules apply.</param>
/// <param name="pTargetConnection">FireDAC string of the target; the same rules apply.</param>
/// <returns>The findings.</returns>
/// <exception cref="ERgVerifyError">The plan directory does not match its plan hash (edited or stale), or source and
/// target name the same database.</exception>
/// <exception cref="EFbConnStringError">A connection string is refused.</exception>
/// <exception cref="EJSONException"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.RegenVerify.ParseLoadMap: 30-load.json is not a JSON object</exception>
/// <summary>repo regen-verify: checks a regenerated target against its plan and its source.</summary>/// <param name="pPlanDir">The plan directory regen-plan wrote.</param>
/// <remarks>
/// Read only on both databases. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoRegenVerify (DRagLint.CLI.RepoRegen.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Run (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.FbImport.OpenSourceConnection, DRagLint.FieldRepo.RegenPlan.CheckPlanDir, DRagLint.FieldRepo.RegenVerify.ParseLoadMap, DRagLint.FieldRepo.RegenVerify.VerifyAgainstPlan, DRagLint.FieldRepo.RegenVerifyFb.DigestSpecs, DRagLint.FieldRepo.RegenVerifyFb.ReadDbFacts, DRagLint.FieldRepo.RegenVerifyFb.ReadPlanText, DRagLint.FieldRepo.RegenVerifyFb.ReadSchema, DRagLint.Sql.FbConnString.RequireFbConnectionSafe, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExpandFileName, System.SysUtils.SameText/2</para>
/// <para>Returns: Default(TRgVerifyResult)</para>
/// <seealso cref="DRagLint.FieldRepo.FbImport.OpenSourceConnection"/>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.CheckPlanDir"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerify.ParseLoadMap"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerify.VerifyAgainstPlan"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerifyFb.DigestSpecs"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRegenVerify(const pPlanDir, pSourceConnection, pTargetConnection: string): TRgVerifyResult;

implementation

uses
  DRagLint.Sql.WideBind,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Stan.Option,
  DRagLint.Core.OutputEncoding,
  DRagLint.Sql.FbConnString,
  DRagLint.FieldRepo.FbImport,
  DRagLint.FieldRepo.RegenProcFb,
  DRagLint.FieldRepo.RegenSql;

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
  { the none record of the table, and the condition of the rows left out of count and digest }
  SLOT_NONE = 3;
  SLOT_LEFT_OUT = 4;
  KIND_PK = 'PK';
  RELKIND_PERSISTENT = 'persistent';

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
  VHash: THashSHA2;
begin
  if pField.IsNull then
    Exit(NULL_MARK);
  if pField.IsBlob then
  begin
    VHash := THashSHA2.Create;
    VHash.Update(pField.AsBytes);
    Exit('B' + VHash.HashAsString);
  end;
  Result := 'V' + IntToStr(Length(pField.AsString)) + ':' + pField.AsString;
end;

{ count of the rows a condition finds }
function RowsWhere(pTransaction: TFDTransaction; const pTable, pCondition: string): Int64;
var
  VQuery: TFDQuery;
begin
  VQuery := NewQuery(pTransaction, 'SELECT COUNT(*) FROM ' + QuoteName(pTable) + ' WHERE ' + pCondition);
  try
    VQuery.Open;
    Result := VQuery.Fields[0].AsLargeInt;
    VQuery.Close;
  finally
    VQuery.Free;
  end;
end;

{ count + digest of one table; pSpec = [[table], columns, keys, none record or '', rows left out or ''] }
function TableData(pTransaction: TFDTransaction; const pSpec: TArray<TArray<string>>): TRgTableData;
var
  VQuery: TFDQuery;
  VCols: TArray<string>;
  VHashes: TList<string>;
  VRow: TStringBuilder;
  VHash: THashSHA2;
  VText: string;
  i: Integer;
begin
  Result := Default(TRgTableData);
  Result.Table := pSpec[0][0];
  SetLength(VCols, Length(pSpec[SLOT_COLUMNS]));
  for i := 0 to High(VCols) do
    VCols[i] := QuoteName(pSpec[SLOT_COLUMNS][i]);
  if pSpec[SLOT_NONE][0] <> '' then
    Result.NoneRows := RowsWhere(pTransaction, Result.Table, pSpec[SLOT_NONE][0]);
  VText := 'SELECT ' + (if Length(VCols) = 0 then '1' else string.Join(', ', VCols)) + ' FROM ' + QuoteName(Result.Table);
  if pSpec[SLOT_LEFT_OUT][0] <> '' then
    VText := VText + ' WHERE NOT (' + pSpec[SLOT_LEFT_OUT][0] + ')';
  if Length(pSpec[SLOT_KEYS]) > 0 then
  begin
    SetLength(VCols, Length(pSpec[SLOT_KEYS]));
    for i := 0 to High(VCols) do
      VCols[i] := QuoteName(pSpec[SLOT_KEYS][i]);
    VText := VText + ' ORDER BY ' + string.Join(', ', VCols);
  end;
  VHashes := TList<string>.Create;
  try
    VRow := TStringBuilder.Create;
    VQuery := NewQuery(pTransaction, VText);
    try
      VQuery.Open;
      while not VQuery.Eof do
      begin
        VRow.Clear;
        for i := 0 to VQuery.FieldCount - 1 do
          VRow.Append(FieldText(VQuery.Fields[i])).Append(FIELD_SEP);
        VHashes.Add(THashSHA2.GetHashString(VRow.ToString));
        VQuery.Next;
      end;
      VQuery.Close;
    finally
      VQuery.Free;
      VRow.Free;
    end;
    Result.Rows := VHashes.Count;
    if Length(pSpec[SLOT_KEYS]) = 0 then
      VHashes.Sort(TStringComparer.Ordinal);
    VHash := THashSHA2.Create;
    for VText in VHashes do
      VHash.Update(VText);
    Result.Digest := VHash.HashAsString;
  finally
    VHashes.Free;
  end;
end;

function TableExists(pTransaction: TFDTransaction; const pTable: string): Boolean;
var
  VQuery: TFDQuery;
begin
  VQuery := NewQuery(pTransaction, SQL_EXISTS);
  try
    BindText(VQuery.ParamByName('N'), pTable);
    VQuery.Open;
    Result := VQuery.Fields[0].AsInteger > 0;
    VQuery.Close;
  finally
    VQuery.Free;
  end;
end;

function FirstColumn(pTransaction: TFDTransaction; const pSql: string): TArray<string>;
var
  VQuery: TFDQuery;
begin
  Result := nil;
  VQuery := NewQuery(pTransaction, pSql);
  try
    VQuery.Open;
    while not VQuery.Eof do
    begin
      Result := Result + [Trim(VQuery.Fields[0].AsString)];
      VQuery.Next;
    end;
    VQuery.Close;
  finally
    VQuery.Free;
  end;
end;

{ GEN_ID(g, 0) reads the current value without changing it }
function SequenceValues(pTransaction: TFDTransaction): TArray<TRgSequenceValue>;
var
  VName: string;
  VValue: TRgSequenceValue;
  VQuery: TFDQuery;
begin
  Result := nil;
  for VName in FirstColumn(pTransaction, SQL_SEQUENCES) do
  begin
    VQuery := NewQuery(pTransaction, 'SELECT GEN_ID(' + QuoteName(VName) + ', 0) FROM RDB$DATABASE');
    try
      VQuery.Open;
      VValue.Name := VName;
      VValue.Value := VQuery.Fields[0].AsLargeInt;
      VQuery.Close;
    finally
      VQuery.Free;
    end;
    Result := Result + [VValue];
  end;
end;

function ReadSchema(pConnection: TFDConnection): TFbSchemaModel;
var
  VSources: TFbSchemaSources;
begin
  VSources := OpenFbSchemaSources(pConnection);
  try
    Result := ReadSchemaModel(VSources, 'live', '');
  finally
    FreeFbSchemaSources(VSources);
  end;
end;

function ReadDbFacts(pConnection: TFDConnection; const pTables: TArray<TArray<TArray<string>>>): TRgDbFacts;
var
  VTransaction: TFDTransaction;
  VSpec: TArray<TArray<string>>;
begin
  Result := Default(TRgDbFacts);
  Result.Schema := ReadSchema(pConnection);
  Result.Procedural := ReadProceduralObjects(pConnection, []);
  VTransaction := StartSnapshot(pConnection);
  try
    for VSpec in pTables do
      if TableExists(VTransaction, VSpec[0][0]) then
        Result.Data := Result.Data + [TableData(VTransaction, VSpec)];
    Result.Sequences := SequenceValues(VTransaction);
    Result.InactiveKeyIndices := FirstColumn(VTransaction, SQL_INACTIVE_KEYS);
  finally
    if VTransaction.Active then
      VTransaction.Rollback;
    VTransaction.Free;
  end;
end;

procedure ReadSourceForPlan(pConnection: TFDConnection; out pModel: TFbSchemaModel; out pExtract: TRgExtract;
  out pCounts: TArray<TRgTableCount>);
var
  VTransaction: TFDTransaction;
  VTable: TFbTable;
  VQuery: TFDQuery;
begin
  pModel := ReadSchema(pConnection);
  pExtract := ReadProceduralObjects(pConnection, []);
  pCounts := nil;
  VTransaction := StartSnapshot(pConnection);
  try
    for VTable in pModel.Tables do
      if VTable.RelationKind = RELKIND_PERSISTENT then
      begin
        VQuery := NewQuery(VTransaction, 'SELECT COUNT(*) FROM ' + QuoteName(VTable.Name));
        try
          VQuery.Open;
          pCounts := pCounts + [RgTableCount(VTable.Name, VQuery.Fields[0].AsLargeInt)];
          VQuery.Close;
        finally
          VQuery.Free;
        end;
      end;
  finally
    if VTransaction.Active then
      VTransaction.Rollback;
    VTransaction.Free;
  end;
end;

function StoredNames(const pColumns: TArray<TFbColumn>): TArray<string>;
var
  VCol: TFbColumn;
begin
  Result := nil;
  for VCol in pColumns do
    Result := Result + [VCol.ColumnName];
end;

function PkOf(const pModel: TFbSchemaModel; const pTable: string): TArray<string>;
var
  VCon: TFbConstraint;
begin
  Result := nil;
  for VCon in pModel.Constraints do
    if (VCon.TableName = pTable) and (VCon.Kind = KIND_PK) then
      Exit(VCon.Columns);
end;

function AllIn(const pNames, pIn: TArray<string>): Boolean;
var
  VName, VOther: string;
  VFound: Boolean;
begin
  Result := True;
  for VName in pNames do
  begin
    VFound := False;
    for VOther in pIn do
      VFound := VFound or (VOther = VName);
    Result := Result and VFound;
  end;
end;

{ per table of the load map: the columns both databases store (sorted), and the target key when the source has it all }
function DigestSpecs(const pLoads: TArray<TRgLoadEntry>; const pSource, pTarget: TFbSchemaModel): TArray<TArray<TArray<string>>>;
var
  VLoad: TRgLoadEntry;
  VSrc, VTgt, VBoth, VKeys: TArray<string>;
  VName: string;
  VNone: string;
begin
  Result := nil;
  for VLoad in pLoads do
  begin
    VSrc := StoredNames(TableColumns(pSource, VLoad.Table, False));
    VTgt := StoredNames(TableColumns(pTarget, VLoad.Table, False));
    VBoth := nil;
    for VName in VTgt do
      if AllIn([VName], VSrc) then
        VBoth := VBoth + [VName];
    TArray.Sort<string>(VBoth, TStringComparer.Ordinal);
    VKeys := PkOf(pTarget, VLoad.Table);
    if not AllIn(VKeys, VBoth) then
      VKeys := nil;
    { the source is asked for its none record only when it can have one }
    VNone := if (VLoad.NoneKey <> '') and (VKeys <> nil) and (VLoad.From = RG_FROM_SOURCE) then VLoad.NoneKey else '';
    Result := Result + [[[VLoad.Table], VBoth, VKeys, [VNone], ['']]];
  end;
end;

{ the same for the target: its none record is counted, and left out of count and digest when the source has none }
function TargetSpecs(const pSpecs: TArray<TArray<TArray<string>>>; const pLoads: TArray<TRgLoadEntry>;
  const pSource: TRgDbFacts): TArray<TArray<TArray<string>>>;
begin
  SetLength(Result, Length(pSpecs));
  for var i: Integer := 0 to High(pSpecs) do
  begin
    var VKey: string := pLoads[i].NoneKey;
    var VOwn: string := VKey;
    for var VData: TRgTableData in pSource.Data do
      if (VData.Table = pLoads[i].Table) and (VData.NoneRows > 0) then
        VOwn := '';
    Result[i] := [pSpecs[i][0], pSpecs[i][SLOT_COLUMNS], pSpecs[i][SLOT_KEYS], [VKey], [VOwn]];
  end;
end;

function ReadPlanText(const pDir, pName: string): string;
begin
  Result := TextOfScript(TFile.ReadAllBytes(TPath.Combine(pDir, pName)));
end;

function RunRegenVerify(const pPlanDir, pSourceConnection, pTargetConnection: string): TRgVerifyResult;
var
  VSource, VTarget: TFDConnection;
  VSourceDb, VTargetDb: string;
  VLoads: TArray<TRgLoadEntry>;
  VSrcFacts, VTgtFacts: TRgDbFacts;
  VSpecs: TArray<TArray<TArray<string>>>;
  VLoad: TRgLoadEntry;
begin
  Result := Default(TRgVerifyResult);
  if not CheckPlanDir(pPlanDir, Result.PlanHash) then
    raise ERgVerifyError.CreateFmt('%s does not match the plan hash in its plan.json (a file was edited, or it is no ' +
      'plan directory): re-run repo regen-plan', [pPlanDir]);
  RequireFbConnectionSafe(pSourceConnection);
  RequireFbConnectionSafe(pTargetConnection);
  VLoads := ParseLoadMap(ReadPlanText(pPlanDir, RG_FILE_LOAD));
  VSource := OpenSourceConnection(pSourceConnection, VSourceDb);
  try
    VTarget := OpenSourceConnection(pTargetConnection, VTargetDb);
    try
      if SameText(ExpandFileName(VSourceDb), ExpandFileName(VTargetDb)) then
        raise ERgVerifyError.Create('--source and --target name the same database');
      VSrcFacts.Schema := ReadSchema(VSource);
      VTgtFacts.Schema := ReadSchema(VTarget);
      VSpecs := DigestSpecs(VLoads, VSrcFacts.Schema, VTgtFacts.Schema);
      VSrcFacts := ReadDbFacts(VSource, VSpecs);
      VTgtFacts := ReadDbFacts(VTarget, TargetSpecs(VSpecs, VLoads, VSrcFacts));
    finally
      VTarget.Free;
    end;
  finally
    VSource.Free;
  end;
  for VLoad in VLoads do
    if VLoad.From = RG_FROM_SOURCE then
      Inc(Result.TablesCompared);
  Result.Items := VerifyAgainstPlan(ReadPlanText(pPlanDir, RG_FILE_FACTS), VLoads, VSrcFacts, VTgtFacts);
end;

end.
