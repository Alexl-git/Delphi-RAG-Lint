unit ManualRounding;

interface

function Bad1(V: Double): Integer;
function Bad2(V: Double): Integer;
function Bad3(V: Double): Integer;
function Good(V: Double): Integer;
function Near1(V: Double): Integer;
function Near2(V: Double): Double;
function Near3(V: Double): Integer;

implementation

uses
  System.Math;

function Bad1(V: Double): Integer;
begin
  Result := Trunc(V + 0.5);  // HIT
end;

function Bad2(V: Double): Integer;
begin
  Result := Trunc(Int(0.5 + V));  // HIT
end;

function Bad3(V: Double): Integer;
begin
  Result := Floor(V + .5);  // MISS (FP-F3 1.67: Floor rounds half-up for negative V too)
end;

function Good(V: Double): Integer;
begin
  Result := Round(V);  // MISS
end;

function Near1(V: Double): Integer;
begin
  Result := Trunc(V + 0.25);  // MISS
end;

function Near2(V: Double): Double;
begin
  Result := Trunc(V) + 0.5;  // MISS
end;

function Near3(V: Double): Integer;
begin
  Result := Trunc(V + 1);  // MISS
end;

end.
