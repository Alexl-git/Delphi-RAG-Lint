unit uReads;

interface

function PriceOf(ATotal: Currency; ACount: Integer): Currency;
function TwoCauses(AFirst: Boolean): Integer;
function OneRoutine(AFirst: Boolean): Integer;
function OtherRoutine(AFirst: Boolean): Integer;

implementation

uses
  System.SysUtils;

{ one missing start value, five reads: one finding that names the other lines }
function PriceOf(ATotal: Currency; ACount: Integer): Currency;
var
  Percent: Integer;
begin
  if ATotal >= 1000 then
    Percent := 10;
  Result := ATotal * (100 - Percent) / 100; // HIT maybe-used-before-assignment :the same at lines 24, 25, 26 and 1 more
  if ACount > 5 then
    Result := Result - Percent; // OK maybe-used-before-assignment
  if ACount > 6 then Result := Result - Percent; // OK maybe-used-before-assignment
  if ACount > 7 then Result := Result - Percent; // OK maybe-used-before-assignment
  if ACount > 8 then Result := Result - Percent; // OK maybe-used-before-assignment
end;

{ two variables are two causes }
function TwoCauses(AFirst: Boolean): Integer;
var
  A, B: Integer;
begin
  if AFirst then
  begin
    A := 1;
    B := 2;
  end;
  Result := A; // HIT maybe-used-before-assignment
  Inc(Result, B); // HIT maybe-used-before-assignment
end;

{ the same name in two routines is two causes }
function OneRoutine(AFirst: Boolean): Integer;
var
  A: Integer;
begin
  if AFirst then A := 1;
  Result := A; // HIT maybe-used-before-assignment
end;

function OtherRoutine(AFirst: Boolean): Integer;
var
  A: Integer;
begin
  if AFirst then A := 1;
  Result := A; // HIT maybe-used-before-assignment
end;

end.