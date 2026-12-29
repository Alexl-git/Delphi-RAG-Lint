unit uNot;

interface

function Differs(AShown, AWanted: Boolean): Boolean;
function Missing(ACount, ALimit: Integer): Boolean;

implementation

function Differs(AShown, AWanted: Boolean): Boolean;
begin
  Result := not AShown = AWanted; // OK not-comparison-precedence
end;

function Missing(ACount, ALimit: Integer): Boolean;
begin
  Result := not ACount = ALimit; // HIT not-comparison-precedence
end;

end.
