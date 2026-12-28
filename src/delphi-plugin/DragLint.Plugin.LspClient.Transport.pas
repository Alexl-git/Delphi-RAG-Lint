unit DragLint.Plugin.LspClient.Transport;

/// <summary>The process side of the plugin's language server client: starts and stops the engine, owns its pipes and the
/// threads on them, and knows whether it lives and works. Also the plugin's debug log.</summary>
/// <remarks>Lowest of three units: LspClient.Requests builds requests and answers on it, LspClient is what the plugin uses.</remarks>

interface

uses
  System.SysUtils
  , System.Classes
  , System.JSON
  , System.SyncObjs
  , Winapi.Windows
  , DragLint.Plugin.LspWriteQueue
  , DragLint.Plugin.LspStderr
  , DRagLint.Core.Encoding
  ;

/// <param name="AMsg"><!-- drag-lint:auto type -->const string</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.LspClient.DebugLog (DragLint.Plugin.LspClient.pas), DragLint.Plugin.LspClient.Requests.DeliverReply (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.ExpireTimedOut (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.SendRequestFrame (DragLint.Plugin.LspClient.Requests.pas), DragLint.Plugin.LspClient.Transport.TDLLspTickerThread.Execute (DragLint.Plugin.LspClient.Transport.pas) (+8 more)</para>
/// <para>Calls: AnsiString, DragLint.Plugin.LspClient.Transport.GetPluginLogPath, FileExists, Format, FormatDateTime</para>
/// <para>Catches: Exception (empty)</para>
/// <seealso cref="DragLint.Plugin.LspClient.Transport.GetPluginLogPath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure DebugLog(const AMsg: string); // appends to GetPluginLogPath
/// <returns><!-- drag-lint:auto -->string -- Observed: PluginLogPath(PLUGIN_LOG_NAME).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.LspClient.GetPluginLogPath (DragLint.Plugin.LspClient.pas), DragLint.Plugin.LspClient.Transport.DebugLog (DragLint.Plugin.LspClient.Transport.pas)</para>
/// <para>Calls: DragLint.Plugin.LogPaths.PluginLogPath</para>
/// <seealso cref="DragLint.Plugin.LogPaths.PluginLogPath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GetPluginLogPath: string; // single source of truth (v0.40.1)

type
  /// <summary>Lifecycle state of the LSP child process, for status display.</summary>
  /// <remarks>
  /// Added 2026-08-17. The plugin previously had NO readable connection
  /// state at all, so the only way it could report trouble was a modal dialog at
  /// the moment of failure -- and that dialog said "handshake failed" for a
  /// handshake that had actually succeeded 56 s after the client stopped
  /// waiting. A readable state lets the UI show what is true continuously
  /// instead of asserting something false once.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.pas), declaration (DragLint.Plugin.LspClient.Transport.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintLspState = (
    dlsDown,      { never started, or stopped                     }
    dlsStarting,  { process spawned, initialize not yet answered  }
    dlsConnected, { initialize succeeded; server is usable        }
    dlsFailed     { spawn or initialize failed; see LastError     }
  );

  /// <summary>One engine process with its three pipes, the writer, reader, stderr and ticker threads, and its signs of life.</summary>
  /// <remarks>
  /// Abstract: a descendant takes the messages (DispatchMessage), looks at its deadlines on every tick
  /// (ExpireTimedOut) and forgets its requests on a stop (DropAllRequests). Its destructor calls Stop before it frees
  /// anything those three routines use.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LspClient.Requests.pas), declaration (DragLint.Plugin.LspClient.Transport.pas), DragLint.Plugin.LspClient.Transport.TDLLspTickerThread.Create (DragLint.Plugin.LspClient.Transport.pas), DragLint.Plugin.LspClient.Transport.TLspReaderThread.Create (DragLint.Plugin.LspClient.Transport.pas)</para>
  /// <para>Used in units: DragLint.Plugin.LspClient.Requests, DragLint.Plugin.LspClient.Transport</para>
  /// <para>Directives: abstract</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintLspTransport = class abstract
    strict private
      FProcessHandle  : THandle                         ;
      FProcessId      : DWORD                           ;
      FStdInWrite     : THandle                         ;
      FStdOutRead     : THandle                         ;
      { LSPSTDERR25: the engine's stderr, on its own pipe, drained by a thread. }
      FStdErrRead     : THandle                         ;
      FStderrThread   : TLspStderrDrainer               ;
      FOnStderrLine   : TProc<string>                   ;
      FReaderThread   : TThread                         ;
      FDbPaths        : TArray<string>                  ;
      FStartedAt      : TDateTime                       ;
      { Set when a write to the server's stdin fails with a pipe error. The
        process handle can still report ALIVE while the pipe is gone, so this
        is a SECOND liveness fact, not a duplicate of FProcessHandle. }
      FPipeBroken     : Boolean                         ;
      { Engine CPU (100 ns) at the last progress mark (FLastCpuTick). }
      FLastCpu100ns   : Int64                           ;
      { Heartbeat: the last status counter, when the ticker asks again, and the status text. Guarded by FLock. }
      FBeatSeq        : Int64                           ;
      FNextBeatTick   : UInt64                          ;
      FBeatText       : string                          ;
      FTicker         : TThread                         ;
      FTickerStop     : TEvent                          ;
      /// <summary><!-- drag-lint:auto sum -->ERROR_NO_DATA (232) and ERROR_BROKEN_PIPE
      /// (109) both mean the server is no longer reading us. Anything else is a transient
      /// write problem and is left alone -- declaring the client dead on, say, a partial
      /// write would throw away a working server. Latched, so the log records the
      /// transition once instead of once per message: the 2026-08-21 log is 40 identical
      /// failure lines and the repetition is what made it look like noise rather than a
      /// state change.</summary>
      /// <param name="ALastError"><!-- drag-lint:auto type -->DWORD</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.StartWorkers (DragLint.Plugin.LspClient.Transport.pas)</para>
      /// <para>Calls: DragLint.Plugin.LspClient.Transport.DebugLog, Format</para>
      /// <para>Reads: FPipeBroken   Writes: FPipeBroken, FLastError, FState</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure NotePipeError(ALastError: DWORD);
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes/3 (DragLint.Plugin.LspClient.Transport.pas)</para>
      /// <para>Calls: DragLint.Plugin.LspClient.Transport.DebugLog, DragLint.Plugin.LspClient.Transport.TDLLspTickerThread.Create, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.NotePipeError, DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.Create, Format</para>
      /// <para>Reads: FStdInWrite, FTickerStop   Writes: FLastRxTick, FWriter, FTickerStop, FTicker</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDLLspTickerThread.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.NotePipeError"/>
      /// <seealso cref="DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure StartWorkers;
      /// <param name="ABudgetMs"><!-- drag-lint:auto type -->Cardinal</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Stop (DragLint.Plugin.LspClient.Transport.pas)</para>
      /// <para>Calls: Cardinal, DRagLint.Core.ThreadJoin.JoinOrPin, DragLint.Plugin.LspClient.Transport.DebugLog, FreeAndNil</para>
      /// <para>Reads: FTicker, FTickerStop, FWriter   Writes: FTicker, FTickerStop</para>
      /// <seealso cref="DRagLint.Core.ThreadJoin.JoinOrPin"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure StopWorkers(ABudgetMs: Cardinal);
    strict protected
      FLock           : TCriticalSection                ;
      FState          : TDragLintLspState               ;
      FLastError      : string                          ;
      { 2026-10-29 (IDE must never wait on the engine): the ONLY path to the
        engine's stdin. Callers enqueue; a private thread writes. }
      FWriter         : TDLLspWriteQueue                ;
      FLastRxTick     : UInt64                          ;
      { Engine CPU (100 ns) at the last progress mark, and the tick of that mark:
        an engine burning CPU is working, however long it stays silent. }
      FLastCpuTick    : UInt64                          ;
      { 1.40 heartbeat: once the engine answered one, its status counter (seq) is THE progress signal and
        CPU no longer counts. FLastBeatTick = when seq last changed; FNextBeatTick = when the ticker asks
        again. Guarded by FLock, like the CPU mark. }
      FBeatSeen       : Boolean                         ;
      FLastBeatTick   : UInt64                          ;
      { MSG312: engine CPU (100 ns) at the last changed status or message; and the last verdict about an engine without progress: starved
        until this tick (then it is asked again), and the words for the log and the status. Guarded by FLock. }
      FSignCpu100ns   : Int64                           ;
      FStarvedUntil   : UInt64                          ;
      FStallText      : string                          ;
      { MSG312: why the engine ended at its start (a DLL of its folder is missing or damaged); '' = it did not say so. Guarded by FLock. }
      FEngineFault    : string                          ;
      procedure NoteEngineFault(const AText: string);
      /// <summary>Notes the engine's CPU time at a sign of life. Under FLock.</summary>
      procedure MarkSignOfLife;
      /// <summary>Whether an engine without progress only waits for the processor.</summary>
      /// <param name="AWindowMs">How long there was no progress.</param>
      /// <returns>True for an engine that other programs starve: do not restart it. False for one that hangs, or when no process is known
      /// (bare pipes).</returns>
      /// <remarks>The answer holds for STARVED_RECHECK_MS. Not under FLock: a look at the threads takes about 50 ms.</remarks>
      function HeldUpByOthers(AWindowMs: UInt64): Boolean;
      /// <param name="AJson"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ACoalesceKey"><!-- drag-lint:auto type -->const string = ''</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Notify (DragLint.Plugin.LspClient.Requests.pas)</para>
      /// <para>Calls: Copy, DragLint.Plugin.LspClient.Transport.DebugLog, DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.Enqueue, Format</para>
      /// <para>Reads: FWriter</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspWriteQueue.TDLLspWriteQueue.Enqueue"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure WriteFramedMessage(const AJson: string; const ACoalesceKey: string = '');
      /// <summary><!-- drag-lint:auto sum -->Under FLock, from the ticker: moves the CPU
      /// progress mark when the server process has burnt CPU_PROGRESS_100NS since the
      /// last one. No process handle (pipes attached directly) = no sample.</summary>
      /// <param name="ANow"><!-- drag-lint:auto type -->UInt64</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.ExpireTimedOut (DragLint.Plugin.LspClient.Requests.pas)</para>
      /// <para>Calls: GetProcessTimes, PInt64</para>
      /// <para>Reads: FProcessHandle, FLastCpu100ns   Writes: FLastCpu100ns, FLastCpuTick</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SampleEngineCpu(ANow: UInt64);
      /// <summary><!-- drag-lint:auto sum -->From the ticker, OUTSIDE FLock (the ask is
      /// pipe I/O, bounded by BEAT_CONNECT_MS): every BEAT_POLL_MS ask the engine's
      /// heartbeat pipe for its status. No process id (pipes attached directly) = no ask.</summary>
      /// <param name="ANow"><!-- drag-lint:auto type -->UInt64</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.ExpireTimedOut (DragLint.Plugin.LspClient.Requests.pas)</para>
      /// <para>Calls: DRagLint.Core.ControlChannel.BeatDisplayText, DRagLint.Core.ControlChannel.RequestEngineBeat, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.NoteEngineBeat</para>
      /// <para>Reads: FLock, FProcessId, FNextBeatTick   Writes: FNextBeatTick</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.BeatDisplayText"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.RequestEngineBeat"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.NoteEngineBeat"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SampleEngineBeat(ANow: UInt64);
      /// <summary>Forgets every request: called once by Stop, after the writer and the ticker have ended.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Stop (DragLint.Plugin.LspClient.Transport.pas)</para>
      /// <para>Overridden by: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.DropAllRequests</para>
      /// <para>abstract</para>
      /// <para>virtual</para>
      /// <para>Directives: virtual; abstract</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.EngineBeatText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DropAllRequests; virtual; abstract;
    protected
      { Called by the reader thread, which is declared in this unit }
      /// <summary>Takes one message of the engine, on the reader thread.</summary>
      /// <param name="AMsg">The parsed message; the callee owns it.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Transport.TLspReaderThread.Execute (DragLint.Plugin.LspClient.Transport.pas)</para>
      /// <para>Overridden by: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.DispatchMessage</para>
      /// <para>abstract</para>
      /// <para>virtual</para>
      /// <para>Directives: virtual; abstract</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.EngineBeatText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DispatchMessage(AMsg: TJSONValue); virtual; abstract;
      { Called by the ticker thread, which is declared in this unit }
      /// <summary>Looks at the deadlines, on the ticker thread, every TICK_MS.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Transport.TDLLspTickerThread.Execute (DragLint.Plugin.LspClient.Transport.pas)</para>
      /// <para>Overridden by: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.ExpireTimedOut</para>
      /// <para>abstract</para>
      /// <para>virtual</para>
      /// <para>Directives: virtual; abstract</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ExpireTimedOut; virtual; abstract;
    public
      /// <summary>A client without an engine: State is dlsDown.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create (DragLint.Plugin.LspClient.Requests.pas)</para>
      /// <para>Overridden by: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Create</para>
      /// <para>constructor</para>
      /// <para>Writes: FLock, FProcessHandle, FStdInWrite, FStdOutRead, FStdErrRead, FStderrThread, FReaderThread, FState (+3 more)</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.EngineBeatText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create;
      /// <summary>Frees the lock. The descendant has called Stop.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy (DragLint.Plugin.LspClient.Requests.pas)</para>
      /// <para>Overridden by: DragLint.Plugin.LspClient.Requests.TDragLintLspRequests.Destroy</para>
      /// <para>Reads: FLock</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.EngineBeatText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <param name="AExePath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: Start(AExePath, nil).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Start/2</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Start"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Start(const AExePath: string): Boolean; overload;
      { v0.40.3: spawn with explicit --db paths. Each path becomes a
      separate "--db <quoted>" cmd-line flag the LSP server iterates. }
      /// <summary><!-- drag-lint:auto sum -->v0.40.3: spawn with explicit --db paths.
      /// Each path becomes a separate "--db &lt;quoted&gt;" cmd-line flag the LSP server
      /// iterates.</summary>
      /// <param name="AExePath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ADbPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas), DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Start/1 (DragLint.Plugin.LspClient.Transport.pas)</para>
      /// <para>Calls: BoolToStr, CloseHandle, Copy, CreatePipe, DRagLint.Core.JobObject.AssignToDragLintJob, DRagLint.Core.JobObject.CreateProcessOwnHandles, DragLint.Plugin.LspClient.Transport.DebugLog, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes/3, FileExists, Format, IntToStr, Move, PChar, SetHandleInformation, ZeroMemory</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Reads: FLock, FProcessHandle   Writes: FState, FLastError, FStartedAt, FDbPaths, FProcessHandle, FProcessId, FBeatSeen, FBeatSeq (+2 more)</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Core.JobObject.AssignToDragLintJob"/>
      /// <seealso cref="DRagLint.Core.JobObject.CreateProcessOwnHandles"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Start(const AExePath: string; const ADbPaths: TArray<string>): Boolean; overload;

      /// <summary>Runs the client over two pipe handles instead of a spawned
      /// process -- the seam the non-blocking tests drive.</summary>
      /// <param name="AStdInWrite">Write end the client sends frames to; owned
      /// (closed by Stop).</param>
      /// <param name="AStdOutRead">Read end the client reads frames from; owned
      /// (closed by Stop).</param>
      /// <remarks>
      /// Start uses the same path after CreateProcess. No process
      /// handle is set, so IsAlive stays False.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes/3</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure AttachPipes(AStdInWrite, AStdOutRead: THandle); overload;

      /// <summary>As the two-handle overload, plus the engine's stderr: a drainer thread logs each
      /// non-empty line ("lsp stderr: ...") and hands it to OnStderrLine.</summary>
      /// <param name="AStdInWrite">Write end for frames; owned (closed by Stop).</param>
      /// <param name="AStdOutRead">Read end of stdout (JSON-RPC only); owned (closed by Stop).</param>
      /// <param name="AStdErrRead">Read end of stderr; owned (closed by Stop); INVALID_HANDLE_VALUE = none.</param>
      /// <remarks>
      /// Start uses this overload. Stop cancels and joins the drainer within its budget.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes/2 (DragLint.Plugin.LspClient.Transport.pas), DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Start/2 (DragLint.Plugin.LspClient.Transport.pas)</para>
      /// <para>Calls: DragLint.Plugin.LspClient.Transport.DebugLog, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.StartWorkers, DragLint.Plugin.LspClient.Transport.TLspReaderThread.Create, DragLint.Plugin.LspStderr.TLspStderrDrainer.Create, FOnStderrLine</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Reads: FStdOutRead, FStdErrRead, FOnStderrLine   Writes: FStdInWrite, FStdOutRead, FStdErrRead, FReaderThread, FStderrThread</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.DebugLog"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.StartWorkers"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TLspReaderThread.Create"/>
      /// <seealso cref="DragLint.Plugin.LspStderr.TLspStderrDrainer.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure AttachPipes(AStdInWrite, AStdOutRead, AStdErrRead: THandle); overload;

      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Editor.DLRunMaintenanceJob (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeAutoDocumentProject (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeFormatProjectYadf (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.InvokeRebuildLibraryIndex (DragLint.Plugin.Editor.pas) (+3 more)</para>
      /// <para>Calls: BoolToStr, CancelSynchronousIo, Cardinal, CloseHandle, DebugLog, DRagLint.Core.ThreadJoin.JoinOrPin, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Stop.Left, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Stop.Step, DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.StopWorkers, Format, TerminateProcess, WaitForSingleObject</para>
      /// <para>Complexity: 13 (cyclomatic, outer body), 113 lines (full implementation)</para>
      /// <para>Reads: FProcessId, FPipeBroken, FProcessHandle, FStdInWrite, FStdOutRead, FReaderThread, FStdErrRead, FStderrThread   Writes: FState, FStdInWrite, FStdOutRead, FStdErrRead, FReaderThread, FStderrThread, FProcessHandle, FProcessId</para>
      /// <seealso cref="DRagLint.Core.ThreadJoin.JoinOrPin"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Stop.Left"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Stop.Step"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.StopWorkers"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Stop;

      /// <summary>Records one heartbeat answer of the engine (the ticker calls it; tests call it directly).</summary>
      /// <param name="ASeq">The status counter the engine reported; a value different from the last one is progress.</param>
      /// <param name="AText">Display text of the status (BeatDisplayText) -- EngineBeatText.</param>
      /// <remarks>
      /// Thread-safe. The first call switches IsStuck from the CPU rule to the heartbeat rule for the
      /// rest of this client's life.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.SampleEngineBeat (DragLint.Plugin.LspClient.Transport.pas)</para>
      /// <para>Reads: FLock, FBeatSeen, FBeatSeq   Writes: FLastBeatTick, FBeatSeen, FBeatSeq, FBeatText</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure NoteEngineBeat(ASeq: Int64; const AText: string);

      /// <summary>The engine's last reported status for display (e.g. <c>textDocument/hover</c>,
      /// <c>index: resolve calls 12</c>); '' before the first heartbeat.</summary>
      /// <returns>The text. Thread-safe.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Returns: FBeatText</para>
      /// <para>Reads: FLock, FBeatText</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function EngineBeatText: string;

      /// <summary>Why the engine could not work at all, in its own words: a DLL of its folder is missing, damaged or of the wrong
      /// kind. '' when it said nothing of the sort.</summary>
      /// <returns>One line. Thread-safe.</returns>
      function EngineFaultText: string;

      /// <summary>True while the last verdict about an engine without progress is that it only waits for the processor.</summary>
      /// <returns>False for an engine that works, hangs, or was never looked at.</returns>
      /// <remarks>Thread-safe; IsStuck makes the verdict.</remarks>
      function IsStarved: Boolean;

      /// <summary>Why the engine made no progress, in words, from the last look at it; '' when none was needed.</summary>
      /// <returns>Such as 'hung: none of its threads asks for the processor (0.0 s used)'.</returns>
      /// <remarks>Thread-safe.</remarks>
      function StallText: string;

      /// <summary>True while the spawned server process is still running.</summary>
      /// <returns>False when never started, exited, or the handle is invalid.</returns>
      /// <remarks>
      /// Probes the process handle with a zero timeout -- cheap, and
      /// distinguishes "we think we are connected" from "the child actually
      /// died", which FState alone cannot.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.Diagnose.DiagConnections (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.UpdateLspStatusIndicator (DragLint.Plugin.Editor.pas), DragLint.Plugin.LspClient.TDragLintLspClient.StateText (DragLint.Plugin.LspClient.pas), DragLint.Plugin.UsagesForm.TDragLintUsagesForm.LspWatchTick (DragLint.Plugin.UsagesForm.pas) (+1 more)</para>
      /// <para>Calls: WaitForSingleObject</para>
      /// <para>Returns: False; WaitForSingleObject(FProcessHandle, 0) = WAIT_TIMEOUT</para>
      /// <para>Reads: FPipeBroken, FProcessHandle</para>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.AttachPipes"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Create"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.Destroy"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DispatchMessage"/>
      /// <seealso cref="DragLint.Plugin.LspClient.Transport.TDragLintLspTransport.DropAllRequests"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsAlive: Boolean;

      /// <summary>Every non-empty engine stderr line, called on the drainer thread (not the main
      /// thread); set before Start. The line is in the plugin log either way.</summary>
      property OnStderrLine: TProc<string> read FOnStderrLine write FOnStderrLine;
      /// <summary>Current lifecycle state; never raises.</summary>
      property State    : TDragLintLspState read FState    ;
      /// <summary>The --db list the running server was started with; empty before Start.
      /// Set once by Start, so main-thread readers need no lock.</summary>
      property DbPaths  : TArray<string>    read FDbPaths  ;
      /// <summary>Last spawn/initialize failure detail, or '' when healthy.</summary>
      property LastError: string            read FLastError;
      /// <summary>When the current server process was spawned (0 if never).</summary>
      property StartedAt: TDateTime         read FStartedAt;
      /// <summary>PID of the server process, or 0 when not running.</summary>
      property ProcessId: DWORD             read FProcessId;
  end;

implementation

uses
  DragLint.Plugin.LogPaths
  , DRagLint.Core.JobObject
  , DRagLint.Core.ControlChannel { 1.40 heartbeat: RequestEngineBeat, BeatDisplayText }
  , DRagLint.Core.StallJudge { MSG312: hung, or only starved of the processor }
  , DRagLint.Core.ThreadJoin { v1.62 SHUTDOWN-AV: JoinOrPin }
  , System.TimeSpan
  ;

{ ---- Debug log ---- }

var
  GLogLock: TCriticalSection = nil;

function GetPluginLogPath: string;
{ v0.40.1: resolve the same path DebugLog actually writes to. Previously
  EnsureLspClient / InvokeTestConnection printed GetEnvironmentVariable('TEMP')
  while DebugLog wrote to TPath.GetTempPath -- the two can disagree under
  Windows TMP/TEMP precedence, so users hunted for a log at the displayed
  path and couldn't find it.
  2026-10-13 (installer layout v2, owner ruling): ALWAYS
  %LOCALAPPDATA%\drag-lint\logs, dev box included -- no %TEMP% probe and no
  beside-the-BPL fallback. }
const
  PLUGIN_LOG_NAME = 'drag-lint-plugin.log';
begin
  Result:= PluginLogPath(PLUGIN_LOG_NAME);
end; // function

procedure DebugLog(const AMsg: string);
var
  LogPath: string     ;
  Stream : TFileStream;
  Line   : AnsiString ;
begin
  if GLogLock = nil then Exit; { the unit is being unloaded }
  GLogLock.Enter;
  try
    try
      LogPath:= GetPluginLogPath;
      if LogPath = '' then Exit; { no local-app-data folder: nowhere sane to log }
      Line:= AnsiString(Format('[%s] %s'#13#10, [FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now), AMsg]));
      if FileExists(LogPath) then Stream:= TFileStream.Create(LogPath, fmOpenWrite or fmShareDenyNone)
      else Stream:= TFileStream.Create(LogPath, fmCreate or fmShareDenyNone);
      try
        Stream.Seek(0, soEnd);
        Stream.WriteBuffer(Line[1], Length(Line));
      finally
        Stream.Free;
      end;
    except
      // swallow log errors silently
    end; // try
  finally
    GLogLock.Leave;
  end; // try
end; // procedure

{ Reader thread }

type
  TLspReaderThread = class(TThread)
    private
      FOwner : TDragLintLspTransport                              ;
      FHandle: THandle                                         ;
      function ReadBytes(ABuf: PByte; ACount: Integer): Boolean;
    protected
      procedure Execute; override;
    public
      constructor Create(AOwner: TDragLintLspTransport; AHandle: THandle);
  end;

constructor TLspReaderThread.Create(AOwner: TDragLintLspTransport; AHandle: THandle);
begin
  inherited Create(False);
  FOwner         := AOwner;
  FHandle        := AHandle;
  FreeOnTerminate:= False;
end;

function TLspReaderThread.ReadBytes(ABuf: PByte; ACount: Integer): Boolean;
var
  Remaining: DWORD   ;
  read     : DWORD   ;
  Ok       : LongBool;
begin
  Remaining:= ACount;
  while Remaining > 0 do
  begin
    Ok:= ReadFile(FHandle, ABuf^, Remaining, read, nil);
    if (not Ok) or (read = 0) then Exit(False);
    Inc(ABuf     , read);
    Dec(Remaining, read);
  end;
  Result:= True;
end;

procedure TLspReaderThread.Execute;
var
  Ch           : Byte      ;
  read         : DWORD     ;
  Ok           : LongBool  ;
  HeaderBuf    : AnsiString;
  Seq          : Integer   ; { how many of the 4-char CRLF CRLF we matched }
  ContentLength: Integer   ;
  BodyBuf      : TBytes    ;
  JsonStr      : string    ;
  JsonVal      : TJSONValue;
  Pos          : Integer   ;
  S            : string    ;
begin
  DebugLog('ReaderThread: started');
  try
  while not Terminated do
  begin
    { Read header byte-by-byte until CRLFCRLF }
    HeaderBuf:= '';
    Seq      := 0;
    repeat
      Ok:= ReadFile(FHandle, Ch, 1, read, nil);
      if (not Ok) or (read = 0) then
      begin
        DebugLog(Format('ReaderThread: ReadFile failed/EOF, Ok=%s Read=%d GetLastError=%d', [BoolToStr(Ok, True), read, GetLastError]));
        Exit;
      end;
      HeaderBuf:= HeaderBuf + AnsiChar(Ch);
      { track the CRLFCRLF sequence }
      case Seq of
        0: if Ch = 13 then Seq:= 1 else Seq:= 0                             ;
        1: if Ch = 10 then Seq:= 2 else if Ch = 13 then Seq:= 1 else Seq:= 0;
        2: if Ch = 13 then Seq:= 3 else Seq:= 0                             ;
        3: if Ch = 10 then Seq:= 4 else if Ch = 13 then Seq:= 1 else Seq:= 0;
      end;
    until Seq = 4;

    { Parse Content-Length }
    ContentLength:= 0;
    S:= string(HeaderBuf);
    Pos:= System.Pos('Content-Length:', S);
    if Pos = 0 then Pos:= System.Pos('content-length:', LowerCase(S));
    if Pos > 0 then
    begin
      Inc(Pos, Length('Content-Length:'));
      while (Pos <= Length(S)) and (S[Pos] = ' ') do Inc(Pos);
      while (Pos <= Length(S)) and (S[Pos] >= '0') and (S[Pos] <= '9') do
      begin
        ContentLength:= ContentLength * 10 + Ord(S[Pos]) - Ord('0');
        Inc(Pos);
      end;
    end;

    if ContentLength <= 0 then Continue;

    { Read body }
    SetLength(BodyBuf, ContentLength);
    if not ReadBytes(@BodyBuf[0], ContentLength) then Exit;

    { Decode and parse }
    JsonStr:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(BodyBuf));
    DebugLog(Format('ReaderThread: rx %d bytes: %s', [ContentLength, Copy(JsonStr, 1, 200)]));
    JsonVal:= TJSONObject.ParseJSONValue(JsonStr);
    { Abandoned by a Stop that ran out of budget: the owner may be gone. }
    if Terminated then
    begin
      JsonVal.Free;
      Exit;
    end;
    if JsonVal <> nil then FOwner.DispatchMessage(JsonVal)
    else DebugLog('ReaderThread: JSON parse failed');
  end; // while
  except
    on E: Exception do DebugLog('ReaderThread: died: ' + E.ClassName + ': ' + E.Message);
  end;
  DebugLog('ReaderThread: terminated normally');
end; // procedure

{ Ticker thread }

const
  { Frames that may wait for the writer. A dwell sends at most one hover and
    one (coalesced) didChange, so this is far above normal use; it exists so an
    engine that stopped reading cannot make the queue grow without bound. }
  WRITE_QUEUE_CAPACITY = 256;
  { How often the ticker looks for timed-out async requests. }
  TICK_MS              = 100;
  { Engine CPU (100 ns units) since the last mark that counts as progress: 50 ms,
    above the clock-tick noise an idle process is charged. }
  CPU_PROGRESS_100NS   = 50 * 10000;
  { 1.40 heartbeat: how often the ticker asks the engine for its status, and how long one ask may wait
    for the pipe (the listener answers at once; a missing pipe fails at once). }
  BEAT_POLL_MS         = 2000;
  BEAT_CONNECT_MS      = 200;
  { MSG312: how long an engine found starved is left alone before it is looked at again. }
  STARVED_RECHECK_MS   = 5000;

type
  TDLLspTickerThread = class(TThread)
    strict private
      FOwner: TDragLintLspTransport;
      FStop : TEvent            ;
    protected
      procedure Execute; override;
    public
      constructor Create(AOwner: TDragLintLspTransport; AStop: TEvent);
  end;

constructor TDLLspTickerThread.Create(AOwner: TDragLintLspTransport; AStop: TEvent);
begin
  FOwner:= AOwner;
  FStop := AStop;
  FreeOnTerminate:= False;
  inherited Create(False);
end;

procedure TDLLspTickerThread.Execute;
begin
  try
    while FStop.WaitFor(TICK_MS) = wrTimeout do FOwner.ExpireTimedOut;
  except
    on E: Exception do DebugLog('LSP ticker thread died: ' + E.ClassName + ': ' + E.Message);
  end;
end;

{ TDragLintLspTransport }

constructor TDragLintLspTransport.Create;
begin
  inherited Create;
  FLock:= TCriticalSection.Create;
  FProcessHandle:= 0;
  FStdInWrite   := INVALID_HANDLE_VALUE;
  FStdOutRead   := INVALID_HANDLE_VALUE;
  FStdErrRead   := INVALID_HANDLE_VALUE;
  FStderrThread := nil;
  FReaderThread:= nil;
  FState    := dlsDown;
  FLastError:= '';
  FStartedAt:= 0;
  FPipeBroken:= False;
end;

destructor TDragLintLspTransport.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TDragLintLspTransport.StartWorkers;
begin
  FLastRxTick:= GetTickCount64;
  FWriter:= TDLLspWriteQueue.Create(FStdInWrite, WRITE_QUEUE_CAPACITY,
    procedure(ALastError: DWORD)
    begin
      DebugLog(Format('WriteFile FAILED on the writer thread, GetLastError=%d', [ALastError]));
      NotePipeError(ALastError);
    end);
  FTickerStop:= TEvent.Create(nil, True, False, '');
  FTicker:= TDLLspTickerThread.Create(Self, FTickerStop);
end;

procedure TDragLintLspTransport.StopWorkers(ABudgetMs: Cardinal);
var
  T0: UInt64;
begin
  T0:= GetTickCount64;
  if FTicker <> nil then
  begin
    FTickerStop.SetEvent;
    { The ticker never blocks on the engine (it waits on FTickerStop only), but
      its join is bounded all the same: no infinite WaitFor in a stop. }
    if JoinOrPin(FTicker, ABudgetMs div 2, 'lsp ticker') then
    begin
      FreeAndNil(FTicker);
      FreeAndNil(FTickerStop);
    end
    else
    begin
      DebugLog('StopWorkers: ticker did not exit in budget -- abandoned');
      FTicker:= nil;      { leaked with its stop event; it touches nothing once signalled }
      FTickerStop:= nil;
    end;
  end;
  if FWriter <> nil then
  begin
    { Cancels a WriteFile blocked on a full pipe; the join is bounded by what
      is left of the budget. }
    var Used: UInt64:= GetTickCount64 - T0;
    FWriter.JoinBudgetMs:= if Used >= ABudgetMs then 0 else Cardinal(ABudgetMs - Used);
    FreeAndNil(FWriter);
  end;
end;

procedure TDragLintLspTransport.AttachPipes(AStdInWrite, AStdOutRead: THandle);
begin
  AttachPipes(AStdInWrite, AStdOutRead, INVALID_HANDLE_VALUE);
end;

procedure TDragLintLspTransport.AttachPipes(AStdInWrite, AStdOutRead, AStdErrRead: THandle);
begin
  FStdInWrite:= AStdInWrite;
  FStdOutRead:= AStdOutRead;
  FStdErrRead:= AStdErrRead;
  StartWorkers;
  FReaderThread:= TLspReaderThread.Create(Self, FStdOutRead);
  if FStdErrRead <> INVALID_HANDLE_VALUE then
    FStderrThread:= TLspStderrDrainer.Create(FStdErrRead,
      procedure(ALine: string)
      begin
        DebugLog('lsp stderr: ' + ALine);
        if ALine.StartsWith(ENGINE_CANNOT_WORK) then NoteEngineFault(ALine.Substring(Length(ENGINE_CANNOT_WORK)));
        if Assigned(FOnStderrLine) then FOnStderrLine(ALine);
      end);
end;

{ The processor time of the engine so far; 0 without a process. }
function EngineCpu100ns(AProcess: THandle): Int64;
var
  CreateT, ExitT, KernelT, UserT: TFileTime;
begin
  if (AProcess = 0) or not GetProcessTimes(AProcess, CreateT, ExitT, KernelT, UserT) then Exit(0);
  Result:= PInt64(@UserT)^ + PInt64(@KernelT)^; { FILETIME = little-endian 64-bit 100 ns count }
end;

{ Under FLock, from the ticker: moves the CPU progress mark when the server
  process has burnt CPU_PROGRESS_100NS since the last one. No process handle
  (pipes attached directly) = no sample. }
procedure TDragLintLspTransport.SampleEngineCpu(ANow: UInt64);
var
  Cpu: Int64;
begin
  Cpu:= EngineCpu100ns(FProcessHandle);
  if Cpu - FLastCpu100ns < CPU_PROGRESS_100NS then Exit;
  FLastCpu100ns:= Cpu;
  FLastCpuTick := ANow;
end;

{ From the ticker, OUTSIDE FLock (the ask is pipe I/O, bounded by BEAT_CONNECT_MS): every BEAT_POLL_MS
  ask the engine's heartbeat pipe for its status. No process id (pipes attached directly) = no ask. }
procedure TDragLintLspTransport.SampleEngineBeat(ANow: UInt64);
var
  Pid: DWORD      ;
  B  : TEngineBeat;
begin
  FLock.Enter;
  try
    if (FProcessId = 0) or (ANow < FNextBeatTick) then Exit;
    FNextBeatTick:= ANow + BEAT_POLL_MS;
    Pid:= FProcessId;
  finally
    FLock.Leave;
  end;
  if RequestEngineBeat(Pid, BEAT_CONNECT_MS, B) then NoteEngineBeat(B.Seq, BeatDisplayText(B));
end;

procedure TDragLintLspTransport.NoteEngineBeat(ASeq: Int64; const AText: string);
begin
  FLock.Enter;
  try
    if (not FBeatSeen) or (ASeq <> FBeatSeq) then
    begin
      FLastBeatTick:= GetTickCount64;
      MarkSignOfLife;
    end;
    FBeatSeen:= True;
    FBeatSeq := ASeq;
    FBeatText:= AText;
  finally
    FLock.Leave;
  end;
end;

procedure TDragLintLspTransport.MarkSignOfLife;
begin
  FSignCpu100ns:= EngineCpu100ns(FProcessHandle);
  FStarvedUntil:= 0;
  FStallText   := '';
end;

function TDragLintLspTransport.HeldUpByOthers(AWindowMs: UInt64): Boolean;
var
  Pid  : DWORD;
  CpuMs: Int64;
begin
  FLock.Enter;
  try
    if GetTickCount64 < FStarvedUntil then Exit(True);
    Pid  := FProcessId;
    { without a heartbeat CPU is itself a sign of life, so what counts is the little since the last mark }
    CpuMs:= (EngineCpu100ns(FProcessHandle) - (if FBeatSeen then FSignCpu100ns else FLastCpu100ns)) div TTimeSpan.TicksPerMillisecond;
  finally
    FLock.Leave;
  end;
  if Pid = 0 then Exit(False);
  var Verdict: TStallVerdict:= JudgeStall(AWindowMs, CpuMs, WantsProcessor(Pid));
  Result:= Verdict = svStarved;
  FLock.Enter;
  try
    FStallText   := StallVerdictText(Verdict, CpuMs);
    FStarvedUntil:= if Result then GetTickCount64 + STARVED_RECHECK_MS else 0;
  finally
    FLock.Leave;
  end;
  if Result then DebugLog(Format('engine without progress for %d ms, left running -- %s', [AWindowMs, StallText]));
end;

procedure TDragLintLspTransport.NoteEngineFault(const AText: string);
begin
  FLock.Enter;
  try
    FEngineFault:= AText;
  finally
    FLock.Leave;
  end;
end;

function TDragLintLspTransport.EngineFaultText: string;
begin
  FLock.Enter;
  try
    Result:= FEngineFault;
  finally
    FLock.Leave;
  end;
end;

function TDragLintLspTransport.IsStarved: Boolean;
begin
  FLock.Enter;
  try
    Result:= GetTickCount64 < FStarvedUntil;
  finally
    FLock.Leave;
  end;
end;

function TDragLintLspTransport.StallText: string;
begin
  FLock.Enter;
  try
    Result:= FStallText;
  finally
    FLock.Leave;
  end;
end;

function TDragLintLspTransport.EngineBeatText: string;
begin
  FLock.Enter;
  try
    Result:= FBeatText;
  finally
    FLock.Leave;
  end;
end;

function TDragLintLspTransport.IsAlive: Boolean;
begin
  Result:= False;
  { A LIVE PROCESS BEHIND A DEAD PIPE IS NOT ALIVE for any purpose a caller
    has. Reported 2026-08-24 from a plugin log in which EVERY write on
    2026-08-21 failed with GetLastError=232 (ERROR_NO_DATA, 'the pipe is
    being closed') -- hovers, completions and didChange alike -- while the
    client went on sending and no caller was ever told. Checking only the
    process handle is what let that run for eighteen minutes. }
  if FPipeBroken then Exit;
  if FProcessHandle = 0 then Exit;
  { WAIT_TIMEOUT means "still running"; WAIT_OBJECT_0 means it has exited. }
  Result:= WaitForSingleObject(FProcessHandle, 0) = WAIT_TIMEOUT;
end;

function TDragLintLspTransport.Start(const AExePath: string): Boolean;
begin
  Result:= Start(AExePath, nil);
end;

function TDragLintLspTransport.Start(const AExePath: string; const ADbPaths: TArray<string>): Boolean;
var
  SA       : TSecurityAttributes;
  hReadIn  : THandle            ;
  hWriteIn : THandle            ;
  hReadOut : THandle            ;
  hWriteOut: THandle            ;
  hReadErr : THandle            ;  // dl:ok local-var-casing@5807 -- REVIEWED 2026-12-23 LSPSTDERR25: same h-prefixed handle style as the neighbouring hReadIn/hWriteOut locals of Start
  hWriteErr: THandle            ;  // dl:ok local-var-casing@ab68 -- REVIEWED 2026-12-23 LSPSTDERR25: same h-prefixed handle style as the neighbouring hReadIn/hWriteOut locals of Start
  SI      : TStartupInfoW      ;
  PI       : TProcessInformation;
  CmdLine  : string             ;
  CmdLineW : array of WideChar  ;
  LastErr  : DWORD              ;
begin
  Result:= False;
  FState    := dlsStarting;
  FLastError:= '';
  FStartedAt:= Now;
  DebugLog('Start: ExePath=' + AExePath);
  DebugLog('Start: AExePath FileExists=' + BoolToStr(FileExists(AExePath), True));
  if not FileExists(AExePath) then
  begin
    FState    := dlsFailed;
    FLastError:= 'engine exe not found at ' + AExePath;
  end;

  SA.nLength:= SizeOf(SA);
  SA.bInheritHandle:= True;
  SA.lpSecurityDescriptor:= nil;

  { stdin pipe: child reads from hReadIn, parent writes to hWriteIn }
  if not CreatePipe(hReadIn, hWriteIn, @SA, 0) then
  begin
    DebugLog('Start: CreatePipe(stdin) FAILED, GetLastError=' + IntToStr(GetLastError));
    Exit;
  end;
  { don't let child inherit the write end }
  SetHandleInformation(hWriteIn, HANDLE_FLAG_INHERIT, 0);

  { stdout pipe: parent reads from hReadOut, child writes to hWriteOut }
  if not CreatePipe(hReadOut, hWriteOut, @SA, 0) then
  begin
    CloseHandle(hReadIn );
    CloseHandle(hWriteIn);
    Exit;
  end;
  { don't let child inherit the read end }
  SetHandleInformation(hReadOut, HANDLE_FLAG_INHERIT, 0);

  { stderr pipe (LSPSTDERR25): its OWN pipe, so a stderr note never lands inside the
    Content-Length framed JSON-RPC stream; a drainer thread logs it }
  if not CreatePipe(hReadErr, hWriteErr, @SA, 0) then
  begin
    CloseHandle(hReadIn  );
    CloseHandle(hWriteIn );
    CloseHandle(hReadOut );
    CloseHandle(hWriteOut);
    Exit;
  end;
  SetHandleInformation(hReadErr, HANDLE_FLAG_INHERIT, 0);

  ZeroMemory(@SI, SizeOf(SI));
  SI.cb:= SizeOf(SI);
  SI.dwFlags   := STARTF_USESTDHANDLES;
  SI.hStdInput := hReadIn;
  SI.hStdOutput:= hWriteOut;
  SI.hStdError := hWriteErr;

  ZeroMemory(@PI, SizeOf(PI));

  { Quote the exe path to handle paths with spaces (e.g. Program Files). }
  CmdLine:= '"' + AExePath + '" lsp';
  { v0.40.3: append every --db path the caller specified. Empty paths are
    skipped; paths get quoted so spaces survive. }
  FDbPaths:= Copy(ADbPaths);
  for var DbI:= 0 to High(ADbPaths) do
    if ADbPaths[DbI] <> '' then CmdLine:= CmdLine + Format(' --db "%s"', [ADbPaths[DbI]]);
  { v0.47: tell the engine to self-exit if THIS process (the IDE) dies --
    belt-and-suspenders to the kill-on-close job object below. }
  CmdLine:= CmdLine + Format(' --parent-pid %d', [GetCurrentProcessId]);
  DebugLog('Start: CmdLine=' + CmdLine);
  SetLength(CmdLineW, Length(CmdLine) + 1);
  Move(PChar(CmdLine)^, CmdLineW[0], (Length(CmdLine) + 1) * SizeOf(WideChar));

  if not CreateProcessOwnHandles(nil, @CmdLineW[0], CREATE_NO_WINDOW, SI, PI) then
  begin
    LastErr:= GetLastError;
    DebugLog('Start: CreateProcessW FAILED, GetLastError=' + IntToStr(LastErr));
    FState    := dlsFailed;
    FLastError:= Format('CreateProcessW failed (error %d) for %s', [LastErr, AExePath]);
    CloseHandle(hReadIn  );
    CloseHandle(hWriteIn );
    CloseHandle(hReadOut );
    CloseHandle(hWriteOut);
    CloseHandle(hReadErr );
    CloseHandle(hWriteErr);
    Exit;
  end;
  DebugLog('Start: CreateProcessW OK, ProcessId=' + IntToStr(PI.dwProcessId));

  { Close child-side handles in the parent }
  CloseHandle(hReadIn  );
  CloseHandle(hWriteOut);
  CloseHandle(hWriteErr);
  CloseHandle(PI.hThread);

  FProcessHandle:= PI.hProcess;
  FProcessId    := PI.dwProcessId;
  { 1.40: a new engine starts on the CPU rule until IT answers a heartbeat. }
  FLock.Enter;
  try
    FBeatSeen    := False;
    FBeatSeq     := 0;
    FBeatText    := '';
    FNextBeatTick:= 0;
  finally
    FLock.Leave;
  end;
  { v0.47: OS force-kills the engine when the IDE process dies (crash/kill too). }
  AssignToDragLintJob(FProcessHandle);
  AttachPipes(hWriteIn, hReadOut, hReadErr);
  Result:= True;
  DebugLog('Start: success, reader thread launched');
end; // function

procedure TDragLintLspTransport.Stop;
{ v0.40.2: previous order was: Terminate -> CloseHandle(FStdOutRead) ->
  WaitFor. On Windows, CloseHandle of a pipe read end does NOT reliably
  unblock another thread's ReadFile when the child still holds the write
  end open -- the reader thread blocks indefinitely in ReadFile and
  WaitFor hangs forever, freezing the IDE. (Confirmed root cause of the
  IDE freeze user reported after Test Connection in v0.40.1.)

  Correct sequence is to kill the child FIRST so its write end of stdout
  closes, which unblocks our ReadFile with ERROR_BROKEN_PIPE, then
  WaitFor returns immediately. Final WaitFor still gets a 2s upper bound
  so even a pathological reader thread can't lock the UI. }
const
  { 2026-10-29: ONE budget for the whole stop, shared by every wait in it. The
    old code had three independent 2 s waits plus an unbounded writer; after an
    engine death RAD Studio took minutes to exit and logged nothing. }
  STOP_BUDGET_MS = 2000;
var
  T0      : UInt64;
  Deadline: UInt64;

  function Left: Cardinal;
  var
    N: UInt64;
  begin
    N:= GetTickCount64;
    Result:= if N >= Deadline then 0 else Cardinal(Deadline - N);
  end;

  procedure Step(const AWhat: string);
  begin
    DebugLog(Format('Stop: %s (+%d ms)', [AWhat, GetTickCount64 - T0]));
  end;

begin
  T0:= GetTickCount64;
  Deadline:= T0 + STOP_BUDGET_MS;
  FState:= dlsDown;
  Step(Format('begin (pid=%d pipeBroken=%s)', [FProcessId, BoolToStr(FPipeBroken, True)]));
  { Step 1: kill the child unconditionally first. Forces the write end of
    stdout closed, which makes the reader thread's ReadFile return. Nothing is
    WRITTEN to the engine during a stop -- no closing handshake -- so a dead or
    deaf engine costs nothing here. }
  if FProcessHandle <> 0 then TerminateProcess(FProcessHandle, 0);
  Step('engine terminated');

  { Step 1b: stop the writer and the ticker BEFORE the stdin handle closes --
    the writer is the only user of it. A WriteFile blocked on a full pipe is
    cancelled (CancelSynchronousIo), never waited for; every async request
    still waiting is dropped -- see DropAllRequests. }
  StopWorkers(Left);
  DropAllRequests;
  Step('writer + ticker stopped');

  { Step 2: close stdin and stdout. A reader blocked in ReadFile on a pipe whose
    writer is still open (an engine alive but silent) is cancelled first. }
  if FStdInWrite <> INVALID_HANDLE_VALUE then
  begin
    CloseHandle(FStdInWrite);
    FStdInWrite:= INVALID_HANDLE_VALUE;
  end;
  if FStdOutRead <> INVALID_HANDLE_VALUE then
  begin
    if FReaderThread <> nil then CancelSynchronousIo(FReaderThread.Handle);
    CloseHandle(FStdOutRead);
    FStdOutRead:= INVALID_HANDLE_VALUE;
  end;
  if FStdErrRead <> INVALID_HANDLE_VALUE then
  begin
    if Assigned(FStderrThread) then CancelSynchronousIo(FStderrThread.Handle);
    CloseHandle(FStdErrRead);
    FStdErrRead:= INVALID_HANDLE_VALUE;
  end;
  Step('pipes closed');

  { Step 3: join the reader within what is left of the budget. WaitForSingleObject
    directly -- TThread.WaitFor has no timeout and pumping messages would
    re-enter the IDE. A reader still running is abandoned (it checks Terminated
    before dispatching, so it never touches this object again). }
  if FReaderThread <> nil then
  begin
    FReaderThread.Terminate;
    if JoinOrPin(FReaderThread, Left, 'lsp reader') then { v1.62: pins the BPL on timeout }
    begin
      FReaderThread.Free;
      Step('reader joined');
    end
    else Step('reader did NOT exit in budget -- abandoned to keep the IDE responsive');
    FReaderThread:= nil;
  end;
  { Step 3b: the stderr drainer, same budget and same abandon rule. }
  if Assigned(FStderrThread) then
  begin
    FStderrThread.Terminate;
    if JoinOrPin(FStderrThread, Left, 'lsp stderr') then FStderrThread.Free
    else Step('stderr drainer did NOT exit in budget -- abandoned');
    FStderrThread:= nil;
  end;

  { Step 4: reap the child. v0.40.8h: the exe image lock is released only once
    the process has fully exited (the BPL reinstall's AutoPullStagedExe races
    it), so wait -- but only for what is left of the budget. }
  if FProcessHandle <> 0 then
  begin
    if WaitForSingleObject(FProcessHandle, Left) = WAIT_OBJECT_0 then Step('engine process reaped')
    else Step('engine process still exiting -- handle closed anyway');
    CloseHandle(FProcessHandle);
    FProcessHandle:= 0;
  end;
  { Keep ProcessId honest -- a stale PID on a stopped client would send anyone
    reading the diagnose report to a process that is no longer there. }
  FProcessId:= 0;
  Step('done');
end; // procedure

{ ERROR_NO_DATA (232) and ERROR_BROKEN_PIPE (109) both mean the server is no
  longer reading us. Anything else is a transient write problem and is left
  alone -- declaring the client dead on, say, a partial write would throw away
  a working server. Latched, so the log records the transition once instead of
  once per message: the 2026-08-21 log is 40 identical failure lines and the
  repetition is what made it look like noise rather than a state change. }
procedure TDragLintLspTransport.NotePipeError(ALastError: DWORD);
begin
  if FPipeBroken then Exit;
  if (ALastError <> ERROR_NO_DATA) and (ALastError <> ERROR_BROKEN_PIPE) then Exit;
  FPipeBroken:= True;
  FLastError := Format('the server stopped reading (GetLastError=%d)', [ALastError]);
  FState     := dlsFailed;
  DebugLog('LSP pipe is BROKEN -- client marked not alive; EnsureLspClient will restart it');
end;

procedure TDragLintLspTransport.WriteFramedMessage(const AJson: string; const ACoalesceKey: string);
{ 2026-10-29: ENQUEUES, never writes. The blocking WriteFile under FLock that
  used to live here froze the IDE whenever the engine stopped reading stdin
  (docs\INBOX-ide-hang-on-slow-engine.md section 1). The writer thread in
  DragLint.Plugin.LspWriteQueue now owns the pipe; a full queue drops the frame
  and says so in the log instead of waiting. }
const
  LOG_PREVIEW_CHARS = 200; { how much of a frame the debug log quotes }
var
  Bytes: TBytes;
begin
  Bytes:= TEncoding.UTF8.GetBytes(AJson);
  DebugLog(Format('Tx: %d bytes: %s', [Length(Bytes), Copy(AJson, 1, LOG_PREVIEW_CHARS)]));
  if FWriter = nil then Exit;
  if not FWriter.Enqueue(TEncoding.UTF8.GetBytes(Format('Content-Length: %d'#13#10#13#10, [Length(Bytes)])) + Bytes, ACoalesceKey) then
    DebugLog('Tx DROPPED -- write queue full or pipe failed (engine not reading stdin?)');
end; // procedure

initialization
  GLogLock:= TCriticalSection.Create; { several threads log: made before the first of them starts }

finalization
  FreeAndNil(GLogLock);

end.
