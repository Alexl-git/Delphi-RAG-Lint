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
  X:= X; Writeln('two on a line');
  Writeln('first'); X:= X;
  Writeln('left'); X:= X; Writeln('right');
  X:= X; ABox.Size:= ABox.Size;
  X:= X;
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
  X:= X; // a note
  X:= X; { a note }
  X:= X; // dl:ok magic-literal -- reviewed
  { before } X:= X;
  case X of
    1: X:= X;
    2: Writeln('two');
    5:
      X:= X;
    6: begin X:= X; Writeln('six'); end;
  else
    X:= X;
  end;
  X:=
    X;
  X:=
    X; Writeln('after a two-line statement');
  begin X:= X end;
  A[0]:= A[0];
  Writeln(A[0] + A[1]);
  X:= X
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
