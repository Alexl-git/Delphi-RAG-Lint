unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  case X of
    1: begin Write('-'); Writeln('low'); end;
    2: begin Write('-'); Writeln('low'); end;
    3: begin Write('-'); Writeln('mid'); end; // a note
    4: begin Write('-'); Writeln('mid'); end;
    5: begin Write('-'); Writeln('high'); end;
    6: begin Write('-'); Writeln('high'); end; 7: Writeln('seven');
    8: begin Write('-'); Writeln('high'); end; // eight
  end;
end;

procedure Run;
var
  I: Integer;
begin
  for I:= 1 to 8 do A(I);
end;

end.
