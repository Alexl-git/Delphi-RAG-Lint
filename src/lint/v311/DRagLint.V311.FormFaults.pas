unit DRagLint.V311.FormFaults;

{ drag-lint 2.11, faults of forms that the form file shows: dfm-button-wrong-result, dfm-control-never-on, dfm-default-caption,
  dfm-command-text-twice, dfm-resize-leaves-empty, dfm-form-off-screen, dfm-form-not-scaled.

  They hold for every Delphi from 5 on. What the VCL does was read in its source: TCustomForm.SetWindowToMonitor moves a form only from one
  existing monitor to another, a place outside all of them stays; TBitBtn.SetKind gives a button its ModalResult. }

interface

uses
  System.Generics.Collections,
  DRagLint.V311.ControlUse,
  DRagLint.V311.DialogRules,
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: Cancel answers OK, or the reverse.</summary>
  RULE_WRONG_RESULT = 'dfm-button-wrong-result';
  /// <summary>Rule id: disabled or hidden in the form, and no code changes it.</summary>
  RULE_NEVER_ON = 'dfm-control-never-on';
  /// <summary>Rule id: the text the designer gave, for example Button1.</summary>
  RULE_DEFAULT_CAPTION = 'dfm-default-caption';
  /// <summary>Rule id: two commands with one text.</summary>
  RULE_TEXT_TWICE = 'dfm-command-text-twice';
  /// <summary>Rule id: a larger window shows only a larger empty area.</summary>
  RULE_RESIZE_EMPTY = 'dfm-resize-leaves-empty';
  /// <summary>Rule id: the form opens outside the screen.</summary>
  RULE_OFF_SCREEN = 'dfm-form-off-screen';
  /// <summary>Rule id: Scaled = False beside scaled forms.</summary>
  RULE_NOT_SCALED = 'dfm-form-not-scaled';

type
  /// <summary>The checks that need nothing but the form file and the names in code.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TFormFaults = class
  strict private
    type
      TScaledForm = record
        Path, Name: string;
        Line: Integer;
      end;
    var
      FCode: TFormCode; { not owned }
      FUse: TControlUse; { not owned }
      FReport: TFaultReport;
      FUnscaled: TList<TScaledForm>;
      FScaledCount: Integer;
      FTextPath: string; { the form file whose lines FTextLines holds }
      FTextLines: TArray<string>;
    procedure Report(const pRule: string; const pForm: TVisualForm; const pObj: TVisualObject; const pMessage: string);
    procedure CheckResult(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure CheckNeverOn(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure CheckDefaultText(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure CheckDefaultTitle(const pForm: TVisualForm);
    procedure CheckTwice(const pForm: TVisualForm; const pParent: TVisualObject);
    procedure CheckResize(const pForm: TVisualForm);
    procedure CheckPlace(const pForm: TVisualForm);
    procedure NoteScaled(const pForm: TVisualForm);
    function IsOfAncestor(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    function FormText(const pPath: string; const pLine: Integer): string;
    function CodeHas(const pForm: TVisualForm; const pPattern: string): Boolean;
  public
    /// <summary>Makes the checks.</summary>
    /// <param name="pCode">The code of the project; not owned.</param>
    /// <param name="pUse">Where controls are named; not owned.</param>
    /// <param name="pReport">Takes the findings.</param>
    constructor Create(const pCode: TFormCode; const pUse: TControlUse; const pReport: TFaultReport);
    /// <summary>Frees the notes.</summary>
    destructor Destroy; override;
    /// <summary>Checks one form.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pWants">Which rules to run.</param>
    procedure CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
    /// <summary>Reports what needs all forms: dfm-form-not-scaled.</summary>
    procedure Finish;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  System.Types,
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.IOUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Core.FormText,
  DRagLint.V311.FormButtons;

const
  BIG_CLASS = 'Grid|Memo|RichEdit|ListBox|ListView|TreeView|TreeList|PageControl|Notebook|Browser|Outline|SynEdit|Scheduler|DBCtrlGrid';
  { a large control takes at least this share of the window }
  LEAST_SHARE = 0.25;
  LEAST_SCALED = 3;
  { most forms of the program are scaled }
  MOST_SCALED = 4;
  { of the window something can still be seen and dragged }
  LEAST_SEEN = 40;
  { between two buttons of one group }
  WIDEST_GAP = 40;
  { the title bar }
  LEAST_TITLE = -12;
  { wider than one monitor that was usual when the form was saved }
  WIDEST = 1900;
  HIGHEST = 1060;
  MOVES_FORM = '(?<![.\w])(?:Self\s*\.\s*)?(?:Left|Top|Position|BoundsRect|Align|WindowState|Parent)\s*:=|(?<![.\w])(?:Self\s*\.\s*)?SetBounds\s*\(|' +
    '\b(?:SetWindowPos|MoveWindow|SetWindowPlacement|MakeFullyVisible)\b|(?:Load|Restore|Read)\w*(?:Pos|Placement|Bounds|Layout|Form|Window|Settings)\w*';
  RESIZES = '\b(?:Anchors|Align|BorderStyle|WindowState|ClientWidth|ClientHeight)\s*:=|\bSetBounds\s*\(|\.\s*(?:Width|Height|BoundsRect)\s*:=|\bWM_SIZ|\bWM_GETMINMAXINFO\b|\bCanResize\b|\bprocedure\s+\w*\.?Resize\b';

constructor TFormFaults.Create(const pCode: TFormCode; const pUse: TControlUse; const pReport: TFaultReport);
begin
  inherited Create;
  FCode:= pCode;
  FUse:= pUse;
  FReport:= pReport;
  FUnscaled:= TList<TScaledForm>.Create;
end;

destructor TFormFaults.Destroy;
begin
  FUnscaled.Free;
  inherited;
end;

procedure TFormFaults.Report(const pRule: string; const pForm: TVisualForm; const pObj: TVisualObject; const pMessage: string);
begin
  FReport(pRule, pForm.Path, LineInForm(pForm, pObj), 1, pMessage);
end;

{ One line of a form file, also of a binary one; '' for a line that is not there. }
function TFormFaults.FormText(const pPath: string; const pLine: Integer): string;
begin
  if not SameText(pPath, FTextPath) then
  begin
    FTextPath:= pPath;
    FTextLines:= if TFile.Exists(pPath) then TSourcePage.ByteText(ReadFormBytes(pPath)).Split([#10]) else nil;
  end;
  Result:= if InRange(pLine, 1, Length(FTextLines)) then FTextLines[pLine - 1] else '';
end;

function TFormFaults.CodeHas(const pForm: TVisualForm; const pPattern: string): Boolean;
begin
  Result:= False;
  var Pattern:= TRegEx.Create(pPattern, [roIgnoreCase]);
  for var Path in FCode.UnitsOf(pForm) do
    if Pattern.IsMatch(FCode.Index.TextOf(Path).CodeOf(1, MaxInt)) then
      Exit(True);
end;

procedure TFormFaults.CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  var Results:= pWants(RULE_WRONG_RESULT);
  var NeverOn:= pWants(RULE_NEVER_ON);
  var Defaults:= pWants(RULE_DEFAULT_CAPTION);
  var Twice:= pWants(RULE_TEXT_TWICE);
  for var Obj in pForm.Objects do
  begin
    if Twice then
      CheckTwice(pForm, Obj);
    if not SameText(Obj.Path, pForm.Path) then
      Continue;
    if Results then
      CheckResult(pForm, Obj);
    if NeverOn then
      CheckNeverOn(pForm, Obj);
    if Defaults then
      CheckDefaultText(pForm, Obj);
  end;
  if not IsForm(pForm) then
    Exit;
  if pWants(RULE_RESIZE_EMPTY) then
    CheckResize(pForm);
  if pWants(RULE_OFF_SCREEN) then
    CheckPlace(pForm);
  if pWants(RULE_NOT_SCALED) then
    NoteScaled(pForm);
end;

{ ---------- the answer of a button ---------- }

type
  TAnswer = (awOther, awYes, awNo);

function AnswerOfResult(const pValue: string): TAnswer;
begin
  if MatchText(pValue, ['1', 'mrOk', '6', 'mrYes', 'mrAll', 'mrYesToAll', 'bkOK', 'bkYes', 'bkAll']) then
    Exit(awYes);
  Result:= if MatchText(pValue, ['2', 'mrCancel', '3', 'mrAbort', '7', 'mrNo', 'mrNoToAll', 'bkCancel', 'bkNo', 'bkAbort']) then awNo else awOther;
end;

{ The only button that closes the form: whoever opened it has no use for the answer, and OK with mrCancel lets Esc close an About box. }
function ClosesAlone(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  Result:= True;
  for var Other in pForm.Objects do
    if (Other <> pObj) and ((AnswerOfResult(Other.Text('ModalResult')) <> awOther) or (AnswerOfResult(Other.Text('Kind')) <> awOther)) then
      Exit(False);
end;

procedure TFormFaults.CheckResult(const pForm: TVisualForm; const pObj: TVisualObject);
const
  BY_TEXT: array[TButtonMeaning] of TAnswer = (awOther, awOther, awYes, awYes, awNo, awNo, awOther, awOther, awOther);
begin
  var Prop:= if AnswerOfResult(pObj.Text('ModalResult')) <> awOther then 'ModalResult' else 'Kind';
  var Answer:= AnswerOfResult(pObj.Text(Prop));
  var Caption: string;
  if (Answer = awOther) or (pObj.Shown <> vsShown) or not CaptionOf(pForm, pObj, Caption) or (Caption = '') then
    Exit;
  var Meaning:= BY_TEXT[MeaningByText(pObj, Caption)];
  if (Meaning = awOther) or (Meaning = Answer) or ClosesAlone(pForm, pObj) then
    Exit;
  if FCode.Sets(pForm, pObj, ['modalresult', 'caption', 'kind']) or FCode.HandedOn(pForm, pObj) then
    Exit;
  { its handler decides itself }
  if pObj.Has('OnClick') and CodeHas(pForm, '\bModalResult\s*:=') then
    Exit;
  Report(RULE_WRONG_RESULT, pForm, pObj, Format('%s says "%s", but %s = %s closes the form with the answer %s.', [pObj.Key, PlainCaption(Caption), Prop,
    pObj.Text(Prop), if Answer = awYes then 'OK' else 'Cancel']));
end;

{ ---------- never switched on ---------- }

function IsBound(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Text('Action') <> '') or pObj.Has('DataSource') or pObj.Has('DataField') or pObj.Has('DataBinding.DataField') or pObj.Has('DataBinding.DataSource');
end;

{ The control or something inside it starts code. }
function HasEvent(const pObj: TVisualObject): Boolean;
begin
  var Event:= TRegEx.Create('(?:^|\.)On[A-Z]');
  for var Prop in pObj.Props do
    if Event.IsMatch(Prop.Name) then
      Exit(True);
  for var Child in pObj.Children do
    if HasEvent(Child) then
      Exit(True);
  Result:= False;
end;

{ The form file writes inherited for it. The kind of the merged object is the one of the ancestor. }
function TFormFaults.IsOfAncestor(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  var Line:= LineInForm(pForm, pObj);
  Result:= SameText(pObj.Kind, 'inherited') or FormText(pForm.Path, Line).TrimLeft.StartsWith('inherited ', True);
end;

{ A parent is hidden, or grey like the control: the parent is the finding. }
function ParentSaysIt(const pObj: TVisualObject; pIsHidden: Boolean): Boolean;
begin
  Result:= False;
  var Up:= pObj.Parent;
  while (Up.Parent <> nil) and not Result do
  begin
    Result:= SameText(Up.Text('Visible'), 'False') or (not pIsHidden and SameText(Up.Text('Enabled'), 'False'));
    Up:= Up.Parent;
  end;
end;

{ A disabled control nobody misses: a text to be read, a decoration, a heading of the menu. }
function IsMeantGrey(const pObj: TVisualObject; pIsMenuItem: Boolean): Boolean;
begin
  { a memo or an edit that is grey from the start and holds a text is there to be read }
  if (RoleOf(pObj) = vrEdit) and (pObj.Has('Lines.Strings') or (pObj.Text('Text') <> '')) then
    Exit(True);
  if (RoleOf(pObj) in [vrLabel, vrGraphic, vrPanel, vrGroup]) or IsBound(pObj) then
    Exit(True);
  { the menu shows a disabled item without a handler as a heading }
  Result:= (pIsMenuItem or (RoleOf(pObj) = vrButton)) and not pObj.Has('OnClick');
end;

{ A hidden control nobody misses, or one that works all the same. }
function IsMeantHidden(const pObj: TVisualObject; pIsMenuItem: Boolean): Boolean;
begin
  if pObj.Text('Action') <> '' then
    Exit(True);
  { the shortcut of a hidden menu item works; a disabled one has none }
  if pIsMenuItem then
    Exit(pObj.Has('ShortCut') and not SameText(pObj.Text('Enabled'), 'False'));
  { a hidden label or panel without anything to use is a leftover that harms nobody }
  Result:= (RoleOf(pObj) not in [vrButton, vrCheck, vrEdit]) and not HasEvent(pObj);
end;

procedure TFormFaults.CheckNeverOn(const pForm: TVisualForm; const pObj: TVisualObject);
const
  ROLES = [vrButton, vrCheck, vrEdit, vrGroup, vrPanel, vrWindowed, vrPages, vrLabel, vrGraphic];
begin
  { an heir that hides a control of its ancestor leaves it out on purpose }
  if (pObj.Parent = nil) or IsOfAncestor(pForm, pObj) then
    Exit;
  var IsMenuItem: Boolean:= SameText(pObj.ClsName, 'TMenuItem');
  var IsHidden: Boolean:= SameText(pObj.Text('Visible'), 'False');
  var IsOff: Boolean:= SameText(pObj.Text('Enabled'), 'False');
  var IsUsed: Boolean:= IsMenuItem or (RoleOf(pObj) in ROLES);
  if not IsUsed or not (IsHidden or IsOff) then
    Exit;
  if (if IsHidden then IsMeantHidden(pObj, IsMenuItem) else IsMeantGrey(pObj, IsMenuItem)) or ParentSaysIt(pObj, IsHidden) then
    Exit;
  if (pObj.ObjName = '') or FCode.HasHeirs(pForm) or not FUse.KnowsAncestors(pForm) or FUse.IsNamed(pForm, pObj) or FUse.WalksControls(pForm) then
    Exit;
  Report(RULE_NEVER_ON, pForm, pObj, if IsHidden
    then Format('%s (%s) has Visible = False in the form, and no code names it: no user ever sees it.', [pObj.Key, pObj.ClsName])
    else Format('%s (%s) has Enabled = False in the form, and no code names it: no user can ever use it.', [pObj.Key, pObj.ClsName]));
end;

{ ---------- text of the designer ---------- }

{ The window title: a window without a title bar shows none. }
procedure TFormFaults.CheckDefaultTitle(const pForm: TVisualForm);
begin
  var Root:= pForm.Root;
  if not IsForm(pForm) or not SameText(Root.Text('Caption'), Root.ObjName) or SameText(Root.Text('BorderStyle'), 'bsNone') then
    Exit;
  if not TRegEx.IsMatch(Root.ObjName, '^Form\d+$', [roIgnoreCase]) or FCode.HasHeirs(pForm) then
    Exit;
  if CodeHas(pForm, '(?<![.\w])(?:Self\s*\.\s*)?Caption\s*:=') or CodeHas(pForm, '\b' + Root.ObjName + '\s*\.\s*Caption\s*:=') then
    Exit;
  Report(RULE_DEFAULT_CAPTION, pForm, Root, Format('%s still has the title "%s" from the designer.', [Root.ObjName, Root.Text('Caption')]));
end;

{ TCxButton1 for TcxButton: the name the designer gives, also with a number behind the class of a third party. }
function IsDesignerName(const pName, pClass: string): Boolean;
begin
  var Stem:= if StartsText('T', pClass) then pClass.Substring(1) else pClass;
  Result:= StartsText(Stem, pName) and TRegEx.IsMatch(pName.Substring(Length(Stem)), '^\d+$');
end;

function IsCovered(const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  for var Child in pObj.Children do
    if (Child.Shown = vsShown) and (RoleOf(Child) <> vrNonVisual) then
      Exit(True);
end;

procedure TFormFaults.CheckDefaultText(const pForm: TVisualForm; const pObj: TVisualObject);  // dl:ok too-many-exit-points@efc5 -- REVIEWED 2026-12-27 UIRULES311C: one guard clause per reason to stay silent, each says which
const
  WITH_CAPTION = [vrLabel, vrStaticText, vrButton, vrCheck, vrGroup, vrPanel, vrPage];
begin
  if pObj.Parent = nil then
  begin
    CheckDefaultTitle(pForm);
    Exit;
  end;
  if (pObj.Shown <> vsShown) or not IsDesignerName(pObj.ObjName, pObj.ClsName) then
    Exit;
  var Prop:= '';
  if RoleOf(pObj) in WITH_CAPTION then
    Prop:= 'Caption'
  else if RoleOf(pObj) = vrEdit then
    Prop:= if pObj.Has('Lines.Strings') then 'Lines.Strings' else 'Text'
  else
    Exit;
  if Prop = 'Lines.Strings' then
  begin
    var Found: TVisualProp;
    if not pObj.Find(Prop, Found) or
      not TRegEx.IsMatch(FormText(Found.Path, Found.Line) + FormText(Found.Path, Found.Line + 1), '\(\s*''' + pObj.ObjName + '''\s*\)', [roIgnoreCase]) then
      Exit;
  end
  else if not SameText(pObj.Text(Prop), pObj.ObjName) then
    Exit;
  if (RoleOf(pObj) = vrPanel) and (IsCovered(pObj) or SameText(pObj.Text('ShowCaption'), 'False')) then
    Exit;
  if (RoleOf(pObj) = vrPage) and (SameText(pObj.Text('TabVisible'), 'False') or (pObj.Parent.Children.Count = 1)) then
    Exit;
  if FCode.HasHeirs(pForm) or FCode.Sets(pForm, pObj, ['caption', 'text', 'action']) or FCode.HandedOn(pForm, pObj) or
    CodeHas(pForm, '\b' + pObj.ObjName + '\s*\.\s*(?:Caption|Text|Lines|Clear|SetTextBuf|Tab|Visible|Hide)\b') or FUse.WalksControls(pForm) then
    Exit;
  Report(RULE_DEFAULT_CAPTION, pForm, pObj, Format('%s still shows the text "%s" from the designer.', [pObj.Key, pObj.ObjName]));
end;

{ ---------- two commands with one text ---------- }

function CommandOf(const pObj: TVisualObject): string;
begin
  Result:= if pObj.Has('Action') then 'Action ' + pObj.Text('Action') else pObj.Text('OnClick');
end;

procedure TFormFaults.CheckTwice(const pForm: TVisualForm; const pParent: TVisualObject);

  { code shows, hides or names the action: only one of the two may be there at a time }
  function ActionChanges(const pObj: TVisualObject): Boolean;
  begin
    var Action:= pObj.Text('Action');
    Result:= (Action <> '') and CodeHas(pForm, '\b' + TRegEx.Escape(Action) + '\s*\.\s*(?:Visible|Enabled|Caption)\s*:=');
  end;

  { side by side; a wider gap means that each belongs to a list or field of its own }
  function AreClose(const pFirst, pSecond: TVisualObject): Boolean;
  begin
    Result:= not pFirst.Bounds.Known or not pSecond.Bounds.Known or (Max(pFirst.Bounds.Rect.Left, pSecond.Bounds.Rect.Left) -
      Min(pFirst.Bounds.Rect.Right, pSecond.Bounds.Rect.Right) <= WIDEST_GAP);
  end;

  function IsCommand(const pObj: TVisualObject): Boolean;
  begin
    if (CommandOf(pObj) = '') or SameText(pObj.Text('Visible'), 'False') or SameText(pObj.Text('Enabled'), 'False') then
      Exit(False);
    Result:= SameText(pObj.ClsName, 'TMenuItem') or ((RoleOf(pObj) = vrButton) and (pObj.Shown = vsShown));
  end;

  { code decides which of the two is there }
  function IsSetInCode(const pObj: TVisualObject): Boolean;
  begin
    Result:= FCode.Sets(pForm, pObj, ['caption', 'visible', 'enabled', 'show', 'hide', 'action']) or FCode.HandedOn(pForm, pObj) or ActionChanges(pObj);
  end;

begin
  var TwoLetters:= TRegEx.Create('[^\W\d_]{2}');
  for var I:= 1 to pParent.Children.Count - 1 do
  begin
    var Second:= pParent.Children[I];
    var Text, Other: string;
    if not SameText(Second.Path, pForm.Path) or not IsCommand(Second) or not CaptionOf(pForm, Second, Text) then
      Continue;
    Text:= PlainCaption(Text);
    if not TwoLetters.IsMatch(Text) then
      Continue;
    var Twin: TVisualObject:= nil;
    for var K:= 0 to I - 1 do
    begin
      var First:= pParent.Children[K];
      if not IsCommand(First) or not SameText(First.ClsName, Second.ClsName) or not CaptionOf(pForm, First, Other) or not SameText(PlainCaption(Other), Text) then
        Continue;
      { the same command twice: said about the first of the two }
      if SameText(CommandOf(First), CommandOf(Second)) then
      begin
        Twin:= nil;
        Break;
      end;
      { buttons in different places belong to different fields: Browse beside each of them }
      if (RoleOf(First) = vrButton) and (not InOneRow(First, Second) or not AreClose(First, Second) or not SameText(First.Text('Hint'), Second.Text('Hint'))) then
        Continue;
      if IsSetInCode(First) or IsSetInCode(Second) then
        Continue;
      Twin:= First;
    end;
    if Twin <> nil then
      Report(RULE_TEXT_TWICE, pForm, Second, Format('%s and %s both say "%s" but do different things (%s, %s): the user cannot tell them apart.',
        [Second.Key, Twin.Key, Text, CommandOf(Second), CommandOf(Twin)]));
  end;
end;

{ ---------- a larger window ---------- }

procedure TFormFaults.CheckResize(const pForm: TVisualForm);
begin
  var Root:= pForm.Root;
  var IsSizedInCode: Boolean:= Root.Has('OnResize') or Root.Has('OnCanResize') or SameText(Root.Text('AutoSize'), 'True');
  if (Root.GrowsWide <> vaYes) or IsSizedInCode or not Root.Client.Known or FCode.HasHeirs(pForm) then
    Exit;
  { it can be pulled larger, but not on purpose: an old dialog that keeps the default border }
  var Area:= Root.Client.Rect.Width * Root.Client.Rect.Height;
  var Large: TVisualObject:= nil;
  var LargeArea:= 0;
  var BigClass:= TRegEx.Create(BIG_CLASS, [roIgnoreCase]);
  for var Obj in pForm.Objects do
  begin
    if (Obj.Parent = nil) or (Obj.Shown <> vsShown) then
      Continue;
    if (RoleOf(Obj) in [vrPanel, vrGroup, vrPages, vrPage, vrScroll, vrEdit, vrWindowed, vrUnknown, vrLayout]) and (KeepsSize(Obj) <> vaYes) then
      Exit;
    if not Obj.Bounds.Known or not BigClass.IsMatch(Obj.ClsName) then
      Continue;
    var Mine:= Obj.Bounds.Rect.Width * Obj.Bounds.Rect.Height;
    if Mine > LargeArea then
    begin
      LargeArea:= Mine;
      Large:= Obj;
    end;
  end;
  if (Large = nil) or (LargeArea < Area * LEAST_SHARE) or not SameText(Large.Path, pForm.Path) or CodeHas(pForm, RESIZES) then
    Exit;
  Report(RULE_RESIZE_EMPTY, pForm, Large, Format('%s (%s) keeps its size when the window is made larger: the user gets a larger empty area. Give it Align or right and bottom anchors, or set BorderStyle = bsDialog.',
    [Large.Key, Large.ClsName]));
end;

{ ---------- outside the screen ---------- }

procedure TFormFaults.CheckPlace(const pForm: TVisualForm);
begin
  var Root:= pForm.Root;
  if not MatchText(Root.Text('Position'), ['', 'poDesigned', 'poDefaultSizeOnly']) or MatchText(Root.Text('WindowState'), ['wsMaximized', 'wsMinimized']) or
    SameText(Root.Text('FormStyle'), 'fsMDIChild') then
    Exit;
  if not (Root.Has('Left') and Root.Has('Top')) or not Root.Number('Left').Known or not Root.Number('Top').Known then
    Exit;
  var Left:= Root.Number('Left').Value;
  var Top:= Root.Number('Top').Value;
  var Width:= if Root.Width.Known then Root.Width.Value else WIDEST;
  if (Left + Width >= LEAST_SEEN) and (Left < WIDEST) and (Top >= LEAST_TITLE) and (Top < HIGHEST) then
    Exit;
  if FCode.HasHeirs(pForm) or not FUse.KnowsAncestors(pForm) or CodeHas(pForm, MOVES_FORM) then
    Exit;
  var Restores:= TRegEx.Create('Placement|Storage|Position|PropSave|Persist|RegIni|Layout', [roIgnoreCase]);
  for var Obj in pForm.Objects do
    if Restores.IsMatch(Obj.ClsName) then
      Exit;
  Report(RULE_OFF_SCREEN, pForm, Root, Format('%s opens at Left = %d, Top = %d, where it was saved in the designer: %s. Set Position = poScreenCenter or poOwnerFormCenter.',
    [Root.ObjName, Left, Top, if Top < LEAST_TITLE then 'its title bar is above the screen' else 'on a computer with one monitor nobody sees it']));
end;

{ ---------- large fonts ---------- }

procedure TFormFaults.NoteScaled(const pForm: TVisualForm);
begin
  if not SameText(pForm.Root.Text('Scaled'), 'False') then
  begin
    Inc(FScaledCount);
    Exit;
  end;
  { the heirs repeat what their ancestor says }
  var Prop: TVisualProp;
  if not pForm.Root.Find('Scaled', Prop) or not SameText(Prop.Path, pForm.Path) or CodeHas(pForm, '\bScaled\s*:=|\b(?:ScaleBy|ScaleForPPI|ChangeScale)\b') then
    Exit;
  var Form: TScaledForm;
  Form.Path:= pForm.Path;
  Form.Name:= pForm.Root.ObjName;
  Form.Line:= Prop.Line;
  FUnscaled.Add(Form);
end;

procedure TFormFaults.Finish;
begin
  if (FScaledCount < LEAST_SCALED) or (FScaledCount < FUnscaled.Count * MOST_SCALED) then
    Exit;
  for var Form in FUnscaled do
    FReport(RULE_NOT_SCALED, Form.Path, Form.Line, 1, Format('%s has Scaled = False, the other %d forms of the program do not: with large fonts in Windows it stays small beside them.',
      [Form.Name, FScaledCount]));
end;

end.