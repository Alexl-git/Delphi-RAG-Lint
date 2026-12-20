unit GuardedReassign;

interface

type
  TItem = class
  private
    FNext: TItem;
  public
    procedure Run;
    property Next: TItem read FNext;
  end;

  IItem = interface
  end;

  TRec = record
    Tag: Integer;
    procedure Free;
    class function Make: TRec; static;
  end;

procedure PlainReassign;
procedure BorrowedReassign(A, B: TItem);
procedure LoopReassign;
procedure NestedReassign(AFlag: Boolean);
procedure FreedFirst;
procedure NilBefore;
procedure HandedOver;
procedure LinkWalk(AFirst: TItem);
procedure OtherVariable;
procedure ConditionalFree(AOwned: Boolean);
procedure Records;
procedure AssignedInFinally;
procedure CapturedByLambda;
procedure OutParam;
procedure LoopFreed;
procedure SameTryNoFinallyFree;
function NewItem: TItem;

implementation

uses
  System.SysUtils;

var
  GItems: array of TItem;

procedure TItem.Run;
begin
end;

procedure TRec.Free;
begin
end;

class function TRec.Make: TRec;
begin
  Result.Tag := 1;
end;

function NewItem: TItem;
begin
  Result := TItem.Create;
end;

procedure Fill(out AItem: TItem);
begin
  AItem := TItem.Create;
end;

procedure PlainReassign;
var
  X: TItem;
begin
  X := TItem.Create;
  try
    X.Run;
    X := NewItem; // FIRE guarded-variable-reassigned
    X.Run;
  finally
    X.Free;
  end;
end;

procedure BorrowedReassign(A, B: TItem);
var
  O: TItem;
begin
  O := A;
  try
    O := B; // FIRE guarded-variable-reassigned
  finally
    O.Free;
  end;
end;

procedure LoopReassign;
var
  X: TItem;
  I: Integer;
begin
  X := nil;
  try
    for I := 1 to 3 do
    begin
      X := TItem.Create; // FIRE guarded-variable-reassigned
      X.Run;
    end;
  finally
    FreeAndNil(X);
  end;
end;

procedure NestedReassign(AFlag: Boolean);
var
  X: TItem;
begin
  X := TItem.Create;
  try
    if AFlag then
      X := TItem.Create; // FIRE guarded-variable-reassigned
    X.Run;
  finally
    if Assigned(X) then X.Free;
  end;
end;

procedure FreedFirst;
var
  X: TItem;
begin
  X := TItem.Create;
  try
    X.Run;
    X.Free;
    X := TItem.Create; // NEAR-MISS the first one was freed
    X.Run;
  finally
    X.Free;
  end;
end;

procedure NilBefore;
var
  X: TItem;
begin
  X := nil;
  try
    X := TItem.Create; // NEAR-MISS nil before
    X.Run;
  finally
    X.Free;
  end;
end;

procedure HandedOver;
var
  X: TItem;
begin
  X := TItem.Create;
  try
    GItems := GItems + [X];
    X := TItem.Create; // NEAR-MISS the array holds the first one
    X.Run;
  finally
    X.Free;
  end;
end;

procedure LinkWalk(AFirst: TItem);
var
  X: TItem;
begin
  X := AFirst;
  try
    while X <> nil do
      X := X.Next; // NEAR-MISS a walk along the chain
  finally
    X.Free;
  end;
end;

procedure OtherVariable;
var
  X, Y: TItem;
begin
  Y := TItem.Create;
  X := TItem.Create;
  try
    Y := X; // NEAR-MISS the finally does not free Y
    Y.Run;
  finally
    X.Free;
  end;
end;

procedure ConditionalFree(AOwned: Boolean);
var
  X: TItem;
begin
  X := GItems[0];
  try
    X := NewItem; // NEAR-MISS the free depends on an ownership flag
  finally
    if AOwned then X.Free;
  end;
end;

procedure Records;
var
  X: TRec;
begin
  X := TRec.Make;
  try
    X := TRec.Make; // NEAR-MISS a record
  finally
    X.Free;
  end;
end;

procedure AssignedInFinally;
var
  X: TItem;
begin
  X := TItem.Create;
  try
    X.Run;
  finally
    X.Free;
    X := nil; // NEAR-MISS nil after the free
  end;
end;

procedure CapturedByLambda;
var
  X: TItem;
  P: TProc;
begin
  X := TItem.Create;
  try
    P := procedure begin X.Free end;
    P();
    X := TItem.Create; // NEAR-MISS an anonymous method may free it
  finally
    X.Free;
  end;
end;

procedure OutParam;
var
  X: TItem;
begin
  X := TItem.Create;
  try
    Fill(X);
    X := TItem.Create; // NEAR-MISS a call had the variable
  finally
    X.Free;
  end;
end;

procedure LoopFreed;
var
  X: TItem;
  I: Integer;
begin
  X := nil;
  try
    for I := 1 to 3 do
    begin
      FreeAndNil(X);
      X := TItem.Create; // NEAR-MISS freed in each pass
    end;
  finally
    X.Free;
  end;
end;

procedure SameTryNoFinallyFree;
var
  X: TItem;
begin
  X := GItems[0];
  try
    X := GItems[1]; // NEAR-MISS nothing here frees X
    X.Run;
  finally
    SetLength(GItems, 0);
  end;
end;

end.
