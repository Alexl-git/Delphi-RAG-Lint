unit DragLint.Plugin.PreviewChange;

{ 2.14, lane PREVIEW315: "Preview a Change of a Field": which field changes and how, the arguments of `repo preview-change`, and the
  page it writes. Nothing here runs the engine.

  Code-built, no .dfm (see FieldSelectDialog): every measure goes through ScaleValue. The theme is passed in, so the tests build the
  form without RAD Studio. }

interface

uses
  System.Classes,
  System.UITypes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DragLint.Plugin.FieldSelectDialog;

const
  /// <summary>The sub-verb.</summary>
  SUB_PREVIEW_CHANGE = 'preview-change';

type
  /// <summary>The change the user asks about.</summary>
  TPreviewRequest = record
    /// <summary>TABLE.FIELD.</summary>
    Field: string;
    /// <summary>Row of the box "Change", from 0; the order of PreviewWords.</summary>
    Kind: Integer;
    /// <summary>The new value; '' takes a caption, a format or a CHECK away.</summary>
    Value: string;
    /// <summary>Connection string of the database; '' = the database is not asked.</summary>
    Connection: string;
    /// <summary>What is missing or wrong, for the status line; '' = the preview can be made.</summary>
    /// <returns>One sentence.</returns>
    function Problem: string;
    /// <summary>The arguments of the run.</summary>
    /// <param name="pPage">The page to write.</param>
    /// <returns>For the command line behind `repo preview-change`, quoted.</returns>
    function Args(const pPage: string): string;
  end;

  /// <summary>The dialog.</summary>
  /// <remarks>Main thread only.</remarks>
  TPreviewChangeForm = class(TForm)
  strict private
    FFieldEdit: TEdit;
    FKindBox: TComboBox;
    FValueBox: TComboBox;
    FConnectionEdit: TEdit;
    FStatus: TLabel;
    FShowButton: TButton;
    function AddLabel(const pText: string; pRow: Integer): TLabel;
    procedure Place(pControl: TWinControl; const pLabel: string; pRow: Integer);
    function AddButton(const pCaption: string; pRight: Integer; pResult: TModalResult): TButton;
    procedure KindChanged(pSender: TObject);
    procedure ValueChanged(pSender: TObject);
  public
    /// <summary>Builds the form.</summary>
    /// <param name="pLast">What was asked before; shown again.</param>
    /// <param name="pPpi">PPI to build for; 0 = that of the screen.</param>
    constructor CreateFor(const pLast: TPreviewRequest; pPpi: Integer);
    /// <summary>What is entered now.</summary>
    /// <returns>Without blanks at the ends.</returns>
    function Request: TPreviewRequest;
    /// <summary>TABLE.FIELD.</summary>
    property FieldEdit: TEdit read FFieldEdit;
    /// <summary>What changes.</summary>
    property KindBox: TComboBox read FKindBox;
    /// <summary>The new value; offers yes and no for NOT NULL.</summary>
    property ValueBox: TComboBox read FValueBox;
    /// <summary>The connection string, not readable.</summary>
    property ConnectionEdit: TEdit read FConnectionEdit;
    /// <summary>Enabled when the preview can be made.</summary>
    property ShowButton: TButton read FShowButton;
    /// <summary>What is missing.</summary>
    property Status: TLabel read FStatus;
  end;

/// <summary>The words of --change, in the order of the box.</summary>
/// <returns>`caption` first.</returns>
function PreviewWords: TArray<string>;

/// <summary>Where the page of a field goes.</summary>
/// <param name="pProject">The project file.</param>
/// <param name="pField">TABLE.FIELD.</param>
/// <returns>A file in the temp folder; the same one for the same project and field.</returns>
function PreviewPagePath(const pProject, pField: string): string;

/// <summary>Asks for the change.</summary>
/// <param name="pTheme">Theme of the IDE.</param>
/// <param name="pRequest">In: what was asked before. Out: complete when the result is True.</param>
/// <returns>False = the user cancelled.</returns>
/// <remarks>Modal. Main thread only.</remarks>
function AskPreviewChange(pTheme: TFsTheme; var pRequest: TPreviewRequest): Boolean;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DragLint.Plugin.CmdQuote;

type
  TPreviewRow = (prwCaption, prwWidth, prwFormat, prwType, prwNotNull, prwCheck, prwRename);

const
  ROW_WORDS: array[TPreviewRow] of string = ('caption', 'width', 'format', 'type', 'not-null', 'check', 'rename');
  ROW_CAPTIONS: array[TPreviewRow] of string = ('Caption', 'Display width', 'Display format', 'Type', 'NOT NULL', 'CHECK', 'Name');
  ROWS_WITHOUT_VALUE = [prwCaption, prwFormat, prwCheck];
  FIELD_PARTS = 2;
  DIALOG_CAPTION = 'Preview a Change of a Field';
  READY = 'Nothing is written: this shows what the change touches.';
  FORM_WIDTH = 520;
  FORM_HEIGHT = 226;
  MARGIN = 12;
  ROW_HEIGHT = 32;
  LABEL_WIDTH = 150;
  LABEL_DROP = 4;
  BUTTON_WIDTH = 100;
  BUTTON_HEIGHT = 26;
  LINE_FIELD = 0;
  LINE_KIND = 1;
  LINE_VALUE = 2;
  LINE_CONNECTION = 3;
  LINE_STATUS = 4;

function PreviewWords: TArray<string>;
begin
  Result:= nil;
  for var Word: string in ROW_WORDS do Result:= Result + [Word];
end;

function PreviewPagePath(const pProject, pField: string): string;
begin
  Result:= TPath.Combine(TPath.GetTempPath, Format('drag-lint-charts\preview-%.8x.html', [THashFNV1a32.GetHashValue((pProject + #10 + pField).ToLower)]));
end;

{ ---- the request ---- }

function TPreviewRequest.Problem: string;
begin
  var Parts: TArray<string>:= Field.Split(['.']);
  if (Length(Parts) <> FIELD_PARTS) or (Parts[0].Trim = '') or (Parts[1].Trim = '') then Exit('Enter the field as TABLE.FIELD.');
  if (Kind < 0) or (Kind > Ord(High(TPreviewRow))) then Exit('Choose what changes.');
  var Row: TPreviewRow:= TPreviewRow(Kind);
  if (Value = '') and not (Row in ROWS_WITHOUT_VALUE) then Exit('Enter the new value.');
  if (Row = prwNotNull) and not SameText(Value, 'yes') and not SameText(Value, 'no') then Exit('NOT NULL is yes or no.');
  if (Row = prwWidth) and (StrToIntDef(Value, 0) <= 0) then Exit('The width is a number.');
  Result:= '';
end;

function TPreviewRequest.Args(const pPage: string): string;
begin
  Result:= '--field ' + QuoteCmdArgAlways(Field) + ' --change ' + QuoteCmdArgAlways(ROW_WORDS[TPreviewRow(Kind)] + '=' + Value) + ' --html --output ' + QuoteCmdArgAlways(pPage);
  if Connection <> '' then Result:= Result + ' --connection ' + QuoteCmdArgAlways(Connection);
end;

{ ---- the dialog ---- }

constructor TPreviewChangeForm.CreateFor(const pLast: TPreviewRequest; pPpi: Integer);
begin
  inherited CreateScaledNew(nil, pPpi);
  Caption:= DIALOG_CAPTION;
  BorderStyle:= bsSizeable;
  BorderIcons:= [biSystemMenu];
  Position:= poScreenCenter;
  ClientWidth:= ScaleValue(FORM_WIDTH);
  ClientHeight:= ScaleValue(FORM_HEIGHT);
  Constraints.MinWidth:= Width;
  Constraints.MinHeight:= Height;
  Constraints.MaxHeight:= Height;
  FFieldEdit:= TEdit.Create(Self);
  Place(FFieldEdit, 'Field (TABLE.FIELD):', LINE_FIELD);
  FKindBox:= TComboBox.Create(Self);
  Place(FKindBox, 'What changes:', LINE_KIND);
  FKindBox.Style:= csDropDownList;
  for var RowCaption: string in ROW_CAPTIONS do FKindBox.Items.Add(RowCaption);
  FValueBox:= TComboBox.Create(Self);
  Place(FValueBox, 'New value:', LINE_VALUE);
  FConnectionEdit:= TEdit.Create(Self);
  Place(FConnectionEdit, 'Connection (optional):', LINE_CONNECTION);
  FConnectionEdit.PasswordChar:= '*';
  FConnectionEdit.TextHint:= 'Firebird connection string; adds the database';
  FStatus:= AddLabel(READY, LINE_STATUS);
  var Cancel: TButton:= AddButton('Cancel', ClientWidth - ScaleValue(MARGIN), mrCancel);
  Cancel.Cancel:= True;
  FShowButton:= AddButton('Show', Cancel.Left - ScaleValue(MARGIN), mrOk);
  FShowButton.Default:= True;
  FFieldEdit.Text:= pLast.Field;
  FKindBox.ItemIndex:= pLast.Kind;
  KindChanged(nil);
  FValueBox.Text:= pLast.Value;
  FFieldEdit.OnChange:= ValueChanged;
  FKindBox.OnChange:= KindChanged;
  FValueBox.OnChange:= ValueChanged;
  ValueChanged(nil);
end;

function TPreviewChangeForm.AddLabel(const pText: string; pRow: Integer): TLabel;
begin
  Result:= TLabel.Create(Self);
  Result.Parent:= Self;
  Result.ShowAccelChar:= False;
  Result.Caption:= pText;
  Result.Left:= ScaleValue(MARGIN);
  Result.Top:= ScaleValue(MARGIN + pRow * ROW_HEIGHT + LABEL_DROP);
end;

procedure TPreviewChangeForm.Place(pControl: TWinControl; const pLabel: string; pRow: Integer);
begin
  AddLabel(pLabel, pRow);
  pControl.Parent:= Self;
  pControl.SetBounds(ScaleValue(MARGIN + LABEL_WIDTH), ScaleValue(MARGIN + pRow * ROW_HEIGHT), ClientWidth - ScaleValue(LABEL_WIDTH + MARGIN + MARGIN), pControl.Height);
  pControl.Anchors:= [akLeft, akTop, akRight];
end;

function TPreviewChangeForm.AddButton(const pCaption: string; pRight: Integer; pResult: TModalResult): TButton;
begin
  Result:= TButton.Create(Self);
  Result.Parent:= Self;
  Result.Caption:= pCaption;
  Result.ModalResult:= pResult;
  Result.SetBounds(pRight - ScaleValue(BUTTON_WIDTH), ClientHeight - ScaleValue(BUTTON_HEIGHT + MARGIN), ScaleValue(BUTTON_WIDTH), ScaleValue(BUTTON_HEIGHT));
  Result.Anchors:= [akTop, akRight];
end;

{ The old value belongs to the old kind and goes. }
procedure TPreviewChangeForm.KindChanged(pSender: TObject);
begin
  FValueBox.Items.Clear;
  FValueBox.Text:= '';
  if FKindBox.ItemIndex = Ord(prwNotNull) then
  begin
    FValueBox.Items.Add('yes');
    FValueBox.Items.Add('no');
  end;
  ValueChanged(nil);
end;

procedure TPreviewChangeForm.ValueChanged(pSender: TObject);
begin
  var Problem: string:= Request.Problem;
  FStatus.Caption:= if Problem = '' then READY else Problem;
  FShowButton.Enabled:= Problem = '';
end;

function TPreviewChangeForm.Request: TPreviewRequest;
begin
  Result.Field:= string(FFieldEdit.Text).Trim;
  Result.Kind:= FKindBox.ItemIndex;
  Result.Value:= string(FValueBox.Text).Trim;
  Result.Connection:= string(FConnectionEdit.Text).Trim;
end;

function AskPreviewChange(pTheme: TFsTheme; var pRequest: TPreviewRequest): Boolean;
begin
  var Form: TPreviewChangeForm:= TPreviewChangeForm.CreateFor(pRequest, 0);
  try
    if Assigned(pTheme) then pTheme(Form, TPreviewChangeForm);
    Result:= Form.ShowModal = mrOk;
    if Result then pRequest:= Form.Request;
  finally
    Form.Free;
  end;
end;

end.
