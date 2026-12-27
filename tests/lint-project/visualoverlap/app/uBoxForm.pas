unit uBoxForm;

interface

uses
  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TBoxForm = class(TForm)
    Upper: TButton;
    HitStrip: TEdit;
    Touched: TButton;
    OkTwoPixels: TEdit;
    DeepOne: TMemo;
    OkDeep: TMemo;
    OkNearDeep: TEdit;
    Tall: TEdit;
    HitUnderTall: TEdit;
    Check: TCheckBox;
    HitByText: TEdit;
    Checked: TCheckBox;
    OkByEmptyPart: TEdit;
    HitSame: TMemo;
    Same: TMemo;
    HitHidden: TButton;
    Cover: TPanel;
    BackPanel: TPanel;
    OkOnPanel: TButton;
    HitHasInside: TMemo;
    Inside: TButton;
    OkSwitched: TMemo;
    Alternative: TMemo;
    HitTextGone: TLabel;
    OverText: TEdit;
    Frame: TBevel;
    OkInBevel: TButton;
    HitTwice: TMemo;
    TwiceOne: TMemo;
    OkDockedOne: TPanel;
    OkDockedTwo: TPanel;
    procedure Arrange;
  end;

implementation

{$R *.dfm}

procedure TBoxForm.Arrange;
begin
  Alternative.Hide;
end;

end.
