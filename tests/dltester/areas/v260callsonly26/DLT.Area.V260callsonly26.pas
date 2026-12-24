unit DLT.Area.V260callsonly26;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-24 v260 CALLSONLY26: area manifest, listed by the tester program only

/// <summary>Area manifest "v260callsonly26": `query find-callers --calls-only` leaves out the sites that only take the
/// routine's address.</summary>

interface

implementation

uses
  DLT.V260callsonly26.CallsOnly;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
