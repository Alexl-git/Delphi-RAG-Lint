unit ElseAfterExitChain;

interface

implementation

procedure ChainFirstArmFallsThrough(A, B: Boolean);
begin
  if A then
    WriteLn('a')
  else if B then
    Exit
  else // NOT a hit: arm A falls through, dropping this else would run WriteLn('c') after it
    WriteLn('c');
end;

procedure ChainMiddleLeavingArm(A, B, C: Boolean);
begin
  if A then
    WriteLn('a')
  else if B then
    raise Exception.Create('b')
  else if C then // NOT a hit: arm A falls through
    WriteLn('c')
  else
    WriteLn('d');
end;

procedure ChainDeepFallThrough(A, B, C: Boolean);
begin
  if A then
    Exit
  else if B then
    WriteLn('b')
  else if C then
    Exit
  else // NOT a hit: arm B falls through
    WriteLn('d');
end;

procedure ChainAllArmsLeave(A, B: Boolean);
begin
  if A then
    Exit
  else if B then
    Exit
  else // HIT: every earlier arm of the chain leaves
    WriteLn('c');
end;

procedure ChainInsideBlockElse(A, B: Boolean);
begin
  if A then
    WriteLn('a')
  else
  begin
    if B then
      Exit
    else // HIT: the inner if is a statement of its own begin..end, not a chain arm
      WriteLn('c');
  end;
end;

procedure LoopBodyDirect(N: Integer);
var
  I: Integer;
begin
  for I := 0 to N do
    if I = 3 then
      Continue
    else // HIT: the if is the loop body itself (true shape, kept)
      WriteLn(I);
end;

end.