unit uClaimWarnBack;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

implementation

{$WARNINGS OFF} //~N:warnings-off
{$HINTS OFF} //~N:hints-off
procedure Quiet;
begin
  if False then
    Quiet;
end;
{$HINTS ON}
{$WARNINGS ON}

initialization
  Quiet;

end.
