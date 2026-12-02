unit DRagLint.FieldRepo.RegenVerify;

{ drag-lint 1.64 -- lane RG-A, RG-VERIFY (SPEC-db-regeneration section 6 and 5.7 / 5.8): the pure half of
  regen-verify. What was read from the source and from the regenerated target (DRagLint.FieldRepo.RegenVerifyFb)
  is compared here against the plan: the target schema must equal the plan's schema.facts, the procedural objects
  must equal the source's, every table loaded from the source must hold the same rows (count and content digest),
  every sequence must be at least the source's value, and no key index may be inactive. Also the --for-swap backup
  rule and the swap card. No database is touched here. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.RegenProc,
  DRagLint.FieldRepo.BackupManifest;

type
  /// <summary>Which check a verify finding comes from (spec 6.1 - 6.6).</summary>
  TRgVerifyKind = (rvkSchema, rvkProcedural, rvkRows, rvkContent, rvkGenerator, rvkConstraint);

  /// <summary>One difference regen-verify found.</summary>
  TRgVerifyItem = record
    /// <summary>The check.</summary>
    Kind: TRgVerifyKind;
    /// <summary>What it is about (a facts key, a table, a sequence, an index).</summary>
    Key: string;
    /// <summary>Expected / found, or the procedural difference line.</summary>
    Detail: string;
  end;

  /// <summary>Row count and content digest of one table.</summary>
  TRgTableData = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>Rows read.</summary>
    Rows: Int64;
    /// <summary>SHA-256 over the row hashes (PK order, or sorted when the table has no key); '' = not read.</summary>
    Digest: string;
  end;

  /// <summary>The current value of one sequence.</summary>
  TRgSequenceValue = record
    /// <summary>Sequence name.</summary>
    Name: string;
    /// <summary>Current value.</summary>
    Value: Int64;
  end;

  /// <summary>Everything regen-verify reads from one database.</summary>
  TRgDbFacts = record
    /// <summary>Live schema model.</summary>
    Schema: TFbSchemaModel;
    /// <summary>Procedural extract.</summary>
    Procedural: TRgExtract;
    /// <summary>Per-table counts and digests (tables of the load map).</summary>
    Data: TArray<TRgTableData>;
    /// <summary>Current sequence values.</summary>
    Sequences: TArray<TRgSequenceValue>;
    /// <summary>Indices backing a PK / UNIQUE / FK that are INACTIVE.</summary>
    InactiveKeyIndices: TArray<string>;
  end;

  /// <summary>One table of the plan's load map, as regen-verify needs it.</summary>
  TRgLoadEntry = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>source, seed or empty.</summary>
    From: string;
  end;

/// <summary>The tables of a 30-load.json and where each is loaded from.</summary>
/// <param name="pJson">The file text.</param>
/// <returns>Entries in file order.</returns>
/// <exception cref="EJSONException">The text is no JSON object with a "tables" array.</exception>
function ParseLoadMap(const pJson: string): TArray<TRgLoadEntry>;

/// <summary>Compares two schema.facts texts (key TAB value lines).</summary>
/// <param name="pExpected">The plan's facts.</param>
/// <param name="pActual">The facts of the target as read.</param>
/// <returns>One rvkSchema item per key that is missing, extra or different; sorted by key.</returns>
function CompareSchemaFacts(const pExpected, pActual: string): TArray<TRgVerifyItem>;

/// <summary>The whole comparison of spec section 6.</summary>
/// <param name="pExpectedFacts">The plan's schema.facts text.</param>
/// <param name="pLoads">The plan's load map.</param>
/// <param name="pSource">What was read from the source.</param>
/// <param name="pTarget">What was read from the target (Schema is compared through SchemaFactsText).</param>
/// <returns>Every finding; empty = the target equals the plan.</returns>
/// <remarks>Rows / content: a table loaded from the source must match the source's count and digest; one that starts
/// empty must hold no row; a seed table is not compared (its CSV is the authority, checked by regen-build). Sequences:
/// each source sequence must exist in the target with a value at least the source's.</remarks>
function VerifyAgainstPlan(const pExpectedFacts: string; const pLoads: TArray<TRgLoadEntry>;
  const pSource, pTarget: TRgDbFacts): TArray<TRgVerifyItem>;

/// <summary>One report line: the check word, the key and the detail.</summary>
/// <param name="pItem">The finding.</param>
/// <returns>E.g. "content ORD: digest differs (source 1a2b..., target 9f8e...)".</returns>
function VerifyItemText(const pItem: TRgVerifyItem): string;

/// <summary>Spec 5.7: is there a verified backup of the source taken after its last write?</summary>
/// <param name="pEntries">The backup manifest (DRagLint.FieldRepo.BackupManifest.ReadBackupManifest).</param>
/// <param name="pDatabase">The source database file as the manifest records it.</param>
/// <param name="pLastWriteUtc">The source file's last write time (UTC).</param>
/// <returns>True when an entry for pDatabase (same text, any case) is verified (quick, full or remote) and was created
/// after pLastWriteUtc.</returns>
function BackupCoversSource(const pEntries: TArray<TFrBackupEntry>; const pDatabase: string;
  pLastWriteUtc: TDateTime): Boolean;

/// <summary>Spec 5.8: the owner's swap card -- exact steps, never run by drag-lint.</summary>
/// <param name="pSourceFile">The source database file.</param>
/// <param name="pTargetFile">The regenerated file.</param>
/// <param name="pStamp">Time stamp for the kept old file name (yyyymmdd-hhnn).</param>
/// <returns>The lines.</returns>
function SwapCard(const pSourceFile, pTargetFile, pStamp: string): TArray<string>;

implementation

uses
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.FieldRepo.RegenPlan;

const
  KIND_WORDS: array[TRgVerifyKind] of string = ('schema', 'procedural', 'rows', 'content', 'generator', 'constraint');
  DIGEST_SHOWN = 12;

function ParseLoadMap(const pJson: string): TArray<TRgLoadEntry>;
var
  vRoot: TJSONValue;
  vTables: TJSONArray;
  vItem: TJSONValue;
  vEntry: TRgLoadEntry;
begin
  Result := nil;
  vRoot := TJSONObject.ParseJSONValue(pJson);
  try
    if not (vRoot is TJSONObject) then
      raise EJSONException.Create('30-load.json is not a JSON object');
    vTables := TJSONObject(vRoot).GetValue<TJSONArray>('tables');
    for vItem in vTables do
    begin
      vEntry.Table := vItem.GetValue<string>('table');
      vEntry.From := vItem.GetValue<string>('from');
      Result := Result + [vEntry];
    end;
  finally
    vRoot.Free;
  end;
end;

function FactLines(const pText: string): TDictionary<string, string>;
var
  vLine: string;
  vAt: Integer;
begin
  Result := TDictionary<string, string>.Create;
  for vLine in pText.Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty) do
  begin
    vAt := Pos(#9, vLine);
    if vAt > 0 then
      Result.AddOrSetValue(Copy(vLine, 1, vAt - 1), Copy(vLine, vAt + 1, MaxInt))
    else
      Result.AddOrSetValue(vLine, '');
  end;
end;

function Item(pKind: TRgVerifyKind; const pKey, pDetail: string): TRgVerifyItem;
begin
  Result.Kind := pKind;
  Result.Key := pKey;
  Result.Detail := pDetail;
end;

function CompareSchemaFacts(const pExpected, pActual: string): TArray<TRgVerifyItem>;
var
  vExpected, vActual: TDictionary<string, string>;
  vKeys: TStringList;
  vKey, vLeft, vRight: string;
begin
  Result := nil;
  vExpected := FactLines(pExpected);
  vActual := FactLines(pActual);
  vKeys := TStringList.Create;
  try
    vKeys.Sorted := True;
    vKeys.Duplicates := dupIgnore;
    vKeys.CaseSensitive := True;
    for vKey in vExpected.Keys do
      vKeys.Add(vKey);
    for vKey in vActual.Keys do
      vKeys.Add(vKey);
    for vKey in vKeys do
    begin
      if not vExpected.TryGetValue(vKey, vLeft) then
        Result := Result + [Item(rvkSchema, vKey, 'EXTRA in the target: ' + vActual[vKey])]
      else if not vActual.TryGetValue(vKey, vRight) then
        Result := Result + [Item(rvkSchema, vKey, 'MISSING in the target (plan: ' + vLeft + ')')]
      else if vLeft <> vRight then
        Result := Result + [Item(rvkSchema, vKey, 'plan: ' + vLeft + ' | target: ' + vRight)];
    end;
  finally
    vKeys.Free;
    vActual.Free;
    vExpected.Free;
  end;
end;

function FindData(const pFacts: TRgDbFacts; const pTable: string; out pData: TRgTableData): Boolean;
var
  vData: TRgTableData;
begin
  for vData in pFacts.Data do
    if vData.Table = pTable then
    begin
      pData := vData;
      Exit(True);
    end;
  pData := Default(TRgTableData);
  Result := False;
end;

function Short(const pDigest: string): string;
begin
  Result := Copy(pDigest, 1, DIGEST_SHOWN);
end;

function DataItems(const pLoads: TArray<TRgLoadEntry>; const pSource, pTarget: TRgDbFacts): TArray<TRgVerifyItem>;
var
  vLoad: TRgLoadEntry;
  vSrc, vTgt: TRgTableData;
begin
  Result := nil;
  for vLoad in pLoads do
  begin
    if vLoad.From = RG_FROM_SEED then
      Continue;
    if not FindData(pTarget, vLoad.Table, vTgt) then
    begin
      Result := Result + [Item(rvkRows, vLoad.Table, 'not read from the target')];
      Continue;
    end;
    if vLoad.From = RG_FROM_EMPTY then
    begin
      if vTgt.Rows <> 0 then
        Result := Result + [Item(rvkRows, vLoad.Table, Format('should start empty, holds %d rows', [vTgt.Rows]))];
      Continue;
    end;
    if not FindData(pSource, vLoad.Table, vSrc) then
      Result := Result + [Item(rvkRows, vLoad.Table, 'not read from the source')]
    else if vSrc.Rows <> vTgt.Rows then
      Result := Result + [Item(rvkRows, vLoad.Table, Format('source %d rows, target %d rows', [vSrc.Rows, vTgt.Rows]))]
    else if vSrc.Digest <> vTgt.Digest then
      Result := Result + [Item(rvkContent, vLoad.Table, Format('digest differs (source %s, target %s)', [Short(vSrc.Digest),
        Short(vTgt.Digest)]))];
  end;
end;

function SequenceItems(const pSource, pTarget: TRgDbFacts): TArray<TRgVerifyItem>;
var
  vSrc, vTgt: TRgSequenceValue;
  vFound: Boolean;
begin
  Result := nil;
  for vSrc in pSource.Sequences do
  begin
    vFound := False;
    for vTgt in pTarget.Sequences do
      if vTgt.Name = vSrc.Name then
      begin
        vFound := True;
        if vTgt.Value < vSrc.Value then
          Result := Result + [Item(rvkGenerator, vSrc.Name, Format('target %d is below the source %d', [vTgt.Value, vSrc.Value]))];
      end;
    if not vFound then
      Result := Result + [Item(rvkGenerator, vSrc.Name, 'missing in the target')];
  end;
end;

function VerifyAgainstPlan(const pExpectedFacts: string; const pLoads: TArray<TRgLoadEntry>;
  const pSource, pTarget: TRgDbFacts): TArray<TRgVerifyItem>;
var
  vDiff: TRgDifference;
  vName: string;
begin
  Result := CompareSchemaFacts(pExpectedFacts, SchemaFactsText(pTarget.Schema));
  for vDiff in CompareExtracts(pSource.Procedural, pTarget.Procedural) do
    Result := Result + [Item(rvkProcedural, vDiff.Key, DifferenceText(vDiff))];
  Result := Result + DataItems(pLoads, pSource, pTarget) + SequenceItems(pSource, pTarget);
  for vName in pTarget.InactiveKeyIndices do
    Result := Result + [Item(rvkConstraint, vName, 'the index of a key constraint is INACTIVE')];
end;

function VerifyItemText(const pItem: TRgVerifyItem): string;
begin
  Result := KIND_WORDS[pItem.Kind] + ' ' + pItem.Key + ': ' + pItem.Detail;
end;

function BackupCoversSource(const pEntries: TArray<TFrBackupEntry>; const pDatabase: string;
  pLastWriteUtc: TDateTime): Boolean;
var
  vEntry: TFrBackupEntry;
begin
  Result := False;
  for vEntry in pEntries do
    if SameText(vEntry.Database, pDatabase) and (vEntry.Verified <> fbvFailed) and (vEntry.CreatedUtc > pLastWriteUtc) then
      Exit(True);
end;

function SwapCard(const pSourceFile, pTargetFile, pStamp: string): TArray<string>;
var
  vKept: string;
begin
  vKept := ChangeFileExt(pSourceFile, '') + '.pre-regen-' + pStamp + ExtractFileExt(pSourceFile);
  Result := ['SWAP CARD (owner steps, spec 5.8; drag-lint runs none of them)',
    '1. Stop the application server and every client.',
    '2. gfix -shut full -force 0 "' + pSourceFile + '"',
    '3. Final delta check: run repo regen-verify again with the shut-down source; any rows or content finding = rebuild.',
    '4. ren "' + pSourceFile + '" "' + ExtractFileName(vKept) + '"',
    '5. ren "' + pTargetFile + '" "' + ExtractFileName(pSourceFile) + '"   (move it first when it is in another folder)',
    '6. gfix -online "' + pSourceFile + '"',
    '7. Start the server, run the smoke card.',
    'ROLLBACK before any write to the new file: the two renames back. After writes: restore the verified backup.'];
end;

end.
