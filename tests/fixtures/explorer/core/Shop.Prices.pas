unit Shop.Prices;

{ Prices and discounts. The list was first kept in C:\Shop\prices.txt. }

interface

uses
  Shop.Types;

function PriceOf(pPieces: TPieces): Integer;

implementation

function PriceOf(pPieces: TPieces): Integer;
begin
  Result:= pPieces * 3;
end;

end.
