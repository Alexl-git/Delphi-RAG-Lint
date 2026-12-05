unit Directives;

interface

{$ZEROBASEDSTRINGS ON}  // NEAR-MISS: before the first routine of the implementation = unit-wide intent

procedure First;
procedure Second;
procedure Third;
procedure Fourth;
procedure Fifth;
procedure Sixth;

implementation

procedure First;
begin
end;

{$POINTERMATH ON}  // FIRE directive-not-restored
procedure Second;
begin
end;

{$B+}  // FIRE directive-not-restored
procedure Third;
begin
end;

{$SCOPEDENUMS ON}  // GOOD: restored below
procedure Fourth;
begin
end;
{$SCOPEDENUMS OFF}

{$R-}  // NEAR-MISS: checks-disabled-directive's line, not this rule
{$WARNINGS OFF}  // NEAR-MISS: warnings-off-not-restored's line, not this rule

{$H-,X-}  // FIRE directive-not-restored
procedure Fifth;
begin
end;

{$IOCHECKS OFF}  // GOOD: restored below by the long form (a short I+ / I- is consumed by the include handling and never seen)
procedure Sixth;
begin
end;
{$IOCHECKS ON}

end.
