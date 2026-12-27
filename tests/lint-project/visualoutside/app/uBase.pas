unit uBase;

{ Reported here, not in the heir. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.DBCGrids;

type
  TBaseForm = class(TForm)
    HitInBase: TButton;
    InBase: TButton;
  end;

var
  BaseForm: TBaseForm;

implementation

{$R *.dfm}


end.
