// unsafe-typecast-without-is: 1
unit Main;

{ Fetch overwrites the variable and never reads it, so the cast of Fill checks nothing; the cast in RadiusOf is the control. }

interface

type
  TShape = class
  end;

  TCircle = class(TShape)
    Radius: Double;
  end;

procedure Fetch(out pCircle: TCircle);
function Fill: TShape;
function RadiusOf(pShape: TShape): Double;

implementation

procedure Fetch(out pCircle: TCircle);
begin
  pCircle:= TCircle.Create;
end;

function Fill: TShape;
var
  Shape: TShape;
begin
  Fetch(TCircle(Shape));
  Result:= Shape;
end;

function RadiusOf(pShape: TShape): Double;
begin
  Result:= TCircle(pShape).Radius;
end;

end.
