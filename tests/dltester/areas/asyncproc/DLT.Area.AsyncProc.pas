unit DLT.Area.AsyncProc;

/// <summary>Area manifest "asyncproc": the unit tests of TDLAsyncProcess (DLT.Process, the asynchronous child start) and the twin of run_v161_GATE.ps1 that needs it.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.AsyncProc.Process,
  DLT.AsyncProc.ProcessLog,
  DLT.AsyncProc.SharedFixture,
  DLT.AsyncProc.V161Gate;

end.