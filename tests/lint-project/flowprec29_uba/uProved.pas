unit uProved;

interface

uses
  Other.Frames,
  Vendor.Reader,
  Vendor.Styles;

type
  TPlain = record
    Count: Integer;
    Name : string;
    procedure Setup;
    function Address: Pointer;
  end;
  TPlainName = TPlain;

  TNode = class
    Next: TNode;
    Size: Integer;
    class function Limit: Integer;
  end;

  TBase = class
    procedure Bounds(out ALow, AHigh: Integer); virtual;
  end;

  ISteps = interface
  end;

  { holds a reference only: Delphi starts it as nil }
  TSteps = record
    First: ISteps;
  end;

  TField = class(TReader)
    function AsNumber: Integer;
    procedure Walk(const ASteps: TSteps);
    procedure Start(AOther: TField);
  end;

  TSink = class
    procedure Put(const ABuffer; ACount: Integer);
    procedure Get(var ABuffer; ACount: Integer);
    procedure Ask(const APlace: TPlain);
    procedure AskAny(const APlace);
  end;

  TDerived = class(TBase)
    procedure Bounds(out ALow, AHigh: Integer); override;
  end;

function Plain(AKind: Integer): Integer;
function InBranches(AKind: Integer): Integer;
function Condition(AFlag: Boolean): Integer;
function Records: Integer;
function Objects: Integer;
function Unknown: Integer;
function Buffers: Integer;
procedure Bytes(ASink: TSink);
procedure Api(AItem: TSink);
function Total(const AItems: array of Integer): Integer;
function Differences(const AItems: array of Integer): Integer;
function Largest(const AItems: array of Integer): Integer;
function InClosure: Integer;
function InOtherBuild: Integer;

implementation

procedure TPlain.Setup;
begin
  Count := 0;
end;

function TPlain.Address: Pointer;
begin
  Result := @Count;
end;

class function TNode.Limit: Integer;
begin
  Result := 9;
end;

procedure TBase.Bounds(out ALow, AHigh: Integer);
begin
  ALow := 0;
  AHigh := 9;
end;

{ inherited hands on the out parameters }
procedure TDerived.Bounds(out ALow, AHigh: Integer);
begin
  inherited;
  if ALow > AHigh then ALow := AHigh;
end;

{ a routine of this unit that takes a value; TField.AsNumber means the method it inherits }
function GetValue(AIndex: Integer): Boolean;
begin
  Result := AIndex > 0;
end;

function TField.AsNumber: Integer;
var
  Number: Integer;
begin
  Result := 0;
  if GetValue(Number) then Result := 1; // MAYBE
end;

procedure TField.Walk(const ASteps: TSteps);
begin
end;

procedure TField.Start(AOther: TField);
var
  Steps: TSteps;
begin
  AOther.Walk(Steps); // MAYBE
end;

function Plain(AKind: Integer): Integer;
var
  Never: Integer;
begin
  Result := AKind + Never; // HIT
end;

{ the other branch sets it, this one reads it }
function InBranches(AKind: Integer): Integer;
var
  Width: Integer;
begin
  if AKind = 1 then
  begin
    Width := 10;
    Result := Width;
  end
  else
    Result := Width; // HIT
end;

function Condition(AFlag: Boolean): Integer;
var
  Width: Integer;
begin
  if AFlag then Width := 10;
  Result := Width; // MAYBE
end;

function Records: Integer;
var
  First, Second, Third, Fourth: TPlain;
begin
  Second.Setup;
  Result := First.Count + Second.Count; // HIT
  if Third.Name = '' then Inc(Result); // MAYBE
  if Fourth.Address = nil then Inc(Result);
end;

function Objects: Integer;
var
  Node, Other: TNode;
begin
  Result := Other.Limit; // MAYBE
  if Node.Next = nil then Exit; // HIT
end;

{ the type is not in the index: its members may be routines that set it up }
function Unknown: Integer;
var
  Builder, Second: TVendorBuilder;
begin
  Builder.SetCapacity(4); // MAYBE
  Result := Second.Count; // MAYBE
end;

function Buffers: Integer;
var
  Buf : array[0..3] of Integer;
  Text: array[0..3] of string;
begin
  VendorFill(Buf);
  Result := Buf[0];
  if Text[0] = '' then Inc(Result);
end;

procedure TSink.Put(const ABuffer; ACount: Integer);
begin
end;

procedure TSink.Get(var ABuffer; ACount: Integer);
begin
end;

{ const without a type reads the bytes, var without a type fills them }
procedure Bytes(ASink: TSink);
var
  Head, Tail: array[0..7] of Byte;
  Mark: TPlain;
begin
  ASink.Get(Head[0], 8);
  ASink.Put(Head[0], 8);
  ASink.Put(Tail[0], 8); // HIT
  ASink.Put(Mark.Count, 4); // HIT
end;

procedure TSink.Ask(const APlace: TPlain);
begin
end;

procedure TSink.AskAny(const APlace);
begin
end;

{ a const record is an address: the API behind Ask fills it }
procedure Api(AItem: TSink);
var
  Place: TPlain;
  Named: TPlainName;
begin
  AItem.Ask(Place); // MAYBE
  AItem.AskAny(Named); // MAYBE
end;

{ the first pass reads what nobody set }
function Total(const AItems: array of Integer): Integer;
var
  Sum, Count, Item: Integer;
begin
  for Item in AItems do
  begin
    Sum := Sum + Item; // HIT
    Inc(Count); // HIT
  end;
  Result := Sum div Count; // MAYBE
end;

{ the first pass goes around the read }
function Differences(const AItems: array of Integer): Integer;
var
  I, Last: Integer;
begin
  Result := 0;
  for I := Low(AItems) to High(AItems) do
  begin
    if I > Low(AItems) then Inc(Result, AItems[I] - Last); // MAYBE
    Last := AItems[I];
  end;
end;

function Largest(const AItems: array of Integer): Integer;
var
  I, Best: Integer;
begin
  for I := Low(AItems) to High(AItems) do
    if AItems[I] > Best then Best := AItems[I]; // HIT
  Result := Best; // MAYBE
end;

function InClosure: Integer;
var
  Seen: Integer;

  procedure Look;
  begin
    Seen := 1;
  end;

begin
  Look;
  Result := Seen;
end;

function InOtherBuild: Integer;
var
  Size: Integer;
begin
  {$IFDEF VENDOR_BUILD}
  Size := 4;
  {$ENDIF}
  Result := Size; // MAYBE
end;

function Measured: Integer;
var
  Fitted: Integer;
  Slots: array[0..1] of Integer;
begin
  Result := Abs(Measure(1, Fitted)); // MAYBE
  Result := Result + Measure(1, Slots[0]);
end;

{ the first pass does not come to the second half of the condition }
function Falling(const AItems: array of Integer): Integer;
var
  I, Last: Integer;
begin
  Result := 0;
  for I := 0 to High(AItems) do
    if (I > 0) and (AItems[I] <= Last) then // MAYBE
      Inc(Result)
    else
      Last := AItems[I];
end;

function NeverSet(const AItems: array of Integer): Integer;
var
  I, Limit: Integer;
begin
  Result := 0;
  for I := 0 to High(AItems) do
    if (I > 0) and (AItems[I] <= Limit) then Inc(Result); // HIT
end;

{ writing a field of a record reads nothing }
function Framed(AOwn: Boolean): Integer;
var
  Edge: TStyleFrame;
begin
  if AOwn then
  begin
    Edge.Left := 2; // MAYBE
    Edge.Right := Edge.Left;
  end
  else
    Measured(Edge);
  Result := Edge.Left;
end;

function Unframed: Integer;
var
  Edge: TStyleFrame;
begin
  Result := Edge.Left; // HIT
end;

end.