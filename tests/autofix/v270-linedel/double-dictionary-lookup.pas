unit Fixture;

interface

procedure Run;

implementation

uses
  System.Generics.Collections;

procedure A(D: TDictionary<string, Integer>; const K: string);
var
  V: Integer;
begin
  V:= 0;
  if D.ContainsKey(K) then
  begin
    V:= D[K];
    Writeln('a ', V);
  end;
  if D.ContainsKey(K) then
  begin
    V:= D[K]; Writeln('b ', V);
  end;
  if D.ContainsKey(K) then
  begin
    V:= D[K]; // a note
    Writeln('c ', V);
  end;
  if D.ContainsKey(K) then V:= D[K];
  Writeln('d ', V);
end;

procedure Run;
var
  D: TDictionary<string, Integer>;
begin
  D:= TDictionary<string, Integer>.Create;
  try
    D.Add('k', 7);
    A(D, 'k');
  finally
    D.Free;
  end;
end;

end.
