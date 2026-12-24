unit DLT.Area.V250x6parenless25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 X6PARENLESS25: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250x6parenless25": uses order decides which used units' zero-argument functions join an
/// own-unit overload set for a parenless receiver read.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V250x6parenless25.ParenlessOrder;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 X6PARENLESS25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.