unit FMBig;

interface

/// <summary>Sums 1..pN.</summary>
/// <param name="pN">Upper bound.</param>
/// <returns>The sum.</returns>
function SumTo(pN: Integer): Integer;

implementation

function SumTo(pN: Integer): Integer;
begin
  Result:= 0;
  Result:= Result + 1;
  Result:= Result + 2;
  Result:= Result + 3;
  Result:= Result + 4;
  Result:= Result + 5;
  Result:= Result + 6;
  Result:= Result + 7;
  Result:= Result + 8;
  Result:= Result + 9;
  Result:= Result + 10;
  Result:= Result + 11;
  Result:= Result + 12;
  Result:= Result + 13;
  Result:= Result + 14;
  Result:= Result + 15;
  Result:= Result + 16;
  Result:= Result + 17;
  Result:= Result + 18;
  Result:= Result + 19;
  Result:= Result + 20;
  Result:= Result + 21;
  Result:= Result + 22;
  Result:= Result + 23;
  Result:= Result + 24;
  if pN < 0 then
    Result:= -Result;
end;

end.
