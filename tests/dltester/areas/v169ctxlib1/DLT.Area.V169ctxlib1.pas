unit DLT.Area.V169ctxlib1;

/// <summary>Area manifest "v169ctxlib1": tests of the 1.69 lane CTXLIB1 (library DB default for
/// MCP get_context_bundle).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169ctxlib1.McpLibraryDefault;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 CTXLIB1: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.