unit EfInitUnknown;

interface

function UnknownCount: Integer;

implementation

uses
  EfInitList;

var
  GOwn: TNames;

function UnknownCount: Integer;
begin
  Result:= GOwn.Count;
end;

initialization
  GOwn:= TNames.Create;
  GOwn.Add;
  RegisterThing(1);  // defer_unknown
end.
