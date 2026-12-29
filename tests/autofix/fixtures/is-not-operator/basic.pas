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
  Result := not (O is TPart);
  Result := Result and not (O is TLines);
end;

end.
