unit uNewWay;

interface

function NewWay(A: Integer; O: TObject): Boolean;

implementation

function NewWay(A: Integer; O: TObject): Boolean;
begin
  Result := not (A in [1, 2]); // HIT nonminimal-bool
  if O is not TObject then Result := False;
end;

end.