unit DLT.Area.V169dfmflaky;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-14 DFMFLAKY: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169dfmflaky": tests of the 1.69 lane DFMFLAKY (dfm-default-component-name gives one
/// count on one index: budget scaled by unit + form, the unit read once, a budget skip named on stderr).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169dfmflaky.Budget;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-14 DFMFLAKY: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
