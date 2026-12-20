unit DLT.Area.V171usessuffix;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-20 USESSUFFIX: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v171usessuffix": a bare used-unit name carried by several dotted units is bound by the
/// project's own unit scope names.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V171usessuffix.UsesOrder,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 USESSUFFIX: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V171usessuffix.ScopeOrder;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 USESSUFFIX: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.