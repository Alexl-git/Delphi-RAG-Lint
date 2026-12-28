unit uStyled;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TStyledForm = class(TForm)
    HitPanel: TPanel;
    HitLabel: TLabel;
    HitNoFont: TEdit;
    OkMemo: TMemo;
    OkNone: TPanel;
    LostColour: TEdit;
    OkWhite: TEdit;
  end;

implementation

{$R *.dfm}

end.
