unit UseLastElement;

interface

implementation

uses
  System.Classes, System.Generics.Collections;

procedure Run;
var
  L, M: TList<Integer>;
  S: TStringList;
  P: TList;
  X: Integer;
  Q: Pointer;
  A: TArray<Integer>;
begin
  L := TList<Integer>.Create;
  M := TList<Integer>.Create;
  S := TStringList.Create;
  P := TList.Create;
  A := [1];
  X := L[L.Count - 1];
  Q := P[P.Count - 1];
  X := L.Last;
  L[L.Count - 1] := 5;
  X := Length(S[S.Count - 1]);
  X := L[M.Count - 1];
  X := A[Length(A) - 1];
  X := L.Items[L.Count - 1];
  X := X + L[L.Count - 2];
  P.Free;
  S.Free;
  M.Free;
  L.Free;
  if Q = nil then X := 0;
  if X = 0 then Exit;
end;

end.