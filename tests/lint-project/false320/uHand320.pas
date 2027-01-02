{ Written by hand; the word generated alone is no reason. }

unit uHand320;

interface

procedure uHand320First(pFrom: Integer; out pSum, pTop, pLow: Integer);
procedure uHand320Second(pFrom: Integer; out pSum, pTop, pLow: Integer);

implementation

procedure uHand320First(pFrom: Integer; out pSum, pTop, pLow: Integer);
begin
  pSum:= 0;
  pTop:= 4;
  pLow:= pFrom;
  if pFrom > pTop then pTop:= pFrom + pSum * pLow;
  while pLow > pTop do Dec(pLow, pSum + 1);
  for var I: Integer:= pLow to pTop do pSum:= pSum + I;
  pSum:= (pSum - pLow) * (pTop + pFrom);
  if pFrom > pTop then pTop:= pFrom + pSum * pLow;
  while pLow > pTop do Dec(pLow, pSum + 1);
  for var I: Integer:= pLow to pTop do pSum:= pSum + I;
  pSum:= (pSum - pLow) * (pTop + pFrom);
  if pFrom > pTop then pTop:= pFrom + pSum * pLow;
  while pLow > pTop do Dec(pLow, pSum + 1);
end;

procedure uHand320Second(pFrom: Integer; out pSum, pTop, pLow: Integer); // HIT duplicate-code
begin
  pSum:= 0;
  pTop:= 4;
  pLow:= pFrom;
  if pFrom > pTop then pTop:= pFrom + pSum * pLow;
  while pLow > pTop do Dec(pLow, pSum + 1);
  for var I: Integer:= pLow to pTop do pSum:= pSum + I;
  pSum:= (pSum - pLow) * (pTop + pFrom);
  if pFrom > pTop then pTop:= pFrom + pSum * pLow;
  while pLow > pTop do Dec(pLow, pSum + 1);
  for var I: Integer:= pLow to pTop do pSum:= pSum + I;
  pSum:= (pSum - pLow) * (pTop + pFrom);
  if pFrom > pTop then pTop:= pFrom + pSum * pLow;
  while pLow > pTop do Dec(pLow, pSum + 1);
end;

end.
