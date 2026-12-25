unit Fixture;

interface

procedure Run;

implementation

procedure A;
var
  U: Integer; { c } K: Integer;
begin
  K:= 1;
  Writeln('a ', K);
end;

procedure B; var
  U: Integer;
begin
  Writeln('b');
end;

procedure C; var U: Integer; begin Writeln('c'); end;

procedure D;
var U: Integer; K: Integer;
begin
  K:= 2;
  Writeln('d ', K);
end;

procedure E;
var
  U: Integer; // a note
  V: Integer; (* c *) K: Integer;
begin
  K:= 3;
  Writeln('e ', K);
end;

procedure F;
const Z = 1; var
  U: Integer;
begin
  Writeln('f ', Z);
end;

procedure Run;
begin
  A;
  B;
  C;
  D;
  E;
  F;
end;

end.
