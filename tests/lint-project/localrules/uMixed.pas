unit uMixed;

interface

function Mixed(A, B, C: Boolean; N, M: Integer): Boolean;

implementation

function Mixed(A, B, C: Boolean; N, M: Integer): Boolean;
begin
  Result:= A or B and C; // HIT
  if (N = 1) and (M = 2) or C then Result:= False; // HIT
  if (A or (N > 3) and B) and C then Result:= True; // HIT
  while Result and (A or B and C) do Result:= False; // HIT
  Result:= A or (B and C);
  Result:= (A or B) and C;
  Result:= Result or A or B or C;
  N:= N and 255 or M; { bits, not conditions }
  M:= N or M and not 7;
  if (N or M and 1) = 0 then Result:= A;
end;

end.
