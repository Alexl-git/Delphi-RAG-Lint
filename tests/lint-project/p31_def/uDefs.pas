unit uDefs;

{ maybe-used-before-assignment: writes through the address of a local, methods of generic records. }

interface

type
  PWordOf = ^Cardinal;
  TBlock  = array[0..3, 0..3] of Byte;

  TMaybe<T> = record
  private
    FHas: Boolean;
    FVal: T;
  public
    Note: Integer;
    procedure Reset;
    function IsNull: Boolean;
  end;

  TMaybeInt = TMaybe<Integer>;

function Mix(const ASrc: TBlock; ARounds: Integer): Byte;
function MixTyped(const ASrc: TBlock; ARounds: Integer): Byte;
function MixLater(const ASrc: TBlock; ARounds: Integer): Byte;
function First(ACount: Integer): Integer;
function Second(ACount: Integer): Integer;
function Third(ACount: Integer): Integer;

function Relay(ACount: Integer): Integer;
function Relayed(ACount: Integer): Integer;
function Behind(ACount: Integer): Integer;
function Outer(ACount: Integer): Integer;
function Caught(ACount: Integer): Integer;

implementation

procedure Ask(var AValue: Integer; var AFlag: Boolean);
begin
  AFlag := AFlag and (AValue > 0);
end;

function Mix(const ASrc: TBlock; ARounds: Integer): Byte;
var
  R: Integer;
  T: array[0..3, 0..3] of Byte;
begin
  for R := 0 to ARounds - 2 do
  begin
    PWordOf(@T[0])^ := PWordOf(@ASrc[0])^ xor Cardinal(R);
    Result := T[0, 0]; // OK maybe-used-before-assignment
  end;
  PWordOf(@T[1])^ := PWordOf(@ASrc[1])^;
  Result := T[1, 0]; // OK maybe-used-before-assignment
end;

function MixTyped(const ASrc: TBlock; ARounds: Integer): Byte;
var
  T: TBlock;
begin
  PWordOf(@T[1])^ := PWordOf(@ASrc[1])^ xor Cardinal(ARounds);
  Result := T[1, 0]; // OK maybe-used-before-assignment
end;

function MixLater(const ASrc: TBlock; ARounds: Integer): Byte;
var
  T: TBlock;
begin
  if ARounds > 1 then
    PWordOf(@T[1])^ := PWordOf(@ASrc[1])^;
  Result := T[1, 0]; // HIT maybe-used-before-assignment
end;

procedure TMaybe<T>.Reset;
begin
  FHas := False;
end;

function TMaybe<T>.IsNull: Boolean;
begin
  Result := not FHas;
end;

function First(ACount: Integer): Integer;
var
  M: TMaybe<Integer>;
begin
  M.Reset; // OK maybe-used-before-assignment
  Result := 0;
  if M.IsNull then // OK maybe-used-before-assignment
    Result := ACount;
end;

function Second(ACount: Integer): Integer;
var
  M: TMaybeInt;
begin
  M.Reset; // OK maybe-used-before-assignment
  Result := 0;
  if M.IsNull then // OK maybe-used-before-assignment
    Result := ACount;
end;

function Third(ACount: Integer): Integer;
var
  M: TMaybe<Integer>;
begin
  if ACount > 2 then
    M.Reset;
  Result := M.Note; // HIT maybe-used-before-assignment
end;

function Relay(ACount: Integer): Integer;
var
  Alt: Integer;
  HasAlt, Seen: Boolean;
begin
  Result := 0;
  if ACount > 5 then
  begin
    Alt := ACount * 2;
    HasAlt := True;
    Ask(Alt, HasAlt);
  end
  else
    HasAlt := False;
  Seen := HasAlt;
  if HasAlt and (ACount > 0) then
    Result := Alt; // OK maybe-used-before-assignment
  if Seen then
    Inc(Result);
end;

function Relayed(ACount: Integer): Integer;
var
  Alt: Integer;
  HasAlt: Boolean;
begin
  Result := 0;
  if ACount > 5 then
  begin
    Alt := ACount * 2;
    HasAlt := True;
  end
  else
    HasAlt := False;
  Ask(ACount, HasAlt);
  if HasAlt then
    Result := Alt; // HIT maybe-used-before-assignment
end;

function Behind(ACount: Integer): Integer;
var
  At, I: Integer;
  Found: Boolean;
begin
  Result := 0;
  Found := False;
  for I := 0 to ACount do
    if I * I > ACount then
    begin
      Found := True;
      At := I;
    end;
  if Found then
    Result := At; // OK maybe-used-before-assignment
end;

function Outer(ACount: Integer): Integer;
var
  Col: Integer;
  Found: Boolean;
begin
  Result := 0;
  Found := False;
  while (not Found) and (ACount > 0) do
  begin
    Col := ACount div 3;
    if Col > 1 then
      Found := True;
    Dec(ACount);
  end;
  if not Found then
    Exit;
  Result := Col; // OK maybe-used-before-assignment
end;

function Caught(ACount: Integer): Integer;
var
  Part: Integer;
  Found: Boolean;
begin
  Result := 0;
  Found := False;
  try
    if ACount > 1 then
    begin
      Found := True;
      Part := 100 div First(ACount);
    end;
  except
    Result := 1;
  end;
  if Found then
    Result := Part; // HIT maybe-used-before-assignment
end;

end.