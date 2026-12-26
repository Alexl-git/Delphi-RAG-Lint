unit uHelperSelf;

{ unrelated-class-cast: Self of a class helper is the helped object (PREC28-B). }

interface

type
  TNode = class
    Tag: Integer;
  end;
  TLeaf = class(TNode)
    Weight: Integer;
  end;
  TOther = class
    Mark: Integer;
  end;
  TNodeHelper = class helper for TNode
    function LeafWeight: Integer;
  end;

function MarkOf(ALeaf: TLeaf): Integer;

implementation

function TNodeHelper.LeafWeight: Integer;
begin
  Result := TLeaf(Self).Weight;
end;

function MarkOf(ALeaf: TLeaf): Integer;
begin
  Result := TOther(ALeaf).Mark; // HIT
end;

end.
