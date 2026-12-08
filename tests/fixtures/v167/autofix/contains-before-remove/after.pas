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
    D.Remove(K);
    D.Remove('lit');
  finally
    D.Free;
  end;
end;

end.