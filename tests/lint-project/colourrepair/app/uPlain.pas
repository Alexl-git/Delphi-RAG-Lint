unit uPlain;

interface

uses
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TPlainForm = class(TForm)
    FixLabel: TLabel;
    FixEdit: TEdit;
    FixNumber: TEdit;
    FixFace: TPanel;
  end;

var
  PlainForm: TPlainForm;

implementation

{$R *.dfm}


end.
