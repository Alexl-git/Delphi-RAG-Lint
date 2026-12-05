unit V167FpF3RedundantBeginEnd;

{ FP-F3 (1.67): redundant-begin-end reports only a begin..end whose lone statement is simple or fits on one line.
  A multi-line if / case / loop / try / with or a multi-line anonymous method keeps its brackets (MEASURE-ON: 21 NOISE). }

interface

implementation

procedure P(X: Integer; const S: string);
var
  I: Integer;
  F: TProc;
begin
  for I := 1 to 3 do
  begin
    if X > I then
      Inc(X)
    else if X < I then
      Dec(X)
    else
      X := 0;
  end;
  while X > 0 do
  begin
    case X of
      1: Dec(X);
    else
      X := 0;
    end;
  end;
  if X > 1 then
  begin
    F := procedure
      begin
        Inc(X);
      end;
  end;
  if X > 6 then
  begin
    try
      Inc(X);
    finally
      Dec(X);
    end;
  end
  else
  begin
    for I := 1 to 2 do
      Inc(X);
  end;
  if X > 2 then
  begin
    if X > 3 then Inc(X) else Dec(X);
  end;
  for I := 1 to 2 do
  begin
    Writeln(S,
      I);
  end;
  while X > 9 do
  begin
    Dec(X);
  end;
  if X > 7 then
  begin
    Inc(X);
  end
  else
  begin
    Dec(X);
    Dec(X);
  end;
  if X > 8 then
  begin
    Inc(X);
    Inc(X);
  end
  else
  begin
    Dec(X);
  end;
end;

end.
