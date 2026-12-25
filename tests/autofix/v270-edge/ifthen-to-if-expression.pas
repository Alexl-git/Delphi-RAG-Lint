unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Variants;

function Next(var N: Integer): Integer;
begin
  Inc(N);
  Result:= N;
end;

procedure One(C: Boolean; I: Integer; D: Double);
var
  V: Variant;
  S: string;
  E: Extended;
  W: Int64;
  K: Cardinal;
begin
  K:= 4000000000;
  if C then V:= I else V:= D;
  Writeln(TVarData(V).VType);
  if C then S:= 'x' else S:= 'long';
  Writeln(S);
  if C then E:= I else E:= D;
  Writeln(E:0:2);
  if C then W:= K else W:= I;
  Writeln(W);
  if C then W:= Next(I) else W:= Next(I) + 10;
  Writeln(W, ' ', I);
end;

procedure Run;
begin
  One(True, 16777217, 0.5);
  One(False, -1, 0.5);
end;

end.
