unit DragLint.Plugin.RuleList;
{ OPTIONS311 (2.11): the list of the Lint rules page: one virtual, owner-drawn list box over TRuleListModel. Only the lines on the
  screen are drawn, so 900 rules cost what 30 cost. No animation and no picture of its own: it is used over remote desktop. }

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  DragLint.Plugin.RuleListModel;

type
  /// <summary>Shows the groups and rules of a TRuleListModel with their check boxes.</summary>
  /// <remarks>Keys: Space switches the line, Right opens a group, Left closes it or goes to the group around the line. A click on a check box switches it,
  /// a click on the rest of a group line opens or closes the group. The model belongs to the caller.</remarks>
  TRuleListBox = class(TCustomListBox)
  private
    FModel   : TRuleListModel;
    FNames   : Integer;
    FOnEdited: TNotifyEvent;
    FOnPicked: TNotifyEvent;
    FOnTyped : TKeyPressEvent;
    FLastPick: TRuleRow;
    procedure CMFontChanged(var pMessage: TMessage); message CM_FONTCHANGED;
    procedure RowText(pControl: TWinControl; pIndex: Integer; var pText: string);
    procedure Measure;
    procedure PickChanged;
    function LevelOf(const pRow: TRuleRow): Integer;
    function BoxRect(const pRow: TRect; pLevel: Integer): TRect;
    procedure DrawBox(const pAt: TRect; pState: TGroupState);
    procedure DrawArrow(const pBox: TRect; pOpen: Boolean);
    function RowColor(pColor: TColor): TColor;
    procedure SwitchRow(pIndex: Integer);
    procedure FoldRow(pIndex: Integer; pFold: Boolean);
  protected
    procedure SetParent(pParent: TWinControl); override;
    procedure CreateParams(var pParams: TCreateParams); override;
    procedure ChangeScale(pM, pD: Integer; pIsDpiChange: Boolean); override;
    procedure DrawItem(pIndex: Integer; pRect: TRect; pState: TOwnerDrawState); override;
    procedure KeyDown(var pKey: Word; pShift: TShiftState); override;
    procedure KeyPress(var pKey: Char); override;
    procedure MouseDown(pButton: TMouseButton; pShift: TShiftState; pX, pY: Integer); override;
    procedure Click; override;
  public
    /// <summary>Creates the list without lines.</summary>
    /// <param name="pOwner">Owner of the list.</param>
    /// <param name="pModel">What it shows; must live longer than the list.</param>
    constructor CreateFor(pOwner: TComponent; pModel: TRuleListModel);
    /// <summary>The rows of the model are new: shows them and keeps the picked rule when it is still there.</summary>
    /// <param name="pToFirst">After a new search: goes to the best hit instead.</param>
    procedure ShowRows(pToFirst: Boolean = False);
    /// <summary>Picks the line of a rule, or of its group while that is closed.</summary>
    /// <param name="pRule">Index in the model; -1 for the first rule on show.</param>
    procedure Pick(pRule: Integer);
    /// <summary>The picked line; Group is -1 when nothing is picked.</summary>
    function Picked: TRuleRow;
    /// <summary>Opens or closes every group.</summary>
    procedure FoldAll(pFold: Boolean);
    /// <summary>The user switched a rule or a group.</summary>
    property OnEdited: TNotifyEvent read FOnEdited write FOnEdited;
    /// <summary>Another line is picked.</summary>
    property OnPicked: TNotifyEvent read FOnPicked write FOnPicked;
    /// <summary>A letter, Backspace or Esc was typed in the list; the page puts it into the search field.</summary>
    property OnTyped: TKeyPressEvent read FOnTyped write FOnTyped;
    property Align;
    property TabOrder;
    property PopupMenu;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.UITypes,
  Vcl.Forms,
  Vcl.Themes,
  DragLint.Plugin.ThemeHook,
  DragLint.Plugin.WindowFit;

const
  { pixels at 96 dpi }
  DESIGN_PPI = 96;
  ROW_96    = 20;
  ROW_EXTRA = 4;
  PAD_96    = 4;
  BOX_96    = 13;
  ARROW_96  = 4;
  NAMES_PERCENT = 55;
  WHOLE_PERCENT = 100;
  NO_ROW: TRuleRow = (Group: -1; Rule: -1);

constructor TRuleListBox.CreateFor(pOwner: TComponent; pModel: TRuleListModel);
begin
  inherited Create(pOwner);
  FModel     := pModel;
  FLastPick  := NO_ROW;
  BorderStyle:= bsNone;
  OnData     := RowText;
end;

{ A list box empties itself when it becomes virtual, and that needs a parent. }
procedure TRuleListBox.SetParent(pParent: TWinControl);
begin
  inherited SetParent(pParent);
  if pParent <> nil then Style:= lbVirtualOwnerDraw;
end;

{ Before the window is there: another line height makes a new window. }
procedure TRuleListBox.CreateParams(var pParams: TCreateParams);
begin
  Measure;
  inherited CreateParams(pParams);
end;

procedure TRuleListBox.ChangeScale(pM, pD: Integer; pIsDpiChange: Boolean);
begin
  inherited ChangeScale(pM, pD, pIsDpiChange);
  Measure;
end;

procedure TRuleListBox.CMFontChanged(var pMessage: TMessage);
begin
  inherited;
  Measure;
end;

procedure TRuleListBox.Measure;
begin
  ItemHeight:= Max(ScaleValue(ROW_96), LineHeight(Font) + ScaleValue(ROW_EXTRA));
  FNames:= 0;
  Invalidate;
end;

{ What the Windows list gives to screen readers and test programs; the line itself is drawn by DrawItem. }
procedure TRuleListBox.RowText(pControl: TWinControl; pIndex: Integer; var pText: string);
begin
  if pIndex > High(FModel.Rows) then Exit;
  var Row: TRuleRow:= FModel.Rows[pIndex];
  if Row.Rule < 0 then pText:= FModel.GroupName(Row.Group) + ', ' + FModel.GroupText(Row.Group)
  else pText:= FModel.Rules[Row.Rule].Id + ' - ' + FModel.Rules[Row.Rule].Title + (if FModel.Checked[Row.Rule] then ', on' else ', off');
end;

procedure TRuleListBox.ShowRows(pToFirst: Boolean);
begin
  var Was: TRuleRow:= if pToFirst then NO_ROW else FLastPick;
  Items.BeginUpdate;
  try
    Count:= Length(FModel.Rows);
    var At: Integer:= FModel.LineOf(Was);
    if At < 0 then At:= if FModel.Filtered then Min(1, High(FModel.Rows)) else Min(0, High(FModel.Rows));
    ItemIndex:= At;
    if FModel.Filtered and (At <= 1) then TopIndex:= 0;
  finally
    Items.EndUpdate;
  end;
  Invalidate;
  PickChanged;
end;

procedure TRuleListBox.Pick(pRule: Integer);
begin
  for var I: Integer:= 0 to High(FModel.Rows) do
    if (FModel.Rows[I].Rule >= 0) and ((pRule < 0) or (FModel.Rows[I].Rule = pRule)) then
    begin
      ItemIndex:= I;
      PickChanged;
      Exit;
    end;
end;

function TRuleListBox.Picked: TRuleRow;
begin
  Result:= if HandleAllocated and (ItemIndex >= 0) and (ItemIndex <= High(FModel.Rows)) then FModel.Rows[ItemIndex] else NO_ROW;
end;

procedure TRuleListBox.PickChanged;
begin
  var Now: TRuleRow:= Picked;
  if (Now.Group = FLastPick.Group) and (Now.Rule = FLastPick.Rule) then Exit;
  FLastPick:= Now;
  if Assigned(FOnPicked) then FOnPicked(Self);
end;

procedure TRuleListBox.FoldAll(pFold: Boolean);
begin
  FModel.FoldAll(pFold);
  ShowRows;
end;

procedure TRuleListBox.FoldRow(pIndex: Integer; pFold: Boolean);
begin
  var Top: Integer:= TopIndex;
  FModel.Fold(FModel.Rows[pIndex].Group, pFold);
  ShowRows;
  TopIndex:= Top;
end;

procedure TRuleListBox.SwitchRow(pIndex: Integer);
begin
  if (pIndex < 0) or (pIndex > High(FModel.Rows)) then Exit;
  var Row: TRuleRow:= FModel.Rows[pIndex];
  if Row.Rule >= 0 then FModel.Checked[Row.Rule]:= not FModel.Checked[Row.Rule]
  else FModel.SetGroup(Row.Group, FModel.GroupState(Row.Group) <> gsOn);
  Invalidate;
  if Assigned(FOnEdited) then FOnEdited(Self);
end;

{ ---- keys and mouse ---- }

procedure TRuleListBox.KeyDown(var pKey: Word; pShift: TShiftState);
begin
  inherited KeyDown(pKey, pShift);
  var Row: TRuleRow:= Picked;
  if (Row.Group < 0) or (pShift * [ssCtrl, ssAlt] <> []) then Exit;
  case pKey of
    VK_SPACE: SwitchRow(ItemIndex);
    VK_RIGHT:
      if Row.Rule < 0 then
        if FModel.Folded[Row.Group] then FoldRow(ItemIndex, False)
        else if ItemIndex < Count - 1 then ItemIndex:= ItemIndex + 1;
    VK_LEFT:
      if (Row.Rule < 0) and not FModel.Folded[Row.Group] then FoldRow(ItemIndex, True)
      else
      begin
        Row.Group:= if Row.Rule >= 0 then Row.Group else FModel.ParentOf(Row.Group);
        Row.Rule := -1;
        if Row.Group >= 0 then ItemIndex:= FModel.LineOf(Row);
      end;
  else Exit;
  end;
  pKey:= 0; { or the Windows list moves its selection as well }
  PickChanged;
end;

procedure TRuleListBox.KeyPress(var pKey: Char);
begin
  if CharInSet(pKey, [#8, #27]) or (pKey > ' ') then
    if Assigned(FOnTyped) then FOnTyped(Self, pKey);
  if (pKey >= ' ') or (pKey = #27) then pKey:= #0; { the list box would look for a line that starts with it }
  inherited KeyPress(pKey);
end;

procedure TRuleListBox.MouseDown(pButton: TMouseButton; pShift: TShiftState; pX, pY: Integer);
begin
  inherited MouseDown(pButton, pShift, pX, pY);
  if pButton <> mbLeft then Exit;
  var At: Integer:= ItemAtPos(Point(pX, pY), True);
  if (At < 0) or (At > High(FModel.Rows)) then Exit;
  var Row: TRuleRow:= FModel.Rows[At];
  var Box: TRect:= BoxRect(ItemRect(At), LevelOf(Row));
  Box.Inflate(ScaleValue(PAD_96) div 2, Box.Height);
  if Box.Contains(Point(pX, pY)) or (Row.Rule >= 0) and (ssDouble in pShift) then SwitchRow(At)
  else if Row.Rule < 0 then FoldRow(At, not FModel.Folded[Row.Group]);
end;

procedure TRuleListBox.Click;
begin
  inherited Click;
  PickChanged;
end;

{ ---- drawing ---- }

{ The IDE maps a colour through its theme. DL Console has no such map and draws with the style of the program. }
function TRuleListBox.RowColor(pColor: TColor): TColor;
begin
  Result:= ThemeColor(pColor);
  if Result = pColor then Result:= StyleServices(Self).GetSystemColor(pColor);
end;

{ How far a line is indented: 0 for a category, one more for each level below it. }
function TRuleListBox.LevelOf(const pRow: TRuleRow): Integer;
begin
  Result:= Ord(pRow.Rule >= 0) + Ord(FModel.ParentOf(pRow.Group) >= 0);
end;

{ The check box of a line, behind the place of the arrow. }
function TRuleListBox.BoxRect(const pRow: TRect; pLevel: Integer): TRect;
begin
  var Size: TSize:= TSize.Create(ScaleValue(BOX_96), ScaleValue(BOX_96));
  var Left: Integer:= pRow.Left + ScaleValue(PAD_96) + 2 * ScaleValue(ARROW_96) + ScaleValue(PAD_96);
  Inc(Left, pLevel * (Size.cx + ScaleValue(PAD_96)));
  Result:= TRect.Create(Point(Left, pRow.Top + (pRow.Height - Size.cy) div 2), Size.cx, Size.cy);
end;

procedure TRuleListBox.DrawBox(const pAt: TRect; pState: TGroupState);
const
  THEMED: array[TGroupState] of TThemedButton = (tbCheckBoxUncheckedNormal, tbCheckBoxMixedNormal, tbCheckBoxCheckedNormal);
  PLAIN : array[TGroupState] of Cardinal = (DFCS_BUTTONCHECK, DFCS_BUTTON3STATE or DFCS_CHECKED, DFCS_BUTTONCHECK or DFCS_CHECKED);
begin
  var Look: TCustomStyleServices:= StyleServices(Self);
  if Look.Enabled then
  begin
    var Details: TThemedElementDetails:= Look.GetElementDetails(THEMED[pState]);
    var Size: TSize:= pAt.Size;
    { a style draws its box in its own size, from the top left corner }
    if not Look.GetElementSize(Canvas.Handle, Details, esActual, Size, ScaleValue(DESIGN_PPI)) then Size:= pAt.Size;
    var Place: TRect:= TRect.Create(Point(pAt.Left + (pAt.Width - Size.cx) div 2, pAt.Top + (pAt.Height - Size.cy) div 2), Size.cx, Size.cy);
    { a style leaves its own text colour behind, and the canvas does not notice }
    var Saved: Integer:= SaveDC(Canvas.Handle);
    Look.DrawElement(Canvas.Handle, Details, Place, nil, ScaleValue(DESIGN_PPI));
    RestoreDC(Canvas.Handle, Saved);
  end
  else
  begin
    var At: TRect:= pAt;
    DrawFrameControl(Canvas.Handle, At, DFC_BUTTON, PLAIN[pState]);
  end;
end;

{ pBox: the check box behind the arrow. }
procedure TRuleListBox.DrawArrow(const pBox: TRect; pOpen: Boolean);
begin
  var R: Integer:= ScaleValue(ARROW_96);
  var X: Integer:= pBox.Left - ScaleValue(PAD_96) - R;
  var Y: Integer:= pBox.CenterPoint.Y;
  Canvas.Pen.Color  := Canvas.Font.Color;
  Canvas.Brush.Color:= Canvas.Font.Color;
  if pOpen then Canvas.Polygon([Point(X - R, Y - R div 2), Point(X + R, Y - R div 2), Point(X, Y + R div 2)])
  else Canvas.Polygon([Point(X - R div 2, Y - R), Point(X + R div 2, Y), Point(X - R div 2, Y + R)]);
end;

procedure TRuleListBox.DrawItem(pIndex: Integer; pRect: TRect; pState: TOwnerDrawState);
const
  TEXT_FLAGS = DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS;
begin
  if pIndex > High(FModel.Rows) then Exit;
  var Row: TRuleRow:= FModel.Rows[pIndex];
  var Marked: Boolean:= pIndex = ItemIndex; { the state Windows gives is empty while a window prints itself }
  var IsGroup: Boolean:= Row.Rule < 0;
  Canvas.Brush.Color:= RowColor(if Marked then clHighlight else if IsGroup then clBtnFace else clWindow);
  Canvas.Font.Color := RowColor(if Marked then clHighlightText else if IsGroup then clBtnText else clWindowText);
  Canvas.FillRect(pRect);
  var Back: TColor:= Canvas.Brush.Color;
  var Box: TRect:= BoxRect(pRect, LevelOf(Row));
  if IsGroup then
  begin
    DrawArrow(Box, not FModel.Folded[Row.Group]);
    DrawBox(Box, FModel.GroupState(Row.Group));
  end
  else DrawBox(Box, if FModel.Checked[Row.Rule] then gsOn else gsOff);
  Canvas.Brush.Color:= Back;

  var Area: TRect:= pRect;
  Area.Left := Box.Right + 2 * ScaleValue(PAD_96);
  Area.Right:= Area.Right - ScaleValue(PAD_96);
  if IsGroup then
  begin
    var Counts: string:= FModel.GroupText(Row.Group);
    Canvas.Font.Style:= [];
    var Right: TRect:= Area;
    Right.Left:= Max(Area.Left, Area.Right - Canvas.TextWidth(Counts));
    DrawText(Canvas.Handle, Counts, -1, Right, TEXT_FLAGS or DT_RIGHT);
    Area.Right:= Right.Left - 2 * ScaleValue(PAD_96);
    Canvas.Font.Style:= if FModel.ParentOf(Row.Group) < 0 then [fsBold] else [];
    DrawText(Canvas.Handle, FModel.GroupName(Row.Group), -1, Area, TEXT_FLAGS);
    Exit;
  end;

  if FNames = 0 then
  begin
    var Names: TArray<string>:= nil;
    for var Rule: TCatalogRule in FModel.Rules do Names:= Names + [Rule.Id];
    FNames:= WidestText(Font, Names, [fsBold]) + 2 * ScaleValue(PAD_96);
  end;
  { bold: the rule differs from the default }
  Canvas.Font.Style:= if FModel.IsChanged(Row.Rule) then [fsBold] else [];
  var Name: TRect:= Area;
  Name.Right:= Min(Area.Left + FNames, Area.Left + Area.Width * NAMES_PERCENT div WHOLE_PERCENT) - ScaleValue(PAD_96);
  DrawText(Canvas.Handle, FModel.Rules[Row.Rule].Id, -1, Name, TEXT_FLAGS);
  Canvas.Font.Style:= [];
  Area.Left:= Name.Right + ScaleValue(PAD_96);
  if not Marked then Canvas.Font.Color:= RowColor(clGrayText);
  DrawText(Canvas.Handle, FModel.Rules[Row.Rule].Title, -1, Area, TEXT_FLAGS);
end;

end.
