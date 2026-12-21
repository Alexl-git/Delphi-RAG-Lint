unit DLT.Area.V230isoguard2;

/// <summary>Area manifest "v230isoguard2": tests of the 2.3 lane ISOGUARD2 (the stray-engine write
/// guard now covers every verb that writes a db a defaults file chose, and the installed-layout
/// exemption is tightened).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230isoguard2.Guard;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 ISOGUARD2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
