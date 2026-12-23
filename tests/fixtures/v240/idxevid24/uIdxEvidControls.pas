unit uIdxEvidControls;

{ fixed-array-counter-unchecked controls. // HIT lines must be reported (positive controls beyond the five
  real bugs); every other access must stay silent: a capacity test, a loop bounded by the array, an index
  compared with anything before the access (left to the OFF sweep index-possibly-out-of-range), a dynamic
  array, a for counter, a subrange counter, a guarded count copy, a parameter index. }

interface

uses
  System.Classes, System.SysUtils, Data.DB;

type
  TCounter100 = 0 .. 100;

  TControls = class
  private
    FSlots: array [0 .. 50] of Integer;
    FCells: array [1 .. 200] of Integer;
    FCellCount: Integer;
    FDyn: TArray<Integer>;
    FDs: TDataSet;
    FLines: TStrings;
  public
    procedure DatasetWalk;
    procedure PreIncrement;
    procedure PerPage(pPages: TStrings);
    procedure CheckedAppend;
    procedure CheckedAppendExit;
    procedure LoopBoundedByArray;
    procedure ComparedIndex;
    procedure DynamicAppend;
    procedure ForCounter;
    procedure SubrangeCounter;
    procedure GuardedCountCopy;
    procedure ParamIndex(pIndex: Integer);
    procedure AddCell(pValue: Integer);
    function LocalCopy(pKey: Integer): Boolean;
    function ClampedCopy(pAt: Integer): Integer;
  end;

implementation

{ H1: one slot per record of a dataset walk, no capacity test (the menu-builder shape). }
procedure TControls.DatasetWalk;
var
  I: Integer;
begin
  I:= 0;
  FDs.First;
  while not FDs.Eof do
  begin
    FSlots[I]:= FDs.Fields[0].AsInteger; // HIT H1
    Inc(I);
    FDs.Next;
  end;
end;

{ H2: step first, then write -- the 1-based append shape. }
procedure TControls.PreIncrement;
var
  N: Integer;
begin
  N:= 0;
  while FLines.Count > 0 do
  begin
    Inc(N);
    FCells[N]:= FLines.Count; // HIT H2
    FLines.Delete(0);
  end;
end;

{ H3: a step counter in a for loop over ANOTHER collection (pages) -- trips are not bounded by FSlots. }
procedure TControls.PerPage(pPages: TStrings);
var
  I, N: Integer;
begin
  N:= 0;
  for I:= 0 to pPages.Count - 1 do
  begin
    FSlots[N]:= I; // HIT H3
    Inc(N);
  end;
end;

{ S1: capacity test before the append. }
procedure TControls.CheckedAppend;
var
  N: Integer;
begin
  N:= 0;
  while FLines.Count > 0 do
  begin
    if N <= High(FSlots) then
    begin
      FSlots[N]:= FLines.Count;
      Inc(N);
    end;
    FLines.Delete(0);
  end;
end;

{ S2: capacity test that leaves the loop. }
procedure TControls.CheckedAppendExit;
var
  N: Integer;
begin
  N:= 0;
  while FLines.Count > 0 do
  begin
    if N >= Length(FSlots) then
      Break;
    FSlots[N]:= FLines.Count;
    Inc(N);
    FLines.Delete(0);
  end;
end;

{ S3: the loop condition bounds the counter by the array itself. }
procedure TControls.LoopBoundedByArray;
var
  N: Integer;
begin
  N:= 0;
  while (N <= High(FSlots)) and (FLines.Count > 0) do
  begin
    FSlots[N]:= FLines.Count;
    Inc(N);
    FLines.Delete(0);
  end;
end;

{ S4: the counter is compared with a count field before the access (class invariant shape): not positive
  evidence; the OFF sweep index-possibly-out-of-range keeps it. }
procedure TControls.ComparedIndex;
var
  I: Integer;
  Found: Boolean;
begin
  I:= 1;
  Found:= False;
  while (I <= FCellCount) and not Found do
  begin
    Found:= FCells[I] = 0;
    Inc(I);
  end;
end;

{ S5: a dynamic array is not a fixed-size array. }
procedure TControls.DynamicAppend;
var
  N: Integer;
begin
  N:= 0;
  SetLength(FDyn, 10);
  while FLines.Count > 0 do
  begin
    FDyn[N]:= FLines.Count;
    Inc(N);
    FLines.Delete(0);
  end;
end;

{ S6: a for counter is not a step counter. }
procedure TControls.ForCounter;
var
  I: Integer;
begin
  for I:= 1 to FCellCount do
    FCells[I]:= 0;
end;

{ S7: the counter's declared subrange equals the array's range -- capacity by type. }
procedure TControls.SubrangeCounter;
var
  N: TCounter100;
  Arr: array [0 .. 100] of Integer;
begin
  N:= 0;
  while FLines.Count > 0 do
  begin
    Arr[N]:= FLines.Count;
    Inc(N);
    FLines.Delete(0);
  end;
  if N > 0 then
    FSlots[0]:= Arr[N - 1];
end;

{ S8: a count copy behind a non-empty test. }
procedure TControls.GuardedCountCopy;
var
  I: Integer;
begin
  if FCellCount > 0 then
  begin
    I:= FCellCount;
    FCells[I]:= 0;
  end;
end;

{ S9: a parameter index is the caller's contract, not evidence. }
procedure TControls.ParamIndex(pIndex: Integer);
begin
  FSlots[pIndex]:= 0;
end;

{ The writer that makes FCellCount a count (stepped), behind a capacity test. }
procedure TControls.AddCell(pValue: Integer);
begin
  if FCellCount < High(FCells) then
  begin
    Inc(FCellCount);
    FCells[FCellCount]:= pValue;
  end;
end;

{ S10: a copy of a LOCAL that this routine never steps (a binary-search bound) is not a count copy, even
  when another routine steps a local of the same name. }
function TControls.LocalCopy(pKey: Integer): Boolean;
var
  A, B, I: Integer;
begin
  A:= 1;
  B:= FCellCount;
  while A + 1 < B do
  begin
    I:= (A + B) div 2;
    if pKey < FCells[I] then
      B:= I
    else
      A:= I;
  end;
  Result:= FCells[B] = pKey;
end;

{ S11: the count copy is a clamp of an index that was compared with the count. }
function TControls.ClampedCopy(pAt: Integer): Integer;
var
  K: Integer;
begin
  K:= pAt + 1;
  if K > FCellCount then
    K:= FCellCount;
  Result:= FCells[K];
end;

end.