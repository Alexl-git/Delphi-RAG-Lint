unit DRagLint.V167.DataModule;

{ drag-lint 1.67 -- lane DATAMOD-2 (data-module tooling, slice D2): four project-wide rules over the data modules of
  an index (a .dfm whose root class descends from TDataModule), read through the model of
  DRagLint.Charts.DataModule (the reading of `datamodule report`; nothing is extracted). ON by default (owner ruling
  2026-12-02), thresholds tuned on the Loader2025 and ORM3 client indexes (DATAMOD-2 REPORT-FINAL):

    datamodule-too-large               info     more than 25 datasets, or more than 300 components (persistent fields
                                                included), or used by more than 60 units in code -- one finding per
                                                module, at its class declaration. Thresholds: config "thresholds"
                                                datamodule-too-large (datasets), datamodule-too-large-components,
                                                datamodule-too-large-consumers.
    datamodule-component-unused        hint     a data component (dataset, data source, connection, transaction,
                                                update object) no code reference names, no .dfm binds and no string
                                                literal spells -- at its field declaration (Q3: hint, because the
                                                Loader count is above 100)
    datamodule-ui-unit-in-uses         warning  the module's unit lists a UI unit (Forms, Dialogs, StdCtrls, ExtCtrls,
                                                ComCtrls, Buttons, Grids, DBGrids, DBCtrls, Mask, Menus -- bare, Vcl. or
                                                FMX.) or a unit of the project whose .dfm is a form -- one finding per
                                                module, at the first such uses entry. Q4: a form unit whose global
                                                variable datamodule-form-global already reports for this module is
                                                left out while that rule is on (one finding per place). A module with
                                                no data component (styles, image lists, print dialogs: a UI resource
                                                module) is not reported.
    dataset-shared-by-unrelated-forms  hint     a dataset of the module that 3 or more forms use (a .dfm binding
                                                DataSet = dmMain.qryX, or code naming dmMain.qryX) where none of those
                                                forms opens another (names its global variable or class) -- at the
                                                dataset's field declaration. Threshold: config "thresholds"
                                                dataset-shared-by-unrelated-forms.

  Called only by DRagLint.V151.Dispatch (lane DATAMOD, project-wide only). Needs a TSQLiteSymbolStore (lint-all's
  project index); any other store yields nothing. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model, DRagLint.V151.Api;

const
  /// <summary>Rule id: a data module above the size or consumer thresholds.</summary>
  RULE_DM_TOO_LARGE = 'datamodule-too-large';
  /// <summary>Rule id: a data component of a data module nothing is seen to use.</summary>
  RULE_DM_COMPONENT_UNUSED = 'datamodule-component-unused';
  /// <summary>Rule id: a data module's unit lists a UI unit.</summary>
  RULE_DM_UI_UNIT = 'datamodule-ui-unit-in-uses';
  /// <summary>Rule id: a dataset of a data module used by several forms that do not open one another.</summary>
  RULE_DATASET_SHARED = 'dataset-shared-by-unrelated-forms';
  /// <summary>Default of datamodule-too-large: more datasets than this.</summary>
  DEFAULT_DM_MAX_DATASETS = 25;
  /// <summary>Default of datamodule-too-large: more components (persistent fields included) than this.</summary>
  DEFAULT_DM_MAX_COMPONENTS = 300;
  /// <summary>Default of datamodule-too-large: more units naming the module in code than this.</summary>
  DEFAULT_DM_MAX_CONSUMERS = 60;
  /// <summary>Default of dataset-shared-by-unrelated-forms: at least this many unrelated forms.</summary>
  DEFAULT_SHARED_MIN_FORMS = 3;
  /// <summary>Threshold key (config "thresholds") of the components limit of datamodule-too-large.</summary>
  THRESHOLD_DM_COMPONENTS = 'datamodule-too-large-components';
  /// <summary>Threshold key (config "thresholds") of the consumers limit of datamodule-too-large.</summary>
  THRESHOLD_DM_CONSUMERS = 'datamodule-too-large-consumers';

type
  /// <summary>The limits the four rules use (config thresholds, else the defaults).</summary>
  TDmRuleLimits = record
    /// <summary>datamodule-too-large: more datasets than this.</summary>
    MaxDatasets: Integer;
    /// <summary>datamodule-too-large: more components than this.</summary>
    MaxComponents: Integer;
    /// <summary>datamodule-too-large: more consumer units than this.</summary>
    MaxConsumers: Integer;
    /// <summary>dataset-shared-by-unrelated-forms: at least this many forms.</summary>
    MinSharedForms: Integer;
    /// <summary>The defaults.</summary>
    /// <returns>Limits with every DEFAULT_* value.</returns>
    class function Defaults: TDmRuleLimits; static;
  end;

  /// <summary>Checker entry points of lane DATAMOD (1.67 DATAMOD-2); called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. Project-wide only: the per-file entry points of the lane are the
  /// dispatch's NoFileCheck / NoBytesCheck.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas), DRagLint.V167.RCG4.TUnusedRun.DataRuleSaysIt (DRagLint.V167.RCG4.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch, DRagLint.V167.RCG4</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV167DataModuleRules = class
  public
    /// <summary>Declares the four rule ids of the lane, ON by default.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas), DRagLint.V167.DataModule.TV167DataModuleRules.CheckProject (DRagLint.V167.DataModule.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, DRagLint.V167.DataModule.IntParam, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="DRagLint.V167.DataModule.IntParam"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V167.DataModule.TV167DataModuleRules.AddUnused"/>
    /// <seealso cref="DRagLint.V167.DataModule.TV167DataModuleRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Project-wide check, run once by lint-all after the per-file loop.</summary>
    /// <param name="ACtx">The project; Store is not nil.</param>
    /// <returns>Findings in the data modules' units; nil when the run reports none of the four rules, the store is
    /// not an SQLite project index, or the index holds no data module.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
    /// <summary>Adds the components datamodule-component-unused reports in this run, so that another rule does not report them again.</summary>
    /// <param name="ACtx">The project; nothing is added when the run does not report the rule.</param>
    /// <param name="AKeys">Gets one UnusedKey per component. The caller owns it.</param>
    class procedure AddUnused(const ACtx: TV151ProjectCtx; AKeys: TDictionary<string, Boolean>); static;
    /// <summary>The key of one component in the list of AddUnused.</summary>
    /// <param name="ADfmFileId">The files row of its form file.</param>
    /// <param name="AName">The component's name; upper and lower case are the same.</param>
    /// <returns>File id and name in one text.</returns>
    class function UnusedKey(ADfmFileId: Int64; const AName: string): string; static;
  end;

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils,
  DRagLint.Storage.SQLite, DRagLint.Charts.Index, DRagLint.Lint.RuleCatalog, DRagLint.Charts.DataModule, DRagLint.Lint.DataModuleFormGlobal;

const
  CATEGORY_PROJECT = 'project-wide';
  SEVERITY_INFO = 'info';
  SEVERITY_HINT = 'hint';
  SEVERITY_WARNING = 'warning';
  { UI units a data module should not need, without their Vcl. / FMX. prefix (compared case-insensitively) }
  UI_UNITS: array[0..10] of string = ('FORMS', 'DIALOGS', 'STDCTRLS', 'EXTCTRLS', 'COMCTRLS', 'BUTTONS', 'GRIDS',
    'DBGRIDS', 'DBCTRLS', 'MASK', 'MENUS');
  UI_PREFIXES: array[0..1] of string = ('VCL.', 'FMX.');
  FIRST_LINE = 1;
  FIRST_COL = 1;
  PARAM_THRESHOLD = 'threshold';
  PARAM_TYPE_INT = 'int';

{ The rule's one configurable threshold, as the catalog lists it (config "thresholds", key = the rule id). }
function IntParam(pDefault: Integer): TRuleParam;
begin
  Result.Name:= PARAM_THRESHOLD;
  Result.ParamType:= PARAM_TYPE_INT;
  Result.DefaultVal:= IntToStr(pDefault);
end;

class function TDmRuleLimits.Defaults: TDmRuleLimits;
begin
  Result.MaxDatasets:= DEFAULT_DM_MAX_DATASETS;
  Result.MaxComponents:= DEFAULT_DM_MAX_COMPONENTS;
  Result.MaxConsumers:= DEFAULT_DM_MAX_CONSUMERS;
  Result.MinSharedForms:= DEFAULT_SHARED_MIN_FORMS;
end;

function IsUiUnit(const pUnit: string): Boolean;
begin
  var U: string:= UpperCase(Trim(pUnit));
  for var P: string in UI_PREFIXES do
    if U.StartsWith(P) then
    begin
      U:= Copy(U, Length(P) + 1, MaxInt);
      Break;
    end;
  Result:= IndexStr(U, UI_UNITS) >= 0;
end;

function UpperStem(const pPath: string): string;
begin
  Result:= UpperCase(TPath.ChangeExtension(pPath, ''));
end;

function NewFinding(const pRule, pSeverity: string; pReport: TDataModuleReport; pLine: Integer;
  const pMessage: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= pRule;
  Result.Severity:= pSeverity;
  if (pReport.UnitFileId > 0) and (pLine > 0) then
  begin
    Result.FilePath:= pReport.UnitPath;
    Result.FileId:= pReport.UnitFileId;
    Result.StartLine:= pLine;
  end
  else
  begin
    Result.FilePath:= pReport.Dfm.Path;
    Result.FileId:= pReport.Dfm.FileId;
    Result.StartLine:= FIRST_LINE;
  end;
  Result.StartCol:= FIRST_COL;
  Result.EndLine:= Result.StartLine;
  Result.EndCol:= FIRST_COL;
  Result.Message:= pMessage;
  Result.SymbolName:= pReport.Dfm.RootClass;
end;

{ ---- the forms of the index: root name / class per .dfm stem, and which of them name which (opens) ---- }

type
  TDmForms = class
  strict private
    FIndex: TChartsIndex;
    FRoots: TDictionary<string, string>;   { upper .dfm stem -> upper root name }
    FClasses: TDictionary<string, string>; { upper .dfm stem -> upper root class }
    FNames: TDictionary<string, TList<string>>; { upper unit stem -> upper form names / classes its code names }
  public
    constructor Create(pIndex: TChartsIndex; pModel: TDataModuleModel);
    destructor Destroy; override;
    function IsForm(const pPath: string): Boolean;
    function Opens(const pStemFrom, pStemTo: string): Boolean;
    function DisplayName(const pStem: string): string;
  end;

constructor TDmForms.Create(pIndex: TChartsIndex; pModel: TDataModuleModel);
begin
  inherited Create;
  FIndex:= pIndex;
  FRoots:= TDictionary<string, string>.Create;
  FClasses:= TDictionary<string, string>.Create;
  FNames:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT f.path AS p, o.name AS n, o.class_name AS c ' +
    'FROM dfm_objects o JOIN files f ON f.id = o.file_id WHERE o.depth = 0');
  try
    for var R: TIndexRow in Rows do
      if not pModel.IsDataModuleClass(R.S('c')) then
      begin
        FRoots.AddOrSetValue(UpperStem(R.S('p')), UpperCase(R.S('n')));
        FClasses.AddOrSetValue(UpperStem(R.S('p')), UpperCase(R.S('c')));
      end;
  finally
    Rows.Free;
  end;
  if FRoots.Count = 0 then Exit;
  var Names: TArray<string>:= FRoots.Values.ToArray + FClasses.Values.ToArray;
  Rows:= FIndex.Query('SELECT f.path AS p, UPPER(r.name_text) AS n FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE UPPER(r.name_text) IN (' + TChartsIndex.SqlInList(Names) + ') GROUP BY f.path, UPPER(r.name_text)');
  try
    for var R: TIndexRow in Rows do
    begin
      var Key: string:= UpperStem(R.S('p'));
      var List: TList<string>;
      if not FNames.TryGetValue(Key, List) then
      begin
        List:= TList<string>.Create;
        FNames.Add(Key, List);
      end;
      List.Add(R.S('n'));
    end;
  finally
    Rows.Free;
  end;
end;

destructor TDmForms.Destroy;
begin
  FNames.Free;
  FClasses.Free;
  FRoots.Free;
  inherited;
end;

function TDmForms.IsForm(const pPath: string): Boolean;
begin
  Result:= FRoots.ContainsKey(UpperStem(pPath));
end;

{ pStemFrom's code names the global variable or the class of the form pStemTo. }
function TDmForms.Opens(const pStemFrom, pStemTo: string): Boolean;
begin
  Result:= False;
  var List: TList<string>;
  if (pStemFrom = pStemTo) or not FNames.TryGetValue(pStemFrom, List) then Exit;
  var Root, Cls: string;
  if FRoots.TryGetValue(pStemTo, Root) and List.Contains(Root) then Exit(True);
  if FClasses.TryGetValue(pStemTo, Cls) and List.Contains(Cls) then Exit(True);
end;

function TDmForms.DisplayName(const pStem: string): string;
begin
  Result:= TPath.GetFileName(pStem);
end;

{ ---- the four rules ---- }

procedure CheckTooLarge(pReport: TDataModuleReport; const pLimits: TDmRuleLimits; pOut: TList<TLintFinding>);
begin
  var Datasets: Integer:= Length(pReport.OfRole(dmrDataset));
  var Comps: Integer:= Length(pReport.Components);
  var Consumers: Integer:= Length(pReport.CodeConsumers);
  var Why: TArray<string>:= nil;
  if Datasets > pLimits.MaxDatasets then Why:= Why + [Format('%d datasets (more than %d)', [Datasets, pLimits.MaxDatasets])];
  if Comps > pLimits.MaxComponents then
    Why:= Why + [Format('%d components (more than %d)', [Comps, pLimits.MaxComponents])];
  if Consumers > pLimits.MaxConsumers then
    Why:= Why + [Format('is named by %d units (more than %d)', [Consumers, pLimits.MaxConsumers])];
  if Length(Why) = 0 then Exit;
  pOut.Add(NewFinding(RULE_DM_TOO_LARGE, SEVERITY_INFO, pReport, pReport.ClassLine, Format('Data module %s holds %s -- ' +
    'one module every screen depends on; split it by the forms that use its datasets together (`datamodule report %s` ' +
    'and `ask datamodule-map` show who uses what).', [pReport.Dfm.RootClass, string.Join(', ', Why), pReport.Dfm.RootName])));
end;

procedure CheckUnused(pReport: TDataModuleReport; pOut: TList<TLintFinding>);
begin
  if pReport.UnitFileId <= 0 then Exit; { 2.11: the unit is not indexed (a C++ form): what its code names is not known }
  for var C: TDmComponent in pReport.UnusedComponents do
  begin
    var F: TLintFinding:= NewFinding(RULE_DM_COMPONENT_UNUSED, SEVERITY_HINT, pReport, C.DeclLine, Format('Component %s ' +
      '(%s) of data module %s: no code reference, no .dfm binding and no string literal names it -- remove it, or ' +
      'say why it stays (dl:ok).', [C.Obj.Name, C.Obj.ClsName, pReport.Dfm.RootClass]));
    if C.DeclLine = 0 then F.StartLine:= C.Obj.Line;
    F.EndLine:= F.StartLine;
    pOut.Add(F);
  end;
end;

{ Q4: the form units a datamodule-form-global finding of this module already reports (RelatedFile = the form
  variable's declaring unit), as upper-case unit names. }
function CoveredUnits(pReport: TDataModuleReport; const pFormGlobal: TArray<TLintFinding>): TArray<string>;
begin
  Result:= nil;
  for var F: TLintFinding in pFormGlobal do
    if SameText(F.FilePath, pReport.UnitPath) and (F.RelatedFile <> '') then
      Result:= Result + [UpperCase(TPath.GetFileNameWithoutExtension(F.RelatedFile))];
end;

procedure CheckUiUnits(pIndex: TChartsIndex; pReport: TDataModuleReport; pForms: TDmForms;
  const pFormGlobal: TArray<TLintFinding>; pOut: TList<TLintFinding>);
begin
  if pReport.UnitFileId = 0 then Exit;
  { a module with no data component (styles, image lists, print dialogs) is a UI resource module: UI is its job }
  var HoldsData: Boolean:= False;
  for var C: TDmComponent in pReport.Components do
    HoldsData:= HoldsData or C.IsDataComponent;
  if not HoldsData then Exit;
  var Covered: TArray<string>:= CoveredUnits(pReport, pFormGlobal);
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT u.unit_name AS n, u.start_line AS ln, u.start_col AS col, ' +
    'u.target_file_id AS tf, (SELECT t.path FROM files t WHERE t.id = u.target_file_id) AS tp FROM unit_uses u ' +
    'WHERE u.file_id = ' + IntToStr(pReport.UnitFileId) + ' ORDER BY u.start_line, u.start_col');
  try
    var Names: TArray<string>:= nil;
    var FirstLine, FirstCol: Integer;
    FirstLine:= 0;
    FirstCol:= FIRST_COL;
    for var R: TIndexRow in Rows do
    begin
      var N: string:= R.S('n');
      var IsUi: Boolean:= IsUiUnit(N);
      if not IsUi then
      begin
        { a unit of the project whose .dfm is a form (its own path when the index resolved the uses entry) }
        var Target: string:= R.S('tp');
        if Target = '' then Target:= ExtractFilePath(pReport.UnitPath) + N + '.pas'; { TPath raises on a damaged name in a uses clause }
        IsUi:= pForms.IsForm(Target) and (IndexStr(UpperCase(N), Covered) < 0);
      end;
      if not IsUi then Continue;
      Names:= Names + [N];
      if FirstLine = 0 then
      begin
        FirstLine:= R.I('ln');
        FirstCol:= R.I('col');
      end;
    end;
    if Length(Names) = 0 then Exit;
    var F: TLintFinding:= NewFinding(RULE_DM_UI_UNIT, SEVERITY_WARNING, pReport, FirstLine, Format('Data module %s uses ' +
      'the UI unit(s) %s -- the data layer now depends on the user interface. Move the UI call to the form, or raise ' +
      'an event the form handles.', [pReport.Dfm.RootClass, string.Join(', ', Names)]));
    F.StartCol:= FirstCol;
    F.EndCol:= FirstCol + Length(Names[0]);
    pOut.Add(F);
  finally
    Rows.Free;
  end;
end;

procedure CheckShared(pReport: TDataModuleReport; pForms: TDmForms; const pLimits: TDmRuleLimits;
  pOut: TList<TLintFinding>);
begin
  for var C: TDmComponent in pReport.OfRole(dmrDataset) do
  begin
    var Stems: TArray<string>:= nil;
    for var B in C.InboundBindings do
      if pForms.IsForm(B.FilePath) and (IndexStr(UpperStem(B.FilePath), Stems) < 0) then
        Stems:= Stems + [UpperStem(B.FilePath)];
    for var P: string in C.CodeFiles do
      if pForms.IsForm(P) and (IndexStr(UpperStem(P), Stems) < 0) then Stems:= Stems + [UpperStem(P)];
    if Length(Stems) < pLimits.MinSharedForms then Continue;
    { a form another of them opens shares the dataset with its opener on purpose: left out }
    var Free_: TArray<string>:= nil;
    for var S: string in Stems do
    begin
      var Opened: Boolean:= False;
      for var O: string in Stems do
        if pForms.Opens(O, S) then
        begin
          Opened:= True;
          Break;
        end;
      if not Opened then Free_:= Free_ + [S];
    end;
    if Length(Free_) < pLimits.MinSharedForms then Continue;
    var Shown: TArray<string>:= nil;
    for var S: string in Free_ do Shown:= Shown + [pForms.DisplayName(S)];
    TArray.Sort<string>(Shown);
    var F: TLintFinding:= NewFinding(RULE_DATASET_SHARED, SEVERITY_HINT, pReport, C.DeclLine, Format('Dataset %s of data ' +
      'module %s is used by %d forms that do not open one another (%s) -- they share one cursor, filter and state. ' +
      'Give each form its own dataset (or a clone), or keep the shared state behind the module.', [C.Obj.Name,
      pReport.Dfm.RootClass, Length(Free_), string.Join(', ', Shown)]));
    if C.DeclLine = 0 then F.StartLine:= C.Obj.Line;
    F.EndLine:= F.StartLine;
    pOut.Add(F);
  end;
end;

{ The four rules over every data module of an index. pWanted: the rule ids to compute; pFormGlobal: the datamodule-form-global
  findings of the same run (Q4), nil when that rule is off. Findings sit in the data modules' units (a module whose unit the
  index lacks: at its .dfm). One model (TDataModuleModel) for all modules. }
function DataModuleFindings(pIndex: TChartsIndex; const pWanted: TArray<string>; const pLimits: TDmRuleLimits;
  const pFormGlobal: TArray<TLintFinding>): TArray<TLintFinding>;
begin
  Result:= nil;
  if (pIndex = nil) or (Length(pWanted) = 0) then Exit;
  var Model: TDataModuleModel:= TDataModuleModel.Create(pIndex);
  var Found: TList<TLintFinding>:= TList<TLintFinding>.Create;
  var Forms: TDmForms:= nil;
  try
    var Ids: TArray<Integer>:= Model.DfmFileIds(True);
    if Length(Ids) = 0 then Exit;
    Model.Prime(Ids);
    if (IndexStr(RULE_DM_UI_UNIT, pWanted) >= 0) or (IndexStr(RULE_DATASET_SHARED, pWanted) >= 0) then
      Forms:= TDmForms.Create(pIndex, Model);
    for var Id: Integer in Ids do
    begin
      var R: TDataModuleReport:= Model.Build(Id);
      if R = nil then Continue;
      try
        if IndexStr(RULE_DM_TOO_LARGE, pWanted) >= 0 then CheckTooLarge(R, pLimits, Found);
        if IndexStr(RULE_DM_COMPONENT_UNUSED, pWanted) >= 0 then CheckUnused(R, Found);
        if IndexStr(RULE_DM_UI_UNIT, pWanted) >= 0 then CheckUiUnits(pIndex, R, Forms, pFormGlobal, Found);
        if IndexStr(RULE_DATASET_SHARED, pWanted) >= 0 then CheckShared(R, Forms, pLimits, Found);
      finally
        R.Free;
      end;
    end;
    Result:= Found.ToArray;
  finally
    Forms.Free;
    Found.Free;
    Model.Free;
  end;
end;

{ TV167DataModuleRules }

class function TV167DataModuleRules.UnusedKey(ADfmFileId: Int64; const AName: string): string;
begin
  Result:= ADfmFileId.ToString + '|' + LowerCase(AName);
end;

class procedure TV167DataModuleRules.AddUnused(const ACtx: TV151ProjectCtx; AKeys: TDictionary<string, Boolean>);
begin
  if (ACtx.Store = nil) or ((ACtx.Store as TObject) is not TSQLiteSymbolStore) then Exit;
  if not ACtx.Wants(RULE_DM_COMPONENT_UNUSED) then Exit;
  if not SameText(ACtx.NarrowRule, RULE_DM_COMPONENT_UNUSED) and not ACtx.Cfg.ShouldKeep(RULE_DM_COMPONENT_UNUSED, False) then Exit;
  var Idx: TChartsIndex:= TChartsIndex.CreateOn(ACtx.Store as TSQLiteSymbolStore);
  var Model: TDataModuleModel:= TDataModuleModel.Create(Idx);
  try
    var Ids: TArray<Integer>:= Model.DfmFileIds(True);
    if Length(Ids) = 0 then Exit;
    Model.Prime(Ids);
    for var Id: Integer in Ids do
    begin
      var R: TDataModuleReport:= Model.Build(Id);
      if R = nil then Continue;
      try
        if R.UnitFileId > 0 then
          for var C: TDmComponent in R.UnusedComponents do AKeys.AddOrSetValue(UnusedKey(Id, C.Obj.Name), True);
      finally
        R.Free;
      end;
    end;
  finally
    Model.Free;
    Idx.Free;
  end;
end;

class procedure TV167DataModuleRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DM_TOO_LARGE, CATEGORY_PROJECT, SEVERITY_INFO,
    'A data module above the size limits: more than 25 datasets, more than 300 components or more than 60 units ' +
    'naming it -- one module every screen depends on', True, [IntParam(DEFAULT_DM_MAX_DATASETS)]));
  ADecls.Add(V151Rule(RULE_DM_COMPONENT_UNUSED, CATEGORY_PROJECT, SEVERITY_HINT,
    'A data component of a data module that no code reference names, no .dfm binds and no string literal spells', True));
  ADecls.Add(V151Rule(RULE_DM_UI_UNIT, CATEGORY_PROJECT, SEVERITY_WARNING,
    'A data module''s unit lists a UI unit (Forms, Dialogs, controls) or a form unit of the project -- the data ' +
    'layer depends on the user interface', True));
  ADecls.Add(V151Rule(RULE_DATASET_SHARED, CATEGORY_PROJECT, SEVERITY_HINT,
    'A dataset of a data module used by 3 or more forms that do not open one another -- they share one cursor, ' +
    'filter and state', True, [IntParam(DEFAULT_SHARED_MIN_FORMS)]));
end;

class function TV167DataModuleRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or ((ACtx.Store as TObject) is not TSQLiteSymbolStore) then Exit;
  var Wanted: TArray<string>:= nil;
  var Decls: TList<TV151RuleDecl>:= TList<TV151RuleDecl>.Create;
  try
    Catalog(Decls);
    for var D: TV151RuleDecl in Decls do
      if ACtx.Wants(D.Id) and (SameText(ACtx.NarrowRule, D.Id) or ACtx.Cfg.ShouldKeep(D.Id, not D.Enabled)) then
        Wanted:= Wanted + [D.Id];
  finally
    Decls.Free;
  end;
  if Length(Wanted) = 0 then Exit;
  var Limits: TDmRuleLimits:= TDmRuleLimits.Defaults;
  Limits.MaxDatasets:= ACtx.Cfg.ThresholdFor(RULE_DM_TOO_LARGE, DEFAULT_DM_MAX_DATASETS);
  Limits.MaxComponents:= ACtx.Cfg.ThresholdFor(THRESHOLD_DM_COMPONENTS, DEFAULT_DM_MAX_COMPONENTS);
  Limits.MaxConsumers:= ACtx.Cfg.ThresholdFor(THRESHOLD_DM_CONSUMERS, DEFAULT_DM_MAX_CONSUMERS);
  Limits.MinSharedForms:= ACtx.Cfg.ThresholdFor(RULE_DATASET_SHARED, DEFAULT_SHARED_MIN_FORMS);
  { Q4: one finding per place -- the form units datamodule-form-global reports are its, while the run keeps it }
  var FormGlobal: TArray<TLintFinding>:= nil;
  if (IndexStr(RULE_DM_UI_UNIT, Wanted) >= 0) and ACtx.Cfg.ShouldKeep(DATAMODULE_FORM_GLOBAL_RULE, False) then
    FormGlobal:= CollectDataModuleFormGlobal(ACtx.Store, ACtx.LibStore);
  var Idx: TChartsIndex:= TChartsIndex.CreateOn(ACtx.Store as TSQLiteSymbolStore);
  try
    Result:= DataModuleFindings(Idx, Wanted, Limits, FormGlobal);
  finally
    Idx.Free;
  end;
end;

end.
