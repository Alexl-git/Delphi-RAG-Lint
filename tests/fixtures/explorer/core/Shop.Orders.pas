unit Shop.Orders;

interface

uses
  Shop.Types, Shop.Stock, Shop.Prices;

type
  TOrderBook = class;

  /// <summary>Holds the open orders and <script>alert(1)</script> as text.</summary>
  TOrderBook = class
  private
    FStock: TStockList;
  public
    /// <summary>Makes an empty book.</summary>
    constructor Create(pStock: TStockList);
    /// <summary>Adds one order.</summary>
    function Add(pPieces: TPieces): Boolean;
  end;

implementation

constructor TOrderBook.Create(pStock: TStockList);
begin
  inherited Create;
  FStock:= pStock;
end;

function TOrderBook.Add(pPieces: TPieces): Boolean;
begin
  Result:= False;
  if pPieces <= 0 then
    Exit;
  if FStock.Pieces < pPieces then
    Exit;
  if PriceOf(pPieces) > 1000 then
    Exit;
  FStock.Take(pPieces);
  Result:= True;
end;

end.
