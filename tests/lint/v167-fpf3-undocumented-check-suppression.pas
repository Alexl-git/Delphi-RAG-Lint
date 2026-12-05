unit V167FpF3UndocCheckSupp;

{ FP-F3 (1.67): a comment that FOLLOWS the directive on its own line is the reason too (MEASURE-ON: 1 FP). }

interface

implementation

procedure SameLine;
begin
  Inc(GCount);
  {$R-} // bounds proven by the caller
  Inc(GCount);
  {$Q-} { hash arithmetic wraps on purpose }
  Inc(GCount);
  {$OVERFLOWCHECKS OFF} (* rolling hash: mod 2^64 *)
  Inc(GCount);
  {$RANGECHECKS OFF}  // the table is sized by construction
  Inc(GCount);
end;

procedure Bare;
begin
  Inc(GCount);
  {$R-}
  Inc(GCount);
end;

procedure Last;
begin
  Inc(GCount);
  {$Q-}
end;

procedure Pair;
begin
  Inc(GCount);
  {$R-}{$Q-}
  Inc(GCount);
end;

end.