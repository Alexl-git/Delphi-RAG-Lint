unit RcfUnit;

interface

procedure RunAll;

implementation

uses
  System.Classes, System.Generics.Collections;

procedure RunAll;
var
  L: TList<Integer>;
  S: TStringList;
  X: Integer;
begin
  L := TList<Integer>.Create;
  S := TStringList.Create;
  try
    L.Add(1);
    S.Add('a');
    L[L.Count - 1] := 5;
    X := Length(S[S.Count - 1]) + L.Items[L.Count - 1];
    if X = 0 then L.Add(X);
  finally
    S.Free;
    L.Free;
  end;
end;

end.