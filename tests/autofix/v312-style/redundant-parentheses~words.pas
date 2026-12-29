unit Fixture;

interface

procedure Run;

implementation

type
  TSmall = set of Byte;

procedure Words(A, B: Boolean; I, J: Integer; S: TSmall);
var
  R: Boolean;
  N: Integer;
begin
  R:= not(A);
  Write(R);
  R:= B and(A);
  Write(R);
  R:= (B)or A;
  Write(R);
  R:= B xor(A)and(B);
  Write(R);
  R:= I in(S);
  Write(R);
  N:= I div(J)+ I mod(J);
  Write(N);
  if(A)then Write(1)
  else if(B)then Write(2);
  while(A)do Break;
  repeat Inc(N) until(A)or(N > 20);
  R:= not (A) and (B);
  R:= not(R);
  Writeln(N, R);
end;

procedure Run;
begin
  Words(True, False, 7, 2, [7]);
  Words(False, True, 9, 4, [7]);
end;

end.
