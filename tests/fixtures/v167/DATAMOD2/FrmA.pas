unit FrmA;

{ DATAMOD-2 fixture form. }

interface

uses
  Vcl.Forms, Data.DB, FireDAC.Comp.Client, DmSmall, VmOrders;

type
  TFrmA = class(TForm)
    conMain: TFDConnection;
    dsShared: TDataSource;
    dsPair: TDataSource;
  public
    procedure Go;
  end;

var
  FrmA: TFrmA;

implementation

{$R *.dfm}

procedure TFrmA.Go;
begin
  dmSmall.qryCode.Open;
  with dmSmall do qryWith.Open;
  TOrdersViewModel.Create.Free;
end;

end.
