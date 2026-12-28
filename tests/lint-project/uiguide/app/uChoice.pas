unit uChoice;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TChoice = class(TForm)
    HitGroup: TRadioGroup;
    OkGroup: TRadioGroup;
    OkCode: TRadioGroup;
    Box: TGroupBox;
    HitUp: TRadioButton;
    OkDown: TRadioButton;
    Box2: TGroupBox;
    OkUp: TRadioButton;
    OkDown2: TRadioButton;
    procedure FormCreate(Sender: TObject);
  end;

var
  Choice: TChoice;

implementation

{$R *.dfm}

procedure TChoice.FormCreate(Sender: TObject);
begin
  OkCode.ItemIndex:= 1;
end;

end.
