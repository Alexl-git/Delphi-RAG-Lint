unit CausFail;

{ Synthetic fixture: a form whose grid column colREASON shows CAUSFAIL.REASON (the feeds-from target). }

interface

uses
  Classes, Forms, cxGridDBTableView, FireDAC.Comp.Client;

type
  TfrmCausFail = class(TForm)
    qryCausFail: TFDQuery;
    tvCausFail: TcxGridDBTableView;
    colREASON: TcxGridDBColumn;
  end;

implementation

{$R *.dfm}

end.
