unit DRagLint.V311.LabelRules;

{ drag-lint 2.11, rules from public UI guidelines, what tells the user what a control is for: dfm-icon-button-no-hint, dfm-input-no-label,
  dfm-access-key-missing.

  Sources: https://learn.microsoft.com/en-us/windows/win32/uxguide/ctrl-tooltips-and-infotips, .../text-ui, .../inter-keyboard, and
  https://www.w3.org/TR/WCAG22/ (1.3.1, 3.3.2, 4.1.2). The older rule label-accelerator-without-focuscontrol speaks about a label that is
  there; dfm-input-no-label about an input that has none. }

interface

uses
  DRagLint.V311.DialogRules,
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: a button with a picture and no word.</summary>
  RULE_ICON_NO_HINT = 'dfm-icon-button-no-hint';
  /// <summary>Rule id: an input nobody names.</summary>
  RULE_INPUT_NO_LABEL = 'dfm-input-no-label';
  /// <summary>Rule id: the few controls of a form without an Alt key.</summary>
  RULE_ACCESS_KEY_MISSING = 'dfm-access-key-missing';

type
  /// <summary>The checks of labels, hints and Alt keys.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TLabelRules = class
  strict private
    FCode: TFormCode; { not owned }
    FReport: TUiReport;
    procedure CheckIcons(const pForm: TVisualForm);
    procedure CheckInputs(const pForm: TVisualForm);
    procedure CheckKeys(const pForm: TVisualForm);
    function IsNamed(const pForm: TVisualForm; const pObj: TVisualObject; pDepth: Integer): Boolean;
    function ActionIsSet(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    function SaysSomething(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    function PlaceOf(const pForm: TVisualForm; const pObj: TVisualObject): TVisualRect;
  public
    /// <summary>Makes the checks.</summary>
    /// <param name="pCode">The code of the project; not owned.</param>
    /// <param name="pReport">Takes the findings.</param>
    constructor Create(const pCode: TFormCode; const pReport: TUiReport);
    /// <summary>Checks one form.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pWants">Which rules to run.</param>
    procedure CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.V154.DFM.Support,
  DRagLint.V311.FormButtons,
  DRagLint.Visual.TextPlace;

const
  { how far a text can be from the control it names }
  FAR_LEFT = 200;
  FAR_ABOVE = 24;
  FAR_RIGHT = 30;
  NEAR_PIXELS = 40;
  SAME_COLUMN = 12;
  TOUCH = 6;
  MOST_STEPS = 12;
  { a form where at least this many controls have an Alt key, and this share of all of them }
  LEAST_WITH_KEY = 4;
  LEAST_SHARE = 0.75;
  NAMED_CONTROLS = 5;
  { a control that can take its size from its text }
  TEXT_ROLES: array[0..2] of TVisualRole = (vrLabel, vrStaticText, vrCheck);
  PLACE: array[0..6] of string = ('left', 'top', 'setbounds', 'boundsrect', 'align', 'parent', 'texthint');

function HasRole(const pObj: TVisualObject; const pRoles: array of TVisualRole): Boolean;
begin
  Result:= False;
  for var Role in pRoles do
    if pObj.Facts.Role = Role then
      Exit(True);
end;

constructor TLabelRules.Create(const pCode: TFormCode; const pReport: TUiReport);
begin
  inherited Create;
  FCode:= pCode;
  FReport:= pReport;
end;

procedure TLabelRules.CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  if pWants(RULE_ICON_NO_HINT) then
    CheckIcons(pForm);
  if pWants(RULE_INPUT_NO_LABEL) then
    CheckInputs(pForm);
  if pWants(RULE_ACCESS_KEY_MISSING) then
    CheckKeys(pForm);
end;

{ ---------- pictures ---------- }

function IsToolButton(const pObj: TVisualObject): Boolean;
begin
  Result:= SameText(pObj.ClsName, 'TToolButton');
end;

{ A picture the form file stores. Bits are not kept in the model, their property is. }
function HasPicture(const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  for var Prop in pObj.Props do
    if MatchText(Prop.Name, ['Glyph.Data', 'ImageName', 'Glyph.SourceDPI', 'OptionsImage.Glyph.Data', 'OptionsImage.Glyph.SourceDPI', 'PngImage.Data', 'Picture.Data', 'Bitmap.Data']) or
      (MatchText(Prop.Name, ['ImageIndex', 'OptionsImage.ImageIndex']) and (StrToIntDef(Prop.Text, -1) >= 0)) then
      Exit(True);
end;

{ A tool bar shows no text unless ShowCaptions is True; the text is then for screen readers only. }
function ShowsText(const pObj: TVisualObject): Boolean;
begin
  Result:= not IsToolButton(pObj) or ((pObj.Parent <> nil) and SameText(pObj.Parent.Text('ShowCaptions'), 'True'));
end;

{ Can code give the action of the button a text or a hint? }
function TLabelRules.ActionIsSet(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  var Action:= if pObj.Has('Action') then pForm.Find(pObj.Text('Action')) else nil;
  Result:= (Action <> nil) and FCode.Sets(pForm, Action, ['hint', 'caption']);
end;

procedure TLabelRules.CheckIcons(const pForm: TVisualForm);
begin
  for var Obj in pForm.Objects do
  begin
    if (Obj.Shown <> vsShown) or not ((Obj.Facts.Role = vrButton) or IsToolButton(Obj)) or not SameText(Obj.Path, pForm.Path) or Obj.Incomplete or not HasPicture(Obj) then  // dl:ok boolean-expression-complexity@5cc1 -- REVIEWED 2026-12-27 UIRULES311: flat list of guards, each a reason of its own to pass the control by
      Continue;
    if IsToolButton(Obj) and MatchText(Obj.Text('Style'), ['tbsSeparator', 'tbsDivider']) then
      Continue;
    var Caption, Hint: string;
    if not CaptionOf(pForm, Obj, Caption) or not HintOf(pForm, Obj, Hint) or (Hint.Trim <> '') then
      Continue;
    if (ShowsText(Obj) and (Caption.Trim <> '')) or not MatchText(Obj.Text('Kind'), ['', 'bkCustom', 'cxbkStandard']) then
      Continue;
    if FCode.Sets(pForm, Obj, ['hint', 'caption', 'action']) or FCode.HandedOn(pForm, Obj) or ActionIsSet(pForm, Obj) then
      Continue;
    FReport(RULE_ICON_NO_HINT, pForm, Obj.Line, Format('%s (%s) shows a picture and nothing else: without a Hint the user has to press it to learn what it does.', [Obj.Key, Obj.ClsName]));
  end;
end;

{ ---------- labels ---------- }

function IsInput(const pObj: TVisualObject): Boolean;
begin
  Result:= pObj.Facts.Role = vrEdit;
end;

{ A text the user reads, or one that code can still give. A picture counts: a magnifier names a search field. }
function TLabelRules.SaysSomething(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  if HasRole(pObj, [vrDecoration, vrGraphic, vrDataText, vrUnknown, vrBar]) then
    Exit(not SameText(pObj.ClsName, 'TBevel'));
  Result:= HasRole(pObj, [vrLabel, vrStaticText, vrCheck, vrButton, vrPanel]) and
    ((pObj.Text('Caption').Trim <> '') or (pObj.Text('Action') <> '') or FCode.Sets(pForm, pObj, ['caption', 'action']) or (pObj.Facts.Role = vrButton));
end;

{ The stored place, else the one a text gives the control: a DevExpress label with AutoSize stores neither Width nor Height. }
function TLabelRules.PlaceOf(const pForm: TVisualForm; const pObj: TVisualObject): TVisualRect;
begin
  Result:= pObj.Bounds;
  if Result.Known or not HasRole(pObj, TEXT_ROLES) or not pForm.PixelsPerInch.Known then
    Exit;
  var Place:= PlaceText(FCode.Run.Meter, pObj, pForm.PixelsPerInch.Value, DefaultFormFont(0), True);
  if Place.Known then
    Result:= TVisualRect.Make(Place.Bounds);
end;

{ Left of the control, above it, or a unit behind it. A field behind or below another field shares its name: from - to, a column under one head.
  A text that is there but whose place is not known can be the one of the field: then nothing is said. }
function TLabelRules.IsNamed(const pForm: TVisualForm; const pObj: TVisualObject; pDepth: Integer): Boolean;
begin
  Result:= True;
  if (pDepth > MOST_STEPS) or not pObj.Bounds.Known then
    Exit;
  var Mine:= pObj.Bounds.Rect;
  for var Other in pObj.Parent.Children do
  begin
    if (Other = pObj) or (Other.Shown = vsNoControl) then
      Continue;
    var Place:= PlaceOf(pForm, Other);
    var Says:= SaysSomething(pForm, Other);
    if not Place.Known then
      if Says and HasRole(Other, TEXT_ROLES) then
        Exit
      else
        Continue;
    var His:= Place.Rect;
    var Row:= InOneRow(Mine, His) or ((His.Top < Mine.Bottom) and (His.Bottom > Mine.Top) and (Other.Facts.Role in [vrLabel, vrStaticText]));
    var Column: Boolean:= (His.Left < Mine.Right) and (His.Right > Mine.Left);
    var LeftGap:= Mine.Left - His.Right;
    var AboveGap:= Mine.Top - His.Bottom;
    if Says and ((Row and (LeftGap >= -TOUCH) and (LeftGap <= FAR_LEFT)) or (Column and (AboveGap >= -TOUCH) and (AboveGap <= FAR_ABOVE)) or  // dl:ok boolean-expression-complexity@00f1 -- REVIEWED 2026-12-27 UIRULES311: three places beside an input, one per line of the form
      (Row and (His.Left - Mine.Right >= -TOUCH) and (His.Left - Mine.Right <= FAR_RIGHT))) then
      Exit;
    if IsInput(Other) and (Other.Shown = vsShown) and ((Row and (LeftGap >= -TOUCH) and (LeftGap <= NEAR_PIXELS)) or  // dl:ok boolean-expression-complexity@a3cd -- REVIEWED 2026-12-27 UIRULES311: two places beside an input
      ((Abs(His.Left - Mine.Left) <= SAME_COLUMN) and (AboveGap >= -TOUCH) and (AboveGap <= FAR_ABOVE))) and IsNamed(pForm, Other, pDepth + 1) then
      Exit;
  end;
  Result:= False;
end;

{ The only input of a group, a page or a panel with a text is named by it, the only one of a form by its title. }
function NamedByParent(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  if (pObj.Parent = pForm.Root) and (pForm.Root.Text('Caption') <> '') then
  begin
    var All:= 0;
    for var Other in pForm.Objects do
      if IsInput(Other) and (Other.Shown = vsShown) then
        Inc(All);
    Exit(All = 1);
  end;
  if (pObj.Parent = nil) or not HasRole(pObj.Parent, [vrGroup, vrPage, vrPanel]) or (pObj.Parent.Text('Caption').Trim = '') then
    Exit;
  var Inputs:= 0;
  for var Other in pObj.Parent.Children do
    if IsInput(Other) then
      Inc(Inputs);
  Result:= Inputs = 1;
end;

procedure TLabelRules.CheckInputs(const pForm: TVisualForm);
const
  NAMES_ITSELF: array[0..5] of string = ('TextHint', 'Hint', 'EditLabel.Caption', 'Properties.Nullstring', 'FieldLabel.Caption', 'LabelCaption');
begin
  var SaysItself:= TRegEx.Create('memo|rich|synedit|editor|labeled|searchbox|drivecombo|filtercombo|fontcombo|fontname|colorbox|colorcombo', [roIgnoreCase]);
  var Targets: TArray<string>:= nil;
  for var Obj in pForm.Objects do
    if Obj.Has('FocusControl') then
      Targets:= Targets + [Obj.Text('FocusControl')];
  for var Obj in pForm.Objects do
  begin
    if not IsInput(Obj) or (Obj.Shown <> vsShown) or (Obj.Parent = nil) or not SameText(Obj.Path, pForm.Path) or Obj.Incomplete or not Obj.Bounds.Known then  // dl:ok boolean-expression-complexity@55d1 -- REVIEWED 2026-12-27 UIRULES311: flat list of guards, each a reason of its own to pass the control by
      Continue;
    { aligned: what it is for depends on the area it fills; left of the edge: put away }
    if ((Obj.Align <> 'alNone') and (Obj.Align <> '')) or (Obj.Bounds.Rect.Right <= 0) or (Obj.Bounds.Rect.Bottom <= 0) then
      Continue;
    if SameText(Obj.Text('Enabled'), 'False') or SameText(Obj.Text('ReadOnly'), 'True') or SameText(Obj.Text('Properties.ReadOnly'), 'True') or  // dl:ok boolean-expression-complexity@0ac4 -- REVIEWED 2026-12-27 UIRULES311: flat list of guards, each a reason of its own to pass the control by
      SaysItself.IsMatch(Obj.ClsName) or MatchText(Obj.ObjName, Targets) or NamedByParent(pForm, Obj) then
      Continue;
    var Named:= False;
    for var Name in NAMES_ITSELF do
      Named:= Named or (Obj.Text(Name).Trim <> '');
    if Named or HasRole(Obj.Parent, [vrLayout, vrRepeater, vrUnknown, vrWindowed, vrBar]) or IsNamed(pForm, Obj, 0) or FCode.Sets(pForm, Obj, PLACE) then
      Continue;
    FReport(RULE_INPUT_NO_LABEL, pForm, Obj.Line, Format('%s (%s) has no label beside or above it and no TextHint: nothing on the form says what to enter.', [Obj.Key, Obj.ClsName]));
  end;
end;

{ ---------- Alt keys ---------- }

function CountLetters(const pText: string): Integer;
begin
  Result:= 0;
  for var Ch in pText do
    if Ch.IsLetter then
      Inc(Result);
end;

{ The first letter of the text that no control of the form uses; '' when all are taken. }
function FreeLetter(const pText, pUsed: string): string;
begin
  Result:= '';
  for var Ch in pText do
    if Ch.IsLetter and not pUsed.Contains(Ch.ToUpper) then
      Exit(Ch.ToUpper);
end;

procedure TLabelRules.CheckKeys(const pForm: TVisualForm);
begin
  if (pForm.RootKind <> rkForm) or FCode.OnlyInherits(pForm, [vrButton, vrCheck]) then
    Exit;
  var Used:= '';
  var With_:= 0;
  var Missing: TArray<TVisualObject>:= nil;
  for var Obj in pForm.Objects do
  begin
    var Caption: string;
    if (Obj.Shown <> vsShown) or SameText(Obj.Text('ShowAccelChar'), 'False') or not CaptionOf(pForm, Obj, Caption) then
      Continue;
    var Key:= AcceleratorOf(Caption);
    if Key <> #0 then
      Used:= Used + UpCase(Key);  // dl:ok concat-in-loop@21d2 -- REVIEWED 2026-12-27 UIRULES311: a short text of one message or one form, a handful of passes
    var Asks: Boolean:= IsDialogButton(Obj) or (Obj.Facts.Role = vrCheck) or ((Obj.Facts.Role in [vrLabel, vrStaticText]) and Obj.Has('FocusControl'));
    if not Asks or (CountLetters(Caption) < 2) then
      Continue;
    if Key <> #0 then
      Inc(With_)
    else if ((Obj.Facts.Role = vrCheck) or (MeaningOf(Obj, Caption) not in [bmOk, bmCancel, bmClose, bmHelp { F1 }])) and not FCode.Sets(pForm, Obj, ['caption']) then
      Missing:= Missing + [Obj];
  end;
  if (Missing = nil) or (With_ < LEAST_WITH_KEY) or (With_ < LEAST_SHARE * (With_ + Length(Missing))) then
    Exit;
  var Names: TArray<string>:= nil;
  for var Obj in Missing do
  begin
    var Caption: string;
    CaptionOf(pForm, Obj, Caption);
    var Letter:= FreeLetter(Caption, Used);
    if Letter = '' then
      Continue;
    Used:= Used + Letter;  // dl:ok concat-in-loop@d2c8 -- REVIEWED 2026-12-27 UIRULES311: a short text of one message or one form, a handful of passes
    if Length(Names) < NAMED_CONTROLS then
      Names:= Names + [Format('%s ("%s", %s is free)', [Obj.Key, Caption, Letter])];
  end;
  if Names <> nil then
    FReport(RULE_ACCESS_KEY_MISSING, pForm, LineInForm(pForm, Missing[0]), Format('%d controls of %s can be reached with Alt and a letter, %d cannot%s: %s.',
      [With_, pForm.Root.ObjName, Length(Missing), if Length(Names) < Length(Missing) then ', for example' else '', string.Join(', ', Names)]));
end;

end.
