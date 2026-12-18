unit DLT.Area.TwinTool;

/// <summary>Area manifest "twintool": twins of the dpr-only PowerShell runners (they only compile and run a tests\*Tests.dpr) -- the program's checks ported verbatim and run in process.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.TwinTool.V154ParamModes,
  DLT.TwinTool.V154SqlText;

end.
