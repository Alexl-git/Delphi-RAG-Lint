unit Ei2Geo;

interface

type
  TPoint2 = record
    X, Y: Integer;
  end;

function Pt(pX, pY: Integer): TPoint2;

implementation

function Pt(pX, pY: Integer): TPoint2;
begin
  Result.X:= pX;
  Result.Y:= pY;
end;

end.
