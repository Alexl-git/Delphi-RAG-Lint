unit DLT.Area.SelfTest;  // dl:ok unit-used-by-no-unit@8c58 -- REVIEWED 2026-12-02 DTEST0: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "selftest": linking this unit registers every fixture of the
/// area (each test unit registers itself in its initialization).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included; a NEW area is one line in a
/// DLTesterN.dpr, added by INT.</remarks>

interface

implementation

uses
  DLT.SelfTest.Companions,
  DLT.SelfTest.FbTurn,
  DLT.SelfTest.CrashGuard,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 FATALGUARD25: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.SelfTest.GuiWatch,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-31 FLAKY316: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.SelfTest.Harness,  // dl:ok unused-unit-in-uses@5574 -- REVIEWED 2026-12-02 DTEST0: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.SelfTest.JsonRequire,  // dl:ok unused-unit-in-uses@33bd -- REVIEWED 2026-12-18 STUBAV: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.SelfTest.RegistryDuplicate,
  DLT.SelfTest.RuleQueryCache,
  DLT.SelfTest.RulesOff,
  DLT.SelfTest.RunNameFilter,
  DLT.SelfTest.AreaReg,
  DLT.SelfTest.UnderLoad,
  DLT.SelfTest.ZeroArea;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 ZEROAREA: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
