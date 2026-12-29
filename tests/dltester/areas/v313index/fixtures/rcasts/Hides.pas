unit Hides;

interface

function SmallInt(AValue: Int64): Integer;

implementation

function SmallInt(AValue: Int64): Integer;
begin
  Result := Integer(AValue);
end;

end.