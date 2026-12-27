unit uRefuse;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.DBCtrls, Vcl.DBCGrids, cxLabel;

type
  TRefuseForm = class(TForm)
    HitUnknown: TLabel;
    Thing: TMyThing;
  end;

var
  RefuseForm: TRefuseForm;

implementation

{$R *.dfm}

end.
