unit DLT.Area.V170bplugin;

/// <summary>Area manifest "v170bplugin": 1.70 lane PLUGIN170B -- the IDE plugin's data-safety, prefill, hold-note, LSP
/// database and report-tab rows.</summary>
/// <remarks>In-process decisions plus source wiring reads; no IDE, no PowerShell.</remarks>

interface

implementation

uses
  DLT.V170bplugin.Unsaved,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170bplugin.HoldNote,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170bplugin.LspManifest,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170bplugin.LspProject,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170bplugin.ReportTab,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170bplugin.OptionsHeading,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170bplugin.PipeReader,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170bplugin.Prefill;  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
