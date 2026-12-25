unit uCompared;

{ boolean-comparison-precedence: a line with the mark HIT is reported, every other line is not. }

interface

procedure Mixed(pA, pB, pC: Boolean; pX, pY, pZ: Integer);

implementation

const
  MASK = 4;

procedure Mixed(pA, pB, pC: Boolean; pX, pY, pZ: Integer);
var
  Flag: Boolean;
begin
  Flag := pA and pB = pC; // HIT
  Writeln(Flag);
  if pA or pB <> pC then // HIT
    Writeln(1);
  if pA = pB and pC then // HIT
    Writeln(2);
  Writeln(pX + pY shl pZ);
  Writeln(pX shr 2 - pY);

  if pA and (pB = pC) then
    Writeln(3);
  if (pA and pB) = pC then
    Writeln(4);
  if pX and MASK = MASK then
    Writeln(5);
  if pX and pY <> 0 then
    Writeln(6);
  Writeln(pX + (pY shl pZ));
  Writeln((pX + pY) shl pZ);
  Writeln(pX shl 8 or pY);
  Writeln(pX * pY shl pZ);
end;

end.
