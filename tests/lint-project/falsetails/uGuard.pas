unit uGuard;

{ 2.18, unsafe-typecast-without-is: a class test protects the code that runs only when it has said yes, and no more. }

interface

type
  TItem = class
    Id: Integer;
  end;

  TWide = class(TItem)
    Width: Integer;
  end;

  TWider = class(TWide)
    Depth: Integer;
  end;

  TTall = class(TItem)
    Height: Integer;
  end;

procedure Branches(AItem: TItem);
procedure Before(AItem: TItem);
procedure Behind(AItem: TItem);
procedure LeavesFirst(AItem: TItem);
procedure LeavesAfterYes(AItem: TItem);
procedure GoesOn(AItem: TItem);
procedure Raises(AItem: TItem);
procedure Climbs(AItem: TItem);
procedure Replaces(AItem: TItem);
procedure Overwrites(AItem, AOther: TItem);
procedure Remembers(AItem: TItem);
procedure Flagged(AItem: TItem);
procedure OnlySometimes(AItem: TItem; ACount: Integer);
procedure OtherArm(AItem: TItem; ACount: Integer);
procedure Copies(const AItems: array of TItem);
procedure Heir(AItem: TItem);
procedure Refused(AItem: TItem);
procedure NilFirst(AItem: TItem);
procedure AsOther(AItem: TItem; ACount: Integer);
function InOneLine(AItem: TItem): Boolean;
function Chosen(AItem: TItem): Integer;
function SameKind(AItem, AOther: TItem): Boolean;
function OtherKind(AItem, AOther: TItem): Boolean;
function Nested(AItem: TItem): Integer;

implementation

var
  GCount: Integer;

procedure Fail(AItem: TItem);
begin
  GCount:= AItem.Id;
end;

procedure Branches(AItem: TItem);
begin
  if AItem is TWide then
    GCount:= TWide(AItem).Width
  else if AItem.ClassType = TTall then
    GCount:= TTall(AItem).Height
  else
    GCount:= TWide(AItem).Width; // HIT unsafe-typecast-without-is
end;

procedure Before(AItem: TItem);
begin
  GCount:= TWide(AItem).Width; // HIT unsafe-typecast-without-is
  if AItem is TWide then GCount:= GCount + 1;
end;

procedure Behind(AItem: TItem);
begin
  if AItem.InheritsFrom(TWide) then GCount:= 1;
  GCount:= GCount + TWide(AItem).Width; // HIT unsafe-typecast-without-is
end;

procedure LeavesFirst(AItem: TItem);
begin
  if not (AItem is TWide) then Exit;
  GCount:= TWide(AItem).Width;
  if GCount > 0 then GCount:= TWide(AItem).Width + 1;
end;

procedure LeavesAfterYes(AItem: TItem);
begin
  if AItem is TWide then
  begin
    GCount:= 1;
    Exit;
  end;
  GCount:= TWide(AItem).Width; // HIT unsafe-typecast-without-is
end;

procedure GoesOn(AItem: TItem);
begin
  if AItem.ClassType <> TWide then GCount:= 1;
  GCount:= TWide(AItem).Width; // HIT unsafe-typecast-without-is
end;

procedure Raises(AItem: TItem);
begin
  if AItem is not TWide then Fail(AItem);
  GCount:= TWide(AItem).Width;
end;

procedure Climbs(AItem: TItem);
var
  Item: TItem;
begin
  Item:= AItem;
  while (Item <> nil) and not (Item is TWide) do Item:= nil;
  if Item <> nil then GCount:= TWide(Item).Width;
end;

procedure Replaces(AItem: TItem);
var
  Item: TItem;
begin
  Item:= AItem;
  if not (Item is TWide) then Item:= nil;
  if Item <> nil then GCount:= TWide(Item).Width;
end;

procedure Overwrites(AItem, AOther: TItem);
var
  Item: TItem;
begin
  Item:= AItem;
  if Item is TWide then
  begin
    Item:= AOther;
    GCount:= TWide(Item).Width; // HIT unsafe-typecast-without-is
  end;
end;

procedure Remembers(AItem: TItem);
var
  IsWide: Boolean;
begin
  IsWide:= AItem is TWide;
  if IsWide then GCount:= TWide(AItem).Width;
end;

procedure Flagged(AItem: TItem);
var
  IsFound: Boolean;
begin
  IsFound:= False;
  if AItem is TWide then IsFound:= True;
  if IsFound then GCount:= TWide(AItem).Width;
end;

procedure OnlySometimes(AItem: TItem; ACount: Integer);
begin
  if ACount > 0 then
  begin
    if not (AItem is TWide) then Exit;
    GCount:= TWide(AItem).Width;
  end;
  GCount:= TWide(AItem).Width; // HIT unsafe-typecast-without-is
end;

{ the assignment of one arm does not reach the other }
procedure OtherArm(AItem: TItem; ACount: Integer);
var
  Item: TItem;
begin
  Item:= AItem;
  if Item is TWide then
    case ACount of
      1: Item:= nil;
      2: GCount:= TWide(Item).Width;
    end;
end;

procedure Copies(const AItems: array of TItem);
var
  Item: TItem;
begin
  if AItems[0] is TWide then
  begin
    Item:= AItems[0];
    GCount:= TWide(Item).Width;
    Item:= AItems[1];
    GCount:= TWide(Item).Width; // HIT unsafe-typecast-without-is
  end;
end;

procedure Heir(AItem: TItem);
begin
  if AItem is TWider then GCount:= TWide(AItem).Width
  else if AItem is TWide then GCount:= TWider(AItem).Depth; // HIT unsafe-typecast-without-is
end;

procedure Refused(AItem: TItem);
var
  IsGood: Boolean;
begin
  IsGood:= True;
  if not (AItem is TWide) then IsGood:= False;
  if IsGood then GCount:= TWide(AItem).Width;
end;

procedure NilFirst(AItem: TItem);
begin
  if AItem = nil then GCount:= 0
  else if not (AItem is TWide) then Exit;
  GCount:= Ord(TWide(AItem) <> nil);
end;

procedure AsOther(AItem: TItem; ACount: Integer);
begin
  if ACount = 1 then GCount:= 0
  else if not (AItem is TWide) then Exit;
  GCount:= TWide(AItem).Width; // HIT unsafe-typecast-without-is
end;

function InOneLine(AItem: TItem): Boolean;
begin
  Result:= (AItem is TWide) and (TWide(AItem).Width > 0);
end;

function Chosen(AItem: TItem): Integer;
begin
  Result:= if AItem is TWide then TWide(AItem).Width else TTall(AItem).Height; // HIT unsafe-typecast-without-is
end;

{ what is known of the class of one is known of the other }
function SameKind(AItem, AOther: TItem): Boolean;
begin
  Result:= False;
  if AItem.ClassType = AOther.ClassType then
  begin
    if AItem.ClassType = TWide then
      Result:= TWide(AItem).Width = TWide(AOther).Width;
  end;
end;

function OtherKind(AItem, AOther: TItem): Boolean;
begin
  Result:= False;
  if AItem.ClassType <> AOther.ClassType then
    if AItem.ClassType = TWide then
      Result:= TWide(AItem).Width = TWide(AOther).Width; // HIT unsafe-typecast-without-is
end;

function Nested(AItem: TItem): Integer;

  function WidthOf: Integer;
  begin
    Result:= TWide(AItem).Width;
  end;

begin
  Result:= 0;
  if AItem is TWide then Result:= WidthOf;
end;

end.