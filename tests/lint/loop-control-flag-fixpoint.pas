unit LoopControlFlagFixpoint;

interface

implementation

procedure RepeatFixpoint(var A: array of Integer);
var
  Changed: Boolean;
  I, T: Integer;
begin
  repeat
    Changed := False;
    for I := 0 to High(A) - 1 do
      if A[I] > A[I + 1] then
      begin
        T := A[I];
        A[I] := A[I + 1];
        A[I + 1] := T;
        Changed := True;
      end;
  until not Changed;
end;

procedure WhileFixpoint(var N: Integer);
var
  Again: Boolean;
begin
  Again := True;
  while Again do
  begin
    Again := False;
    if N > 1 then
    begin
      N := N div 2;
      Again := True;
    end;
  end;
end;

function SearchFlagReadAfter(const A: array of Integer; X: Integer): Integer;
var
  Found: Boolean;
  I: Integer;
begin
  Found := False;
  I := 0;
  while (I <= High(A)) and not Found do
  begin
    if A[I] = X then
      Found := True
    else
      Inc(I);
  end;
  if Found then
    Result := I
  else
    Result := -1;
end;

function FlagIsResult(const A: array of Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  I := 0;
  while (I <= High(A)) and not Result do
  begin
    if A[I] = 0 then
      Result := True;
    Inc(I);
  end;
end;

procedure PlainControlFlag(N: Integer);
var
  Done: Boolean;
  I: Integer;
begin
  Done := False;
  I := 0;
  while not Done do
  begin
    Inc(I);
    if I >= N then
      Done := True;
  end;
  WriteLn(I);
end;

procedure FixpointResetMidBody(var A: array of Boolean);
var
  Changed: Boolean;
  I: Integer;
begin
  repeat
    for I := 0 to High(A) do
      A[I] := not A[I];
    Changed := False;
    for I := 0 to High(A) - 1 do
      if A[I] and not A[I + 1] then
        Changed := True;
  until not Changed;
end;

procedure FlagSetInInnerLoop(N: Integer);
var
  Found: Boolean;
  D, K: Integer;
begin
  Found := False;
  D := 0;
  while not Found do
  begin
    K := 0;
    while K <= D do
    begin
      if K * D >= N then
        Found := True;
      Inc(K);
    end;
    Inc(D);
  end;
  WriteLn(D);
end;

end.