unit DLT.Area.V220lintdirhb;

/// <summary>Area manifest "v220lintdirhb": `lint &lt;dir&gt;` stderr heartbeat.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220lintdirhb.Heartbeat;  // dl:ok unused-unit-in-uses@649b -- REVIEWED 2026-12-21 LZ22-7: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
