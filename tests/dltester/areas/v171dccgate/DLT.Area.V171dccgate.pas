unit DLT.Area.V171dccgate;

/// <summary>Area manifest "v171dccgate": tests of the 1.71 lane DCCGATE (the DLTester compiler gate: slot count
/// DLTESTER_DCC_SLOTS, announced and bounded waits DLTESTER_DCC_MAX_WAIT_S, no gate for runs that never compile).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V171dccgate.Gate;  // dl:ok unused-unit-in-uses@0277 -- REVIEWED 2026-12-18 DCCGATE: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
