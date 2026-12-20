unit uNumXor;

interface

implementation

procedure Powers(Flags, N: Integer);
var
  V: Integer;
begin
  V := 2 xor 8;                 { two-bad }
  V := V + 10 xor 3;            { the left operand is V + 10 }
  V := V + (10 xor 3);          { ten-bad }
  V := V + (2 xor 1);           { one-bad }
  V := V + (Flags xor 2);
  V := V + (2 xor N);
  V := V + ($2 xor $8);         { a bit mask }
  V := V + (3 xor 8);
  V := V + (2 shl 8);
  Writeln(V);
end;

end.