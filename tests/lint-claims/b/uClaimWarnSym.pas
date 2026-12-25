unit uClaimWarnSym;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

implementation

{$WARN SYMBOL_DEPRECATED OFF} //~G:warnings-off
{$W-}
{$H+}
procedure Quiet;
begin
  if False then
    Quiet;
end;

initialization
  Quiet;

end.
