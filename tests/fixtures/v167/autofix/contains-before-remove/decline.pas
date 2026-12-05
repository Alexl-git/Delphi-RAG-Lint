unit RcfUnit;

interface

procedure RunAll;

implementation

uses
  System.Generics.Collections;

var
  GN: Integer;

function NextKey: string;
begin
  Inc(GN);
  Result := 'k' + Chr(Ord('0') + GN mod 10);
end;

procedure RunAll;
var
  D: TDictionary<string, Integer>;
begin
  D := TDictionary<string, Integer>.Create;
  try
    if D.ContainsKey(NextKey) then D.Remove(NextKey);
    if D.ContainsKey(NextKey + 'x') then D.Remove(NextKey + 'x');
  finally
    D.Free;
  end;
end;

end.