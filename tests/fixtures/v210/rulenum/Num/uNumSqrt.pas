unit uNumSqrt;

interface

implementation

procedure Root;
var
  I: Integer;
  Y: Double;
begin
  Y := Sqrt(-1);                { sqrt-bad }
  Y := Y + Sqrt(0) + Sqrt(2);
  for I := 0 to 3 do
    Y := Y + Ln(I);             { the loop variable changes }
  Writeln(Y);
end;

end.