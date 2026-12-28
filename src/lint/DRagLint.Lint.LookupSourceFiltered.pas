unit DRagLint.Lint.LookupSourceFiltered;

{ drag-lint 1.62 -- rule `lookup-source-filtered`: a lookup field whose chosen / current / stored holder may not hold every row of its table (spec 4.1; lpRanked / lpFiltered; lpAccepted is what the marker suppresses).
  Owned by lane LOOKUP-LINT; lane LOOKUP-SPEC wrote the scaffold (commit 1, contract
  docs\superpowers\specs\2026-12-01-contracts-162.md section 3). OFF by default; the dispatch call sits in
  DRagLint.Lint.ProjectRules.pas, the OptIn lists in DRagLint.CLI.pas, the metadata in DRagLint.Lint.RuleCatalog.pas. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  LOOKUP_SOURCE_FILTERED_RULE = 'lookup-source-filtered';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <returns>One warning per lookup field whose holder is ranked or filtered, anchored at the field's declaration line (line 1 of the DFM when the field has no declaration: such a field cannot be accepted). Nothing when the project has no field repository.</returns>
/// <exception cref="ERepoError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Schema.OpenRepository: Repository not found: %s</exception>
/// <remarks>
/// Project-wide (lint-all and lint --project). The repository is the one the project settings name (fieldRepository); the lookup fields are its DESTTABLE rows, resolved by ResolveLookupSource against the DFMs of the index. A field the marker accepted resolves to lpAccepted and gives no finding, so the rule never reads the marker itself. Reads only; not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.FieldRepo.Locate.LocateFieldRepository/2, DRagLint.FieldRepo.LookupFacts.ILookupFacts.Modules, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create, DRagLint.FieldRepo.LookupTier.ReadLookupSettings, DRagLint.FieldRepo.Schema.OpenRepository, DRagLint.Lint.LookupSourceFiltered.CollectForm, DRagLint.Project.Settings.TProjectSettings.Create, DRagLint.Project.Settings.TProjectSettings.ResolveAnchor, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.FileExists</para>
/// <para>Returns: nil; VFindings.ToArray</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
/// <seealso cref="DRagLint.FieldRepo.Locate.LocateFieldRepository"/>
/// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.Modules"/>
/// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
/// <seealso cref="DRagLint.FieldRepo.LookupTier.ReadLookupSettings"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectLookupSourceFiltered(const AStore: ISymbolStore): TArray<TLintFinding>;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Generics.Collections
  , Data.DB
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , DRagLint.FieldRepo.Schema // dl:unit DRagLint.FieldRepo.Schema accepted -- Schema owns the repository column names; the rule reads LOOKUP_DATASET by that name
  , DRagLint.FieldRepo.Locate
  , DRagLint.FieldRepo.DfmRead
  , DRagLint.FieldRepo.LookupTier // dl:unit DRagLint.FieldRepo.LookupTier accepted -- the lookup row filter is the tier contract (contracts-162 2.6) every lookup reader shares
  , DRagLint.FieldRepo.LookupFacts
  , DRagLint.FieldRepo.LookupSource
  , DRagLint.Project.Settings
  ;

const
  SEVERITY_WARNING = 'warning';
  FIRST_LINE = 1;

/// <summary>The first holder of the resolution that is ranked or filtered: the chosen one, then the current, then the stored.</summary>
function DoubtfulHolder(const pRes: TLookupResolution; out pCand: TLookupCandidate): Boolean;
var
  VI: Integer;
begin
  Result := False;
  pCand := Default(TLookupCandidate);
  if (pRes.Chosen >= 0) and (pRes.Chosen < Length(pRes.Candidates))
    and (pRes.Candidates[pRes.Chosen].Proof in [lpRanked, lpFiltered]) then
  begin
    pCand := pRes.Candidates[pRes.Chosen];
    Exit(True);
  end;
  for VI := 0 to High(pRes.Candidates) do
    if (pRes.Candidates[VI].IsCurrent or pRes.Candidates[VI].IsStored)
      and (pRes.Candidates[VI].Proof in [lpRanked, lpFiltered]) then
    begin
      pCand := pRes.Candidates[VI];
      Exit(True);
    end;
end;

function ReasonText(const pCand: TLookupCandidate; const pRes: TLookupResolution): string;
begin
  Result := if Length(pCand.Reasons) > 0 then pCand.Reasons[0].Text else pRes.Reason;
end;

/// <summary>The finding of one resolved lookup field.</summary>
function FindingOf(const pRes: TLookupResolution; const pCand: TLookupCandidate): TLintFinding;
begin
  Result := Default(TLintFinding);
  Result.RuleId := LOOKUP_SOURCE_FILTERED_RULE;
  Result.Severity := SEVERITY_WARNING;
  if pRes.Review.UnitFile <> '' then
  begin
    Result.FilePath := pRes.Review.UnitFile;
    Result.StartLine := pRes.Review.Line;
  end
  else
  begin
    Result.FilePath := pRes.Request.FormFile;
    Result.StartLine := FIRST_LINE;
  end;
  Result.EndLine := Result.StartLine;
  Result.Message := Format('lookup field %s.%s takes its values from %s, which may not hold every row of %s: %s%s',
    [pRes.Request.DatasetName, pRes.Request.FieldName, pCand.RefName, pRes.Request.Table, ReasonText(pCand, pRes),
     if pRes.Review.UnitFile = '' then ' (no declaration of the field: it cannot be accepted by a dl:ok marker)' else '']);
end;

procedure CollectForm(pRepo: TFDConnection; const pDfm: string; const pOptions: TLookupOptions;
  pFindings: TList<TLintFinding>);
var
  VForm: TDfmrForm;
  VDataset: TDfmrDataset;
  VField: TDfmrField;
  VTable, VWhy: string;
  VQuery: TFDQuery;
  VRequest: TLookupRequest;
  VRes: TLookupResolution;
  VCand: TLookupCandidate;
  VFName, VFDest, VFStored: TField;
begin
  if not FileExists(pDfm) then
    Exit;  // an indexed DFM deleted from disk since: nothing to read
  try
    VForm := LoadDfmForm(pDfm);
  except  // dl:ok try-except-swallowed@90a8 -- REVIEWED 2026-12-01 LOOKUP-LINT.1b: an unreadable DFM is skipped on purpose (a lint rule must not abort the run; the DFM reader already reports it as a parse finding)
    on EDfmReadError do
      Exit;
    on EInOutError do
      Exit;
    on EFOpenError do
      Exit;
  end;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.SQL.Text := 'SELECT * FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T) ' +
      'AND ' + LOOKUP_ROW_WHERE + ' ORDER BY "FIELD_NAME"';
    for VDataset in VForm.Datasets do
    begin
      VTable := TableOfRef(pDfm, VDataset.Name, pOptions, VWhy);
      if VTable = '' then
        Continue;
      VQuery.Close;
      BindText(VQuery.ParamByName('T'), VTable);
      VQuery.Open;  // dl:ok query-in-loop@8761 -- REVIEWED 2026-12-01 LOOKUP-LINT.1b: one query per dataset of one form (a handful), each with its own table parameter; not a per-row query
      VFName := VQuery.FieldByName('FIELD_NAME');
      VFDest := VQuery.FieldByName('DESTTABLE');
      VFStored := VQuery.FindField(REPO_COL_LOOKUP_DATASET);
      while not VQuery.Eof do
      begin
        VRequest := Default(TLookupRequest);
        VRequest.FormFile := pDfm;
        VRequest.DatasetName := VDataset.Name;
        VRequest.FieldName := Trim(VFName.AsString);
        VRequest.Table := Trim(VFDest.AsString);
        if VFStored <> nil then
          VRequest.Stored := Trim(VFStored.AsString);
        for VField in VDataset.Fields do
          if SameText(VField.FieldName, VRequest.FieldName) then
            VRequest.Current := VField.LookupDataSet;
        VRes := ResolveLookupSource(VRequest, pOptions);
        if DoubtfulHolder(VRes, VCand) then
          pFindings.Add(FindingOf(VRes, VCand));
        VQuery.Next;
      end;
    end;
  finally
    VQuery.Free;
  end;
end;

function CollectLookupSourceFiltered(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  VAnchor, VProjectFile, VRepoFile: string;
  VSettings: TProjectSettings;
  VOptions: TLookupOptions;
  VRepo: TFDConnection;
  VFindings: TList<TLintFinding>;
  VModule: TLookupModule;
begin
  Result := nil;
  if AStore = nil then
    Exit;
  VAnchor := TProjectSettings.ResolveAnchor('', '', AStore.DbPath, '');
  if VAnchor = '' then
    Exit;
  VProjectFile := TPath.Combine(VAnchor, TPath.GetFileNameWithoutExtension(AStore.DbPath) + '.dproj');
  VRepoFile := LocateFieldRepository(VProjectFile, '');
  if (VRepoFile = '') or not FileExists(VRepoFile) then
    Exit;
  VSettings := TProjectSettings.Create(VAnchor);
  try
    VOptions := Default(TLookupOptions);
    VOptions.Settings := ReadLookupSettings(VSettings);
  finally
    VSettings.Free;
  end;
  VOptions.Facts := TIndexLookupFacts.Create([AStore.DbPath], VOptions.Settings);
  VFindings := TList<TLintFinding>.Create;
  try
    VRepo := OpenRepository(VRepoFile, True);
    try
      for VModule in VOptions.Facts.Modules do
        CollectForm(VRepo, VModule.DfmFile, VOptions, VFindings);  // dl:ok query-in-loop@493d -- REVIEWED 2026-12-01 INT 3b:
    finally
      VRepo.Free;
    end;
    Result := VFindings.ToArray;
  finally
    VFindings.Free;
  end;
end;

end.
