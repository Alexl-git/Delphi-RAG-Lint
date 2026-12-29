unit System.Generics.Collections;

interface

type
  TDictionary<K, V> = class
  private
    FCount: Integer;
  public
    procedure Add(const Key: K; const Value: V);
    function ContainsKey(const Key: K): Boolean;
    function TryGetValue(const Key: K; out Value: V): Boolean;
  end;

implementation

procedure TDictionary<K, V>.Add(const Key: K; const Value: V);
begin
  FCount := FCount + 1;
end;

function TDictionary<K, V>.ContainsKey(const Key: K): Boolean;
begin
  Result := FCount > 0;
end;

function TDictionary<K, V>.TryGetValue(const Key: K; out Value: V): Boolean;
begin
  Value := Default(V);
  Result := FCount > 0;
end;

end.