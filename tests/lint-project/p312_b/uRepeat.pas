unit uRepeat;

interface

type
  TSign = class
  public
    function Wide: Integer;
  end;
  TSigns = class
  private
    FSigns: array[0..9] of TSign;
  public
    function CountWide(ACount: Integer): Integer;
  end;

function FirstOver(ACount: Integer): Integer;
function Total(ACount: Integer): Integer;

implementation

function Doubled(AValue: Integer): Integer;
begin
  Result := AValue * 2 + 1;
end;

function TSign.Wide: Integer;
var
  Sum: Integer;
begin
  Sum := 2;
  Result := Sum * 2 + 1;
end;

function TSigns.CountWide(ACount: Integer): Integer;
var
  I, Wide: Integer;
begin
  Result := 0;
  for I := 0 to ACount do
  begin
    Wide := FSigns[I].Wide; // OK effect-free-in-loop-invariant
    Result := Result + Wide;
  end;
end;

function FirstOver(ACount: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to ACount do
    if I * I > ACount then
    begin
      Result := Doubled(ACount); // OK effect-free-in-loop-invariant
      Exit;
    end;
end;

function Total(ACount: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to ACount do
    Result := Result + I * Doubled(ACount); // HIT effect-free-in-loop-invariant
end;

end.
