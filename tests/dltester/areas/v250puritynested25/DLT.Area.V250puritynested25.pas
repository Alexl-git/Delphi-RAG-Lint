unit DLT.Area.V250puritynested25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v250 PURITYNESTED25: area manifest, listed by the tester program only

/// <summary>Area manifest "v250puritynested25": the purity stage does not score as writing global state
/// (1) a nested routine's write to a by-value parameter of the routine around it (the enclosing frame), and
/// (2) a call to a System runtime-error routine (System.Error ...: the raise path). Positive controls stay 'g'.</summary>

interface

implementation

uses
  DLT.V250puritynested25.Nested;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
