unit Coll;
interface
type
  TArray = class
    class procedure Sort<T>(const pValues: TArray<T>);
  end;
  TProbe = class
  end;
  TIndexed<TInfo: class;
    TOptions: record> = class
    FInfo: TInfo;
  end;
  TIndexed = class
  end;
  TComparer<T {: record}> = class
    function Compare(const pLeft, pRight: T): Integer;
  end;
  TPair<K {first, the key},
    V // second, the value
    > = class
  end;
implementation
class procedure TArray.Sort<T>(const pValues: TArray<T>);
begin
end;
function TComparer<T {: record}>.Compare(const pLeft, pRight: T): Integer;
begin
  Result := 0;
end;
end.
