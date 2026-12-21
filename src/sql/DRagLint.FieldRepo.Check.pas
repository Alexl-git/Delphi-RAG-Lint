unit DRagLint.FieldRepo.Check;

{ drag-lint 1.53 -- lane FR-MODEL: `repo check`, the read-only consistency check of a repository
  (design 2026-11-22-field-repository-v2-design.md section 4.6): kind / flag consistency (4.1), lookup wiring
  (4.2), calc macro targets and dependency cycles (4.3), layout-event rows; 1.54 (rulings 2026-11-23): event bodies,
  ALIGNMENT, grid column rows. The 1.54 editor calls the same function to warn early at save (Q13). 1.55 (lane XTABLE,
  design 2026-11-26-cross-table-fields-design.md 2.3): input aliases, their paths, relations and their parent keys.
  1.63 (lane RG-MODEL.2, schema 8): the database facts refresh-schema captures (CheckFacts). }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.CalcOrderCheck;

type
  /// <summary>How serious a finding is; an error and a warning make `repo check` exit 1, a note (1.71) does not.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.Add (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CountSeverity (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.FactRule (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.SeverityName (DRagLint.FieldRepo.Check.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrCheckSeverity = (fcsError, fcsWarn, fcsNote);

  /// <summary>One finding of `repo check`.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Check.pas), DRagLint.CLI.RepoModel.RunCheck (DRagLint.CLI.RepoModel.pas), DRagLint.FieldRepo.Check.Add (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckKindFlags (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckLookups (DRagLint.FieldRepo.Check.pas) (+23 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoModel, DRagLint.FieldRepo.Check</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrCheckFinding = record
    /// <summary>fcsError, fcsWarn or fcsNote.</summary>
    Severity: TFrCheckSeverity;
    /// <summary>Stable code: kind-flag-mismatch, unknown-kind, lookup-incomplete, lookup-unknown-table,
    /// lookup-unknown-value, lookup-key-not-pk, calc-macro-error, calc-unknown-field, calc-cycle,
    /// event-macro-error, event-unknown-field, alignment-invalid, layout-event-unknown-field, layout-event-field-type,
    /// grid-column-unknown-field; schema 4: input-alias-undeclared, input-unknown-field, input-no-field-row,
    /// input-path-broken, input-target-mismatch, binding-no-default, binding-alias-set, relation-source-invalid,
    /// relation-no-columns, relation-two-defaults, relation-key-unknown (WARN), relation-key-not-unique, relation-fk-missing,
    /// relation-fk-gone (WARN), relation-fk-mismatch; schema 8: index-unknown-table, index-segment-unknown-column,
    /// index-segment-orphan (WARN), index-no-segments, identity-incomplete, computed-with-default, relation-kind-invalid,
    /// external-file-mismatch, check-source-missing (WARN, only once DL_META schema_facts_version is set); schema 9:
    /// dataset-home-missing (WARN: the DFM of a dataset home is gone or no longer has the dataset); schema 10:
    /// provenance-orphan (WARN: a DL_FIELD_PROVENANCE row whose field row is gone); schema 11: view-event-unknown (ERROR: a
    /// DL_GRID_VIEW_EVENTS event without a known handler signature), view-event-empty (ERROR: no code), view-event-orphan
    /// (WARN: DL_GRID_COLUMNS holds no column of the view); 1.70: calc-order (WARN: a hand-written OnCalcFields handler
    /// assigns a calc field before a field its CALC_BODY reads, or, 1.71, reads a calc field before it assigns it); schema 12
    /// (1.71): lookup-origin-unknown (NOTE: a lookup field
    /// takes its values from a memory table and the repository does not know what fills it).</summary>
    Code: string;
    /// <summary>Where: `TABLE.FIELD`, `TABLE.FIELD COLUMN` for an event body, `layout TYPE TABLE.FIELD EVENT` for a
    /// layout-event row, `grid FORM.VIEW.COLUMN` for a grid column row, `input TABLE.FIELD [BINDING] ALIAS` for an input row,
    /// `relation NAME` for a relation.</summary>
    Where: string;
    /// <summary>Human-readable explanation, ASCII.</summary>
    Message: string;
  end;

/// <summary>Checks a repository (any schema version); never writes.</summary>
/// <param name="pConn">Open repository connection (read-only is enough).</param>
/// <param name="pDfms">1.70: DFM files (`repo check --dfm`) whose hand-written OnCalcFields handlers are compared with the
/// stored calc dependencies (calc-order); nil = only the DFMs of the dataset homes (schema 9).</param>
/// <param name="pScan">1.71: finds the calculated fields such a handler reads before it assigns them; each is a calc-order
/// WARN too, also for a dataset whose table the repository does not have. nil = only the stored dependencies.</param>
/// <returns>Every finding, in the order kind/flag, lookup wiring, calc bodies, cycles, layout events, event bodies,
/// alignment, grid columns; empty = clean.</returns>
/// <remarks>
/// A schema-1 file has no CALC_BODY and no layout-event table, a schema-2 file no event columns and no grid
/// columns: those checks are skipped. A view-level layout event (FIELD_NAME '') needs no field row. An internal-calc field
/// may read its own stored value. FIELD_KIND NULL
/// reads as data (so a legacy ISCALCULATED row with a NULL kind is a kind/flag mismatch until `repo migrate`).
/// A cycle is named once, rotated to start at its alphabetically first field: `A -> B -> A`; a cycle through input aliases
/// names every node `TABLE.FIELD` (`calc dependency cycle across tables`). Schema 4: a body may use `{{ALIAS.FIELD}}`
/// when the field declares ALIAS in its default binding; the alias's TARGET_TABLE must have FIELD. Schema 8: the captured
/// database facts (indices and their segments, identity and computed columns, table kinds, CHECK text) come last.
/// calc-order (1.70) comes very last: per dataset with an OnCalcFields handler in a DFM of pDfms or of a dataset home, the
/// table is the first of UpdateOptions.UpdateTableName / UpdateTableName / TableName / `@Form.Dataset` the repository has
/// rows of; a calc field whose LAST assignment in the handler comes before the FIRST one of a same-table field its CALC_BODY
/// names in a {{FIELD}} macro is one WARN. Code in DLFR regions (repo gen-calc) and comments do not count; a DFM or unit that is missing or cannot be
/// parsed is skipped.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoModel.RunCheck (DRagLint.CLI.RepoModel.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Check.AliasKey, DRagLint.FieldRepo.Check.CalcOrderDfms, DRagLint.FieldRepo.Check.CheckAlignment, DRagLint.FieldRepo.Check.CheckBodies, DRagLint.FieldRepo.Check.CheckCalcOrder, DRagLint.FieldRepo.Check.CheckCycles, DRagLint.FieldRepo.Check.CheckEventColumn, DRagLint.FieldRepo.Check.CheckFacts, DRagLint.FieldRepo.Check.CheckGridColumns, DRagLint.FieldRepo.Check.CheckHomes (+19 more)</para>
/// <para>Returns: nil</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 94 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.Check.AliasKey"/>
/// <seealso cref="DRagLint.FieldRepo.Check.CalcOrderDfms"/>
/// <seealso cref="DRagLint.FieldRepo.Check.CheckAlignment"/>
/// <seealso cref="DRagLint.FieldRepo.Check.CheckBodies"/>
/// <seealso cref="DRagLint.FieldRepo.Check.CheckCalcOrder"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CheckRepository(pConn: TFDConnection; const pDfms: TArray<string> = nil; const pScan: TFrCalcReadScan = nil): TArray<TFrCheckFinding>;

/// <summary>How many findings are errors or warnings.</summary>
/// <param name="pFindings">The findings from CheckRepository.</param>
/// <returns>The number without the notes; 0 = `repo check` exits 0.</returns>
function CheckProblems(const pFindings: TArray<TFrCheckFinding>): Integer;

/// <summary>Renders findings as text lines plus a summary line.</summary>
/// <param name="pFindings">The findings from CheckRepository.</param>
/// <returns>One line per finding `ERROR|WARN|NOTE code where: message`, then `check: clean` or
/// `check: N findings (E errors, W warnings)`, followed by `, N notes` when there are notes (they are no findings of
/// N).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoModel.RunCheck (DRagLint.CLI.RepoModel.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Check.CheckProblems, DRagLint.FieldRepo.Check.CountSeverity, DRagLint.FieldRepo.Check.SeverityName, System.SysUtils.Format/2</para>
/// <seealso cref="DRagLint.FieldRepo.Check.CheckProblems"/>
/// <seealso cref="DRagLint.FieldRepo.Check.CountSeverity"/>
/// <seealso cref="DRagLint.FieldRepo.Check.SeverityName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderCheckText(const pFindings: TArray<TFrCheckFinding>): TArray<string>;

/// <summary>Renders findings as one JSON object.</summary>
/// <param name="pFindings">The findings from CheckRepository.</param>
/// <returns>`{"findings":[{"severity","code","where","message"}],"errors":E,"warnings":W,"notes":N}`.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoModel.RunCheck (DRagLint.CLI.RepoModel.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Check.CountSeverity, DRagLint.FieldRepo.Check.SeverityName, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.SysUtils.LowerCase/1</para>
/// <para>Returns: VRoot.ToJSON</para>
/// <seealso cref="DRagLint.FieldRepo.Check.SeverityName"/>
/// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <seealso cref="System.JSON.TJSONArray.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderCheckJson(const pFindings: TArray<TFrCheckFinding>): string;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.StrUtils,
  System.Variants,
  System.IOUtils,
  System.RegularExpressions,
  Data.DB,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.DatasetHome,
  DRagLint.FieldRepo.CacheOrigin,  // dl:ok uses-global-census@2b21 -- REVIEWED 2026-12-20 LOOKUPCACHE: two pattern names of the unit that owns them
  DRagLint.FieldRepo.GridViewEvents,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.Kinds, // dl:unit DRagLint.FieldRepo.Kinds accepted -- fr_event_columns is the event column list the kinds unit owns; Check reads nothing else of it
  DRagLint.FieldRepo.CrossTable;

const
  VERSION_MODEL = 2;
  VERSION_EVENT_COLUMNS = 3;
  VERSION_CROSS_TABLE = 4;
  CODE_ALIAS_UNDECLARED = 'input-alias-undeclared';
  CODE_KEY_NOT_UNIQUE = 'relation-key-not-unique';
  CODE_FK_MISMATCH = 'relation-fk-mismatch';
  CODE_PATH_BROKEN = 'input-path-broken';
  CODE_HOME_MISSING = 'dataset-home-missing';
  CODE_CALC_ORDER = 'calc-order';
  MSG_CALC_ORDER = '%s (%s line %d) last assigns %s before it first assigns %s (line %d), which its CALC_BODY reads ({{%s}}): OnCalcFields ' +
    'starts with every calculated field cleared, so %s is computed from Null; assign %s first (repo gen-calc writes the ' +
    'calc code in dependency order)';
  MSG_CALC_READ = '%s (%s line %d) reads %s before it assigns it: OnCalcFields starts with every calculated field cleared, so the ' +
    'read sees Null; assign %s first (repo gen-calc writes the calc code in dependency order)';
  CODE_PROVENANCE_ORPHAN = 'provenance-orphan';
  CODE_ORIGIN_UNKNOWN = 'lookup-origin-unknown';
  CODE_VIEW_EVENT_UNKNOWN = 'view-event-unknown';
  CODE_VIEW_EVENT_EMPTY = 'view-event-empty';
  CODE_VIEW_EVENT_ORPHAN = 'view-event-orphan';
  SQL_VIEW_COLUMNS = 'SELECT COUNT(*) FROM "DL_GRID_COLUMNS" WHERE UPPER("FORM_NAME") = UPPER(:F) AND UPPER("VIEW_NAME") = UPPER(:V)';
  SQL_PROVENANCE_KEYS = 'SELECT "TABLE_NAME", "FIELD_NAME", "PROPERTY" FROM "DL_FIELD_PROVENANCE"';
  BINARY_DFM_SIGNATURE = 'TPF0';
  BINARY_DFM_RESOURCE = $FF; // first byte of the resource header a binary DFM may start with

type
  TFieldRow = record
    TableName: string;
    FieldName: string;
    KindCode: Variant;
    IsCalc: Boolean;
    IsLookup: Boolean;
    IsPk: Boolean;
    DestTable: string;
    DestKey: string;
    DestValue: string;
    Body: string;
  end;

  TCycleColor = (ccWhite, ccGrey, ccBlack);

  { Schema 4: the declared aliases of each field (default binding; nil below schema 4) and each alias's target table. }
  TInputMaps = record
    Aliases: TDictionary<string, TArray<string>>;
    Targets: TDictionary<string, string>;
  end;

function Key(const pTable, pField: string): string;
begin
  Result := UpperCase(pTable) + '.' + UpperCase(pField);
end;

procedure Add(var pList: TArray<TFrCheckFinding>; pSeverity: TFrCheckSeverity; const pCode, pWhere, pMessage: string);
var
  VFinding: TFrCheckFinding;
begin
  VFinding.Severity := pSeverity;
  VFinding.Code := pCode;
  VFinding.Where := pWhere;
  VFinding.Message := pMessage;
  pList := pList + [VFinding];
end;

function LoadRows(pConn: TFDConnection; pHasBody: Boolean): TArray<TFieldRow>;
var
  VQuery: TFDQuery;
  VRow: TFieldRow;
  VBodyCol: string;
begin
  Result := nil;
  VBodyCol := if pHasBody then '"CALC_BODY"' else 'NULL';
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    VQuery.Open('SELECT "TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISCALCULATED", "ISLOOKUP", "PRIMARY_KEY", ' +  // dl:ok path-traversal@5054 -- REVIEWED 2026-11-23: SQL text, not a path -- TFDQuery.Open of a constant SELECT; the only variable part is a fixed NULL / column-name literal chosen by a Boolean
      '"DESTTABLE", "DESTKEY", "DESTVALUE", ' + VBodyCol + ' FROM "DL_FIELDS_INFO" ORDER BY "TABLE_NAME", "FIELD_NAME"');
    while not VQuery.Eof do
    begin
      VRow.TableName := Trim(VQuery.Fields[0].AsString);
      VRow.FieldName := Trim(VQuery.Fields[1].AsString);
      VRow.KindCode := VQuery.Fields[2].Value;
      VRow.IsCalc := VQuery.Fields[3].AsBoolean;
      VRow.IsLookup := VQuery.Fields[4].AsBoolean;
      VRow.IsPk := VQuery.Fields[5].AsBoolean;
      VRow.DestTable := Trim(VQuery.Fields[6].AsString);
      VRow.DestKey := Trim(VQuery.Fields[7].AsString);
      VRow.DestValue := Trim(VQuery.Fields[8].AsString);
      VRow.Body := VQuery.Fields[9].AsString;
      Result := Result + [VRow];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ Sorted, upper-cased, ';'-separated key list -> normal form for comparing key sets. }
function NormalKeys(const pKeys: string): string;
var
  VList: TStringList;
  VPart: string;
begin
  VList := TStringList.Create;
  try
    for VPart in pKeys.Split([';', ',']) do
      if Trim(VPart) <> '' then
        VList.Add(UpperCase(Trim(VPart)));
    VList.Sort;
    VList.Delimiter := ';';
    VList.StrictDelimiter := True;
    Result := VList.DelimitedText;
  finally
    VList.Free;
  end;
end;

procedure CheckKindFlags(const pRows: TArray<TFieldRow>; var pOut: TArray<TFrCheckFinding>);
var
  VRow: TFieldRow;
  VKind: TFrFieldKind;
  VWantCalc, VWantLookup: Boolean;
begin
  for VRow in pRows do
  begin
    if not FrKindCodeKnown(VRow.KindCode) then
    begin
      Add(pOut, fcsError, 'unknown-kind', VRow.TableName + '.' + VRow.FieldName,
        'FIELD_KIND ' + VarToStr(VRow.KindCode) + ' is not a known kind (1, 2, 3, 4, 5, 10 or NULL)');
      Continue;
    end;
    VKind := FrKindFromCode(VRow.KindCode);
    VWantCalc := VKind in [frkCalc, frkInternalCalc];
    VWantLookup := VKind = frkLookup;
    if (VRow.IsCalc <> VWantCalc) or (VRow.IsLookup <> VWantLookup) then
      Add(pOut, fcsError, 'kind-flag-mismatch', VRow.TableName + '.' + VRow.FieldName,
        Format('FIELD_KIND is %s (%d) but ISCALCULATED=%s ISLOOKUP=%s (expected ISCALCULATED=%s ISLOOKUP=%s)',
          [FrKindName(VKind), FrKindToCode(VKind), BoolToStr(VRow.IsCalc, True), BoolToStr(VRow.IsLookup, True),
           BoolToStr(VWantCalc, True), BoolToStr(VWantLookup, True)]));
  end;
end;

procedure CheckLookups(const pRows: TArray<TFieldRow>; pFields: TDictionary<string, string>; const pHomes: TArray<string>;
  var pOut: TArray<TFrCheckFinding>);
var
  VRow, VOther: TFieldRow;
  VWhere, VPk: string;
  VTableKnown: Boolean;
begin
  for VRow in pRows do
  begin
    if not (FrKindCodeKnown(VRow.KindCode) and (FrKindFromCode(VRow.KindCode) = frkLookup)) then
      Continue;
    VWhere := VRow.TableName + '.' + VRow.FieldName;
    if (VRow.DestTable = '') or (VRow.DestValue = '') then
    begin
      Add(pOut, fcsError, 'lookup-incomplete', VWhere,
        'lookup wiring needs DESTTABLE and DESTVALUE (missing: ' +
        IfThen(VRow.DestTable = '', 'DESTTABLE', '') + IfThen((VRow.DestTable = '') and (VRow.DestValue = ''), ', ', '') +
        IfThen(VRow.DestValue = '', 'DESTVALUE', '') + ')');
      Continue;
    end;
    VTableKnown := False;
    for VOther in pRows do
      if SameText(VOther.TableName, VRow.DestTable) then
      begin
        VTableKnown := True;
        Break;
      end;
    if (not VTableKnown) and MatchText(VRow.DestTable, pHomes) then
      Continue; // a cache whose own fields the repository does not hold (they are copies of a table's)
    if (not VTableKnown) or (IsDatasetHome(VRow.DestTable) and not MatchText(VRow.DestTable, pHomes)) then
    begin
      Add(pOut, fcsError, 'lookup-unknown-table', VWhere, 'DESTTABLE ' + VRow.DestTable + ' is not a repository table');
      Continue;
    end;
    if not pFields.ContainsKey(Key(VRow.DestTable, VRow.DestValue)) then
      Add(pOut, fcsError, 'lookup-unknown-value', VWhere,
        'DESTVALUE ' + VRow.DestTable + '.' + VRow.DestValue + ' is not a field of the lookup table');
    if VRow.DestKey <> '' then
    begin
      VPk := '';
      for VOther in pRows do
        if SameText(VOther.TableName, VRow.DestTable) and VOther.IsPk then
          VPk := VPk + IfThen(VPk = '', '', ';') + VOther.FieldName;
      if (VPk <> '') and (NormalKeys(VRow.DestKey) <> NormalKeys(VPk)) then
        Add(pOut, fcsWarn, 'lookup-key-not-pk', VWhere,
          'DESTKEY ' + VRow.DestKey + ' is not the primary key of ' + VRow.DestTable + ' (' + VPk + ')');
    end;
  end;
end;

{ Key of an input alias in the targets map. }
function AliasKey(const pTable, pField, pAlias: string): string;
begin
  Result := Key(pTable, pField) + '|' + UpperCase(pAlias);
end;

{ The inputs of one body of the field pKey (Key(table, field)). pAliases nil = schema below 4: the 1.53 grammar (an ALIAS.FIELD
  macro is the reserved error). pSelf <> '' = a calc body owned by pSelf, whose own write is not an input (CalcDependencies);
  '' = an event body. A malformed macro is a finding, Result False. }
function BodyInputs(const pKey, pSelf, pBody: string; pAliases: TDictionary<string, TArray<string>>; const pWhere: string;
  out pInputs: TArray<TFrInput>; var pOut: TArray<TFrCheckFinding>): Boolean;
var
  VDeclared, VNames: TArray<string>;
  VName: string;
  VInput: TFrInput;
  VMacro: TFrMacro;
  VIsCalc: Boolean;
begin
  Result := True;
  pInputs := nil;
  VIsCalc := pSelf <> '';
  try
    if pAliases = nil then
    begin
      if VIsCalc then
        VNames := CalcDependencies(pBody, pSelf)
      else
      begin
        VNames := nil;
        for VMacro in ParseMacros(pBody) do
          if not MatchText(VMacro.Name, VNames) then
            VNames := VNames + [VMacro.Name];
      end;
      for VName in VNames do
      begin
        VInput.Alias := '';
        VInput.Field := VName;
        pInputs := pInputs + [VInput];
      end;
    end
    else
    begin
      if not pAliases.TryGetValue(pKey, VDeclared) then
        VDeclared := nil;
      pInputs := CalcInputs(pBody, pSelf, VDeclared);
    end;
  except
    on E: EFrAliasError do
    begin
      Add(pOut, fcsError, CODE_ALIAS_UNDECLARED, pWhere, E.Message);
      Result := False;
    end;
    on E: EFrKindError do
    begin
      Add(pOut, fcsError, if VIsCalc then 'calc-macro-error' else 'event-macro-error', pWhere, E.Message);
      Result := False;
    end;
  end;
end;

{ The field key an aliased input names, '' (and a finding) when the target table has no such field. }
function ForeignTarget(const pTable, pField, pWhere: string; const pInput: TFrInput; pFields: TDictionary<string, string>;
  pTargets: TDictionary<string, string>; var pOut: TArray<TFrCheckFinding>): string;
var
  VTarget: string;
begin
  Result := '';
  if not pTargets.TryGetValue(AliasKey(pTable, pField, pInput.Alias), VTarget) then
    Exit;
  if pFields.ContainsKey(Key(VTarget, pInput.Field)) then
    Result := Key(VTarget, pInput.Field)
  else
    Add(pOut, fcsError, 'input-unknown-field', pWhere, 'macro {{' + pInput.Alias + '.' + pInput.Field + '}} names no field of ' +
      VTarget);
end;

{ Dependency edges (full TABLE.FIELD keys) of every body field; macro errors and unknown targets are findings. }
procedure CheckBodies(const pRows: TArray<TFieldRow>; pFields: TDictionary<string, string>;
  pAliases: TDictionary<string, TArray<string>>; pTargets: TDictionary<string, string>;
  pEdges: TDictionary<string, TArray<string>>; var pOut: TArray<TFrCheckFinding>);
var
  VRow: TFieldRow;
  VKept: TArray<string>;
  VInputs: TArray<TFrInput>;
  VInput: TFrInput;
  VWhere, VTarget: string;
begin
  for VRow in pRows do
  begin
    if not (FrKindCodeKnown(VRow.KindCode) and FrKindHasBody(FrKindFromCode(VRow.KindCode))) then
      Continue;
    if VRow.Body = '' then
      Continue;
    VWhere := VRow.TableName + '.' + VRow.FieldName;
    if not BodyInputs(Key(VRow.TableName, VRow.FieldName), VRow.FieldName, VRow.Body, pAliases, VWhere, VInputs, pOut) then
      Continue;
    VKept := nil;
    for VInput in VInputs do
      if VInput.Alias <> '' then
      begin
        VTarget := ForeignTarget(VRow.TableName, VRow.FieldName, VWhere, VInput, pFields, pTargets, pOut);
        if VTarget <> '' then
          VKept := VKept + [VTarget];
      end
      else if SameText(VInput.Field, VRow.FieldName) and (FrKindFromCode(VRow.KindCode) = frkInternalCalc) then
        Continue
      else if pFields.ContainsKey(Key(VRow.TableName, VInput.Field)) then
        VKept := VKept + [Key(VRow.TableName, VInput.Field)]
      else
        Add(pOut, fcsError, 'calc-unknown-field', VWhere, 'macro {{' + VInput.Field + '}} names no field of ' + VRow.TableName);
    pEdges.AddOrSetValue(Key(VRow.TableName, VRow.FieldName), VKept);
  end;
end;

{ Rotates a cycle (node names without the closing repeat) to start at its smallest name. }
function CycleText(const pNodes: TArray<string>): string;
var
  VStart, VI: Integer;
  VSmallest: string;
begin
  Result := '';
  if Length(pNodes) = 0 then
    Exit;
  VStart := 0;
  VSmallest := pNodes[0];
  for VI := 1 to High(pNodes) do
    if CompareText(pNodes[VI], VSmallest) < 0 then
    begin
      VStart := VI;
      VSmallest := pNodes[VI];
    end;
  for VI := 0 to High(pNodes) do
    Result := Result + pNodes[(VStart + VI) mod Length(pNodes)] + ' -> ';
  Result := Result + VSmallest;
end;

procedure CheckCycles(pEdges: TDictionary<string, TArray<string>>; pFields: TDictionary<string, string>;
  var pOut: TArray<TFrCheckFinding>);
var
  VColor: TDictionary<string, TCycleColor>;
  VStack: TList<string>;
  VReported: TStringList;
  VKeys: TArray<string>;
  VNode: string;

  procedure Visit(const pKey: string);
  var
    VNextKey, VText, VTableName, VDisplay: string;
    VDeps: TArray<string>;
    VCycle: TArray<string>;
    VI, VFrom: Integer;
    VColorOf: TCycleColor;
    VTable: string;
    VSameTable: Boolean;
  begin
    VColor.AddOrSetValue(pKey, ccGrey);
    VStack.Add(pKey);
    VTable := Copy(pKey, 1, Pos('.', pKey) - 1);
    if pEdges.TryGetValue(pKey, VDeps) then
      for VNextKey in VDeps do
      begin
        if not VColor.TryGetValue(VNextKey, VColorOf) then
          VColorOf := ccWhite;
        if VColorOf = ccGrey then
        begin
          VFrom := VStack.IndexOf(VNextKey);
          VCycle := nil;
          VSameTable := True;
          for VI := VFrom to VStack.Count - 1 do
          begin
            if not pFields.TryGetValue(VStack[VI], VDisplay) then
              VDisplay := VStack[VI];
            VCycle := VCycle + [VDisplay];
            VSameTable := VSameTable and SameText(Copy(VStack[VI], 1, Pos('.', VStack[VI]) - 1), VTable);
          end;
          if not pFields.TryGetValue(pKey, VDisplay) then
            VDisplay := pKey;
          VTableName := Copy(VDisplay, 1, Pos('.', VDisplay) - 1);
          if VSameTable then
            for VI := 0 to High(VCycle) do
              VCycle[VI] := Copy(VCycle[VI], Pos('.', VCycle[VI]) + 1, MaxInt);
          VText := CycleText(VCycle);
          if VReported.IndexOf(VTable + '|' + VText) < 0 then
          begin
            VReported.Add(VTable + '|' + VText);
            if VSameTable then
              Add(pOut, fcsError, 'calc-cycle', VTableName + '.' + VCycle[0], 'calc dependency cycle in ' + VTableName + ': ' + VText)
            else
              Add(pOut, fcsError, 'calc-cycle', VCycle[0], 'calc dependency cycle across tables: ' + VText);
          end;
        end
        else if VColorOf = ccWhite then
          Visit(VNextKey);
      end;
    VStack.Delete(VStack.Count - 1);
    VColor.AddOrSetValue(pKey, ccBlack);
  end;

begin
  VColor := TDictionary<string, TCycleColor>.Create;
  VStack := TList<string>.Create;
  VReported := TStringList.Create;
  try
    VKeys := pEdges.Keys.ToArray;
    TArray.Sort<string>(VKeys);
    for VNode in VKeys do
      if (not VColor.ContainsKey(VNode)) then
        Visit(VNode);
  finally
    VReported.Free;
    VStack.Free;
    VColor.Free;
  end;
end;

{ An open query; the caller frees it. }
function OpenQuery(pConn: TFDConnection; const pSql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  try
    Result.Connection := pConn;
    Result.SQL.Text := pSql;
    Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-11-23 EVCOLS: the query is returned open; every caller frees it in finally
  except
    Result.Free;
    raise;
  end;
end;

{ The macros of one event body: well formed, each own one a field of the table, each aliased one (schema 4) a field of
  its alias's target table. }
procedure CheckEventBody(const pTable, pField, pWhere, pBody: string; pFields: TDictionary<string, string>; const pMaps: TInputMaps;
  var pOut: TArray<TFrCheckFinding>);
var
  VInputs: TArray<TFrInput>;
  VInput: TFrInput;
begin
  if not BodyInputs(Key(pTable, pField), '', pBody, pMaps.Aliases, pWhere, VInputs, pOut) then
    Exit;
  for VInput in VInputs do
    if VInput.Alias <> '' then
      ForeignTarget(pTable, pField, pWhere, VInput, pFields, pMaps.Targets, pOut)
    else if not pFields.ContainsKey(Key(pTable, VInput.Field)) then
      Add(pOut, fcsError, 'event-unknown-field', pWhere, 'macro {{' + VInput.Field + '}} names no field of ' + pTable);
end;

procedure CheckLayoutEvents(pConn: TFDConnection; pHasColumns: Boolean; pFields: TDictionary<string, string>; const pMaps: TInputMaps;
  var pOut: TArray<TFrCheckFinding>);
var
  VQuery: TFDQuery;
  VTable, VField, VLayout, VWhere: string;
begin
  VQuery := OpenQuery(pConn, 'SELECT "TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE" FROM "DL_LAYOUT_EVENTS" ' +
    'ORDER BY "TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME"');
  try
    while not VQuery.Eof do
    begin
      VTable := Trim(VQuery.Fields[0].AsString);
      VField := Trim(VQuery.Fields[1].AsString);
      VLayout := VQuery.Fields[2].AsString;
      VWhere := 'layout ' + VLayout + ' ' + VTable + '.' + VField + ' ' + VQuery.Fields[3].AsString;
      if (VField <> '') and not pFields.ContainsKey(Key(VTable, VField)) then
        Add(pOut, fcsError, 'layout-event-unknown-field', VWhere, 'the event code belongs to a field that is not in DL_FIELDS_INFO')
      else if pHasColumns and (VField <> '') and SameText(VLayout, REPO_LAYOUT_FIELD) then
        Add(pOut, fcsError, 'layout-event-field-type', VWhere, 'a TField event belongs in its DL_FIELDS_INFO column');
      CheckEventBody(VTable, VField, VWhere, VQuery.Fields[4].AsString, pFields, pMaps, pOut);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ One event column of the field rows. }
procedure CheckEventColumn(pConn: TFDConnection; const pColumn: string; pFields: TDictionary<string, string>; const pMaps: TInputMaps;
  var pOut: TArray<TFrCheckFinding>);
var
  VQuery: TFDQuery;
  VTable, VField: string;
begin
  VQuery := OpenQuery(pConn, 'SELECT "TABLE_NAME", "FIELD_NAME", ' + QuoteRepoIdent(pColumn) + ' FROM "DL_FIELDS_INFO" WHERE ' +
    QuoteRepoIdent(pColumn) + ' IS NOT NULL ORDER BY "TABLE_NAME", "FIELD_NAME"');
  try
    while not VQuery.Eof do
    begin
      VTable := Trim(VQuery.Fields[0].AsString);
      VField := Trim(VQuery.Fields[1].AsString);
      CheckEventBody(VTable, VField, VTable + '.' + VField + ' ' + pColumn, VQuery.Fields[2].AsString, pFields, pMaps, pOut);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ ALIGNMENT is NULL or Ord(TAlignment) (ruling R5). }
procedure CheckAlignment(pConn: TFDConnection; var pOut: TArray<TFrCheckFinding>);
var
  VQuery: TFDQuery;
begin
  VQuery := OpenQuery(pConn, 'SELECT "TABLE_NAME", "FIELD_NAME", "ALIGNMENT" FROM "DL_FIELDS_INFO" WHERE "ALIGNMENT" NOT IN (0, 1, 2) ' +
    'ORDER BY "TABLE_NAME", "FIELD_NAME"');
  try
    while not VQuery.Eof do
    begin
      Add(pOut, fcsWarn, 'alignment-invalid', Trim(VQuery.Fields[0].AsString) + '.' + Trim(VQuery.Fields[1].AsString),
        'ALIGNMENT ' + VQuery.Fields[2].AsString + ' is none of NULL (the default), 0 left, 1 right, 2 center');
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ A grid column that names a table names a field of it. }
procedure CheckGridColumns(pConn: TFDConnection; pFields: TDictionary<string, string>; var pOut: TArray<TFrCheckFinding>);
var
  VQuery: TFDQuery;
begin
  VQuery := OpenQuery(pConn, 'SELECT "TABLE_NAME", "FIELD_NAME", "FORM_NAME", "VIEW_NAME", "COLUMN_NAME" FROM "DL_GRID_COLUMNS" ' +
    'WHERE "TABLE_NAME" IS NOT NULL ORDER BY "FORM_NAME", "VIEW_NAME", "COLUMN_INDEX", "COLUMN_NAME"');
  try
    while not VQuery.Eof do
    begin
      if not pFields.ContainsKey(Key(Trim(VQuery.Fields[0].AsString), Trim(VQuery.Fields[1].AsString))) then
        Add(pOut, fcsWarn, 'grid-column-unknown-field', 'grid ' + string.Join('.', [VQuery.Fields[2].AsString,
          VQuery.Fields[3].AsString, VQuery.Fields[4].AsString]), Trim(VQuery.Fields[0].AsString) + '.' +
          Trim(VQuery.Fields[1].AsString) + ' is not in DL_FIELDS_INFO');
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

type
  { One DL_RELATIONS row with its column pairs (';'-joined in POSITION order). }
  TRelationRow = record
    Name: string;
    Child: string;
    Parent: string;
    Source: string;
    ConstraintName: string;
    ParentKey: string;
    IsDefault: Boolean;
    ChildColumns: string;
    ParentColumns: string;
  end;

  { One DL_CONSTRAINTS row with its columns (';'-joined in POSITION order). }
  TConstraintRow = record
    TableName: string;
    Kind: string;
    RefTable: string;
    Columns: string;
  end;

function LoadInputs(pConn: TFDConnection): TArray<TFrFieldInput>;
var
  VQuery: TFDQuery;
  VInput: TFrFieldInput;
begin
  Result := nil;
  VQuery := OpenQuery(pConn, 'SELECT "TABLE_NAME", "FIELD_NAME", "BINDING", "ALIAS", "PATH", "TARGET_TABLE" FROM "DL_FIELD_INPUTS" ' +
    'ORDER BY "TABLE_NAME", "FIELD_NAME", "BINDING", "ALIAS"');
  try
    while not VQuery.Eof do
    begin
      VInput.TableName := Trim(VQuery.Fields[0].AsString);
      VInput.FieldName := Trim(VQuery.Fields[1].AsString);
      VInput.Binding := Trim(VQuery.Fields[2].AsString);
      VInput.Alias := Trim(VQuery.Fields[3].AsString);
      VInput.Path := Trim(VQuery.Fields[4].AsString);
      VInput.TargetTable := Trim(VQuery.Fields[5].AsString);
      Result := Result + [VInput];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ Name -> ';'-joined column list of one key table (RELATION_NAME / CONSTRAINT_NAME, POSITION, columns). }
procedure LoadColumnLists(pConn: TFDConnection; const pSql: string; pChild, pParent: TDictionary<string, string>);
var
  VQuery: TFDQuery;
  VName, VOld: string;
begin
  VQuery := OpenQuery(pConn, pSql);
  try
    while not VQuery.Eof do
    begin
      VName := UpperCase(Trim(VQuery.Fields[0].AsString));
      if not pChild.TryGetValue(VName, VOld) then
        VOld := '';
      pChild.AddOrSetValue(VName, VOld + IfThen(VOld = '', '', ';') + Trim(VQuery.Fields[1].AsString));
      if pParent <> nil then
      begin
        if not pParent.TryGetValue(VName, VOld) then
          VOld := '';
        pParent.AddOrSetValue(VName, VOld + IfThen(VOld = '', '', ';') + Trim(VQuery.Fields[2].AsString));
      end;
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

procedure LoadRelations(pConn: TFDConnection; pOut: TDictionary<string, TRelationRow>);
var
  VQuery: TFDQuery;
  VRel: TRelationRow;
  VChild, VParent: TDictionary<string, string>;
begin
  VChild := TDictionary<string, string>.Create;
  VParent := TDictionary<string, string>.Create;
  VQuery := nil;
  try
    LoadColumnLists(pConn, 'SELECT "RELATION_NAME", "CHILD_COLUMN", "PARENT_COLUMN" FROM "DL_RELATION_COLUMNS" ' +
      'ORDER BY "RELATION_NAME", "POSITION"', VChild, VParent);
    VQuery := OpenQuery(pConn, 'SELECT "RELATION_NAME", "CHILD_TABLE", "PARENT_TABLE", "SOURCE", "CONSTRAINT_NAME", "PARENT_KEY", ' +
      '"IS_DEFAULT" FROM "DL_RELATIONS" ORDER BY "RELATION_NAME"');
    while not VQuery.Eof do
    begin
      VRel.Name := Trim(VQuery.Fields[0].AsString);
      VRel.Child := Trim(VQuery.Fields[1].AsString);
      VRel.Parent := Trim(VQuery.Fields[2].AsString);
      VRel.Source := Trim(VQuery.Fields[3].AsString);
      VRel.ConstraintName := Trim(VQuery.Fields[4].AsString);
      VRel.ParentKey := Trim(VQuery.Fields[5].AsString);
      VRel.IsDefault := VQuery.Fields[6].AsBoolean;
      if not VChild.TryGetValue(UpperCase(VRel.Name), VRel.ChildColumns) then
        VRel.ChildColumns := '';
      if not VParent.TryGetValue(UpperCase(VRel.Name), VRel.ParentColumns) then
        VRel.ParentColumns := '';
      pOut.AddOrSetValue(UpperCase(VRel.Name), VRel);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
    VParent.Free;
    VChild.Free;
  end;
end;

procedure LoadConstraints(pConn: TFDConnection; pOut: TDictionary<string, TConstraintRow>);
var
  VQuery: TFDQuery;
  VRow: TConstraintRow;
  VColumns: TDictionary<string, string>;
  VName: string;
begin
  VColumns := TDictionary<string, string>.Create;
  VQuery := nil;
  try
    LoadColumnLists(pConn, 'SELECT "CONSTRAINT_NAME", "COLUMN_NAME" FROM "DL_CONSTRAINT_COLUMNS" ORDER BY "CONSTRAINT_NAME", "POSITION"',
      VColumns, nil);
    VQuery := OpenQuery(pConn, 'SELECT "CONSTRAINT_NAME", "TABLE_NAME", "KIND", "REF_TABLE" FROM "DL_CONSTRAINTS"');
    while not VQuery.Eof do
    begin
      VName := UpperCase(Trim(VQuery.Fields[0].AsString));
      VRow.TableName := Trim(VQuery.Fields[1].AsString);
      VRow.Kind := Trim(VQuery.Fields[2].AsString);
      VRow.RefTable := Trim(VQuery.Fields[3].AsString);
      if not VColumns.TryGetValue(VName, VRow.Columns) then
        VRow.Columns := '';
      pOut.AddOrSetValue(VName, VRow);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
    VColumns.Free;
  end;
end;

{ Design 2.3: SOURCE, columns, one default per pair, the parent key is a PK / UNIQUE on exactly the parent columns, an FK
  relation's constraint still says so. }
procedure CheckRelations(pRelations: TDictionary<string, TRelationRow>; pConstraints: TDictionary<string, TConstraintRow>;
  var pOut: TArray<TFrCheckFinding>);
var
  VNames: TArray<string>;
  VName, VWhere, VPair: string;
  VRel: TRelationRow;
  VCon: TConstraintRow;
  VDefaults: TDictionary<string, Integer>;
  VCount: Integer;
begin
  VNames := pRelations.Keys.ToArray;
  TArray.Sort<string>(VNames);
  VDefaults := TDictionary<string, Integer>.Create;
  try
    for VName in VNames do
    begin
      VRel := pRelations[VName];
      VWhere := 'relation ' + VRel.Name;
      if not MatchText(VRel.Source, [REPO_RELATION_FK, REPO_RELATION_FORM, REPO_RELATION_HAND]) then
        Add(pOut, fcsError, 'relation-source-invalid', VWhere, 'SOURCE ' + VRel.Source + ' is none of FK, FORM, HAND');
      if VRel.ChildColumns = '' then
        Add(pOut, fcsError, 'relation-no-columns', VWhere, 'the relation has no DL_RELATION_COLUMNS rows')
      else if not pConstraints.TryGetValue(UpperCase(VRel.ParentKey), VCon) then
        Add(pOut, fcsWarn, 'relation-key-unknown', VWhere, 'PARENT_KEY ' + VRel.ParentKey +
          ' is not in the schema facts (DL_CONSTRAINTS): run repo refresh-schema')
      else if not (MatchText(VCon.Kind, ['PK', 'UNIQUE']) and SameText(VCon.TableName, VRel.Parent) and
        (NormalKeys(VCon.Columns) = NormalKeys(VRel.ParentColumns))) then
        Add(pOut, fcsError, CODE_KEY_NOT_UNIQUE, VWhere, Format('PARENT_KEY %s is %s %s (%s), not a PK / UNIQUE of %s on %s',
          [VRel.ParentKey, VCon.Kind, VCon.TableName, VCon.Columns, VRel.Parent, VRel.ParentColumns]));
      if SameText(VRel.Source, REPO_RELATION_FK) then
      begin
        if VRel.ConstraintName = '' then
          Add(pOut, fcsError, 'relation-fk-missing', VWhere, 'SOURCE FK needs CONSTRAINT_NAME')
        else if not pConstraints.TryGetValue(UpperCase(VRel.ConstraintName), VCon) then
          Add(pOut, fcsWarn, 'relation-fk-gone', VWhere, 'the foreign key ' + VRel.ConstraintName +
            ' is not in the schema facts (dropped, or the schema was not read)')
        else if not (SameText(VCon.Kind, REPO_RELATION_FK) and SameText(VCon.TableName, VRel.Child) and
          SameText(VCon.RefTable, VRel.Parent) and (NormalKeys(VCon.Columns) = NormalKeys(VRel.ChildColumns))) then
          Add(pOut, fcsError, CODE_FK_MISMATCH, VWhere, Format('the constraint %s is %s %s -> %s (%s), the relation says %s -> %s (%s)',
            [VRel.ConstraintName, VCon.Kind, VCon.TableName, VCon.RefTable, VCon.Columns, VRel.Child, VRel.Parent, VRel.ChildColumns]));
      end;
      if VRel.IsDefault then
      begin
        VPair := UpperCase(VRel.Child) + ' -> ' + UpperCase(VRel.Parent);
        if not VDefaults.TryGetValue(VPair, VCount) then
          VCount := 0;
        VDefaults.AddOrSetValue(VPair, VCount + 1);
        if VCount = 1 then
          Add(pOut, fcsError, 'relation-two-defaults', 'relation pair ' + VPair, 'more than one relation is IS_DEFAULT for ' + VPair);
      end;
    end;
  finally
    VDefaults.Free;
  end;
end;

{ Design 2.3: the field row exists; PATH chains from the home table through DL_RELATIONS and ends at TARGET_TABLE; an
  override binding has a default binding with the same alias set. }
procedure CheckInputs(const pInputs: TArray<TFrFieldInput>; pRelations: TDictionary<string, TRelationRow>;
  pFields: TDictionary<string, string>; var pOut: TArray<TFrCheckFinding>);
var
  VInput: TFrFieldInput;
  VWhere, VAt, VStep, VSetKey, VOld, VDefault: string;
  VRel: TRelationRow;
  VBroken: Boolean;
  VSets: TDictionary<string, string>;
begin
  VSets := TDictionary<string, string>.Create;
  try
    for VInput in pInputs do
    begin
      VWhere := 'input ' + VInput.TableName + '.' + VInput.FieldName + IfThen(VInput.Binding = '', '', ' [' + VInput.Binding + ']') +
        ' ' + VInput.Alias;
      VSetKey := Key(VInput.TableName, VInput.FieldName) + '|' + UpperCase(VInput.Binding);
      if not VSets.TryGetValue(VSetKey, VOld) then
        VOld := '';
      VSets.AddOrSetValue(VSetKey, VOld + ';' + VInput.Alias);
      if not pFields.ContainsKey(Key(VInput.TableName, VInput.FieldName)) then
        Add(pOut, fcsError, 'input-no-field-row', VWhere, 'the input belongs to a field that is not in DL_FIELDS_INFO');
      VAt := VInput.TableName;
      VBroken := False;
      for VStep in SplitInputPath(VInput.Path) do
        if not pRelations.TryGetValue(UpperCase(VStep), VRel) then
        begin
          Add(pOut, fcsError, CODE_PATH_BROKEN, VWhere, 'PATH step ' + VStep + ' is no relation in DL_RELATIONS');
          VBroken := True;
          Break;
        end
        else if not SameText(VRel.Child, VAt) then
        begin
          Add(pOut, fcsError, CODE_PATH_BROKEN, VWhere, 'PATH step ' + VStep + ' starts at ' + VRel.Child + ', not at ' + VAt);
          VBroken := True;
          Break;
        end
        else
          VAt := VRel.Parent;
      if (not VBroken) and not SameText(VAt, VInput.TargetTable) then
        Add(pOut, fcsError, 'input-target-mismatch', VWhere, 'PATH ends at ' + VAt + ', TARGET_TABLE says ' + VInput.TargetTable);
    end;
    for VInput in pInputs do
    begin
      if VInput.Binding = '' then
        Continue;
      VSetKey := Key(VInput.TableName, VInput.FieldName) + '|';
      VWhere := 'input ' + VInput.TableName + '.' + VInput.FieldName + ' [' + VInput.Binding + ']';
      if not VSets.TryGetValue(VSetKey, VDefault) then
        Add(pOut, fcsError, 'binding-no-default', VWhere, 'an override binding needs the default binding (BINDING '''')')
      else if NormalKeys(VDefault) <> NormalKeys(VSets[VSetKey + UpperCase(VInput.Binding)]) then
        Add(pOut, fcsError, 'binding-alias-set', VWhere, 'the aliases (' + NormalKeys(VSets[VSetKey + UpperCase(VInput.Binding)]) +
          ') differ from the default binding''s (' + NormalKeys(VDefault) + ')')
      else
        Continue;
      VSets.AddOrSetValue(VSetKey + UpperCase(VInput.Binding), VDefault);
    end;
  finally
    VSets.Free;
  end;
end;

{ ---- schema 8 (1.63 RG-MODEL.2): the captured database facts ---------------------------------------------------- }

{ One fact rule: pSql returns (where, detail); every row is one finding "pMessage: detail". }
procedure FactRule(pConn: TFDConnection; pSeverity: TFrCheckSeverity; const pCode, pSql, pMessage: string;
  var pOut: TArray<TFrCheckFinding>);
var
  VQuery: TFDQuery;
begin
  VQuery := OpenQuery(pConn, pSql);
  try
    while not VQuery.Eof do
    begin
      Add(pOut, pSeverity, pCode, VQuery.Fields[0].AsString, pMessage + VQuery.Fields[1].AsString);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ Indices, identity / computed columns, table kinds and CHECK text; the last only once DL_META says the facts were
  captured (before that a NULL means "not captured yet"). }
procedure CheckFacts(pConn: TFDConnection; var pOut: TArray<TFrCheckFinding>);
const
  INDEX_TABLES = '(SELECT "INDEX_NAME", "TABLE_NAME" FROM "DL_INDICES" UNION ' +
    'SELECT "INDEX_NAME", "TABLE_NAME" FROM "DL_CONSTRAINTS" WHERE "INDEX_NAME" IS NOT NULL)';
  HAS_TABLE = 'EXISTS (SELECT 1 FROM "DL_FIELDS_INFO" F WHERE F."TABLE_NAME" = %s)';
begin
  FactRule(pConn, fcsError, 'index-unknown-table', 'SELECT ''index '' || I."INDEX_NAME", I."TABLE_NAME" FROM "DL_INDICES" I ' +
    'WHERE NOT ' + Format(HAS_TABLE, ['I."TABLE_NAME"']) + ' ORDER BY 1', 'the index belongs to a table with no field rows: ', pOut);
  FactRule(pConn, fcsError, 'index-segment-unknown-column', 'SELECT ''index '' || S."INDEX_NAME", T."TABLE_NAME" || ''.'' || ' +
    'S."COLUMN_NAME" FROM "DL_INDEX_SEGMENTS" S INNER JOIN ' + INDEX_TABLES + ' T ON T."INDEX_NAME" = S."INDEX_NAME" WHERE ' +
    Format(HAS_TABLE, ['T."TABLE_NAME"']) + ' AND NOT EXISTS (SELECT 1 FROM "DL_FIELDS_INFO" F WHERE F."TABLE_NAME" = ' +
    'T."TABLE_NAME" AND F."FIELD_NAME" = S."COLUMN_NAME") ORDER BY 1, 2', 'a segment names a column that is not in DL_FIELDS_INFO: ', pOut);
  FactRule(pConn, fcsWarn, 'index-segment-orphan', 'SELECT DISTINCT ''index '' || S."INDEX_NAME", S."INDEX_NAME" FROM ' +
    '"DL_INDEX_SEGMENTS" S WHERE S."INDEX_NAME" NOT IN (SELECT "INDEX_NAME" FROM ' + INDEX_TABLES + ') ORDER BY 1',
    'segments of an index that is neither in DL_INDICES nor a constraint''s INDEX_NAME: ', pOut);
  FactRule(pConn, fcsError, 'index-no-segments', 'SELECT ''index '' || I."INDEX_NAME", I."TABLE_NAME" FROM "DL_INDICES" I ' +
    'WHERE I."EXPRESSION_SOURCE" IS NULL AND NOT EXISTS (SELECT 1 FROM "DL_INDEX_SEGMENTS" S WHERE S."INDEX_NAME" = ' +
    'I."INDEX_NAME") ORDER BY 1', 'a column index without segments (and no COMPUTED BY expression) on ', pOut);
  FactRule(pConn, fcsError, 'identity-incomplete', 'SELECT "TABLE_NAME" || ''.'' || "FIELD_NAME", COALESCE("IDENTITY_TYPE", '''') ' +
    'FROM "DL_FIELDS_INFO" WHERE "IDENTITY_TYPE" IS NOT NULL AND ("IDENTITY_TYPE" NOT IN (0, 1) OR "IDENTITY_START" IS NULL ' +
    'OR "IDENTITY_INCREMENT" IS NULL) ORDER BY 1', 'IDENTITY_TYPE needs 0 (ALWAYS) or 1 (BY DEFAULT) with IDENTITY_START ' +
    'and IDENTITY_INCREMENT; type ', pOut);
  FactRule(pConn, fcsError, 'computed-with-default', 'SELECT "TABLE_NAME" || ''.'' || "FIELD_NAME", "COMPUTED_SOURCE" ' +
    'FROM "DL_FIELDS_INFO" WHERE "COMPUTED_SOURCE" IS NOT NULL AND ("DEFAULT_SOURCE" IS NOT NULL OR "IDENTITY_TYPE" IS NOT NULL) ' +
    'ORDER BY 1', 'a COMPUTED BY column has no DEFAULT and is no identity: ', pOut);
  FactRule(pConn, fcsError, 'relation-kind-invalid', Format('SELECT ''table '' || "TABLE_NAME", "RELATION_KIND" FROM ' +
    '"DL_TABLES_INFO" WHERE "RELATION_KIND" NOT IN (''%s'', ''%s'', ''%s'', ''%s'') ORDER BY 1', [REPO_RELKIND_PERSISTENT,
    REPO_RELKIND_EXTERNAL, REPO_RELKIND_GTT_PRESERVE, REPO_RELKIND_GTT_DELETE]),
    'RELATION_KIND is none of persistent, external, gtt-preserve, gtt-delete: ', pOut);
  FactRule(pConn, fcsError, 'external-file-mismatch', Format('SELECT ''table '' || "TABLE_NAME", "RELATION_KIND" FROM ' +
    '"DL_TABLES_INFO" WHERE ("RELATION_KIND" = ''%s'') <> ("EXTERNAL_FILE" IS NOT NULL) ORDER BY 1', [REPO_RELKIND_EXTERNAL]),
    'EXTERNAL_FILE is set exactly when RELATION_KIND is external; kind ', pOut);
  if GetRepoMeta(pConn, REPO_META_SCHEMA_FACTS_VERSION) <> '' then
    FactRule(pConn, fcsWarn, 'check-source-missing', 'SELECT "TABLE_NAME" || '' '' || "CONSTRAINT_NAME", "CONSTRAINT_NAME" ' +
      'FROM "DL_CONSTRAINTS" WHERE "KIND" = ''CHECK'' AND "CHECK_SOURCE" IS NULL ORDER BY 1',
      'the facts were captured but this CHECK has no text (a regeneration cannot write it): ', pOut);
end;

{ Schema 9 (1.67 TT-1, spec S4): True unless the text DFM names no component pDataset; a binary DFM is not scanned. }
function DfmDeclares(const pFile, pDataset: string): Boolean;
var
  VText: string;
begin
  VText := TFile.ReadAllText(pFile, TEncoding.ANSI);
  if VText.StartsWith(BINARY_DFM_SIGNATURE) or ((VText <> '') and (Ord(VText[1]) = BINARY_DFM_RESOURCE)) then
    Exit(True);
  Result := TRegEx.IsMatch(VText, '(?im)^\s*(object|inherited|inline)\s+' + TRegEx.Escape(pDataset) + '\s*:');
end;

{ Schema 9: a dataset home whose DFM is gone or no longer has the dataset (WARN); its rows are never deleted. }
procedure CheckHomes(pConn: TFDConnection; var pOut: TArray<TFrCheckFinding>);
var
  VHome: TFrDatasetHome;
  VFile, VWhy: string;
begin
  for VHome in LoadDatasetHomes(pConn) do
  begin
    VFile := if TPath.IsPathRooted(VHome.DfmPath) then VHome.DfmPath
      else TPath.Combine(DatasetHomeBaseFolder(pConn.Params.Database), VHome.DfmPath);
    VWhy := '';
    if not TFile.Exists(VFile) then
      VWhy := 'its DFM ' + VHome.DfmPath + ' is gone'
    else if not DfmDeclares(VFile, VHome.Dataset) then
      VWhy := 'its DFM ' + VHome.DfmPath + ' no longer has the dataset ' + VHome.Dataset;
    if VWhy <> '' then
      Add(pOut, fcsWarn, CODE_HOME_MISSING, 'home ' + VHome.Name, VWhy + '; its rows are kept (never deleted)');
  end;
end;

{ Schema 10 (1.69 TT-RECON-ENG): a DL_FIELD_PROVENANCE row whose field row is gone (WARN); the row is kept. }
{ 1.71 LOOKUPCACHE: the caches the lookup fields use whose origin is not known, one NOTE per cache. }
procedure CheckOrigins(pConn: TFDConnection; const pRows: TArray<TFieldRow>; const pHomes: TArray<string>;
  var pOut: TArray<TFrCheckFinding>);
var
  VHome: string;
  VRow: TFieldRow;
  VFields, VNotes: TArray<string>;
  VOrigin: TFrCacheOrigin;
  VOrigins: TArray<TFrCacheOrigin>;
begin
  for VHome in pHomes do
  begin
    VFields := nil;
    for VRow in pRows do
      if VRow.IsLookup and SameText(VRow.DestTable, VHome) then
        VFields := VFields + [VRow.TableName + '.' + VRow.FieldName];
    if VFields = nil then
      Continue;
    VOrigins := LoadCacheOrigins(pConn, VHome);
    VNotes := if VOrigins = nil then ['no origin is stored (run repo read-dfm with --db)'] else nil;
    for VOrigin in VOrigins do
      if not (VOrigin.SourceKnown or MatchText(VOrigin.Pattern, [FR_ORIGIN_FILE, FR_ORIGIN_ROWS])) then
        VNotes := VNotes + [(if VOrigin.FillRoutine = '' then '' else VOrigin.FillRoutine + ': ') + VOrigin.Note];
    if VNotes <> nil then
      Add(pOut, fcsNote, CODE_ORIGIN_UNKNOWN, 'home ' + VHome, 'the source of this lookup cache is not known: ' +
        string.Join('; ', VNotes) + '; used by ' + string.Join(', ', VFields));
  end;
end;

procedure CheckProvenance(pConn: TFDConnection; pFields: TDictionary<string, string>; var pOut: TArray<TFrCheckFinding>);
var
  VQuery: TFDQuery;
  VTable, VField, VProp: TField;
begin
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    VQuery.Open(SQL_PROVENANCE_KEYS);
    VTable := VQuery.Fields[0];
    VField := VQuery.Fields[1];
    VProp := VQuery.Fields[2];
    while not VQuery.Eof do
    begin
      if not pFields.ContainsKey(Key(VTable.AsString, VField.AsString)) then
        Add(pOut, fcsWarn, CODE_PROVENANCE_ORPHAN, VTable.AsString + '.' + VField.AsString + ' ' + VProp.AsString,
          'a reconciled property of a field the repository no longer has; the provenance row is kept');
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ Schema 11 (1.69 TT-DFM-EVENTS): a view event DL cannot write (ERROR), without code (ERROR), of a view the repository holds no
  columns of (WARN: the form was renamed or never read). The code is not checked for macros: it has none. }
procedure CheckViewEvents(pConn: TFDConnection; var pOut: TArray<TFrCheckFinding>);
var
  VEvent: TFrViewEvent;
  VType: TFrViewEventType;
  VWhere: string;
begin
  for VEvent in LoadViewEvents(pConn, '', '') do
  begin
    VWhere := 'view ' + VEvent.FormName + '.' + VEvent.ViewName + ' ' + VEvent.Event;
    if not FindViewEventType(VEvent.Event, VType) then
      Add(pOut, fcsError, CODE_VIEW_EVENT_UNKNOWN, VWhere, 'no handler signature is known for this view event');
    if Trim(VEvent.Code) = '' then
      Add(pOut, fcsError, CODE_VIEW_EVENT_EMPTY, VWhere, 'the row holds no code');
    if pConn.ExecSQLScalar(SQL_VIEW_COLUMNS, [VEvent.FormName, VEvent.ViewName]) = 0 then
      Add(pOut, fcsWarn, CODE_VIEW_EVENT_ORPHAN, VWhere, 'DL_GRID_COLUMNS holds no column of this view');
  end;
end;

{ 1.70 TTSLICE2: the DFMs to compare: pDfms, then the DFM of every dataset home (schema 9); absolute, each once. }
function CalcOrderDfms(pConn: TFDConnection; const pDfms: TArray<string>; pWithHomes: Boolean): TArray<string>;
var
  VFile: string;
  VHome: TFrDatasetHome;
begin
  Result := nil;
  for VFile in pDfms do
    if not MatchText(TPath.GetFullPath(VFile), Result) then
      Result := Result + [TPath.GetFullPath(VFile)];
  if not pWithHomes then
    Exit;
  for VHome in LoadDatasetHomes(pConn) do
  begin
    VFile := if TPath.IsPathRooted(VHome.DfmPath) then VHome.DfmPath
      else TPath.Combine(DatasetHomeBaseFolder(pConn.Params.Database), VHome.DfmPath);
    if not MatchText(TPath.GetFullPath(VFile), Result) then
      Result := Result + [TPath.GetFullPath(VFile)];
  end;
end;

{ 1.70 TTSLICE2: calc-order. pTables = upper-case table names the repository has rows of; pEdges = CheckBodies' edges.
  1.71: pScan's early reads; a read that a dependency finding covers is not reported again. }
procedure CheckCalcOrder(const pDfms: TArray<string>; pTables: TDictionary<string, Boolean>;
  pEdges: TDictionary<string, TArray<string>>; const pScan: TFrCalcReadScan; var pOut: TArray<TFrCheckFinding>);
var
  VDfm, VUnit, VUnitText, VTable, VCandidate, VPrefix, VEdgeKey, VDep, VWhere: string;
  VBytes: TBytes;
  VHandler: TFrCalcHandler;
  VDeps: TDictionary<string, TArray<string>>;
  VSame: TArray<string>;
  VIssue: TFrCalcOrderIssue;
  VIssues: TArray<TFrCalcOrderIssue>;
  VRead: TFrEarlyCalcRead;
  VReads: TArray<TFrEarlyCalcRead>;
  VHandlers: TArray<TFrCalcHandler>;
begin
  for VDfm in pDfms do
  begin
    VUnit := TPath.ChangeExtension(VDfm, '.pas');
    if not (TFile.Exists(VDfm) and TFile.Exists(VUnit)) then
      Continue;
    VBytes := TFile.ReadAllBytes(VDfm);
    try
      VHandlers := CalcHandlersOf(VBytes, VDfm);
    except  // dl:ok try-except-swallowed@3cf0 -- REVIEWED 2026-12-18 TTSLICE2: calc-order skips a DFM it cannot parse (documented on CheckRepository); the other checks of repo check still run
      on EDfmWriteError do
        Continue;
    end;
    if Length(VHandlers) = 0 then
      Continue;
    VUnitText := TFile.ReadAllText(VUnit, TEncoding.ANSI);
    VReads := if Assigned(pScan) then pScan(VUnit) else nil;
    for VHandler in VHandlers do
    begin
      VTable := '';
      for VCandidate in VHandler.Tables do
        if (VTable = '') and pTables.ContainsKey(UpperCase(VCandidate)) then
          VTable := VCandidate;
      VWhere := 'handler ' + ExtractFileName(VDfm) + ' ' + VHandler.Dataset + '.OnCalcFields ' + (if VTable = '' then '' else VTable + '.');
      VPrefix := UpperCase(VTable) + '.';
      VDeps := TDictionary<string, TArray<string>>.Create;
      try
        for VEdgeKey in pEdges.Keys do
          if VEdgeKey.StartsWith(VPrefix) then
          begin
            VSame := nil;
            for VDep in pEdges[VEdgeKey] do
              if VDep.StartsWith(VPrefix) then
                VSame := VSame + [VDep.Substring(Length(VPrefix))];
            VDeps.AddOrSetValue(VEdgeKey.Substring(Length(VPrefix)), VSame);
          end;
        VIssues := CalcOrderIssues(VBytes, VDfm, VUnitText, VHandler, VDeps); // no table = no dependencies = no issue
        for VIssue in VIssues do
          Add(pOut, fcsWarn, CODE_CALC_ORDER, VWhere + VIssue.Field, Format(MSG_CALC_ORDER, [VHandler.Handler, ExtractFileName(VUnit), VIssue.FieldLine,
            VIssue.Field, VIssue.Input, VIssue.InputLine, VIssue.Input, VIssue.Field, VIssue.Input]));
        for VRead in UncoveredReads(VReads, VUnitText, VHandler.Dataset, VIssues) do
          Add(pOut, fcsWarn, CODE_CALC_ORDER, VWhere + VRead.Field, Format(MSG_CALC_READ, [VHandler.Handler, ExtractFileName(VUnit),
            VRead.Line, VRead.Field, VRead.Field]));
      finally
        VDeps.Free;
      end;
    end;
  end;
end;

function CheckRepository(pConn: TFDConnection; const pDfms: TArray<string> = nil; const pScan: TFrCalcReadScan = nil): TArray<TFrCheckFinding>;
var
  VVersion: Integer;
  VRows: TArray<TFieldRow>;
  VFields: TDictionary<string, string>;
  VEdges: TDictionary<string, TArray<string>>;
  VAliases: TDictionary<string, TArray<string>>;
  VTargets: TDictionary<string, string>;
  VRelations: TDictionary<string, TRelationRow>;
  VConstraints: TDictionary<string, TConstraintRow>;
  VInputs: TArray<TFrFieldInput>;
  VInput: TFrFieldInput;
  VDeclared: TArray<string>;
  VRow: TFieldRow;
  VEvent: TFrEventColumn;
  VMaps: TInputMaps;
  VTables: TDictionary<string, Boolean>;
  VHome: TFrDatasetHome;
  VHomes: TArray<string>;
begin
  Result := nil;
  VVersion := RepoSchemaVersion(pConn);
  VHomes := nil;
  for VHome in LoadDatasetHomes(pConn) do
    VHomes := VHomes + [VHome.Name];
  VRows := LoadRows(pConn, VVersion >= VERSION_MODEL);
  VFields := TDictionary<string, string>.Create;
  VEdges := TDictionary<string, TArray<string>>.Create;
  VAliases := nil;
  VTargets := TDictionary<string, string>.Create;
  VRelations := TDictionary<string, TRelationRow>.Create;
  VConstraints := TDictionary<string, TConstraintRow>.Create;
  VTables := TDictionary<string, Boolean>.Create;
  try
    for VRow in VRows do
      VFields.AddOrSetValue(Key(VRow.TableName, VRow.FieldName), VRow.TableName + '.' + VRow.FieldName);
    VInputs := nil;
    if VVersion >= VERSION_CROSS_TABLE then
    begin
      VAliases := TDictionary<string, TArray<string>>.Create;
      VInputs := LoadInputs(pConn);
      for VInput in VInputs do
        if VInput.Binding = '' then
        begin
          if not VAliases.TryGetValue(Key(VInput.TableName, VInput.FieldName), VDeclared) then
            VDeclared := nil;
          VAliases.AddOrSetValue(Key(VInput.TableName, VInput.FieldName), VDeclared + [VInput.Alias]);
          VTargets.AddOrSetValue(AliasKey(VInput.TableName, VInput.FieldName, VInput.Alias), VInput.TargetTable);
        end;
    end;
    VMaps.Aliases := VAliases;
    VMaps.Targets := VTargets;
    CheckKindFlags(VRows, Result);
    CheckLookups(VRows, VFields, VHomes, Result);
    CheckBodies(VRows, VFields, VAliases, VTargets, VEdges, Result);
    CheckCycles(VEdges, VFields, Result);
    if VVersion >= VERSION_MODEL then
      CheckLayoutEvents(pConn, VVersion >= VERSION_EVENT_COLUMNS, VFields, VMaps, Result);
    if VVersion >= VERSION_EVENT_COLUMNS then
    begin
      for VEvent in FR_EVENT_COLUMNS do
        CheckEventColumn(pConn, VEvent.Column, VFields, VMaps, Result);
      CheckAlignment(pConn, Result);
      CheckGridColumns(pConn, VFields, Result);
    end;
    if VVersion >= VERSION_CROSS_TABLE then
    begin
      LoadRelations(pConn, VRelations);
      LoadConstraints(pConn, VConstraints);
      CheckInputs(VInputs, VRelations, VFields, Result);
      CheckRelations(VRelations, VConstraints, Result);
    end;
    if VVersion >= REPO_SCHEMA_VERSION_REGEN then
      CheckFacts(pConn, Result);
    if VVersion >= REPO_SCHEMA_VERSION_HOMES then
      CheckHomes(pConn, Result);
    if VVersion >= REPO_SCHEMA_VERSION_PROVENANCE then
      CheckProvenance(pConn, VFields, Result);
    if VVersion >= REPO_SCHEMA_VERSION_VIEW_EVENTS then
      CheckViewEvents(pConn, Result);
    if VVersion >= REPO_SCHEMA_VERSION_ORIGINS then
      CheckOrigins(pConn, VRows, VHomes, Result);
    for VRow in VRows do
      VTables.AddOrSetValue(UpperCase(VRow.TableName), True);
    CheckCalcOrder(CalcOrderDfms(pConn, pDfms, VVersion >= REPO_SCHEMA_VERSION_HOMES), VTables, VEdges, pScan, Result);
  finally
    VTables.Free;
    VConstraints.Free;
    VRelations.Free;
    VTargets.Free;
    VAliases.Free;
    VEdges.Free;
    VFields.Free;
  end;
end;

function SeverityName(pSeverity: TFrCheckSeverity): string;
const
  NAMES: array[TFrCheckSeverity] of string = ('ERROR', 'WARN', 'NOTE');
begin
  Result := NAMES[pSeverity];
end;

function CountSeverity(const pFindings: TArray<TFrCheckFinding>; pSeverity: TFrCheckSeverity): Integer;
var
  VFinding: TFrCheckFinding;
begin
  Result := 0;
  for VFinding in pFindings do
    if VFinding.Severity = pSeverity then
      Inc(Result);
end;

function CheckProblems(const pFindings: TArray<TFrCheckFinding>): Integer;
begin
  Result := Length(pFindings) - CountSeverity(pFindings, fcsNote);
end;

function RenderCheckText(const pFindings: TArray<TFrCheckFinding>): TArray<string>;
var
  VFinding: TFrCheckFinding;
  VNotes: Integer;
  VSummary: string;
begin
  Result := nil;
  for VFinding in pFindings do
    Result := Result + [Format('%s %s %s: %s', [SeverityName(VFinding.Severity), VFinding.Code, VFinding.Where,
      VFinding.Message])];
  VNotes := CountSeverity(pFindings, fcsNote);
  VSummary := if CheckProblems(pFindings) = 0 then 'check: clean'
    else Format('check: %d findings (%d errors, %d warnings)', [CheckProblems(pFindings), CountSeverity(pFindings, fcsError),
      CountSeverity(pFindings, fcsWarn)]);
  if VNotes > 0 then
    VSummary := VSummary + Format(', %d note%s', [VNotes, if VNotes = 1 then '' else 's']);
  Result := Result + [VSummary];
end;

function RenderCheckJson(const pFindings: TArray<TFrCheckFinding>): string;
var
  VRoot, VItem: TJSONObject;
  VList: TJSONArray;
  VFinding: TFrCheckFinding;
begin
  VRoot := TJSONObject.Create;
  try
    VList := TJSONArray.Create;
    VRoot.AddPair('findings', VList);
    for VFinding in pFindings do
    begin
      VItem := TJSONObject.Create;
      VItem.AddPair('severity', LowerCase(SeverityName(VFinding.Severity)));
      VItem.AddPair('code', VFinding.Code);
      VItem.AddPair('where', VFinding.Where);
      VItem.AddPair('message', VFinding.Message);
      VList.AddElement(VItem);
    end;
    VRoot.AddPair('errors', TJSONNumber.Create(CountSeverity(pFindings, fcsError)));
    VRoot.AddPair('warnings', TJSONNumber.Create(CountSeverity(pFindings, fcsWarn)));
    VRoot.AddPair('notes', TJSONNumber.Create(CountSeverity(pFindings, fcsNote)));
    Result := VRoot.ToJSON;
  finally
    VRoot.Free;
  end;
end;

end.
