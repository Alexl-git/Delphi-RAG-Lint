unit DRagLint.V311.LayoutRules;

{ drag-lint 2.11, rules from public UI guidelines, windows and their structure: dfm-dialog-position, dfm-dialog-topmost, dfm-dialog-no-close,
  dfm-window-too-big, dfm-group-nested, dfm-tabs-nested, dfm-tabs-single, dfm-controls-cramped.

  Sources: https://learn.microsoft.com/en-us/windows/win32/uxguide/win-dialog-box, .../vis-layout, .../ctrl-group-boxes, .../ctrl-tabs. What
  Position, FormStyle and BorderIcons do was read in Vcl.Forms. }

interface

uses
  DRagLint.V311.DialogRules,
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: a dialog opens where it stood in the designer.</summary>
  RULE_POSITION = 'dfm-dialog-position';
  /// <summary>Rule id: a dialog above all programs.</summary>
  RULE_TOPMOST = 'dfm-dialog-topmost';
  /// <summary>Rule id: a dialog without a close box.</summary>
  RULE_NO_CLOSE = 'dfm-dialog-no-close';
  /// <summary>Rule id: a fixed window larger than a small screen.</summary>
  RULE_TOO_BIG = 'dfm-window-too-big';
  /// <summary>Rule id: a group box in a group box.</summary>
  RULE_GROUP_NESTED = 'dfm-group-nested';
  /// <summary>Rule id: tabs in tabs.</summary>
  RULE_TABS_NESTED = 'dfm-tabs-nested';
  /// <summary>Rule id: one tab.</summary>
  RULE_TABS_SINGLE = 'dfm-tabs-single';
  /// <summary>Rule id: controls that nearly touch.</summary>
  RULE_CRAMPED = 'dfm-controls-cramped';

type
  /// <summary>The checks of windows, groups and tabs.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TLayoutRules = class
  strict private
    FCode: TFormCode; { not owned }
    FReport: TUiReport;
    procedure CheckDialog(const pForm: TVisualForm; const pWants: TUiWanted);
    procedure CheckSize(const pForm: TVisualForm);
    procedure CheckNesting(const pForm: TVisualForm; const pWants: TUiWanted);
    procedure CheckSingleTab(const pForm: TVisualForm; const pPages: TVisualObject);
    procedure CheckGaps(const pForm: TVisualForm);
    function IsPlacedInCode(const pForm: TVisualForm): Boolean;
  public
    /// <summary>Makes the checks.</summary>
    /// <param name="pCode">The code of the project; not owned.</param>
    /// <param name="pReport">Takes the findings.</param>
    constructor Create(const pCode: TFormCode; const pReport: TUiReport);
    /// <summary>Checks one form.</summary>
    /// <param name="pForm">The form or frame.</param>
    /// <param name="pWants">Which rules to run.</param>
    procedure CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.RegularExpressions,
  DRagLint.V311.FormButtons;

const
  STANDARD_PIXELS = 96;
  { the smallest screen of a notebook that is still sold, less the taskbar }
  SCREEN_WIDE = 1366;
  SCREEN_HIGH = 720;
  LEAST_GAP = 5;
  NAMED_CONTROLS = 3;
  INTERACTIVE = [vrEdit, vrButton, vrCheck];

constructor TLayoutRules.Create(const pCode: TFormCode; const pReport: TUiReport);
begin
  inherited Create;
  FCode:= pCode;
  FReport:= pReport;
end;

procedure TLayoutRules.CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  if (pForm.RootKind = rkForm) and not pForm.Root.Incomplete then
  begin
    CheckDialog(pForm, pWants);
    if pWants(RULE_TOO_BIG) then
      CheckSize(pForm);
  end;
  CheckNesting(pForm, pWants);
  if pWants(RULE_CRAMPED) then
    CheckGaps(pForm);
end;

{ Its own units set the place, or another unit sets it through a variable of the form. }
function TLayoutRules.IsPlacedInCode(const pForm: TVisualForm): Boolean;
const
  PLACES = '(?<![.\w])(?:Self\s*\.\s*)?(?:Position|Left|Top|BoundsRect|DesktopRect|Parent|Align|WindowState|MakeFullyVisible)\b\s*(?::=|;)|' +
    '\b(?:SetBounds|SetWindowPos|MoveWindow|SetWindowPlacement|CenterForm|CenterWindow|CreateParams|ParentWindow)\b';
begin
  Result:= FCode.Mentions(pForm, TRegEx.Create(PLACES, [roIgnoreCase])) or
    FCode.Sets(pForm, pForm.Root, ['position', 'left', 'top', 'setbounds', 'boundsrect', 'parent', 'align']);
end;

procedure TLayoutRules.CheckDialog(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  if not FCode.IsModal(pForm) or StartsText('fsMDI', pForm.Root.Text('FormStyle')) then
    Exit;
  var Root:= pForm.Root;
  if pWants(RULE_POSITION) and MatchText(Root.Text('Position'), ['', 'poDesigned', 'poDefaultPosOnly', 'poDefault']) and not SameText(Root.Text('WindowState'), 'wsMaximized') and
    SameText(Root.Path, pForm.Path) and not FCode.HasHeirs(pForm) and not IsPlacedInCode(pForm) then
    FReport(RULE_POSITION, pForm, Root.Line, Format('%s opens as a dialog at %s: Position is %s, and no code moves it. poOwnerFormCenter shows it where the user looks.',
      [Root.ObjName, if MatchText(Root.Text('Position'), ['', 'poDesigned']) then Format('the point %s, %s of the screen, wherever the program stands', [Root.Text('Left'), Root.Text('Top')]) else 'a place that Windows picks',
       if Root.Text('Position') = '' then 'poDesigned' else Root.Text('Position')]));
  if pWants(RULE_TOPMOST) and SameText(Root.Text('FormStyle'), 'fsStayOnTop') then
    FReport(RULE_TOPMOST, pForm, Root.Line, Format('%s is a dialog with FormStyle = fsStayOnTop: it covers the windows of all other programs too.', [Root.ObjName]));
  var Icons:= Root.Text('BorderIcons');
  if pWants(RULE_NO_CLOSE) and Root.Has('BorderIcons') and not ContainsText(Icons, 'biSystemMenu') and not SameText(Root.Text('BorderStyle'), 'bsNone') then
  begin
    var Leave:= '';
    for var Obj in pForm.Objects do
      if IsDialogButton(Obj) then
      begin
        var Caption: string;
        CaptionOf(pForm, Obj, Caption);
        if IsCancelButton(Obj) or (MeaningOf(Obj, Caption) in [bmCancel, bmClose, bmNo]) then
          Leave:= Obj.Key;
      end;
    FReport(RULE_NO_CLOSE, pForm, Root.Line, Format('%s is a dialog without a close box in its title bar (BorderIcons)%s.', [Root.ObjName,
      if Leave = '' then ' and without a button for Cancel or Close' else '; the button is ' + Leave]));
  end;
end;

procedure TLayoutRules.CheckSize(const pForm: TVisualForm);
begin
  var Root:= pForm.Root;
  if not MatchText(Root.Text('BorderStyle'), ['bsDialog', 'bsSingle', 'bsToolWindow']) or not Root.Bounds.Known or not pForm.PixelsPerInch.Known or
    SameText(Root.Text('WindowState'), 'wsMaximized') or SameText(Root.Text('AutoScroll'), 'True') or not SameText(Root.Path, pForm.Path) then
    Exit;
  var Wide:= Root.Bounds.Rect.Width * STANDARD_PIXELS div pForm.PixelsPerInch.Value;
  var High:= Root.Bounds.Rect.Height * STANDARD_PIXELS div pForm.PixelsPerInch.Value;
  if (Wide <= SCREEN_WIDE) and (High <= SCREEN_HIGH) then
    Exit;
  if FCode.Mentions(pForm, TRegEx.Create('(?<![.\w])(?:Self\s*\.\s*)?(?:Width|Height|ClientWidth|ClientHeight|BorderStyle|WindowState|BoundsRect)\s*:=|\bSetBounds\b|\bScreen\s*\.', [roIgnoreCase])) then
    Exit;
  FReport(RULE_TOO_BIG, pForm, Root.Line, Format('%s is %d x %d pixels at 96 dpi and the user cannot make it smaller: on a screen of 1366 x 768 a part of it is outside.', [Root.ObjName, Wide, High]));
end;

function IsGroupBox(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Role = vrGroup) and not ContainsText(pObj.ClsName, 'Radio') and not ContainsText(pObj.ClsName, 'Check') and (pObj.Shown = vsShown) and (pObj.Text('Caption').Trim <> '');
end;

{ Can the user see that there are tabs? }
function ShowsTabs(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Role = vrPages) and (pObj.Shown = vsShown) and ContainsText(pObj.ClsName, 'PageControl') and not SameText(pObj.Text('HideTabs'), 'True') and
    not SameText(pObj.Text('ShowTabs'), 'False') and not SameText(pObj.Text('Properties.HideTabs'), 'True');
  if not Result then
    Exit;
  var Count:= 0;
  for var Page in pObj.Children do
    if (Page.Facts.Role = vrPage) and (Page.Shown <> vsPageNotVisible) then
      Inc(Count);
  Result:= Count > 0;
end;

procedure TLayoutRules.CheckNesting(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  for var Obj in pForm.Objects do
  begin
    if not SameText(Obj.Path, pForm.Path) then
      Continue;
    if pWants(RULE_GROUP_NESTED) and IsGroupBox(Obj) then
    begin
      var Up:= Obj.Parent;
      while (Up <> nil) and (Up.Facts.Role = vrPanel) do
        Up:= Up.Parent;
      if (Up <> nil) and IsGroupBox(Up) then
        FReport(RULE_GROUP_NESTED, pForm, Obj.Line, Format('The group box %s ("%s") lies in the group box %s ("%s"): two frames for one group.', [Obj.Key, Obj.Text('Caption'), Up.Key, Up.Text('Caption')]));
    end;
    if not ShowsTabs(Obj) then
      Continue;
    if pWants(RULE_TABS_NESTED) then
    begin
      var Up:= Obj.Parent;
      while (Up <> nil) and not ShowsTabs(Up) do
        Up:= Up.Parent;
      if Up <> nil then
        FReport(RULE_TABS_NESTED, pForm, Obj.Line, Format('The tabs of %s lie on a page of %s: two rows of tabs, and Ctrl+Tab moves only one of them.', [Obj.Key, Up.Key]));
    end;
    if pWants(RULE_TABS_SINGLE) then
      CheckSingleTab(pForm, Obj);
  end;
end;

procedure TLayoutRules.CheckSingleTab(const pForm: TVisualForm; const pPages: TVisualObject);
begin
  if (pForm.Root.Incomplete) or FCode.HasHeirs(pForm) or (pPages.Children.Count <> 1) then
    Exit;
  var Page:= pPages.Children[0];
  if SameText(Page.Text('TabVisible'), 'False') then
    Exit;
  { any use in code can add or hide pages }
  if FCode.Mentions(pForm, TRegEx.Create('\b' + pPages.ObjName + '\b(?!\s*:\s*T)', [roIgnoreCase])) then
    Exit;
  FReport(RULE_TABS_SINGLE, pForm, pPages.Line, Format('%s has the single tab %s ("%s"), and no code adds another one: a tab without a choice.', [pPages.Key, Page.Key, Page.Text('Caption')]));
end;

{ One finding per form. }
procedure TLayoutRules.CheckGaps(const pForm: TVisualForm);

  function GapOf(const pFirst, pSecond: TVisualObject): Integer;
  begin
    var Wide:= Max(pFirst.Bounds.Rect.Left, pSecond.Bounds.Rect.Left) - Min(pFirst.Bounds.Rect.Right, pSecond.Bounds.Rect.Right);
    var High:= Max(pFirst.Bounds.Rect.Top, pSecond.Bounds.Rect.Top) - Min(pFirst.Bounds.Rect.Bottom, pSecond.Bounds.Rect.Bottom);
    Result:= if (Wide > 0) and (High > 0) then 0 else Max(Wide, High);
  end;

begin
  if not pForm.PixelsPerInch.Known then
    Exit;
  var Count:= 0;
  var Line:= 0;
  var Names: TArray<string>:= nil;
  for var I:= 0 to pForm.Objects.Count - 1 do
  begin
    var First:= pForm.Objects[I];
    if (First.Shown <> vsShown) or not (First.Facts.Role in INTERACTIVE) or not First.Bounds.Known or not SameText(First.Path, pForm.Path) or (First.Parent = nil) then
      Continue;
    for var Second in First.Parent.Children do
    begin
      if (Second.Index <= First.Index) or (Second.Shown <> vsShown) or not (Second.Facts.Role in INTERACTIVE) or not Second.Bounds.Known then
        Continue;
      var Gap:= GapOf(First, Second) * STANDARD_PIXELS div pForm.PixelsPerInch.Value;
      if (Gap <= 0) or (Gap >= LEAST_GAP) then
        Continue;
      Inc(Count);
      if Line = 0 then
        Line:= First.Line;
      if Length(Names) < NAMED_CONTROLS then
        Names:= Names + [Format('%s / %s %d', [First.Key, Second.Key, Gap])];
    end;
  end;
  if Count > 0 then
    FReport(RULE_CRAMPED, pForm, Line, Format('%d pairs of controls are less than 5 pixels apart and do not touch: %s.', [Count, string.Join(', ', Names)]));
end;

end.