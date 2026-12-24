unit DLT.Area.Ps2606a;  // dl:ok unit-used-by-no-unit@eda1 -- REVIEWED 2026-12-24 SELFLZ26: area manifest, listed by the tester program only

/// <summary>Area manifest "ps2606a" (PS26-06A, 2.6): the DLTester twin of run_feature_registry_guard.ps1 and the controls of the native extractor version guard (DLT.T4fs1.ExtractorVersionGuard). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>The registry twin runs the engine under test and featuregen over this checkout and refreshes the gitignored plugin index of this checkout, as the runner did; the extractor controls work on a scratch copy of src\.</remarks>

interface

implementation

uses
  DLT.Ps2606a.ExtractorGuardControls,
  DLT.Ps2606a.FeatureGenEnsure,
  DLT.Ps2606a.FeatureRegistryGuard;

end.