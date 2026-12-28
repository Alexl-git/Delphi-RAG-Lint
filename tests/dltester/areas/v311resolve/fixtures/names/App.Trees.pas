unit App.Trees;

interface

type
  TNode = class
    class function Make: TNode;
  end;

implementation

class function TNode.Make: TNode;
begin
  Result:= nil;
end;

end.
