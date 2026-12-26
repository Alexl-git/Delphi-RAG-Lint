unit uBits;

interface

function Mix(pA, pB, pC, pD: Cardinal): Cardinal;
function Allowed(pA, pB, pC, pD: Boolean; pFlags: Cardinal): Boolean;
function Differs(pA, pB, pC, pD: Cardinal): Boolean;

implementation

function Mix(pA, pB, pC, pD: Cardinal): Cardinal;
begin
  Result := (pA and (pB and not pC xor pD and pA xor pC xor pB) xor pD and (pB xor pA));
  Result := Result + ((pA shr 7) or (pA shl 25) or (pB shr 3) or (pB shl 29) or (pC and pD));
end;

function Allowed(pA, pB, pC, pD: Boolean; pFlags: Cardinal): Boolean;
begin
  Result := (pA and not pB) or (pC and (pD or pA)) or ((pFlags and $10) <> 0); // HIT
end;

function Differs(pA, pB, pC, pD: Cardinal): Boolean;
begin
  Result := not (Boolean(pA xor pB) and Boolean(pA xor pC) and Boolean(pA xor pD)); // HIT
end;

end.
