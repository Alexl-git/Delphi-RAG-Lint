unit DLT.Area.V171reparsea;

/// <summary>Area manifest "v171reparsea": tests of the 1.71 lane REPARSEA (tools\reparse-libraries.ps1
/// phase A: failure path and job budget, driven with a stub engine).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V171reparsea.Scheduler;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 REPARSEA: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.