unit DRagLint.V165.REPO.Ext;

{ drag-lint 1.65 -- lane R3a (PLAN-RULES-165 section A, rows A9 and A10): two field-repository rules that compare the repository
  with the DFM. Both go through DRagLint.V164.RepoFacts and stay SILENT without a repository, without a resolved repository table
  and on a conflicting table source. (A8 repo-lookup-target-drift is NOT here: its resolver part was left open, see the lane report.)

    repo-derived-field-editable   a grid column bound to a repository field of FIELD_KIND 2 / 3 / 4 / 5 (calc, lookup, internal calc,
                                  aggregate) that the user can edit: no Options.Editing = False on the column, no
                                  Properties.ReadOnly = True, no OptionsData.Editing = False on its view.
    repo-handler-orphan           a repository handler body without its DFM binding (ONGETTEXT_BODY / ONSETTEXT_BODY / ONVALIDATE_BODY /
                                  ONCHANGE_BODY on a persistent TField: OnGetText / OnSetText / OnValidate / OnChange; GRID_DISPLAYTEXT_BODY /
                                  GRID_DRAWCELL_BODY on a grid column: OnGetDisplayText / OnCustomDrawCell), or a DFM handler on a field
                                  whose repository body is empty. A body counts as bound when ANY component of the project bound to the
                                  same table.field states the event.

  Project-wide (lint-all). Suppressible per finding through DL_EXCEPTIONS (rule id, dataset key, table, field, property = the event for
  repo-handler-orphan) and `dl:ok`. Called only by DRagLint.V151.Dispatch (INT adds the lane). No extraction fact is needed. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v165 lane R3a REPO-EXT; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. Only CheckProject does work; the per-file entry points return nil.
  /// Not thread-safe beyond what DRagLint.V164.RepoFacts guarantees (its facts are immutable and process-cached).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165RepoExtRules = class
  public
    /// <summary>Declares the rule ids of this lane (repo-derived-field-editable, repo-handler-orphan).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called once at start-up; touches no file or store.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckProject"/>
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
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check: repo-derived-field-editable and repo-handler-orphan.</summary>
    /// <param name="ACtx">The project; Store is not nil. A rule not wanted by ACtx.NarrowRule is skipped.</param>
    /// <returns>Findings at the .dfm of the form; nil when none, when no repository is configured or readable, or when
    /// the project has no form.</returns>
    /// <remarks>
    /// Reads the index and the repository read-only. A component whose repository table is unresolved or in conflict
    /// between sources, or whose field the repository does not know, is skipped, never guessed.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.TV151ProjectCtx.Wants, DRagLint.V164.RepoFacts.IRepoForm.Components, DRagLint.V164.RepoFacts.LintRepoFactsOf, DRagLint.V164.RepoFacts.RepoFormsOf, DRagLint.V165.REPO.Ext.CheckDerivedEditable, DRagLint.V165.REPO.Ext.CheckHandlers, DRagLint.V165.REPO.Ext.ReportOrphans, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: nil; VFindings.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Wants"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.LintRepoFactsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.RepoFormsOf"/>
    /// <seealso cref="DRagLint.V165.REPO.Ext.CheckDerivedEditable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

const
  /// <summary>Rule id: a calculated / lookup / aggregate repository field sits in an editable grid column.</summary>
  RULE_DERIVED_EDITABLE = 'repo-derived-field-editable';
  /// <summary>Rule id: a repository handler body and the DFM event binding do not match.</summary>
  RULE_HANDLER_ORPHAN = 'repo-handler-orphan';

implementation

uses
  DRagLint.FieldRepo.Exceptions
  , DRagLint.V164.RepoFacts
  ;

const
  CATEGORY = 'field-repo';
  SEVERITY = 'warning';
  KIND_CALC = 2;
  KIND_AGGREGATE = 5;
  PROP_COLUMN_EDITING = 'Options.Editing';
  PROP_COLUMN_READONLY = 'Properties.ReadOnly';
  PROP_VIEW_EDITING = 'OptionsData.Editing';
  VALUE_FALSE = 'False';
  VALUE_TRUE = 'True';
  EVENT_GETTEXT = 'OnGetText';
  EVENT_SETTEXT = 'OnSetText';
  EVENT_VALIDATE = 'OnValidate';
  EVENT_CHANGE = 'OnChange';
  EVENT_DISPLAYTEXT = 'OnGetDisplayText';
  EVENT_DRAWCELL = 'OnCustomDrawCell';
  KEY_SEP = '|';

class procedure TV165RepoExtRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DERIVED_EDITABLE, CATEGORY, SEVERITY,
    'Grid column bound to a calculated, lookup or aggregate repository field (FIELD_KIND 2-5) that the user can edit',
    True));  // OFF until measured on ORM3 (medium FP risk, plan A9)
  ADecls.Add(V151Rule(RULE_HANDLER_ORPHAN, CATEGORY, SEVERITY,
    'Field repository handler body without its DFM event binding, or a DFM handler on a field whose repository body is empty',
    False));  // OFF until measured on ORM3 (low-medium FP risk, plan A10)
end;

class function TV165RepoExtRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@727d -- REVIEWED 2026-12-02 v165 R3a: signature fixed by the V151 dispatcher
begin
  Result := nil;
end;

class function TV165RepoExtRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@39a7 -- REVIEWED 2026-12-02 v165 R3a: signature fixed by the V151 dispatcher
begin
  Result := nil;
end;

class function TV165RepoExtRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@d563 -- REVIEWED 2026-12-02 v165 R3a: signature fixed by the V151 dispatcher
begin
  Result := nil;
end;

{ ---- helpers ---- }

function MakeFinding(const pRule: string; const pForm: IRepoForm; const pComp: TRepoDfmComponent; const pProp: string;  // dl:ok duplicate-code@f7e2 -- REVIEWED 2026-12-03 INT-165: sibling rule-lane scaffolding (per-lane provider pattern); merging lanes is a refactor of its own, not part of the 1.65 integration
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

{ The repository row of a component's field, or False (-> stay silent) when its table is unresolved, conflicting or the field unknown. }
function FieldFact(const pFacts: ILintRepoFacts; const pForm: IRepoForm; const pComp: TRepoDfmComponent;
  out pKey: TRepoKey; out pFact: TRepoFieldFact): Boolean;
begin
  Result := False;
  pKey := Default(TRepoKey);
  pFact := Default(TRepoFieldFact);
  if not pForm.RepoKeyOf(pComp.Name, pKey) or (pKey.TableSource = rtsConflict) then
    Exit;
  Result := pFacts.FindField(pKey.Table, pKey.Field, pFact);
end;

{ ---- A9 repo-derived-field-editable ---- }

function ColumnEditable(const pForm: IRepoForm; const pComp: TRepoDfmComponent): Boolean;
var
  VView: TRepoDfmComponent;
begin
  Result := not SameText(pComp.Value(PROP_COLUMN_EDITING), VALUE_FALSE) and not SameText(pComp.Value(PROP_COLUMN_READONLY), VALUE_TRUE);
  if Result and pForm.FindComponent(pComp.ParentName, VView) then
    Result := not SameText(VView.Value(PROP_VIEW_EDITING), VALUE_FALSE);
end;

procedure CheckDerivedEditable(const pFacts: ILintRepoFacts; const pForm: IRepoForm; const pComp: TRepoDfmComponent;
  const pFindings: TList<TLintFinding>);
var
  VKey: TRepoKey;
  VFact: TRepoFieldFact;
begin
  if (pComp.Role <> rdrGridColumn) or not FieldFact(pFacts, pForm, pComp, VKey, VFact) then
    Exit;
  if (VFact.FieldKind < KIND_CALC) or (VFact.FieldKind > KIND_AGGREGATE) or not ColumnEditable(pForm, pComp) then
    Exit;
  if Silenced(pFacts, RULE_DERIVED_EDITABLE, pForm, VKey, '') then
    Exit;
  pFindings.Add(MakeFinding(RULE_DERIVED_EDITABLE, pForm, pComp, '',
    Format('Grid column %s is editable but %s.%s is a derived field (FIELD_KIND %d); set Properties.ReadOnly or Options.Editing = False',
      [pComp.Name, VKey.Table, VKey.Field, VFact.FieldKind])));
end;

{ ---- A10 repo-handler-orphan ---- }

type
  { A repository body without a binding on the component that carries the key; reported only when no component binds the event. }
  TOrphanBody = record
    Form: IRepoForm;
    Comp: TRepoDfmComponent;
    Key: TRepoKey;
    Event: string;
    Id: string;
  end;

function BodyOf(const pFact: TRepoFieldFact; const pEvent: string): string;
begin
  if SameText(pEvent, EVENT_GETTEXT) then
    Result := pFact.OnGetTextBody
  else if SameText(pEvent, EVENT_SETTEXT) then
    Result := pFact.OnSetTextBody
  else if SameText(pEvent, EVENT_VALIDATE) then
    Result := pFact.OnValidateBody
  else if SameText(pEvent, EVENT_CHANGE) then
    Result := pFact.OnChangeBody
  else if SameText(pEvent, EVENT_DISPLAYTEXT) then
    Result := pFact.GridDisplayTextBody
  else if SameText(pEvent, EVENT_DRAWCELL) then
    Result := pFact.GridDrawCellBody
  else
    Result := '';
end;

function EventsOf(pRole: TRepoDfmRole): TArray<string>;
begin
  case pRole of
    rdrField: Result := [EVENT_GETTEXT, EVENT_SETTEXT, EVENT_VALIDATE, EVENT_CHANGE];
    rdrGridColumn: Result := [EVENT_DISPLAYTEXT, EVENT_DRAWCELL];
  else
    Result := nil;
  end;
end;

procedure CheckHandlers(const pFacts: ILintRepoFacts; const pForm: IRepoForm; const pComp: TRepoDfmComponent;
  const pBound: TDictionary<string, Boolean>; const pOrphans: TList<TOrphanBody>; const pFindings: TList<TLintFinding>);
var
  VKey: TRepoKey;
  VFact: TRepoFieldFact;
  VEvent, VBody, VId: string;
  VOrphan: TOrphanBody;
  VBound: Boolean;
begin
  if not FieldFact(pFacts, pForm, pComp, VKey, VFact) then
    Exit;
  for VEvent in EventsOf(pComp.Role) do
  begin
    VBody := BodyOf(VFact, VEvent);
    VBound := pComp.Value(VEvent) <> '';
    VId := UpperCase(VKey.Table + KEY_SEP + VKey.Field + KEY_SEP + VEvent);
    if VBound and (VBody = '') then
    begin
      if not Silenced(pFacts, RULE_HANDLER_ORPHAN, pForm, VKey, VEvent) then
        pFindings.Add(MakeFinding(RULE_HANDLER_ORPHAN, pForm, pComp, VEvent,
          Format('%s of %s binds a handler, but the field repository stores no %s body for %s.%s',
            [VEvent, pComp.Name, VEvent, VKey.Table, VKey.Field])));
    end
    else if VBound then
      pBound.AddOrSetValue(VId, True)
    else if VBody <> '' then
    begin
      VOrphan.Form := pForm;
      VOrphan.Comp := pComp;
      VOrphan.Key := VKey;
      VOrphan.Event := VEvent;
      VOrphan.Id := VId;
      pOrphans.Add(VOrphan);
    end;
  end;
end;

procedure ReportOrphans(const pFacts: ILintRepoFacts; const pBound: TDictionary<string, Boolean>; const pOrphans: TList<TOrphanBody>;
  const pFindings: TList<TLintFinding>);
var
  VOrphan: TOrphanBody;
  VDone: TDictionary<string, Boolean>;
begin
  VDone := TDictionary<string, Boolean>.Create;
  try
    for VOrphan in pOrphans do
    begin
      if pBound.ContainsKey(VOrphan.Id) or VDone.ContainsKey(VOrphan.Id) then
        Continue;
      VDone.Add(VOrphan.Id, True);
      if Silenced(pFacts, RULE_HANDLER_ORPHAN, VOrphan.Form, VOrphan.Key, VOrphan.Event) then
        Continue;
      pFindings.Add(MakeFinding(RULE_HANDLER_ORPHAN, VOrphan.Form, VOrphan.Comp, '',
        Format('The field repository stores a %s body for %s.%s, but %s has no %s binding in the form',
          [VOrphan.Event, VOrphan.Key.Table, VOrphan.Key.Field, VOrphan.Comp.Name, VOrphan.Event])));
    end;
  finally
    VDone.Free;
  end;
end;

class function TV165RepoExtRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
var
  VFacts: ILintRepoFacts;
  VForms: TArray<IRepoForm>;
  VForm: IRepoForm;
  VComp: TRepoDfmComponent;
  VBound: TDictionary<string, Boolean>;
  VOrphans: TList<TOrphanBody>;
  VFindings: TList<TLintFinding>;
  VEditable, VOrphan: Boolean;
begin
  Result := nil;
  VEditable := ACtx.Wants(RULE_DERIVED_EDITABLE);
  VOrphan := ACtx.Wants(RULE_HANDLER_ORPHAN);
  if not (VEditable or VOrphan) then
    Exit;
  VFacts := LintRepoFactsOf(ACtx.Store);
  if VFacts = nil then
    Exit;
  VForms := RepoFormsOf(ACtx.Store, VFacts);
  if Length(VForms) = 0 then
    Exit;
  VBound := TDictionary<string, Boolean>.Create;
  VOrphans := TList<TOrphanBody>.Create;
  VFindings := TList<TLintFinding>.Create;
  try
    for VForm in VForms do
      for VComp in VForm.Components do
      begin
        if VEditable then
          CheckDerivedEditable(VFacts, VForm, VComp, VFindings);
        if VOrphan then
          CheckHandlers(VFacts, VForm, VComp, VBound, VOrphans, VFindings);
      end;
    if VOrphan then
      ReportOrphans(VFacts, VBound, VOrphans, VFindings);
    Result := VFindings.ToArray;
  finally
    VFindings.Free;
    VOrphans.Free;
    VBound.Free;
  end;
end;

end.
