unit DLT.Area.V240outdefault24;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-22 v240 OUTDEFAULT24: area manifest, listed by the tester program only

/// <summary>Area manifest "v240outdefault24": the IDE plugin never passes one variable as both the const default and
/// the out value of DLAskText (an out string is cleared on entry, so the dialog default would arrive empty).</summary>

interface

implementation

uses
  DLT.V240outdefault24.AskText;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
