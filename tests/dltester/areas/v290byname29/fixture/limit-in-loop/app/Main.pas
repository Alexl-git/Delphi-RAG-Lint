// effect-free-in-loop-invariant: 1
unit Main;

{ LimitFor is the function of this unit; an interface of the stranger has a method of that name. }

interface

function CountLong(const pLengths: array of Integer; pLevel: Integer): Integer;

implementation

function LimitFor(pLevel: Integer): Integer;
var
  I: Integer;
begin
  Result:= 1;
  for I:= 1 to pLevel do
    Result:= Result * 2;
end;

function CountLong(const pLengths: array of Integer; pLevel: Integer): Integer;
var
  I: Integer;
begin
  Result:= 0;
  for I:= Low(pLengths) to High(pLengths) do
    if pLengths[I] > LimitFor(pLevel) then
      Inc(Result);
end;

end.
