unit Fixture;

interface

procedure Run;

implementation

uses
  System.Generics.Collections;

procedure A(L: TList<Integer>);
var
  I, K: Integer;
begin
  for I in L do
    if I = 2 then
      L.Remove(I);
  Writeln(L.Count);
  for K := L.Count - 1 downto 0 do if L[K] = 3 then
      L.Delete(K);
  Writeln(L.Count);
end;

procedure Run;
var
  L: TList<Integer>;
begin
  L:= TList<Integer>.Create;
  try
    L.AddRange([1, 2, 4]);
    A(L);
  finally
    L.Free;
  end;
end;

end.
