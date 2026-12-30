unit DRagLint.FieldRepo.ReconcileRun;

{ drag-lint 1.69 -- lane TT-RECON-ENG: the I/O half of `repo reconcile` (spec SPEC-TT-RECON sections 5 and 6). Reads the
  DFMs through read-dfm's own planner with a fact observer (every source of every value, spec E1-E3), reads the current
  DL_FIELDS_INFO values and DL_FIELD_PROVENANCE rows, hands both to the pure rule (DRagLint.FieldRepo.Reconcile), and
  writes a picks file: winner into DL_FIELDS_INFO, one provenance row per pick, a text backup first. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Reconcile; // dl:unit DRagLint.FieldRepo.Reconcile accepted -- the pure half of the verb: its row types and the RC_ prefix constants are this unit's vocabulary

type
  /// <summary>A reconcile report: the rows and what the header needs.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.ReconcileRun.pas) ?, DRagLint.CLI.RepoReconcile.ReconcileOnRepo (DRagLint.CLI.RepoReconcile.pas) ?, DRagLint.CLI.RepoReconcile.Report (DRagLint.CLI.RepoReconcile.pas) ?, DRagLint.FieldRepo.ReconcileRun.ApplyReconcilePicks (DRagLint.FieldRepo.ReconcileRun.pas) ?, DRagLint.FieldRepo.ReconcileRun.BuildReconcileReport (DRagLint.FieldRepo.ReconcileRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoReconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcReport = record
    /// <summary>Every row (RcBuildRows).</summary>
    Rows: TArray<TRcRow>;
    /// <summary>Header: schema, plan, options, warnings (Repository / Index / Dfms are the caller's).</summary>
    Header: TRcHeader;
  end;

/// <summary>Reads the DFMs and the repository and builds the reconcile report.</summary>
/// <param name="pRepo">Open repository connection (schema 4 or later); only SELECTs run.</param>
/// <param name="pFiles">DFM files (their units are read for handler code, as read-dfm does).</param>
/// <param name="pOptions">Rule options.</param>
/// <returns>The rows and the header (RepositorySchema, Plan, Options, Warnings, Dfms set).</returns>
/// <exception cref="EDfmReadError">A file cannot be read.</exception>
/// <exception cref="ERepoError">The repository is older than schema 4.</exception>
/// <remarks>
/// The planner is read-dfm's (PlanDfmRead) with a fact observer registered for the call and cleared after it: the same
/// datasets, tables, joins, homes and bodies. Values read-dfm blocks are left out (counted in a warning). Not
/// thread-safe (the observer is a process global).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoReconcile.ReconcileOnRepo (DRagLint.CLI.RepoReconcile.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.CaptionRule.IsDefaultCaption, DRagLint.FieldRepo.DfmReadPlan.PlanDfmRead, DRagLint.FieldRepo.DfmReadPlan.RegisterDfmrFactObserver, DRagLint.FieldRepo.Reconcile.RcBuildRows, DRagLint.FieldRepo.Reconcile.RcPlanHash, DRagLint.FieldRepo.ReconcileRun.RowFacts, DRagLint.FieldRepo.ReconcileRun.TCurrentStore.Create, DRagLint.FieldRepo.ReconcileRun.TCurrentStore.Current, DRagLint.FieldRepo.Schema.RepoSchemaVersion, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.Format/2</para>
/// <para>Returns: Default(TRcReport)</para>
/// <seealso cref="DRagLint.FieldRepo.CaptionRule.IsDefaultCaption"/>
/// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.PlanDfmRead"/>
/// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.RegisterDfmrFactObserver"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcBuildRows"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcPlanHash"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildReconcileReport(pRepo: TFDConnection; const pFiles: TArray<string>; const pOptions: TRcOptions): TRcReport;

/// <summary>Writes picks: each winner into DL_FIELDS_INFO and one DL_FIELD_PROVENANCE row per pick, in one transaction,
/// after a text backup beside the repository.</summary>
/// <param name="pRepo">Read-write repository connection, schema 10.</param>
/// <param name="pRepoPath">The repository file (the backup goes beside it).</param>
/// <param name="pReport">The report the picks answer, built on this connection.</param>
/// <param name="pPicks">The picks (RcParsePicks).</param>
/// <param name="pPlan">The plan hash of the picks file.</param>
/// <param name="pBackup">Receives the backup file.</param>
/// <returns>One line per written pick.</returns>
/// <exception cref="ERcPickError">A stale plan, a row the report does not have, an unknown id, a row that is not
/// pickable (schema-drift, form-local, no repository row), `preselect` on a row without one. Nothing is written.</exception>
/// <exception cref="ERepoError">The repository is older than schema 10 (run repo migrate --apply).</exception>
/// <remarks>
/// STRING_SIZE and DL_GRID_COLUMNS are never written. A FIELD_PROPS line is merged into the field's FIELD_PROPS as a set
/// (sorted lines); the class default removes the line. A later pick replaces the provenance row. DL_META gets
/// reconcile_last_at_utc and reconcile_last_plan.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoReconcile.ReconcileOnRepo (DRagLint.CLI.RepoReconcile.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Reconcile.TRcRow.Key, DRagLint.FieldRepo.ReconcileRun.Resolve, DRagLint.FieldRepo.ReconcileRun.WriteProvenance, DRagLint.FieldRepo.ReconcileRun.WriteValue, DRagLint.FieldRepo.Schema.RepoSchemaVersion, DRagLint.FieldRepo.Schema.SetRepoMeta, DRagLint.FieldRepo.TextBackup.BackupRepository, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue (+7 more)</para>
/// <para>Returns: nil</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Mutates: pBackup (out)</para>
/// <para>Transaction: starts, commits, rolls back</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.TRcRow.Key"/>
/// <seealso cref="DRagLint.FieldRepo.ReconcileRun.Resolve"/>
/// <seealso cref="DRagLint.FieldRepo.ReconcileRun.WriteProvenance"/>
/// <seealso cref="DRagLint.FieldRepo.ReconcileRun.WriteValue"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoSchemaVersion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyReconcilePicks(pRepo: TFDConnection; const pRepoPath: string; const pReport: TRcReport;
  const pPicks: TArray<TRcPick>; const pPlan: string; out pBackup: string): TArray<string>;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  System.DateUtils,
  System.Variants,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.Schema, // dl:unit DRagLint.FieldRepo.Schema accepted -- the DL_FIELD_PROVENANCE column names and the schema version are the repository schema's own constants
  DRagLint.FieldRepo.TextBackup,
  DRagLint.FieldRepo.CaptionRule,
  DRagLint.FieldRepo.DfmReadPlan; // dl:unit DRagLint.FieldRepo.DfmReadPlan accepted -- the fact observer's two pseudo-column names are read-dfm's own vocabulary

const
  FIELDS_TABLE = 'DL_FIELDS_INFO';
  COL_TABLE = 'TABLE_NAME';
  COL_FIELD = 'FIELD_NAME';
  COL_FIELD_KIND = 'FIELD_KIND';
  COL_FIELD_PROPS = 'FIELD_PROPS';
  COL_STRING_SIZE = 'STRING_SIZE';
  SKIPPED_COLUMNS: array[0..1] of string = ('FIELD_AS_TYPE', 'VAR_TYPE');
  KEY_SEP = '|';
  ORIGIN_OWNER = 'owner';
  ORIGIN_KEEP = 'keep';
  DECIDED_OWNER = 'owner';
  DECIDED_PRESELECT = 'preselect';
  DECIDED_SINGLE = 'single';
  META_LAST_AT = 'reconcile_last_at_utc';
  META_LAST_PLAN = 'reconcile_last_plan';
  STAMP_FORMAT = 'yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"';
  BACKUP_STAMP = 'yyyymmdd-hhnnss';
  SQL_FIELDS = 'SELECT * FROM "DL_FIELDS_INFO"';
  SQL_PROVENANCE = 'SELECT * FROM "DL_FIELD_PROVENANCE"';
  SQL_UPSERT_PROVENANCE = 'INSERT OR REPLACE INTO "DL_FIELD_PROVENANCE" ("TABLE_NAME", "FIELD_NAME", "PROPERTY", "VALUE", ' +
    '"ORIGIN_KIND", "ORIGIN", "VOTES", "ALTERNATIVES", "DECIDED_BY", "DECIDED_AT_UTC", "PREVIOUS_VALUE", "PLAN") ' +
    'VALUES (:T, :F, :P, :V, :OK, :O, :VO, :A, :D, :AT, :PV, :PL)';
  { Parameter types of SQL_UPDATE_FIELD: a NULL needs a declared type. }
  TEXT_PARAMS: array[0..2] of TFieldType = (ftWideMemo, ftWideString, ftWideString);
  { %s = a DL_FIELDS_INFO column the repository schema has (checked with FindColumn before it is formatted in). }
  SQL_UPDATE_FIELD = 'UPDATE "DL_FIELDS_INFO" SET "%s" = :V WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F';

type
  { The DL_FIELDS_INFO values and provenance rows of a repository, upper-case keys. }
  TCurrentStore = class
    Fields: TObjectDictionary<string, TDictionary<string, string>>; // TABLE|FIELD -> column -> value
    Provenance: TDictionary<string, string>;      // TABLE|FIELD|PROP -> value
    ProvenanceText: TDictionary<string, string>;  // TABLE|FIELD|PROP -> decided_by date origin_kind origin
    constructor Create(pRepo: TFDConnection);
    destructor Destroy; override;
    function Current(const pTable, pField, pProp: string): TRcCurrent;
  end;

function FieldKey(const pTable, pField: string): string;
begin
  Result := UpperCase(pTable) + KEY_SEP + UpperCase(pField);
end;

constructor TCurrentStore.Create(pRepo: TFDConnection);
var
  VQuery: TFDQuery;
  VRow: TDictionary<string, string>;
  VTable, VField, VProp, VValue, VBy, VAt, VKind, VOrigin: TField;
  VI: Integer;
  VKey: string;
begin
  inherited Create;
  Fields := TObjectDictionary<string, TDictionary<string, string>>.Create([doOwnsValues]);
  Provenance := TDictionary<string, string>.Create;
  ProvenanceText := TDictionary<string, string>.Create;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(SQL_FIELDS);
    VTable := VQuery.FieldByName(COL_TABLE);
    VField := VQuery.FieldByName(COL_FIELD);
    while not VQuery.Eof do
    begin
      VRow := TDictionary<string, string>.Create;
      for VI := 0 to VQuery.FieldCount - 1 do
        VRow.Add(UpperCase(VQuery.Fields[VI].FieldName), VQuery.Fields[VI].AsString);
      Fields.AddOrSetValue(FieldKey(VTable.AsString, VField.AsString), VRow);
      VQuery.Next;
    end;
    VQuery.Close;
    if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_PROVENANCE then
      Exit;
    VQuery.Open(SQL_PROVENANCE);
    VTable := VQuery.FieldByName(COL_TABLE);
    VField := VQuery.FieldByName(COL_FIELD);
    VProp := VQuery.FieldByName(REPO_COL_PROPERTY);
    VValue := VQuery.FieldByName(REPO_COL_PROV_VALUE);
    VBy := VQuery.FieldByName(REPO_COL_DECIDED_BY);
    VAt := VQuery.FieldByName(REPO_COL_DECIDED_AT_UTC);
    VKind := VQuery.FieldByName(REPO_COL_ORIGIN_KIND);
    VOrigin := VQuery.FieldByName(REPO_COL_ORIGIN);
    while not VQuery.Eof do
    begin
      VKey := FieldKey(VTable.AsString, VField.AsString) + KEY_SEP + UpperCase(VProp.AsString);
      Provenance.AddOrSetValue(VKey, VValue.AsString);
      ProvenanceText.AddOrSetValue(VKey, Trim(string.Join(' ', [VBy.AsString, VAt.AsString, VKind.AsString,
        VOrigin.AsString])));
      VQuery.Next;
    end;
    VQuery.Close;
  finally
    VQuery.Free;
  end;
end;

destructor TCurrentStore.Destroy;
begin
  ProvenanceText.Free;
  Provenance.Free;
  Fields.Free;
  inherited;
end;

function TCurrentStore.Current(const pTable, pField, pProp: string): TRcCurrent;
var
  VRow: TDictionary<string, string>;
  VKey: string;
begin
  Result := Default(TRcCurrent);
  if Fields.TryGetValue(FieldKey(pTable, pField), VRow) then
  begin
    Result.HasRow := True;
    if StartsText(RC_FIELD_PROPS_PREFIX, pProp) then
    begin
      if VRow.TryGetValue(COL_FIELD_PROPS, VKey) then
        Result.Value := RcFieldPropValue(VKey, pProp.Substring(Length(RC_FIELD_PROPS_PREFIX)));
    end
    else if VRow.TryGetValue(UpperCase(pProp), VKey) then
      Result.Value := VKey;
  end;
  VKey := FieldKey(pTable, pField) + KEY_SEP + UpperCase(pProp);
  Result.HasProvenance := Provenance.TryGetValue(VKey, Result.ProvenanceValue);
  if Result.HasProvenance then
    ProvenanceText.TryGetValue(VKey, Result.Provenance);
end;

{ ---- facts ---- }

const
  SOURCE_KINDS: array[TDfmrFactKind] of TRcSourceKind = (rskDataset, rskGrid, rskControl);
  ORIGIN_KINDS: array[TRcSourceKind] of string = ('dataset', 'grid', 'control');

function ToSource(const pSource: TDfmrFactSource): TRcSource;
begin
  Result.Kind := SOURCE_KINDS[pSource.Kind];
  Result.Dfm := pSource.Dfm;
  Result.Form := pSource.Form;
  Result.Owner := pSource.Owner;
  Result.Component := pSource.Component;
  Result.Line := pSource.Line;
end;

function MakeFact(const pFact: TDfmrFact; const pProp, pValue: string): TRcFact;
begin
  Result.TableName := pFact.TableName;
  Result.FieldName := pFact.FieldName;
  Result.Prop := pProp;
  Result.Value := pValue;
  Result.Source := ToSource(pFact.Source);
end;

{ The row facts of one planner fact (spec E2, E3): FIELD_KIND = presence, FIELD_PROPS split per property, a grid caption
  is a DISPLAY_LABEL vote, a grid Properties text gives its format / mask / alignment votes. }
function RowFacts(const pFact: TDfmrFact): TArray<TRcFact>;
var
  VPair: TArray<string>;
begin
  Result := nil;
  if MatchText(pFact.Column, SKIPPED_COLUMNS) then
    Exit;
  if SameText(pFact.Column, COL_FIELD_KIND) then
  begin
    Result := [MakeFact(pFact, RC_PRESENT, pFact.Value)];
    Exit;
  end;
  if SameText(pFact.Column, COL_FIELD_PROPS) then
  begin
    for VPair in RcSplitFieldProps(pFact.Value) do
      Result := Result + [MakeFact(pFact, RC_FIELD_PROPS_PREFIX + VPair[0], VPair[1])];
    Exit;
  end;
  if pFact.Column = DFMR_FACT_GRID_CAPTION then
  begin
    Result := [MakeFact(pFact, 'DISPLAY_LABEL', pFact.Value)];
    Exit;
  end;
  if pFact.Column = DFMR_FACT_GRID_PROPERTIES then
  begin
    for VPair in RcGridFacts(pFact.Value) do
      Result := Result + [MakeFact(pFact, VPair[0], VPair[1])];
    Exit;
  end;
  Result := [MakeFact(pFact, UpperCase(pFact.Column), pFact.Value)];
end;

function BuildReconcileReport(pRepo: TFDConnection; const pFiles: TArray<string>; const pOptions: TRcOptions): TRcReport;
var
  VFacts: TList<TRcFact>;
  VBlocked: Integer;
  VPlan: TDfmrPlan;
  VStore: TCurrentStore;
begin
  Result := Default(TRcReport);
  VBlocked := 0;
  VFacts := TList<TRcFact>.Create;
  try
    RegisterDfmrFactObserver(
      procedure(const pFact: TDfmrFact)
      begin
        if pFact.Blocked <> '' then
          Inc(VBlocked)
        else
          VFacts.AddRange(RowFacts(pFact));
      end);
    try
      VPlan := PlanDfmRead(pRepo, pFiles, '');
    finally
      RegisterDfmrFactObserver(nil);
    end;
    VStore := TCurrentStore.Create(pRepo);
    try
      Result.Rows := RcBuildRows(VFacts.ToArray,
        function(const pTable, pField, pProp: string): TRcCurrent
        begin
          Result := VStore.Current(pTable, pField, pProp);
        end,
        pOptions,
        function(pField, pValue: string): Boolean
        begin
          Result := IsDefaultCaption(pField, pValue);
        end);
    finally
      VStore.Free;
    end;
  finally
    VFacts.Free;
  end;
  Result.Header.RepositorySchema := RepoSchemaVersion(pRepo);
  Result.Header.Dfms := Length(pFiles);
  Result.Header.Options := pOptions;
  Result.Header.Plan := RcPlanHash(Result.Rows);
  Result.Header.Warnings := nil;
  if VBlocked > 0 then
    Result.Header.Warnings := Result.Header.Warnings + [Format('%d values read-dfm blocks are left out (repo read-dfm ' +
      'lists them with the reason)', [VBlocked])];
  for var VReport: TDfmrDatasetReport in VPlan.Datasets do
    if VReport.Unresolved <> '' then
      Result.Header.Warnings := Result.Header.Warnings + [Format('%s %s: no table, its fields are left out: %s',
        [VReport.DfmName, VReport.Dataset, VReport.Unresolved])];
end;

{ ---- apply ---- }

type
  { One pick resolved against its row. }
  TResolved = record
    Row: TRcRow;
    Value: string;      // the value written ('' with Remove = NULL / the property removed)
    Remove: Boolean;    // the class default
    OriginKind: string;
    Origin: string;
    Votes: Integer;
    DecidedBy: string;
  end;

function Resolve(const pRow: TRcRow; const pPick: TRcPick): TResolved;
var
  VAlt: TRcAlternative;
  VId: Integer;
begin
  Result := Default(TResolved);
  Result.Row := pRow;
  if not pRow.Current.HasRow then
    raise ERcPickError.CreateFmt('%s: the field has no DL_FIELDS_INFO row (run repo read-dfm --apply first)', [pRow.Key]);
  if pRow.Status in [rcsSchemaDrift, rcsFormLocal] then
    raise ERcPickError.CreateFmt('%s: a %s row is not pickable', [pRow.Key, RcStatusName(pRow.Status)]);
  case pPick.Kind of
    rpkKeep:
      begin
        Result.Value := pRow.Current.Value;
        Result.Remove := pRow.Current.Value = '';
        Result.OriginKind := ORIGIN_KEEP;
        Result.DecidedBy := DECIDED_OWNER;
        Exit;
      end;
    rpkTyped:
      begin
        Result.Value := pPick.Value;
        Result.Remove := pPick.Value = '';
        Result.OriginKind := ORIGIN_OWNER;
        Result.DecidedBy := DECIDED_OWNER;
        Exit;
      end;
    rpkPreselect:
      begin
        if pRow.PreselectId = 0 then
          raise ERcPickError.CreateFmt('%s: the row has no preselect (%s)', [pRow.Key, pRow.Why]);
        VId := pRow.PreselectId;
        Result.DecidedBy := if Length(pRow.Alternatives) = 1 then DECIDED_SINGLE else DECIDED_PRESELECT;
      end;
  else
    VId := pPick.Id;
    Result.DecidedBy := DECIDED_OWNER;
  end;
  if not pRow.FindAlternative(VId, VAlt) then
    raise ERcPickError.CreateFmt('%s: no alternative %d (the row has %d)', [pRow.Key, VId, Length(pRow.Alternatives)]);
  Result.Value := VAlt.Value;
  Result.Remove := VAlt.IsDefault;
  Result.Votes := VAlt.Votes;
  if Length(VAlt.Sources) > 0 then
  begin
    Result.OriginKind := ORIGIN_KINDS[VAlt.Sources[0].Kind];
    Result.Origin := RcOriginText(VAlt.Sources[0]);
  end
  else
    Result.OriginKind := 'default';
end;

procedure WriteValue(pRepo: TFDConnection; const pPick: TResolved);
var
  VTable: TRepoTable;
  VColumn: TRepoColumn;
  VName, VProps, VQuery: string;
begin
  if StartsText(RC_FIELD_PROPS_PREFIX, pPick.Row.Prop) then
  begin
    VName := pPick.Row.Prop.Substring(Length(RC_FIELD_PROPS_PREFIX));
    VProps := VarToStrDef(ScalarWide(pRepo, 'SELECT "FIELD_PROPS" FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = :T ' +
      'AND "FIELD_NAME" = :F', [pPick.Row.TableName, pPick.Row.FieldName]), '');
    VProps := RcMergeFieldProp(VProps, VName, pPick.Value, pPick.Remove);
    VQuery := Format(SQL_UPDATE_FIELD, [COL_FIELD_PROPS]);
    if VProps = '' then
      pRepo.ExecSQL(VQuery, [Null, pPick.Row.TableName, pPick.Row.FieldName], TEXT_PARAMS)
    else
      pRepo.ExecSQL(VQuery, [VProps, pPick.Row.TableName, pPick.Row.FieldName], TEXT_PARAMS);
    Exit;
  end;
  if SameText(pPick.Row.Prop, COL_STRING_SIZE) or not FindRepoTable(FIELDS_TABLE, VTable)
    or not VTable.FindColumn(pPick.Row.Prop, VColumn) then
    raise ERcPickError.CreateFmt('%s: %s is not a column a pick writes', [pPick.Row.Key, pPick.Row.Prop]);
  VQuery := Format(SQL_UPDATE_FIELD, [VColumn.Name]);
  if pPick.Remove then
    pRepo.ExecSQL(VQuery, [Null, pPick.Row.TableName, pPick.Row.FieldName], TEXT_PARAMS)
  else
    pRepo.ExecSQL(VQuery, [pPick.Value, pPick.Row.TableName, pPick.Row.FieldName], TEXT_PARAMS);
end;

function NullIfEmpty(const pText: string): Variant;
begin
  Result := if pText = '' then Null else Variant(pText);
end;

procedure WriteProvenance(pRepo: TFDConnection; const pPick: TResolved; const pStamp, pPlan: string);
begin
  pRepo.ExecSQL(SQL_UPSERT_PROVENANCE, [pPick.Row.TableName, pPick.Row.FieldName, pPick.Row.Prop,
    NullIfEmpty(if pPick.Remove then '' else pPick.Value), pPick.OriginKind, NullIfEmpty(pPick.Origin),
    pPick.Votes, Length(pPick.Row.Alternatives), pPick.DecidedBy, pStamp,
    NullIfEmpty(pPick.Row.Current.Value), pPlan], [ftWideString, ftWideString, ftWideString, ftWideMemo, ftWideString,
    ftWideString, ftInteger, ftInteger, ftWideString, ftWideString, ftWideMemo, ftWideString]);
end;

function ApplyReconcilePicks(pRepo: TFDConnection; const pRepoPath: string; const pReport: TRcReport;
  const pPicks: TArray<TRcPick>; const pPlan: string; out pBackup: string): TArray<string>;
var
  VRows: TDictionary<string, TRcRow>;
  VRow: TRcRow;
  VPick: TRcPick;
  VResolved: TArray<TResolved>;
  VOne: TResolved;
  VStamp: string;
begin
  Result := nil;
  pBackup := '';
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_PROVENANCE then
    raise ERepoError.CreateFmt('the repository is schema %d; --apply needs schema %d (run repo migrate --apply first)',
      [RepoSchemaVersion(pRepo), REPO_SCHEMA_VERSION_PROVENANCE]);
  if not SameText(pPlan, pReport.Header.Plan) then
    raise ERcPickError.CreateFmt('stale picks: their plan %s is not this report''s %s (the DFMs or the repository ' +
      'changed; run the report again)', [pPlan, pReport.Header.Plan]);
  VResolved := nil;
  VRows := TDictionary<string, TRcRow>.Create;
  try
    for VRow in pReport.Rows do
      VRows.AddOrSetValue(UpperCase(VRow.Key), VRow);
    for VPick in pPicks do
    begin
      if not VRows.TryGetValue(UpperCase(VPick.Key), VRow) then
        raise ERcPickError.CreateFmt('the report has no row %s', [VPick.Key]);
      VResolved := VResolved + [Resolve(VRow, VPick)];
    end;
  finally
    VRows.Free;
  end;
  if Length(VResolved) = 0 then
    Exit;
  pBackup := pRepoPath + '.before-reconcile-' + FormatDateTime(BACKUP_STAMP, Now) + '.txt';
  BackupRepository(pRepo, pBackup);
  VStamp := FormatDateTime(STAMP_FORMAT, TTimeZone.Local.ToUniversalTime(Now));
  pRepo.StartTransaction;
  try
    for VOne in VResolved do
    begin
      WriteValue(pRepo, VOne);  // dl:ok query-in-loop@9bbd -- REVIEWED 2026-12-12 TT-RECON-ENG: one UPDATE per pick inside ONE transaction; picks are owner decisions (tens, not thousands), each row a different key and column
      WriteProvenance(pRepo, VOne, VStamp, pPlan);
      Result := Result + [Format('reconciled %s = %s (%s, %s)', [VOne.Row.Key,
        if VOne.Remove then '(default)' else '"' + VOne.Value.Replace(#13#10, '\n') + '"', VOne.DecidedBy, VOne.OriginKind])];
    end;
    SetRepoMeta(pRepo, META_LAST_AT, VStamp);
    SetRepoMeta(pRepo, META_LAST_PLAN, pPlan);
    pRepo.Commit;
  except
    pRepo.Rollback;
    raise;
  end;
end;

end.
