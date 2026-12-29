unit uStore;

interface

uses
  System.Classes, Data.DB;

type
  TStoreData = class(TDataModule)
    AskedTable: TDataSet;
    LeftTable: TDataSet;
  public
    procedure Mark;
  end;

var
  StoreData: TStoreData;

implementation

{$R *.dfm}

const
  Parts: array[0..0] of string = ('AskedTable');

procedure TStoreData.Mark;
begin
  FindComponent(Parts[0]).Tag:= 1;
end;

end.
