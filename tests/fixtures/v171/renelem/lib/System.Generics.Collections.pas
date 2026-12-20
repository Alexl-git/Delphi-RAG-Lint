unit System.Generics.Collections;
interface
type
  TEnumerable<T> = class abstract
  end;
  TList<T> = class(TEnumerable<T>)
  private
    function GetItem(Index: Integer): T;
    procedure SetItem(Index: Integer; const Value: T);
  public
    property Count: Integer read GetCount;
    property Items[Index: Integer]: T read GetItem write SetItem; default;
    property List: TArray<T> read FItems;
  end;
  TObjectList<T: class> = class(TList<T>)
  end;
  TDictionary<K,V> = class(TEnumerable<V>)
  private
    function GetItem(const Key: K): V;
  public
    property Items[const Key: K]: V read GetItem; default;
  end;
implementation
end.