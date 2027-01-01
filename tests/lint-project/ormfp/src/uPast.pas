unit uPast;

interface

procedure Append(var pList: TArray<string>; const pText: string);
procedure AppendRight(var pList: TArray<string>; const pText: string);
function LastChar(const pText: string): Char;
function Behind(const pItems: array of Integer): Integer;
function Fixed: Integer;
procedure ViaLocal;
procedure ViaLocalRight;
procedure Places(const pOther: TArray<Integer>);
procedure LongName(pList: System.TArray<string>; const pText: string);

implementation

const
  FROM_ONE: array[1..3] of Integer = (1, 2, 3);
  FROM_ZERO: array[0..2] of Integer = (1, 2, 3);

function Grow(var pItems: TArray<Integer>): Integer;
begin
  SetLength(pItems, Length(pItems) + 1);
  Result:= High(pItems);
end;

procedure Append(var pList: TArray<string>; const pText: string);
begin
  pList[Length(pList)]:= pText; // HIT constant-index-out-of-range
  SetLength(pList, Length(pList) + 1);
end;

procedure AppendRight(var pList: TArray<string>; const pText: string);
begin
  SetLength(pList, Length(pList) + 1);
  pList[High(pList)]:= pText;
  pList[Length(pList) - 1]:= pText;
end;

function LastChar(const pText: string): Char;
begin
  Result:= pText[Length(pText)];
end;

function Behind(const pItems: array of Integer): Integer;
begin
  Result:= pItems[Length(pItems)]; // HIT constant-index-out-of-range
  Result:= Result + pItems[High(pItems) + 1]; // HIT constant-index-out-of-range
  Result:= Result + pItems[High(pItems)];
end;

function Fixed: Integer;
begin
  Result:= FROM_ONE[Length(FROM_ONE)];
  Result:= Result + FROM_ZERO[Length(FROM_ZERO)]; // HIT constant-index-out-of-range
end;

procedure ViaLocal;
var
  Items: TArray<Integer>;
  Count: Integer;
begin
  SetLength(Items, 4);
  Count:= Length(Items);
  Items[Count]:= 1; // HIT constant-index-out-of-range
end;

procedure ViaLocalRight;
var
  Items: TArray<Integer>;
  Count: Integer;
begin
  for var Turn: Integer:= 1 to 3 do
  begin
    Count:= Length(Items);
    SetLength(Items, Count + 1);
    Items[Count]:= Turn;
  end;
  Count:= Length(Items);
  Dec(Count);
  Items[Count]:= 0;
end;

procedure Places(const pOther: TArray<Integer>);
var
  Items: TArray<Integer>;
  Stop: PInteger;
begin
  SetLength(Items, Length(pOther) + 1);
  Items[Length(pOther)]:= 1;
  Stop:= @Items[Length(Items)];
  Items[Length(Items)]:= Grow(Items);
  if Stop = nil then Items[Length(Items)]:= 1; // HIT constant-index-out-of-range
end;

procedure LongName(pList: System.TArray<string>; const pText: string);
begin
  while pText <> '' do
  begin
    pList[Length(pList)]:= pText; // HIT constant-index-out-of-range
    SetLength(pList, Length(pList) + 1);
  end;
end;

end.
