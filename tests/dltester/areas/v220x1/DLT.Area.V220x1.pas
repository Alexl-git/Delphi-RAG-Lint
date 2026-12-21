unit DLT.Area.V220x1;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 X1: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220x1": a bare routine name used as a member-access receiver, when the name is an
/// overload set of one zero-argument function and procedures, types from the function.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220x1.OverloadReceiver;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 X1: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
