unit RmuCtl;

interface

function Twice(pX: Integer): Integer;

implementation

function Twice(pX: Integer): Integer;
begin
  Result:= pX * 2;   // dl:ok bare-except@1b3f -- no except here
end;

end.
