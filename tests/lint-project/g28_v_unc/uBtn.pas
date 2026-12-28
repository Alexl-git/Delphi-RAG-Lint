unit uBtn;
interface
uses System.Classes, Vcl.Forms, Vcl.StdCtrls;
type
  TFBtn = class(TForm)
    btnSave: TButton; // HIT command-does-nothing
    btnOther: TButton;
    chkFast: TCheckBox; // OK unconnected-control
    rbLate: TRadioButton; // OK unconnected-control
    procedure btnOtherClick(Sender: TObject);
  private
    procedure Lock;
    function Count: Integer;
    procedure Wire;
  end;
implementation
{$R *.dfm}
procedure TFBtn.btnOtherClick(Sender: TObject);
begin
end;
procedure TFBtn.Lock;
var I: Integer;
begin
  for I := 0 to ComponentCount - 1 do
    if Components[I] is TButton then
      TButton(Components[I]).Enabled := False;
end;
function TFBtn.Count: Integer;
var I: Integer;
begin
  Result := 0;
  for I := 0 to ComponentCount - 1 do
    if (Components[I] is TCheckBox) and TCheckBox(Components[I]).Checked then
      Inc(Result);
end;
procedure TFBtn.Wire;
var I: Integer;
begin
  for I := 0 to ComponentCount - 1 do
    if Components[I] is TRadioButton then
    begin
      TRadioButton(Components[I]).Enabled := True;
      TRadioButton(Components[I]).OnClick := btnOtherClick;
    end;
end;
end.