unit V167FpF3ManualRounding;

{ FP-F3 (1.67): Floor(X + 0.5) is half-up rounding that is right for negative X too, and Trunc / Int of a sum whose other
  operand is provably non-negative (Abs / Sqr / Sqrt / Length, optionally times a numeric literal) cannot misround a
  negative value (MEASURE-ON: 2/2 FP, floor(abs(x) * 16.0 + 0.5)). }

interface

implementation

uses
  System.Math;

function F(X: Double; const S: string): Integer;
begin
  Result := Floor(Abs(X) * 16.0 + 0.5);
  Result := Floor(X + 0.5);
  Result := Trunc(Abs(X) * 16.0 + 0.5);
  Result := Trunc(0.5 + Abs(X));
  Result := Trunc(Int(Sqr(X) + 0.5));
  Result := Trunc(Length(S) * 2 + 0.5);
  Result := Trunc(Abs(X) - 3 + 0.5);
  Result := Trunc(Abs(X) * X + 0.5);
  Result := Trunc(X * 16.0 + 0.5);
end;

end.
