unit Fixture;

interface

procedure Run;

implementation

procedure Say(const AText: string);
begin
  Write(AText, ' ');
end;

function Yes: Boolean;
begin
  Say('yes?');
  Result:= True;
end;
procedure Plain(A: Boolean);
begin
  if not A then
    Say('p1')
  else
    Say('p2');
end;

procedure OneLine(A: Boolean);
begin
  if not A then Say('o1') else Say('o2'); // both cases
end;

procedure Blocks(A: Boolean);
begin
  if not A then
  begin
    Say('b1');
    Say('b2');
  end
  else
  begin
    Say('b3');
  end; // if
end;

procedure BlockThenLine(A: Boolean);
begin
  if not A then begin
    Say('k1');
    Say('k2');
  end else
    Say('k3');
end;

procedure LineThenBlock(A: Boolean);
begin
  if not A then
    Say('l1')
  else begin
    Say('l2');
    Say('l3');
  end;
end;

procedure Aligned(A: Boolean);
begin
  if not A then Say('a1' +
                    'a2')
           else Say('a3');
end;

procedure Comments(A: Boolean);
begin
  if not A then // nothing there
    Say('c1') // first
  else // something there
    { two lines
      of text }
    Say('c2'); // second
  Say('c3');
end;

procedure InBlock(A: Boolean);
begin
  if not A then begin
    Say('i1'); // not A
  end
  else begin
    // A
    Say('i2');
  end
end;

procedure NoSemicolon(A: Boolean);
begin
  if not A then
    Say('n1')
  else
    Say('n2')
end;

procedure Parens(A, B: Boolean);
begin
  if not (A and B) then Say('q1') else Say('q2');
  if not(A)then Say('q3') else Say('q4');
  if not ((A)) then Say('q5') else Say('q6');
  if not (A or
          B) then
    Say('q7')
  else
    Say('q8');
  if not (A = B) then Say('q9') else Say('q0');
end;

procedure Double(A: Boolean);
begin
  if not not A then Say('d1') else Say('d2');
  if not (not A) then Say('d3') else Say('d4');
  if not (not not A) then Say('d5') else Say('d6');
end;

procedure Nested(A, B, C: Boolean);
begin
  if not A then
  begin
    Say('e1');
    if not B then
      Say('e2')
    else
      Say('e3');
  end
  else
  begin
    if not C then Say('e4') else Say('e5');
    if B then
      if not C then
        Say('e6')
      else
        Say('e7');
  end;
end;

procedure InsideThen(A, B: Boolean);
begin
  if B then
    if not A then
      Say('f1')
    else
      Say('f2')
  else
    Say('f3');
end;

procedure ThenIsIfElse(A, B: Boolean);
begin
  if not A then
    if B then Say('g1') else Say('g2')
  else
    Say('g3');
end;

procedure Arms(A: Boolean; N: Integer);
begin
  case N of
    0: if not A then Say('h1') else Say('h2');
    1:
      if not A then
        Say('h3')
      else
        Say('h4');
  else
    if not A then Say('h5') else Say('h6');
  end;
  repeat
    if not A then Say('h7') else Say('h8')
  until True;
end;

procedure Loop(A, B: Boolean);
begin
  if not A then
    Say('m1')
  else
    while True do
      if B then Break else Exit;
  Say('m2');
end;

procedure Calls;
begin
  if not Yes then Say('j1') else Say('j2');
end;

procedure Run;
var
  A, B: Boolean;
begin
  for A:= False to True do
  begin
    Plain(A);
    OneLine(A);
    Blocks(A);
    BlockThenLine(A);
    LineThenBlock(A);
    Aligned(A);
    Comments(A);
    InBlock(A);
    NoSemicolon(A);
    Double(A);
    Arms(A, 0);
    Arms(A, 1);
    Arms(A, 2);
    for B:= False to True do
    begin
      Parens(A, B);
      Loop(A, B);
      Nested(A, B, False);
      Nested(A, B, True);
      InsideThen(A, B);
      ThenIsIfElse(A, B);
    end;
  end;
  Calls;
end;

end.
