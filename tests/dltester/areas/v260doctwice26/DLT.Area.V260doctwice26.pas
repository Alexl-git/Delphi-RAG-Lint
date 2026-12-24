unit DLT.Area.V260doctwice26;  // dl:ok unit-used-by-no-unit@85ec -- REVIEWED 2026-12-24 SELFLZ26: area manifest, listed by the tester program only

/// <summary>Area manifest "v260doctwice26": DOCTWICE26 -- a second `document --apply` changes no byte; stale engine-written tags are reported.</summary>

interface

implementation

uses
  DLT.V260doctwice26.ApplyTwice,  // area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V260doctwice26.StaleTags;   // same

end.
