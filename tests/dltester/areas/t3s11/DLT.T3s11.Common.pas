unit DLT.T3s11.Common;

/// <summary>Shared helper of the t3s11 twins (DTEST3 slice 11, 1.67): a BACKGROUND engine run for the runners that start a long-lived engine (`index --watch`, a held `warm-rule-cache`) and observe it from outside while it runs.</summary>
/// <remarks>TDLProcess.Run is run-to-completion, so the run happens on a worker thread; the Job Object of TDLProcess.Run kills the whole process tree at the hard limit, whatever the test does. A twin stands the engine down gracefully (`stop-now --db`) and joins the thread; it never leaves a child running when the test returns. Scratch folders come from TC4Fx.</remarks>

interface

uses
  System.SysUtils,
  System.Classes;

type
  /// <summary>One engine process run on a worker thread through TDLProcess.Run (stdout and stderr of the child are kept by TDLProcess; a twin that wants a log redirects with cmd.exe /c ... &gt; file).</summary>
  TBgRun = class(TThread)
  strict private
    FExe: string;
    FArgs: TArray<string>;
    FWork: string;
    FLimitMs: Cardinal;
    FError: string;
  protected
    /// <summary>Runs the child to its end or to the hard limit; an exception is kept in Error, never raised on the thread.</summary>
    procedure Execute; override;
  public
    /// <summary>Prepares a run; the caller starts it with Start.</summary>
    /// <param name="pExe">The executable (full path, or a name on PATH such as cmd.exe).</param>
    /// <param name="pArgs">The arguments.</param>
    /// <param name="pWork">The working folder of the child.</param>
    /// <param name="pLimitMs">Hard limit: at expiry the whole job is terminated.</param>
    constructor Create(const pExe: string; const pArgs: array of string; const pWork: string; pLimitMs: Cardinal);
    /// <summary>What the run raised instead of ending ('' when it ended normally).</summary>
    property Error: string read FError;
  end;

implementation

uses
  DLT.Process;

constructor TBgRun.Create(const pExe: string; const pArgs: array of string; const pWork: string; pLimitMs: Cardinal);
begin
  inherited Create(True);
  FreeOnTerminate:= False;
  FExe:= pExe;
  FArgs:= nil;
  for var A: string in pArgs do
    FArgs:= FArgs + [A];
  FWork:= pWork;
  FLimitMs:= pLimitMs;
end;

procedure TBgRun.Execute;
begin
  try
    TDLProcess.Run(FExe, FArgs, FWork, FLimitMs);
  except  // dl:ok try-except-swallowed@2189 -- REVIEWED 2026-12-06 DTEST3: the handler stores the exception text in Error, which the twin reports in the check detail; nothing is swallowed
    on E: Exception do
      FError:= E.ClassName + ': ' + E.Message;
  end;
end;

end.
