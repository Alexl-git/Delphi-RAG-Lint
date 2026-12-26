unit uWithSlot;

{ used-before-assignment: with on an element of a local array of records writes into the local (PREC28-B). }

interface

type
  TItem = class
    Name: string;
  end;
  TSlot = record
    Key: Integer;
    Order: Integer;
  end;
  TSlots = array[1..8] of TSlot;
  TItems = array[1..8] of TItem;

function LastKey(ACount: Integer): Integer;
function FirstName: string;

implementation

function LastKey(ACount: Integer): Integer;
var
  Slots: TSlots;
  I: Integer;
begin
  for I := 1 to ACount do
    with Slots[I] do
    begin
      Key := I;
      Order := 0;
    end;
  with Slots[1] do
    Order := 1;
  Result := Slots[1].Key;
end;

function FirstName: string;
var
  Items: TItems;
begin
  with Items[1] do // HIT
    Result := Name;
end;

end.
