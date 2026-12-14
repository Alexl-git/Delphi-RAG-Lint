unit DLT.Area.V169alias;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-10 EXT169-ALIAS: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169alias": tests of the 1.69 lane EXT169-ALIAS (G-57 alias facts).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169alias.AliasFacts,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-10 EXT169-ALIAS: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169alias.Alias2,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 EXT169-ALIAS2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169alias.GateProxy;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-10 EXT169-ALIAS: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
