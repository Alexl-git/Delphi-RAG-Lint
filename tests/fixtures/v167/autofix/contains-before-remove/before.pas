unit RcfUnit;

interface

procedure RunAll;

implementation

uses
  System.Generics.Collections;

procedure RunAll;
var
  D: TDictionary<string, Integer>;
  K: string;
begin
  D := TDictionary<string, Integer>.Create;
  try
    K := 'a';
    D.Add(K, 1);
    if D.ContainsKey(K) then D.Remove(K);
    if D.ContainsKey('lit') then
    begin
      D.Remove('lit');
    end;
  finally
    D.Free;
  end;
end;

end.