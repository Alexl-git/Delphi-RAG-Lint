unit uParens;

{ redundant-parentheses: a comment after the bracket is no term (PREC28-B). }

interface

function InGroup(A, B, C: Boolean): Boolean;
function Single(A, B: Boolean): Boolean;

implementation

function InGroup(A, B, C: Boolean): Boolean;
begin
  Result:= ({ either of them } A or B) and C;
  if (
    // the first case
    B or C) and A then Result:= False;
end;

function Single(A, B: Boolean): Boolean;
begin
  Result:= ({ alone } A) and B; // HIT
  if (B) then Result:= False; // HIT
end;

end.
