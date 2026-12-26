unit uFloatEq;

interface

type
  TAcc = class
  private
    FDefaultRate: Double;
  public
    procedure Loop;
    function CompareBalance(A, B: Double): Boolean;
    function IsStd(AQty, APrice: Double): Boolean;
    function Flat(DX, DY: Double): Boolean;
  end;
implementation
procedure TAcc.Loop;
var X: Double;
begin
  X := 0;
  while X <> 1.0 do // HIT float-equality-comparison
    X := X + 0.1;
  X := 1.0;
end;
function TAcc.CompareBalance(A, B: Double): Boolean;
begin
  Result := A = B;
end;
function TAcc.IsStd(AQty, APrice: Double): Boolean;
begin
  Result := AQty * APrice = FDefaultRate * 3.3;
  Result := AQty * 1.1 = APrice * FDefaultRate;
  Result := Result and (AQty / APrice = FDefaultRate + 0.1);
end;
function TAcc.Flat(DX, DY: Double): Boolean;
var Slope: Double;
begin
  Slope := -1;
  if DX > 0 then Slope := DY / DX;
  Result := Slope = -1; // HIT float-equality-comparison
end;

end.
