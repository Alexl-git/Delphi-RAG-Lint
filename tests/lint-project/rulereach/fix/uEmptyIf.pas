unit uEmptyIf;

{ empty-conditional: one place for each reason the fix gives when it leaves an if alone; the last one is rewritten. A comment inside
  an empty branch would silence the rule, so the words stand above. }

interface

procedure Run(pA, pB: Boolean);

implementation

procedure Run(pA, pB: Boolean);
begin
  // no else
  if pA then;

  // the else is the empty branch
  if pA then
    Writeln('a')
  else;

  // both branches are empty
  if pA then else;

  // a comment behind the else
  if pA then
  else // why
    Writeln('comment');

  // the condition spans lines
  if pA and
    pB then
  else
    Writeln('lines');

  // the if shares a line
  Writeln('x'); if pA then
  else
    Writeln('line');

  // the outer else would belong to the new if
  if pB then
    if pA then
    else
      Writeln('inner')
  else
    Writeln('outer');

  // rewritten
  if pA then
  else
    Writeln('fixed');
end;

end.
