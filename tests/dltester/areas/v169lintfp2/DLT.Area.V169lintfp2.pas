unit DLT.Area.V169lintfp2;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-15 LINT-FP2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169lintfp2": tests of the 1.69 lane LINT-FP2 (duplicate-global-decl routine bodies,
/// read-never-assigned record methods, used-before-assignment dynamic arrays).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169lintfp2.RoutineBodies,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-15 LINT-FP2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169lintfp2.RecordMethods,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-15 LINT-FP2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169lintfp2.DynArrays;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-15 LINT-FP2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.