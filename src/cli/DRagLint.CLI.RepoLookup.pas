unit DRagLint.CLI.RepoLookup;

{ drag-lint 1.62 -- `repo lookup-source`: which dataset a lookup field may take its values from (spec
  docs\superpowers\specs\2026-12-01-fieldrepo-lookup-source-design.md section 6.2; contract
  2026-12-01-contracts-162.md sections 3 and 4). Report only: writes nothing. Owned by lane LOOKUP-RES (the scaffold
  was LOOKUP-SPEC's commit 1). }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_LOOKUP_SUBS = ', lookup-source';

/// <summary>True for the sub-verb this unit runs: lookup-source.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoLookupVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsV162LaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_NAME)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoLookupSub(const pSub: string): Boolean;

/// <summary>Runs `repo lookup-source (--table T | --form F.dfm | --tables) [--field Dataset.Field] (--repo R |
/// --project P) [--db INDEX] [--server-unit FILE] [--explain] [--fail-on blocked|ranked] [--json]`.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project); opened read-only.</param>
/// <param name="pJson">--json: one `lookup-source/1` object instead of text.</param>
/// <returns>0 = the report was printed (any status); 1 = bad arguments, or a repository / DFM / index error (the
/// message is on stderr); 2 = only with --fail-on, when the worst status reaches it (ranked: RANKED or BLOCKED;
/// blocked: BLOCKED).</returns>
/// <remarks>
/// The index is --db, else `&lt;project folder&gt;\_D-RAG\&lt;project base name&gt;.sqlite` of --project when it
/// exists, else none (the report then says `index: none`). Settings: fieldrepo.lookup.* of the project settings
/// (--project, else the repository's folder). --server-unit (1.63 K5, with --form or --table): the ORM3 server cache
/// unit whose region DL-LOOKUP-TABLES proves the server's lookup route per table (`server: route for <T> proved |
/// not served | not known -- <reason>`; JSON `server`); read only, never written; without it the output is the
/// 1.62 output. Not thread-safe; reads ParamStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoLookup.ReadArgs, DRagLint.CLI.RepoLookup.Run, Writeln</para>
/// <para>Returns: EXIT_FAIL; Run(pSub, pPath, VArgs)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoLookup.ReadArgs"/>
/// <seealso cref="DRagLint.CLI.RepoLookup.Run"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoLookupVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Core.CmdArgs, System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  DRagLint.Core.Model, // dl:unit DRagLint.Core.Model accepted -- DRAG_HOME_DIR names the _D-RAG folder of a project index
  DRagLint.FieldRepo.Schema, // dl:unit DRagLint.FieldRepo.Schema accepted -- Schema owns the repository column names; the verb reads LOOKUP_DATASET by that name
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.LookupTier, // dl:unit DRagLint.FieldRepo.LookupTier accepted -- the lookup row filter is the tier contract (contracts-162 2.6) every lookup reader shares
  DRagLint.FieldRepo.LookupFacts,
  DRagLint.FieldRepo.LookupTables,
  DRagLint.FieldRepo.LookupSource,
  DRagLint.Project.Settings;

const
  SUB_NAME = 'lookup-source';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_REACHED = 2;
  SCHEMA_ID = 'lookup-source/1';
  STATUS_TEXT: array[TLookupStatus] of string = ('PROVED', 'ACCEPTED', 'RANKED', 'LAYER', 'BLOCKED');
  { --fail-on: how bad a status is }
  STATUS_SEVERITY: array[TLookupStatus] of Integer = (0, 0, 2, 1, 3);
  SEVERITY_RANKED = 2;
  SEVERITY_BLOCKED = 3;
  PROOF_TEXT: array[TLookupProof] of string = ('proved', 'accepted', 'ranked', 'filtered');
  ORIGIN_TEXT: array[TLookupOrigin] of string = ('same form', 'inherited', 'data module in uses',
    'data module not in uses', 'frame', 'code-created');
  WIRING_TEXT: array[TLookupWiring] of string = ('dfm', 'code');
  OPENED_TEXT: array[TLookupOpened] of string = ('?', 'opened', 'not opened');
  OPENED_JSON: array[TLookupOpened] of string = ('unknown', 'yes', 'no');
  ROUTE_TEXT: array[TLookupRouteState] of string = ('proved', 'not served', 'not known');
  ROUTE_JSON: array[TLookupRouteState] of string = ('proved', 'not served', 'unknown');
  NO_ROWS = -1;
  LIMITS_TEXT = 'the code proof covers the project''s indexed code: loops over Components[] / DataSetCount, RTTI ' +
    '(SetPropValue) and code outside the index (packages, other executables) are not searched';

type
  { One lookup of the report: the repository row and its resolution. }
  TReportLookup = record
    Key: string;
    Value: string;
    Resolution: TLookupResolution;
  end;

  TRunArgs = record
    Table, Form, Field, FailOn, ServerUnit: string;
    Tables, Explain, Json: Boolean;
  end;

function IsRepoLookupSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
end;

function ArgFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

function ArgValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Exit(if ParamStr(VI + 1).StartsWith('--') then '' else ParamStr(VI + 1));  // a following flag is not the value
end;

{ The index of the run: --db, else the project's own index. }
function IndexDbs: TArray<string>;
var
  VDb, VProject: string;
begin
  Result := nil;
  VDb := ArgValue('--db');
  if VDb <> '' then
  begin
    if not FileExists(VDb) then
      raise ERepoError.Create('the --db index does not exist: ' + VDb);
    Result := [ExpandFileName(VDb)];
    Exit;
  end;
  VProject := ArgValue('--project');
  if VProject = '' then
    Exit;
  VDb := TPath.Combine(TPath.Combine(ExtractFilePath(ExpandFileName(VProject)), DRAG_HOME_DIR),
    TPath.GetFileNameWithoutExtension(VProject) + '.sqlite');
  if FileExists(VDb) then
    Result := [VDb];
end;

function ReadSettings(const pRepoPath: string; out pSource: string): TLookupSettings;
var
  VStore: TProjectSettings;
begin
  pSource := '';
  VStore := TProjectSettings.Create(TProjectSettings.ResolveAnchor(ArgValue('--project'), pRepoPath, '', ''));
  try
    Result := ReadLookupSettings(VStore);
    if Result.Tier > 0 then
      pSource := ExtractFileName(VStore.ProjectFile);
  finally
    VStore.Free;
  end;
end;

function FieldText(pQuery: TFDQuery; const pName: string): string;
begin
  Result := if pQuery.FindField(pName) = nil then '' else Trim(pQuery.FieldByName(pName).AsString);
end;

{ The lookups of a form the repository holds: for each dataset of the form whose table is known, the rows of that
  table with a DESTTABLE. }
function FormLookups(pRepo: TFDConnection; const pArgs: TRunArgs; const pOptions: TLookupOptions): TArray<TReportLookup>;
var
  VForm: TDfmrForm;
  VDataset: TDfmrDataset;
  VField: TDfmrField;
  VTable, VWhy: string;
  VQuery: TFDQuery;
  VOne: TReportLookup;
  VRequest: TLookupRequest;
begin
  Result := nil;
  VForm := LoadDfmForm(pArgs.Form);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.SQL.Text := 'SELECT * FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T) ' +
      'AND ' + LOOKUP_ROW_WHERE + ' ORDER BY "FIELD_NAME"';
    for VDataset in VForm.Datasets do
    begin
      VTable := TableOfRef(pArgs.Form, VDataset.Name, pOptions, VWhy);
      if VTable = '' then
        Continue;
      VQuery.Close;
      BindText(VQuery.ParamByName('T'), VTable);
      VQuery.Open;  // dl:ok query-in-loop@8761 -- one parameterised query re-opened per dataset of ONE form (a handful); the rows per dataset are what the loop resolves, a set read would need the table of every dataset first
      while not VQuery.Eof do
      begin
        VRequest := Default(TLookupRequest);
        VRequest.FormFile := pArgs.Form;
        VRequest.DatasetName := VDataset.Name;
        VRequest.FieldName := FieldText(VQuery, 'FIELD_NAME');
        VRequest.Table := FieldText(VQuery, 'DESTTABLE');
        VRequest.Stored := FieldText(VQuery, REPO_COL_LOOKUP_DATASET);
        for VField in VDataset.Fields do
          if SameText(VField.FieldName, VRequest.FieldName) then
            VRequest.Current := VField.LookupDataSet;
        if ((pArgs.Table = '') or SameText(pArgs.Table, VRequest.Table))
          and ((pArgs.Field = '') or SameText(pArgs.Field, VDataset.Name + '.' + VRequest.FieldName)) then
        begin
          VOne.Key := FieldText(VQuery, 'DESTKEY');
          VOne.Value := FieldText(VQuery, 'DESTVALUE');
          VOne.Resolution := ResolveLookupSource(VRequest, pOptions);
          Result := Result + [VOne];
        end;
        VQuery.Next;
      end;
    end;
  finally
    VQuery.Free;
  end;
end;

{ ---- text ---- }

function CandidateLine(pRank: Integer; const pCand: TLookupCandidate): string;
var
  VFirst: string;
begin
  VFirst := if Length(pCand.Reasons) > 0 then (if pCand.Reasons[0].FileName <> '' then Format('%s:%d %s',
    [ExtractFileName(pCand.Reasons[0].FileName), pCand.Reasons[0].Line, pCand.Reasons[0].Text]) else pCand.Reasons[0].Text)
    else '';
  if pCand.Proof = lpFiltered then
    Exit(Format('  -  filtered  %s  %s  %s', [pCand.RefName, ORIGIN_TEXT[pCand.Origin], VFirst]));
  Result := Format('  %d  %s  %s  %s  %s  %s', [pRank, if pCand.DfmOnly and (pCand.Proof = lpProved) then 'proved (DFM only)'
    else PROOF_TEXT[pCand.Proof], if pCand.RefName <> '' then pCand.RefName else pCand.FieldQName,
    ORIGIN_TEXT[pCand.Origin], WIRING_TEXT[pCand.Wiring], OPENED_TEXT[pCand.Opened]]);
  if pCand.IsStored then
    Result := Result + '  stored';
  if pCand.IsCurrent then
    Result := Result + '  current';
  if (pCand.Proof = lpRanked) and (VFirst <> '') then
    Result := Result + '  doubt: ' + VFirst;
end;

function ChosenText(const pRes: TLookupResolution): string;
begin
  if pRes.Chosen >= 0 then
    Result := pRes.Candidates[pRes.Chosen].RefName
  else if pRes.Status = lsLayer then
    Result := if pRes.Fallback.Kind = 'layer' then 'lookup layer' else if pRes.Fallback.Kind = 'query' then 'TFDQuery'
      else 'TFDTable'
  else
    Result := '-';
end;

function FallbackText(const pRes: TLookupResolution): string;
begin
  if pRes.Fallback.Tier = 0 then
    Result := 'none  not available: ' + pRes.Fallback.Reason
  else
  begin
    Result := Format('tier %d (%s)', [pRes.Fallback.Tier, pRes.Fallback.Kind]);
    if pRes.Status in [lsProved, lsAccepted] then
      Result := Result + '  not needed'
    else if pRes.Fallback.Available then
      Result := Result + '  offered'
    else
      Result := Result + '  not available: ' + pRes.Fallback.Reason;
  end;
end;

{ K5: the route line of one table. }
function RouteText(const pServerUnit, pTable: string): string;
var
  VRoute: TLookupRoute;
begin
  VRoute := LookupRouteProof(pServerUnit, pTable);
  Result := 'server: route for ' + pTable + ' ' + ROUTE_TEXT[VRoute.State] + (if VRoute.State = rsUnknown then
    ' -- ' + VRoute.Reason else ' (' + ExtractFileName(pServerUnit) + ')');
end;

{ K5: prints the route line of one table; nothing without --server-unit. }
procedure WriteRoute(const pServerUnit, pTable, pIndent: string);
begin
  if pServerUnit <> '' then
    Writeln(pIndent, RouteText(pServerUnit, pTable));
end;

{ K5: adds the route of one table as `server`; nothing without --server-unit. }
procedure AddRoute(pObject: TJSONObject; const pServerUnit, pTable: string);
var
  VRoute: TLookupRoute;
begin
  if pServerUnit = '' then
    Exit;
  VRoute := LookupRouteProof(pServerUnit, pTable);
  pObject.AddPair('server', TJSONObject.Create.AddPair('unit', pServerUnit).AddPair('table', pTable)
    .AddPair('route', ROUTE_JSON[VRoute.State]).AddPair('reason', VRoute.Reason));
end;

procedure PrintLookup(const pOne: TReportLookup; pExplain: Boolean; const pServerUnit: string);
var
  VRes: TLookupResolution;
  VI, VRank: Integer;
  VEvidence: TLookupEvidence;
  VWarning: string;
begin
  VRes := pOne.Resolution;
  Writeln(Format('lookup %s %s.%s -> %s (key %s, value %s)', [ExtractFileName(VRes.Request.FormFile),
    VRes.Request.DatasetName, VRes.Request.FieldName, VRes.Request.Table, if pOne.Key <> '' then pOne.Key else 'pk',
    pOne.Value]));
  Writeln('  status: ', STATUS_TEXT[VRes.Status], '  ', ChosenText(VRes), if VRes.Reason <> '' then '  -- ' + VRes.Reason else '');
  VRank := 0;
  for VI := 0 to High(VRes.Candidates) do
  begin
    if VRes.Candidates[VI].Proof <> lpFiltered then
      Inc(VRank);
    Writeln(CandidateLine(VRank, VRes.Candidates[VI]));
    if pExplain then
      for VEvidence in VRes.Candidates[VI].Reasons do
        Writeln('      reason: ', if VEvidence.FileName <> '' then Format('%s:%d ', [VEvidence.FileName, VEvidence.Line])
          else '', VEvidence.Text);
  end;
  Writeln('  fallback: ', FallbackText(VRes));
  WriteRoute(pServerUnit, VRes.Request.Table, '  ');
  if (not VRes.Review.Accepted) and (VRes.Review.MarkerText <> '') and (VRes.Status = lsRanked) then
    Writeln(Format('  review: add to %s:%d  %s', [ExtractFileName(VRes.Review.UnitFile), VRes.Review.Line,
      VRes.Review.MarkerText]));
  for VWarning in VRes.Warnings do
    Writeln('  warning: ', VWarning);
end;

{ ---- json ---- }

function CandidateJson(const pCand: TLookupCandidate): TJSONObject;
var
  VReasons: TJSONArray;
  VEvidence: TLookupEvidence;
begin
  Result := TJSONObject.Create;
  Result.AddPair('ref', pCand.RefName);
  Result.AddPair('fieldQName', pCand.FieldQName);
  Result.AddPair('class', pCand.ComponentClass);
  Result.AddPair('ownerFile', pCand.OwnerFile);
  Result.AddPair('origin', ORIGIN_TEXT[pCand.Origin]);
  Result.AddPair('wiring', WIRING_TEXT[pCand.Wiring]);
  Result.AddPair('proof', PROOF_TEXT[pCand.Proof]);
  Result.AddPair('dfmOnly', TJSONBool.Create(pCand.DfmOnly));
  Result.AddPair('opened', OPENED_JSON[pCand.Opened]);
  Result.AddPair('current', TJSONBool.Create(pCand.IsCurrent));
  Result.AddPair('stored', TJSONBool.Create(pCand.IsStored));
  Result.AddPair('needsUses', pCand.NeedsUses);
  VReasons := TJSONArray.Create;
  for VEvidence in pCand.Reasons do
    VReasons.Add(TJSONObject.Create.AddPair('kind', VEvidence.Kind).AddPair('filtered', TJSONBool.Create(VEvidence.Filtered))
      .AddPair('text', VEvidence.Text).AddPair('file', VEvidence.FileName).AddPair('line', TJSONNumber.Create(VEvidence.Line)));
  Result.AddPair('reasons', VReasons);
end;

function StringArray(const pList: TArray<string>): TJSONArray;
var
  VItem: string;
begin
  Result := TJSONArray.Create;
  for VItem in pList do
    Result.Add(VItem);
end;

{ The resolution object of the lookup-source/1 JSON. }
function ResolutionJson(const pRes: TLookupResolution): TJSONObject;
var
  VCands: TJSONArray;
  VCand: TLookupCandidate;
begin
  Result := TJSONObject.Create;
  Result.AddPair('status', LowerCase(STATUS_TEXT[pRes.Status]));
  if pRes.Chosen >= 0 then
    Result.AddPair('chosen', pRes.Candidates[pRes.Chosen].RefName)
  else
    Result.AddPair('chosen', TJSONNull.Create);
  Result.AddPair('checked', TJSONBool.Create(pRes.Checked));
  Result.AddPair('reason', pRes.Reason);
  VCands := TJSONArray.Create;
  for VCand in pRes.Candidates do
    VCands.Add(CandidateJson(VCand));
  Result.AddPair('candidates', VCands);
  Result.AddPair('review', TJSONObject.Create.AddPair('unit', pRes.Review.UnitFile)
    .AddPair('line', TJSONNumber.Create(pRes.Review.Line)).AddPair('accepted', TJSONBool.Create(pRes.Review.Accepted))
    .AddPair('marker', pRes.Review.MarkerText));
  Result.AddPair('fallback', TJSONObject.Create.AddPair('tier', TJSONNumber.Create(pRes.Fallback.Tier))
    .AddPair('kind', pRes.Fallback.Kind).AddPair('available', TJSONBool.Create(pRes.Fallback.Available))
    .AddPair('reason', pRes.Fallback.Reason).AddPair('ref', pRes.Fallback.RefName));
  Result.AddPair('warnings', StringArray(pRes.Warnings));
end;

{ ---- the run ---- }

function ReadArgs(pJson: Boolean; out pError: string): TRunArgs;
begin
  pError := '';
  Result.Json := pJson;
  Result.Table := ArgValue('--table');
  Result.Form := ArgValue('--form');
  Result.Field := ArgValue('--field');
  Result.Tables := ArgFlag('--tables');
  Result.Explain := ArgFlag('--explain');
  Result.FailOn := LowerCase(ArgValue('--fail-on'));
  Result.ServerUnit := ArgValue('--server-unit');
  if (Result.Table = '') and (Result.Form = '') and not Result.Tables then
    pError := 'give --table <T>, --form <file.dfm> or --tables'
  else if Result.Tables and ((Result.Table <> '') or (Result.Form <> '')) then
    pError := '--tables takes no --table / --form'
  else if (Result.Field <> '') and (Result.Form = '') then
    pError := '--field <Dataset.Field> needs --form'
  else if (Result.Form <> '') and not FileExists(Result.Form) then
    pError := 'the --form DFM does not exist: ' + Result.Form
  else if Result.Tables and (Result.ServerUnit <> '') then
    pError := '--server-unit takes --form or --table'
  else if ArgFlag('--server-unit') and (Result.ServerUnit = '') then
    pError := '--server-unit needs the server cache unit (uDLLookupCache_SERVER.PAS)'
  else if (Result.FailOn <> '') and (Result.FailOn <> 'blocked') and (Result.FailOn <> 'ranked') then
    pError := '--fail-on takes blocked or ranked';
end;

function Run(const pSub, pPath: string; const pArgs: TRunArgs): Integer;  // dl:ok cyclomatic-complexity@6a3e, cognitive-complexity@55fe -- Run is the verb's single dispatch over --form / --table / --tables x text / json / explain; each branch is one call
var
  VOptions: TLookupOptions;
  VDbs: TArray<string>;
  VSource, VWarning: string;
  VRepo: TFDConnection;
  VLookups: TArray<TReportLookup>;
  VHolders: TArray<TLookupCandidate>;
  VTables: TArray<TLookupTableInfo>;
  VOne: TReportLookup;
  VCounts: array[TLookupStatus] of Integer;
  VStatus: TLookupStatus;
  VWorst, VI, VFromSettings: Integer;
  VRoot, VItem: TJSONObject;
  VList: TJSONArray;
  VRows: Int64;
begin
  if not TFile.Exists(pPath) then
    raise ERepoError.Create('the repository does not exist (run repo init first): ' + pPath);
  VOptions := Default(TLookupOptions);
  VOptions.Settings := ReadSettings(pPath, VSource);
  VOptions.Explain := pArgs.Explain;
  VDbs := IndexDbs;
  VOptions.Facts := if Length(VDbs) > 0 then ILookupFacts(TIndexLookupFacts.Create(VDbs, VOptions.Settings))
    else ILookupFacts(TNoLookupFacts.Create);
  VLookups := nil;
  VHolders := nil;
  VTables := nil;
  VRepo := OpenRepository(pPath, True);
  try
    if pArgs.Tables then
      VTables := LookupTables(VRepo, VOptions.Settings)
    else if pArgs.Form <> '' then
      VLookups := FormLookups(VRepo, pArgs, VOptions)
    else
      VHolders := HoldersOfTable(pArgs.Table, VOptions);
  finally
    VRepo.Free;
  end;
  for VStatus := Low(TLookupStatus) to High(TLookupStatus) do
    VCounts[VStatus] := 0;
  VWorst := 0;
  for VOne in VLookups do
  begin
    Inc(VCounts[VOne.Resolution.Status]);
    if STATUS_SEVERITY[VOne.Resolution.Status] > VWorst then
      VWorst := STATUS_SEVERITY[VOne.Resolution.Status];
  end;
  if pArgs.Json then
  begin
    VRoot := TJSONObject.Create;
    try
      VRoot.AddPair('schema', SCHEMA_ID);
      VRoot.AddPair('index', if Length(VDbs) > 0 then ExtractFileName(VDbs[0]) else 'none');
      VRoot.AddPair('indexNote', VOptions.Facts.IndexNote);
      VRoot.AddPair('tier', TJSONNumber.Create(VOptions.Settings.Tier));
      VRoot.AddPair('warnings', StringArray(VOptions.Settings.Warnings));
      VList := TJSONArray.Create;
      for VOne in VLookups do
      begin
        VItem := TJSONObject.Create;
        VItem.AddPair('form', VOne.Resolution.Request.FormFile).AddPair('dataset', VOne.Resolution.Request.DatasetName)
          .AddPair('field', VOne.Resolution.Request.FieldName).AddPair('table', VOne.Resolution.Request.Table)
          .AddPair('key', VOne.Key).AddPair('value', VOne.Value).AddPair('current', VOne.Resolution.Request.Current)
          .AddPair('stored', VOne.Resolution.Request.Stored).AddPair('resolution', ResolutionJson(VOne.Resolution));
        AddRoute(VItem, pArgs.ServerUnit, VOne.Resolution.Request.Table);
        VList.Add(VItem);
      end;
      VRoot.AddPair('lookups', VList);
      if pArgs.Table <> '' then
      begin
        VList := TJSONArray.Create;
        for VI := 0 to High(VHolders) do
          VList.Add(CandidateJson(VHolders[VI]));
        VRoot.AddPair('holders', VList);
        AddRoute(VRoot, pArgs.ServerUnit, pArgs.Table);
      end;
      VList := TJSONArray.Create;
      for VI := 0 to High(VTables) do
        VList.Add(TJSONObject.Create.AddPair('table', VTables[VI].Table).AddPair('key', VTables[VI].KeyColumn)
          .AddPair('lookupFields', TJSONNumber.Create(VTables[VI].LookupFields))
          .AddPair('holders', TJSONNumber.Create(if VOptions.Facts.HasIndex then Length(HoldersOfTable(VTables[VI].Table,
          VOptions)) else NO_ROWS)).AddPair('rows', TJSONNumber.Create(VTables[VI].RowCount))
          .AddPair('fromSettings', TJSONBool.Create(VTables[VI].FromSettings)));
      VRoot.AddPair('tables', VList);
      VRoot.AddPair('summary', TJSONObject.Create.AddPair('lookups', TJSONNumber.Create(Length(VLookups)))
        .AddPair('proved', TJSONNumber.Create(VCounts[lsProved])).AddPair('accepted', TJSONNumber.Create(VCounts[lsAccepted]))
        .AddPair('ranked', TJSONNumber.Create(VCounts[lsRanked])).AddPair('layer', TJSONNumber.Create(VCounts[lsLayer]))
        .AddPair('blocked', TJSONNumber.Create(VCounts[lsBlocked])).AddPair('tables', TJSONNumber.Create(Length(VTables))));
      Writeln(VRoot.ToJSON);
    finally
      VRoot.Free;
    end;
  end
  else
  begin
    for VWarning in VOptions.Settings.Warnings do
      Writeln('warning: ', VWarning);
    Writeln('tier: ', if VOptions.Settings.Tier = 0 then 'not set' else IntToStr(VOptions.Settings.Tier)
      + (if VSource <> '' then ' (' + VSource + ')' else ''));
    if not VOptions.Facts.HasIndex then
      Writeln(VOptions.Facts.IndexNote);
    if pArgs.Tables then
    begin
      VFromSettings := 0;
      VRows := 0;
      for VI := 0 to High(VTables) do
      begin
        Writeln(Format('%s  key %s  fields %d  holders %s  rows %s%s', [VTables[VI].Table, if VTables[VI].KeyColumn <> ''
          then VTables[VI].KeyColumn else '?', VTables[VI].LookupFields, if VOptions.Facts.HasIndex then
          IntToStr(Length(HoldersOfTable(VTables[VI].Table, VOptions))) else '?', if VTables[VI].RowCount >= 0 then
          IntToStr(VTables[VI].RowCount) else '?', if VTables[VI].FromSettings then '  settings' else '']));
        if VTables[VI].FromSettings then
          Inc(VFromSettings);
        VRows := if (VRows >= 0) and (VTables[VI].RowCount >= 0) then VRows + VTables[VI].RowCount else NO_ROWS;
      end;
      Writeln(Format('repo %s: %d lookup tables (%d from settings); %s rows', [pSub, Length(VTables), VFromSettings,
        if (VRows >= 0) and (Length(VTables) > 0) then IntToStr(VRows) else '?']));
    end
    else if pArgs.Form <> '' then
    begin
      for VOne in VLookups do
        PrintLookup(VOne, pArgs.Explain, pArgs.ServerUnit);
      if pArgs.Explain then
        Writeln('limits: ', LIMITS_TEXT);
      Writeln(Format('repo %s: %d lookups; %d proved, %d accepted, %d ranked, %d layer, %d blocked', [pSub,
        Length(VLookups), VCounts[lsProved], VCounts[lsAccepted], VCounts[lsRanked], VCounts[lsLayer], VCounts[lsBlocked]]));
    end
    else
    begin
      Writeln('holders of ', pArgs.Table, ':');
      for VI := 0 to High(VHolders) do
        Writeln(CandidateLine(VI + 1, VHolders[VI]));
      WriteRoute(pArgs.ServerUnit, pArgs.Table, '');
      Writeln(Format('repo %s: %d holders of %s', [pSub, Length(VHolders), pArgs.Table]));
    end;
  end;
  Result := EXIT_OK;
  if ((pArgs.FailOn = 'ranked') and (VWorst >= SEVERITY_RANKED)) or ((pArgs.FailOn = 'blocked') and (VWorst >= SEVERITY_BLOCKED)) then
    Result := EXIT_REACHED;
end;

function RunRepoLookupVerb(const pSub, pPath: string; pJson: Boolean): Integer;
var
  VArgs: TRunArgs;
  VError: string;
begin
  VArgs := ReadArgs(pJson, VError);
  if VError <> '' then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': ', VError);
    Exit(EXIT_FAIL);
  end;
  try
    Result := Run(pSub, pPath, VArgs);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
      Result := EXIT_FAIL;
    end;
  end;
end;

end.
