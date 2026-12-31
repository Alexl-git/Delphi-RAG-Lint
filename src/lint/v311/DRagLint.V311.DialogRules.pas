unit DRagLint.V311.DialogRules;

{ drag-lint 2.11, rules from public UI guidelines, dialogs: dfm-dialog-no-escape, dfm-dialog-no-default, dfm-default-twice,
  dfm-destructive-default, dfm-button-order, dfm-button-heights.

  Sources: https://learn.microsoft.com/en-us/windows/win32/uxguide/win-dialog-box and .../inter-keyboard. What Enter and Esc do was read in
  the VCL source (TCustomButton.CMDialogKey, TBitBtn.SetKind, TWinControl.CanFocus). }

interface

uses
  System.Types,
  System.Generics.Collections,
  DRagLint.V311.FormCode,
  DRagLint.Visual.Model;

const
  /// <summary>Rule id: Esc does nothing in a dialog.</summary>
  RULE_NO_ESCAPE = 'dfm-dialog-no-escape';
  /// <summary>Rule id: Enter does nothing in a dialog with an OK button.</summary>
  RULE_NO_DEFAULT = 'dfm-dialog-no-default';
  /// <summary>Rule id: two buttons for Enter.</summary>
  RULE_DEFAULT_TWICE = 'dfm-default-twice';
  /// <summary>Rule id: Enter deletes or discards.</summary>
  RULE_DESTRUCTIVE_DEFAULT = 'dfm-destructive-default';
  /// <summary>Rule id: Cancel before OK.</summary>
  RULE_BUTTON_ORDER = 'dfm-button-order';
  /// <summary>Rule id: buttons of one row with different heights.</summary>
  RULE_BUTTON_HEIGHTS = 'dfm-button-heights';

type
  /// <summary>Takes a finding.</summary>
  /// <param name="pRule">The rule id.</param>
  /// <param name="pForm">The form.</param>
  /// <param name="pLine">The line in its form file.</param>
  /// <param name="pMessage">The text for the user.</param>
  TUiReport = procedure(const pRule: string; const pForm: TVisualForm; pLine: Integer; const pMessage: string) of object;

  /// <summary>Asks whether a rule is to be run.</summary>
  /// <param name="pRule">The rule id.</param>
  /// <returns>True when the run reports it.</returns>
  TUiWanted = function(const pRule: string): Boolean of object;

  /// <summary>The checks of the buttons of a dialog.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TDialogRules = class
  strict private
    FCode: TFormCode; { not owned }
    FReport: TUiReport;
    procedure CheckEscape(const pForm: TVisualForm);
    procedure CheckNoDefault(const pForm: TVisualForm);
    procedure CheckDefaults(const pForm: TVisualForm);
    procedure CheckDestructive(const pForm: TVisualForm);
    procedure CheckRows(const pForm: TVisualForm; const pWants: TUiWanted);
    procedure CheckOrder(const pForm: TVisualForm; const pRow: TArray<TVisualObject>);
    procedure CheckHeights(const pForm: TVisualForm; const pRow: TArray<TVisualObject>);
    function Works(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    function MakesButtons(const pForm: TVisualForm): Boolean;
    class function HasForeignButtons(const pForm: TVisualForm): Boolean;
    function RowsOf(const pForm: TVisualForm): TArray<TArray<TVisualObject>>;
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

/// <summary>The line of an object in the form file, or of the frame or ancestor block it belongs to.</summary>
/// <param name="pForm">The form.</param>
/// <param name="pObj">An object of it.</param>
/// <returns>A 1-based line of the file of the form.</returns>
function LineInForm(const pForm: TVisualForm; const pObj: TVisualObject): Integer;

/// <summary>Do two controls stand beside each other in one row?</summary>
/// <param name="pFirst">One control.</param>
/// <param name="pSecond">The other one, with the same parent.</param>
/// <returns>True when they share at least half of the smaller height; False when a place is not known.</returns>
function InOneRow(const pFirst, pSecond: TVisualObject): Boolean; overload;

/// <summary>Do two places stand beside each other in one row?</summary>
/// <param name="pFirst">One rectangle.</param>
/// <param name="pSecond">The other one, in the same coordinates.</param>
/// <returns>True when they share at least half of the smaller height.</returns>
function InOneRow(const pFirst, pSecond: TRect): Boolean; overload;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Defaults,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.V311.FormButtons;

const
  { a gap that still lets two buttons look like one group }
  NEAR_PIXELS = 40;
  { a difference of one pixel is not seen }
  LEAST_DIFFERENCE = 2;
  { buttons in one group: a large tile and a button beside it are no row }
  MOST_DIFFERENCE = 16;
  PLACE: array[0..7] of string = ('left', 'top', 'width', 'height', 'setbounds', 'boundsrect', 'align', 'parent');
  MEANING_WORDS: array[TButtonMeaning] of string = ('', '', 'OK', 'Yes', 'No', 'Cancel', 'Close', 'Apply', 'Help');
  { where a button of that meaning belongs in a row; 0 = anywhere }
  RANK: array[TButtonMeaning] of Integer = (0, 0, 1, 1, 2, 3, 3, 4, 5);

function LineInForm(const pForm: TVisualForm; const pObj: TVisualObject): Integer;
begin
  var Up:= pObj;
  while (Up.Parent <> nil) and not SameText(Up.Path, pForm.Path) do
    Up:= Up.Parent;
  Result:= Up.Line;
end;

function InOneRow(const pFirst, pSecond: TVisualObject): Boolean;
begin
  Result:= pFirst.Bounds.Known and pSecond.Bounds.Known and InOneRow(pFirst.Bounds.Rect, pSecond.Bounds.Rect);
end;

function InOneRow(const pFirst, pSecond: TRect): Boolean;
begin
  var Shared:= Min(pFirst.Bottom, pSecond.Bottom) - Max(pFirst.Top, pSecond.Top);
  Result:= (Shared > 0) and (Shared * 2 >= Min(pFirst.Height, pSecond.Height));
end;

function Overlap(const pFirst, pSecond: TVisualObject): Boolean;
begin
  Result:= not pFirst.Bounds.Known or not pSecond.Bounds.Known or pFirst.Bounds.Rect.IntersectsWith(pSecond.Bounds.Rect);
end;

constructor TDialogRules.Create(const pCode: TFormCode; const pReport: TUiReport);
begin
  inherited Create;
  FCode:= pCode;
  FReport:= pReport;
end;

{ CanFocus of the VCL: a hidden or disabled button does not hear Enter and Esc, nor one inside a hidden or disabled parent. }
function TDialogRules.Works(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Shown = vsShown) and not SameText(pObj.Text('Enabled'), 'False');
  if not Result then
    Result:= FCode.SetsAround(pForm, pObj, ['visible', 'show', 'enabled']) or FCode.HandedOn(pForm, pObj);
end;

function TDialogRules.MakesButtons(const pForm: TVisualForm): Boolean;
begin
  Result:= FCode.Mentions(pForm, TRegEx.Create('\bT\w*(?:Button|Btn)\w*\s*\.\s*Create\b|\.\s*(?:Cancel|Default)\s*:=', [roIgnoreCase]));
end;

{ A class nobody knows that can be a row of buttons, or the buttons of a wizard. }
class function TDialogRules.HasForeignButtons(const pForm: TVisualForm): Boolean;
begin
  Result:= False;
  var Rows:= TRegEx.Create('wizard|footer|buttonpanel|btnpanel|dialogpanel|buttongroup|ribbon', [roIgnoreCase]);
  var Perhaps:= TRegEx.Create('button|btn|panel', [roIgnoreCase]);
  for var Obj in pForm.Objects do
    if Rows.IsMatch(Obj.ClsName) or ((Obj.Facts.Role = vrUnknown) and Perhaps.IsMatch(Obj.ClsName)) then
      Exit(True);
end;

procedure TDialogRules.CheckForm(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  if pWants(RULE_NO_ESCAPE) then
    CheckEscape(pForm);
  if pWants(RULE_NO_DEFAULT) then
    CheckNoDefault(pForm);
  if pWants(RULE_DEFAULT_TWICE) then
    CheckDefaults(pForm);
  if pWants(RULE_DESTRUCTIVE_DEFAULT) then
    CheckDestructive(pForm);
  if pWants(RULE_BUTTON_ORDER) or pWants(RULE_BUTTON_HEIGHTS) then
    CheckRows(pForm, pWants);
end;

procedure TDialogRules.CheckEscape(const pForm: TVisualForm);
const
  ESC_KEY = '27';
begin
  if not FCode.IsModal(pForm) or FCode.EscForAll or not FCode.ChainKnown(pForm) or FCode.HasHeirs(pForm) or FCode.OnlyInherits(pForm, [vrButton]) then
    Exit;
  { no frame or no close button: the program closes it, a progress window for example }
  if MatchText(pForm.Root.Text('BorderStyle'), ['bsNone']) or (pForm.Root.Has('BorderIcons') and not ContainsText(pForm.Root.Text('BorderIcons'), 'biSystemMenu')) then
    Exit;
  var Best: TVisualObject:= nil;
  var Rank:= 0;
  { a button ends the dialog, but its text does not say Cancel, Close, No or OK: it is not named as the one for Esc }
  var Ends:= False;
  for var Obj in pForm.Objects do
  begin
    if (IsCancelButton(Obj) and Works(pForm, Obj)) or (Obj.Text('ShortCut') = ESC_KEY) then
      Exit;
    { there is one, but it does not work }
    if IsCancelButton(Obj) then
    begin
      Rank:= MaxInt;
      Best:= Obj;
    end;
    var Caption: string;
    if not IsDialogButton(Obj) or not CaptionOf(pForm, Obj, Caption) then
      Continue;
    var Mine:= 0;
    var Says:= if Caption.Trim = '' then MeaningOf(Obj, Caption) else MeaningByText(Obj, Caption);
    case Says of
      bmCancel: Mine:= 4;  // dl:ok magic-literal@4d1b -- REVIEWED 2026-12-27 UIRULES311: rank of the button, larger is better
      bmClose: Mine:= 3;  // dl:ok magic-literal@cd9e -- REVIEWED 2026-12-27 UIRULES311: rank of the button, larger is better
      bmNo: Mine:= 2;
      bmOk: Mine:= 1;
    end;
    Ends:= Ends or (MeaningOf(Obj, Caption) in [bmCancel, bmClose, bmNo, bmOk]);
    if Mine > Rank then
    begin
      Rank:= Mine;
      Best:= Obj;
    end;
  end;
  if HasForeignButtons(pForm) or FCode.Mentions(pForm, EscExpression) or MakesButtons(pForm) then
    Exit;
  { a window for work that is opened with ShowModal and has no button that ends it is no dialog }
  if (Best = nil) and not Ends and not SameText(pForm.Root.Text('BorderStyle'), 'bsDialog') then
    Exit;
  if Best = nil then
    FReport(RULE_NO_ESCAPE, pForm, pForm.Root.Line, Format('Esc does not close the dialog %s: no button has Cancel = True and no code looks at the key.', [pForm.Root.ObjName]))
  else if IsCancelButton(Best) then
    FReport(RULE_NO_ESCAPE, pForm, LineInForm(pForm, Best), Format('Esc does not close the dialog %s: %s has Cancel = True, but a hidden or disabled button does not hear the key.',
      [pForm.Root.ObjName, ButtonName(pForm, Best)]))
  else if Rank = 1 then
    FReport(RULE_NO_ESCAPE, pForm, LineInForm(pForm, Best), Format('Esc does not close the dialog %s: it has no Cancel button, and %s has no Cancel = True.', [pForm.Root.ObjName, ButtonName(pForm, Best)]))
  else
    FReport(RULE_NO_ESCAPE, pForm, LineInForm(pForm, Best), Format('Esc does not close the dialog %s: set Cancel = True on %s.', [pForm.Root.ObjName, ButtonName(pForm, Best)]));
end;

procedure TDialogRules.CheckNoDefault(const pForm: TVisualForm);
const
  { Enter is a new line there }
  MANY_LINES = 'memo|rich|synedit|editor';
begin
  if not FCode.IsModal(pForm) or not FCode.ChainKnown(pForm) or FCode.HasHeirs(pForm) or FCode.OnlyInherits(pForm, [vrButton]) then
    Exit;
  var ManyLines:= TRegEx.Create(MANY_LINES, [roIgnoreCase]);
  var Best: TVisualObject:= nil;
  var Fields:= 0;
  for var Obj in pForm.Objects do
  begin
    if IsDefaultButton(Obj) then
      Exit;
    if (Obj.Shown = vsShown) and (Obj.Facts.Role in [vrEdit, vrCheck]) and not ManyLines.IsMatch(Obj.ClsName) then
      Inc(Fields);
    var Caption: string;
    if (Best = nil) and IsDialogButton(Obj) and CaptionOf(pForm, Obj, Caption) and (MeaningByText(Obj, Caption) = bmOk) and not IsDestructive(PlainCaption(Caption)) then
      Best:= Obj;
  end;
  { a button with the focus hears Enter: in a dialog with buttons only one of them has it }
  if (Best = nil) or (Fields = 0) or HasForeignButtons(pForm) or MakesButtons(pForm) or
    FCode.Mentions(pForm, TRegEx.Create('\bVK_RETURN\b|#13\b(?!\s*#10)|\$0*0D\b|\b13\b|\bCM_DIALOGKEY\b', [roIgnoreCase])) then
    Exit;
  FReport(RULE_NO_DEFAULT, pForm, LineInForm(pForm, Best), Format('Enter in a field of the dialog %s does nothing: no button has Default = True, %s is the one for it.',
    [pForm.Root.ObjName, ButtonName(pForm, Best)]));
end;

procedure TDialogRules.CheckDefaults(const pForm: TVisualForm);
begin
  if FCode.OnlyInherits(pForm, [vrButton]) then
    Exit;
  var Before: TArray<TVisualObject>:= nil;
  for var Obj in pForm.Objects do
  begin
    if not IsDefaultButton(Obj) or (Obj.Shown <> vsShown) or (Obj.Facts.Role <> vrButton) or FCode.SetsAround(pForm, Obj, ['visible', 'show', 'hide', 'parent', 'enabled', 'default']) then
      Continue;
    for var First in Before do
      if (First.Page = Obj.Page) and not ((First.Parent = Obj.Parent) and Overlap(First, Obj)) then
      begin
        FReport(RULE_DEFAULT_TWICE, pForm, LineInForm(pForm, Obj), Format('%s and %s both have Default = True: Enter presses only one of them, by their order in the form.',
          [ButtonName(pForm, First), ButtonName(pForm, Obj)]));
        Exit;
      end;
    Before:= Before + [Obj];
  end;
end;

procedure TDialogRules.CheckDestructive(const pForm: TVisualForm);
begin
  for var Obj in pForm.Objects do
  begin
    var Caption: string;
    if IsDefaultButton(Obj) and (Obj.Shown = vsShown) and SameText(Obj.Path, pForm.Path) and CaptionOf(pForm, Obj, Caption) and IsDestructive(PlainCaption(Caption)) and  // dl:ok boolean-expression-complexity@9f3f -- REVIEWED 2026-12-27 UIRULES311: flat list of guards, each a reason of its own to pass the control by
      not FCode.Sets(pForm, Obj, ['default', 'caption']) then
      FReport(RULE_DESTRUCTIVE_DEFAULT, pForm, Obj.Line, Format('%s has Default = True: Enter, pressed by habit, does what cannot be taken back. Make the safe button the default.',
        [ButtonName(pForm, Obj)]));
  end;
end;

{ Buttons of one parent that stand beside each other, from left to right. A button whose place code changes is left out. }
function TDialogRules.RowsOf(const pForm: TVisualForm): TArray<TArray<TVisualObject>>;
begin
  Result:= nil;
  var Rest:= TList<TVisualObject>.Create;
  try
    for var Obj in pForm.Objects do
      if IsDialogButton(Obj) and Obj.Bounds.Known and (Obj.Parent <> nil) and (Obj.Parent.Facts.Role <> vrLayout) and not FCode.Sets(pForm, Obj, PLACE) and  // dl:ok boolean-expression-complexity@c242 -- REVIEWED 2026-12-27 UIRULES311: flat list of guards, each a reason of its own to pass the control by
        not FCode.Sets(pForm, Obj, ['visible', 'show', 'hide', 'caption']) then
        Rest.Add(Obj);
    while Rest.Count > 0 do
    begin
      var Row: TArray<TVisualObject>:= [Rest[0]];
      Rest.Delete(0);
      for var I:= Rest.Count - 1 downto 0 do
        if (Rest[I].Parent = Row[0].Parent) and InOneRow(Row[0], Rest[I]) then
        begin
          Row:= Row + [Rest[I]];
          Rest.Delete(I);
        end;
      if Length(Row) < 2 then
        Continue;
      TArray.Sort<TVisualObject>(Row, TComparer<TVisualObject>.Construct(
        function(const pFirst, pSecond: TVisualObject): Integer
        begin
          Result:= CompareValue(pFirst.Bounds.Rect.Left, pSecond.Bounds.Rect.Left);
        end));
      Result:= Result + [Row];
    end;
  finally
    Rest.Free;
  end;
end;

procedure TDialogRules.CheckRows(const pForm: TVisualForm; const pWants: TUiWanted);
begin
  if FCode.OnlyInherits(pForm, [vrButton]) then
    Exit;
  for var Row in RowsOf(pForm) do
  begin
    if pWants(RULE_BUTTON_ORDER) then
      CheckOrder(pForm, Row);
    if pWants(RULE_BUTTON_HEIGHTS) then
      CheckHeights(pForm, Row);
  end;
end;

procedure TDialogRules.CheckOrder(const pForm: TVisualForm; const pRow: TArray<TVisualObject>);
begin
  if pForm.Root.Has('BiDiMode') and not SameText(pForm.Root.Text('BiDiMode'), 'bdLeftToRight') then
    Exit;
  { Close and Apply, or Cancel and Apply, have an order only beside OK }
  var HasOk:= False;
  for var Obj in pRow do
  begin
    var Caption: string;
    HasOk:= HasOk or (CaptionOf(pForm, Obj, Caption) and (MeaningByText(Obj, Caption) in [bmOk, bmYes]));
  end;
  if not HasOk then
    Exit;
  var Last: TVisualObject:= nil;
  var LastMeaning:= bmNone;
  for var Obj in pRow do
  begin
    var Caption: string;
    if not CaptionOf(pForm, Obj, Caption) then
      Exit;
    var Meaning:= MeaningByText(Obj, Caption);
    if RANK[Meaning] = 0 then
      Continue;
    var Apart: Boolean:= (Last <> nil) and (LastMeaning = bmHelp) and (Obj.Bounds.Rect.Left - Last.Bounds.Rect.Right > NEAR_PIXELS);
    if (Last <> nil) and (RANK[LastMeaning] > RANK[Meaning]) and not Apart then
    begin
      FReport(RULE_BUTTON_ORDER, pForm, LineInForm(pForm, Last), Format('%s stands left of %s: Windows puts the buttons of a dialog in the order OK, Cancel, Apply, Help (or Yes, No, Cancel), and a hand that knows it presses the wrong one.',
        [ButtonName(pForm, Last), ButtonName(pForm, Obj)]));
      Exit;
    end;
    Last:= Obj;
    LastMeaning:= Meaning;
  end;
end;

{ Only a row with a button that ends the dialog; the first one that differs from its neighbour is named. }
procedure TDialogRules.CheckHeights(const pForm: TVisualForm; const pRow: TArray<TVisualObject>);
begin
  var Ends:= False;
  for var Obj in pRow do
  begin
    var Caption: string;
    Ends:= Ends or (CaptionOf(pForm, Obj, Caption) and (MEANING_WORDS[MeaningOf(Obj, Caption)] <> ''));
  end;
  if not Ends then
    Exit;
  for var I:= 1 to High(pRow) do
  begin
    var Left:= pRow[I - 1].Bounds.Rect;
    var Right:= pRow[I].Bounds.Rect;
    var Difference:= Abs(Left.Height - Right.Height);
    if (Right.Left - Left.Right <= NEAR_PIXELS) and (Difference >= LEAST_DIFFERENCE) and (Difference <= MOST_DIFFERENCE) then
    begin
      FReport(RULE_BUTTON_HEIGHTS, pForm, LineInForm(pForm, pRow[I]), Format('%s is %d high and %s beside it %d: buttons of one row have one height.',
        [ButtonName(pForm, pRow[I]), Right.Height, ButtonName(pForm, pRow[I - 1]), Left.Height]));
      Exit;
    end;
  end;
end;

end.
