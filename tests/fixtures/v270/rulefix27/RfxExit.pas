unit RfxExit;

{ code-after-exit fixture (2.7 RULEFIX27). a HIT comment = reported, every other line is not. }

interface

procedure Main(X: Integer; B: Boolean);

implementation

uses
  System.SysUtils;

var
  GOut: Integer;

procedure BlockLeaves;
begin
  begin
    GOut := 1;
    Exit;
  end;
  GOut := 2; // HIT
end;

procedure BothBranches(B: Boolean);
begin
  if B then
    Exit
  else
    raise Exception.Create('x');
  GOut := 2; // HIT
end;

procedure BothBlocks(B: Boolean);
begin
  if B then
  begin
    GOut := 1;
    Exit;
  end
  else
  begin
    Halt(1);
  end;
  GOut := 2; // HIT
end;

procedure TryLeaves;
begin
  try
    Exit;
  finally
    GOut := 1;
  end;
  GOut := 2; // HIT
end;

procedure LoopBody(N: Integer);
var
  I: Integer;
begin
  for I := 1 to N do
  begin
    begin
      Continue;
    end;
    GOut := 2; // HIT
  end;
end;

procedure Plain;
begin
  Exit;
  GOut := 2; // HIT
end;

{ ---- nothing below may be reported ---- }

procedure OneBranch(B: Boolean);
begin
  if B then
    Exit;
  GOut := 2;
  if B then
    Exit
  else
    GOut := 3;
  GOut := 4;
end;

procedure Swallowed;
begin
  try
    raise Exception.Create('x');
  except
    GOut := 1;
  end;
  GOut := 2;
end;

procedure InLoop(N: Integer);
var
  I: Integer;
begin
  for I := 1 to N do
  begin
    Break;
  end;
  GOut := 2;
end;

procedure Jumped(B: Boolean);
label
  Done;
begin
  if B then goto Done;
  begin
    Exit;
  end;
Done:
  GOut := 2;
end;

procedure InMethod(N: Integer);
var
  P: TProc;
begin
  P := procedure
    begin
      Exit;
    end;
  P();
  GOut := N;
end;

procedure Main(X: Integer; B: Boolean);
begin
  BlockLeaves; BothBranches(B); BothBlocks(B); TryLeaves; LoopBody(X); Plain; OneBranch(B); Swallowed; InLoop(X); Jumped(B); InMethod(X);
end;

end.
