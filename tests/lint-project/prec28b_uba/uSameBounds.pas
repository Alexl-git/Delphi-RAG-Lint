unit uSameBounds;

{ used-before-assignment: an array filled by a counted loop and read by a loop over the same numbers. When there is
  nothing to fill there is nothing to read (PREC28-B). }

interface

function Weigh(ACount: Integer): Integer;
function Later(ACount, AOther: Integer): Integer;
function Fixed: Integer;

implementation

function Weigh(ACount: Integer): Integer;
var
  Parts: array[0..63] of Integer;
  I: Integer;
begin
  Result := 0;
  for I := 0 to ACount - 1 do
    Parts[I] := I * I;
  for I := ACount - 1 downto 0 do
    Result := Result + Parts[I];
end;

function Later(ACount, AOther: Integer): Integer;
var
  Parts: array[0..63] of Integer;
  I: Integer;
begin
  Result := 0;
  for I := 0 to ACount - 1 do
    Parts[I] := I * I;
  for I := 0 to AOther - 1 do
    Result := Result + Parts[I]; // HIT
end;

function Fixed: Integer;
var
  Parts: array[0..7] of Integer;
  I: Integer;
begin
  for I := 0 to 7 do
    Parts[I] := I * I;
  Result := Parts[3];
end;

end.