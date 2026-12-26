unit uAddress;

interface

type
  PNode = ^TNode;
  TNode = record
    Next: PNode;
  end;

function EmptyText: PChar;
function FirstOf(pNode: PNode): PNode;
function Broken: PNode;

implementation

function EmptyText: PChar;
const
  NullChar: Char = #0;
begin
  Result := @NullChar;
end;

function FirstOf(pNode: PNode): PNode;
var
  Head: TNode;
begin
  Result := @Head;
  Result^.Next := pNode;
  Result := Head.Next;
end;

function Broken: PNode;
var
  Node: TNode;
begin
  Node.Next := nil;
  Result := @Node; // HIT
end;

end.
