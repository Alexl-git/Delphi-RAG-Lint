unit DLT.Area.V170btestconvt;  // dl:ok unit-used-by-no-unit@9718 -- REVIEWED 2026-12-18 TESTCONVT: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v170btestconvt": the twins of lane TESTCONVT (1.70b, runners m-z ranks 109-120): the four recv-undecidable runners, run_output_caps and run_plugin_library_timeout_guard.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170t.RecvAgreedVisible,
  DLT.V170t.RecvHelperReceivers,
  DLT.V170t.RecvIntrinsicLatebound,
  DLT.V170t.RecvUndecidableClasses,
  DLT.V170t.OutputCaps,
  DLT.V170t.PluginLibraryTimeoutGuard;

end.
