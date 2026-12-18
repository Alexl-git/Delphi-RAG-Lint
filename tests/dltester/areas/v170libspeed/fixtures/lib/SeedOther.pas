unit SeedOther;

{ v170 LIBSPEED fixture: a library unit the copied unit uses; never copied itself (no conditional). }

interface

type
  TSeedOther = class
  public
    FCount: Integer;
    function Twist(A: Integer): Integer;
  end;

function MakeOther: TSeedOther;
function ScaleOf(A: Integer): Integer;

implementation

function ScaleOf(A: Integer): Integer;
begin
  Result:= A * 3;
end;

function TSeedOther.Twist(A: Integer): Integer;
begin
  Result:= A + FCount;
end;

function MakeOther: TSeedOther;
begin
  Result:= TSeedOther.Create;
end;

end.