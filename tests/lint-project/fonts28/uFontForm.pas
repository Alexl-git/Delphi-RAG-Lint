unit uFontForm;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TFontForm = class(TForm)
    lblBase: TLabel;
    lblNew: TLabel;
    lblNewAgain: TLabel;
    lblCloud: TLabel;
    lblPack: TLabel;
    lblOwn: TLabel;
    lblSystem: TLabel;
    lblChecked: TLabel;
  end;

var
  FontForm: TFontForm;

implementation

{$R *.dfm}

end.
