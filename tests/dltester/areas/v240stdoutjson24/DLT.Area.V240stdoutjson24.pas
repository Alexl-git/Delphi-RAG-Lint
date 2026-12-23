unit DLT.Area.V240stdoutjson24;

/// <summary>Area manifest "v240stdoutjson24": lint-all prints its progress notes to stdout only on the text path;
/// under --json, --format sarif and --preview-json stdout is one document and nothing else.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): the lane that owns the area edits only the files under its folder.</remarks>

interface

implementation

uses
  DLT.V240stdoutjson24.Stdout;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 STDOUTJSON24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
