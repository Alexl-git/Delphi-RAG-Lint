unit DragLint.Plugin.ProcRun;

{ Shared stdout/stderr capture for spawning drag-lint.exe with no console
  window. Extracted from UsagesForm/SymbolSearchForm (identical copies).

  THE CANCELLABLE VARIANT AND WHY IT IS NOT A COPY. The fan-out worker
  (PLAN-lint-tree P3) has to abandon a run that a newer keystroke superseded.
  B0(b) measured parse+extract+store at ~26 s/MB, so on ORM3 CLIENT a tier-2
  run costs ~0.75 s at the median unit but ~6.2 s at p99 and ~24 s at the
  largest -- which puts supersession INSIDE the normal path for the top ~1% of
  units rather than at the edge of it. So the kill has to be correct, not
  best-effort.

  Everything below CreateProcessW is identical between the two entry points,
  and a second copy is exactly how the two would drift on pipe handling -- the
  first copy of this code already drifted twice before it was extracted here.
  Hence ONE RunCore with the creation flags and handle ownership as parameters.

  HANDLE OWNERSHIP IS THE WHOLE DESIGN. RunCore publishes the process handle
  through AHandleOut IMMEDIATELY after CreateProcessW, BEFORE the blocking read
  loop: an out parameter writes into the CALLER's variable, so another thread
  can kill while this call is still parked in ReadFile. Published after the
  loop, the handle would only exist once the child had already finished, which
  is the moment cancellation stops being worth anything.

  For the same reason RunCore must NOT close a published handle: the thread
  that is about to call TerminateProcess on it existing IS the feature, and
  closing it underneath that thread is a use-after-close. The caller closes it
  with CloseProcessHandle once the run has returned. }

interface

uses
  System.SysUtils, System.Generics.Collections, Winapi.Windows;

const
  /// <summary>Exit code TerminateProcess stamps on a child killed by
  /// KillProcess (ERROR_CANCELLED). It exists to make a kill legible in a log;
  /// a superseded run must DISCARD its output rather than interpret its exit
  /// code, because a child that loses its console pipe returns normally.</summary>
  PROCRUN_KILLED_EXIT_CODE = 1223;

  /// <summary>Default budget KillProcess allows a child to actually exit.
  /// Generous on purpose: the alternative to waiting a little is respawning
  /// into a box that is still running the previous engine and its dcc
  /// grandchildren.</summary>
  PROCRUN_KILL_WAIT_MS = 5000;

  /// <summary>What RunCaptureStdout and RunCaptureStdoutCancellable return
  /// when the child made no progress for ATimeoutMs (B-19; a stall budget since
  /// fix/late-results, not a wall clock). By then
  /// the child's whole process tree has been killed and AOutput ends with a
  /// 'timed out after N s' line. Negative like a spawn failure, so a caller
  /// testing &lt; 0 already treats it as "no result"; compare with this
  /// constant to tell the two apart.</summary>
  PROCRUN_TIMED_OUT_EXIT_CODE = -2;

  /// <summary>What the runners return when the caller's cancel event (ACancel)
  /// was signalled (1.31.6). The child's whole process tree has been killed, or
  /// -- when the event was already set at the call -- nothing was spawned.
  /// Negative, so a caller testing &lt; 0 treats it as "no result".</summary>
  PROCRUN_CANCELLED_EXIT_CODE = -3;

  /// <summary>What the runners answer when no engine resolved (see IsEmptyExeCommand).
  /// DragLint.Plugin.ExeResolver.ENGINE_NOT_FOUND_MSG is this text: one wording.</summary>
  PROCRUN_ENGINE_NOT_FOUND_TEXT = 'drag-lint.exe not found -- check drag-lint Options.';

var
  /// <summary>Told when a spawn was refused because no engine resolved. Set by the
  /// plugin to put ENGINE_NOT_FOUND_MSG on the status bar; nil in a headless run.</summary>
  /// <remarks>Called on the thread of the refused spawn, usually a worker; the hook
  /// marshals to the main thread itself. Must not raise.</remarks>
  GEngineMissingHook: TProc = nil;

  /// <summary>Told each non-empty stderr line of a run whose command asks for JSON (CommandWantsJson): the
  /// engine's notes ("N of M indexed file(s) changed...", "(loaded defaults ...)") that are kept OUT of the
  /// parsed output. Set by the plugin to write them to the plugin log; nil in a headless run (dropped).</summary>
  /// <remarks>PLUGINFIX24. Called on the thread of the run, usually a worker. A hook that raises is dropped.</remarks>
  GEngineStderrHook: TProc<string> = nil;  // dl:ok mutable-global-variable@91f2 -- REVIEWED 2026-12-23 PLUGINFIX24: the same plugin-set hook shape as GEngineMissingHook above (set once at plugin start, dropped by ReportEngineStderr when it raises); a getter would add nothing

  /// <summary>Told each source file that a JSON run had to leave out because another program holds it: path and reason.
  /// The rows for such files are taken out of the output, so no reader of findings or callers takes one for a result.</summary>
  /// <remarks>LOCK28 (2.8). Called on the thread of the run, usually a worker; must not raise. nil = nobody is told, the rows
  /// go all the same.</remarks>
  GUnreadFileHook: TProc<string, string> = nil;  // dl:ok mutable-global-variable@6d9a -- REVIEWED 2026-12-25 LOCK28: the same plugin-set hook shape as GEngineStderrHook above

type
  /// <summary>Line callback for RunCaptureStreaming. TProc&lt;string&gt; allows
  /// anonymous closures so callers can capture local variables inline.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.ProcRun.pas), DragLint.Plugin.ProcRun.RunCaptureStreaming (DragLint.Plugin.ProcRun.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOnLineProc = TProc<string>;

/// <summary>Spawns ACmdLine (CREATE_NO_WINDOW) and captures its output into
/// AOutput.</summary>
/// <param name="ACmdLine">Full command line, as CreateProcessW takes it.</param>
/// <param name="AOutput">A command that asks for JSON (CommandWantsJson: --json,
/// --preview-json, --format json): stdout ONLY, read on its own pipe, so an engine
/// note on stderr can never break the document (PLUGINFIX24, Split Data Module
/// "no plan"); its stderr lines go to GEngineStderrHook, and when stdout is blank
/// AOutput is the stderr text instead, so a refusal printed only there still
/// reaches the caller. Any other command: stdout and stderr, interleaved.</param>
/// <param name="ATimeoutMs">STALL budget, in milliseconds (owner ruling
/// 2026-11-01): the child's process tree is killed only after this long with NO
/// progress -- no output read and no CPU burnt by the tree (the hung shape). A
/// child that keeps working runs to its own end however long it takes; a slow
/// machine never loses a result to a wall clock. 1.40: once the child answers a
/// HEARTBEAT (an engine verb that reports, see DRagLint.Core.ControlChannel
/// BeatChannelOpen), progress is output or its status CHANGING; CPU no longer
/// counts, so an engine spinning with a frozen status is killed and a silent idle
/// one whose status moves is kept. &lt;=0 = no budget.</param>
/// <param name="ACancel">Optional manual-reset event handle (0 = none). Once it
/// is signalled the child's process tree is killed and the call returns; if it
/// is signalled before the call, nothing is spawned. The caller owns it.</param>
/// <param name="AStandDownGraceMs">0 (the default): a cancel kills at once, as
/// above. &gt; 0 (lane X-BT, a `cycles --fix` run): a cancel first ASKS the
/// child to stand down -- the `shutdown` request of the maintenance control
/// channel (DRagLint.Core.ControlChannel) on the pipe named after the child's
/// pid -- and keeps reading its output for up to this many ms; a child that
/// rolls back and exits in that time returns its own exit code and output.
/// Only when the grace ends is the tree killed.</param>
/// <returns>The child exit code; PROCRUN_TIMED_OUT_EXIT_CODE when the deadline
/// expired; PROCRUN_CANCELLED_EXIT_CODE when ACancel was signalled and the tree
/// was killed (with a grace: the child did not exit within it); -1 if it could
/// not start.</returns>
/// <remarks>
/// Once a stand-down has started, the grace replaces ATimeoutMs as the
/// deadline: the engine is rolling back, and a timeout must not cut that short.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.CliAsync.TCliRun.Work (DragLint.Plugin.CliAsync.pas), DragLint.Plugin.Cmd.CheckInit.InvokeCheckInit (DragLint.Plugin.Cmd.CheckInit.pas), DragLint.Plugin.Cmd.DisableRule.InvokeDisableRule (DragLint.Plugin.Cmd.DisableRule.pas), DragLint.Plugin.Cmd.DmSplit.PlanThen (DragLint.Plugin.Cmd.DmSplit.pas), DragLint.Plugin.Cmd.EnumHelper.PrefillQNameThen (DragLint.Plugin.Cmd.EnumHelper.pas), DragLint.Plugin.Cmd.ExtractConst.RunThen (DragLint.Plugin.Cmd.ExtractConst.pas), DragLint.Plugin.Cmd.ExtractInterface.RunAsync (DragLint.Plugin.Cmd.ExtractInterface.pas), DragLint.Plugin.Cmd.ExtractSuperclass.PrefillThen (DragLint.Plugin.Cmd.ExtractSuperclass.pas), DragLint.Plugin.Cmd.FieldRepo.InvokeOpenEditor (DragLint.Plugin.Cmd.FieldRepo.pas),
/// DragLint.Plugin.Cmd.FixMarker.InvokeFixMarker (DragLint.Plugin.Cmd.FixMarker.pas), DragLint.Plugin.Cmd.MoveMember.PrefillThen (DragLint.Plugin.Cmd.MoveMember.pas), DragLint.Plugin.Cmd.NarrowParam.RunThen (DragLint.Plugin.Cmd.NarrowParam.pas), DragLint.Plugin.CodeLensCache.RunCapture (DragLint.Plugin.CodeLensCache.pas), DragLint.Plugin.Editor.RunAndCaptureStdout (DragLint.Plugin.Editor.pas), DragLint.Plugin.JobQueue.TDragLintJobQueue.RunOne (DragLint.Plugin.JobQueue.pas), DragLint.Plugin.LiveDiagnostics.RunCapture (DragLint.Plugin.LiveDiagnostics.pas), DragLint.Plugin.LiveMetrics.TLiveMetricsFetch.Execute (DragLint.Plugin.LiveMetrics.pas), DragLint.Plugin.PrefillQName.PrefillQNameThen (DragLint.Plugin.PrefillQName.pas),
/// DragLint.Plugin.StructureCache.RunAndCaptureSurface (DragLint.Plugin.StructureCache.pas)</para>
/// <para>Calls: DragLint.Plugin.ProcRun.CommandWantsJson, DragLint.Plugin.ProcRun.JsonRunOutput, DragLint.Plugin.ProcRun.RunCore</para>
/// <para>Returns: RunCore(ACmdLine, AOutput, ATimeoutMs, CREATE_NO_WINDOW, nil, nil, ACancel, nil, AStandDownGraceMs); RunCore(ACmdLine, AOutput, ATimeoutMs, CREATE_NO_WINDOW, nil, nil, ACancel, nil, AStandDownGraceMs, @Err)</para>
/// <para>Mutates: AOutput (out)</para>
/// <seealso cref="DragLint.Plugin.ProcRun.CommandWantsJson"/>
/// <seealso cref="DragLint.Plugin.ProcRun.JsonRunOutput"/>
/// <seealso cref="DragLint.Plugin.ProcRun.RunCore"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunCaptureStdout(const ACmdLine: string; out AOutput: string; ATimeoutMs: Integer;
  ACancel: THandle = 0; AStandDownGraceMs: Integer = 0): Integer;

/// <summary>As RunCaptureStdout, but publishes the child's process handle and
/// PID so another thread can cancel the run, and applies APriority to the
/// child.</summary>
/// <param name="ACmdLine">Full command line, as CreateProcessW takes it.</param>
/// <param name="AOutput">As for RunCaptureStdout (stdout only for a JSON command).
/// MEANINGLESS on a run that was superseded -- discard it rather than parse it.</param>
/// <param name="ATimeoutMs">Stall budget, as for RunCaptureStdout;
/// &lt;=0 = no budget.</param>
/// <param name="APriority">Priority class for the child: 0 to inherit the
/// parent's, BELOW_NORMAL_PRIORITY_CLASS for background work.</param>
/// <param name="AHandle">Receives the process handle as soon as the child
/// exists -- before this function blocks -- so a worker thread can call
/// KillProcess on it mid-run. THE CALLER OWNS IT: this function never closes
/// it, and the caller must, via CloseProcessHandle. Zero if the spawn failed.</param>
/// <param name="APid">Receives the child's process id, for supersession
/// telemetry. A PID is the only identity that can distinguish THIS child from
/// the resident LSP drag-lint.exe, which a name-based check cannot.</param>
/// <returns>The child exit code; PROCRUN_TIMED_OUT_EXIT_CODE when the deadline
/// expired; -1 if it could not start. A KILLED child still returns here (the pipe closes), so a caller that
/// superseded the run must discard the result rather than read this.</returns>
/// <remarks>
/// Safe to call KillProcess(AHandle) from another thread while this
/// call is in progress; that is what it is for.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.FanOut.FanOutWorker (DragLint.Plugin.FanOut.pas), DragLint.Plugin.LiveDiagnostics.TLintDiagnosticProvider.GetDiagnostics (DragLint.Plugin.LiveDiagnostics.pas)</para>
/// <para>Calls: DragLint.Plugin.ProcRun.CommandWantsJson, DragLint.Plugin.ProcRun.JsonRunOutput, DragLint.Plugin.ProcRun.RunCore</para>
/// <para>Returns: RunCore(ACmdLine, AOutput, ATimeoutMs, CREATE_NO_WINDOW or APriority, @AHandle, @APid, 0, nil); RunCore(ACmdLine, AOutput, ATimeoutMs, CREATE_NO_WINDOW or APriority, @AHandle, @APid, 0, nil, 0, @Err)</para>
/// <para>Mutates: AOutput (out)</para>
/// <seealso cref="DragLint.Plugin.ProcRun.CommandWantsJson"/>
/// <seealso cref="DragLint.Plugin.ProcRun.JsonRunOutput"/>
/// <seealso cref="DragLint.Plugin.ProcRun.RunCore"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunCaptureStdoutCancellable(const ACmdLine: string; out AOutput: string;
  ATimeoutMs: Integer; APriority: DWORD; out AHandle: THandle; out APid: DWORD): Integer;

/// <summary>Terminates the process AHandle refers to TOGETHER WITH EVERYTHING
/// IT SPAWNED, and WAITS up to AWaitMs for the whole tree to actually go
/// away.</summary>
/// <param name="AHandle">A handle published by RunCaptureStdoutCancellable.
/// Zero is accepted and answers False.</param>
/// <param name="AWaitMs">Milliseconds to wait for the exit; negative = wait
/// forever.</param>
/// <returns>True once the tree is gone, including when it had already exited
/// on its own. False if any of it is still running when the budget expires --
/// which is what a caller holding a handle without PROCESS_TERMINATE gets, and
/// it must not treat that as a kill.</returns>
/// <remarks>
/// THE TREE (1.31.6): while the run that published AHandle is still in
/// progress, the child's job object is registered against the handle, and the
/// kill terminates the JOB -- a cmd.exe wrapper's grandchild, or the engine's
/// dcc / graph children, would otherwise keep the pipe open and the run parked.
/// A handle with no registered job (the run already returned, or the job could
/// not be created) falls back to the direct child.
/// The wait is not politeness. Termination is ASYNCHRONOUS, so a caller that
/// returns immediately and respawns can leave two engine runs -- and their dcc
/// grandchildren -- competing for the cores the IDE needs. Does NOT close the
/// handle; use CloseProcessHandle for that. Thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.FanOut.SupersedeChild (DragLint.Plugin.FanOut.pas), DragLint.Plugin.LiveDiagnostics.SupersedeRunningLint (DragLint.Plugin.LiveDiagnostics.pas)</para>
/// <para>Calls: CloseHandle, DragLint.Plugin.ProcRun.DuplicateJobFor, DragLint.Plugin.ProcRun.JobIsEmpty, DragLint.Plugin.ProcRun.KillTree, WaitForSingleObject</para>
/// <para>Returns: False; KillTree(AHandle, Job, AWaitMs)</para>
/// <seealso cref="DragLint.Plugin.ProcRun.DuplicateJobFor"/>
/// <seealso cref="DragLint.Plugin.ProcRun.JobIsEmpty"/>
/// <seealso cref="DragLint.Plugin.ProcRun.KillTree"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function KillProcess(AHandle: THandle; AWaitMs: Integer = PROCRUN_KILL_WAIT_MS): Boolean;

/// <summary>Closes a process handle published by RunCaptureStdoutCancellable
/// and zeroes the variable.</summary>
/// <param name="AHandle">The handle to close; zeroed on return. Safe on an
/// already-zero handle.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.FanOut.FanOutWorker (DragLint.Plugin.FanOut.pas), DragLint.Plugin.FanOut.SupersedeChild (DragLint.Plugin.FanOut.pas), DragLint.Plugin.LiveDiagnostics.TLintDiagnosticProvider.GetDiagnostics (DragLint.Plugin.LiveDiagnostics.pas)</para>
/// <para>Calls: CloseHandle</para>
/// <para>Mutates: AHandle (var)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CloseProcessHandle(var AHandle: THandle);

/// <summary>Spawns ACmdLine (CREATE_NO_WINDOW), reads stdout+stderr
/// line-by-line, and invokes AOnLine per complete line. Returns when the child
/// process exits, the deadline expires, or ACancel is signalled.</summary>
/// <param name="ACmdLine">Full command line, as CreateProcessW takes it.</param>
/// <param name="AOnLine">Called once per complete line, from whatever thread
/// this function runs on; a caller needing the UI thread marshals it itself,
/// typically via TThread.Queue. On a timeout the LAST line is the
/// 'timed out after N s' notice.</param>
/// <param name="AExitCode">The child exit code; PROCRUN_TIMED_OUT_EXIT_CODE
/// when the deadline expired; PROCRUN_CANCELLED_EXIT_CODE when ACancel was
/// signalled; -1 if the child could not be started.</param>
/// <param name="ATimeoutMs">Stall budget, as for RunCaptureStdout: the tree is
/// killed only after this long without output or CPU. &lt;=0 = no budget.
/// Required, so every caller decides (1.31.6: it had none).</param>
/// <param name="ACancel">Optional cancel event, as for RunCaptureStdout.</param>
/// <returns>True if the child ran (including a run that timed out or was
/// cancelled); False if it was not started -- a spawn failure or a cancel that
/// was already set.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.JobQueue.TDragLintJobQueue.RunOne (DragLint.Plugin.JobQueue.pas)</para>
/// <para>Calls: AOnLine, Copy, DragLint.Plugin.ProcRun.IsSet, DragLint.Plugin.ProcRun.RunCore, Trim</para>
/// <para>Returns: False; AExitCode &lt;&gt; -1</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 46 lines (full implementation)</para>
/// <para>Mutates: AExitCode (out)</para>
/// <seealso cref="DragLint.Plugin.ProcRun.IsSet"/>
/// <seealso cref="DragLint.Plugin.ProcRun.RunCore"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunCaptureStreaming(const ACmdLine: string; AOnLine: TOnLineProc; out AExitCode: Integer;
  ATimeoutMs: Integer; ACancel: THandle = 0): Boolean;

/// <summary>Progress text of the engine child a runner is waiting on right now, from its heartbeat (1.40):
/// e.g. <c>index: resolve calls 120</c>. For the IDE's status strip.</summary>
/// <returns>The newest heartbeat any running RunCore received, as BeatDisplayText; '' when no run in
/// progress has answered one (an older engine, a wrapper, a verb that does not report).</returns>
/// <remarks>
/// Thread-safe; never blocks on a child (it reads what the run loops already fetched).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.StatusBar.TDragLintStatusBar.HandleTimer (DragLint.Plugin.StatusBar.pas)</para>
/// <para>Returns: GBeatText</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ProcRunBeatText: string;

/// <summary>Finds where the JSON document starts in a captured stdout+stderr stream.</summary>
/// <param name="AOutput">What RunCaptureStdout returned: stderr notes (TS-N place notes, banners) may precede the document.</param>
/// <returns>The 1-based index of the first line that starts with [ or {; 0 when no line does.</returns>
/// <remarks>A JSON command's AOutput is stdout only (CommandWantsJson), but a non-JSON command, a wrapper or an older
/// engine can still put notes before the document, so a parser must not assume it is first. Thread-safe, pure.</remarks>
function JsonDocStart(const AOutput: string): Integer;

/// <summary>Tells whether a command line asks the engine for a JSON answer.</summary>
/// <param name="ACmdLine">The full command line, as CreateProcessW would take it.</param>
/// <returns>True when an argument is --json, --preview-json or --format json (also --format=json, any case).</returns>
/// <remarks>PLUGINFIX24: such a run is captured with stdout and stderr on SEPARATE pipes (RunCaptureStdout). The test
/// is on argument boundaries, so a flag text inside a longer argument does not count. Thread-safe, pure.</remarks>
function CommandWantsJson(const ACmdLine: string): Boolean;  // dl:ok unused-public-symbol@5066 -- REVIEWED 2026-12-23 PLUGINFIX24: public as the test seam (DLTester area v240pluginfix24, not in the plugin index)

/// <summary>The output a JSON command's caller is given: its stdout, else its stderr.</summary>
/// <param name="AStdout">What the child wrote to stdout (plus a runner's timeout / cancel line).</param>
/// <param name="AStderr">What it wrote to stderr; each non-empty line is handed to GEngineStderrHook.</param>
/// <returns>AStdout when it holds anything but blanks; else AStderr, so a refusal printed only on stderr is still
/// shown. A failed drag-lint/cli-result/1 document without a line gets the lines of AStderr: they are its reason.</returns>
/// <remarks>PLUGINFIX24. Thread-safe as far as the hook is.</remarks>
function JsonRunOutput(const AStdout, AStderr: string): string;  // dl:ok unused-public-symbol@20d9 -- REVIEWED 2026-12-23 PLUGINFIX24: public as the test seam (DLTester area v240pluginfix24, not in the plugin index)

/// <summary>A JSON run's output as text for a message box.</summary>
/// <param name="AOutput">What the run returned.</param>
/// <returns>The lines of a drag-lint/cli-result/1 document; AOutput when it is anything else.</returns>
/// <remarks>Thread-safe, pure.</remarks>
function CliResultAsText(const AOutput: string): string;

/// <summary>Takes the files that the engine could not read out of a JSON answer.</summary>
/// <param name="AOutput">The output of a JSON run; text before the document stays.</param>
/// <param name="AUnread">Receives path and reason of each such file; nil when there is none.</param>
/// <returns>AOutput without the notice rows (rule unreadable-files) of an array and without the member unreadable_files of an
/// object; unchanged when there are none or the document cannot be parsed.</returns>
/// <remarks>LOCK28 (2.8). Thread-safe, pure.</remarks>
function WithoutUnreadFiles(const AOutput: string; out AUnread: TArray<TPair<string, string>>): string;  // dl:ok unused-public-symbol@170d -- REVIEWED 2026-12-25 LOCK28: public as the test seam (DLTester area v280lock28)

/// <summary>Tells whether a command line was built from an empty exe path.</summary>
/// <param name="ACmdLine">The full command line, as CreateProcessW would take it.</param>
/// <returns>True when its first token is the empty quoted string: `"" verb ...`.</returns>
/// <remarks>
/// EngineExeOrEmpty answers '' when no engine resolves and the sites format
/// it into `"%s" verb ...`. Every runner in this unit refuses such a line: exit -1,
/// PROCRUN_ENGINE_NOT_FOUND_TEXT as the output, nothing spawned, GEngineMissingHook
/// told. A site that spawns without this unit checks it itself. Thread-safe, pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.ProcRun.RunCore (DragLint.Plugin.ProcRun.pas), DragLint.Plugin.StructureCache.RunAndCaptureSurface (DragLint.Plugin.StructureCache.pas)</para>
/// <para>Calls: TrimLeft</para>
/// <para>Returns: TrimLeft(ACmdLine).StartsWith('""')</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsEmptyExeCommand(const ACmdLine: string): Boolean;

/// <summary>Runs GEngineMissingHook when one is set; a failing hook is dropped.</summary>
/// <remarks>
/// Any thread. For a spawn site that does not pass through this unit's runners.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Cmd.FieldRepo.InvokeMemTableFromCsv (DragLint.Plugin.Cmd.FieldRepo.pas), DragLint.Plugin.Cmd.FieldRepo.ResolveContext (DragLint.Plugin.Cmd.FieldRepo.pas), DragLint.Plugin.Editor.DLEngineFound (DragLint.Plugin.Editor.pas), DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas), DragLint.Plugin.ProcRun.RunCore (DragLint.Plugin.ProcRun.pas) (+1 more)</para>
/// <para>Calls: GEngineMissingHook</para>
/// <para>Catches: Exception (swallowed)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReportEngineMissing;

implementation

uses
  System.Math, System.Classes, System.JSON, System.TimeSpan, System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.Core.JobObject,
  DRagLint.Core.StallJudge, { MSG312: hung, or only starved of the processor }
  DRagLint.Core.ThreadJoin, { v1.62 SHUTDOWN-AV: JoinOrPin }
  DRagLint.Core.ControlChannel; // dl:unit DRagLint.Core.ControlChannel accepted -- lane X-BT: a graceful cancel sends the channel's own `shutdown` (ControlRequest, ControlPipeNameFor, CONTROL_MSG_SHUTDOWN); the wire stays defined in one unit

const
  { One chunk of the stdout pipe. }
  PROCRUN_PIPE_CHUNK = 64 * 1024;

  { Requested size of the stdout pipe's buffer. The read loop parks
    PROCRUN_POLL_MS whenever the pipe is empty, so a child writing faster than
    that drains is held to about one buffer per slice: the default (~4 KB)
    capped a burst near 160-500 KB/s, and a large engine report could run into
    its own deadline. 1 MB lifts the ceiling to ~40 MB/s. }
  PROCRUN_PIPE_BUFFER = 1024 * 1024;

  { Idle slice of RunCore's bounded read loop: how long it parks on the child's
    handle while the pipe is empty before it looks at the pipe, the clock and
    the cancel event again. It bounds the timeout's overshoot, the cancel's
    latency and the latency of output from a child that is still running. }
  PROCRUN_POLL_MS = 25;

  { How long a graceful cancel waits for the child's control pipe to accept the request. }
  PROCRUN_STANDDOWN_CONNECT_MS = 2000;

  { How long the stand-down thread waits before it asks again: an engine that has just started has no pipe yet. }
  PROCRUN_STANDDOWN_RETRY_MS = 50;

  { Bounded join of the stand-down thread when a run ends (the request itself is bounded, so this
    only trips when the control pipe misbehaves); on expiry the thread is detached, never waited on. }
  PROCRUN_STANDDOWN_JOIN_MS = 5000;

  { How often KillTree re-asks the job whether its members are gone. }
  PROCRUN_KILL_POLL_MS = 10;

  { How many job members KillTree holds by handle while it kills them; the
    WaitForMultipleObjects ceiling (MAXIMUM_WAIT_OBJECTS). An engine run's tree
    is a handful of processes. }
  PROCRUN_KILL_MAX_HELD = MAXIMUM_WAIT_OBJECTS;

  { CPU time (100 ns units) the child's tree must burn since the last progress
    mark to count as progress: 50 ms. Windows charges CPU in clock ticks, so a
    sleeping child (ping between echoes) is occasionally charged a tick; a
    threshold keeps that noise from reading as work, while a working engine --
    even starved by other programs -- crosses it within seconds. }
  PROCRUN_CPU_PROGRESS_100NS = 50 * 10000;

  { 1.40 heartbeat: how often RunCore asks the child's heartbeat pipe for its status, and how long one ask
    may wait for the pipe. The listener answers at once, so the ask costs well under a millisecond; a child
    with no pipe fails it at once (ERROR_FILE_NOT_FOUND). The stall budget is minutes for every engine job,
    so a 2 s poll is far finer than the decision it feeds. }
  PROCRUN_BEAT_POLL_MS    = 2000;
  PROCRUN_BEAT_CONNECT_MS = 250;
  { Minimum asks per stall budget (a short budget polls faster than PROCRUN_BEAT_POLL_MS). }
  PROCRUN_BEAT_PER_BUDGET = 4;
  { MSG312: how many stall budgets a child that only waits for the processor gets when the caller is the main thread. }
  PROCRUN_STARVED_UI_BUDGETS = 4;

type
  { JOBOBJECT_BASIC_PROCESS_ID_LIST with room for PROCRUN_KILL_MAX_HELD ids. }
  TJobPidList = record
    NumberAssigned: DWORD;
    NumberInList  : DWORD;
    Ids           : array[0..PROCRUN_KILL_MAX_HELD - 1] of NativeUInt;
  end;

  TJobMemberHandles = array[0..PROCRUN_KILL_MAX_HELD - 1] of THandle;

  { Winapi.Windows declares the JobObjectBasicAccountingInformation class but
    not its record; layout per winnt.h (JOBOBJECT_BASIC_ACCOUNTING_INFORMATION). }
  TJobAccounting = record
    TotalUserTime            : Int64;
    TotalKernelTime          : Int64;
    ThisPeriodTotalUserTime  : Int64;
    ThisPeriodTotalKernelTime: Int64;
    TotalPageFaultCount      : DWORD;
    TotalProcesses           : DWORD;
    ActiveProcesses          : DWORD;
    TotalTerminatedProcesses : DWORD;
  end;

  { Where RunCore sends each chunk it read; nil = accumulate into AOutput. }
  TChunkProc = reference to procedure(const AChunk: AnsiString);

var
  { Process handle published by a RunCore that is still running -> that run's
    job object. What lets KillProcess, which only holds the handle, kill the
    TREE. Guarded by GJobsLock; both live for the unit's lifetime. }
  GJobsLock: TObject = nil;
  GJobs    : TDictionary<THandle, THandle> = nil;

  { 1.40: the newest heartbeat a running RunCore received, and whose it is (0 = none). Guarded by GJobsLock. }
  GBeatText: string = '';
  GBeatPid : DWORD  = 0;

procedure PublishBeat(APid: DWORD; const AText: string);
begin
  TMonitor.Enter(GJobsLock);
  try
    GBeatText:= AText;
    GBeatPid := APid;
  finally
    TMonitor.Exit(GJobsLock);
  end;
end;

{ The run of APid is over: its text goes, unless a newer run already replaced it. }
procedure WithdrawBeat(APid: DWORD);
begin
  TMonitor.Enter(GJobsLock);
  try
    if GBeatPid <> APid then Exit;
    GBeatText:= '';
    GBeatPid := 0;
  finally
    TMonitor.Exit(GJobsLock);
  end;
end;

function JsonDocStart(const AOutput: string): Integer;
var
  LAt: Integer;
begin
  Result:= 0;
  for LAt:= 1 to Length(AOutput) do
    if CharInSet(AOutput[LAt], ['[', '{']) and ((LAt = 1) or (AOutput[LAt - 1] = #10)) then Exit(LAt);
end;

function CommandWantsJson(const ACmdLine: string): Boolean;
begin
  { an argument boundary on both sides; a closing quote ends one too (cmd.exe /c ""x.cmd" --json") }
  Result:= TRegEx.IsMatch(ACmdLine, '(?i)(?<=^|\s)--(?:json|preview-json|format(?:\s+|=)"?json"?)(?=$|[\s"])');
end;

{ Each non-empty stderr line to GEngineStderrHook; a hook that raises is dropped, as GEngineMissingHook is. }
procedure ReportEngineStderr(const AStderr: string);
begin
  if (AStderr = '') or not Assigned(GEngineStderrHook) then Exit;
  try
    for var Line: string in AStderr.Split([#10]) do
      if Line.Trim <> '' then GEngineStderrHook(Line.TrimRight);
  except  // dl:ok try-except-swallowed@aac4 -- REVIEWED 2026-12-23 PLUGINFIX24: the hook is dropped, which is the handling; a log line must not fail the run
    on Exception do GEngineStderrHook:= nil;  // dl:ok catch-all-not-handled@fe75 -- REVIEWED 2026-12-23 PLUGINFIX24: the hook IS the log, so there is nowhere else to write the failure; dropping it is the handling
  end;
end;

function WithoutUnreadFiles(const AOutput: string; out AUnread: TArray<TPair<string, string>>): string;
const
  { written by DRagLint.CLI.Unreadable }
  MEMBER_NAME = 'unreadable_files';
  ROW_RULE    = 'unreadable-files';

  { The rows of pRows that name an unread file; pTake takes them out. }
  procedure Collect(const pRows: TJSONArray; pTake: Boolean);
  begin
    for var I: Integer:= pRows.Count - 1 downto 0 do
    begin
      if pRows.Items[I] is not TJSONObject then Continue;
      var Row: TJSONObject:= TJSONObject(pRows.Items[I]);
      if not SameText(Row.GetValue<string>('rule', ''), ROW_RULE) then Continue;
      AUnread:= [TPair<string, string>.Create(Row.GetValue<string>('file_path', ''), Row.GetValue<string>('message', ''))] + AUnread;
      if pTake then pRows.Remove(I).Free;
    end;
  end;

begin
  AUnread:= nil;
  Result:= AOutput;
  if not (AOutput.Contains(MEMBER_NAME) or AOutput.Contains(ROW_RULE)) then Exit;
  var Start: Integer:= JsonDocStart(AOutput);
  if Start = 0 then Exit;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(AOutput.Substring(Start - 1));
  try
    if Doc is TJSONArray then Collect(TJSONArray(Doc), True)
    else if (Doc is TJSONObject) and (TJSONObject(Doc).GetValue(MEMBER_NAME) is TJSONArray) then
    begin
      Collect(TJSONArray(TJSONObject(Doc).GetValue(MEMBER_NAME)), False);
      TJSONObject(Doc).RemovePair(MEMBER_NAME).Free;
    end;
    if AUnread <> nil then Result:= AOutput.Substring(0, Start - 1) + Doc.ToJSON;
  finally
    Doc.Free;
  end;
end;

const
  CLI_RESULT_SCHEMA = 'drag-lint/cli-result/1'; { written by DRagLint.CLI.JsonGuard }

{ The lines of a cli-result document; nil when the text is none. The caller frees pDoc. }
function CliResultLines(const pText: string; out pDoc: TJSONValue): TJSONArray;
begin
  Result:= nil;
  pDoc:= nil;
  if not pText.Contains(CLI_RESULT_SCHEMA) then Exit;
  pDoc:= TJSONObject.ParseJSONValue(pText);
  if (pDoc is not TJSONObject) or (pDoc.GetValue<string>('schema', '') <> CLI_RESULT_SCHEMA) then Exit;
  if TJSONObject(pDoc).GetValue('lines') is TJSONArray then Result:= TJSONArray(TJSONObject(pDoc).GetValue('lines'));
end;

function CliResultAsText(const AOutput: string): string;
begin
  Result:= AOutput;
  var Doc: TJSONValue;
  var Lines: TJSONArray:= CliResultLines(AOutput, Doc);
  try
    if (Lines = nil) or (Lines.Count = 0) then Exit;
    var Text: TStringBuilder:= TStringBuilder.Create;
    try
      for var Line: TJSONValue in Lines do Text.AppendLine(Line.Value);
      Result:= Text.ToString;
    finally
      Text.Free;
    end;
  finally
    Doc.Free;
  end;
end;

{ AStdout; a failed cli-result document without a line gets the lines of AStderr. }
function WithReason(const AStdout, AStderr: string): string;
begin
  Result:= AStdout;
  if AStderr.Trim = '' then Exit;
  var Doc: TJSONValue;
  var Lines: TJSONArray:= CliResultLines(AStdout, Doc);
  try
    if (Lines = nil) or (Lines.Count > 0) or (Doc.GetValue<Integer>('exit_code', 0) = 0) then Exit;
    for var Line: string in AStderr.Split([#10]) do
      if Line.Trim <> '' then Lines.Add(Line.TrimRight);
    Result:= Doc.ToJSON;
  finally
    Doc.Free;
  end;
end;

function JsonRunOutput(const AStdout, AStderr: string): string;
begin
  ReportEngineStderr(AStderr);
  var Unread: TArray<TPair<string, string>>;
  Result:= WithoutUnreadFiles(if AStdout.Trim <> '' then WithReason(AStdout, AStderr) else AStderr, Unread);
  if Assigned(GUnreadFileHook) then
    for var One: TPair<string, string> in Unread do GUnreadFileHook(One.Key, One.Value);
end;

function ProcRunBeatText: string;
begin
  TMonitor.Enter(GJobsLock);
  try
    Result:= GBeatText;
  finally
    TMonitor.Exit(GJobsLock);
  end;
end;

procedure RegisterJob(AProcess, AJob: THandle);
begin
  TMonitor.Enter(GJobsLock);
  try
    GJobs.AddOrSetValue(AProcess, AJob);
  finally
    TMonitor.Exit(GJobsLock);
  end;
end;

procedure UnregisterJob(AProcess: THandle);
begin
  TMonitor.Enter(GJobsLock);
  try
    GJobs.Remove(AProcess);
  finally
    TMonitor.Exit(GJobsLock);
  end;
end;

{ A private DUPLICATE of the job registered for AProcess, or 0. A duplicate, so
  the run's own CloseHandle(Job) cannot close it under a killer still using it.
  The caller closes it. }
function DuplicateJobFor(AProcess: THandle): THandle;
var
  Job: THandle;
begin
  Result:= 0;
  TMonitor.Enter(GJobsLock);
  try
    if GJobs.TryGetValue(AProcess, Job)
       and not DuplicateHandle(GetCurrentProcess, Job, GetCurrentProcess, @Result, 0, False, DUPLICATE_SAME_ACCESS) then
      Result:= 0;
  finally
    TMonitor.Exit(GJobsLock);
  end;
end;

{ True when no process of AJob is alive. A query that fails answers True: it
  cannot tell, and the caller has already waited for the direct child. }
function JobIsEmpty(AJob: THandle): Boolean;
var
  Info: TJobAccounting;
begin
  FillChar(Info, SizeOf(Info), 0);
  if not QueryInformationJobObject(AJob, JobObjectBasicAccountingInformation, @Info, SizeOf(Info), nil) then Exit(True);
  Result:= Info.ActiveProcesses = 0;
end;

{ CPU time (user + kernel, 100 ns units) burnt so far by AJob's whole tree --
  terminated members included -- or, with no job, by AProcess alone. }
function TreeCpu100ns(AProcess, AJob: THandle): Int64;
var
  Info                               : TJobAccounting;
  CreateT, ExitT, KernelT, UserT     : TFileTime     ;
begin
  if (AJob <> 0) and QueryInformationJobObject(AJob, JobObjectBasicAccountingInformation, @Info, SizeOf(Info), nil) then
    Exit(Info.TotalUserTime + Info.TotalKernelTime);
  if not GetProcessTimes(AProcess, CreateT, ExitT, KernelT, UserT) then Exit(0);
  { a FILETIME is the little-endian 64-bit count of 100 ns units }
  Result:= PInt64(@UserT)^ + PInt64(@KernelT)^;
end;

{ Milliseconds left until ADeadline (High(UInt64) = none -> INFINITE). }
function MsLeft(ADeadline: UInt64): DWORD;
var
  NowMs: UInt64;
begin
  if ADeadline = High(UInt64) then Exit(INFINITE);
  NowMs:= GetTickCount64;
  if NowMs >= ADeadline then Exit(0);
  Result:= DWORD(Min(ADeadline - NowMs, UInt64(INFINITE - 1)));
end;

{ Opens every live member of AJob for SYNCHRONIZE into AHandles; returns the
  count (at most PROCRUN_KILL_MAX_HELD). A member that is gone, or cannot be
  opened, is simply not held. }
function HoldJobMembers(AJob: THandle; var AHandles: TJobMemberHandles): Integer;
var
  List: TJobPidList;
  I   : Integer;
  H   : THandle;
begin
  Result:= 0;
  FillChar(List, SizeOf(List), 0);
  { ERROR_MORE_DATA still fills the list as far as it goes; only a failure
    that wrote nothing leaves NumberInList at 0. }
  QueryInformationJobObject(AJob, JobObjectBasicProcessIdList, @List, SizeOf(List), nil);
  for I:= 0 to Min(Integer(List.NumberInList), PROCRUN_KILL_MAX_HELD) - 1 do
  begin
    H:= OpenProcess(SYNCHRONIZE, False, DWORD(List.Ids[I]));
    if H = 0 then Continue;
    AHandles[Result]:= H;
    Inc(Result);
  end;
end;

{ Kills AJob -- every process in it -- or, when there is no job, the process
  AProcess alone; then waits up to AWaitMs (negative = forever) for AProcess AND
  every job member to be gone. True once they are.

  The members are opened BEFORE the kill and waited on by handle: the job's
  active-process count can reach zero while a terminated member's handle is
  not yet signalled, so "the job is empty" alone does not mean a caller that
  holds the grandchild will see it gone. }
function KillTree(AProcess, AJob: THandle; AWaitMs: Integer): Boolean;
var
  Deadline: UInt64;
  Held    : TJobMemberHandles;
  HeldN   : Integer;
  I       : Integer;
begin
  HeldN:= if AJob <> 0 then HoldJobMembers(AJob, Held) else 0;
  try
    if (AJob = 0) or not TerminateJobObject(AJob, PROCRUN_KILLED_EXIT_CODE) then
      TerminateProcess(AProcess, PROCRUN_KILLED_EXIT_CODE);
    Deadline:= if AWaitMs < 0 then High(UInt64) else GetTickCount64 + UInt64(AWaitMs);
    Result:= WaitForSingleObject(AProcess, MsLeft(Deadline)) = WAIT_OBJECT_0;
    if Result and (HeldN > 0) then
      Result:= WaitForMultipleObjects(HeldN, @Held[0], True, MsLeft(Deadline)) <> WAIT_TIMEOUT;
    { Anything past the held set (more members than it holds). }
    if Result and (AJob <> 0) then
      while not JobIsEmpty(AJob) do
      begin
        if MsLeft(Deadline) = 0 then Exit(False);
        Sleep(PROCRUN_KILL_POLL_MS);
      end;
  finally
    for I:= 0 to HeldN - 1 do CloseHandle(Held[I]);
  end;
end;

{ Waits up to AWaitMs for AProcess to exit or ACancel (0 = none) to be set.
  0 = exited, else PROCRUN_TIMED_OUT_EXIT_CODE / PROCRUN_CANCELLED_EXIT_CODE. }
function WaitExitOrCancel(AProcess, ACancel: THandle; AWaitMs: DWORD): Integer;
var
  Handles: array[0..1] of THandle;
  Rc     : DWORD;
begin
  Handles[0]:= AProcess;
  Handles[1]:= ACancel;
  Rc:= WaitForMultipleObjects(if ACancel <> 0 then 2 else 1, @Handles[0], False, AWaitMs);
  if Rc = WAIT_OBJECT_0 + 1 then Result:= PROCRUN_CANCELLED_EXIT_CODE
  else if Rc = WAIT_TIMEOUT then Result:= PROCRUN_TIMED_OUT_EXIT_CODE
  else Result:= 0;
end;

function IsSet(AEvent: THandle): Boolean;
begin
  Result:= (AEvent <> 0) and (WaitForSingleObject(AEvent, 0) = WAIT_OBJECT_0);
end;

{ Why a running RunCore must stop now: PROCRUN_TIMED_OUT_EXIT_CODE once
  ADeadline has passed, PROCRUN_CANCELLED_EXIT_CODE once ACancel is set, else 0. }
function StopReason(ADeadline: UInt64; ACancel: THandle): Integer;
begin
  if GetTickCount64 >= ADeadline then Result:= PROCRUN_TIMED_OUT_EXIT_CODE
  else if IsSet(ACancel) then Result:= PROCRUN_CANCELLED_EXIT_CODE
  else Result:= 0;
end;

{ The line RunCore appends to AOutput on a timeout: how long, which sign of life was missing, and why the child stood still. }
function TimedOutText(AStalledMs: Int64; ABeatSeen: Boolean; AVerdict: TStallVerdict; ACpuMs: Int64): string;
begin
  Result:= Format('drag-lint plugin: timed out after %d s without progress (%s) -- %s; the child process tree was killed',
                  [(AStalledMs + MSecsPerSec div 2) div MSecsPerSec,
                   if ABeatSeen then 'its heartbeat status did not change' else 'no output, no CPU',
                   StallVerdictText(AVerdict, ACpuMs)]);
end;

{ The line RunCore appends to AOutput on a cancel. }
function CancelledText: string;
begin
  Result:= 'drag-lint plugin: cancelled; the child process tree was killed';
end;

{ The line RunCore appends when a child asked to stand down did not exit within its grace. }
function StandDownKilledText(AGraceMs: Integer): string;
begin
  Result:= Format('drag-lint plugin: cancelled; the child did not stand down within %d s and its process tree was killed',
                  [(AGraceMs + MSecsPerSec div 2) div MSecsPerSec]);
end;

{ Sends the control channel's `shutdown` to the engine with pid APid, on a thread of its own: the request
  blocks until the engine answers (once it has rolled back), and RunCore must keep draining the child's
  output meanwhile. The caller WaitFor's and frees the thread once the child is gone -- its pipe is gone
  then, so the request has returned. A program that has just started has no pipe yet: it is asked again
  until it answers, is gone, or the grace has ended (2.10). }
function StartStandDown(APid: DWORD; AGraceMs: Integer): TThread;
begin
  { opened here, while the caller holds the process and its id cannot be given to another one }
  var Child: THandle:= OpenProcess(SYNCHRONIZE, False, APid);
  Result:= CreateOwnedAnonymousThread(
    procedure
    var
      Reply, Err: string;
    begin
      var Deadline: UInt64:= GetTickCount64 + UInt64(AGraceMs);
      try
        repeat
          if ControlRequest(ControlPipeNameFor(APid), CONTROL_MSG_SHUTDOWN + #9 + IntToStr(AGraceMs),
            PROCRUN_STANDDOWN_CONNECT_MS, Reply, Err) then Exit;
        until (Child = 0) or (WaitForSingleObject(Child, PROCRUN_STANDDOWN_RETRY_MS) <> WAIT_TIMEOUT) or (GetTickCount64 >= Deadline);
      finally
        if Child <> 0 then CloseHandle(Child);
      end;
    end);
  Result.FreeOnTerminate:= False;
  Result.Start;
end;

{ The one body behind every runner in this unit.

  AHandleOut = nil  -> this function owns PI.hProcess and closes it (the
                       original, uncancellable contract).
  AHandleOut <> nil -> the handle is published to the caller the instant the
                       child exists, and the CALLER closes it. Its job is
                       registered against it until this function returns, so
                       KillProcess on it kills the tree.
  AOnChunk  <> nil  -> each chunk read goes there instead of into AOutput.

  THE BUDGET COVERS THE WHOLE RUN (B-19), and so does ACancel (1.31.6): the
  pipe is peeked, read only when it holds data, and the clock and the cancel
  event are checked on every pass. Since fix/late-results (owner ruling
  2026-11-01) the budget is a STALL budget: every chunk read and every
  PROCRUN_CPU_PROGRESS_100NS of tree CPU moves the deadline, so only a child
  with neither output nor CPU for ATimeoutMs is killed -- 1.40: for a child with a
  heartbeat, neither output nor a status change (CheckBeat); an idle pass parks on the child's handle
  for PROCRUN_POLL_MS. On expiry or cancel the whole job -- the child and
  everything it spawned -- is terminated.

  AStandDownGraceMs > 0 (lane X-BT): a cancel first asks the child to stand
  down (StartStandDown) and keeps draining for the grace; the child's own exit
  ends the run normally, the end of the grace kills the tree. }
function IsEmptyExeCommand(const ACmdLine: string): Boolean;
begin
  Result:= TrimLeft(ACmdLine).StartsWith('""');
end;

procedure ReportEngineMissing;
begin
  if not Assigned(GEngineMissingHook) then Exit;
  try
    GEngineMissingHook();
  except  // dl:ok try-except-swallowed@01cd -- the hook is dropped, which is the handling: a status note must not fail the refusal
    on Exception do GEngineMissingHook:= nil; { a hook that failed once is not asked again }
  end;
end;

function RunCore(const ACmdLine: string; out AOutput: string; ATimeoutMs: Integer;  // dl:ok too-many-parameters@59d4, cyclomatic-complexity@6c0c, too-many-locals@43b4, cognitive-complexity@a31c -- REVIEWED 2026-12-23 PLUGINFIX24: the stderr pipe of a JSON run (AErrOut) added one parameter, its handles and the second Drain to the SAME read loop -- both pipes must be polled in one loop or a full one blocks the child; REVIEWED 2026-11-29 NITS-3: the one private body behind four public runners; each parameter is one of their distinct contracts (lane X-BT added the stand-down grace), and a record would carry the same nine fields; the branches are the read loop's stop reasons, kept in one place on purpose
  ACreationFlags: DWORD; AHandleOut: PHandle; APidOut: PDWORD; ACancel: THandle;
  const AOnChunk: TChunkProc; AStandDownGraceMs: Integer = 0; AErrOut: PString = nil): Integer;
var
  SA        : TSecurityAttributes;
  ReadPipe  : THandle            ;
  WritePipe : THandle            ;
  ErrRead   : THandle            ; { PLUGINFIX24: stderr's own pipe when AErrOut <> nil, else 0 (merged into stdout) }
  ErrWrite  : THandle            ;
  ErrRaw    : TBytesStream       ;
  OutOpen   : Boolean            ;
  ErrOpen   : Boolean            ;
  Got       : Boolean            ;
  SI        : TStartupInfoW      ;
  PI        : TProcessInformation;
  Buf       : array[0..PROCRUN_PIPE_CHUNK - 1] of AnsiChar;
  BytesRead : DWORD              ;
  ExitCode  : DWORD              ;
  WideCmd   : string             ;
  SB        : TStringBuilder     ;
  Raw       : TBytesStream       ;
  Job       : THandle            ;
  Avail     : DWORD              ;
  Deadline  : UInt64             ;
  Stop      : Integer            ; { 0, PROCRUN_TIMED_OUT_EXIT_CODE or PROCRUN_CANCELLED_EXIT_CODE }
  Registered: Boolean            ;
  StandDown : TThread            ; { the stand-down request in flight; nil = none asked }
  CpuMark   : Int64              ; { tree CPU time at the last progress mark }
  Rc        : Integer            ;
  Slice     : DWORD              ;
  BeatSeen  : Boolean            ; { 1.40: the child answered a heartbeat at least once }
  BeatSeq   : Int64              ; { the status counter of its last answer }
  NextBeat  : UInt64             ; { when to ask again }
  Stalled   : UInt64             ; { MSG312: the last sign of life, }
  StallCpu  : Int64              ; { the tree CPU time at that moment, }
  Verdict   : TStallVerdict      ; { and what the stop found }

  { The processor time of the child's tree since the last sign of life. }
  function StalledCpuMs: Int64;
  begin
    Result:= (TreeCpu100ns(PI.hProcess, Job) - StallCpu) div (TTimeSpan.TicksPerMillisecond);
  end;

  { Progress (output read, CPU burnt, or -- once the child has a heartbeat -- its status changed) moves
    the stall deadline. Once a stand-down has begun the deadline is the end of its grace and never moves. }
  procedure NoteProgress;
  begin
    if (ATimeoutMs <= 0) or (StandDown <> nil) then Exit;
    Stalled := GetTickCount64;
    StallCpu:= TreeCpu100ns(PI.hProcess, Job);
    Deadline:= Stalled + UInt64(ATimeoutMs);
  end;

  { MSG312: the stall budget is over. A child whose threads want the processor and hardly get it is starved by other programs, not
    hung: it gets the budget once more, again and again, and the status says what it waits for. On the main thread the IDE stands still
    meanwhile, so there it ends after PROCRUN_STARVED_UI_BUDGETS. A cancel works all the time. }
  function StillStarved: Boolean;
  begin
    Verdict:= JudgeStall(GetTickCount64 - Stalled, StalledCpuMs, WantsProcessor(PI.dwProcessId));
    Result:= False and (Verdict = svStarved)
      and ((GetCurrentThreadId <> MainThreadID) or (GetTickCount64 - Stalled < UInt64(ATimeoutMs) * PROCRUN_STARVED_UI_BUDGETS));
    if not Result then Exit;
    Deadline:= GetTickCount64 + UInt64(ATimeoutMs);
    PublishBeat(PI.dwProcessId, STARVED_NOTE);
  end;

  { 1.40 heartbeat (owner design 2026-11-01): every PROCRUN_BEAT_POLL_MS ask the child for its status. A
    CHANGED status (seq) is progress; an unchanged one, or no answer from a child that answered before, is
    not -- so a frozen engine is killed when the stall budget runs out however busy its CPU is. }
  procedure CheckBeat;
  var
    B: TEngineBeat;
  begin
    if GetTickCount64 < NextBeat then Exit;
    { At least four asks per stall budget: a change is only SEEN when asked, so a poll as long as the
      budget would race the deadline (a short-budget job killed while its status moves). }
    NextBeat:= GetTickCount64 + UInt64(if (ATimeoutMs > 0) and (ATimeoutMs div PROCRUN_BEAT_PER_BUDGET < PROCRUN_BEAT_POLL_MS)
                                       then ATimeoutMs div PROCRUN_BEAT_PER_BUDGET else PROCRUN_BEAT_POLL_MS);
    if not RequestEngineBeat(PI.dwProcessId, PROCRUN_BEAT_CONNECT_MS, B) then Exit;
    if (not BeatSeen) or (B.Seq <> BeatSeq) then NoteProgress;
    BeatSeen:= True;
    BeatSeq := B.Seq;
    PublishBeat(PI.dwProcessId, BeatDisplayText(B));
  end;

  { CPU is progress only for a child WITHOUT a heartbeat (an older engine, a wrapper, a non-engine exe):
    a child that reports its status is alive exactly when the status moves. }
  procedure CheckCpu;
  var
    Cpu: Int64;
  begin
    CheckBeat;
    if BeatSeen then Exit;
    Cpu:= TreeCpu100ns(PI.hProcess, Job);
    if Cpu - CpuMark < PROCRUN_CPU_PROGRESS_100NS then Exit;
    CpuMark:= Cpu;
    NoteProgress;
  end;

  { A graceful cancel (AStandDownGraceMs > 0): the first cancel starts the stand-down and moves the
    deadline to the end of the grace; from then the cancel is ignored and the deadline means "kill". }
  function Reason(AStop: Integer): Integer;
  begin
    Result:= AStop;
    if (AStop = PROCRUN_TIMED_OUT_EXIT_CODE) and (StandDown = nil) and StillStarved then Exit(0);
    if AStandDownGraceMs <= 0 then Exit;
    if StandDown = nil then
    begin
      if AStop <> PROCRUN_CANCELLED_EXIT_CODE then Exit;
      StandDown:= StartStandDown(PI.dwProcessId, AStandDownGraceMs);
      Deadline := GetTickCount64 + UInt64(AStandDownGraceMs);
      Exit(0);
    end;
    if AStop = PROCRUN_CANCELLED_EXIT_CODE then Result:= 0
    else if AStop = PROCRUN_TIMED_OUT_EXIT_CODE then Result:= PROCRUN_CANCELLED_EXIT_CODE;
  end;

  { Reads what APipe holds right now: as one chunk to ASink when one is given, else into ARaw. False when nothing was read;
    AOpen goes False at EOF -- a failed peek or read is the broken pipe: every writer has closed it. }
  function Drain(APipe: THandle; ARaw: TBytesStream; const ASink: TChunkProc; var AOpen: Boolean): Boolean;
  begin
    Result:= False;
    Avail:= 0;
    if not PeekNamedPipe(APipe, nil, 0, nil, @Avail, nil) then
    begin
      AOpen:= False;
      Exit;
    end;
    if Avail = 0 then Exit;
    if Avail > SizeOf(Buf) - 1 then Avail:= SizeOf(Buf) - 1;
    BytesRead:= 0;
    if (not ReadFile(APipe, Buf[0], Avail, BytesRead, nil)) or (BytesRead = 0) then
    begin
      AOpen:= False;
      Exit;
    end;
    { PLUGINIO: bytes are collected and decoded as UTF-8 ONCE after the loop -- a per-chunk ANSI
      conversion garbled non-ASCII text and broke a sequence split across two reads. }
    if Assigned(ASink) then
    begin
      Buf[BytesRead]:= #0;
      ASink(AnsiString(Buf));
    end
    else ARaw.WriteBuffer(Buf[0], BytesRead);
    Result:= True;
  end;

begin
  StandDown:= nil;
  Result:= -1;
  AOutput:= '';
  if Assigned(AErrOut) then AErrOut^:= '';
  if AHandleOut <> nil then AHandleOut^:= 0;
  if APidOut    <> nil then APidOut^   := 0;
  { A cancel already set spawns nothing: a queue shutdown can land between
    dequeuing a job and starting it. }
  if IsSet(ACancel) then Exit(PROCRUN_CANCELLED_EXIT_CODE);
  { No engine resolved: the site formatted '' into `"%s" verb`. CreateProcessW would
    fail with an error nobody shows, so the caller's report came out empty. }
  if IsEmptyExeCommand(ACmdLine) then
  begin
    AOutput:= PROCRUN_ENGINE_NOT_FOUND_TEXT;
    ReportEngineMissing;
    Exit;
  end;
  SA.nLength:= SizeOf(SA);
  SA.bInheritHandle:= True;
  SA.lpSecurityDescriptor:= nil;
  if not CreatePipe(ReadPipe, WritePipe, @SA, PROCRUN_PIPE_BUFFER) then Exit;
  ErrRead := 0;
  ErrWrite:= 0;
  if Assigned(AErrOut) and not CreatePipe(ErrRead, ErrWrite, @SA, PROCRUN_PIPE_BUFFER) then
  begin
    CloseHandle(ReadPipe);
    CloseHandle(WritePipe);
    Exit;
  end;
  Registered:= False;
  FillChar(PI, SizeOf(PI), 0);
  { The job is what makes a timeout, a cancel or a KillProcess kill the TREE: a
    cmd.exe /c wrapper, or the engine's own dcc / graph children, inherit the
    pipe's write end, and killing only the direct child leaves them holding it
    open. No KILL_ON_JOB_CLOSE: a child that ends normally may leave a detached
    process behind on purpose, and closing the job must not take that down. }
  Job:= CreateJobObject(nil, nil);
  try
    SetHandleInformation(ReadPipe, HANDLE_FLAG_INHERIT, 0);
    if ErrRead <> 0 then SetHandleInformation(ErrRead, HANDLE_FLAG_INHERIT, 0);
    FillChar(SI, SizeOf(SI), 0);
    SI.cb:= SizeOf(SI);
    SI.dwFlags   := STARTF_USESTDHANDLES;
    SI.hStdOutput:= WritePipe;
    SI.hStdError := if ErrWrite <> 0 then ErrWrite else WritePipe;
    SI.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
    WideCmd:= ACmdLine;
    UniqueString(WideCmd);
    { Suspended, so the child cannot spawn anything before it is in the job. }
    if not CreateProcessOwnHandles(nil, PWideChar(WideCmd), ACreationFlags or CREATE_SUSPENDED, SI, PI) then
    begin
      CloseHandle(WritePipe);
      if ErrWrite <> 0 then CloseHandle(ErrWrite);
      Exit;
    end;
    { A job that cannot take the child (an enclosing job that forbids nesting)
      degrades to killing the direct child only. }
    if (Job <> 0) and not AssignProcessToJobObject(Job, PI.hProcess) then
    begin
      CloseHandle(Job);
      Job:= 0;
    end;
    { BEFORE the read loop below, never after it -- see the unit header. The
      job is registered first, so a kill that sees the handle finds the job. }
    if (AHandleOut <> nil) and (Job <> 0) then
    begin
      RegisterJob(PI.hProcess, Job);
      Registered:= True;
    end;
    if AHandleOut <> nil then AHandleOut^:= PI.hProcess    ;
    if APidOut    <> nil then APidOut^   := PI.dwProcessId ;
    ResumeThread(PI.hThread);
    CloseHandle(WritePipe);
    if ErrWrite <> 0 then CloseHandle(ErrWrite);
    Stalled := GetTickCount64;
    StallCpu:= 0;
    Verdict := svHung;
    Deadline:= if ATimeoutMs > 0 then Stalled + UInt64(ATimeoutMs) else High(UInt64);
    CpuMark := 0;
    BeatSeen:= False;
    BeatSeq := 0;
    NextBeat:= 0;
    SB:= TStringBuilder.Create;
    Raw:= TBytesStream.Create;
    ErrRaw:= TBytesStream.Create;
    try
      OutOpen:= True;
      ErrOpen:= ErrRead <> 0;
      repeat
        Stop:= Reason(StopReason(Deadline, ACancel));
        if Stop <> 0 then Break;
        Got:= False;
        if OutOpen then Got:= Drain(ReadPipe, Raw, AOnChunk, OutOpen);
        if ErrOpen then Got:= Drain(ErrRead, ErrRaw, nil, ErrOpen) or Got;
        { EOF once every pipe we read is closed (with one pipe: stdout's EOF, as before PLUGINFIX24) }
        if not (OutOpen or ErrOpen) then Break;
        if not Got then
        begin
          { Idle. Once the child has exited its handle is signalled, and the
            slice becomes a plain sleep while a grandchild still holding the
            pipe finishes. A silent child that burns CPU is working. }
          if WaitForSingleObject(PI.hProcess, PROCRUN_POLL_MS) = WAIT_OBJECT_0 then Sleep(PROCRUN_POLL_MS);
          CheckCpu;
          Continue;
        end;
        NoteProgress;
        CheckBeat; { a chatty child is alive by its output; this only keeps the UI's progress text fresh }
      until False;
      if Assigned(AErrOut) and (ErrRaw.Size > 0) then
        AErrOut^:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(Copy(ErrRaw.Bytes, 0, Integer(ErrRaw.Size))));
      if Raw.Size > 0 then
        SB.Append(TEncoding.UTF8.GetString(EnsureUtf8Bytes(Copy(Raw.Bytes, 0, Integer(Raw.Size)))));
      { EOF is normally the exit, but a child can close its stdout and keep
        running: the exit is bounded by the stall budget (CPU still counts as
        progress), by the cancel, and -- once one began -- by the stand-down
        grace. Waited in slices so the CPU can be looked at. }
      while Stop = 0 do
      begin
        CheckCpu;
        Slice:= MsLeft(Deadline);
        if Slice > PROCRUN_POLL_MS then Slice:= PROCRUN_POLL_MS;
        Rc:= WaitExitOrCancel(PI.hProcess, if StandDown = nil then ACancel else 0, Slice);
        if Rc = 0 then Break; { exited }
        if (Rc = PROCRUN_TIMED_OUT_EXIT_CODE) and (MsLeft(Deadline) > 0) then Continue; { only the slice ended }
        Stop:= Reason(Rc);
      end;
      if Stop <> 0 then
      begin
        var Notice: string:= if Stop = PROCRUN_TIMED_OUT_EXIT_CODE then TimedOutText(GetTickCount64 - Stalled, BeatSeen, Verdict, StalledCpuMs) else '';
        KillTree(PI.hProcess, Job, PROCRUN_KILL_WAIT_MS);
        if (SB.Length > 0) and (SB.Chars[SB.Length - 1] <> #10) then SB.AppendLine;
        if Stop = PROCRUN_TIMED_OUT_EXIT_CODE then SB.Append(Notice)
        else if StandDown <> nil then SB.Append(StandDownKilledText(AStandDownGraceMs))
        else SB.Append(CancelledText);
        Result:= Stop;
      end
      else
      begin
        GetExitCodeProcess(PI.hProcess, ExitCode);
        Result:= Integer(ExitCode);
      end;
      AOutput:= SB.ToString;
    finally
      ErrRaw.Free;
      Raw.Free;
      SB.Free;
    end;
    { A published handle belongs to the caller: a killer thread may be holding
      it right now, and closing it here would be a use-after-close. }
    if AHandleOut = nil then CloseHandle(PI.hProcess);
    CloseHandle(PI.hThread );
  finally
    if PI.dwProcessId <> 0 then WithdrawBeat(PI.dwProcessId);
    { the child is gone (exited or killed), so its pipe is: the request has returned or fails now }
    if StandDown <> nil then
    begin
      if JoinOrPin(StandDown, PROCRUN_STANDDOWN_JOIN_MS, 'procrun stand-down') then
        StandDown.Free
      else
        StandDown.FreeOnTerminate:= True; { detach: a leaked thread beats a hung IDE }
    end;
    { Unregistered BEFORE the job is closed: a KillProcess from now on falls
      back to the direct child, which has exited. }
    if Registered then UnregisterJob(PI.hProcess);
    CloseHandle(ReadPipe);
    if ErrRead <> 0 then CloseHandle(ErrRead);
    if Job <> 0 then CloseHandle(Job);
  end;
end;

function RunCaptureStdout(const ACmdLine: string; out AOutput: string; ATimeoutMs: Integer;
  ACancel: THandle = 0; AStandDownGraceMs: Integer = 0): Integer;
var
  Err: string;
begin
  if not CommandWantsJson(ACmdLine) then
    Exit(RunCore(ACmdLine, AOutput, ATimeoutMs, CREATE_NO_WINDOW, nil, nil, ACancel, nil, AStandDownGraceMs));
  Result:= RunCore(ACmdLine, AOutput, ATimeoutMs, CREATE_NO_WINDOW, nil, nil, ACancel, nil, AStandDownGraceMs, @Err);
  AOutput:= JsonRunOutput(AOutput, Err);
end;

function RunCaptureStdoutCancellable(const ACmdLine: string; out AOutput: string;
  ATimeoutMs: Integer; APriority: DWORD; out AHandle: THandle; out APid: DWORD): Integer;
var
  Err: string;
begin
  { @AHandle / @APid are the CALLER's variables -- that indirection is what
    lets RunCore publish them while this call is still blocked. }
  if not CommandWantsJson(ACmdLine) then
    Exit(RunCore(ACmdLine, AOutput, ATimeoutMs, CREATE_NO_WINDOW or APriority, @AHandle, @APid, 0, nil));
  Result:= RunCore(ACmdLine, AOutput, ATimeoutMs, CREATE_NO_WINDOW or APriority, @AHandle, @APid, 0, nil, 0, @Err);
  AOutput:= JsonRunOutput(AOutput, Err);
end;

function KillProcess(AHandle: THandle; AWaitMs: Integer = PROCRUN_KILL_WAIT_MS): Boolean;
var
  Job: THandle;
begin
  Result:= False;
  if AHandle = 0 then Exit;
  Job:= DuplicateJobFor(AHandle);
  try
    { Already gone is a SUCCESSFUL kill: the child may have finished between the
      supersession decision and this call, and reporting that as a failure would
      send the worker down a retry path for work that is already over -- unless
      its job still holds a grandchild, which keeps the run parked on the pipe
      and is exactly what the caller wants gone. }
    if (WaitForSingleObject(AHandle, 0) = WAIT_OBJECT_0) and ((Job = 0) or JobIsEmpty(Job)) then Exit(True);
    Result:= KillTree(AHandle, Job, AWaitMs);
  finally
    if Job <> 0 then CloseHandle(Job);
  end;
end;

procedure CloseProcessHandle(var AHandle: THandle);
begin
  if AHandle = 0 then Exit;
  CloseHandle(AHandle);
  AHandle:= 0;
end;

{ One complete line of child output (raw bytes) as text. PLUGINIO2: the streaming path used to convert as ANSI,
  garbling non-ASCII text. The buffer holds BYTES and is cut only at #10 (never inside a UTF-8 sequence), so a
  character split across two pipe reads is already whole here; it is decoded once, as UTF-8, or as ANSI when it is no
  UTF-8 (a strict decoder raises, and the whole output would be lost for one byte). }
function Utf8Line(const ALine: AnsiString): string;
var
  Bytes: TBytes;
begin
  if ALine = '' then Exit('');
  SetLength(Bytes, Length(ALine));
  Move(ALine[1], Bytes[0], Length(ALine));
  Result:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(Bytes));
end;

function RunCaptureStreaming(const ACmdLine: string; AOnLine: TOnLineProc; out AExitCode: Integer;
  ATimeoutMs: Integer; ACancel: THandle = 0): Boolean;
var
  LineBuffer: AnsiString;  Unused    : string    ;
begin
  { A cancel already set spawns nothing -- and says so with False. }
  if IsSet(ACancel) then
  begin
    AExitCode:= PROCRUN_CANCELLED_EXIT_CODE;
    Exit(False);
  end;
  LineBuffer:= '';
  AExitCode:= RunCore(ACmdLine, Unused, ATimeoutMs, CREATE_NO_WINDOW, nil, nil, ACancel,
    procedure(const AChunk: AnsiString)
    var
      StartPos: Integer   ;
      LineEnd : Integer   ;
      Line    : AnsiString;
    begin
      LineBuffer:= LineBuffer + AChunk;
      StartPos:= 1;
      repeat
        { A byte scan, not Pos: Pos has no AnsiString overload and would round-trip
          the buffer through UnicodeString on every pass. }
        LineEnd:= StartPos;
        while (LineEnd <= Length(LineBuffer)) and (LineBuffer[LineEnd] <> #10) do Inc(LineEnd);
        if LineEnd > Length(LineBuffer) then Break;
        { CRLF -> LF: drop the trailing #13. }
        Line:= Copy(LineBuffer, StartPos, LineEnd - StartPos);
        if (Line <> '') and (Line[Length(Line)] = #13) then SetLength(Line, Length(Line) - 1);
        AOnLine(Utf8Line(Line));
        StartPos:= LineEnd + 1;
      until False;
      { Keep the unfinished tail for the next chunk. }
      if StartPos <= Length(LineBuffer) then LineBuffer:= Copy(LineBuffer, StartPos, MaxInt)
      else LineBuffer:= '';
    end);
  Result:= AExitCode <> -1;
  if not Result then Exit;
  { The partial line at EOF, then the notice a stopped run ends with. }
  if LineBuffer <> '' then AOnLine(Utf8Line(LineBuffer));
  { With a chunk sink RunCore's AOutput holds nothing but that notice (1.40: it alone knows whether the
    child had a heartbeat, which the timeout notice names). }
  if (AExitCode = PROCRUN_TIMED_OUT_EXIT_CODE) or (AExitCode = PROCRUN_CANCELLED_EXIT_CODE) then
    AOnLine(Trim(Unused));
end;

initialization
  GJobsLock:= TObject.Create;
  GJobs    := TDictionary<THandle, THandle>.Create;

finalization
  { v1.63 SHUT2: bracketed in the telemetry log -- a BEGIN with no END names where a shutdown died }
  TeardownTrace('ProcRun: finalization BEGIN');
  FreeAndNil(GJobs);
  FreeAndNil(GJobsLock);

  TeardownTrace('ProcRun: finalization END');
end.
