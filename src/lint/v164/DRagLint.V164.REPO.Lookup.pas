unit DRagLint.V164.REPO.Lookup;

{ drag-lint 1.64 -- lane R2 REPO-LOOKUP (PLAN-RULES-165 section A, rows A6 and A7): the two field-repository rules about
  LOOKUP fields. Both compare "the DFM now" with "what the field repository recorded" through DRagLint.V164.RepoFacts and
  both stay SILENT without a repository, without a resolved repository table, or on a conflicting table source.

    repo-lookup-keyfields-drift   a persistent lookup TField whose KeyFields / LookupKeyFields / LookupResultField differs from
                                  DL_FIELDS_INFO SOURCEKEY / DESTKEY / DESTVALUE of its repository row (one finding per
                                  drifted property, at the property).
    repo-lookup-dataset-missing   a repository lookup row whose LOOKUP_DATASET names a component that no .dfm of the project
                                  declares (one finding per DFM field bound to that row, at the field).

  Project-wide (lint-all). Suppressible per finding through DL_EXCEPTIONS (rule id, dataset key, table, field, property) and
  `dl:ok`. Called only by DRagLint.V151.Dispatch (INT adds the lane). No extraction fact is needed (1.64 rule 11). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v164 lane R2 REPO-LOOKUP; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. Only CheckProject does work; the per-file entry points return nil.
  /// Not thread-safe beyond what DRagLint.V164.RepoFacts guarantees (its facts are immutable and process-cached).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas), DRagLint.V164.REPO.Lookup.RuleRuns (DRagLint.V164.REPO.Lookup.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch, DRagLint.V164.REPO.Lookup</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV164RepoLookupRules = class
  public
    /// <summary>Declares the rule ids of this lane (repo-lookup-keyfields-drift, repo-lookup-dataset-missing).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called once at start-up; touches no file or store.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas), DRagLint.V164.REPO.Lookup.RuleRuns (DRagLint.V164.REPO.Lookup.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas; this lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckProject"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling .dfm; this lane has none (the rules need the repository and every form).</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckProject"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; this lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check: repo-lookup-keyfields-drift and repo-lookup-dataset-missing.</summary>
    /// <param name="ACtx">The project; Store is not nil. A rule not wanted by ACtx.NarrowRule is skipped.</param>
    /// <returns>Findings at the .dfm of the form; nil when none, when no repository is configured or readable, or when
    /// the project has no form.</returns>
    /// <remarks>
    /// Reads the index and the repository read-only. A lookup field whose repository table is unresolved, in
    /// conflict between sources, or whose repository row is not a lookup is skipped, never guessed.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V164.REPO.Lookup.CheckDatasetMissing, DRagLint.V164.REPO.Lookup.CheckKeyDrift, DRagLint.V164.REPO.Lookup.RuleRuns, DRagLint.V164.RepoFacts.IRepoForm.Components, DRagLint.V164.RepoFacts.LintRepoFactsOf, DRagLint.V164.RepoFacts.RepoFormsOf, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.UpperCase/1</para>
    /// <para>Returns: nil; VFindings.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.CheckDatasetMissing"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.CheckKeyDrift"/>
    /// <seealso cref="DRagLint.V164.REPO.Lookup.RuleRuns"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.LintRepoFactsOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

const
  /// <summary>Rule id: DFM lookup key properties differ from the repository row.</summary>
  RULE_LOOKUP_KEYFIELDS_DRIFT = 'repo-lookup-keyfields-drift';
  /// <summary>Rule id: the repository names a lookup dataset the project does not declare.</summary>
  RULE_LOOKUP_DATASET_MISSING = 'repo-lookup-dataset-missing';

implementation

uses
  DRagLint.FieldRepo.Exceptions
  , DRagLint.V164.RepoFacts
  ;

const
  CATEGORY = 'field-repo';
  SEVERITY = 'warning';
  KIND_LOOKUP = 'fkLookup';
  PROP_FIELD_KIND = 'FieldKind';
  PROP_KEY_FIELDS = 'KeyFields';
  PROP_LOOKUP_KEYS = 'LookupKeyFields';
  PROP_LOOKUP_RESULT = 'LookupResultField';
  PROP_LOOKUP_DATASET = 'LookupDataSet';
  FIELD_KIND_LOOKUP = 3;
  LIST_SEP = ';';
  MODULE_SEP = '.';

class procedure TV164RepoLookupRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_LOOKUP_KEYFIELDS_DRIFT, CATEGORY, SEVERITY,
    'Lookup field whose KeyFields / LookupKeyFields / LookupResultField differs from the field repository (SOURCEKEY / DESTKEY / DESTVALUE)',
    False));  // OFF until measured on ORM3 after the 1.63 re-parse (R2 report); silent without a repository
  ADecls.Add(V151Rule(RULE_LOOKUP_DATASET_MISSING, CATEGORY, SEVERITY,
    'Field repository lookup row whose LOOKUP_DATASET names a component that no form of the project declares',
    False));
end;

class function TV164RepoLookupRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@bcd2 -- REVIEWED 2026-12-02 v164 R2: signature fixed by the dispatcher; this lane has no per-file check
begin
  Result := nil;
end;

class function TV164RepoLookupRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@c109 -- REVIEWED 2026-12-02 v164 R2: signature fixed by the dispatcher; this lane has no per-file check
begin
  Result := nil;
end;

class function TV164RepoLookupRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@a37c -- REVIEWED 2026-12-02 v164 R2: signature fixed by the dispatcher; this lane has no raw-bytes check
begin
  Result := nil;
end;

{ ---- helpers ---- }

{ A key list normalised for comparison: parts split on ';', trimmed, upper case, joined with ';'. }
function NormList(const pText: string): string;
var
  VParts: TArray<string>;
  I, N: Integer;
begin
  VParts := pText.Split([LIST_SEP]);
  N := 0;
  for I := 0 to High(VParts) do
    if Trim(VParts[I]) <> '' then
    begin
      VParts[N] := UpperCase(Trim(VParts[I]));
      Inc(N);
    end;
  Result := string.Join(LIST_SEP, VParts, 0, N);
end;

{ The component part of a LOOKUP_DATASET reference: `dm.qryX` -> `qryX`. }
function ComponentPart(const pRef: string): string;
var
  VPos: Integer;
begin
  Result := Trim(pRef);
  VPos := Result.LastDelimiter(MODULE_SEP);
  if VPos >= 0 then
    Result := Copy(Result, VPos + 2, MaxInt);
end;

function IsLookupComponent(const pComp: TRepoDfmComponent): Boolean;
var
  VProp: TRepoDfmProp;
begin
  Result := (pComp.Role = rdrField) and (SameText(pComp.Value(PROP_FIELD_KIND), KIND_LOOKUP) or pComp.Prop(PROP_LOOKUP_DATASET, VProp));
end;

function MakeFinding(const pRule: string; const pForm: IRepoForm; const pComp: TRepoDfmComponent; const pProp: string;
  const pMessage: string): TLintFinding;
var
  VProp: TRepoDfmProp;
begin
  Result := Default(TLintFinding);
  Result.RuleId := pRule;
  Result.FileId := pForm.FileId;
  Result.FilePath := pForm.DfmPath;
  Result.Severity := SEVERITY;
  Result.Message := pMessage;
  if (pProp <> '') and pComp.Prop(pProp, VProp) then
  begin
    Result.StartLine := VProp.Line;
    Result.StartCol := VProp.Col;
    Result.EndLine := VProp.EndLine;
    Result.EndCol := VProp.EndCol;
  end
  else
  begin
    Result.StartLine := pComp.Line;
    Result.StartCol := pComp.Col;
    Result.EndLine := pComp.Line;
    Result.EndCol := pComp.EndCol;
  end;
end;

function Silenced(const pFacts: ILintRepoFacts; const pRule: string; const pForm: IRepoForm; const pKey: TRepoKey;
  const pProp: string): Boolean;
var
  VKey: TFrFinding;
begin
  VKey := Default(TFrFinding);
  VKey.RuleId := pRule;
  VKey.DatasetKey := pForm.DatasetKey(pKey.Dataset);
  VKey.TableName := pKey.Table;
  VKey.FieldName := pKey.Field;
  VKey.Prop := pProp;
  Result := pFacts.Excepted(VKey);
end;

type
  { A compared DFM property and the repository column it must equal. }
  TKeyPair = record
    Prop: string;
    RepoName: string;
    RepoValue: string;
  end;

function KeyPair(const pProp, pRepoName, pRepoValue: string): TKeyPair;
begin
  Result.Prop := pProp;
  Result.RepoName := pRepoName;
  Result.RepoValue := pRepoValue;
end;

{ One compared property: appends a finding when the DFM states the property, the repository states its side and they differ. }
procedure CheckProp(const pFacts: ILintRepoFacts; const pForm: IRepoForm; const pComp: TRepoDfmComponent; const pKey: TRepoKey;
  const pPair: TKeyPair; const pFindings: TList<TLintFinding>);
var
  VDfm: string;
begin
  VDfm := pComp.Value(pPair.Prop);
  if (VDfm = '') or (pPair.RepoValue = '') or (NormList(VDfm) = NormList(pPair.RepoValue)) then
    Exit;
  if Silenced(pFacts, RULE_LOOKUP_KEYFIELDS_DRIFT, pForm, pKey, pPair.Prop) then
    Exit;
  pFindings.Add(MakeFinding(RULE_LOOKUP_KEYFIELDS_DRIFT, pForm, pComp, pPair.Prop,
    Format('Lookup field %s: %s ''%s'' differs from the field repository %s ''%s'' (%s.%s)',
      [pComp.Name, pPair.Prop, VDfm, pPair.RepoName, pPair.RepoValue, pKey.Table, pKey.Field])));
end;

{ The repository row of a persistent lookup field, or False (-> stay silent) when its table is unresolved or the row is no lookup. }
function LookupFact(const pFacts: ILintRepoFacts; const pForm: IRepoForm; const pComp: TRepoDfmComponent;
  out pKey: TRepoKey; out pFact: TRepoFieldFact): Boolean;
begin
  Result := False;
  pKey := Default(TRepoKey);
  pFact := Default(TRepoFieldFact);
  if not (IsLookupComponent(pComp) and pForm.RepoKeyOf(pComp.Name, pKey)) or (pKey.TableSource = rtsConflict) then
    Exit;
  Result := pFacts.FindField(pKey.Table, pKey.Field, pFact) and (pFact.IsLookup or (pFact.FieldKind = FIELD_KIND_LOOKUP));
end;

procedure CheckKeyDrift(const pFacts: ILintRepoFacts; const pForm: IRepoForm; const pComp: TRepoDfmComponent;
  const pFindings: TList<TLintFinding>);
var
  VKey: TRepoKey;
  VFact: TRepoFieldFact;
begin
  if not LookupFact(pFacts, pForm, pComp, VKey, VFact) then
    Exit;
  CheckProp(pFacts, pForm, pComp, VKey, KeyPair(PROP_KEY_FIELDS, 'SOURCEKEY', VFact.SourceKey), pFindings);
  CheckProp(pFacts, pForm, pComp, VKey, KeyPair(PROP_LOOKUP_KEYS, 'DESTKEY', VFact.DestKey), pFindings);
  CheckProp(pFacts, pForm, pComp, VKey, KeyPair(PROP_LOOKUP_RESULT, 'DESTVALUE', VFact.DestValue), pFindings);
end;

procedure CheckDatasetMissing(const pFacts: ILintRepoFacts; const pForm: IRepoForm; const pComp: TRepoDfmComponent;
  const pDeclared: TDictionary<string, Boolean>; const pFindings: TList<TLintFinding>);
var
  VKey: TRepoKey;
  VFact: TRepoFieldFact;
  VNamed: string;
begin
  if not LookupFact(pFacts, pForm, pComp, VKey, VFact) then
    Exit;
  VNamed := ComponentPart(VFact.LookupDataset);
  if (VNamed = '') or pDeclared.ContainsKey(UpperCase(VNamed)) then
    Exit;
  if Silenced(pFacts, RULE_LOOKUP_DATASET_MISSING, pForm, VKey, PROP_LOOKUP_DATASET) then
    Exit;
  pFindings.Add(MakeFinding(RULE_LOOKUP_DATASET_MISSING, pForm, pComp, '',
    Format('Lookup field %s: the field repository names LOOKUP_DATASET ''%s'' (%s.%s), but no form of the project declares it',
      [pComp.Name, VFact.LookupDataset, VKey.Table, VKey.Field])));
end;

{ REVFIX-164 SF1: True when the run reports pRule -- named by --rule, or kept by the config at the rule's catalog
  default (OFF rules need --enable). A rule the run would drop is not computed at all. }
function RuleRuns(const pCtx: TV151ProjectCtx; const pRule: string): Boolean;
var
  VDecls: TList<TV151RuleDecl>;
  VDecl: TV151RuleDecl;
begin
  Result := False;
  if not pCtx.Wants(pRule) then
    Exit;
  if SameText(pCtx.NarrowRule, pRule) then
    Exit(True);
  VDecls := TList<TV151RuleDecl>.Create;
  try
    TV164RepoLookupRules.Catalog(VDecls);
    for VDecl in VDecls do
      if SameText(VDecl.Id, pRule) then
        Exit(pCtx.Cfg.ShouldKeep(pRule, not VDecl.Enabled));
  finally
    VDecls.Free;
  end;
end;
class function TV164RepoLookupRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
var
  VFacts: ILintRepoFacts;
  VForms: TArray<IRepoForm>;
  VForm: IRepoForm;
  VComp: TRepoDfmComponent;
  VDeclared: TDictionary<string, Boolean>;
  VFindings: TList<TLintFinding>;
  VDrift, VMissing: Boolean;
begin
  Result := nil;
  VDrift := RuleRuns(ACtx, RULE_LOOKUP_KEYFIELDS_DRIFT);
  VMissing := RuleRuns(ACtx, RULE_LOOKUP_DATASET_MISSING);
  if not (VDrift or VMissing) then
    Exit;
  VFacts := LintRepoFactsOf(ACtx.Store);
  if VFacts = nil then
    Exit;
  VForms := RepoFormsOf(ACtx.Store, VFacts);
  if Length(VForms) = 0 then
    Exit;
  VDeclared := TDictionary<string, Boolean>.Create;
  VFindings := TList<TLintFinding>.Create;
  try
    for VForm in VForms do
      for VComp in VForm.Components do
        VDeclared.AddOrSetValue(UpperCase(VComp.Name), True);
    for VForm in VForms do
      for VComp in VForm.Components do
      begin
        if VDrift then
          CheckKeyDrift(VFacts, VForm, VComp, VFindings);
        if VMissing then
          CheckDatasetMissing(VFacts, VForm, VComp, VDeclared, VFindings);
      end;
    Result := VFindings.ToArray;
  finally
    VFindings.Free;
    VDeclared.Free;
  end;
end;

end.
