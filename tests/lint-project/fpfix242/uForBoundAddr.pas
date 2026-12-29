unit uForBoundAddr;

{ for-bound-modified-in-body: the address of an element indexed by the loop variable is no change of it. }

interface

procedure TakePtr(P: PInteger);
procedure ElementAddress(N: Integer);
procedure TwoLoops(N: Integer);
procedure BoundAddress(N: Integer);
procedure BoundWrite(N: Integer);

implementation

procedure TakePtr(P: PInteger);
begin
  P^ := 0;
end;

procedure ElementAddress(N: Integer);
var
  I: Integer;
  A: array[1..10] of Integer;
begin
  for I := 1 to N do
    TakePtr(@A[I]);
end;

procedure TwoLoops(N: Integer);
var
  I: Integer;
  A: array[1..10] of Integer;
begin
  for I := 1 to N do
    A[I] := N;
  for I := 1 to N do
    TakePtr(@A[I]);
end;

procedure BoundAddress(N: Integer);
var
  I: Integer;
begin
  for I := 1 to N do // silent since 2.12: an address shows no change
    TakePtr(@N);
end;

procedure BoundWrite(N: Integer);
var
  I: Integer;
begin
  for I := 0 to N do // HIT the bound is assigned
    N := N - 1;
end;

end.
