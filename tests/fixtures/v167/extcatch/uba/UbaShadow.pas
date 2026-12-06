unit UbaShadow;

interface

procedure P;
procedure Q;

implementation

const
  SYN = 'a';
  CNT = 'b';
var
  I: Integer = 3;

function Lines(const pText: string): TArray<string>;
begin
  Result:= [pText];
end;

procedure P;
begin
  var Syn:= Lines(SYN);
  if Length(Syn) = 0 then
    Exit;
  var Cnt:= Length(Lines(
    CNT));
  var A:= Cnt; Write(A);
end;

procedure Q;
var
  Y: Integer;
begin
  for var I := 0 to I do
    Write(I);
  var Z:= Y;
  Write(Z);
end;

end.