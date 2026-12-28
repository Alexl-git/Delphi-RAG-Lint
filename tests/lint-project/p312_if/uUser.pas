unit uUser;

interface

uses
  uTop, // OK uses-movable-to-implementation
  uKnobs, // OK unused-unit-in-uses // HIT uses-movable-to-implementation
  uSizes, // OK unused-unit-in-uses // HIT uses-movable-to-implementation
  uFlags, // OK unused-unit-in-uses // HIT uses-movable-to-implementation
  uBody, // OK unused-unit-in-uses // HIT uses-movable-to-implementation
  uIdle; // HIT unused-unit-in-uses

{$IF SHAPE = 3}
type
  TShape = Integer;
{$IFEND}

function Mode: string;
function Wide: Boolean;
function Doubled: Integer;

implementation

function Mode: string;
begin
{$IF LEVEL > 1}
  Result := 'high';
{$ELSE}
  Result := 'low';
{$IFEND}
end;

function Wide: Boolean;
var
  Room: Int64; // OK unused-local
  Spare: Int64; // HIT unused-local
begin
{$IF False}
  Result := False;
{$ELSEIF Declared(TWide) and (SizeOf(Room) = 8)}
  Result := True;
{$ELSE}
  Result := False;
{$IFEND}
end;

function Doubled: Integer;
var
  Kept: Integer; // OK unused-local
begin
  Result := 1;
  {$I part.inc}
end;

end.