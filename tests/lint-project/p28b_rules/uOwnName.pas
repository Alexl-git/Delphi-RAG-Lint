unit uOwnName;

interface

function Factor: Double;
function Total: Double;

implementation

function Factor: Double;
var
  Factor: Double;
begin
  Factor := 1.5;
  Result := Factor / 2;
end;

function Total: Double;
begin
  Total := 2.5;
  if Total > 2 then // HIT
    Writeln(1);
end;

end.
