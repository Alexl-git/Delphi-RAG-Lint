unit uCompare;

interface

type
  TPrice = record
    Net, Vat: Double;
  end;

function ComparePrices(const A, B: TPrice): Boolean;
function CompareOrder(const A, B: Double): Integer;

implementation

function ComparePrices(const A, B: TPrice): Boolean;
begin
  Result:= False;
  if A.Net * A.Vat > 0 then
    if A.Net = B.Net then // HIT float-equality-comparison
      Result:= True;
end;

function CompareOrder(const A, B: Double): Integer;
begin
  if A = B then // OK float-equality-comparison
    Result:= 0
  else if A < B then
    Result:= -1
  else
    Result:= 1;
end;

end.
