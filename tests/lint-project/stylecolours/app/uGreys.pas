unit uGreys;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TGreyForm = class(TForm)
    OkWhiteList: TComboBox;
    HitWhite: TEdit;
    HitBlack: TLabel;
    ErrorLabel: TLabel;
    OkNote: TEdit;
    OkLine: TPanel;
    OkRedLabel: TLabel;
  end;

implementation

{$R *.dfm}

end.
