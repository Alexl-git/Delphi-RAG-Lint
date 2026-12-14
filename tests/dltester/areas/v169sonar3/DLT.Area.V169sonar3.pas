unit DLT.Area.V169sonar3;

/// <summary>Area manifest "v169sonar3": tests of the 1.69 lane SONAR-3 (metrics --duplication SQ-7, taint-ssrf SQ-10 family 1).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169sonar3.Duplication,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 SONAR-3: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169sonar3.Ssrf;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 SONAR-3: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.