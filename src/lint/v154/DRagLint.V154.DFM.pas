unit DRagLint.V154.DFM;

{ Wave v154 (1.54.0-alpha) lane DFM -- dfm-duplicate-tab-order, dfm-conflicting-accelerator,
  dfm-conflicting-shortcut, dfm-action-and-onclick, db-component-on-form, dfm-default-component-name,
  dfm-hint-inactive (G-12 G-21 G-34 G-37) and the shipped default policy of disallowed-dfm-property (G-20).
  All eight rules read the text form file through the object tree of DRagLint.V151.DFMB.Support; three of
  them also read the unit's source text. A binary form file is read as its text.
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; v154 lanes reuse the
  DRagLint.V151.Api types). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule ids of this lane, as `rules --json`, `--rule` and dl:ok markers spell them.</summary>
  RULE_DUP_TAB_ORDER     = 'dfm-duplicate-tab-order';
  /// <summary>Rule id: the Tab key goes back up a column or back to the left in a row.</summary>
  RULE_TAB_NOT_VISUAL    = 'dfm-tab-order-not-visual';
  RULE_CONFLICT_ACCEL    = 'dfm-conflicting-accelerator';
  RULE_CONFLICT_SHORTCUT = 'dfm-conflicting-shortcut';
  RULE_ACTION_ONCLICK    = 'dfm-action-and-onclick';
  RULE_DB_ON_FORM        = 'db-component-on-form';
  RULE_DEFAULT_NAME      = 'dfm-default-component-name';
  RULE_HINT_INACTIVE     = 'dfm-hint-inactive';
  /// <summary>Host rule widened by a shipped default policy (G-20): Connected or Active left True in the form file.</summary>
  RULE_HOST_DISALLOWED   = 'disallowed-dfm-property';
  /// <summary>Host rule widened by 1.70 DFMROUTE: a WebBroker action item streamed without a MethodType line (mtAny is the default and is not streamed) or with MethodType = mtAny accepts every HTTP method.</summary>
  RULE_HOST_ANY_METHOD   = 'web-route-any-method';
  /// <summary>Host rule widened to form files: a connection component whose stored parameters or connection string switch encryption off or accept any server certificate.</summary>
  RULE_HOST_DB_TRANSPORT = 'db-transport-not-secured';

type
  /// <summary>Checker entry points of v154 lane DFM; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// Findings for ids not declared in Catalog are a lane bug: --rule would never reach them.
  /// Only CheckDfm does work: every rule needs the sibling form file.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV154DFMRules = class
  public
    /// <summary>Declares every rule id this lane may emit: new ids (V151Rule) and host ids of in-place expansions (V151Host).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up (unit initialization of DRagLint.V151.Dispatch); must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Host, DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Host"/>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas (parse tree, index, library); this lane has none.</summary>
    /// <param name="ACtx">The file being linted; Store / LibStore may be nil.</param>
    /// <returns>nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.Catalog"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckProject"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the .pas unit's sibling form file: the eight form rules and the default policy.</summary>
    /// <param name="ACtx">The file being linted; ACtx.DfmPath is not empty when this is called.</param>
    /// <returns>Findings located in the .dfm; nil when none or when the form file is a damaged binary one.</returns>
    /// <remarks>
    /// Reads the .pas as text for dfm-action-and-onclick, dfm-default-component-name,
    /// dfm-hint-inactive and db-component-on-form; silent for those when the source cannot be read.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: Default, DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V151.DFMB.Support.TDfmModel.Parse, DRagLint.V154.DFM.CheckAccelerators, DRagLint.V154.DFM.CheckActionOnClick, DRagLint.V154.DFM.CheckDbOnForm, DRagLint.V154.DFM.CheckDbTransport, DRagLint.V154.DFM.CheckDefaultNames, DRagLint.V154.DFM.CheckDefaultPolicy, DRagLint.V154.DFM.CheckHintInactive (+8 more)</para>
    /// <para>Returns: nil; Run.Found.ToArray</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 30 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Parse"/>
    /// <seealso cref="DRagLint.V154.DFM.CheckAccelerators"/>
    /// <seealso cref="DRagLint.V154.DFM.CheckActionOnClick"/>
    /// <seealso cref="DRagLint.V154.DFM.CheckDbOnForm"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the raw bytes; this lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from (ACtx.Path or ACtx.DfmPath).</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.Catalog"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckFile"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; this lane has none.</summary>
    /// <param name="ACtx">The project; Store is not nil.</param>
    /// <returns>nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.Catalog"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckFile"/>
    /// <seealso cref="DRagLint.V154.DFM.TV154DFMRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.Classes
  , System.Generics.Defaults
  , System.IOUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Lint.Config
  , DRagLint.V151.Dfm.Common  { TDfmProp }
  , DRagLint.V151.DFMB.Support
  , DRagLint.V154.DFM.Support
  , DRagLint.Core.FormText  { 2.7: a binary form as its text }
  , DRagLint.V290.NewaActiveData
  ;

const
  SEV_HINT    = 'hint';
  SEV_INFO    = 'info';
  SEV_WARNING = 'warning';
  CAT_BUGS    = 'bug-patterns';
  CAT_VISUAL  = 'visual';
  CAT_STRUCT  = 'structure';

type
  /// <summary>One run over one form file: the tree, the source text and the finding sink.</summary>
  TFormRun = record
    Ctx  : TV151FileCtx;
    Model: TDfmModel;
    Src  : string;
    Found: TList<TLintFinding>;
    procedure Add(const ARule, ADefaultSev: string; ALine, ACol: Integer; const AMessage: string);
    procedure AddAtProp(const ARule, ADefaultSev: string; const AObj: TDfmObj; const AProp, AMessage: string);
  end;

procedure TFormRun.Add(const ARule, ADefaultSev: string; ALine, ACol: Integer; const AMessage: string);
begin
  var F: TLintFinding:= Default(TLintFinding);
  F.RuleId   := ARule;
  F.FilePath := Ctx.DfmPath;
  F.StartLine:= ALine;
  F.StartCol := ACol;
  F.EndLine  := ALine;
  F.EndCol   := ACol + 1;
  F.Severity := Ctx.Cfg.ApplySeverity(ARule, ADefaultSev);
  F.Message  := AMessage;
  Found.Add(F);
end;

procedure TFormRun.AddAtProp(const ARule, ADefaultSev: string; const AObj: TDfmObj; const AProp, AMessage: string);
begin
  var I: Integer:= AObj.IndexOfProp(AProp);
  if I >= 0 then Add(ARule, ADefaultSev, AObj.Props[I].Line, AObj.Props[I].Col, AMessage)
  else Add(ARule, ADefaultSev, AObj.Line, 1, AMessage);
end;

class procedure TV154DFMRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DUP_TAB_ORDER, CAT_VISUAL,SEV_INFO,
    'Two sibling controls of a form file store the same TabOrder -- the Tab key visits them in an arbitrary order'));
  ADecls.Add(V151Rule(RULE_TAB_NOT_VISUAL, CAT_VISUAL,SEV_HINT,
    'The Tab key goes from one control to the control above it in the same column, or to the left of it in the same row', False));
  ADecls.Add(V151Rule(RULE_CONFLICT_ACCEL, CAT_BUGS, SEV_INFO,
    'Two sibling captions (or two items of one menu level) use the same Alt key -- the second one can not be reached by its underlined letter'));
  ADecls.Add(V151Rule(RULE_CONFLICT_SHORTCUT, CAT_BUGS, SEV_WARNING,
    'Two actions of one action list, or two items of one menu, carry the same shortcut -- only one of them runs'));
  ADecls.Add(V151Rule(RULE_ACTION_ONCLICK, CAT_BUGS, SEV_WARNING,
    'A control has an Action and its own OnClick -- the OnClick handler runs instead of the action unless it calls the action itself'));
  ADecls.Add(V151Rule(RULE_DB_ON_FORM, CAT_STRUCT, SEV_HINT,
    'A database access component (connection, query, table, stored procedure) sits on a form instead of a data module', False));
  ADecls.Add(V151Rule(RULE_DEFAULT_NAME, CAT_STRUCT, SEV_HINT,
    'A component that code refers to still has the name the designer gave it (Button1, Label7) -- the code does not say what it is', False));
  ADecls.Add(V151Rule(RULE_HINT_INACTIVE, CAT_BUGS, SEV_HINT,
    'A control stores a Hint but ShowHint is False and ParentShowHint is False -- the hint is never shown', False));
  ADecls.Add(V151Host(RULE_HOST_DISALLOWED));
  ADecls.Add(V151Host(RULE_HOST_ANY_METHOD));
  ADecls.Add(V151Host(RULE_HOST_DB_TRANSPORT));
end;

{ ---------------------------------------------------------------------------
  G-12 dfm-duplicate-tab-order
  --------------------------------------------------------------------------- }

procedure CheckTabOrder(var ARun: TFormRun);
begin
  for var P: TDfmObj in ARun.Model.All do
  begin
    { a layout container orders its controls itself; the children of a splitter belong to its panes (each pane
      numbers its own), so equal numbers under a splitter are not a clash (all 61 findings of the first M2022 run) }
    if ContainsText(ClassLeaf(P.ClsName), 'Layout') or ContainsText(ClassLeaf(P.ClsName), 'Splitter') then Continue;
    var Seen: TDictionary<Integer, TDfmObj>:= TDictionary<Integer, TDfmObj>.Create;
    try
      for var K: TDfmObj in P.Kids do
      begin
        if not K.Has('TabOrder') or BoolPropIs(K, 'Visible', False) or BoolPropIs(K, 'TabStop', False) then Continue;
        var N: Integer:= StrToIntDef(Trim(K.Val('TabOrder')), -1);
        if N < 0 then Continue;
        var First: TDfmObj;
        if Seen.TryGetValue(N, First) then
          ARun.AddAtProp(RULE_DUP_TAB_ORDER, SEV_INFO, K, 'TabOrder',
            Format('%s: %s stores TabOrder = %d, the same as its sibling %s -- the Tab key order of the two is arbitrary.',
              [K.ObjName, K.ClsName, N, First.ObjName]))
        else Seen.Add(N, K);
      end;
    finally
      Seen.Free;
    end;
  end;
end;

{ ---------------------------------------------------------------------------
  2.8 PALGAP28 dfm-tab-order-not-visual
  --------------------------------------------------------------------------- }

const
  { edges this near stand in one line; a control must be this far away to be another row or column }
  LINE_SLACK = 4;
  NEXT_LINE  = 10;
  { controls that store a TabOrder although the Tab key passes them }
  PASSED_CLASSES: array[0..4] of string = ('Label', 'StaticText', 'ProgressBar', 'ToolBar', 'UpDown');

{ True when the Tab key stops at AObj or at a control inside it. A panel or group box takes no focus itself: without a control that does,
  the Tab key passes it (a heading made of a panel and labels). }
function TakesFocus(const AObj: TDfmObj): Boolean;
begin
  var LClass: string:= ClassLeaf(AObj.ClsName);
  for var LPassed: string in PASSED_CLASSES do
    if ContainsText(LClass, LPassed) then Exit(False);
  if BoolPropIs(AObj, 'Visible', False) or BoolPropIs(AObj, 'TabStop', False) then Exit(False);
  if not (ContainsText(LClass, 'Panel') or ContainsText(LClass, 'GroupBox')) or BoolPropIs(AObj, 'TabStop', True) then Exit(AObj.Has('TabOrder'));
  for var K: TDfmObj in AObj.Kids do
    if TakesFocus(K) then Exit(True);
  Result:= False;
end;

{ A control the Tab key stops at, with a stored place and order. }
function IsTabStop(const AObj: TDfmObj): Boolean;
begin
  if AObj.Has('Align') or not AObj.Has('Left') or not AObj.Has('Top') then Exit(False);
  Result:= (StrToIntDef(Trim(AObj.Val('TabOrder')), -1) >= 0) and TakesFocus(AObj);
end;

function PropInt(const AObj: TDfmObj; const AName: string): Integer;
begin
  Result:= StrToIntDef(Trim(AObj.Val(AName)), 0);
end;

{ '' when the step from AFrom to ATo is a normal one: down, to the right, or to another row and column. }
function StepBack(const AFrom, ATo: TDfmObj): string;
begin
  var LDown: Integer:= PropInt(ATo, 'Top') - PropInt(AFrom, 'Top');
  var LRight: Integer:= PropInt(ATo, 'Left') - PropInt(AFrom, 'Left');
  Result:= '';
  if (Abs(LRight) <= LINE_SLACK) and (LDown <= -NEXT_LINE) then Result:= 'up to'
  else if (Abs(LDown) <= LINE_SLACK) and (LRight <= -NEXT_LINE) then Result:= 'back to';
end;

{ One finding per container: the first step back, and how many there are. }
procedure CheckTabVisual(var ARun: TFormRun);
begin
  for var P: TDfmObj in ARun.Model.All do
  begin
    if ContainsText(ClassLeaf(P.ClsName), 'Layout') or ContainsText(ClassLeaf(P.ClsName), 'Splitter') then Continue;
    var LStops: TList<TDfmObj>:= TList<TDfmObj>.Create;
    try
      for var K: TDfmObj in P.Kids do
        if IsTabStop(K) then LStops.Add(K);
      LStops.Sort(TComparer<TDfmObj>.Construct(
        function(const ALeft, ARight: TDfmObj): Integer
        begin
          Result:= PropInt(ALeft, 'TabOrder') - PropInt(ARight, 'TabOrder');
        end));
      var LSteps: Integer:= 0;
      var LFirst: Integer:= 0;
      for var I: Integer:= 1 to LStops.Count - 1 do
        if (PropInt(LStops[I], 'TabOrder') > PropInt(LStops[I - 1], 'TabOrder')) and (StepBack(LStops[I - 1], LStops[I]) <> '') then
        begin
          Inc(LSteps);
          if LSteps = 1 then LFirst:= I;
        end;
      if LSteps > 0 then
        ARun.AddAtProp(RULE_TAB_NOT_VISUAL, SEV_HINT, LStops[LFirst], 'TabOrder',
          Format('The Tab key goes from %s %s %s, against the order on the form (%d such step(s) in %s)',
            [LStops[LFirst - 1].ObjName, StepBack(LStops[LFirst - 1], LStops[LFirst]), LStops[LFirst].ObjName, LSteps, P.ObjName]));
    finally
      LStops.Free;
    end;
  end;
end;

{ ---------------------------------------------------------------------------
  G-12 dfm-conflicting-accelerator
  --------------------------------------------------------------------------- }

{ The accelerator of an object with a visible caption; #0 when it has none. }
function VisibleAccelerator(const AObj: TDfmObj): Char;
begin
  Result:= #0;
  if not IsAcceleratorClass(AObj.ClsName) or not AObj.Has('Caption') then Exit;
  if BoolPropIs(AObj, 'Visible', False) or BoolPropIs(AObj, 'ShowAccelChar', False) then Exit;
  Result:= AcceleratorOf(DecodeDfmString(AObj.Val('Caption')));
end;

{ 2.9: two items of the bar manager ABars with one letter in the same ItemLinks list: one menu or one bar shows both. One finding for
  each item. }
procedure CheckBarLinks(var ARun: TFormRun; const ABars: TDfmObj);
begin
  var LLists: TRegEx:= TRegEx.Create('ItemLinks\s*=\s*<([^<>]*)>', [roIgnoreCase]);
  var LLinks: TRegEx:= TRegEx.Create('\bItemName\s*=\s*''(\w+)''', [roIgnoreCase]);
  var LTold: TArray<TDfmObj>:= nil;
  for var LHolder: TDfmObj in ARun.Model.All do
    for var LProp: TDfmProp in LHolder.Props do
      for var LList: TMatch in LLists.Matches(if SameText(LProp.Name, 'ItemLinks') then 'ItemLinks = ' + LProp.Value else LProp.Value) do
      begin
        var LSeen: TArray<TDfmObj>:= nil;
        for var LLink: TMatch in LLinks.Matches(LList.Groups[1].Value) do
        begin
          var LItem: TDfmObj:= ARun.Model.Find(LLink.Groups[1].Value);
          if (LItem = nil) or (LItem.Parent <> ABars) or (VisibleAccelerator(LItem) = #0) then Continue;
          for var LFirst: TDfmObj in LSeen do
            if (LFirst <> LItem) and (VisibleAccelerator(LFirst) = VisibleAccelerator(LItem)) and not TArray.Contains<TDfmObj>(LTold, LItem) then
            begin
              LTold:= LTold + [LItem];
              ARun.AddAtProp(RULE_CONFLICT_ACCEL, SEV_INFO, LItem, 'Caption',
                Format('%s: %s uses the accelerator Alt+%s, the same as %s in the same menu or bar -- one of them can not be reached by its letter.',
                  [LItem.ObjName, LItem.ClsName, VisibleAccelerator(LItem), LFirst.ObjName]));
            end;
          LSeen:= LSeen + [LItem];
        end;
      end;
end;

procedure CheckAccelerators(var ARun: TFormRun);
begin
  for var P: TDfmObj in ARun.Model.All do
  begin
    { 2.9: a bar manager holds the items of all its menus and bars in one list; which of them stand in one menu is in ItemLinks }
    if ContainsText(P.ClsName, 'BarManager') then
    begin
      CheckBarLinks(ARun, P);
      Continue;
    end;
    var Seen: TDictionary<Char, TDfmObj>:= TDictionary<Char, TDfmObj>.Create;
    try
      for var K: TDfmObj in P.Kids do
      begin
        if not IsAcceleratorClass(K.ClsName) or not K.Has('Caption') then Continue;
        if BoolPropIs(K, 'Visible', False) or BoolPropIs(K, 'ShowAccelChar', False) then Continue;
        var Key: Char:= AcceleratorOf(DecodeDfmString(K.Val('Caption')));
        if Key = #0 then Continue;
        var First: TDfmObj;
        if Seen.TryGetValue(Key, First) then
          ARun.AddAtProp(RULE_CONFLICT_ACCEL, SEV_INFO, K, 'Caption',
            Format('%s: %s uses the accelerator Alt+%s, the same as its sibling %s -- one of them can not be reached by its letter.',
              [K.ObjName, K.ClsName, Key, First.ObjName]))
        else Seen.Add(Key, K);
      end;
    finally
      Seen.Free;
    end;
  end;
end;

{ ---------------------------------------------------------------------------
  G-12 dfm-conflicting-shortcut
  --------------------------------------------------------------------------- }

{ The menu a menu item belongs to (its nearest ancestor that is a menu but not an item); else the parent. }
function ShortCutScope(const AObj: TDfmObj): TDfmObj;
begin
  Result:= AObj.Parent;
  if not ContainsText(AObj.ClsName, 'MenuItem') then Exit;
  var O: TDfmObj:= AObj.Parent;
  while O <> nil do
  begin
    if ContainsText(O.ClsName, 'Menu') and not ContainsText(O.ClsName, 'MenuItem') then Exit(O);
    O:= O.Parent;
  end;
end;

{ What the shortcut's neighbours are called in the message. }
function ScopeWord(const AObj: TDfmObj): string;
begin
  if ContainsText(AObj.ClsName, 'MenuItem') then Exit('menu');
  Result:= if ContainsText(AObj.ClsName, 'dxBar') then 'bar manager' else 'action list';
end;

procedure CheckShortcuts(var ARun: TFormRun);
begin
  var Seen: TDictionary<string, TDfmObj>:= TDictionary<string, TDfmObj>.Create;
  try
    for var K: TDfmObj in ARun.Model.All do
    begin
      if not K.Has('ShortCut') or K.Has('Action') then Continue;
      if BoolPropIs(K, 'Visible', False) or BoolPropIs(K, 'Enabled', False) or SameText(Trim(K.Val('Visible')), 'ivNever') then Continue;
      var V: Integer:= StrToIntDef(Trim(K.Val('ShortCut')), 0);
      if V = 0 then Continue;
      var Scope: TDfmObj:= ShortCutScope(K);
      var Key: string:= IntToHex(NativeInt(Pointer(Scope)), 1) + '/' + IntToStr(V);
      var First: TDfmObj;
      if Seen.TryGetValue(Key, First) then
        ARun.AddAtProp(RULE_CONFLICT_SHORTCUT, SEV_WARNING, K, 'ShortCut',
          Format('%s: %s has the shortcut %s, the same as %s in the same %s -- only one of them runs.',
            [K.ObjName, K.ClsName, ShortCutName(V), First.ObjName, ScopeWord(K)]))
      else Seen.Add(Key, K);
    end;
  finally
    Seen.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  G-12 dfm-action-and-onclick
  --------------------------------------------------------------------------- }

procedure CheckActionOnClick(var ARun: TFormRun);
begin
  if ARun.Src = '' then Exit;
  for var K: TDfmObj in ARun.Model.All do
  begin
    if not (K.Has('Action') and K.Has('OnClick')) then Continue;
    var ActName: string:= Trim(K.Val('Action'));
    var Handler: string:= Trim(K.Val('OnClick'));
    if (ActName = '') or SameText(ActName, 'nil') or (Handler = '') then Continue;
    var Act: TDfmObj:= ARun.Model.Find(ActName);
    var ActHandler: string:= if Act <> nil then Trim(Act.Val('OnExecute')) else '';
    if (ActHandler <> '') and SameText(ActHandler, Handler) then Continue;
    var Body: string:= MethodBody(ARun.Src, Handler);
    if Body = '' then Continue;  { handler not visible in this unit: it may call the action }
    if ContainsText(Body, 'Execute') or ContainsText(Body, 'Action') or ((ActHandler <> '') and ContainsText(Body, ActHandler)) then Continue;
    ARun.AddAtProp(RULE_ACTION_ONCLICK, SEV_WARNING, K, 'OnClick',
      Format('%s: %s has Action = %s and its own OnClick = %s -- the handler runs instead of the action and does not call it.',
        [K.ObjName, K.ClsName, ActName, Handler]));
  end;
end;

{ ---------------------------------------------------------------------------
  G-21 db-component-on-form
  --------------------------------------------------------------------------- }

function RootIsDataModule(const ARun: TFormRun; const ARoot: TDfmObj): Boolean;
begin
  var Cls: string:= ClassLeaf(ARoot.ClsName);
  if ContainsText(Cls, 'DataModule') or ContainsText(Cls, 'DataMod') or StartsText('TDM', Cls) then Exit(True);
  Result:= (ARun.Src <> '') and TRegEx.IsMatch(ARun.Src,
    '\b' + TRegEx.Escape(Cls) + '\s*=\s*class\s*\(\s*[\w.]*(DataModule|DM)\w*\s*\)', [roIgnoreCase]);
end;

procedure CheckDbOnForm(var ARun: TFormRun);
begin
  if ARun.Model.All.Count = 0 then Exit;
  var Root: TDfmObj:= ARun.Model.All[0];
  if RootIsDataModule(ARun, Root) then Exit;
  var Hits: TList<TDfmObj>:= TList<TDfmObj>.Create;
  try
    for var I:= 1 to ARun.Model.All.Count - 1 do
      if IsDbAccessClass(ARun.Model.All[I].ClsName) then Hits.Add(ARun.Model.All[I]);
    for var K: TDfmObj in Hits do
      ARun.Add(RULE_DB_ON_FORM, SEV_HINT, K.Line, 1,
        Format('%s: %s is a database component on the form %s (%d on this form) -- move it to a data module.',
          [K.ObjName, K.ClsName, Root.ObjName, Hits.Count]));
  finally
    Hits.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  G-34 dfm-default-component-name
  --------------------------------------------------------------------------- }

{ v169 DFMFLAKY: the unit is read once (TCodeUseIndex), not once per component -- per-name reads cost ~8 s on
  M2022 VARINSP and the per-rule time budget then dropped the rule there on some runs only. }
procedure CheckDefaultNames(var ARun: TFormRun);
begin
  if ARun.Src = '' then Exit;
  var CodeUses: TCodeUseIndex:= nil;
  try
    for var I:= 1 to ARun.Model.All.Count - 1 do
    begin
      var K: TDfmObj:= ARun.Model.All[I];
      if not HasDefaultName(K) then Continue;
      if CodeUses = nil then CodeUses:= TCodeUseIndex.Create(ARun.Src);
      if CodeUses.Count(K.ObjName) = 0 then Continue;
      ARun.Add(RULE_DEFAULT_NAME, SEV_HINT, K.Line, 1,
        Format('%s: %s keeps the name the designer gave it and the unit refers to it -- rename it to what it is for.',
          [K.ObjName, K.ClsName]));
    end;
  finally
    CodeUses.Free;
  end;
end;

{ ---------------------------------------------------------------------------
  G-37 dfm-hint-inactive
  --------------------------------------------------------------------------- }

procedure CheckHintInactive(var ARun: TFormRun);
begin
  if (ARun.Src = '') or SourceControlsHints(ARun.Src) then Exit;
  for var K: TDfmObj in ARun.Model.All do
  begin
    if not K.Has('Hint') or ContainsText(K.ClsName, 'MenuItem') or ContainsText(K.ClsName, 'Action')
      or ContainsText(K.ClsName, 'Field') then Continue;
    var Text: string:= Trim(K.Val('Hint'));
    if (Text = '') or (Text = '''''') then Continue;
    if not HintIsInactive(K) then Continue;
    ARun.AddAtProp(RULE_HINT_INACTIVE, SEV_HINT, K, 'Hint',
      Format('%s: %s stores a Hint, but ShowHint and ParentShowHint are False up its parent chain -- the hint is never shown.',
        [K.ObjName, K.ClsName]));
  end;
end;

{ ---------------------------------------------------------------------------
  G-20 shipped default policy of disallowed-dfm-property
  --------------------------------------------------------------------------- }

{ True when the project's own policy list (dfm_properties, or a dfm: entry of names) already names the
  property -- then the project decides. }
function PolicyNamesProp(const ACfg: TLintConfig; const AProp: string): Boolean;
begin
  Result:= False;
  for var E in ACfg.DfmPolicyEntries do
  begin
    var Body: string:= E.Name;
    var Eq: Integer:= Pos('=', Body);
    if Eq > 0 then Body:= Trim(Copy(Body, 1, Eq - 1));
    var Dot: Integer:= Pos('.', Body);
    if (Dot > 0) and SameText(Trim(Copy(Body, Dot + 1, MaxInt)), AProp) then Exit(True);
  end;
end;

procedure CheckDefaultPolicy(var ARun: TFormRun);
begin
  if WantsActiveData(ARun.Ctx) then Exit;  { dataset-active-in-form asks the class and reports the same places }
  var ConnOwned: Boolean:= PolicyNamesProp(ARun.Ctx.Cfg, 'Connected');
  var ActiveOwned: Boolean:= PolicyNamesProp(ARun.Ctx.Cfg, 'Active');
  for var K: TDfmObj in ARun.Model.All do
  begin
    var Leaf: string:= ClassLeaf(K.ClsName);
    if not ConnOwned and BoolPropIs(K, 'Connected', True) and IsDbAccessClass(K.ClsName)
      and (ContainsText(Leaf, 'Connection') or ContainsText(Leaf, 'Database')) then
      ARun.AddAtProp(RULE_HOST_DISALLOWED, SEV_WARNING, K, 'Connected',
        Format('%s.Connected (%s) is True in the form file -- the program opens the developer''s database at start-up; connect in code (default policy).',
          [K.ClsName, K.ObjName]))
    else if not ActiveOwned and BoolPropIs(K, 'Active', True) and IsDbAccessClass(K.ClsName)
      and not ContainsText(Leaf, 'Connection') and not ContainsText(Leaf, 'Database') then
      ARun.AddAtProp(RULE_HOST_DISALLOWED, SEV_WARNING, K, 'Active',
        Format('%s.Active (%s) is True in the form file -- the dataset is opened with the developer''s data at start-up; open it in code (default policy).',
          [K.ClsName, K.ObjName]));
  end;
end;

{ ---------------------------------------------------------------------------
  1.70 DFMROUTE web-route-any-method (Sonar S3752) on a form file
  --------------------------------------------------------------------------- }

const
  ROUTE_NO_METHOD = 'has no MethodType (mtAny is the default and is not streamed)';
  ROUTE_EXPLICIT_ANY = 'sets MethodType to mtAny';

type
  /// <summary>What one `item ... end` block of a WebBroker `Actions = <...>` collection says about its route.</summary>
  TRouteItem = record
    Line     : Integer;
    HasRoute : Boolean;
    Disabled : Boolean;
    AnyMethod: Boolean;
    Explicit : Boolean;  { the form file holds a MethodType line }
    procedure Reset(ALine: Integer);
  end;

procedure TRouteItem.Reset(ALine: Integer);
begin
  Self:= Default(TRouteItem);
  Line:= ALine;
  AnyMethod:= True;
end;

{ One property line of an action item folded into AItem: a PathInfo / OnAction makes it a route, Enabled = False
  switches it off, and any MethodType but mtAny names the methods. }
procedure ReadRouteProp(const ALine: string; var AItem: TRouteItem);
begin
  var Eq: Integer:= Pos('=', ALine);
  if Eq = 0 then Exit;
  var Key: string:= Trim(Copy(ALine, 1, Eq - 1));
  var Val: string:= Trim(Copy(ALine, Eq + 1, MaxInt));
  if SameText(Key, 'PathInfo') or SameText(Key, 'OnAction') then AItem.HasRoute:= True
  else if SameText(Key, 'Enabled') then AItem.Disabled:= SameText(Val, 'False')
  else if SameText(Key, 'MethodType') then
  begin
    AItem.AnyMethod:= SameText(Val, 'mtAny');
    AItem.Explicit:= True;
  end;
end;

{ TWebActionItem.MethodType defaults to mtAny and a default is not streamed: an item of a WebBroker module's
  Actions collection (PathInfo / OnAction) with no MethodType line, or with MethodType = mtAny written out, answers
  GET, POST and every other method; the message says which of the two it is.
  The finding sits on the item's own line. A disabled item and a collection of another component (no PathInfo /
  OnAction in its items) stay silent. }
procedure CheckWebRoutes(var ARun: TFormRun);
begin
  for var K: TDfmObj in ARun.Model.All do
  begin
    var P: Integer:= K.IndexOfProp('Actions');
    if (P < 0) or not StartsStr('<', K.Props[P].Value) then Continue;
    var Lines: TArray<string>:= K.Props[P].Value.Split([#10]);
    var Item: TRouteItem:= Default(TRouteItem);
    var InItem: Boolean:= False;
    for var L: Integer:= 0 to High(Lines) do
    begin
      var T: string:= Trim(Lines[L]);
      if StartsStr('<', T) then T:= Trim(Copy(T, 2, MaxInt));
      if SameText(T, 'item') then
      begin
        Item.Reset(K.Props[P].Line + L);
        InItem:= True;
      end
      else if InItem and (SameText(T, 'end') or SameText(T, 'end>')) then
      begin
        InItem:= False;
        if Item.HasRoute and not Item.Disabled and Item.AnyMethod then
          ARun.Add(RULE_HOST_ANY_METHOD, SEV_WARNING, Item.Line, 1,
            Format('%s: an action item of %s %s -- it accepts every HTTP method (CWE-352); set MethodType to mtGet / mtPost / ...',
              [K.ObjName, K.ClsName, if Item.Explicit then ROUTE_EXPLICIT_ANY else ROUTE_NO_METHOD]));
      end
      else if InItem then ReadRouteProp(T, Item);
    end;
  end;
end;

{ ---------------------------------------------------------------------------
  db-transport-not-secured on a form file
  --------------------------------------------------------------------------- }

const
  { the keys and values of rules\db-transport-not-secured.scm; here the component is known to be a connection,
    so Encrypt and UseSSL need no second connection keyword }
  DB_PLAIN_RX = '\b(Encrypt|UseSSL|Use Encryption for Data)\s*=\s*(no|false|0|optional)\b|\bWireCrypt\s*=\s*Disabled\b'
    + '|\bSslMode\s*=\s*(disabled?|none|allow|prefer|preferred)\b';
  DB_TRUST_RX = '\bTrust ?Server ?Certificate\s*=\s*(yes|true|1)\b|\bSSL_(WeakValidation|AllowInvHost)\s*=\s*(true|yes)\b';
  { a server on the same machine, or a file database: nothing crosses the network }
  DB_LOCAL_RX = '\b(Server|Data Source|Host)\s*=\s*(localhost|127\.|::1|\(local|\.(\\|;|$))|\bDriverID\s*=\s*SQLite';

{ FireDAC stores its parameters as Params.Strings (one literal per line), ADO as ConnectionString (one literal, split
  over lines with '+'). One finding per offending parameter line / connection string. }
procedure CheckDbTransport(var ARun: TFormRun);
begin
  var LocalRx: TRegEx:= TRegEx.Create(DB_LOCAL_RX, [roIgnoreCase]);
  var TrustRx: TRegEx:= TRegEx.Create(DB_TRUST_RX, [roIgnoreCase]);
  var PlainRx: TRegEx:= TRegEx.Create(DB_PLAIN_RX, [roIgnoreCase]);
  for var K: TDfmObj in ARun.Model.All do
  begin
    if not IsDbAccessClass(K.ClsName) or not ContainsText(ClassLeaf(K.ClsName), 'Connection') then Continue;
    for var Prop: string in ['Params.Strings', 'ConnectionString'] do
    begin
      var P: Integer:= K.IndexOfProp(Prop);
      if P < 0 then Continue;
      var Lines: TArray<string>:= [DecodeDfmString(K.Props[P].Value)];
      if SameText(Prop, 'Params.Strings') then
      begin
        Lines:= K.Props[P].Value.Split([#10]);
        for var I: Integer:= 0 to High(Lines) do
          Lines[I]:= DecodeDfmString(Lines[I].Trim([' ', '(', ')', #13, #9]));
      end;
      if LocalRx.IsMatch(string.Join(';', Lines)) then Continue;
      for var I: Integer:= 0 to High(Lines) do
      begin
        var Trusts: Boolean:= TrustRx.IsMatch(Lines[I]);
        if Trusts or PlainRx.IsMatch(Lines[I]) then
          ARun.Add(RULE_HOST_DB_TRANSPORT, SEV_WARNING, K.Props[P].Line + I, 1,
            Format('%s: %s %s -- the login and the data can be read or changed on the network; require encryption and validate the server certificate.',
              [K.ObjName, K.ClsName, if Trusts then 'accepts any server certificate (CWE-295)' else 'connects without encryption (CWE-319)']));
      end;
    end;
  end;
end;

{ ---------------------------------------------------------------------------
  entry points
  --------------------------------------------------------------------------- }

class function TV154DFMRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@6d9b -- REVIEWED 2026-11-24 v154 DFM: signature fixed by the TV151 lane interface; every rule of this lane needs the form file
begin
  Result:= nil;
end;

class function TV154DFMRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if ACtx.DfmPath = '' then Exit;
  var Run: TFormRun:= Default(TFormRun);
  Run.Ctx:= ACtx;
  try
    Run.Model:= TDfmModel.Parse(TEncoding.ANSI.GetString(ReadFormBytes(ACtx.DfmPath)));
  except  // dl:ok bare-except@8f3b, try-except-swallowed@8f3b -- REVIEWED 2026-11-24 v154 DFM: an unreadable form file means the rules stay silent: no finding beats a false finding
    Exit;
  end;
  Run.Found:= TList<TLintFinding>.Create;
  try
    if Run.Model.All.Count = 0 then Exit;
    Run.Src:= ReadSource(ACtx.Path);
    if ACtx.Wants(RULE_DUP_TAB_ORDER) then CheckTabOrder(Run);
    if ACtx.Wants(RULE_TAB_NOT_VISUAL) then CheckTabVisual(Run);
    if ACtx.Wants(RULE_CONFLICT_ACCEL) then CheckAccelerators(Run);
    if ACtx.Wants(RULE_CONFLICT_SHORTCUT) then CheckShortcuts(Run);
    if ACtx.Wants(RULE_ACTION_ONCLICK) then CheckActionOnClick(Run);
    if ACtx.Wants(RULE_DB_ON_FORM) then CheckDbOnForm(Run);
    if ACtx.Wants(RULE_DEFAULT_NAME) then CheckDefaultNames(Run);
    if ACtx.Wants(RULE_HINT_INACTIVE) then CheckHintInactive(Run);
    if ACtx.Wants(RULE_HOST_DISALLOWED) then CheckDefaultPolicy(Run);
    if ACtx.Wants(RULE_HOST_ANY_METHOD) then CheckWebRoutes(Run);
    if ACtx.Wants(RULE_HOST_DB_TRANSPORT) then CheckDbTransport(Run);
    Result:= Run.Found.ToArray;
  finally
    Run.Found.Free;
    Run.Model.Free;
  end;
end;

class function TV154DFMRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@aa3f -- REVIEWED 2026-11-24 v154 DFM: signature fixed by the TV151 lane interface; this lane has no raw-byte check
begin
  Result:= nil;
end;

class function TV154DFMRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@2af0 -- REVIEWED 2026-11-24 v154 DFM: signature fixed by the TV151 lane interface; this lane has no project-wide check
begin
  Result:= nil;
end;

end.
