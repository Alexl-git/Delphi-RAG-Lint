unit uIfThen;

interface

uses
  System.StrUtils, System.Math, System.Classes;

function Names(pItem: TComponent; pCount, pSum: Integer; const pList: TArray<Integer>): string;

implementation

function LoadText(pIndex: Integer): string;
begin
  Result := Chr(pIndex);
end;

function Names(pItem: TComponent; pCount, pSum: Integer; const pList: TArray<Integer>): string;
begin
  Result := IfThen(pCount > 1, pItem.Name, 'one');
  Result := Result + IfThen(pCount > 1, 'Load text(1)', 'none');
  Result := Result + IfThen(pCount > 1, LoadText(1), 'none'); // HIT
  Result := Result + IfThen(pCount > 1, 'none', LoadText(2)); // HIT
  Result := Result + IfThen(pCount > 1, LoadText(3), LoadText(4)); // HIT
  Result := Result + IfThen(pCount > 1, LoadText(5)); // HIT
  Result := Result + IfThen(Assigned(pItem), pItem.Name, ''); // HIT
  Result := Result + IfThen(pItem <> nil, pItem.Name); // HIT
  if IfThen(pCount <> 0, pSum div pCount, 0) > 2 then // HIT
    Exit;
  if IfThen(Length(pList) > 0, pList[0], 0) > 2 then // HIT
    Exit;
  if IfThen(pCount = 0, 0, pSum div pCount) > 2 then // HIT
    Exit;
  Result := Result + IfThen(pItem = nil, '', pItem.Name); // HIT
  if IfThen(0 = pCount, 0, pSum div pCount) > 2 then // HIT
    Exit;
  if IfThen(0 <> pCount, pSum mod pCount, 0) > 2 then // HIT
    Exit;
  if IfThen(pCount <= 0, 0, pSum div pCount) > 2 then // HIT
    Exit;
  if IfThen(Length(pList) = 0, 0, pList[0]) > 2 then // HIT
    Exit;
  Result := Result + IfThen(nil = pItem, '', pItem.Name); // HIT
  Result := Result + IfThen(nil <> pItem, pItem.Name, ''); // HIT
  Result := Result + IfThen(not Assigned(pItem), '', pItem.Name); // HIT
  Result := Result + IfThen(pItem = nil, 'none', 'one');
  if IfThen(pCount = 1, 0, pSum div pCount) > 2 then
    Exit;
  if IfThen(1 = pCount, 0, pSum div pCount) > 2 then
    Exit;
  if IfThen(pCount = 0, 0, pSum div 2) > 2 then
    Exit;
  if IfThen(pCount > 0, pCount, pSum) > 2 then
    Exit;
end;

end.
