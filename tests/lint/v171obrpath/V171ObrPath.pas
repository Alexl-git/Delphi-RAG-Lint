unit V171ObrPath;

{ overwrite-before-read and post-dominance. Routine name prefix = the expected verdict:
    Over*   reported as "overwritten before it is read" (every way to the end stores again)
    Never*  reported as "never read afterwards" (no way to the end stores again)
    Some*   silent (a later store on some ways only)
    Live*   silent (the value is read) }

interface

implementation

uses
  System.SysUtils;

procedure Sink(const V: Integer);
begin
  Writeln(V);
end;

procedure OverStraight(const N: Integer);
var
  X: Integer;
begin
  X := 1;
  X := N;
  Sink(X);
end;

procedure OverBothBranches(const N: Integer);
var
  X: Integer;
begin
  X := 1;
  if N > 3 then
    X := N
  else
    X := N + 1;
  Sink(X);
end;

procedure OverCaseElse(const N: Integer);
var
  X: Integer;
begin
  X := 1;
  case N of
    1: X := 10;
    2: X := 20;
  else
    X := 30;
  end;
  Sink(X);
end;

{ The way that raises never comes back, it does not count as a way to the end. }
procedure OverRaiseGuard(const N: Integer);
var
  X: Integer;
begin
  X := 1;
  if N < 0 then
    raise EArgumentException.Create('N');
  X := N;
  Sink(X);
end;

{ The way into an except handler does not count either. }
procedure OverInTry(const N: Integer);
var
  X: Integer;
begin
  X := 1;
  try
    X := N;
    Sink(X);
  except
    Writeln('failed');
  end;
end;

{ Store and overwrite in one handler: the handler is then the normal way. }
procedure OverInsideHandler(const N: Integer);
var
  X: Integer;
begin
  try
    Sink(N);
  except
    X := 1;
    if N > 3 then
      X := N
    else
      X := 2;
    Sink(X);
  end;
end;

procedure NeverLast(const N: Integer);
var
  X: Integer;
begin
  X := N;
  Sink(X);
  X := 0;
end;

{ The later store is in the other branch: it never replaces this one. }
procedure NeverExclusive(const N: Integer);
var
  X: Integer;
begin
  if N > 3 then
    X := N
  else
  begin
    X := N + 1;
    Sink(X);
  end;
end;

procedure NeverLastInLoop(const N: Integer);
var
  I, X: Integer;
begin
  for I := 1 to N do
  begin
    X := I;
    Sink(X);
    X := 0;
  end;
end;

{ Defaults first, replaced only in the branch that needs the values. }
procedure SomeDefaults(const N: Integer; const P: Double);
var
  I3, I4: Integer;
begin
  I3 := 1;
  I4 := 1;
  if N >= 3 then
  begin
    if P > 6.0 then
    begin
      I3 := N;
      if P < 9.0 then
        I4 := 0
      else
        I4 := 2;
      Sink(I3 + I4);
    end
    else
      Sink(N);
  end;
end;

procedure SomeGuardExit(const N: Integer);
var
  X: Integer;
begin
  X := 1;
  if N < 0 then
    Exit;
  X := N;
  Sink(X);
end;

procedure SomeCaseNoElse(const N: Integer);
var
  X: Integer;
begin
  X := 1;
  case N of
    1: begin X := 10; Sink(X); end;
    2: begin X := 20; Sink(X); end;
  end;
end;

procedure SomeLoopBody(const N: Integer);
var
  I, X: Integer;
begin
  X := 0;
  for I := 1 to N do
  begin
    X := I;
    Sink(X);
  end;
end;

procedure LiveDefault(const N: Integer);
var
  X: Integer;
begin
  X := 1;
  if N > 3 then
    X := N;
  Sink(X);
end;

end.