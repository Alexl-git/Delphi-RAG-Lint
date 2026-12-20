unit DLT.Area.V210mcptools;

/// <summary>Area manifest "v210mcptools": the MCP tools that are a command-line verb.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210mcptools.CliTools;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.