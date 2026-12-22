unit DLT.Area.V230xreshelp23;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRESHELP23: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xreshelp23": which library-oracle helper is in scope at a site (namespace-less uses
/// entries, implementation-section helpers of library units and of project copies).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xreshelp23.HelperScope;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRESHELP23: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
