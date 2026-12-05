unit AfUnit;

interface

procedure RunAll;

implementation

{ REVFIX-166 (REV-166 should-fix 2): a string is 1-based; `Length(S) - 1 downto 0` would still read S[0] and now skip the
  last character, so loop-off-by-one declines both Length shapes on a string. }
function Rev(const pS: string): string;
var
  I: Integer;
begin
  Result:= '';
  for I:= Length(pS) downto 0 do
    Result:= Result + pS[I];
end;

function Sum(const pS: string): Integer;
var
  I: Integer;
begin
  Result:= 0;
  for I:= 1 to Length(pS) + 1 do
    Result:= Result + Ord(pS[I]);
end;

procedure RunAll;
begin
  if (Rev('ab') = '') and (Sum('ab') < 0) then Exit;
end;

end.
