unit DLT.Area.V250fpfix256;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v250 FPFIX25-6: area manifest, listed by the tester program only

/// <summary>Area manifest "v250fpfix256": side-effect-in-short-circuit skips a callee that only joins path text
/// (TPath.Combine) and still reports a TFile.Delete and a TFile.WriteAllText.</summary>

interface

implementation

uses
  DLT.V250fpfix256.EffectShapes;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
