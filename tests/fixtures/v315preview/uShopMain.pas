unit uShopMain;

interface

uses
  System.Classes, Vcl.Forms, Vcl.DBCtrls, cxGrid, cxGridDBTableView, FireDAC.Comp.Client, iORDERS;

type
  TShopMain = class(TForm)
    edTitle: TDBEdit;
    edCustomerTitle: TDBEdit;
    edMystery: TDBEdit;
    grOrders: TcxGrid;
    tvOrders: TcxGridDBTableView;
    tvOrdersTITLE: TcxGridDBColumn;
    tvOrdersQTY: TcxGridDBColumn;
  public
    function TitleByName: string;
    procedure TitleByField;
    function TitleOf(pQuery: TFDQuery): string;
    function AnyField(const pName: string): string;
    procedure LoadTitles(pQuery: TFDQuery);
    procedure LoadBoth(pQuery: TFDQuery);
    procedure AddOrder(pQuery: TFDQuery);
    procedure ShowOrder(const pOrder: ImcORDERS);
    function FindTitle: Boolean;
  end;

var
  ShopMain: TShopMain;

implementation

uses
  uShopData;

{$R *.dfm}

function TShopMain.TitleByName: string;
begin
  Result := ShopData.qryOrders.FieldByName('TITLE').AsString;
end;

procedure TShopMain.TitleByField;
begin
  ShopData.qryOrdersTITLE.AsString := 'new';
end;

function TShopMain.TitleOf(pQuery: TFDQuery): string;
begin
  Result := pQuery.FieldByName('TITLE').AsString;
end;

function TShopMain.AnyField(const pName: string): string;
begin
  Result := ShopData.qryOrders.FieldByName(pName).AsString;
end;

procedure TShopMain.LoadTitles(pQuery: TFDQuery);
begin
  pQuery.SQL.Text := 'SELECT TITLE FROM ORDERS WHERE QTY > 1';
end;

procedure TShopMain.LoadBoth(pQuery: TFDQuery);
begin
  pQuery.SQL.Text := 'SELECT O.QTY, C.NAME AS TITLE FROM ORDERS O ' +
    'JOIN CUSTOMERS C ON C.ID = O.CUSTOMER';
end;

procedure TShopMain.AddOrder(pQuery: TFDQuery);
begin
  pQuery.SQL.Text := 'INSERT INTO ORDERS (ID, TITLE) VALUES (:ID, :TITLE)';
end;

procedure TShopMain.ShowOrder(const pOrder: ImcORDERS);
begin
  Caption := pOrder.TITLE;
end;

function TShopMain.FindTitle: Boolean;
begin
  Result := ShopData.qryOrders.Locate('TITLE', 'x', []);
end;

end.
