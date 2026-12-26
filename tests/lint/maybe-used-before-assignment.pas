unit maybeusedbeforeassignment;
interface
implementation
function Rate(ALevel: Integer): Integer;
var Value: Integer;
begin
  if ALevel > 3 then Value := 10;
  Result := Value * 2;
end;
function Both(ALevel: Integer): Integer;
var Value: Integer;
begin
  if ALevel > 3 then Value := 10 else Value := 1;
  Result := Value * 2;
end;
function Never(ALevel: Integer): Integer;
var Value: Integer;
begin
  Result := ALevel * Value;
end;
end.