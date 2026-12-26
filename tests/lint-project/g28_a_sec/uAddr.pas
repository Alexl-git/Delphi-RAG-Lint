unit uAddr;

interface

type
  TFoo = class
    function ByConst(const AKey: string; AValue: Integer): PInteger;
    function LastSet(AWant: Boolean): PInteger;
  end;
implementation
function TFoo.ByConst(const AKey: string; AValue: Integer): PInteger;
begin
  Result := @AValue; // HIT address-of-local-returned
end;
function TFoo.LastSet(AWant: Boolean): PInteger;
var Buf: Integer;
begin
  if AWant then
  begin
    Buf := 1;
    Result := @Buf; // HIT address-of-local-returned
    Exit;
  end;
  Result := nil;
end;

end.
