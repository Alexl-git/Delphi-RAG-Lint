unit uInput;

interface

uses
  System.Classes, System.SysUtils, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Menus;

type
  TInputForm = class(TForm)
    CountEdit: TEdit;
    DigitsEdit: TEdit;
    KeysEdit: TEdit;
    TriedEdit: TEdit;
    ShownEdit: TEdit;
    NameList: TListBox;
    OtherList: TListBox;
    PathLabel: TLabel;
    PlainLabel: TLabel;
    DoButton: TButton;
    SafeButton: TButton;
    procedure KeysEditKeyPress(Sender: TObject; var Key: Char);
    procedure NameListClick(Sender: TObject);
    procedure DoButtonClick(Sender: TObject);
    procedure SafeButtonClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    FFileName: string;
    FCount: Integer;
    FAmount: Double;
  end;

implementation

resourcestring
  SLogFileName = 'Log file';

{$R *.dfm}

procedure TInputForm.KeysEditKeyPress(Sender: TObject; var Key: Char);
begin
end;

procedure TInputForm.NameListClick(Sender: TObject);
begin
  PlainLabel.Caption := NameList.Items[NameList.ItemIndex];
end;

procedure TInputForm.DoButtonClick(Sender: TObject);
begin
  FCount := StrToInt(CountEdit.Text);
  if FCount = 0 then
    PlainLabel.Caption := 'none'
  else
    FCount := StrToInt(CountEdit.Text);
  PathLabel.Caption := 'busy';
  FCount := StrToInt(CountEdit.Text); // hit input-text-not-checked
  FCount := StrToInt(DigitsEdit.Text);
  FCount := StrToInt(KeysEdit.Text);
  FCount := StrToInt(ShownEdit.Text);
  PlainLabel.Caption := NameList.Items[NameList.ItemIndex]; // hit item-index-not-checked
  OtherList.Items.Delete(OtherList.ItemIndex); // hit item-index-not-checked
end;

procedure TInputForm.SafeButtonClick(Sender: TObject);
begin
  try
    FCount := StrToInt(TriedEdit.Text);
    FAmount := StrToFloat(Trim(TriedEdit.Text));
  except
    on EConvertError do
      FCount := 0;
  end;
  if OtherList.ItemIndex >= 0 then
    PlainLabel.Caption := OtherList.Items[OtherList.ItemIndex];
end;

procedure TInputForm.FormShow(Sender: TObject);
var
  Item: TMenuItem;
begin
  PathLabel.Caption := ExtractFileName(FFileName); // hit ampersand-in-caption
  PlainLabel.Caption := ExtractFileName(FFileName);
  PathLabel.Caption := StringReplace(FFileName, '&', '&&', [rfReplaceAll]);
  PathLabel.Caption := LoadResString(@SLogFileName);
  PlainLabel.Caption := FloatToStr(FAmount); // hit locale-sensitive-conversion
  Item := TMenuItem.Create(Self);
  Item.Caption := FFileName; // hit ampersand-in-caption
  PathLabel.Caption := FormatDateTime('mm/dd/yyyy', Now); // hit date-order-fixed-on-screen
  PathLabel.Caption := FormatDateTime('yyyy-mm-dd', Now);
  PathLabel.Caption := FormatDateTime('hh:nn', Now);
  FFileName := FormatDateTime('mm-dd-yyyy', Now);
end;

end.
