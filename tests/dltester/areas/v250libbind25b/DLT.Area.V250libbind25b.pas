unit DLT.Area.V250libbind25b;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-24 LIBBIND25-B: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250libbind25b": an overload whose parameter type is nested in its class binds by the
/// argument's type, also when other classes nest a type of the same name.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V250libbind25b.NestedOverloads;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 LIBBIND25-B: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
