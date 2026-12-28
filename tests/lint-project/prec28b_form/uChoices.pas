unit uChoices;

{ unconnected-control: check boxes that a loop over Controls[] reaches, an edit bound to an up-down (PREC28-B). }

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, Vcl.ComCtrls;

type
  TfrmChoices = class(TForm)
    grpKinds: TGroupBox;
    chkFirst: TCheckBox;
    chkSecond: TCheckBox;
    edtCount: TEdit;
    udCount: TUpDown;
    edtForgotten: TEdit; // HIT
    cbIdle: TComboBox; // HIT
    rbLate: TRadioButton;
    procedure ShowCaption(Sender: TObject);
  public
    function CheckedKinds: Integer;
  end;

implementation

{$R *.dfm}

function TfrmChoices.CheckedKinds: Integer;
var
  Index: Integer;
begin
  Result := udCount.Position;
  for Index := 0 to grpKinds.ControlCount - 1 do
    if grpKinds.Controls[Index] is TCheckBox then
      if TCheckBox(grpKinds.Controls[Index]).Checked then
        Inc(Result);
end;

{ Asks the class of the sender: that reaches no control the form forgot to wire. }
procedure TfrmChoices.ShowCaption(Sender: TObject);
var
  Item: TControl;
begin
  if Sender is TComboBox then
    Caption := TComboBox(Sender).Text;
  Item := grpKinds.Controls[0];
  if Item is TRadioButton then
    TRadioButton(Item).Checked := True;
end;

end.
