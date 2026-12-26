unit uBounds;

interface

type
  PNode = ^TNode;
  TNode = record
    Count: Integer;
    Child: array[0..9] of Integer;
  end;

procedure Queues(pNode: PNode);
procedure Shrinks(pCount: Integer);

implementation

procedure Take(pItem: PInteger);
begin
  Writeln(pItem^);
end;

procedure Queues(pNode: PNode);
var
  I: Integer;
begin
  for I := 0 to pNode^.Count - 1 do
    Take(@(pNode^.Child[I]));
end;

procedure Shrinks(pCount: Integer);
var
  I: Integer;
begin
  for I := 0 to pCount do // HIT
  begin
    Writeln(I);
    pCount := pCount - 1;
  end;
end;

end.
