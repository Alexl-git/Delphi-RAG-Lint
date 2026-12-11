unit LibMath;
interface
type
  TCalc = class
  public
    function Power(A, B: Double): Double;
  end;
  TPowRec = record
    power: Integer;
  end;
function Power(const Base, Exponent: Double): Double;
implementation
function TCalc.Power(A, B: Double): Double;
begin
  Result := A;
end;
function Power(const Base, Exponent: Double): Double;
begin
  Result := Base;
end;
end.