unit DLT.Area.V220r22c;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 R22C: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220r22c": receivers typed through call chains -- helper results, overload sets with
/// one result type, Low / High / Copy results, and inline locals typed by function results and cast chains.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220r22c.ChainTypes;  // dl:ok unused-unit-in-uses@82f5 -- REVIEWED 2026-12-21 R22C: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.