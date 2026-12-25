unit RfxUaf;

{ use-after-free fixture (2.7 RULEFIX27). A line that ends in a HIT comment must be reported, every other line must not. }

interface

uses
  System.SysUtils, System.Classes;

type
  TBox = class
  private
    FItem: TBox;
    procedure Rebuild;
  public
    Size: Integer;
    procedure Run;
    procedure DropField;
    procedure DropAndRebuild;
    procedure DropOutside(pOther: TBox);
  end;

procedure Load(var pBox: TBox);
procedure Show(const pBox: TBox);

implementation

procedure Load(var pBox: TBox);
begin
  pBox := TBox.Create;
end;

procedure Show(const pBox: TBox);
begin
  if pBox <> nil then Writeln(pBox.Size);
end;

procedure TBox.Run;
begin
  Inc(Size);
end;

procedure TBox.Rebuild;
begin
  FItem := TBox.Create;
end;

procedure TBox.DropField;
begin
  try
    Run;
  finally
    FItem.Free;
  end;
  FItem.Run; // HIT
end;

procedure TBox.DropAndRebuild;
begin
  begin
    FItem.Free;
  end;
  Rebuild;
  FItem.Run;
end;

procedure TBox.DropOutside(pOther: TBox);
begin
  begin
    FItem.Free;
  end;
  pOther.Rebuild;
  FItem.Run;
end;

procedure FreeInFinally;
var
  L: TBox;
begin
  L := TBox.Create;
  try
    L.Run;
  finally
    L.Free;
  end;
  L.Run; // HIT
end;

procedure FreeInFinallyThenRead;
var
  L: TBox;
  N: Integer;
begin
  L := TBox.Create;
  try
    N := 1;
  finally
    // a comment first in the finally part
    L.Free;
  end;
  N := N + L.Size; // HIT
  Writeln(N);
end;

procedure NestedTry;
var
  L, M: TBox;
begin
  L := TBox.Create;
  try
    M := TBox.Create;
    try
      M.Run;
    finally
      M.Free;
    end;
    M.Run; // HIT
    L.Run;
  finally
    L.Free;
  end;
end;

procedure InnerTryFreesOuterUses;
var
  L: TBox;
begin
  L := TBox.Create;
  try
    try
      L.Run;
    finally
      L.Free;
    end;
  except
    on E: Exception do Writeln(E.Message);
  end;
  L.Run; // HIT
end;

procedure NilThenUse;
var
  L: TBox;
begin
  L := TBox.Create;
  FreeAndNil(L);
  L.Run; // HIT
end;

procedure NilInFinally;
var
  L: TBox;
begin
  L := TBox.Create;
  try
    L.Run;
  finally
    FreeAndNil(L);
  end;
  L.Run; // HIT
end;

procedure DestroyThenUse;
var
  L: TBox;
begin
  L := TBox.Create;
  L.Destroy;
  L.Run; // HIT
end;

procedure DisposeOfThenUse;
var
  L: TBox;
begin
  L := TBox.Create;
  L.DisposeOf;
  L.Run; // HIT
end;

procedure FreeWithParens;
var
  L: TBox;
begin
  L := TBox.Create;
  L.Free();
  L.Run; // HIT
end;

procedure BothBranches(pB: Boolean);
var
  L: TBox;
begin
  L := TBox.Create;
  if pB then
  begin
    Writeln('a');
    L.Free;
  end
  else
    L.Free;
  L.Run; // HIT
end;

procedure OtherBranchLeaves(pB: Boolean);
var
  L: TBox;
begin
  L := TBox.Create;
  if pB then
    L.Free
  else
    Exit;
  L.Run; // HIT
end;

procedure AssignedGuardFree;
var
  L: TBox;
begin
  L := TBox.Create;
  if Assigned(L) then
    L.Free;
  L.Run; // HIT
end;

procedure RepeatFrees(pN: Integer);
var
  L: TBox;
begin
  L := TBox.Create;
  repeat
    L.Free;
    Dec(pN);
  until True;
  L.Run; // HIT
end;

procedure CaseFrees(pN: Integer);
var
  L: TBox;
begin
  L := TBox.Create;
  case pN of
    1: L.Free;
  else
    L.Free;
  end;
  L.Run; // HIT
end;

procedure UseInCondition;
var
  L: TBox;
begin
  L := TBox.Create;
  try
    L.Run;
  finally
    L.Free;
  end;
  if L.Size > 1 then // HIT
    Writeln('big');
end;

{ ---- nothing below may be reported ---- }

procedure OneBranchOnly(pB: Boolean);
var
  L: TBox;
begin
  L := TBox.Create;
  if pB then
    L.Free;
  L.Run;
end;

procedure FreeAndLeave(pB: Boolean);
var
  L: TBox;
begin
  L := TBox.Create;
  if pB then
  begin
    L.Free;
    Exit;
  end;
  L.Run;
  L.Free;
end;

procedure Recreated;
var
  L: TBox;
begin
  L := TBox.Create;
  try
    L.Run;
  finally
    L.Free;
  end;
  L := TBox.Create;
  try
    L.Run;
  finally
    L.Free;
  end;
end;

procedure RecreatedInBranch(pB: Boolean);
var
  L: TBox;
begin
  L := TBox.Create;
  try
    L.Run;
  finally
    L.Free;
  end;
  if pB then
  begin
    L := TBox.Create;
    L.Run;
    L.Free;
  end;
end;

procedure RecreatedByVar;
var
  L: TBox;
begin
  L := TBox.Create;
  try
    L.Run;
  finally
    L.Free;
  end;
  Load(L);
  L.Run;
  L.Free;
end;

procedure RecreatedInLoop(pN: Integer);
var
  L: TBox;
  I: Integer;
begin
  L := TBox.Create;
  try
    L.Run;
  finally
    FreeAndNil(L);
  end;
  for I := 1 to pN do
  begin
    if L = nil then L := TBox.Create;
    L.Run;
  end;
  L.Free;
end;

procedure NilGuarded;
var
  L: TBox;
begin
  L := TBox.Create;
  FreeAndNil(L);
  if Assigned(L) then L.Run;
  if (L <> nil) and (L.Size > 1) then Writeln('x');
  L.Free;
end;

procedure LoopFrees(pN: Integer);
var
  L: TBox;
  I: Integer;
begin
  L := TBox.Create;
  for I := 1 to pN do
    if I = 3 then
    begin
      L.Free;
      L := TBox.Create;
    end;
  L.Run;
  L.Free;
end;

procedure SetToNil;
var
  L: TBox;
begin
  L := TBox.Create;
  try
    L.Run;
  finally
    L.Free;
    L := nil;
  end;
  Show(L);
end;

procedure InnerRefill;
var
  L: TBox;

  procedure Refill;
  begin
    L := TBox.Create;
  end;

begin
  L := TBox.Create;
  try
    L.Run;
  finally
    L.Free;
  end;
  Refill;
  L.Run;
  L.Free;
end;

procedure HandlerOnly;
var
  L: TBox;
begin
  L := TBox.Create;
  try
    L.Run;
  except
    L.Free;
    raise;
  end;
  L.Run;
  L.Free;
end;

end.
