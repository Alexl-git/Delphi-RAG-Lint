unit uTwice; // HIT duplicate-unit-on-search-path :uTwice.pas -- the files have the same unit name

interface

function Total(const AItems: array of Integer; ALimit: Integer): Integer;

implementation

function Total(const AItems: array of Integer; ALimit: Integer): Integer; // OK duplicate-code
var
  I, Best, Sum: Integer;
begin
  Best := 0;
  Sum := 0;
  for I := Low(AItems) to High(AItems) do
  begin
    if AItems[I] > ALimit then Continue;
    if AItems[I] > Best then Best := AItems[I];
    Sum := Sum + AItems[I] * 2;
    if Sum > 1000 then Sum := Sum - Best;
    if Sum < 0 then Break;
    if Odd(Sum) then Inc(Sum, Best) else Dec(Sum, 3);
    while Sum > ALimit * 4 do
    begin
      Dec(Sum, ALimit);
      if (Sum mod 7 = 0) and (Best > 5) then Inc(Best, 2);
    end;
    repeat
      Inc(Sum, 11);
      Best := Best - Sum div 3;
    until (Best < 0) or (Sum > 500);
  end;
  Result := Sum + Best;
end;

end.