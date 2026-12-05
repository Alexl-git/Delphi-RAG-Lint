unit elseifchain;

{ else-after-exit DECLINE (v167 AUTOFIX-FIX, the MEASURE-ON family
  "chain-outer-arm-falls-through"): the flagged if is an ARM of an else-if chain
  whose earlier arm falls through. Dropping the flagged else would run the last
  arm after the first one. Only a chain HEAD that sits in a statement list may be
  split. }

interface

procedure Step(pA, pB: Boolean; var pX, pY: Integer);
function Depth(const pS: string): Integer;

implementation

procedure Step(pA, pB: Boolean; var pX, pY: Integer);
begin
  if pA then
    pX := 1
  else if pB then
    Exit
  else
    pY := 2;
  pX := pX + 1;
end;

function Depth(const pS: string): Integer;
var
  K: Integer;
  InStr: Boolean;
begin
  Result := 0;
  InStr := False;
  for K := 1 to Length(pS) do
  begin
    if pS[K] = '''' then InStr := not InStr
    else if InStr then Continue
    else if pS[K] = '[' then Inc(Result)
    else if pS[K] = ']' then Dec(Result);
  end;
end;

end.
