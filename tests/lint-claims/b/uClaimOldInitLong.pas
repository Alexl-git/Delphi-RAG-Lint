unit uClaimOldInitLong;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

var
  Started: Boolean;

implementation

procedure Start;
begin
  Started:= True;
end;

begin //~V:legacy-init
  if not Started then
    Start;
end.
