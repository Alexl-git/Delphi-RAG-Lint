unit Fp168Obr;

{ FP168-FLOW / ORM3S-13 (uINSPRSLT.PAS:5268-5269): a default store followed by an overwrite on only
  SOME paths is no dead store -- the other paths read the default. overwrite-before-read must report
  a store only when the overwrite post-dominates it (every path overwrites before any read).
  Routines named *Fire are positive controls. }

interface

uses SysUtils;

function DefaultThenIfSilent(N: Integer): Integer;
function DefaultThenIfBlockSilent(N: Integer): Integer;
function DefaultThenCaseSilent(N: Integer): Integer;
function DefaultThenIfElseFire(N: Integer): Integer;
function DefaultThenPlainFire(N: Integer): Integer;
function DefaultThenNestedIfSilent(N, M: Integer): Integer;
function DefaultThenNestedBothFire(N, M: Integer): Integer;
function DefaultThenWhileSilent(N: Integer): Integer;
function DefaultThenForSilent(N: Integer): Integer;
function DefaultThenEarlyReadSilent(N: Integer): Integer;
function DefaultThenTrySilent(const S: string): Integer;
function DefaultThenCaseElseFire(N: Integer): Integer;

implementation

const
  HighLimit = 100;

function DefaultThenIfSilent(N: Integer): Integer;
var
  P: Integer;
begin
  P := HighLimit;
  if HighLimit > N then P := N;
  Result := P;
end;

function DefaultThenIfBlockSilent(N: Integer): Integer;
var
  P: Integer;
begin
  P := HighLimit;
  if HighLimit > N then
  begin
    P := N;
    Inc(N);
  end;
  Result := P + N;
end;

function DefaultThenCaseSilent(N: Integer): Integer;
var
  P: Integer;
begin
  P := 1;
  case N of
    0: P := 5;
    1: P := 7;
  end;
  Result := P;
end;

function DefaultThenNestedIfSilent(N, M: Integer): Integer;
var
  P: Integer;
begin
  P := 1;
  if N > 0 then
  begin
    if M > 0 then P := 2
  end
  else
    P := 3;
  Result := P;
end;

function DefaultThenNestedBothFire(N, M: Integer): Integer;
var
  P: Integer;
begin
  P := 1;
  if N > 0 then
  begin
    if M > 0 then P := 2 else P := 4;
  end
  else
    P := 3;
  Result := P;
end;

function DefaultThenIfElseFire(N: Integer): Integer;
var
  P: Integer;
begin
  P := HighLimit;
  if HighLimit > N then P := N else P := 0;
  Result := P;
end;

function DefaultThenPlainFire(N: Integer): Integer;
var
  P: Integer;
begin
  P := HighLimit;
  P := N;
  Result := P;
end;

function DefaultThenWhileSilent(N: Integer): Integer;
var
  P: Integer;
begin
  P := 1;
  while N > 0 do
  begin
    P := N;
    Dec(N);
  end;
  Result := P;
end;

function DefaultThenForSilent(N: Integer): Integer;
var
  P: Integer;
  K: Integer;
begin
  P := 1;
  for K := 1 to N do
    P := K;
  Result := P;
end;

function DefaultThenEarlyReadSilent(N: Integer): Integer;
var
  P: Integer;
begin
  P := 1;
  if N > 0 then
  begin
    Result := P;
    Exit;
  end;
  P := 2;
  Result := P;
end;

function DefaultThenTrySilent(const S: string): Integer;
var
  P: Integer;
begin
  P := -1;
  try
    P := StrToInt(S);
  except
    on E: EConvertError do
      P := -2;
  end;
  Result := P;
end;

function DefaultThenCaseElseFire(N: Integer): Integer;
var
  P: Integer;
begin
  P := 1;
  case N of
    0: P := 5;
  else
    P := 7;
  end;
  Result := P;
end;

end.
