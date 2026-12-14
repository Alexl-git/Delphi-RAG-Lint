unit Spring.Collections;

interface

type
  IList<T> = interface
    function GetItem(Index: Integer): T;
    property Items[Index: Integer]: T read GetItem; default;
  end;

implementation

end.
