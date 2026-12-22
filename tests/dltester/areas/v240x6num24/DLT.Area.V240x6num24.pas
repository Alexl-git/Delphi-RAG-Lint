unit DLT.Area.V240x6num24;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-22 X6NUM24: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v240x6num24": uses order decides which used-unit routines join an own-unit overload
/// set before the numeric ranking picks.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V240x6num24.OwnSetOrder;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-22 X6NUM24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
