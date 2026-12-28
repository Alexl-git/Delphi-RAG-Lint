unit uRadios;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.ActnList;

type
  TRadios = class(TForm)
    HitEight: TRadioGroup;
    OkSeven: TRadioGroup;
    OkFilled: TRadioGroup;
    Alone: TGroupBox;
    HitOnly: TRadioButton;
    Pair: TGroupBox;
    OkFirst: TRadioButton;
    OkSecond: TRadioButton;
    procedure Fill;
  end;

var
  Radios: TRadios;

implementation

{$R *.dfm}

procedure TRadios.Fill;
begin
  OkFilled.Items.Clear;
end;

end.
