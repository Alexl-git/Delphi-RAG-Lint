unit uProps;

interface

type
  TProps = class
  public
    function Insert(pIndex: Integer; const pName, pValue: string): Integer; overload;
    function Insert(pIndex: Integer; const pName: string; pValue: Boolean): Integer; overload;
  end;

procedure Prefix(const pName: string);

implementation

function TProps.Insert(pIndex: Integer; const pName, pValue: string): Integer;
begin
  Result := pIndex + Length(pName) + Length(pValue);
end;

function TProps.Insert(pIndex: Integer; const pName: string; pValue: Boolean): Integer;
begin
  if pValue then
    Result := Insert(pIndex, pName, '1')
  else
    Result := Insert(pIndex, pName, '0');
end;

procedure Prefix(const pName: string);
begin
  Insert('x', pName, 1); // HIT
end;

end.
