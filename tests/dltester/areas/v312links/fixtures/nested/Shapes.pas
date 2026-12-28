unit Shapes;

interface

type
  ICounted = interface
    function CountOf: Integer;
  end;

  TNode = class
    Wrong: Integer;
  end;

  TMoves<T> = record
  public type
    PItem = ^TItem;
    TItem = record
      Next: PItem;
      Key: T;
      procedure Turn;
    end;
  end;

implementation

procedure TMoves<T>.TItem.Turn;
begin
end;

end.