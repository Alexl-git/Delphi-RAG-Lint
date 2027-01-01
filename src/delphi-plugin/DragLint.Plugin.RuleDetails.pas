unit DragLint.Plugin.RuleDetails;
{ OPTIONS311 (2.11): the part of the Lint rules page beside its list: what the picked rule reports, its default, an example, and the
  fields for its auto-fix and its parameters. }

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DragLint.Plugin.RuleListModel,
  DragLint.Plugin.RuleExamples;

type
  /// <summary>Shows one line of the rule list and edits its auto-fix and parameters in the model.</summary>
  TRuleDetails = class(TPanel)
  private
    FModel   : TRuleListModel;
    FExamples: TRuleExamples;
    FRow     : TRuleRow;
    FFilling : Boolean;
    FNeeded  : Integer;
    FTitle   : TLabel;
    FFields  : TScrollBox;
    FFixBox     : TCheckBox;
    FExtra   : TWinControl;
    FWhat    : TMemo;
    FCode    : TMemo;
    FEditors : TArray<TWinControl>;
    FOnEdited: TNotifyEvent;
    function NewMemo(pAlign: TAlign): TMemo;
    procedure BuildFields;
    procedure PlaceFields(pHeight: Integer);
    procedure FixClick(Sender: TObject);
    procedure FieldChanged(Sender: TObject);
    procedure ShowRule(pRule: Integer);
    procedure ShowGroup(pGroup: Integer);
  protected
    procedure Resize; override;
  public
    /// <summary>Creates the panel without a rule.</summary>
    /// <param name="pOwner">Owner of the panel.</param>
    /// <param name="pModel">Holds the rules and their values; must live longer than the panel.</param>
    constructor CreateFor(pOwner: TComponent; pModel: TRuleListModel);
    destructor Destroy; override;
    /// <summary>Shows a rule, or a group for the line of one.</summary>
    procedure ShowRow(const pRow: TRuleRow);
    /// <summary>Puts the values of the model into the fields again.</summary>
    procedure RefreshFields;
    /// <summary>The folder "rules" of the engine whose examples are shown.</summary>
    procedure UseRulesDir(const pDir: string);
    /// <summary>A row of controls that is shown with the rules of the category "naming"; its parent is Fields.</summary>
    property Extra: TWinControl read FExtra write FExtra;
    /// <summary>The panel with the fields.</summary>
    property Fields: TScrollBox read FFields;
    /// <summary>The field of each parameter of the shown rule, in the order of the catalog.</summary>
    property Editors: TArray<TWinControl> read FEditors;
    /// <summary>The field with the example.</summary>
    property Code: TMemo read FCode;
    /// <summary>The box "auto-fix" of the shown rule.</summary>
    property FixBox: TCheckBox read FFixBox;
    /// <summary>The user changed a value.</summary>
    property OnEdited: TNotifyEvent read FOnEdited write FOnEdited;
  end;

const
  /// <summary>The category whose rules share the prefixes and the casing of names.</summary>
  NAMING_CATEGORY = 'naming';

implementation

uses
  System.SysUtils,
  System.Math,
  System.UITypes,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Graphics,
  Vcl.Samples.Spin,
  DragLint.Plugin.WindowFit;

const
  DESIGN_PPI = 96;
  { pixels at 96 dpi }
  PAD_96     = 6;
  FIELD_96   = 22;
  FIELD_EXTRA = 8;
  SPIN_96    = 80;
  SPIN_EXTRA = 40;
  EXAMPLES_FILE = 'rule-examples.jsonl';

constructor TRuleDetails.CreateFor(pOwner: TComponent; pModel: TRuleListModel);
begin
  inherited Create(pOwner);
  FModel    := pModel;
  FExamples := TRuleExamples.Create;
  FRow.Group:= -1;
  FRow.Rule := -1;
  BevelOuter:= bvNone;
  ShowCaption:= False;
  FullRepaint:= False;
end;

destructor TRuleDetails.Destroy;
begin
  FExamples.Free;
  inherited Destroy;
end;

function TRuleDetails.NewMemo(pAlign: TAlign): TMemo;
begin
  Result:= TMemo.Create(Self);
  Result.Parent     := Self;
  Result.Align      := pAlign;
  Result.ReadOnly   := True;
  Result.BorderStyle:= bsNone;
  Result.ParentColor:= True;
  Result.ScrollBars := ssVertical;
  Result.AlignWithMargins:= True;
  Result.Margins.SetBounds(ScaleValue(PAD_96), ScaleValue(PAD_96) div 2, 0, 0);
end;

procedure TRuleDetails.BuildFields;
begin
  FTitle:= TLabel.Create(Self);
  FTitle.Parent     := Self;
  FTitle.Align      := alTop;
  FTitle.WordWrap   := True;
  FTitle.ShowAccelChar:= False;
  FTitle.Font.Style := [fsBold];
  FTitle.AlignWithMargins:= True;
  FTitle.Margins.SetBounds(ScaleValue(PAD_96), ScaleValue(PAD_96), ScaleValue(PAD_96), ScaleValue(PAD_96) div 2);

  FWhat:= NewMemo(alTop);
  FWhat.Top:= FTitle.Top + FTitle.Height + 1;
  FCode:= NewMemo(alClient);
  FCode.WordWrap  := False;
  FCode.ScrollBars:= ssBoth;

  FFields:= TScrollBox.Create(Self);
  FFields.Parent     := Self;
  FFields.Align      := alBottom;
  FFields.BorderStyle:= bsNone;
  FFields.HorzScrollBar.Visible:= False;
  FFixBox:= TCheckBox.Create(Self);
  FFixBox.Parent := FFields;
  FFixBox.Caption:= 'auto-fix';
  FFixBox.Hint   := 'The automatic correction of this rule may run';
  FFixBox.ShowHint:= True;
  FFixBox.OnClick:= FixClick;
end;

procedure TRuleDetails.UseRulesDir(const pDir: string);
begin
  FExamples.UseFile(if pDir = '' then '' else IncludeTrailingPathDelimiter(pDir) + EXAMPLES_FILE);
end;

procedure TRuleDetails.Resize;
const
  WHAT_PERCENT = 45;
  WHOLE = 100;
  LEAST_LINES  = 6; { of the two texts together; more fields than fit scroll }
begin
  inherited Resize;
  if FWhat = nil then Exit;
  FFields.Height:= Min(FNeeded, Max(LineHeight(Font), ClientHeight - FTitle.Height - LEAST_LINES * LineHeight(Font)));
  FWhat.Height:= Max(LineHeight(FWhat.Font) * 2, (ClientHeight - FTitle.Height - FFields.Height) * WHAT_PERCENT div WHOLE);
end;

procedure TRuleDetails.ShowRow(const pRow: TRuleRow);
begin
  FRow:= pRow;
  if FTitle = nil then BuildFields;
  var Quiet: Boolean:= HandleAllocated and Showing;
  if Quiet then SendMessage(Handle, WM_SETREDRAW, WPARAM(False), 0);
  FFilling:= True;
  try
    FFields.VertScrollBar.Position:= 0;
    for var Old: TComponent in FEditors do Old.Free;
    FEditors:= nil;
    for var I: Integer:= FFields.ControlCount - 1 downto 0 do
      if FFields.Controls[I] is TLabel then FFields.Controls[I].Free;
    if pRow.Rule >= 0 then ShowRule(pRow.Rule) else ShowGroup(pRow.Group);
  finally
    FFilling:= False;
    if Quiet then
    begin
      SendMessage(Handle, WM_SETREDRAW, WPARAM(True), 0);
      RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_ALLCHILDREN);
    end;
  end;
end;

procedure TRuleDetails.ShowGroup(pGroup: Integer);
begin
  FTitle.Caption:= if pGroup < 0 then '' else FModel.GroupName(pGroup);
  FWhat.Text:= if pGroup < 0 then '' else FModel.GroupText(pGroup) + '.' + sLineBreak + sLineBreak +
    'Space or the check box switches the shown rules of the group, Right and Left open and close it.';
  FCode.Text:= '';
  FFixBox.Visible:= False;
  var WithExtra: Boolean:= (FExtra <> nil) and (pGroup >= 0) and SameText(FModel.GroupId(pGroup), NAMING_CATEGORY);
  if FExtra <> nil then FExtra.Visible:= WithExtra;
  if WithExtra then FExtra.Top:= 0;
  PlaceFields(if WithExtra then FExtra.Height else 0);
end;

procedure TRuleDetails.ShowRule(pRule: Integer);
begin
  var Rule: TCatalogRule:= FModel.Rules[pRule];
  FTitle.Caption:= Rule.Id;
  var Text: string:= Rule.Title + '.' + sLineBreak + sLineBreak + 'Default: ' + (if Rule.DefaultEnabled then 'on' else 'off')
    + ', ' + Rule.DefaultSeverity + '.' + (if Rule.Fixable then ' It has an auto-fix.' else '');
  var Example: TRuleExample;
  var Both: string:= '';
  if FExamples.TryGet(Rule.Id, Example) then
  begin
    if Example.Why <> '' then Both:= Both + sLineBreak + sLineBreak + Example.Why;
    if Example.Wrong <> '' then Both:= '// reported' + sLineBreak + Example.Wrong;
    if Example.Right <> '' then Both:= Both + sLineBreak + sLineBreak + '// not reported' + sLineBreak + Example.Right;
  end;
  if Rule.DefaultReason <> '' then Both:= Both + sLineBreak + sLineBreak + Rule.DefaultReason;
  FWhat.Text:= Text;
  SetCodeFont(FCode.Font, ScaleValue(DESIGN_PPI)); { here and not at the start: only now the panel knows its resolution }
  FCode.Text:= Both.Trim.Replace(#13, '').Replace(#10, sLineBreak);

  var Pad: Integer:= ScaleValue(PAD_96);
  var RowH: Integer:= FitHeight(Self, FIELD_96, FIELD_EXTRA);
  var Y: Integer:= Pad;
  FFixBox.Visible:= Rule.Fixable;
  if Rule.Fixable then
  begin
    FFixBox.SetBounds(Pad, Y, FitWidth(FFixBox, [FFixBox.Caption], 0, CHECK_EXTRA), RowH);
    FFixBox.Checked:= FModel.AutoFix[pRule];
    Inc(Y, RowH + Pad);
  end;
  var Names: TArray<string>:= nil;
  for var S: Integer in FModel.SlotsOf(pRule) do Names:= Names + [FModel.Slot(S).Name + ':'];
  var NameW: Integer:= WidestText(Font, Names) + 2 * Pad;
  for var S: Integer in FModel.SlotsOf(pRule) do
  begin
    var Slot: TParamSlot:= FModel.Slot(S);
    var Name: TLabel:= TLabel.Create(Self);
    Name.Parent := FFields;
    Name.Caption:= Slot.Name + ':';
    Name.SetBounds(Pad, Y + (RowH - LineHeight(Font)) div 2, NameW - Pad, LineHeight(Font));
    var Field: TWinControl;
    if Slot.Kind = pkInt then
    begin
      var Spin: TSpinEdit:= TSpinEdit.Create(Self);
      Field:= Spin;
      Spin.Parent  := FFields;
      Spin.MaxValue:= MaxInt;
      Spin.MinValue:= 0;
      Spin.Text    := Slot.Text;
      Spin.OnChange:= FieldChanged;
      Spin.SetBounds(Pad + NameW, Y, FitWidth(Spin, ['99999'], SPIN_96, SPIN_EXTRA), RowH);
    end
    else
    begin
      var Edit: TEdit:= TEdit.Create(Self);
      Field:= Edit;
      Edit.Parent  := FFields;
      Edit.Text    := Slot.Text;
      Edit.TextHint:= Slot.Values.Replace(',', ' / ');
      Edit.Hint    := if Slot.Values = '' then '' else 'One of: ' + Slot.Values.Replace(',', ', ');
      Edit.ShowHint:= Slot.Values <> '';
      Edit.OnChange:= FieldChanged;
      Edit.SetBounds(Pad + NameW, Y, Max(ScaleValue(SPIN_96), FFields.ClientWidth - NameW - 2 * Pad), RowH);
      Edit.Anchors := [akLeft, akTop, akRight];
    end;
    Field.Tag:= S;
    Name.FocusControl:= Field;
    FEditors:= FEditors + [Field];
    Inc(Y, RowH + Pad);
  end;
  if FExtra <> nil then
  begin
    FExtra.Visible:= SameText(Rule.Category, NAMING_CATEGORY);
    FExtra.Top:= Y;
    if FExtra.Visible then Inc(Y, FExtra.Height + Pad);
  end;
  PlaceFields(if Y = Pad then 0 else Y);
end;

procedure TRuleDetails.PlaceFields(pHeight: Integer);
begin
  FNeeded:= pHeight;
  Resize;
end;

procedure TRuleDetails.RefreshFields;
begin
  if FTitle <> nil then ShowRow(FRow);
end;

procedure TRuleDetails.FixClick(Sender: TObject);
begin
  if FFilling or (FRow.Rule < 0) then Exit;
  FModel.AutoFix[FRow.Rule]:= FFixBox.Checked;
  if Assigned(FOnEdited) then FOnEdited(Self);
end;

procedure TRuleDetails.FieldChanged(Sender: TObject);
begin
  if FFilling then Exit;
  FModel.SlotText[TWinControl(Sender).Tag]:= if Sender is TSpinEdit then TSpinEdit(Sender).Text else TEdit(Sender).Text;
  if Assigned(FOnEdited) then FOnEdited(Self);
end;

end.
