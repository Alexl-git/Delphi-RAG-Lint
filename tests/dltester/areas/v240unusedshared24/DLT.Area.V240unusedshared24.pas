unit DLT.Area.V240unusedshared24;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v240 UNUSEDSHARED24: area manifest, listed by the tester program only

/// <summary>Area manifest "v240unusedshared24": an unused-unit-in-uses row whose host sits outside the project folder
/// (a shared root) is possible when the removed unit has an initialization, finalization or class constructor.</summary>

interface

implementation

uses
  DLT.V240unusedshared24.SharedHost;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
