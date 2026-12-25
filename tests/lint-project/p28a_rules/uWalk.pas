unit uWalk;

interface

uses
  System.Generics.Collections;

procedure DropFirst(pItems: TList<Integer>; pValue: Integer);
procedure DropAll(pItems: TList<Integer>; pValue: Integer);

implementation

procedure DropFirst(pItems: TList<Integer>; pValue: Integer);
var
  I: Integer;
begin
  for I := 0 to pItems.Count - 1 do
    if pItems[I] = pValue then
    begin
      pItems.Delete(I);
      Break;
    end;
end;

procedure DropAll(pItems: TList<Integer>; pValue: Integer);
var
  I: Integer;
begin
  for I := 0 to pItems.Count - 1 do // HIT
    if pItems[I] = pValue then
      pItems.Delete(I);
end;

end.
