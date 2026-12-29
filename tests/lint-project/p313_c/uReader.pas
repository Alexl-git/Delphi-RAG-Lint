unit uReader;

interface

uses
  uPortable;

function NearSize: Integer;
function FarSize: Integer;
function LikeSize: Integer;
function OldSize: Integer;

implementation

function NearSize: Integer;
var
  Offset: TWideOffset; // OK unit-missing-from-uses
begin
  Offset:= 1;
  Result:= Offset;
end;

function FarSize: Integer;
var
  Offset: TFarOffset; // HIT unit-missing-from-uses
begin
  Offset:= 2;
  Result:= Offset;
end;

function LikeSize: Integer;
var
  Offset: TLooksAlike; // HIT unit-missing-from-uses
begin
  Offset:= 3;
  Result:= Offset;
end;

function OldSize: Integer;
var
  Offset: TSecondOld; // HIT unit-missing-from-uses
begin
  Offset:= 4;
  Result:= Offset;
end;

end.
