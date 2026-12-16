unit DRagLint.Console.ParamForm;

/// <summary>The form of one command: its help text and one generated field per parameter.</summary>
/// <remarks>A frame of its own so that the "?" buttons (slice S2-C) change this unit only. It knows no verb: the
/// fields come from the TDLCommandForm it is given. A field that still shows the project bar's value follows it.</remarks>

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DRagLint.Console.Model;

type
  /// <summary>Help memo and generated fields.</summary>
  TDLParamForm = class(TFrame)
    memHelp: TMemo;
    sbxParams: TScrollBox;
  strict private
    FForm: TDLCommandForm;
    FActive: Boolean;
    FProject: string;
    FDb: string;
    FFields: TArray<TWinControl>;
    FDefaults: TArray<string>;
    FBuilding: Boolean;
    FOnChange: TNotifyEvent;
    procedure ClearFields;
    procedure AddField(pIndex: Integer; var pTop: Integer);
    function NewEditor(const pParam: TDLParam): TWinControl;
    function FieldValue(pIndex: Integer): string;
    procedure FieldChange(Sender: TObject);
    procedure PickClick(Sender: TObject);
  public
    /// <summary>Shows the help and the fields of a command; the previous fields go.</summary>
    /// <param name="pForm">The command.</param>
    /// <param name="pProject">The project bar's project: fills a needed --project.</param>
    /// <param name="pDb">The project bar's database: fills --db.</param>
    procedure ShowForm(const pForm: TDLCommandForm; const pProject, pDb: string);
    /// <summary>Gives the fields that still hold the project bar's old value the new one; typed values stay.</summary>
    /// <param name="pProject">The project bar's project.</param>
    /// <param name="pDb">The project bar's database.</param>
    procedure RefreshDefaults(const pProject, pDb: string);
    /// <summary>The argument string of the fields as they stand.</summary>
    /// <returns>Fixed words and given parameters, quoted; without 'drag-lint'. '' when no command is shown.</returns>
    function CommandArgs: string;
    /// <summary>True while a command's form is on screen.</summary>
    property Active: Boolean read FActive;
    /// <summary>Raised when the user changes a field.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  DRagLint.Console.Ui;

const
  FIELD_PREFIX = 'prm';
  ROW_HEIGHT = 28;
  ROW_TOP = 6;
  LABEL_LEFT = 8;
  LABEL_WIDTH = 190;
  LABEL_DROP = 4;
  FIELD_LEFT = 204;
  FIELD_MARGIN = 44;
  PICK_WIDTH = 28;
  PICK_GAP = 4;
  PICKED_KINDS = [pkFile, pkFolder, pkDb];

procedure TDLParamForm.ShowForm(const pForm: TDLCommandForm; const pProject, pDb: string);
var
  I, Top: Integer;
begin
  FForm := pForm;
  FActive := True;
  FProject := pProject;
  FDb := pDb;
  memHelp.Text := pForm.Title + sLineBreak + pForm.Help;
  FBuilding := True;
  sbxParams.DisableAlign;
  try
    ClearFields;
    sbxParams.VertScrollBar.Position := 0;
    Top := ScaleValue(ROW_TOP);
    SetLength(FFields, Length(FForm.Params));
    SetLength(FDefaults, Length(FFields));
    for I := 0 to High(FFields) do
      AddField(I, Top);
  finally
    sbxParams.EnableAlign;
    FBuilding := False;
  end;
end;

procedure TDLParamForm.ClearFields;
begin
  FFields := nil;
  FDefaults := nil;
  while sbxParams.ControlCount > 0 do
    sbxParams.Controls[0].Free;
end;

function TDLParamForm.NewEditor(const pParam: TDLParam): TWinControl;
begin
  case pParam.Kind of
    pkSwitch:
      begin
        Result := TCheckBox.Create(sbxParams);
        TCheckBox(Result).OnClick := FieldChange;
      end;
    pkEnum:
      begin
        Result := TComboBox.Create(sbxParams);
        Result.Parent := sbxParams;  // a combo box keeps its items only once it has a window
        TComboBox(Result).Style := csDropDownList;
        TComboBox(Result).Items.Add('');
        TComboBox(Result).Items.AddStrings(pParam.Choices);
        TComboBox(Result).OnChange := FieldChange;
      end;
  else
    Result := TEdit.Create(sbxParams);
    TEdit(Result).OnChange := FieldChange;
  end;
  Result.Parent := sbxParams;
end;

procedure TDLParamForm.AddField(pIndex: Integer; var pTop: Integer);
var
  P: TDLParam;
  Field: TWinControl;
  Caption: TLabel;
  Pick: TButton;
  Right: Integer;
begin
  P := FForm.Params[pIndex];
  Caption := TLabel.Create(sbxParams);
  Caption.Parent := sbxParams;
  Caption.AutoSize := False;
  Caption.EllipsisPosition := epEndEllipsis;
  Caption.ShowAccelChar := False;
  Caption.SetBounds(ScaleValue(LABEL_LEFT), pTop + ScaleValue(LABEL_DROP), ScaleValue(LABEL_WIDTH), Caption.Height);
  Caption.Caption := P.Caption;
  Field := NewEditor(P);
  Right := sbxParams.ClientWidth - ScaleValue(FIELD_MARGIN);
  Field.SetBounds(ScaleValue(FIELD_LEFT), pTop, Right - ScaleValue(FIELD_LEFT), Field.Height);
  Field.Anchors := [akLeft, akTop, akRight];
  Field.Hint := P.Arg + (if P.Repeatable then '  (several: separate with ;)' else '');
  Field.ShowHint := True;
  FFields[pIndex] := Field;
  MarkForTest(Field, FIELD_PREFIX + (if P.Flag <> '' then P.Flag else pIndex.ToString));
  if Field is TEdit then
  begin
    TEdit(Field).TextHint := P.Arg;
    FDefaults[pIndex] := DefaultValue(FForm, pIndex, FProject, FDb);
    TEdit(Field).Text := FDefaults[pIndex];
  end;
  if P.Kind in PICKED_KINDS then
  begin
    Pick := TButton.Create(sbxParams);  // dl:ok object-leak@f92e -- REVIEWED 2026-12-16 CONSOLE-S1: owned by sbxParams (component owner and parent); ClearFields frees it
    Pick.Parent := sbxParams;
    Pick.Caption := '...';
    Pick.Tag := pIndex;
    Pick.SetBounds(Right + ScaleValue(PICK_GAP), pTop, ScaleValue(PICK_WIDTH), Field.Height);
    Pick.Anchors := [akTop, akRight];
    Pick.OnClick := PickClick;
  end;
  Inc(pTop, ScaleValue(ROW_HEIGHT));
end;

procedure TDLParamForm.PickClick(Sender: TObject);
var
  Index: Integer;
  Path: string;
begin
  Index := TButton(Sender).Tag;  // dl:ok index-possibly-out-of-range@c407 -- REVIEWED 2026-12-16 CONSOLE-S1: the Tag AddField gave the button: an index of the fields on screen; both are rebuilt together
  if PickPath(Self, FieldValue(Index), FForm.Params[Index].Kind = pkFolder, Path) then
    TEdit(FFields[Index]).Text := Path;
end;

function TDLParamForm.FieldValue(pIndex: Integer): string;
var
  Field: TWinControl;
begin
  Field := FFields[pIndex];  // dl:ok index-possibly-out-of-range@1419 -- REVIEWED 2026-12-16 CONSOLE-S1: private helper; every caller loops over FFields or passes a button Tag set by AddField
  if Field is TCheckBox then
    Result := if TCheckBox(Field).Checked then '1' else ''
  else if Field is TComboBox then
    Result := TComboBox(Field).Text
  else
    Result := TEdit(Field).Text;
end;

{ A field that still shows the project bar's old value follows it; a value the user typed stays. }
procedure TDLParamForm.RefreshDefaults(const pProject, pDb: string);
var
  I: Integer;
  Value: string;
begin
  FProject := pProject;
  FDb := pDb;
  for I := 0 to High(FFields) do
  begin
    if (FFields[I] is not TEdit) or (TEdit(FFields[I]).Text <> FDefaults[I]) then
      Continue;
    Value := DefaultValue(FForm, I, FProject, FDb);
    if Value = FDefaults[I] then
      Continue;
    FDefaults[I] := Value;
    TEdit(FFields[I]).Text := Value;
  end;
end;

procedure TDLParamForm.FieldChange(Sender: TObject);
begin
  if (not FBuilding) and Assigned(FOnChange) then
    FOnChange(Self);
end;

function TDLParamForm.CommandArgs: string;
var
  I: Integer;
  Values: TArray<string>;
begin
  if not FActive then
    Exit('');
  SetLength(Values, Length(FFields));
  for I := 0 to High(Values) do
    Values[I] := FieldValue(I);
  Result := BuildArgs(FForm, Values);
end;

end.
