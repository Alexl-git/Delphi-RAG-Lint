unit FrmOther;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TfrmOther = class(TForm)
    qryCust: TFDQuery;
    dsLocal: TDataSource;
  end;

var
  frmOther: TfrmOther;

implementation

{$R *.dfm}

end.
