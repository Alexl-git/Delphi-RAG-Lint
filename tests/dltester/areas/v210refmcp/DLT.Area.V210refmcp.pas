unit DLT.Area.V210refmcp;

/// <summary>Area manifest "v210refmcp": the plan-only MCP tools of the refactoring verbs.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210refmcp.PlanTools;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
