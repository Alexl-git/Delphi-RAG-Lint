unit EfInitKnown;

interface

function KnownCount: Integer;

implementation

uses
  EfInitList;

var
  GOwn: TNames;

function KnownCount: Integer;
begin
  Result:= GOwn.Count;
end;

initialization
  GOwn:= TNames.Create;
  GOwn.Add;
  RegisterName;  // defer_known
end.
