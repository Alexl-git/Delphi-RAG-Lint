unit Fixture;

interface

procedure Run;

implementation

procedure Margins(A, B: Boolean; W: Integer);
var
  X: Integer;
begin
  X:= 1;
  if A then begin
    if B then
      X:= X + W;
  end;
(*
  a comment between the two statements
*)
  X:= X - 1;
  if A then begin
    if B then
      X:= X * 2;
  end;
{ one that ends
  on the next line, else it is none }
  Writeln(X);
  case W of
    7:
      if A then begin
        if B then
          X:= X + 3;
      end
    { the else after this comment
      belongs to the case }
    else
      X:= 0;
  end;
  Writeln(X);
end;

procedure Run;
begin
  Margins(True, True, 7);
  Margins(True, False, 7);
  Margins(False, True, 7);
end;

end.