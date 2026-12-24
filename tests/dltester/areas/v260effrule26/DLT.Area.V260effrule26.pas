unit DLT.Area.V260effrule26;  // dl:ok unit-used-by-no-unit@3d34 -- REVIEWED 2026-12-24 SELFLZ26: area manifest, listed by the tester program only

/// <summary>Area manifest "v260effrule26": side-effect-in-short-circuit is silent for a callee that only runs
/// TRegEx.IsMatch and for one whose every own write fills a keyed cache, and still fires on a real own-field write.
/// </summary>

interface

implementation

uses
  DLT.V260effrule26.CacheFill,
  DLT.V260effrule26.QueryMemo;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
