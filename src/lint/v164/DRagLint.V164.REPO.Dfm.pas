unit DRagLint.V164.REPO.Dfm;

{ drag-lint 1.64 -- lane R1 REPO-DFM (PLAN-RULES-165 section A rows A1-A5 and A14): the DFM side of the field
  repository. Six project-wide rules compare what a form states (persistent fields, grid columns, datasets) with what
  the project's field repository recorded:
    repo-caption-drift             A1   DisplayLabel / column Caption differs from the repository
    repo-grid-column-unknown-field A2   a live grid column binds a field the repository does not have for its table
    repo-persistent-field-unknown  A3   a persistent data field the repository does not have for its table
    repo-required-not-honoured     A4   NOT NULL repository column, persistent field without Required = True
    repo-size-drift                A5   TStringField.Size / column Properties.MaxLength <> CHAR_LENGTH
    repo-update-table-drift        A14  UpdateOptions.UpdateTableName <> the table the repository recorded for the dataset
  Every question about "which table" goes through DRagLint.V164.RepoFacts (R0): keys come from what the REPOSITORY
  recorded (grid rows, lookup rows, DFM table the repository knows), never from SQL re-parsed. Whatever the
  repository or the form does not state, a rule stays silent: no repository, a dataset of another module, a
  conflicting table, a field kind that is not plain data, a repository column that is unknown (0 / '').
  Called only by DRagLint.V151.Dispatch (INT wires it, like DRagLint.V154.SCHEMA); no extraction fact is needed. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  , DRagLint.V164.RepoFacts
  ;

const
  /// <summary>A1: a DisplayLabel or column Caption that differs from the repository.</summary>
  RULE_REPO_CAPTION_DRIFT = 'repo-caption-drift';
  /// <summary>A2: a live grid column bound to a field the repository does not have.</summary>
  RULE_REPO_GRID_COLUMN_UNKNOWN = 'repo-grid-column-unknown-field';
  /// <summary>A3: a persistent data field the repository does not have.</summary>
  RULE_REPO_PERSISTENT_UNKNOWN = 'repo-persistent-field-unknown';
  /// <summary>A4: a NOT NULL repository column whose persistent field lacks Required = True.</summary>
  RULE_REPO_REQUIRED = 'repo-required-not-honoured';
  /// <summary>A5: a TStringField.Size or column MaxLength that differs from CHAR_LENGTH.</summary>
  RULE_REPO_SIZE_DRIFT = 'repo-size-drift';
  /// <summary>A14: an UpdateTableName that differs from the table the repository recorded for the dataset.</summary>
  RULE_REPO_UPDATE_TABLE_DRIFT = 'repo-update-table-drift';

type
  /// <summary>Checker entry points of lane R1 REPO-DFM; called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method with nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV164REPODfmRules = class
  public
    /// <summary>Declares the six rule ids of the lane.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas), DRagLint.V164.REPO.Dfm.TV164REPODfmRules.CheckProject (DRagLint.V164.REPO.Dfm.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V164.REPO.Dfm.TV164REPODfmRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Project-wide check, lint-all / lint --project, run once after the per-file loop.</summary>
    /// <param name="ACtx">The project; Store is not nil.</param>
    /// <returns>Findings in the .dfm files of the index; nil when none, when the project names no field repository
    /// or when the repository holds no DL_FIELDS_INFO rows.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.ShouldKeep, DRagLint.V151.Api.TV151ProjectCtx.Wants, DRagLint.V164.REPO.Dfm.RepoDfmFindings, DRagLint.V164.REPO.Dfm.TV164REPODfmRules.Catalog, DRagLint.V164.RepoFacts.LintRepoFactsOf, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.SameText/2</para>
    /// <para>Returns: nil; RepoDfmFindings(ACtx.Store, LintRepoFactsOf(ACtx.Store), ACtx.NarrowRule, VSkip)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ShouldKeep"/>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Wants"/>
    /// <seealso cref="DRagLint.V164.REPO.Dfm.RepoDfmFindings"/>
    /// <seealso cref="DRagLint.V164.REPO.Dfm.TV164REPODfmRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.LintRepoFactsOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

/// <summary>The six rules over every form of an index.</summary>
/// <param name="pStore">The project index; not nil.</param>
/// <param name="pFacts">The repository facts; nil gives nil (silent).</param>
/// <param name="pNarrowRule">'' = all six rules; a rule id = only that one.</param>
/// <param name="pSkipRules">Rule ids not to compute at all (the run has them OFF); nil = none skipped.</param>
/// <returns>Findings with the .dfm path, the position of the property (or of the component when the property is
/// absent) and FileId; nil when none.</returns>
/// <remarks>
/// A finding that a DL_EXCEPTIONS row names (rule, dataset key, table, field, property) is dropped.
/// Thread-safe over the immutable facts and forms.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V164.REPO.Dfm.TV164REPODfmRules.CheckProject (DRagLint.V164.REPO.Dfm.pas)</para>
/// <para>Calls: Default, DRagLint.V164.REPO.Dfm.CheckForm, DRagLint.V164.RepoFacts.RepoFormsOf, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
/// <para>Returns: nil; VPass.Found.ToArray</para>
/// <seealso cref="DRagLint.V164.REPO.Dfm.CheckForm"/>
/// <seealso cref="DRagLint.V164.RepoFacts.RepoFormsOf"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepoDfmFindings(const pStore: ISymbolStore; const pFacts: ILintRepoFacts;
  const pNarrowRule: string; const pSkipRules: TArray<string> = nil): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.FieldRepo.Exceptions
  ;

const
  CATEGORY_PROJECT = 'project-wide';
  SEVERITY_WARNING = 'warning';
  PROP_DISPLAY_LABEL = 'DisplayLabel';
  PROP_CAPTION = 'Caption';
  PROP_SIZE = 'Size';
  PROP_MAX_LENGTH = 'Properties.MaxLength';
  PROP_REQUIRED = 'Required';
  PROP_FIELD_NAME = 'FieldName';
  PROP_COLUMN_FIELD = 'DataBinding.FieldName';
  PROP_UPDATE_TABLE = 'UpdateOptions.UpdateTableName';
  PROP_FIELD_KIND = 'FieldKind';
  PROP_LOOKUP = 'Lookup';
  KIND_DATA = 'fkData';
  VALUE_TRUE = 'True';
  STRING_FIELD_CLASSES: array[0..2] of string = ('TStringField', 'TWideStringField', 'TAnsiStringField');
  NO_PROP = '';

type
  /// <summary>What the rules need of one component: its repository key and DL_FIELDS_INFO row.</summary>
  TResolved = record
    Key: TRepoKey;
    Fact: TRepoFieldFact;
    HasFact: Boolean;
  end;

  /// <summary>One form's pass: the collected findings and what is asked.</summary>
  TFormPass = record
    Form: IRepoForm;
    Facts: ILintRepoFacts;
    Narrow: string;
    Skip: TArray<string>;
    Found: TList<TLintFinding>;
  end;

function Wants(const pPass: TFormPass; const pRule: string): Boolean;
begin
  Result := ((pPass.Narrow = '') or SameText(pPass.Narrow, pRule)) and not MatchText(pRule, pPass.Skip);
end;

procedure Report(const pPass: TFormPass; const pRule, pMessage: string; const pComp: TRepoDfmComponent;
  const pProp: string; const pResolved: TResolved);
var
  VFinding: TLintFinding;
  VProp: TRepoDfmProp;
  VKey: TFrFinding;
begin
  VKey := Default(TFrFinding);
  VKey.RuleId := pRule;
  VKey.DatasetKey := pPass.Form.DatasetKey(pResolved.Key.Dataset);
  VKey.TableName := pResolved.Key.Table;
  VKey.FieldName := pResolved.Key.Field;
  VKey.Prop := pProp;
  if pPass.Facts.Excepted(VKey) then
    Exit;
  VFinding := Default(TLintFinding);
  VFinding.RuleId := pRule;
  VFinding.Severity := SEVERITY_WARNING;
  VFinding.Message := pMessage;
  VFinding.FilePath := pPass.Form.DfmPath;
  VFinding.FileId := pPass.Form.FileId;
  VFinding.SymbolName := pComp.Name;
  if (pProp <> NO_PROP) and pComp.Prop(pProp, VProp) then
  begin
    VFinding.StartLine := VProp.Line;
    VFinding.StartCol := VProp.Col;
    VFinding.EndLine := VProp.EndLine;
    VFinding.EndCol := VProp.EndCol;
  end
  else
  begin
    VFinding.StartLine := pComp.Line;
    VFinding.StartCol := pComp.Col;
    VFinding.EndLine := pComp.Line;
    VFinding.EndCol := pComp.EndCol;
  end;
  pPass.Found.Add(VFinding);
end;

{ The repository key of a component and its DL_FIELDS_INFO row; False = the rules stay silent (no key, a table the
  repository does not know, a conflicting table). }
function Resolve(const pPass: TFormPass; const pComp: TRepoDfmComponent; out pResolved: TResolved): Boolean;
begin
  pResolved := Default(TResolved);
  Result := pPass.Form.RepoKeyOf(pComp.Name, pResolved.Key) and pPass.Facts.KnowsTable(pResolved.Key.Table);
  if Result then
    pResolved.HasFact := pPass.Facts.FindField(pResolved.Key.Table, pResolved.Key.Field, pResolved.Fact);
end;

function IsDataField(const pComp: TRepoDfmComponent): Boolean;
var
  VKind: string;
begin
  VKind := pComp.Value(PROP_FIELD_KIND);
  Result := ((VKind = '') or SameText(VKind, KIND_DATA)) and not SameText(pComp.Value(PROP_LOOKUP), VALUE_TRUE);
end;

function IsStringField(const pClass: string): Boolean;
var
  VName: string;
begin
  Result := False;
  for VName in STRING_FIELD_CLASSES do
    if SameText(pClass, VName) then
      Exit(True);
end;

{ The label the repository wants: a repository label that merely repeats the field name says nothing (owner OQ3). }
function RepoLabelOf(const pFact: TRepoFieldFact): string;
begin
  Result := if SameText(pFact.DisplayLabel, pFact.Field) then '' else pFact.DisplayLabel;
end;

procedure CheckCaption(const pPass: TFormPass; const pComp: TRepoDfmComponent; const pResolved: TResolved);
var
  VStated, VWanted, VProp: string;
  VRow: TRepoGridColumn;
begin
  if not Wants(pPass, RULE_REPO_CAPTION_DRIFT) then
    Exit;
  if pComp.Role = rdrField then
  begin
    VProp := PROP_DISPLAY_LABEL;
    VWanted := if pResolved.HasFact then RepoLabelOf(pResolved.Fact) else '';
  end
  else
  begin
    VProp := PROP_CAPTION;
    VWanted := '';
    if pResolved.Key.ColumnRow and pPass.Facts.FindGridColumn(pPass.Form.FormName, pComp.Name, VRow) then
      VWanted := VRow.Caption;
    if (VWanted = '') and pResolved.HasFact then
      VWanted := RepoLabelOf(pResolved.Fact);
  end;
  VStated := pComp.Value(VProp);
  if (VStated <> '') and (VWanted <> '') and (VStated <> VWanted) then
    Report(pPass, RULE_REPO_CAPTION_DRIFT, Format('%s of %s is ''%s'' but the field repository says ''%s''',
      [VProp, pComp.Name, VStated, VWanted]), pComp, VProp, pResolved);
end;

procedure CheckFieldKnown(const pPass: TFormPass; const pComp: TRepoDfmComponent; const pResolved: TResolved);
begin
  if pResolved.HasFact then
    Exit;
  if (pComp.Role = rdrGridColumn) and Wants(pPass, RULE_REPO_GRID_COLUMN_UNKNOWN) then
    Report(pPass, RULE_REPO_GRID_COLUMN_UNKNOWN, Format('grid column %s is bound to %s.%s, which the field repository does not have',
      [pComp.Name, pResolved.Key.Table, pResolved.Key.Field]), pComp, PROP_COLUMN_FIELD, pResolved)
  else if (pComp.Role = rdrField) and IsDataField(pComp) and Wants(pPass, RULE_REPO_PERSISTENT_UNKNOWN) then
    Report(pPass, RULE_REPO_PERSISTENT_UNKNOWN, Format('persistent field %s is %s.%s, which the field repository does not have',
      [pComp.Name, pResolved.Key.Table, pResolved.Key.Field]), pComp, PROP_FIELD_NAME, pResolved);
end;

procedure CheckRequired(const pPass: TFormPass; const pComp: TRepoDfmComponent; const pResolved: TResolved);
begin
  if not (Wants(pPass, RULE_REPO_REQUIRED) and (pComp.Role = rdrField) and pResolved.HasFact and IsDataField(pComp)) then
    Exit;
  if (pResolved.Fact.NullFlag = 1) and (pResolved.Fact.SequenceName = '') and not SameText(pComp.ClassName, 'TAutoIncField')
    and not SameText(pComp.Value(PROP_REQUIRED), VALUE_TRUE) then
    Report(pPass, RULE_REPO_REQUIRED, Format('%s.%s is NOT NULL in the field repository but %s does not say Required = True',
      [pResolved.Key.Table, pResolved.Key.Field, pComp.Name]), pComp, PROP_REQUIRED, pResolved);
end;

procedure CheckSize(const pPass: TFormPass; const pComp: TRepoDfmComponent; const pResolved: TResolved);
var
  VProp: string;
  VStated: Integer;
begin
  if not (Wants(pPass, RULE_REPO_SIZE_DRIFT) and pResolved.HasFact) or (pResolved.Fact.CharLength <= 0) then
    Exit;
  if pComp.Role = rdrField then
  begin
    if not (IsDataField(pComp) and IsStringField(pComp.ClassName)) then
      Exit;
    VProp := PROP_SIZE;
  end
  else
    VProp := PROP_MAX_LENGTH;
  VStated := StrToIntDef(pComp.Value(VProp), 0);
  if (VStated > 0) and (VStated <> pResolved.Fact.CharLength) then
    Report(pPass, RULE_REPO_SIZE_DRIFT, Format('%s of %s is %d but %s.%s is %d characters in the field repository',
      [VProp, pComp.Name, VStated, pResolved.Key.Table, pResolved.Key.Field, pResolved.Fact.CharLength]), pComp, VProp, pResolved);
end;

{ The table the repository recorded for a dataset, WITHOUT the DFM's own UpdateTableName (that would be circular):
  the one table of the grid rows of its views, else the table of its lookup rows; '' = unknown or ambiguous. }
function RecordedTableOf(const pPass: TFormPass; const pDataset: string): string;
var
  VComp: TRepoDfmComponent;
  VRow: TRepoGridColumn;
  VTable: string;
begin
  Result := '';
  for VComp in pPass.Form.Components do
    if (VComp.Role = rdrGridColumn) and SameText(pPass.Form.DatasetOfView(VComp.ParentName), pDataset)
      and pPass.Facts.FindGridColumn(pPass.Form.FormName, VComp.Name, VRow) and (VRow.Table <> '') then
    begin
      if (Result <> '') and not SameText(Result, VRow.Table) then
        Exit('');
      Result := VRow.Table;
    end;
  if (Result = '') and (pPass.Form.DatasetTable(pDataset, VTable) = rtsLookupRows) then
    Result := VTable;
end;

procedure CheckUpdateTable(const pPass: TFormPass; const pComp: TRepoDfmComponent);
var
  VStated, VRecorded: string;
  VInfo: TRepoDatasetInfo;
  VResolved: TResolved;
begin
  VStated := pComp.Value(PROP_UPDATE_TABLE);
  if (VStated = '') or not Wants(pPass, RULE_REPO_UPDATE_TABLE_DRIFT) then
    Exit;
  VRecorded := RecordedTableOf(pPass, pComp.Name);
  if (VRecorded = '') or SameText(VStated, VRecorded) or not pPass.Facts.FindDatasetInfo(VRecorded, VInfo) then
    Exit;
  VResolved := Default(TResolved);
  VResolved.Key.Dataset := pComp.Name;
  VResolved.Key.Table := VRecorded;
  Report(pPass, RULE_REPO_UPDATE_TABLE_DRIFT, Format('UpdateTableName of %s is ''%s'' but the field repository records the dataset on %s (DL_DATASETS_INFO)',
    [pComp.Name, VStated, VInfo.UpdateTable]), pComp, PROP_UPDATE_TABLE, VResolved);
end;

procedure CheckForm(const pPass: TFormPass);
var
  VComp: TRepoDfmComponent;
  VResolved: TResolved;
begin
  for VComp in pPass.Form.Components do
  begin
    if (VComp.Role <> rdrOther) and Resolve(pPass, VComp, VResolved) then
    begin
      CheckCaption(pPass, VComp, VResolved);
      CheckFieldKnown(pPass, VComp, VResolved);
      CheckRequired(pPass, VComp, VResolved);
      CheckSize(pPass, VComp, VResolved);
    end;
    CheckUpdateTable(pPass, VComp);
  end;
end;

function RepoDfmFindings(const pStore: ISymbolStore; const pFacts: ILintRepoFacts;
  const pNarrowRule: string; const pSkipRules: TArray<string>): TArray<TLintFinding>;
var
  VPass: TFormPass;
  VForm: IRepoForm;
begin
  Result := nil;
  if pFacts = nil then
    Exit;
  VPass := Default(TFormPass);
  VPass.Facts := pFacts;
  VPass.Narrow := pNarrowRule;
  VPass.Skip := pSkipRules;
  VPass.Found := TList<TLintFinding>.Create;
  try
    for VForm in RepoFormsOf(pStore, pFacts) do
    begin
      VPass.Form := VForm;
      CheckForm(VPass);
    end;
    Result := VPass.Found.ToArray;
  finally
    VPass.Found.Free;
  end;
end;

class procedure TV164REPODfmRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_REPO_CAPTION_DRIFT, CATEGORY_PROJECT, SEVERITY_WARNING,
    'A DisplayLabel or grid column Caption that differs from the field repository', True));
  ADecls.Add(V151Rule(RULE_REPO_GRID_COLUMN_UNKNOWN, CATEGORY_PROJECT, SEVERITY_WARNING,
    'A live grid column bound to a field the field repository does not have for its table', True)); { OFF: INT-164 MEASURE-164 ruling }
  ADecls.Add(V151Rule(RULE_REPO_PERSISTENT_UNKNOWN, CATEGORY_PROJECT, SEVERITY_WARNING,
    'A persistent data field the field repository does not have for its table', False)); { OFF: INT-164 MEASURE-164 ruling }
  ADecls.Add(V151Rule(RULE_REPO_REQUIRED, CATEGORY_PROJECT, SEVERITY_WARNING,
    'A NOT NULL repository column whose persistent field does not say Required = True', False));
  ADecls.Add(V151Rule(RULE_REPO_SIZE_DRIFT, CATEGORY_PROJECT, SEVERITY_WARNING,
    'A TStringField.Size or grid column MaxLength that differs from the repository CHAR_LENGTH'));
  ADecls.Add(V151Rule(RULE_REPO_UPDATE_TABLE_DRIFT, CATEGORY_PROJECT, SEVERITY_WARNING,
    'An UpdateTableName that differs from the table the field repository recorded for the dataset', False)); { OFF: INT-164 MEASURE-164 ruling }
end;

class function TV164REPODfmRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
var
  VDecls: TList<TV151RuleDecl>;
  VDecl: TV151RuleDecl;
  VSkip: TArray<string>;
begin
  { REVFIX-164 SF1: a rule the run does not report (OFF by default and not --enable'd, --disable'd, or another
    --rule) is not computed at all; the CLI dropped its findings afterwards, but only after the work. }
  Result := nil;
  VSkip := nil;
  VDecls := TList<TV151RuleDecl>.Create;
  try
    Catalog(VDecls);
    for VDecl in VDecls do
      if not (ACtx.Wants(VDecl.Id) and (SameText(ACtx.NarrowRule, VDecl.Id) or ACtx.Cfg.ShouldKeep(VDecl.Id, not VDecl.Enabled))) then
        VSkip := VSkip + [VDecl.Id];
    if Length(VSkip) = VDecls.Count then
      Exit;
  finally
    VDecls.Free;
  end;
  Result := RepoDfmFindings(ACtx.Store, LintRepoFactsOf(ACtx.Store), ACtx.NarrowRule, VSkip);
end;

end.
