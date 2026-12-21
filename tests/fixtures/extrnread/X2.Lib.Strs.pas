unit X2.Lib.Strs;

interface

function X2Cmp(A, B: Integer): Integer;

implementation

function X2Cmp(A, B: Integer): Integer;
begin
  Result:= A - B;
end;

end.
