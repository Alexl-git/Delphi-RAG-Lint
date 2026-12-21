unit DLT.Area.V220extrnread;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 EXTRNREAD: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220extrnread": readers of refs.external_target that took every target for a library
/// routine, after X2 added the 'intrinsic' and 'namespace' kinds.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220extrnread.Readers;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 EXTRNREAD: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
