unit uFloat;

{ float-equality-comparison: infinity and the largest number are stored, never the result of a rounding. }

interface

function IsHorizontal(ADx: Double): Boolean;
function IsUnset(const ALimit: Double): Boolean;
function IsBelow(ADx: Double): Boolean;
function Hits(AStep: Double): Boolean;

implementation

uses
  System.Math;

const
  Third = 1.1;

function IsHorizontal(ADx: Double): Boolean;
begin
  Result := False;
  if ADx = Infinity then // OK float-equality-comparison
    Result := True;
end;

function IsBelow(ADx: Double): Boolean;
begin
  Result := False;
  if (ADx <> NegInfinity) and (ADx = System.Math.Infinity) then // OK float-equality-comparison
    Result := True;
end;

function IsUnset(const ALimit: Double): Boolean;
begin
  Result := False;
  if ALimit = MaxDouble then // OK float-equality-comparison
    Result := True;
end;

function Hits(AStep: Double): Boolean;
var
  Sum: Double;
begin
  Result := False;
  Sum := AStep * 3;
  if Sum = Third then // HIT float-equality-comparison
    Result := True;
end;

end.