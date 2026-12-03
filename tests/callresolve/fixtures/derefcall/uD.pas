unit uD;

interface

type
  PRec = ^TRec;
  TRec = record
    M: Integer;
    N: Integer;
    K: Integer;
    L: Integer;
  end;

function F: PRec;
function G(A, B: Integer): PRec;
function Q: Pointer;
procedure Run(P: Pointer);

implementation

var
  R: TRec;

function F: PRec;
begin
  Result := @R;
end;

function G(A, B: Integer): PRec;
begin
  Result := @R;
end;

function Q: Pointer;
begin
  Result := @R;
end;

procedure Run(P: Pointer);
var
  X: Integer;
begin
  X := F()^.M; // D1
  X := G(1, 2)^.N; // D2
  X := PRec(P)^.K; // D3
  X := F().L; // C1
  X := Q()^.M; // N1
  if X > 0 then
    Exit;
end;

end.
