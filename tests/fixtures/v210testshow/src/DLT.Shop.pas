unit DLT.Shop;

interface

type
  TShop = class
  public
    function Total(pQty, pPrice: Integer): Integer;
    function Refund(pQty, pPrice: Integer): Integer;
  end;

implementation

function TShop.Total(pQty, pPrice: Integer): Integer;
begin
  Result:= pQty * pPrice;
  if pQty > 10 then
    Result:= Result - 5;
end;

function TShop.Refund(pQty, pPrice: Integer): Integer;
begin
  Result:= pQty * pPrice;
  if Result > 100 then
    Result:= 100;
  if pQty < 0 then
    Result:= 0;
end;

end.
