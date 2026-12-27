unit uBase;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TBaseForm = class(TForm)
    HitInBase: TLabel;
    HitInHeir: TLabel;
    HitGrown: TLabel;
  end;

var
  BaseForm: TBaseForm;

implementation

{$R *.dfm}

end.
