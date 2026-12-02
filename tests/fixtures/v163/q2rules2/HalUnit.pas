unit HalUnit;

{ v163 Q2RULES2 G-53 fixture: two routines whose Halstead counts are worked out by hand in
  tests\autotest\run_v163_q2rules2.ps1. }

interface

function Add(A, B: Integer): Integer;
function Twice(X: Integer): Integer;

implementation

function Add(A, B: Integer): Integer;
begin
  Result:= A + B;
end;

function Twice(X: Integer): Integer;
begin
  if X > 0 then
    Result:= X * 2
  else
    Result:= 0;
end;

end.