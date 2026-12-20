unit Shop.Main;

interface

uses
  System.Classes, Vcl.Forms, Shop.Orders, Shop.Stock;

type
  /// <summary>The main window: stock and orders.</summary>
  TMainForm = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    FStock: TStockList;
    FOrders: TOrderBook;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

procedure TMainForm.FormCreate(Sender: TObject);
begin
  FStock:= TStockList.Create;
  FOrders:= TOrderBook.Create(FStock);
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  FOrders.Free;
  FStock.Free;
end;

procedure TMainForm.FormShow(Sender: TObject);
begin
  FOrders.Add(1);
end;

end.
