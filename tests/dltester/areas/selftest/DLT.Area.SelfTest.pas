unit DLT.Area.SelfTest;  // dl:ok unit-used-by-no-unit@8c58 -- REVIEWED 2026-12-02 DTEST0: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "selftest": linking this unit registers every fixture of the
/// area (each test unit registers itself in its initialization).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included; a NEW area is one line in a
/// DLTesterN.dpr, added by INT.</remarks>

interface

implementation

uses
  DLT.SelfTest.Harness,  // dl:ok unused-unit-in-uses@5574 -- REVIEWED 2026-12-02 DTEST0: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.SelfTest.RegistryDuplicate,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-09 TAILS168C: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.SelfTest.RuleQueryCache;  // dl:ok unused-unit-in-uses@044a -- REVIEWED 2026-12-02 DTEST0: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
