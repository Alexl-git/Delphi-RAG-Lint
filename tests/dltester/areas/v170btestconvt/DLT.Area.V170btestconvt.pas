unit DLT.Area.V170btestconvt;

/// <summary>Area manifest "v170btestconvt": the twins of lane TESTCONVT (1.70b, runners m-z ranks 109-120): the four recv-undecidable runners, run_output_caps and run_plugin_library_timeout_guard.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170t.RecvAgreedVisible,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 TESTCONVT: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170t.RecvHelperReceivers,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 TESTCONVT: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170t.RecvIntrinsicLatebound,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 TESTCONVT: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170t.RecvUndecidableClasses,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 TESTCONVT: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170t.OutputCaps,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 TESTCONVT: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170t.PluginLibraryTimeoutGuard;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 TESTCONVT: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
