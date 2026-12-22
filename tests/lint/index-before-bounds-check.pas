unit index_before_bounds_check;

interface

implementation

procedure Check(A: TArray<Integer>; I: Integer);
begin
  if (A[I] > 0) and (I < Length(A)) then Exit;
  if (I < Length(A)) and (A[I] > 0) then Exit;
end;

end.
