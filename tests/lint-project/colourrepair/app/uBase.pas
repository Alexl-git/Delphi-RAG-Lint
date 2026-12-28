unit uBase;

interface

uses
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TBaseForm = class(TForm)
    StayPanel: TPanel;
    FixBase: TEdit;
  end;

var
  BaseForm: TBaseForm;

implementation

{$R *.dfm}


end.
