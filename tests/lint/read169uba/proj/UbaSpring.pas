unit UbaSpring;

{ READ169 UBA part 1 order control: Spring.Collections.Lists is used last, so its TList wins; its Add
  takes an out parameter, so P is assigned by the call and nothing is read before assignment. }

interface

function SpringListLast: Integer;

implementation

uses
  System.Generics.Collections,
  Spring.Collections.Lists;

function SpringListLast: Integer;
var
  L: TList<Integer>;
  P: Integer;
begin
  L := TList<Integer>.Create;
  L.Add(P);
  Result := P;
  L.Free;
end;

end.