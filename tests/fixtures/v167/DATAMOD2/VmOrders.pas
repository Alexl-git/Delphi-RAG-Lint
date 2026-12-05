unit VmOrders;

{ DATAMOD-2 fixture: a ViewModel with no .dfm that owns its datasets as class fields (the ORM3 shape).
  datamodule report reads it from code instead of refusing it. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrdersViewModel = class
  private
    FMemOrders: TFDMemTable;
    FDsOrders: TDataSource;
    FMemSpare: TFDMemTable;
  public
    constructor Create;
    procedure Load;
  end;

implementation

constructor TOrdersViewModel.Create;
begin
  inherited Create;
  FMemOrders:= TFDMemTable.Create(nil);
  FDsOrders:= TDataSource.Create(nil);
  FDsOrders.DataSet:= FMemOrders;
end;

procedure TOrdersViewModel.Load;
begin
  FMemOrders.Open;
end;

end.
