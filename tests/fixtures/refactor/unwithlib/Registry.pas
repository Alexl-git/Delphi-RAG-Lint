unit Registry;

interface

uses
  System.Classes;

function KnownKinds: TStringList;

implementation

var
  GKinds: TStringList;

function KnownKinds: TStringList;
begin
  Result:= GKinds;
end;

initialization
  GKinds:= TStringList.Create;
  GKinds.Add('circle');
  GKinds.Add('square');
  GKinds.Add('triangle');

finalization
  GKinds.Free;

end.
