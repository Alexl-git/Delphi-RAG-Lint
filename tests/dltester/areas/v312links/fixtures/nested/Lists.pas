unit Lists;

interface

uses
  Shapes;

type
  ICounted = Shapes.ICounted;

  ICounted<T> = interface
    function FirstOf: T;
  end;

  TWalk<T> = class
  public type
    PNode = ^TNode;
    TNode = record
      Left: PNode;
      Value: T;
      function LeftMost: PNode;
    end;
  end;

  TOther<K, V> = class
  public type
    PNode = ^TNode;
    TNode = record
      Value: V;
    end;
  end;

  TList<T> = class
  strict private type
    PNode = TWalk<T>.PNode;
    TItem = TMoves<T>.TItem;
    PItem = ^TItem;
  strict private
    fRoot: PNode;
  public
    procedure Run(aPlace: Pointer; const aThis: ICounted; aItem: PItem);
  end;

implementation

function TWalk<T>.TNode.LeftMost: PNode;
begin
  Result:= Left;
end;

procedure TList<T>.Run(aPlace: Pointer; const aThis: ICounted; aItem: PItem);
var
  Node: PNode;
begin
  Node:= fRoot.LeftMost;
  Node.Value:= Default(T);
  PNode(aPlace).LeftMost;
  aItem.Turn;
  PItem(aPlace).Turn;
  ICounted(aThis).CountOf;
  ICounted<T>(aThis).FirstOf;
  PNode(aPlace).Wrong;
end;

end.