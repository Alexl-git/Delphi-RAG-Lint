unit DLT.Area.V220reflim2;

/// <summary>Area manifest "v220reflim2": extract-superclass into an EXISTING unit (--base-unit naming a unit of the
/// index) with its cycle refusal, and the MCP tool's base_unit parameter.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220reflim2.Superclass;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 REFLIM2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
