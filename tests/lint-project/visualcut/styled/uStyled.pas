unit uStyled;

interface

uses
  Vcl.Controls, Vcl.Forms, cxLabel;

type
  TStyledForm = class(TForm)
    OkStyled: TcxLabel;
    HitOwnStyle: TcxLabel;
    DefaultStyle: TcxDefaultEditStyleController;
  end;

var
  StyledForm: TStyledForm;

implementation

{$R *.dfm}

end.
