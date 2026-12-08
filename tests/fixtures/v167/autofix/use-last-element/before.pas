unit RcfUnit;

interface

procedure RunAll;

implementation

uses
  System.Classes, System.Generics.Collections;

procedure RunAll;
var
  L: TList<Integer>;
  P: TList;
  X: Integer;
  Q: Pointer;
begin
  L := TList<Integer>.Create;
  P := TList.Create;
  try
    L.Add(1);
    P.Add(nil);
    X := L[L.Count - 1];
    Q := P[P.Count - 1];
    if (X = 1) and (Q = nil) then L.Add(X);
  finally
    P.Free;
    L.Free;
  end;
end;

end.