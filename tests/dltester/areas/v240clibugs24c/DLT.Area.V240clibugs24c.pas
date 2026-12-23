unit DLT.Area.V240clibugs24c;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v240 CLIBUGS24-C: area manifest, listed by the tester program only

/// <summary>Area manifest "v240clibugs24c": check-ast reads the dotted segments of a unit name as unit names, not as undeclared identifiers.</summary>

interface

implementation

uses
  DLT.V240clibugs24c.DottedUnit;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.