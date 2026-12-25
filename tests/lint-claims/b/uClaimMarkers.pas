unit uClaimMarkers;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

var
  MarkedCount: Integer;

implementation

procedure Touch;
begin
  MarkedCount:= 1; // dl:ok self-assignment //~T:marker-unused
  MarkedCount:= 2; // dl:ok empty-except -- checked by hand //~G:marker-unused
  MarkedCount:= MarkedCount; // dl:ok self-assignment //~N:marker-unused
  MarkedCount:= 3; // plain remark //~N:marker-unused
end;

initialization
  Touch;

end.
