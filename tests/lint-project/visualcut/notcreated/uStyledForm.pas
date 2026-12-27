unit uStyledForm;

interface

uses
  Vcl.Controls, Vcl.Forms, cxLabel;

type
  TStyledForm = class(TForm)
    HitDefaultStyle: TcxLabel;
    HitEmptyController: TcxLabel;
    OkOwnController: TcxLabel;
    OkOwnFont: TcxLabel;
    NoFont: TcxEditStyleController;
    Small: TcxEditStyleController;
  end;

var
  StyledForm: TStyledForm;

implementation

{$R *.dfm}

end.
