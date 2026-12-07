unit DLT.Area.T5cs3;  // dl:ok unit-used-by-no-unit@d721 -- REVIEWED 2026-12-07 DTEST5C: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t5cs3": DLTester twins of the plugin test programs run by tests\plugin runners (DTEST5C slice 3, 1.69): fan-out state, index job, job queue holds, LSP non-blocking, fix command, manifest paths, reference DB, process runner. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Each runner compiles a console test program with dcc64; its plugin units link into DLTester1 (DLTester1.dpr lists them from src\delphi-plugin; none needs ToolsAPI / designide), so the program's checks run in-process, one DUnitX test per check. Three twins re-launch DLTester1.exe itself as the program's child (heartbeat, stand-down, fake LSP engine): their unit initializations answer the child switches before DUnitX starts.</remarks>

interface

implementation

uses
  DLT.T5cs3.FanoutState,
  DLT.T5cs3.IndexJob,
  DLT.T5cs3.JobqueueDbHold,
  DLT.T5cs3.JobqueueHold,
  DLT.T5cs3.LspNonblocking,
  DLT.T5cs3.PluginFixCommand,
  DLT.T5cs3.PluginManifestLayoutV2,
  DLT.T5cs3.PluginReferenceDb,
  DLT.T5cs3.ProcrunCancel,
  DLT.T5cs3.ProcrunEmptyExe,
  DLT.T5cs3.ProcrunHeartbeat,
  DLT.T5cs3.ProcrunJobs,
  DLT.T5cs3.ProcrunStanddown,
  DLT.T5cs3.ProcrunTimeout;

end.