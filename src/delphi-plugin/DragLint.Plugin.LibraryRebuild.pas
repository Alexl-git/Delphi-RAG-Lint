unit DragLint.Plugin.LibraryRebuild;

/// <summary>The job of the menu item "Rebuild Library Index": the question and the command, without ToolsAPI, so the tests run it.</summary>

interface

uses
  System.SysUtils,
  DragLint.Plugin.JobQueue;

/// <summary>Asks, and when the answer is yes, makes the job that reads the library index of a platform again.</summary>
/// <param name="pExe">The engine.</param>
/// <param name="pPlatform">The platform of RAD Studio; it must have a library index (LibraryRebuildArgs is not '').</param>
/// <param name="pAsk">Shows the question; True is Yes.</param>
/// <returns>The job, which the caller completes (OnPreRun, OnDone) and gives to the queue; nil when the answer is no.</returns>
/// <remarks>Cancel in the status strip asks the engine to stand down; the same command then goes on where it stopped.</remarks>
function NewLibraryRebuildJob(const pExe, pPlatform: string; const pAsk: TFunc<string, Boolean>): TDragLintJob;

implementation

uses
  DragLint.Plugin.DiagnoseText;

const
  { a platform library is read in up to an hour; advisory for a non-streaming job }
  LIBRARY_REBUILD_MS = 2 * 60 * 60 * 1000;
  { after Cancel the engine has this long to finish its file or roll its step back, then it is killed }
  STAND_DOWN_GRACE_MS = 90 * 1000;

function NewLibraryRebuildJob(const pExe, pPlatform: string; const pAsk: TFunc<string, Boolean>): TDragLintJob;
begin
  if not pAsk(LibraryRebuildQuestion(pPlatform)) then Exit(nil);
  Result:= TDragLintJob.Create;
  Result.Kind         := jkReindex;
  Result.Title        := 'Rebuild Library Index ' + pPlatform;
  Result.CoalesceKey  := 'reindex-library:' + pPlatform.ToLower;
  Result.CmdLine      := Format('"%s" %s', [pExe, LibraryRebuildArgs(pPlatform)]);
  Result.TimeoutMs    := LIBRARY_REBUILD_MS;
  Result.CancelGraceMs:= STAND_DOWN_GRACE_MS;
end;

end.
