unit System.Generics.Collections;

interface

type
  TList<T> = class
  private
    FItems: array of T;
    function GetItem(Index: Integer): T;
  public
    function First: T;
    property Items[Index: Integer]: T read GetItem; default;
  end;

  TObjectList<T: class> = class(TList<T>)
  public
    OwnsObjects: Boolean;
  end;

implementation

function TList<T>.GetItem(Index: Integer): T;
begin
  Result := FItems[Index];
end;

function TList<T>.First: T;
begin
  Result := FItems[0];
end;

end.
