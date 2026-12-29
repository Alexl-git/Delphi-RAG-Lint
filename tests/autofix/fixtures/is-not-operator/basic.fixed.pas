unit basic;

interface

implementation

type
  TPart = class
  end;
  TLines = class
  end;

function P(O: TObject): Boolean;
begin
  Result := (O is not TPart);
  Result := Result and (O is not TLines);
end;

end.
