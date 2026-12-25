unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Generics.Collections;

var
  Calls: Integer;

function Table(D: TDictionary<string, Integer>): TDictionary<string, Integer>;
begin
  Inc(Calls);
  Result:= D;
end;

procedure One(D: TDictionary<string, Integer>; const K: string);
begin
  if D.ContainsKey(K) then D.Remove(K);
  Writeln(D.Count);
  if Table(D).ContainsKey(K) then Table(D).Remove(K);
  Writeln(D.Count, ' ', Calls);
end;

procedure Run;
var
  D: TDictionary<string, Integer>;
begin
  D:= TDictionary<string, Integer>.Create;
  try
    One(D, '');
    D.Add('a', 1);
    One(D, 'b');
    One(D, 'a');
  finally
    D.Free;
  end;
end;

end.
