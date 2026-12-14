unit System.Generics.Collections;

interface

type
  TArray<T> = array of T;

  TPair<K, V> = record
    Key: K;
    Value: V;
  end;

  TEnumerator<T> = class
  private
    function GetCurrent: T;
  public
    function MoveNext: Boolean;
    property Current: T read GetCurrent;
  end;

  TList<T> = class
  private
    FItems: TArray<T>;
    function GetItem(Index: Integer): T;
  public
    function GetEnumerator: TEnumerator<T>;
    function First: T;
    function ToArray: TArray<T>;
    property List: TArray<T> read FItems;
    property Items[Index: Integer]: T read GetItem; default;
  end;

  TDictionary<K, V> = class
  private
    function GetItem(const Key: K): V;
  public
    function GetEnumerator: TEnumerator<TPair<K, V>>;
    property Items[const Key: K]: V read GetItem; default;
  end;

implementation

function TEnumerator<T>.GetCurrent: T;
begin
  Result := Default(T);
end;

function TEnumerator<T>.MoveNext: Boolean;
begin
  Result := False;
end;

function TList<T>.GetItem(Index: Integer): T;
begin
  Result := FItems[Index];
end;

function TList<T>.GetEnumerator: TEnumerator<T>;
begin
  Result := nil;
end;

function TList<T>.First: T;
begin
  Result := FItems[0];
end;

function TList<T>.ToArray: TArray<T>;
begin
  Result := FItems;
end;

function TDictionary<K, V>.GetItem(const Key: K): V;
begin
  Result := Default(V);
end;

function TDictionary<K, V>.GetEnumerator: TEnumerator<TPair<K, V>>;
begin
  Result := nil;
end;

end.
