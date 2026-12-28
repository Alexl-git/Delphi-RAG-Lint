unit Lib.Odd;

interface

function Assigned(AValue: Pointer): Boolean;

implementation

function Assigned(AValue: Pointer): Boolean;
begin
  Result:= AValue <> nil;
end;

end.