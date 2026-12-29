unit DRagLint.V311.ControlRules;

{ drag-lint 2.11, rules from public UI guidelines, single controls and menu items: dfm-shortcut-ctrl-alt, dfm-submenu-ellipsis,
  dfm-radio-none-selected, dfm-target-too-small, dfm-font-too-small, dfm-tabstop-off.

  Sources: https://learn.microsoft.com/en-us/windows/win32/uxguide/inter-keyboard, .../cmd-menus, .../ctrl-radio-buttons, .../vis-layout,
  .../vis-fonts. }

interface

uses
  DRagLint.V311.DialogRules,
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: a shortcut that is AltGr.</summary>
  RULE_CTRL_ALT = 'dfm-shortcut-ctrl-alt';
  /// <summary>Rule id: dots on a submenu.</summary>
  RULE_SUBMENU_DOTS = 'dfm-submenu-ellipsis';
  /// <summary>Rule id: radio buttons without a choice.</summary>
  RULE_NO_CHOICE = 'dfm-radio-none-selected';
  /// <summary>Rule id: a button that is hard to hit.</summary>
  RULE_TARGET_SMALL = 'dfm-target-too-small';
  /// <summary>Rule id: a text that is hard to read.</summary>
  RULE_FONT_SMALL = 'dfm-font-too-small';
  { measures the letters of the same texts (DRagLint.V312.FontSizeRules); when both run, one finding is enough }
  RULE_FONT_MEASURED = 'font-too-small-to-read';
  /// <summary>Rule id: controls the keyboard does not reach.</summary>
  RULE_TABSTOP_OFF = 'dfm-tabstop-off';

type
  /// <summary>The checks of single controls.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TControlRules = class
  strict private
    FCode: TFormCode; { not owned }
    FReport: TUiReport;
    procedure CheckShortCut(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure CheckSubmenu(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure CheckRadioGroup(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure CheckRadioButtons(const pForm: TVisualForm; const pParent: TVisualObject);
    procedure CheckSize(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure CheckFonts(const pForm: TVisualForm);
    procedure CheckTabStops(const pForm: TVisualForm);
  public
    /// <summary>Makes the checks.</summary>
    /// <param name="pCode">The code of the project; not owned.</param>
    /// <param name="pReport">Takes the findings.</param>
    constructor Create(const pCode: TFormCode; const pReport: TUiReport);
    /// <summary>Checks one form or data module.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pWants">Which rules to run.</param>
    procedure CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.V154.DFM.Support,
  DRagLint.V311.FormButtons,
  DRagLint.Visual.TextPlace;

const
  { the modifier bits of a TShortCut }
  scShift = $2000;
  scCtrl = $4000;
  scAlt = $8000;
  LEAST_SIDE = 16;
  { a narrow and long button is hit easily: the key of a piano, a splitter }
  ENOUGH_AREA = 400;
  LEAST_POINTS = 8;
  POINTS_PER_INCH = 72;
  STANDARD_PIXELS = 96;
  NAMED_CONTROLS = 5;

constructor TControlRules.Create(const pCode: TFormCode; const pReport: TUiReport);
begin
  inherited Create;
  FCode:= pCode;
  FReport:= pReport;
end;

procedure TControlRules.CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  var Shortcuts:= pWants(RULE_CTRL_ALT);
  var Submenus:= pWants(RULE_SUBMENU_DOTS);
  var Choices:= pWants(RULE_NO_CHOICE);
  var Sizes:= pWants(RULE_TARGET_SMALL);
  for var Obj in pForm.Objects do
  begin
    if not SameText(Obj.Path, pForm.Path) then
      Continue;
    if Shortcuts then
      CheckShortCut(pForm, Obj);
    if Submenus then
      CheckSubmenu(pForm, Obj);
    if Choices then
    begin
      CheckRadioGroup(pForm, Obj);
      CheckRadioButtons(pForm, Obj);
    end;
    if Sizes then
      CheckSize(pForm, Obj);
  end;
  if pWants(RULE_FONT_SMALL) and not pWants(RULE_FONT_MEASURED) and (pForm.RootKind <> rkDataModule) then
    CheckFonts(pForm);
  if pWants(RULE_TABSTOP_OFF) and (pForm.RootKind <> rkDataModule) then
    CheckTabStops(pForm);
end;

procedure TControlRules.CheckShortCut(const pForm: TVisualForm; const pObj: TVisualObject);
const
  KEY_MASK = $FF;
begin
  var Key:= StrToIntDef(pObj.Text('ShortCut'), 0);
  var Modifiers:= Key and (scCtrl or scAlt or scShift);
  if (Modifiers <> (scCtrl or scAlt)) or not CharInSet(Char(Key and KEY_MASK), ['0'..'9', 'A'..'Z']) or SameText(pObj.Text('Visible'), 'False') then
    Exit;
  { an item that shows an action repeats its shortcut }
  if pObj.Text('Action') <> '' then
    Exit;
  FReport(RULE_CTRL_ALT, pForm, pObj.Line, Format('%s has the shortcut %s: Ctrl+Alt is AltGr on many keyboards, so the user cannot type the character of that key any more.',
    [pObj.Key, ShortCutName(Key)]));
end;

procedure TControlRules.CheckSubmenu(const pForm: TVisualForm; const pObj: TVisualObject);
begin
  if (pObj.Children.Count = 0) or not SameText(pObj.ClsName, 'TMenuItem') or not pObj.Text('Caption').TrimRight.EndsWith('...') then
    Exit;
  FReport(RULE_SUBMENU_DOTS, pForm, pObj.Line, Format('%s ("%s") opens a submenu: the arrow says so, the dots promise a window that asks for more.',
    [pObj.Key, pObj.Text('Caption').Replace('&', '')]));
end;

function IsDataBound(const pObj: TVisualObject): Boolean;
begin
  Result:= ContainsText(pObj.ClsName, 'DB') or pObj.Has('DataField') or pObj.Has('DataBinding.DataField');
end;

procedure TControlRules.CheckRadioGroup(const pForm: TVisualForm; const pObj: TVisualObject);
begin
  if not MatchText(pObj.ClsName, ['TRadioGroup']) or (pObj.Shown <> vsShown) or not pObj.Has('Items.Strings') or
    (StrToIntDef(pObj.Text('ItemIndex'), -1) >= 0) or IsDataBound(pObj) then
    Exit;
  if FCode.Sets(pForm, pObj, ['itemindex', 'items', 'enabled']) or FCode.HandedOn(pForm, pObj) then
    Exit;
  FReport(RULE_NO_CHOICE, pForm, pObj.Line, Format('%s opens with no option selected, and no code selects one: the user can go on without a choice, ItemIndex is then -1.', [pObj.Key]));
end;

procedure TControlRules.CheckRadioButtons(const pForm: TVisualForm; const pParent: TVisualObject);
begin
  var First: TVisualObject:= nil;
  var Count:= 0;
  for var Obj in pParent.Children do
  begin
    if not SameText(Obj.ClsName, 'TRadioButton') or (Obj.Shown <> vsShown) then
      Continue;
    if SameText(Obj.Text('Checked'), 'True') or FCode.Sets(pForm, Obj, ['checked']) or FCode.HandedOn(pForm, Obj) then
      Exit;
    Inc(Count);
    if First = nil then
      First:= Obj;
  end;
  if (Count > 1) and SameText(First.Path, pForm.Path) then
    FReport(RULE_NO_CHOICE, pForm, First.Line, Format('None of the %d radio buttons beside %s is checked, and no code checks one: the user can go on without a choice.', [Count, First.Key]));
end;

procedure TControlRules.CheckSize(const pForm: TVisualForm; const pObj: TVisualObject);
begin
  if (pObj.Shown <> vsShown) or (pObj.Facts.Role <> vrButton) or not pObj.Bounds.Known or not pForm.PixelsPerInch.Known then
    Exit;
  var Wide:= pObj.Bounds.Rect.Width * STANDARD_PIXELS div pForm.PixelsPerInch.Value;
  var High:= pObj.Bounds.Rect.Height * STANDARD_PIXELS div pForm.PixelsPerInch.Value;
  { 0 or 1: hidden on purpose, there for its key only }
  if (Wide <= 1) or (High <= 1) or ((Wide >= LEAST_SIDE) and (High >= LEAST_SIDE)) or (Wide * High >= ENOUGH_AREA) then
    Exit;
  if FCode.Sets(pForm, pObj, ['width', 'height', 'setbounds', 'boundsrect', 'align']) then
    Exit;
  FReport(RULE_TARGET_SMALL, pForm, pObj.Line, Format('%s (%s) is %d x %d pixels at 96 dpi: a target below 16 x 16 is hard to hit.', [pObj.Key, pObj.ClsName, Wide, High]));
end;

{ One finding per form: the smallest text and the controls that have a font of their own. }
procedure TControlRules.CheckFonts(const pForm: TVisualForm);
begin
  var Pixels:= pForm.PixelsPerInch;
  if not Pixels.Known then
    Exit;
  var Usual:= TRegEx.Create('^(?:Segoe UI|Tahoma|MS Sans Serif|MS Shell Dlg|Arial|Verdana|Microsoft Sans Serif|Calibri)', [roIgnoreCase]);
  var Names: TArray<string>:= nil;
  var Line:= 0;
  var Count:= 0;
  for var Obj in pForm.Objects do
  begin
    if (Obj.Shown <> vsShown) or not SameText(Obj.Path, pForm.Path) or
      (Obj.Facts.Role not in [vrLabel, vrStaticText, vrDataText, vrEdit, vrButton, vrCheck, vrGroup]) or not Obj.Has('Font.Height') then
      Continue;
    var Font:= EffectiveFont(Obj, Pixels.Value, DefaultFormFont(0));
    if not Font.Known or (Font.Why <> '') or not Usual.IsMatch(Font.Font.Name) then
      Continue;
    var Points:= Round(Abs(Font.Font.Height) * POINTS_PER_INCH / Pixels.Value);
    if (Points >= LEAST_POINTS) or (Points = 0) or FCode.Sets(pForm, Obj, ['font', 'size', 'height']) then
      Continue;
    if (Obj.Facts.Role in [vrLabel, vrStaticText, vrButton, vrCheck, vrGroup]) and (Obj.Text('Caption').Trim = '') then
      Continue;
    Inc(Count);
    if Line = 0 then
      Line:= Obj.Line;
    if Length(Names) < NAMED_CONTROLS then
      Names:= Names + [Format('%s %d', [Obj.Key, Points])];
  end;
  if Count > 0 then
    FReport(RULE_FONT_SMALL, pForm, Line, Format('%d control(s) of %s have a text below 8 points, too small to read with ease: %s.', [Count, pForm.Root.ObjName, string.Join(', ', Names)]));
end;

{ An Alt key, a shortcut, Enter, Esc or code that sets the focus also reach a control. A radio button is reached from its neighbour. }
procedure TControlRules.CheckTabStops(const pForm: TVisualForm);
begin
  var Reached: TArray<string>:= [pForm.Root.Text('ActiveControl')];
  for var Obj in pForm.Objects do
    if Obj.Has('FocusControl') and (AcceleratorOf(Obj.Text('Caption')) <> #0) then
      Reached:= Reached + [Obj.Text('FocusControl')];
  var Names: TArray<string>:= nil;
  var Line:= 0;
  var Count:= 0;
  for var Obj in pForm.Objects do
  begin
    if not SameText(Obj.Text('TabStop'), 'False') or (Obj.Shown <> vsShown) or not SameText(Obj.Path, pForm.Path) or SameText(Obj.Text('Enabled'), 'False') then
      Continue;
    if not ((Obj.Facts.Role in [vrEdit, vrCheck]) or IsDialogButton(Obj)) or ContainsText(Obj.ClsName, 'Radio') or MatchText(Obj.ObjName, Reached) or  // dl:ok boolean-expression-complexity@c1d5 -- REVIEWED 2026-12-27 UIRULES311: flat list of guards, each a reason of its own to pass the control by
      SameText(Obj.Text('ReadOnly'), 'True') or SameText(Obj.Text('Properties.ReadOnly'), 'True') or IsDefaultButton(Obj) or IsCancelButton(Obj) then
      Continue;
    var Caption: string;
    if not CaptionOf(pForm, Obj, Caption) or (AcceleratorOf(Caption) <> #0) or (Obj.Text('Action') <> '') then
      Continue;
    if FCode.Sets(pForm, Obj, ['tabstop', 'setfocus', 'readonly', 'enabled']) or FCode.HandedOn(pForm, Obj) or FCode.Mentions(pForm, TRegEx.Create('\bActiveControl\s*:=\s*' + Obj.ObjName + '\b', [roIgnoreCase])) then
      Continue;
    Inc(Count);
    if Line = 0 then
      Line:= Obj.Line;
    if Length(Names) < NAMED_CONTROLS then
      Names:= Names + [ButtonName(pForm, Obj)];
  end;
  if Count > 0 then
    FReport(RULE_TABSTOP_OFF, pForm, Line, Format('%s: %d control(s) with TabStop = False and no Alt key can be reached with the mouse only: %s.', [pForm.Root.ObjName, Count, string.Join(', ', Names)]));
end;

end.
