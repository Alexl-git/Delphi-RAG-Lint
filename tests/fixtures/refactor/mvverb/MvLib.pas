unit MvLib;

interface

/// <summary>Doubles N.</summary>
function Twice(N: Integer): Integer;
function Keep(N: Integer): Integer;

implementation

function Twice(N: Integer): Integer;
begin
  Result := N * 2;
end;

function Keep(N: Integer): Integer;
begin
  Result := N;
end;

end.
