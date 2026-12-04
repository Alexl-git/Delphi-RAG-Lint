unit FMClean;

interface

/// <summary>Adds one.</summary>
/// <param name="pA">Any value.</param>
/// <returns>pA plus one.</returns>
function AddOne(pA: Integer): Integer;

implementation

function AddOne(pA: Integer): Integer;
begin
  Result:= pA + 1;
end;

end.
