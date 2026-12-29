unit DRagLint.FieldRepo.RegenVerify;

{ drag-lint 1.64 -- lane RG-A, RG-VERIFY (SPEC-db-regeneration section 6 and 5.7 / 5.8): the pure half of
  regen-verify. What was read from the source and from the regenerated target (DRagLint.FieldRepo.RegenVerifyFb)
  is compared here against the plan: the target schema must equal the plan's schema.facts, the procedural objects
  must equal the source's, every table loaded from the source must hold the same rows (count and content digest),
  every sequence must be at least the source's value, and no key index may be inactive. Also the --for-swap backup
  rule and the swap card. No database is touched here. }

interface

uses
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.RegenProc,
  DRagLint.FieldRepo.BackupManifest;

type
  /// <summary>Which check a verify finding comes from (spec 6.1 - 6.6).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerify.Item (DRagLint.FieldRepo.RegenVerify.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgVerifyKind = (rvkSchema, rvkProcedural, rvkRows, rvkContent, rvkGenerator, rvkConstraint);

  /// <summary>One difference regen-verify found.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.CLI.RepoRegen.PrintVerify (DRagLint.CLI.RepoRegen.pas), DRagLint.FieldRepo.RegenVerify.CompareSchemaFacts (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerify.DataItems (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerify.Item (DRagLint.FieldRepo.RegenVerify.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenVerify, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgVerifyItem = record
    /// <summary>The check.</summary>
    Kind: TRgVerifyKind;
    /// <summary>What it is about (a facts key, a table, a sequence, an index).</summary>
    Key: string;
    /// <summary>Expected / found, or the procedural difference line.</summary>
    Detail: string;
  end;

  /// <summary>Row count and content digest of one table.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenVerify.pas) ?, DRagLint.FieldRepo.RegenVerify.DataItems (DRagLint.FieldRepo.RegenVerify.pas) ?, DRagLint.FieldRepo.RegenVerify.FindData (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerifyFb.TableData (DRagLint.FieldRepo.RegenVerifyFb.pas), DRagLint.FieldRepo.RegenVerifyFb.TargetSpecs (DRagLint.FieldRepo.RegenVerifyFb.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenVerify, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgTableData = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>Rows read.</summary>
    Rows: Int64;
    /// <summary>2.9: rows that are the none record of the table (Rows and Digest leave it out when only the target has
    /// it); 0 when the table has none or was not asked.</summary>
    NoneRows: Int64;
    /// <summary>SHA-256 over the row hashes (PK order, or sorted when the table has no key); '' = not read.</summary>
    Digest: string;
  end;

  /// <summary>The current value of one sequence.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerify.SequenceItems (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerifyFb.SequenceValues (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenVerify, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgSequenceValue = record
    /// <summary>Sequence name.</summary>
    Name: string;
    /// <summary>Current value.</summary>
    Value: Int64;
  end;

  /// <summary>Everything regen-verify reads from one database.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenVerify.pas) ?, DRagLint.FieldRepo.RegenVerify.DataItems (DRagLint.FieldRepo.RegenVerify.pas) ?, DRagLint.FieldRepo.RegenVerify.FindData (DRagLint.FieldRepo.RegenVerify.pas) ?, DRagLint.FieldRepo.RegenVerify.SequenceItems (DRagLint.FieldRepo.RegenVerify.pas) ?, DRagLint.FieldRepo.RegenVerifyFb.ReadDbFacts (DRagLint.FieldRepo.RegenVerifyFb.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenVerify, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerify.DataItems (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerify.ParseLoadMap (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerify.VerifyAgainstPlan (DRagLint.FieldRepo.RegenVerify.pas), DRagLint.FieldRepo.RegenVerifyFb.DigestSpecs (DRagLint.FieldRepo.RegenVerifyFb.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenVerify, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgLoadEntry = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>source, seed or empty.</summary>
    From: string;
    /// <summary>2.9: the condition that finds the none record of the table; '' = the plan writes none.</summary>
    NoneKey: string;
  end;

/// <summary>The tables of a 30-load.json and where each is loaded from.</summary>
/// <param name="pJson">The file text.</param>
/// <returns>Entries in file order.</returns>
/// <exception cref="EJSONException">The text is no JSON object with a "tables" array.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenVerifyFb.RunRegenVerify (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
/// <para>Calls: System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONArray.TEnumerator.GetCurrent, System.JSON.TJSONArray.TEnumerator.MoveNext, System.JSON.TJSONValue.GetValue/1, System.JSON.TJSONValue.GetValue/2, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Exception.Create/1, TJSONObject</para>
/// <seealso cref="System.JSON.TJSONArray.GetEnumerator"/>
/// <seealso cref="System.JSON.TJSONArray.TEnumerator.GetCurrent"/>
/// <seealso cref="System.JSON.TJSONArray.TEnumerator.MoveNext"/>
/// <seealso cref="System.JSON.TJSONValue.GetValue"/>
/// <seealso cref="System.JSON.TJSONValue.ParseJSONValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseLoadMap(const pJson: string): TArray<TRgLoadEntry>;

/// <summary>Compares two schema.facts texts (key TAB value lines).</summary>
/// <param name="pExpected">The plan's facts.</param>
/// <param name="pActual">The facts of the target as read.</param>
/// <returns>One rvkSchema item per key that is missing, extra or different; sorted by key.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenVerify.VerifyAgainstPlan (DRagLint.FieldRepo.RegenVerify.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenVerify.FactLines, DRagLint.FieldRepo.RegenVerify.Item, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStringList.SetCaseSensitive, System.Classes.TStringList.SetSorted, System.Classes.TStrings.GetEnumerator, System.Classes.TStringsEnumerator.GetCurrent, System.Classes.TStringsEnumerator.MoveNext, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TDictionary.TKeyCollection.GetEnumerator, System.Generics.Collections.TDictionary.TKeyEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TKeyEnumerator.MoveNext, System.Generics.Collections.TDictionary.TryGetValue</para>
/// <seealso cref="DRagLint.FieldRepo.RegenVerify.FactLines"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerify.Item"/>
/// <seealso cref="System.Classes.TStringList.Add"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <seealso cref="System.Classes.TStringList.SetCaseSensitive"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CompareSchemaFacts(const pExpected, pActual: string): TArray<TRgVerifyItem>;

/// <summary>The whole comparison of spec section 6.</summary>
/// <param name="pExpectedFacts">The plan's schema.facts text.</param>
/// <param name="pLoads">The plan's load map.</param>
/// <param name="pSource">What was read from the source.</param>
/// <param name="pTarget">What was read from the target (Schema is compared through SchemaFactsText).</param>
/// <returns>Every finding; empty = the target equals the plan.</returns>
/// <remarks>
/// Rows / content: a table loaded from the source must match the source's count and digest; one that starts
/// empty must hold no row; a seed table is not compared (its CSV is the authority, checked by regen-build). Sequences:
/// each source sequence must exist in the target with a value at least the source's.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenVerifyFb.RunRegenVerify (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenPlan.SchemaFactsText, DRagLint.FieldRepo.RegenProc.CompareExtracts, DRagLint.FieldRepo.RegenProc.DifferenceText, DRagLint.FieldRepo.RegenVerify.CompareSchemaFacts, DRagLint.FieldRepo.RegenVerify.DataItems, DRagLint.FieldRepo.RegenVerify.Item, DRagLint.FieldRepo.RegenVerify.SequenceItems</para>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.SchemaFactsText"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.CompareExtracts"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.DifferenceText"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerify.CompareSchemaFacts"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerify.DataItems"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function VerifyAgainstPlan(const pExpectedFacts: string; const pLoads: TArray<TRgLoadEntry>;
  const pSource, pTarget: TRgDbFacts): TArray<TRgVerifyItem>;

/// <summary>One report line: the check word, the key and the detail.</summary>
/// <param name="pItem">The finding.</param>
/// <returns>E.g. "content ORD: digest differs (source 1a2b..., target 9f8e...)".</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.PrintVerify (DRagLint.CLI.RepoRegen.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Run (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Returns: KIND_WORDS[pItem.Kind] + ' ' + pItem.Key + ': ' + pItem.Detail</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function VerifyItemText(const pItem: TRgVerifyItem): string;

/// <summary>Spec 5.7: is there a verified backup of the source taken after its last write?</summary>
/// <param name="pEntries">The backup manifest (DRagLint.FieldRepo.BackupManifest.ReadBackupManifest).</param>
/// <param name="pDatabase">The source database file as the manifest records it.</param>
/// <param name="pLastWriteUtc">The source file's last write time (UTC).</param>
/// <returns>True when an entry for pDatabase (same text, any case) is verified (quick, full or remote) and was created
/// after pLastWriteUtc.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.SwapRuleHolds (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: False; True</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BackupCoversSource(const pEntries: TArray<TFrBackupEntry>; const pDatabase: string;
  pLastWriteUtc: TDateTime): Boolean;

/// <summary>Spec 5.8: the owner's swap card -- exact steps, never run by drag-lint.</summary>
/// <param name="pSourceFile">The source database file.</param>
/// <param name="pTargetFile">The regenerated file.</param>
/// <param name="pStamp">Time stamp for the kept old file name (yyyymmdd-hhnn).</param>
/// <returns>The lines.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.PrintVerify (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileExt, System.SysUtils.ExtractFileName</para>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SwapCard(const pSourceFile, pTargetFile, pStamp: string): TArray<string>;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  DRagLint.FieldRepo.RegenPlan;

const
  KIND_WORDS: array[TRgVerifyKind] of string = ('schema', 'procedural', 'rows', 'content', 'generator', 'constraint');
  DIGEST_SHOWN = 12;

function ParseLoadMap(const pJson: string): TArray<TRgLoadEntry>;
var
  VRoot: TJSONValue;
  VTables: TJSONArray;
  VItem: TJSONValue;
  VEntry: TRgLoadEntry;
begin
  Result := nil;
  VRoot := TJSONObject.ParseJSONValue(pJson);
  try
    if VRoot is not TJSONObject then
      raise EJSONException.Create('30-load.json is not a JSON object');
    VTables := TJSONObject(VRoot).GetValue<TJSONArray>('tables');
    for VItem in VTables do
    begin
      VEntry.Table := VItem.GetValue<string>('table');
      VEntry.From := VItem.GetValue<string>('from');
      VEntry.NoneKey := VItem.GetValue<string>('none_key', '');
      Result := Result + [VEntry];
    end;
  finally
    VRoot.Free;
  end;
end;

function FactLines(const pText: string): TDictionary<string, string>;
var
  VLine: string;
  VAt: Integer;
begin
  Result := TDictionary<string, string>.Create;
  for VLine in pText.Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty) do
  begin
    VAt := Pos(#9, VLine);
    if VAt > 0 then
      Result.AddOrSetValue(Copy(VLine, 1, VAt - 1), Copy(VLine, VAt + 1, MaxInt))
    else
      Result.AddOrSetValue(VLine, '');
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
  VExpected, VActual: TDictionary<string, string>;
  VKeys: TStringList;
  VKey, VLeft, VRight: string;
begin
  Result := nil;
  VExpected := FactLines(pExpected);
  VActual := FactLines(pActual);
  VKeys := TStringList.Create;
  try
    VKeys.Sorted := True;
    VKeys.Duplicates := dupIgnore;
    VKeys.CaseSensitive := True;
    for VKey in VExpected.Keys do
      VKeys.Add(VKey);
    for VKey in VActual.Keys do
      VKeys.Add(VKey);
    for VKey in VKeys do
    begin
      if not VExpected.TryGetValue(VKey, VLeft) then
        Result := Result + [Item(rvkSchema, VKey, 'EXTRA in the target: ' + VActual[VKey])]
      else if not VActual.TryGetValue(VKey, VRight) then
        Result := Result + [Item(rvkSchema, VKey, 'MISSING in the target (plan: ' + VLeft + ')')]
      else if VLeft <> VRight then
        Result := Result + [Item(rvkSchema, VKey, 'plan: ' + VLeft + ' | target: ' + VRight)];
    end;
  finally
    VKeys.Free;
    VActual.Free;
    VExpected.Free;
  end;
end;

function FindData(const pFacts: TRgDbFacts; const pTable: string; out pData: TRgTableData): Boolean;
var
  VData: TRgTableData;
begin
  for VData in pFacts.Data do
    if VData.Table = pTable then
    begin
      pData := VData;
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
  VLoad: TRgLoadEntry;
  VSrc, VTgt: TRgTableData;
begin
  Result := nil;
  for VLoad in pLoads do
  begin
    if (VLoad.NoneKey <> '') and FindData(pTarget, VLoad.Table, VTgt) and (VTgt.NoneRows <> 1) then
      Result := Result + [Item(rvkRows, VLoad.Table, Format('the none record (%s) is missing in the target', [VLoad.NoneKey]))];
    if VLoad.From = RG_FROM_SEED then
      Continue;
    if not FindData(pTarget, VLoad.Table, VTgt) then
    begin
      Result := Result + [Item(rvkRows, VLoad.Table, 'not read from the target')];
      Continue;
    end;
    if VLoad.From = RG_FROM_EMPTY then
    begin
      if VTgt.Rows <> 0 then
        Result := Result + [Item(rvkRows, VLoad.Table, Format('should start empty, holds %d rows', [VTgt.Rows]))];
      Continue;
    end;
    if not FindData(pSource, VLoad.Table, VSrc) then
      Result := Result + [Item(rvkRows, VLoad.Table, 'not read from the source')]
    else if VSrc.Rows <> VTgt.Rows then
      Result := Result + [Item(rvkRows, VLoad.Table, Format('source %d rows, target %d rows', [VSrc.Rows, VTgt.Rows]))]
    else if VSrc.Digest <> VTgt.Digest then
      Result := Result + [Item(rvkContent, VLoad.Table, Format('digest differs (source %s, target %s)', [Short(VSrc.Digest),
        Short(VTgt.Digest)]))];
  end;
end;

function SequenceItems(const pSource, pTarget: TRgDbFacts): TArray<TRgVerifyItem>;
var
  VSrc, VTgt: TRgSequenceValue;
  VFound: Boolean;
begin
  Result := nil;
  for VSrc in pSource.Sequences do
  begin
    VFound := False;
    for VTgt in pTarget.Sequences do
      if VTgt.Name = VSrc.Name then
      begin
        VFound := True;
        if VTgt.Value < VSrc.Value then
          Result := Result + [Item(rvkGenerator, VSrc.Name, Format('target %d is below the source %d', [VTgt.Value, VSrc.Value]))];
      end;
    if not VFound then
      Result := Result + [Item(rvkGenerator, VSrc.Name, 'missing in the target')];
  end;
end;

function VerifyAgainstPlan(const pExpectedFacts: string; const pLoads: TArray<TRgLoadEntry>;
  const pSource, pTarget: TRgDbFacts): TArray<TRgVerifyItem>;
var
  VDiff: TRgDifference;
  VName: string;
begin
  Result := CompareSchemaFacts(pExpectedFacts, SchemaFactsText(pTarget.Schema));
  for VDiff in CompareExtracts(pSource.Procedural, pTarget.Procedural) do
    Result := Result + [Item(rvkProcedural, VDiff.Key, DifferenceText(VDiff))];
  Result := Result + DataItems(pLoads, pSource, pTarget) + SequenceItems(pSource, pTarget);
  for VName in pTarget.InactiveKeyIndices do
    Result := Result + [Item(rvkConstraint, VName, 'the index of a key constraint is INACTIVE')];
end;

function VerifyItemText(const pItem: TRgVerifyItem): string;
begin
  Result := KIND_WORDS[pItem.Kind] + ' ' + pItem.Key + ': ' + pItem.Detail;
end;

function BackupCoversSource(const pEntries: TArray<TFrBackupEntry>; const pDatabase: string;
  pLastWriteUtc: TDateTime): Boolean;
var
  VEntry: TFrBackupEntry;
begin
  Result := False;
  for VEntry in pEntries do
    if SameText(VEntry.Database, pDatabase) and (VEntry.Verified <> fbvFailed) and (VEntry.CreatedUtc > pLastWriteUtc) then
      Exit(True);
end;

function SwapCard(const pSourceFile, pTargetFile, pStamp: string): TArray<string>;
var
  VKept: string;
begin
  VKept := ChangeFileExt(pSourceFile, '') + '.pre-regen-' + pStamp + ExtractFileExt(pSourceFile);
  Result := ['SWAP CARD (owner steps, spec 5.8; drag-lint runs none of them)',
    '1. Stop the application server and every client.',
    '2. gfix -shut full -force 0 "' + pSourceFile + '"',
    '3. Final delta check: run repo regen-verify again with the shut-down source; any rows or content finding = rebuild.',
    '4. ren "' + pSourceFile + '" "' + ExtractFileName(VKept) + '"',
    '5. ren "' + pTargetFile + '" "' + ExtractFileName(pSourceFile) + '"   (move it first when it is in another folder)',
    '6. gfix -online "' + pSourceFile + '"',
    '7. Start the server, run the smoke card.',
    'ROLLBACK before any write to the new file: the two renames back. After writes: restore the verified backup.'];
end;

end.
