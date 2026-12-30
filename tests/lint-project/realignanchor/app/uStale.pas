unit uStale;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, cxLabel;

type
  TStaleForm = class(TForm)
    S1: TPanel;
    HitStale: TcxLabel;
    EdStale: TEdit;
    S2: TPanel;
    GoodStale: TcxLabel;
    EdGood: TEdit;
  end;

var
  StaleForm: TStaleForm;

implementation

{$R *.dfm}

end.
