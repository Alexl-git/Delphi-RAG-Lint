unit uNumDomain;

interface

implementation

uses
  System.SysUtils, System.Math;

const
  cNeg = -2.5;
  cTwo = 2;

type
  TCurve = class
    function Sqrt(X: Double): Double;
    function Use: Double;
  end;

procedure Bad(P: Double);
var
  X, Y: Double;
begin
  Y := Ln(0);                   { ln-bad }
  Y := Y + System.Ln(-1);       { qualified-bad }
  Y := Y + Log10(0.0);          { log10-bad }
  Y := Y + ArcSin(cTwo);        { named-bad }
  Y := Y + ArcCos(-1.5);        { arccos-bad }
  Y := Y + System.Math.Log2(cNeg); { log2-bad }
  Y := Y + LogN(1, P);          { logn-bad }
  Y := Y + Power(-2, 0.5);      { power-bad }
  Y := Y + ArcCosh(0.5);        { arccosh-bad }
  X := 0;
  Y := Y + Ln(X);               { proven-bad }
  X := 4;
  if P > 1 then X := -4
  else X := -4;
  Y := Y + Log2(X);             { both-ways-bad }
  Writeln(Y);
end;

procedure Good(P: Double);
var
  X, Y: Double;
  I: Integer;
begin
  Y := Ln(1) + Log10(0.5) + ArcSin(1) + ArcCos(-1) + Power(-2, 2) + LogN(2, 8);
  Y := Y + Ln(P);
  X := 0;
  if P > 1 then X := 4;
  Y := Y + Ln(X);               { on one path only }
  X := 0;
  if X > 0 then Y := Y + Ln(X); { tested }
  X := 0;
  Val('3', X, I);
  Y := Y + Ln(X);               { written by the call }
  X := 0;
  for I := 1 to 3 do
  begin
    X := X + 1;
    Y := Y + Ln(X);             { changes in the loop }
  end;
  Writeln(Y);
end;

function TCurve.Sqrt(X: Double): Double;
begin
  Result := X;
end;

function TCurve.Use: Double;
begin
  Result := Sqrt(-1);           { the method of this unit }
end;

end.