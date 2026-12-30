unit EfInitKnown;

interface

function KnownCount: Integer;

implementation

uses
  EfInitList;

var
  GKnown: TNames;

function KnownCount: Integer;
begin
  Result:= GKnown.Count;
end;

initialization
  GKnown:= TNames.Create;
  GKnown.Add;
  RegisterName;  // defer_known
end.
