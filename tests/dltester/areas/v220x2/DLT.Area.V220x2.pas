unit DLT.Area.V220x2;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 X2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220x2": namespace segments of a dotted unit name, compiler intrinsics under the
/// `System.` qualifier, and same-arity overloads told apart by a string argument.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220x2.Receivers;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 X2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
