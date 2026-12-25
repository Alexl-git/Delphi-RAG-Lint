unit uShortUnit;

{ used-before-assignment: the unit is named without its scope, Doors.OpenDoor for Vendor.Doors (PREC28-B). }

interface

uses
  Vendor.Doors;

var
  PlatformKind: Integer;

function Shift(AMode: Integer): Integer;
function ShiftOther(AMode: Integer): Integer;

implementation

function Shift(AMode: Integer): Integer;
var
  Handle, Old: Integer;
begin
  Result := 0;
  if PlatformKind = DOORS_NEW then
  begin
    if not Doors.OpenDoor(AMode, Handle) then
    begin
      Exit;
    end;
    if not Doors.MoveDoor(Handle, Old) then
    begin
      Exit;
    end;
  end;
  Result := AMode;
  Doors.MoveDoor(0, Result);
  if PlatformKind = DOORS_NEW then
    Result := Handle + Old;
end;

function ShiftOther(AMode: Integer): Integer;
var
  Handle: Integer;
begin
  Result := 0;
  if PlatformKind = DOORS_NEW then
    if not Doors.OpenDoor(AMode, Handle) then
    begin
      Exit;
    end;
  if AMode = 2 then
    Result := Handle; // HIT
end;

end.
