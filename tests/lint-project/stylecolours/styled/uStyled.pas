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
    OkLine: TPanel;
    OkNoText: TPanel;
    HitBox: TPanel;
    OnBox: TCheckBox;
    OkWhite: TEdit;
  end;

implementation

{$R *.dfm}

end.
