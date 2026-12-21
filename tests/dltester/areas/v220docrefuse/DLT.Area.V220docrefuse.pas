unit DLT.Area.V220docrefuse;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 DOCREFUSE: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220docrefuse": the outbound E-DOC-REFUSE guard judges a lost callee by the caller's build.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220docrefuse.CalleeUnit;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 DOCREFUSE: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
