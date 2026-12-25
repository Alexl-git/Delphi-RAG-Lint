unit Fixture;

interface

procedure Run;

implementation

type
  TBox = class
    Size: Integer;
  end;

procedure Work(X: Integer; ABox: TBox);
var
  A: array[0..1] of Integer;
begin
  A[0]:= X;
  A[1]:= X;
  Writeln('two on a line');
  Writeln('first');
  Writeln('left'); Writeln('right');
  ABox.Size:= ABox.Size;
  if X > 100 then X:= X;
  Writeln('after a single-line if');
  if X > 100 then
    X:= X;
  Writeln('after a two-line if');
  if X > 100 then // why
    X:= X;
  Writeln('after a comment');
  if X < 100 then Writeln('then') else X:= X;
  Writeln('after an else');
  if X > 100 then X:= X else Writeln('else');
  while X > 100 do X:= X;
  Writeln('after a while');
  // a note
  { a note }
  X:= X; // dl:ok magic-literal -- reviewed
  { before }
  case X of
    1: X:= X;
    2: Writeln('two');
    5:
      X:= X;
    6: begin Writeln('six'); end;
  else
    X:= X;
  end;
  X:=
    X; Writeln('after a two-line statement');
  begin end;
  Writeln(A[0] + A[1]);
end;

procedure Run;
var
  Box: TBox;
begin
  Box:= TBox.Create;
  try
    Work(1, Box);
    Work(6, Box);
  finally
    Box.Free;
  end;
end;

end.
