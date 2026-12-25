unit System.Generics.Collections;

{ the container of the RTL, cut down to the members the fixture reads }

interface

type
  TList<T> = class
  private
    FCount: NativeInt;
  public
    function IndexOf(const Value: T): NativeInt;
    property Count: NativeInt read FCount;
  end;

implementation

function TList<T>.IndexOf(const Value: T): NativeInt;
begin
  Result:= -1;
end;

end.
