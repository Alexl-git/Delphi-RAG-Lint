unit DLT.Area.V170libwarn;

/// <summary>Area manifest "v170libwarn": tests of the 1.70 lane LIBWARN (lint-all names the library-dependent
/// rules it could not run, or ran blind, when no platform library is attached).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170libwarn.NotRun;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 LIBWARN: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
