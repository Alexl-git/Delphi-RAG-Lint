unit System.Generics.Collections;

interface

type
  TEnumerable<T> = class
  end;

  TList<T> = class(TEnumerable<T>)
  public
    function Add(const Value: T): NativeInt;
  end;

implementation

function TList<T>.Add(const Value: T): NativeInt;
begin
  Result := 0;
end;

end.