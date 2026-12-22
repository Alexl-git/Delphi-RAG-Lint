unit ForReversed;

interface

procedure Probe(const pList: TArray<Integer>; pCount, pLo, pHi: Integer);

implementation

type
  TBag = class
    Count: Integer;
    function Item(pIdx: Integer): Integer;
  end;

function TBag.Item(pIdx: Integer): Integer;
begin
  Result := pIdx;
end;

procedure Probe(const pList: TArray<Integer>; pCount, pLo, pHi: Integer);
var
  I: Integer;
  Bag: TBag;
begin
  Bag := TBag.Create;
  for I := Bag.Count - 1 to 0 do // FIRE
    Bag.Item(I);
  for I := High(pList) to 0 do // FIRE
    pCount := pList[I];
  for I := Length(pList) - 1 to 0 do // FIRE
    pCount := pList[I];
  for I := 10 to 1 do // FIRE
    pCount := I;
  for I := 3 to 0 do // FIRE
    pCount := I;
  for I := Bag.Count - 1 downto 0 do
    Bag.Item(I);
  for I := High(pList) downto 0 do
    pCount := pList[I];
  for I := 0 to Bag.Count - 1 do
    Bag.Item(I);
  for I := 0 to High(pList) do
    pCount := pList[I];
  for I := pLo to pHi do
    pCount := I;
  for I := 1 to 10 do
    pCount := I;
  for I := 10 to 10 do
    pCount := I;
  for I := 0 to 0 do
    pCount := I;
  for I := High(pList) to High(pList) do
    pCount := I;
  for I := 10 downto 1 do
    pCount := I;
  Bag.Free;
end;

end.
