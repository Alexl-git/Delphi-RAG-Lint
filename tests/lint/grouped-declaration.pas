unit GroupedDeclaration;

interface

type
  TRec = class
  private
    FA, FB: Integer;  // HIT
    FC: Integer;  // MISS
  end;

procedure P(A, B: Integer);  // MISS
procedure Q(A: Integer; B: Integer);  // MISS

implementation

procedure P(A, B: Integer);  // MISS
var
  i, j: Integer;  // HIT
  k: Integer;  // MISS
begin
  i := A;
  j := B;
  k := i + j;
  if k > 0 then Exit;
end;

procedure Q(A: Integer; B: Integer);  // MISS
var
  n: Integer;  // MISS
begin
  n := A + B;
  if n > 0 then Exit;
end;

end.