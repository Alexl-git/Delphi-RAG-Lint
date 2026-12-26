unit uTwoWays;

{ used-before-assignment: the finally part is reached two ways, by Exit and by the end of the try part. One read gives
  one finding (PREC28-B). }

interface

function Measure(AQuick, ALong: Boolean): Integer;
function Both(ALong: Boolean): Integer;

implementation

function Weigh(AValue: Integer): Integer;
begin
  Result := AValue + 1;
end;

function Measure(AQuick, ALong: Boolean): Integer;
var
  Depth: Integer;
begin
  Result := 0;
  try
    if AQuick then
      Exit;
    if ALong then
      Depth := 10;
  finally
    Result := Weigh(Depth); // HIT
  end;
end;

{ two variables in one statement are two findings }
function Both(ALong: Boolean): Integer;
var
  Depth, Width: Integer;
begin
  if ALong then
  begin
    Depth := 10;
    Width := 4;
  end;
  Result := Depth * Width; // HIT // HIT
end;

end.