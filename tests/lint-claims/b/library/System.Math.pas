unit System.Math;

/// <summary>Stand-in for the platform library in the claim tests: own declarations, only what the marks need.</summary>

interface

function Power(const Base, Exponent: Double): Double;

implementation

function Power(const Base, Exponent: Double): Double;
begin
  Result:= Base * Exponent;
end;

end.