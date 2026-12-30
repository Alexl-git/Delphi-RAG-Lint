unit EfInitUnknown;

interface

function UnknownCount: Integer;

implementation

uses
  EfInitList;

var
  GUnknown: TNames;

function UnknownCount: Integer;
begin
  Result:= GUnknown.Count;
end;

initialization
  GUnknown:= TNames.Create;
  GUnknown.Add;
  RegisterThing(1);  // defer_unknown
end.
