unit UbaGen;

{ READ169 UBA part 1: a library generic whose leaf has homonyms in other library units.
  System.Generics.Collections is the last used unit that declares TList, so L.Add(P) passes P by value. }

interface

procedure LibListLast;

implementation

uses
  System.Classes,
  Spring.Collections.Lists,
  System.Generics.Collections;

procedure LibListLast;
var
  L: TList<Integer>;
  P: Integer;
begin
  L := TList<Integer>.Create;
  L.Add(P);
  L.Free;
end;

end.