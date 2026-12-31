unit DRagLint.Core.ControlChannel;

{ ---------------------------------------------------------------------------
  THE MAINTENANCE CONTROL CHANNEL -- a documented, local, user-scoped way to
  ask a long-lived engine to stand down.  docs\PLAN-maintenance-shutdown-channel.md

  WHY IT EXISTS
    Staging a new engine, or re-parsing an index, needs the engines that hold
    the file or the database to let go. Every mechanism that existed keyed on
    the OWNER going away: LSP shutdown/exit rides the editor's own stdio and
    only the editor can send it; --parent-pid fires when the spawning IDE
    dies; the Job Object when the parent dies. The maintenance case is the
    owner STAYING while a third process needs the file released. Until this
    unit the only answer was TerminateProcess, which leaves -wal/-shm sidecars
    and in-flight work behind. (`ide-release` is the plugin-side sibling: it
    asks the Delphi IDE plugin not to RESPAWN; it cannot reach an engine VS
    Code spawned, and it frees nothing itself.)

  WHAT IT IS, AND IS NOT
    * A Windows NAMED PIPE, never a TCP port. A loopback listener is reachable
      by every local user and by a browser page (DNS rebinding defeats naive
      Origin checks), and it needs a port that can collide. A pipe is not
      reachable from a browser, needs no port, and carries an ACL.
    * Per user and per session: the name carries the creating user's SID and
      the logon session id, and the pipe is created with an EXPLICIT DACL that
      grants the creating user only. A NULL DACL would grant Everyone. Remote
      clients are rejected at the pipe as well (PIPE_REJECT_REMOTE_CLIENTS).
    * It does ONE thing. Two messages exist -- `status` (describe yourself)
      and `stop-now` (stand down) -- and `status` is there only so a
      maintenance tool can learn which engine holds which database before it
      asks. Nothing here runs a query, reindexes, or takes an argument that
      names work. A control channel that can do arbitrary work is the
      "backdoor" the owner's wording reached for, and is exactly what this is
      not.
    * Every honoured or refused request is audited -- who asked (pid + exe),
      when -- on the engine's stderr (the editor's engine log captures it) and
      in %LOCALAPPDATA%\drag-lint\control-channel-audit.log, beside the
      engine-hold sentinel and for the same reason (TEMP is per-process).

  WHO LISTENS -- ONE gate, ControlChannelEnabledFor, and it is PROVISIONAL.
    See that function.

  WIRE -- one message per connection, UTF-8, TAB-separated, LF-terminated:
    status                   -> status<TAB>pid<TAB>version<TAB>extractor<TAB>db...
    status<TAB>role<TAB>beat -> ... extractor<TAB>role=<verb><TAB>beat=<seq|action|step|n|total|age-ms><TAB>db...
                                (each extra field only when its argument is asked; 1.39.1 role, 1.40 beat)
    The 1.40 HEARTBEAT pipe (BEAT_PIPE_PREFIX, see "ENGINE HEARTBEAT" below) speaks the same
    `status` and answers everything else `unknown` -- it is never a stand-down channel.
    shutdown[<TAB>wait-ms]   -> exiting<TAB>pid<TAB>db...   (stores closed; exit 0 follows)
                             -> busy<TAB>pid<TAB>what       (still running; nothing changed)
    anything else            -> unknown<TAB>pid             (still running; nothing changed)

  HOW THE HOST STANDS DOWN
    The LSP main thread blocks in a synchronous ReadFile on stdin, which only
    the editor writes to. So the listener (1) flags the request, (2) cancels
    the main thread's pending stdin read with CancelSynchronousIo -- ONLY
    while the host says it is inside that read, so an unrelated synchronous
    I/O (a SQLite page read inside a handler) is never the one cancelled --
    and (3) waits, up to the requested deadline, for the host to report that
    it has left its loop AND CLOSED EVERY STORE. Only then is `exiting`
    written, so a tool that reads the reply may proceed at once. If the
    deadline passes first, and no cancel has landed, the request is WITHDRAWN
    atomically, `busy` names the in-flight method, and the host carries on
    untouched. State moves through ONE interlocked word, so the host taking
    the request and the listener withdrawing it cannot both happen.
  --------------------------------------------------------------------------- }

interface

uses
  Winapi.Windows
  , System.SysUtils
  , System.Classes
  , System.SyncObjs
  ;

const
  /// <summary>How the engine begins its one line on stderr when it cannot work at all: a DLL of its folder is missing or damaged
  /// (DRagLint.Core.EngineDlls, exit code 10). The plugin looks for it and shows the rest to the user.</summary>
  ENGINE_CANNOT_WORK      = 'ERROR: drag-lint cannot work: ';
  /// <summary>Leaf prefix of every control pipe: <c>\\.\pipe\drag-lint-ctl-&lt;sid&gt;-s&lt;session&gt;-p&lt;pid&gt;</c>.</summary>
  CONTROL_PIPE_PREFIX     = 'drag-lint-ctl-';
  CONTROL_MSG_STATUS      = 'status';
  CONTROL_MSG_SHUTDOWN    = 'shutdown';
  CONTROL_REPLY_STATUS    = 'status';
  CONTROL_REPLY_EXITING   = 'exiting';
  CONTROL_REPLY_BUSY      = 'busy';
  CONTROL_REPLY_UNKNOWN   = 'unknown';
  /// <summary>1.39.1: the argument of a <c>status</c> request that asks for the engine's ROLE. An engine
  /// that knows it answers with a <c>role=&lt;verb&gt;</c> field right after the extractor version; a plain
  /// <c>status</c> (every older client) gets the old reply unchanged, and an older engine ignores the argument.</summary>
  CONTROL_STATUS_ARG_ROLE = 'role';
  /// <summary>Prefix of the role field of a status reply (a database path never starts with it).</summary>
  CONTROL_ROLE_FIELD_PREFIX = 'role=';
  /// <summary>Graceful deadline when the request names none, in ms.</summary>
  CONTROL_DEFAULT_WAIT_MS = 5000;
  /// <summary>Upper clamp on any requested deadline, in ms (10 minutes).</summary>
  CONTROL_MAX_WAIT_MS     = 600000;
  /// <summary>PROCESS_QUERY_LIMITED_INFORMATION -- not declared by Winapi.Windows;
  /// the access GetExitCodeProcess / QueryFullProcessImageName need.</summary>
  PROCESS_QUERY_LIMITED_INFORMATION_ACCESS = $1000;

/// <summary>THE ONE GATE: does an engine running <paramref name="ACommand"/>
/// open a control channel?</summary>
/// <param name="ACommand">The CLI verb the engine was started with.</param>
/// <returns>True for <c>lsp</c>, <c>cycles</c>, <c>index</c>, <c>lint-all</c> and <c>warm-rule-cache</c>
/// (and the --apply verbs below); False for every verb once SetInProcessHost ran.</returns>
/// <remarks>
/// PROVISIONAL ANSWER to the plan's open owner question (Q1, session
/// 93): honoured by every running engine, or only by one in <c>lsp</c> mode?
/// Taken as <c>lsp</c> only, in the owner's absence, for two reasons: an
/// engine in the middle of an index is the one process a stray message must
/// never stop, and the LSP servers are the processes that actually linger
/// (four were live during session 92-93, one five days old). Narrow is the
/// REVERSIBLE direction -- widening later is additive, narrowing after
/// something shipped is a breaking change. To widen: add the verb here AND
/// start the channel in that verb's dispatch branch the way the <c>lsp</c>
/// branch in DRagLint.CLI does (Create after the stores are open, Run,
/// StandDownComplete after they are closed). Nothing else consults the mode.
/// <para>WIDENED 2026-10-26 (lane X-BT, owner ruling: an IDE cycle-fix run has
/// no time limit, so its Cancel must reach the engine): <c>cycles</c> listens,
/// started by DRagLint.CLI.CycleFix.RunCycleFix -- which only a
/// <c>cycles --fix</c> run reaches -- not by the dispatch. Standing down there
/// means: kill the build it waits on, roll every written file back and exit 1
/// with "cancelled -- rolled back" (not 0: the run did not finish).</para>
/// <para>WIDENED 2026-10-28 (DEC-13 reopened, owner): <c>index</c> (single root, `--project`, `--all`) and `lint-all` listen too, started by the Do* verb through BatchChannelOpen. A stand-down is taken BETWEEN FILES (index: the storage layer's file-transaction gate, so no file row is ever half written) or between files of the lint scan (lint-all stops and prints the findings so far). Exit code CONTROL_EXIT_STOOD_DOWN.</para>
/// <para>1.69 L-CTRLPIPE: an <c>index</c> run also takes the stand-down INSIDE one file's analysis (per routine; the file's savepoint rolls back, it leaves no row) and inside the calls stage (per 1024 refs; the pass's transaction rolls back, the resolver stamp is cleared) -- RaiseIfBatchStandDownTaken, BatchStandDownExit. Before, `stop-now` answered `busy` there for the length of the file or the stage.</para>
/// <para>WIDENED 2026-10-30 (1.39.1, known issue of 1.39.0): <c>warm-rule-cache</c> listens, started by DRagLint.CLI.DoWarmRuleCache. A warm only reads and its result is disposable, so a stand-down is taken AT ONCE by a watcher thread (no safe point to wait for) and the process exits CONTROL_EXIT_STOOD_DOWN; shutdown and an index of the same database stop it, and the engine image is free again.</para>
/// <para>WIDENED 2026-11-07 (E-NARROW-CHANNEL, wave 146): <c>narrow-param</c>, <c>redundant-cast</c> (lint --fix --fix-rule redundant-cast), <c>create-enum-helper</c> and (148) <c>extract-interface</c> / <c>lazy-init</c> listen on an <c>--apply</c> run, opened by the Do* verb through DRagLint.Refactor.CompileGate.OpenGateStandDown. A stand-down is taken while the gate waits on a build: the build tree is killed, the written files are rolled back and the run ends Refusal = cancelled (exit 1).</para>
/// <para>WIDENED 2026-11-18 (1.52, BK-GATE B21): <c>extract-method</c> listens on an <c>--apply</c> run through the compile gate (OpenGateStandDown in DRagLint.CLI.DoExtractMethod); a stand-down kills the after-build, rolls the edit back and exits 1.</para>
/// <para>WIDENED 2026-11-30 (1.61, GATE): <c>lint --fix</c> listens while its <c>--apply</c> write goes through the compile gate (OpenGateStandDown in DRagLint.CLI.FinalizeAndOutput, only with a --db); a stand-down kills the build, rolls the fixes back and exits 1.</para>
/// <para>WIDENED 2026-12-01 (1.62, OWED-FIX): <c>unwith</c>, <c>find-unit</c> and <c>safe-delete</c> listen while their <c>--apply</c> write goes through the compile gate (OpenGateStandDown in DRagLint.CLI.DoUnwith / WriteFixerEdits; find-unit and safe-delete only with a --db); a stand-down kills the build, rolls the write back and exits 1.</para>
/// <para>WIDENED 2026-12-05 (1.67, TAILS167B B5): <c>data</c> listens while an <c>export --apply</c> or <c>resume</c> job runs, opened by DRagLint.CLI.Data through BatchChannelOpen with the job's output folder as its one "database" (so <c>stop-now --db &lt;out dir&gt;</c> reaches exactly that job). A stand-down is taken between frames, like Ctrl+C: the batch in flight is acknowledged, both modules are cancelled, the journal says CANCELLED, and the run exits CONTROL_EXIT_STOOD_DOWN; <c>data resume</c> continues it.</para>
/// <para>WIDENED 2026-11-16 (1.51.1, B25):<c>narrow-param</c> and <c>redundant-cast</c> also listen on a PLAN run (no <c>--apply</c>): the CLI opens the channel for every run, the planners poll TakeStandDown per decision, and a stand-down ends the run with exit 1 (nothing written).</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.StartStandDownChannel (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas), DRagLint.Core.ControlChannel.BatchChannelOpen (DRagLint.Core.ControlChannel.pas), DRagLint.Refactor.CompileGate.OpenGateStandDown (DRagLint.Refactor.CompileGate.pas)</para>
/// <para>Pure</para>
/// <para>Calls: System.StrUtils.MatchText</para>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ControlChannelEnabledFor(const ACommand: string): Boolean;

/// <summary>Marks this process as an IN-PROCESS host of DRagLint.CLI.Run: from now on no control
/// channel is opened (ControlChannelEnabledFor and BeatChannelEnabledFor answer False for every verb).</summary>
/// <remarks>
/// 1.66 TAILS166-D. An in-process host (the DLTester exes) calls DRagLint.CLI.Run many times in
/// ITS OWN process. A channel opened there carries the host's pid, so `stop-now` / `shutdown` from any
/// session of the user reaches it -- build\stage-engine.ps1 sends `stop-now` on every deploy -- and the
/// index stand-down gate ends the run with Halt(CONTROL_EXIT_STOOD_DOWN), i.e. it ends the HOST: a full
/// DLTester1 run died silently mid-battery (no RUN-END). The status-only heartbeat pipe also stayed
/// listening for the host's lifetime (it closes in finalization), so `shutdown --force` could
/// TerminateProcess the host. Call once at start-up, before the first Run; there is no way back
/// (a host is a host for its whole life). Not thread-safe against a Run in flight.
/// </remarks>
procedure SetInProcessHost;

/// <summary>True after SetInProcessHost: this process is a host that runs the CLI, not the engine itself.</summary>
/// <returns>False in the engine.</returns>
function IsInProcessHost: Boolean;

/// <summary>True for a verb whose run publishes a status pipe (BeatChannelOpen starts a thread for it).</summary>
/// <param name="ACommand">The verb; 'cycles --fix' for the repair run of cycles.</param>
/// <returns>Always False in an in-process host.</returns>
function BeatChannelEnabledFor(const ACommand: string): Boolean;

/// <summary>The current user's SID as a string (<c>S-1-5-21-...</c>).</summary>
/// <returns>The SID string, or '' when the token cannot be read.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Shutdown.DoShutdown (DRagLint.CLI.Shutdown.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BeatPipeNameFor (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.ControlPipeLeafFor (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.ListControlPipesForThisUser (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.SnapshotWritingBeats (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.TControlChannel.Create (DRagLint.Core.ControlChannel.pas)</para>
/// <para>Calls: CloseHandle, ConvertSidToStringSidW, GetCurrentProcess, GetTokenInformation, HLOCAL, LocalFree, OpenProcessToken, PTokenUser</para>
/// <para>Pure</para>
/// <para>Returns: ''; SidStr</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CurrentUserSidString: string;

/// <summary>The logon session id of the current process.</summary>
/// <returns>The session id (0 when it cannot be read).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Shutdown.DoShutdown (DRagLint.CLI.Shutdown.pas), DRagLint.Core.ControlChannel.BeatPipeNameFor (DRagLint.Core.ControlChannel.pas), DRagLint.Core.ControlChannel.ControlPipeLeafFor (DRagLint.Core.ControlChannel.pas), DRagLint.Core.ControlChannel.ListControlPipesForThisUser (DRagLint.Core.ControlChannel.pas), DRagLint.Core.ControlChannel.SnapshotWritingBeats (DRagLint.Core.ControlChannel.pas)</para>
/// <para>Calls: GetCurrentProcessId, ProcessIdToSessionId</para>
/// <para>Returns: S</para>
/// <para>Pure</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CurrentSessionId: Cardinal;

/// <summary>Full pipe name an engine with pid <paramref name="APid"/> of THIS
/// user and session would listen on.</summary>
/// <param name="APid">Process id of the engine.</param>
/// <returns><c>\\.\pipe\drag-lint-ctl-&lt;sid&gt;-s&lt;session&gt;-p&lt;pid&gt;</c>.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Common.StopStaleWarm (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.IndexRun.ForwardStandDownToChildren (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.LibraryFresh.ForwardStandDown (DRagLint.CLI.LibraryFresh.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.TControlChannel.Create (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard]DragLint.Plugin.ProcRun.StartStandDown (DragLint.Plugin.ProcRun.pas), [drag-lint]DRagLint.Refactor.CompileGate.StandDownChild (DRagLint.Refactor.CompileGate.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.ControlPipeLeafFor</para>
/// <para>Pure</para>
/// <para>Returns: PIPE_PREFIX_FULL + ControlPipeLeafFor(APid)</para>
/// <seealso cref="DRagLint.Core.ControlChannel.ControlPipeLeafFor"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ControlPipeNameFor(APid: Cardinal): string;

/// <summary>Pid encoded in a control pipe name, or 0 when the name is not one.</summary>
/// <param name="APipeLeaf">The name without the <c>\\.\pipe\</c> prefix.</param>
/// <returns>The pid, or 0.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Shutdown.PipesOfFolder (DRagLint.CLI.Shutdown.pas), DRagLint.Core.ControlChannel.ListControlPipesForThisUser (DRagLint.Core.ControlChannel.pas)</para>
/// <para>Calls: System.SysUtils.StrToIntDef, System.SysUtils.TStringHelper.LastIndexOf/1, System.SysUtils.TStringHelper.StartsWith/2, System.SysUtils.TStringHelper.Substring/1</para>
/// <para>Pure</para>
/// <para>Returns: 0; StrToIntDef(APipeLeaf.Substring(P + 2), 0)</para>
/// <seealso cref="System.SysUtils.StrToIntDef"/>
/// <seealso cref="System.SysUtils.TStringHelper.LastIndexOf"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <seealso cref="System.SysUtils.TStringHelper.Substring"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PidFromControlPipeLeaf(const APipeLeaf: string): Cardinal;

/// <summary>Every control pipe currently in the pipe namespace that belongs
/// to THIS user and session.</summary>
/// <returns>Full pipe names. A pipe disappears with its process, so this is
/// also the live instance list -- no registry file to go stale.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Shutdown.DoShutdown (DRagLint.CLI.Shutdown.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.CurrentSessionId, DRagLint.Core.ControlChannel.CurrentUserSidString, DRagLint.Core.ControlChannel.PidFromControlPipeLeaf, FindFirstFileW, FindNextFileW, System.SysUtils.IntToStr/1, System.SysUtils.TStringHelper.StartsWith/2</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.ControlChannel.CurrentSessionId"/>
/// <seealso cref="DRagLint.Core.ControlChannel.CurrentUserSidString"/>
/// <seealso cref="DRagLint.Core.ControlChannel.PidFromControlPipeLeaf"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ListControlPipesForThisUser: TArray<string>;

/// <summary>Sends ONE message to a control pipe and reads its one-line reply.</summary>
/// <param name="APipeName">Full pipe name.</param>
/// <param name="AMessage">The message without its LF terminator.</param>
/// <param name="AConnectTimeoutMs">How long to wait for a free pipe instance.</param>
/// <param name="AReply">The reply with its terminator stripped; '' on failure.</param>
/// <param name="AError">Why it failed; '' on success.</param>
/// <param name="AReplyTimeoutMs">Longest wait for the write and the whole reply; 0 (the default) waits as long as the
/// engine takes. A timeout cancels the I/O, closes the pipe and fails with "no reply within N ms" (v167 TAILS167B B5:
/// an engine whose listener never answered held `stop-now` forever).</param>
/// <returns>True when a reply was read.</returns>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetBytes</exception>
/// <remarks>
/// Without AReplyTimeoutMs the read blocks until the engine replies; for <c>shutdown</c>
/// that is bounded by the wait-ms the message itself carries.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Common.StopStaleWarm (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.IndexRun.ForwardStandDownToChildren (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.LibraryFresh.ForwardStandDown (DRagLint.CLI.LibraryFresh.pas), [drag-lint]DRagLint.CLI.Shutdown.DoShutdown (DRagLint.CLI.Shutdown.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.RequestEngineBeat (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.SnapshotWritingBeats (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard]DragLint.Plugin.ProcRun.StartStandDown (DragLint.Plugin.ProcRun.pas), [drag-lint]DRagLint.Refactor.CompileGate.StandDownChild (DRagLint.Refactor.CompileGate.pas)</para>
/// <para>Calls: CloseHandle, DRagLint.Core.ControlChannel.OpenControlPipe, DRagLint.Core.ControlChannel.ReadLineFromPipe, DRagLint.Core.ControlChannel.TimedExchange, GetLastError, System.SysUtils.SysErrorMessage, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.TStringHelper.TrimRight/1, WriteFile</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: AReply (out), AError (out)</para>
/// <seealso cref="DRagLint.Core.ControlChannel.OpenControlPipe"/>
/// <seealso cref="DRagLint.Core.ControlChannel.ReadLineFromPipe"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TimedExchange"/>
/// <seealso cref="System.SysUtils.SysErrorMessage"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ControlRequest(const APipeName, AMessage: string; AConnectTimeoutMs: Integer; out AReply, AError: string;
  AReplyTimeoutMs: Integer = 0): Boolean;

{ ---- ENGINE HEARTBEAT (1.40, owner design 2026-11-01) ----------------------
  Every engine action writes (action, step, n/total, timestamp) into ONE
  process-wide status record; a status-only listener thread -- the heartbeat
  pipe, BEAT_PIPE_PREFIX -- hands it to whoever asks (the IDE plugin, every few
  seconds). The plugin's rule: the status CHANGING = slow, keep waiting; the
  status frozen (or no answer) for N minutes = stuck, only then kill. CPU and
  output silence no longer decide anything once a beat was seen.
  WIRE: `status<TAB>beat` -> the usual status reply with one more field,
  `beat=<seq>|<action>|<step>|<n>|<total>|<age-ms>`, after the role field (if
  asked) and before the databases. The ctl pipe answers the same request.
  Design note: C:\TEMP\claude\lanes\140\agent-beat\DESIGN-heartbeat.md;
  guards DLTester DLT.T4ds1b.EngineHeartbeatGuard (engine) and
  tests\plugin\run_procrun_heartbeat.ps1 (plugin). ------------------------- }

const
  /// <summary>Leaf prefix of a heartbeat (status-only) pipe:
  /// <c>\\.\pipe\drag-lint-beat-&lt;sid&gt;-s&lt;session&gt;-p&lt;pid&gt;</c>. A DIFFERENT family from
  /// CONTROL_PIPE_PREFIX on purpose: `stop-now --all` and the staging tools enumerate control pipes only, so a
  /// verb that merely reports progress never becomes a stand-down target.</summary>
  BEAT_PIPE_PREFIX = 'drag-lint-beat-';
  /// <summary>Argument of a <c>status</c> request that asks for the heartbeat field.</summary>
  CONTROL_STATUS_ARG_BEAT = 'beat';
  /// <summary>Prefix of the heartbeat field of a status reply (a database path never starts with it).</summary>
  CONTROL_BEAT_FIELD_PREFIX = 'beat=';

type
  /// <summary>One snapshot of the engine's status record.</summary>
  /// <remarks>
  /// Seq is the ONLY change test a client may use: it grows by one on every report, so two snapshots
  /// with the same Seq mean no progress in between, whatever the other fields say.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.ControlChannel.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.TStageHeartbeat.CheckStall (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.TStageHeartbeat.ProgressSuffix (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRunMark.Count (DRagLint.CLI.IndexRunMark.pas) ?, [drag-lint]DRagLint.CLI.Shutdown.DoShutdown (DRagLint.CLI.Shutdown.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BeatDisplayText (DRagLint.Core.ControlChannel.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BeatFieldText (DRagLint.Core.ControlChannel.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BeatSnapshot (DRagLint.Core.ControlChannel.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.ParseBeatReply (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.RequestEngineBeat (DRagLint.Core.ControlChannel.pas),
  /// [dclDragLintWizard]DragLint.Plugin.LspClient.TDragLintLspClient.SampleEngineBeat (DragLint.Plugin.LspClient.pas) ?, [dclDragLintWizard]DragLint.Plugin.ProcRun.RunCore.CheckBeat (DragLint.Plugin.ProcRun.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.IndexRunMark, [drag-lint]DRagLint.CLI.Shutdown, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel, [dclDragLintWizard]DragLint.Plugin.LspClient, [dclDragLintWizard]DragLint.Plugin.ProcRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEngineBeat = record
    /// <summary>Report counter; 0 = nothing reported yet.</summary>
    Seq   : Int64 ;
    /// <summary>The verb or LSP method in progress ('' = idle).</summary>
    Action: string;
    /// <summary>Phase inside the action ('' = none).</summary>
    Step  : string;
    /// <summary>Counter inside the step.</summary>
    N     : Int64 ;
    /// <summary>Denominator of N; 0 = unknown.</summary>
    Total : Int64 ;
    /// <summary>Milliseconds since the last report, at snapshot time.</summary>
    AgeMs : Int64 ;
  end;

/// <summary>Starts a new action in the status record: action AAction, no step, n = total = 0.</summary>
/// <param name="AAction">The verb or LSP method ('' = idle).</param>
/// <remarks>
/// Thread-safe; cheap (one critical section). Every Beat* call advances Seq.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.ControlChannel.BeatChannelOpen (DRagLint.Core.ControlChannel.pas), DRagLint.LSP.Server.TLSPServer.Run (DRagLint.LSP.Server.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.BeatMarkLocked</para>
/// <seealso cref="DRagLint.Core.ControlChannel.BeatMarkLocked"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure BeatBegin(const AAction: string);

/// <summary>Starts a new step inside the current action: n = 0, total = ATotal.</summary>
/// <param name="AStep">The phase name.</param>
/// <param name="ATotal">Denominator of the step's counter; 0 = unknown.</param>
/// <remarks>
/// Thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.Execute (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.IndexRun.Stage (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.TLintPhaseProfiler.Phase (DRagLint.CLI.LintRun.pas), DRagLint.Refactor.CompileGate.ReportWaitProgress (DRagLint.Refactor.CompileGate.pas), DRagLint.Storage.SQLite.BeatStreamOpen (DRagLint.Storage.SQLite.pas) (+2 more)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.BeatMarkLocked</para>
/// <seealso cref="DRagLint.Core.ControlChannel.BeatMarkLocked"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure BeatStep(const AStep: string; ATotal: Int64 = 0);

/// <summary>Reports progress inside the current step.</summary>
/// <param name="AN">The new counter; negative = one more than before.</param>
/// <param name="ATotal">New denominator; negative = unchanged.</param>
/// <remarks>
/// Thread-safe; safe to call from hot loops (one critical section, no allocation).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ScanFiles (DRagLint.Analysis.PurityStage.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BeatTestHold (DRagLint.Core.ControlChannel.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.ReportProgress (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Storage.SQLite.ResolveLog (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BindRefStream (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BuildSymbolSearch (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BuildSymbolSearch.WriteRows (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveEnumValueRefs (DRagLint.Storage.SQLite.pas),
/// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveLibraryReadRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveLibraryTypeUseRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveMemberReadRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveParenlessCallRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveValueReadRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveWriteRefs (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.BeatMarkLocked</para>
/// <seealso cref="DRagLint.Core.ControlChannel.BeatMarkLocked"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure BeatProgress(AN: Int64 = -1; ATotal: Int64 = -1);

/// <summary>A copy of the status record, with AgeMs computed now.</summary>
/// <returns>The snapshot; Seq = 0 when nothing was reported yet.</returns>
/// <remarks>
/// Thread-safe; one critical section.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.TStageHeartbeat.CheckStall (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.TStageHeartbeat.ProgressSuffix (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRunMark.Count (DRagLint.CLI.IndexRunMark.pas), DRagLint.CLI.IndexRunMark.ExpectIndexRunFolder (DRagLint.CLI.IndexRunMark.pas), DRagLint.Core.ControlChannel.TControlListener.Serve (DRagLint.Core.ControlChannel.pas)</para>
/// <para>Calls: GetTickCount64, Int64</para>
/// <para>Returns: GBeat</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BeatSnapshot: TEngineBeat;

/// <summary>TEST SEAM: holds the caller for DRAGLINT_TEST_RESOLVE_DELAY_MS, as a stalled stage would.</summary>
/// <remarks>
/// Unset / 0 = returns at once. With DRAGLINT_TEST_BEAT_MOVES set the hold reports progress as it
/// waits, which is a genuinely slow stage with a moving counter. Lives here, not in the resolve pass, so the
/// guards that use it can change without touching resolver surface.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.BeatProgress, GetTickCount64, System.SysUtils.GetEnvironmentVariable, System.SysUtils.Sleep, System.SysUtils.StrToIntDef, UInt64</para>
/// <seealso cref="DRagLint.Core.ControlChannel.BeatProgress"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <seealso cref="System.SysUtils.Sleep"/>
/// <seealso cref="System.SysUtils.StrToIntDef"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure BeatTestHold;

/// <summary>TEST SEAM: a named rendezvous a guard can use to change the world at one exact point of a run.</summary>
/// <param name="AName">The gate's name; the guard sets DRAGLINT_TEST_GATE_&lt;AName&gt; to a folder.</param>
/// <remarks>
/// Unset = returns at once. Set: writes &lt;folder&gt;\&lt;AName&gt;.reached, then waits until the guard writes
/// &lt;folder&gt;\&lt;AName&gt;.go (polled every 20 ms, at most 60 s, so a guard that died cannot wedge the run).
/// v163 HOTFIX-RANGE: run_argwrite_source_drift_guard edits a source file at gate 'argwrites' -- after the
/// binding streams, before PersistGlobalArgWrites re-reads the sources from disk. Not thread-safe across
/// two gates of one name; the index runs one resolve pass at a time.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.ResolveCallsClearingFirst (DRagLint.CLI.IndexRun.pas), DRagLint.Storage.SQLite.PersistGlobalArgWrites (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: GetTickCount64, System.SysUtils.FileExists, System.SysUtils.GetEnvironmentVariable, System.SysUtils.Sleep</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.SysUtils.FileExists"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <seealso cref="System.SysUtils.Sleep"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure TestGate(const AName: string);

/// <summary>One-line human text for a snapshot, e.g. <c>index: resolve 120/400</c>.</summary>
/// <param name="ABeat">The snapshot.</param>
/// <returns>The text; 'idle' for an empty action.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Shutdown.DoShutdown (DRagLint.CLI.Shutdown.pas), [dclDragLintWizard]DragLint.Plugin.LspClient.TDragLintLspClient.SampleEngineBeat (DragLint.Plugin.LspClient.pas), [dclDragLintWizard]DragLint.Plugin.ProcRun.RunCore.CheckBeat (DragLint.Plugin.ProcRun.pas), [drag-lint]DRagLint.Storage.FileMembership.BeatAwareBusy (DRagLint.Storage.FileMembership.pas)</para>
/// <para>Calls: System.SysUtils.IntToStr/1</para>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BeatDisplayText(const ABeat: TEngineBeat): string;

/// <summary>Asks the engine with process id APid for its heartbeat.</summary>
/// <param name="APid">Engine process id.</param>
/// <param name="AConnectTimeoutMs">How long to wait for a free pipe instance.</param>
/// <param name="ABeat">The snapshot on success.</param>
/// <returns>True when the engine answered with a beat field. False = no heartbeat (no pipe -- an older engine,
/// a wrapper process, a verb that does not report -- or no answer).</returns>
/// <remarks>
/// Blocks at most about AConnectTimeoutMs plus the listener's reply (immediate: a status-only
/// listener does no work). Any thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Shutdown.DoShutdown (DRagLint.CLI.Shutdown.pas), [dclDragLintWizard]DragLint.Plugin.LspClient.TDragLintLspClient.SampleEngineBeat (DragLint.Plugin.LspClient.pas), [dclDragLintWizard]DragLint.Plugin.ProcRun.RunCore.CheckBeat (DragLint.Plugin.ProcRun.pas)</para>
/// <para>Calls: Default, DRagLint.Core.ControlChannel.BeatPipeNameFor, DRagLint.Core.ControlChannel.ControlRequest, DRagLint.Core.ControlChannel.ParseBeatReply</para>
/// <para>Returns: ControlRequest(BeatPipeNameFor(APid), CONTROL_MSG_STATUS + #9 + CONTROL_STATUS_ARG_BEAT, AConnectTimeoutMs, Reply, Err)</para>
/// <para>Mutates: ABeat (out)</para>
/// <seealso cref="DRagLint.Core.ControlChannel.BeatPipeNameFor"/>
/// <seealso cref="DRagLint.Core.ControlChannel.ControlRequest"/>
/// <seealso cref="DRagLint.Core.ControlChannel.ParseBeatReply"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RequestEngineBeat(APid: Cardinal; AConnectTimeoutMs: Integer; out ABeat: TEngineBeat): Boolean;

/// <summary>Opens the process-wide heartbeat pipe for verb ACommand and starts the status record's action as
/// ACommand -- for lsp, index, lint-all, lint, context and 'cycles --fix' (the CLI's name for `cycles` run
/// with --fix), the verbs the IDE plugin waits on.</summary>
/// <param name="ACommand">The CLI verb.</param>
/// <param name="AVersion">DRAGLINT_VERSION.</param>
/// <param name="AExtractor">DRAGLINT_EXTRACTOR_VERSION.</param>
/// <returns>True when listening. False when the verb does not report, a beat pipe is already open, or the pipe
/// could not be created (the run proceeds without one; nothing is printed -- the heartbeat is advisory).</returns>
/// <exception cref="EInvalidOperation"><!-- drag-lint:auto exc -->via DRagLint.Core.ControlChannel.TControlChannel.Create: TControlChannel must be created on the main thread -- the one the listener has to wake</exception>
/// <remarks>
/// Main thread only. The pipe closes at unit finalization. Its name: <c>\\.\pipe\drag-lint-beat-&lt;sid&gt;-s&lt;session&gt;-p&lt;pid&gt;</c>.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.BeatBegin, DRagLint.Core.ControlChannel.BeatChannelEnabledFor, DRagLint.Core.ControlChannel.TControlChannel.Create, DRagLint.Core.ControlChannel.TControlChannel.Start, System.SysUtils.FreeAndNil</para>
/// <para>Returns: False</para>
/// <seealso cref="DRagLint.Core.ControlChannel.BeatBegin"/>
/// <seealso cref="DRagLint.Core.ControlChannel.BeatChannelEnabledFor"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Start"/>
/// <seealso cref="System.SysUtils.FreeAndNil"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BeatChannelOpen(const ACommand, AVersion, AExtractor: string): Boolean;

{ ---- WRITER PUBLICATION (1.41 SQLITE-BUSY-BEAT, owner ruling 2026-11-01) ----
  A second writer that meets SQLITE_BUSY waits as long as the HOLDER's beat seq
  advances. To find the holder it asks every other engine's heartbeat pipe
  `status<TAB>beat<TAB>writing`; an engine answers `writing=<db>|<db>...` with
  the databases it has a writer store open on. Asked only with `writing`, so
  every older parser keeps its reply shape. Spec:
  docs\superpowers\specs\2026-11-03-store-busybeat-halfread-design.md. ------ }

const
  /// <summary>Argument of a <c>status</c> request that asks for the writer field.</summary>
  CONTROL_STATUS_ARG_WRITING = 'writing';
  /// <summary>Prefix of the writer field of a status reply; the paths follow, separated by '|'.</summary>
  CONTROL_WRITING_FIELD_PREFIX = 'writing=';

type
  /// <summary>One other engine that has a writer store open on a database, and its heartbeat.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.ControlChannel.pas) ?, [drag-lint]declaration (DRagLint.Storage.FileMembership.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.SnapshotWritingBeats (DRagLint.Core.ControlChannel.pas), [drag-lint]DRagLint.Storage.FileMembership.BeatAwareBusy (DRagLint.Storage.FileMembership.pas), [drag-lint]DRagLint.Storage.FileMembership.SeenSeq (DRagLint.Storage.FileMembership.pas) ?</para>
  /// <para>Used in units: DRagLint.Core.ControlChannel, DRagLint.Storage.FileMembership</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWritingBeat = record
    /// <summary>The engine's process id.</summary>
    Pid : Cardinal   ;
    /// <summary>Its heartbeat at snapshot time; Beat.Seq is the progress test.</summary>
    Beat: TEngineBeat;
  end;

/// <summary>Records that this process opened a writer store on ADbPath (refcounted).</summary>
/// <param name="ADbPath">The database path; compared as a lower-cased full path.</param>
/// <remarks>
/// Thread-safe. Pair every call with BeatWriterClosed.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.FileMembership.ArmBeatAwareWait (DRagLint.Storage.FileMembership.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.WriterKey, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue</para>
/// <seealso cref="DRagLint.Core.ControlChannel.WriterKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure BeatWriterOpened(const ADbPath: string);

/// <summary>Undoes one BeatWriterOpened for ADbPath; the path leaves the writer field at refcount 0.</summary>
/// <param name="ADbPath">The database path given to BeatWriterOpened.</param>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.SetItem</exception>
/// <remarks>
/// Thread-safe; a path that was never opened is ignored.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.FileMembership.DisarmBeatAwareWait (DRagLint.Storage.FileMembership.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.WriterKey, System.Generics.Collections.TDictionary.Remove, System.Generics.Collections.TDictionary.SetItem, System.Generics.Collections.TDictionary.TryGetValue</para>
/// <seealso cref="DRagLint.Core.ControlChannel.WriterKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Remove"/>
/// <seealso cref="System.Generics.Collections.TDictionary.SetItem"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure BeatWriterClosed(const ADbPath: string);

/// <summary>Asks every OTHER engine of this user and session, on its heartbeat pipe, which databases it
/// writes, and returns those that write ADbPath with their heartbeat.</summary>
/// <param name="ADbPath">The database a writer waits on.</param>
/// <param name="AConnectTimeoutMs">Per-pipe wait for a free instance.</param>
/// <returns>One entry per engine whose writer field names ADbPath; empty when none answers so -- an engine
/// older than 1.41, a verb without a heartbeat pipe, or a writer that is not drag-lint.</returns>
/// <remarks>
/// Any thread. Blocks at most about AConnectTimeoutMs per listed pipe. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.FileMembership.BeatAwareBusy (DRagLint.Storage.FileMembership.pas)</para>
/// <para>Calls: Default, DRagLint.Core.ControlChannel.ControlRequest, DRagLint.Core.ControlChannel.CurrentSessionId, DRagLint.Core.ControlChannel.CurrentUserSidString, DRagLint.Core.ControlChannel.ParseBeatReply, DRagLint.Core.ControlChannel.ReplyWrites, DRagLint.Core.ControlChannel.WriterKey, FindFirstFileW, FindNextFileW, GetCurrentProcessId (+6 more)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.Core.ControlChannel.ControlRequest"/>
/// <seealso cref="DRagLint.Core.ControlChannel.CurrentSessionId"/>
/// <seealso cref="DRagLint.Core.ControlChannel.CurrentUserSidString"/>
/// <seealso cref="DRagLint.Core.ControlChannel.ParseBeatReply"/>
/// <seealso cref="DRagLint.Core.ControlChannel.ReplyWrites"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SnapshotWritingBeats(const ADbPath: string; AConnectTimeoutMs: Integer): TArray<TWritingBeat>;

type
  /// <summary>The engine side of the channel: one listener thread on the
  /// per-user pipe, and the hooks the host loop uses to cooperate.</summary>
  /// <remarks>
  /// <para>Create and Start on the MAIN thread (the one that blocks in the
  /// stdin read) -- Start duplicates the calling thread's handle so the
  /// listener can cancel that read. Create raises otherwise.</para>
  /// <para>Host contract: bracket the blocking read with EnterRead/LeaveRead,
  /// bracket each request with BeginWork/EndWork, test StandDownRequested at
  /// the top of the loop, and call StandDownComplete AFTER every store is
  /// closed -- the `exiting` reply is withheld until then. Then Free.</para>
  /// <para>Thread-safety: the host hooks are interlocked; the listener owns
  /// the pipe handles exclusively.</para>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.ControlChannel.pas) ?, [drag-lint]declaration (DRagLint.LSP.Proxy.pas) ?, [drag-lint]declaration (DRagLint.LSP.Server.pas) ?, [drag-lint]declaration (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]DRagLint.CLI.CycleFix.StartStandDownChannel (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas), [drag-lint]DRagLint.Core.ControlChannel.BatchChannel (DRagLint.Core.ControlChannel.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BatchChannelOpen (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BeatChannelOpen (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.TControlListener.Create (DRagLint.Core.ControlChannel.pas) ?,
  /// [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.TControlListener.ServeStandDown (DRagLint.Core.ControlChannel.pas), [drag-lint]DRagLint.LSP.Proxy.StartStandDownWatcher (DRagLint.LSP.Proxy.pas) ?, [drag-lint]DRagLint.Refactor.CompileGate.OpenGateStandDown (DRagLint.Refactor.CompileGate.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.CLI.CycleFix, [drag-lint]DRagLint.CLI.OtherVerbs, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel, [drag-lint]DRagLint.LSP.Proxy, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.Refactor.CompileGate</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TControlChannel = class
    private
      const
        ST_IDLE      = 0;
        ST_REQUESTED = 1;
        ST_TAKEN     = 2;
      var
        FDbs        : TArray<string>;
        FVersion    : string        ;
        FExtractor  : string        ;
        FRole       : string        ; { the verb hosting the channel: lsp, index, lint-all, cycles, warm-rule-cache }
        FPipeName   : string        ;
        FOwnerSid   : string        ;
        FSD         : Pointer       ; { self-relative SECURITY_DESCRIPTOR from SDDL; LocalFree'd }
        FSA         : TSecurityAttributes;
        FMainThread : THandle       ;
        FListener   : TThread       ;
        FFirstPipe  : THandle       ;
        FState      : Integer       ; { ST_* -- one interlocked word }
        FInRead     : Integer       ; { 1 while the host is inside its stdin read }
        FWorkLock   : TCriticalSection;
        FWork       : string        ;
        FDone       : TEvent        ; { StandDownComplete }
        FReplied    : TEvent        ; { the listener wrote its final reply }
        FRequested  : TEvent        ; { set while a stand-down request is pending or taken }
        FListenerLeft: Boolean      ; { the listener did not end in time: nothing it uses is freed }
        FStatusOnly : Boolean       ; { 1.40 heartbeat pipe: answers status only; shutdown is `unknown` }
      /// <param name="AFirst">True for the instance Start makes (FILE_FLAG_FIRST_PIPE_INSTANCE: refuses a squatter).</param>
      /// <param name="AError"><!-- drag-lint:auto type -->out string</param>
      /// <returns><!-- drag-lint:auto type -->THandle</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.ControlChannel.TControlChannel.Start (DRagLint.Core.ControlChannel.pas), DRagLint.Core.ControlChannel.TControlListener.AcceptAndServe (DRagLint.Core.ControlChannel.pas), DRagLint.Core.ControlChannel.TControlListener.Execute (DRagLint.Core.ControlChannel.pas)</para>
      /// <para>Calls: CreateNamedPipeW, GetLastError, PChar, System.SysUtils.SysErrorMessage</para>
      /// <para>Mutates: AError (out)</para>
      /// <seealso cref="System.SysUtils.SysErrorMessage"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CurrentWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function CreatePipeInstance(AFirst: Boolean; out AError: string): THandle;
      /// <returns><!-- drag-lint:auto -->string -- Observed: FWork.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.ControlChannel.TControlListener.ServeStandDown (DRagLint.Core.ControlChannel.pas)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Destroy"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.EndWork"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function CurrentWork: string;
    public
      /// <summary>Prepares a channel describing the stores <paramref name="ADbs"/>.
      /// Nothing listens until Start.</summary>
      /// <param name="ADbs">Databases the engine holds -- what `status` reports.</param>
      /// <param name="AVersion">DRAGLINT_VERSION.</param>
      /// <param name="AExtractor">DRAGLINT_EXTRACTOR_VERSION.</param>
      /// <param name="ARole">The verb hosting the channel (lsp, index, lint-all, cycles,
      /// warm-rule-cache); a `status role` request reports it. '' = not reported (the
      /// reply keeps its pre-1.39.1 shape).</param>
      /// <param name="AStatusOnly">1.40: True = the HEARTBEAT pipe (BeatPipeNameFor, not ControlPipeNameFor):
      /// it answers `status` (with the beat field when asked) and nothing else -- a `stop-now` gets `unknown`
      /// and changes nothing.</param>
      /// <exception cref="EInvalidOperation">Not called on the main thread.</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.CLI.CycleFix.StartStandDownChannel (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BatchChannelOpen (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BeatChannelOpen (DRagLint.Core.ControlChannel.pas), [drag-lint]DRagLint.Refactor.CompileGate.OpenGateStandDown (DRagLint.Refactor.CompileGate.pas)</para>
      /// <para>Calls: Copy, DRagLint.Core.ControlChannel.BeatPipeNameFor, DRagLint.Core.ControlChannel.ControlPipeNameFor, DRagLint.Core.ControlChannel.CurrentUserSidString, GetCurrentProcessId, GetCurrentThreadId, System.SysUtils.Exception.Create/1</para>
      /// <para>Pure</para>
      /// <para>constructor</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.BeatPipeNameFor"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.ControlPipeNameFor"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.CurrentUserSidString"/>
      /// <seealso cref="System.SysUtils.Exception.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const ADbs: TArray<string>; const AVersion, AExtractor: string; const ARole: string = '';
        AStatusOnly: Boolean = False);
      /// <summary>Stops the listener (bounded wait) and releases the pipe.</summary>
      /// <exception cref="EThread"><!-- drag-lint:auto exc -->via System.Classes.TThread.Terminate</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: CloseHandle, CreateFileW, HLOCAL, InterlockedCompareExchange, LocalFree, PChar, System.Classes.TThread.SetFreeOnTerminate, System.Classes.TThread.Terminate, System.SysUtils.FreeAndNil, WaitForSingleObject, WaitNamedPipeW</para>
      /// <para>Complexity: 13 (cyclomatic, outer body), 42 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <para>Directives: override</para>
      /// <seealso cref="System.Classes.TThread.SetFreeOnTerminate"/>
      /// <seealso cref="System.Classes.TThread.Terminate"/>
      /// <seealso cref="System.SysUtils.FreeAndNil"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <summary>Keeps the memory of a channel whose listener did not end in time: the listener still reads it.</summary>
      procedure FreeInstance; override;
      /// <summary>Builds the DACL, creates the first pipe instance and starts
      /// the listener. Synchronous, so the pipe exists before this returns.</summary>
      /// <param name="AError">Why it could not listen; '' on success.</param>
      /// <returns>True when listening.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.CLI.CycleFix.StartStandDownChannel (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BatchChannelOpen (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BeatChannelOpen (DRagLint.Core.ControlChannel.pas), [dclDragLintWizard]DragLint.Plugin.About.StartBackgroundSelfInfoFetch (DragLint.Plugin.About.pas) ?, [dclDragLintWizard]DragLint.Plugin.Editor.InvokeReverseCallTreeMessages (DragLint.Plugin.Editor.pas) ?, [dclDragLintWizard]DragLint.Plugin.Editor.RunCompileDiagnoseAsync (DragLint.Plugin.Editor.pas) ?, [dclDragLintWizard]DragLint.Plugin.Editor.RunFullCompileSweepAsync (DragLint.Plugin.Editor.pas) ?, [dclDragLintWizard]DragLint.Plugin.Editor.RunGhostCheckAsync (DragLint.Plugin.Editor.pas) ?,
      /// [dclDragLintWizard]DragLint.Plugin.Editor.RunGhostRecoverFor (DragLint.Plugin.Editor.pas) ?, [dclDragLintWizard]DragLint.Plugin.LiveDiagnostics.TLiveRunner.OnTick (DragLint.Plugin.LiveDiagnostics.pas) ?, [drag-lint]DRagLint.Refactor.CompileGate.OpenGateStandDown (DRagLint.Refactor.CompileGate.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.CollectPartB (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Site.Model.TSiteLoader.ReadCallers (DRagLint.Site.Model.pas) ?</para>
      /// <para>Calls: DRagLint.Core.ControlChannel.ConvertStringSecurityDescriptorToSecurityDescriptorW, DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance, DRagLint.Core.ControlChannel.TControlListener.Create, DuplicateHandle, GetCurrentProcess, GetCurrentThread, GetLastError, PChar, System.SysUtils.SysErrorMessage</para>
      /// <para>Returns: False; True</para>
      /// <para>Mutates: AError (out)</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.ConvertStringSecurityDescriptorToSecurityDescriptorW"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlListener.Create"/>
      /// <seealso cref="System.SysUtils.SysErrorMessage"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Start(out AError: string): Boolean;
      /// <summary>Full name of the pipe this engine listens on.</summary>
      property PipeName: string read FPipeName;
      /// <summary>SID string the DACL grants -- the only trustee.</summary>
      property OwnerSid: string read FOwnerSid;
      /// <summary>A manual-reset event, signalled the instant a stand-down
      /// request arrives and reset if the listener withdraws it.</summary>
      /// <returns>The event's handle; owned by the channel, valid until Free.</returns>
      /// <remarks>
      /// For a host that blocks in something other than the stdin read
      /// (`cycles --fix` waiting on a build): it waits on this beside its child,
      /// then takes the request with StandDownRequested. Taking it commits the
      /// host to exiting; the event stays set from then on.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Proxy.StartStandDownWatcher (DRagLint.LSP.Proxy.pas), DRagLint.Refactor.CompileGate.RunBounded (DRagLint.Refactor.CompileGate.pas)</para>
      /// <para>Returns: FRequested.Handle</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CurrentWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function RequestEvent: THandle;
      /// <summary>Host hook: True exactly once, when a stand-down request is
      /// pending; taking it commits the host to exiting.</summary>
      /// <returns>True when the host must leave its loop.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas), DRagLint.Core.ControlChannel.BatchStandDownTaken (DRagLint.Core.ControlChannel.pas), DRagLint.LSP.Proxy.StartStandDownWatcher (DRagLint.LSP.Proxy.pas), DRagLint.LSP.Server.TLSPServer.StandDownTaken (DRagLint.LSP.Server.pas), DRagLint.Refactor.CompileGate.TakeStandDown (DRagLint.Refactor.CompileGate.pas)</para>
      /// <para>Calls: InterlockedCompareExchange</para>
      /// <para>Returns: InterlockedCompareExchange(FState, ST_TAKEN, ST_REQUESTED) = ST_REQUESTED</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CurrentWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StandDownRequested: Boolean;
      /// <summary>Whether the request was taken, by whoever asked StandDownRequested; changes nothing.</summary>
      /// <returns>True once the host is committed to exiting.</returns>
      function WasTaken: Boolean;
      /// <summary>Host hook: the host is about to block in its stdin read.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ReadMessageGuarded (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: InterlockedExchange</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CurrentWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure EnterRead;
      /// <summary>Host hook: the stdin read returned.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.ReadMessageGuarded (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: InterlockedExchange</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CurrentWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure LeaveRead;
      /// <summary>Host hook: a request is being handled (named in a `busy` reply).</summary>
      /// <param name="AWhat">The method name.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.ControlChannel.TControlChannel.EndWork (DRagLint.Core.ControlChannel.pas), DRagLint.LSP.Server.TLSPServer.Run (DRagLint.LSP.Server.pas)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CurrentWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Destroy"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.EndWork"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure BeginWork(const AWhat: string);
      /// <summary>Host hook: the request is done.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.Run (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.ControlChannel.TControlChannel.BeginWork</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CurrentWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure EndWork;
      /// <summary>Host hook: every store is closed; the `exiting` reply may go.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.CLI.CycleFix.RunCycleFix (DRagLint.CLI.CycleFix.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.ControlChannel.BatchChannelClose (DRagLint.Core.ControlChannel.pas), [drag-lint]DRagLint.LSP.Proxy.StartStandDownWatcher (DRagLint.LSP.Proxy.pas), [drag-lint]DRagLint.Refactor.CompileGate.CloseGateStandDown (DRagLint.Refactor.CompileGate.pas)</para>
      /// <para>Calls: DRagLint.Core.ControlChannel.HangStoreCloseForTests, InterlockedCompareExchange</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.ControlChannel.HangStoreCloseForTests"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.BeginWork"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CreatePipeInstance"/>
      /// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.CurrentWork"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure StandDownComplete;
  end;


const
  /// <summary>Exit code of a batch verb (index, lint-all) that stopped on a maintenance stand-down: it did NOT finish, it left no half-written state, and re-running the same command resumes.</summary>
  CONTROL_EXIT_STOOD_DOWN = 4;

/// <summary>Opens the process-wide control channel of a long one-shot verb, when ControlChannelEnabledFor(ACommand).</summary>
/// <param name="ACommand">The CLI verb.</param>
/// <param name="ADbs">Databases the run writes or reads -- what status reports.</param>
/// <param name="AVersion">DRAGLINT_VERSION.</param>
/// <param name="AExtractor">DRAGLINT_EXTRACTOR_VERSION.</param>
/// <param name="ASilent">True under a machine-readable output format: the 'listening' line is not written (stderr stays empty on the success path); the channel still opens. A failure to open is still said.</param>
/// <returns>True when listening. False when the verb does not listen, a channel is already open, or the pipe could not be created (said on stderr; the run proceeds without it).</returns>
/// <exception cref="EInvalidOperation"><!-- drag-lint:auto exc -->via DRagLint.Core.ControlChannel.TControlChannel.Create: TControlChannel must be created on the main thread -- the one the listener has to wake</exception>
/// <remarks>
/// Main thread only. Pair with BatchChannelClose in a finally.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Data.RunJob (DRagLint.CLI.Data.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LibraryFresh.RunLibraryFresh (DRagLint.CLI.LibraryFresh.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.ControlChannelEnabledFor, DRagLint.Core.ControlChannel.TControlChannel.Create, DRagLint.Core.ControlChannel.TControlChannel.Start, System.SysUtils.FreeAndNil, Writeln</para>
/// <para>Returns: False; True</para>
/// <seealso cref="DRagLint.Core.ControlChannel.ControlChannelEnabledFor"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Start"/>
/// <seealso cref="System.SysUtils.FreeAndNil"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BatchChannelOpen(const ACommand: string; const ADbs: TArray<string>; const AVersion, AExtractor: string; ASilent: Boolean = False): Boolean;

/// <summary>The channel BatchChannelOpen opened, for a step of the run that waits on it by itself (a gated build).</summary>
/// <returns>nil when none is open. The batch run owns it: do not free it.</returns>
function BatchChannel: TControlChannel;

/// <summary>True once a maintenance stand-down request has been taken by this batch run.</summary>
/// <returns>True when the run must stop at its next safe point; sticky once true.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Data.RunJob (DRagLint.CLI.Data.pas), DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.InstallIndexStandDownGate (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.WatchIdle (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LibraryFresh.RunChildren (DRagLint.CLI.LibraryFresh.pas) (+4 more)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.TControlChannel.StandDownRequested, DRagLint.Core.ControlChannel.TControlChannel.WasTaken</para>
/// <para>Returns: GBatchTaken</para>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.StandDownRequested"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.WasTaken"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BatchStandDownTaken: Boolean;

type
  /// <summary>1.69 L-CTRLPIPE: carries a TAKEN batch stand-down out of deep work (inside one file's
  /// analysis, inside the calls stage) to the handler that rolls that work's transaction back.</summary>
  /// <remarks>
  /// Raised only by RaiseIfBatchStandDownTaken. A handler that sees it must roll back what it
  /// wrote and re-raise (or end the run through BatchStandDownExit) -- never count it as a failure.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.IndexRun.ResolveCallsClearingFirst (DRagLint.CLI.IndexRun.pas) ?, DRagLint.Core.ControlChannel.RaiseIfBatchStandDownTaken (DRagLint.Core.ControlChannel.pas), DRagLint.Core.Indexer.TIndexer.ExtractFile (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.TIndexer.StoreHead (DRagLint.Core.Indexer.pas) ? (+4 more)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.Core.ControlChannel, DRagLint.Core.Indexer, DRagLint.Index.DataFlowFacts, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EStandDownTaken = class(Exception);

  /// <summary>The host's close-and-exit for a taken stand-down; AStore is the writer store.</summary>
  TBatchStandDownExit = reference to procedure(AStore: TObject);

var
  /// <summary>1.69 L-CTRLPIPE: the batch host's "close this store and end the run" -- the store has no
  /// transaction open when it is called. Installed by the CLI's index stand-down gate; nil elsewhere.</summary>
  GBatchStandDownExit: TBatchStandDownExit;  // dl:ok mutable-global-variable@fdca, read-never-assigned@fdca -- REVIEWED 2026-12-13 CLI168-A: host hook like Storage.GFileTxGate -- set once on the main thread by InstallIndexStandDownGate, reset in RunCommand's finally; only the index run of drag-lint installs it; every other program that holds this unit leaves it nil on purpose, and it is read through Assigned

/// <summary>A safe point INSIDE a transaction: raises EStandDownTaken when this run's batch channel has a
/// stand-down request (taking it).</summary>
/// <exception cref="EStandDownTaken">A stand-down was taken; the caller's handler rolls back.</exception>
/// <remarks>
/// Raises only on the main thread of a host that installed GBatchStandDownExit (index) with a batch
/// channel open; everywhere else (LSP, lint-all, data, reconcile heal, a worker thread) it never raises, so a
/// poll site costs two checks. 1.69 L-CTRLPIPE: an indexing engine takes `stop-now` within a poll
/// interval instead of answering `busy` until the next file.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.TIndexer.ExtractFacts (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractRoutine (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.RunRoutineFactsHooks (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreFile.StoreRoutine (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreHead (DRagLint.Core.Indexer.pas) (+12 more)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.BatchStandDownTaken, GetCurrentThreadId, System.SysUtils.Exception.Create/1</para>
/// <seealso cref="DRagLint.Core.ControlChannel.BatchStandDownTaken"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RaiseIfBatchStandDownTaken;

/// <summary>Ends the run on a taken stand-down after the caller rolled its transaction back.</summary>
/// <param name="AStore">The writer store (TSQLiteSymbolStore); no transaction open on it.</param>
/// <remarks>
/// Calls GBatchStandDownExit, which does not return (Halt(CONTROL_EXIT_STOOD_DOWN)). Returns only
/// when no exit is installed -- the caller then re-raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.ResolveCallsClearingFirst (DRagLint.CLI.IndexRun.pas), DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.IndexFileQueued (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreHead (DRagLint.Core.Indexer.pas)</para>
/// <para>Calls: GBatchStandDownExit</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure BatchStandDownExit(AStore: TObject);

/// <summary>Releases the batch channel; when a request was taken, answers `exiting` first.</summary>
/// <remarks>
/// Call AFTER every store is closed. Safe when no channel is open.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Data.RunJob (DRagLint.CLI.Data.pas), DRagLint.CLI.IndexRun.StandDownIndexStore (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LibraryFresh.RunLibraryFresh (DRagLint.CLI.LibraryFresh.pas), DRagLint.CLI.OtherVerbs.RunLintAllOnce (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.TControlChannel.StandDownComplete, DRagLint.Core.ControlChannel.TControlChannel.WasTaken, System.SysUtils.FreeAndNil</para>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.StandDownComplete"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.WasTaken"/>
/// <seealso cref="System.SysUtils.FreeAndNil"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure BatchChannelClose;

implementation

uses
  DRagLint.Core.DirWalk,
  System.IOUtils
  , System.StrUtils { MatchText: BeatChannelEnabledFor }
  , System.Generics.Collections { TDictionary: GWriterDbs }
  , DRagLint.Core.ThreadEnd { a listener that does not end in time }
  , DRagLint.Core.OutputEncoding { EncodeForOutput: these lines bypass ErrOutput }
  ;

type
  TControlListener = class(TThread)
    private
      FOwner: TControlChannel;
      /// <summary>Waits for a client on APipe, creates the next instance, serves APipe and closes it.</summary>
      /// <returns>The next instance (INVALID_HANDLE_VALUE when it could not be created or the listener stops).</returns>
      function AcceptAndServe(APipe: THandle): THandle;
      procedure Serve(APipe: THandle);
      procedure ServeStandDown(APipe: THandle; AWaitMs: Integer);
      procedure Reply(APipe: THandle; const ALine: string);
      function RequesterText(APipe: THandle): string;
    protected
      procedure Execute; override;
    public
      constructor Create(AOwner: TControlChannel);
  end;

const
  MAX_MSG                          = 4096;
  CC_IO_BUF_BYTES                  = 512;   { one ReadFile chunk; a message is a few hundred bytes }
  CC_POLL_MS                       = 25;    { listener's wait slice between cancel attempts }
  CC_STORE_CLOSE_GRACE_MS          = 60000; { after the read is cancelled, how long the host may take to close stores }
  CC_RETRY_MS                      = 200;   { back-off when CreateNamedPipe transiently fails }
  CC_MAX_INSTANCES                 = 4;     { 1.69: the instance being served + the next one, with headroom }
  CC_WAKE_PIPE_MS                  = 100;   { teardown: WaitNamedPipe for the throwaway wake-up client }
  CC_WAKE_POLL_MS                  = 150;   { teardown: per-attempt wait for the listener to notice Terminated }
  CC_REPLY_JOIN_MS                 = 5000;  { teardown while a reply is being written: let it finish }
  CC_LISTENER_JOIN_MS              = 3000;  { teardown: bounded final join, then detach (never freeze exit) }
  CC_WAKE_ATTEMPTS                 = 10;
  CC_LF                            = 10;    { the one-line wire terminator }
  CC_NO_WAIT_MS                    = 0;     { TEvent.WaitFor poll: is it signalled right now }
  PIPE_PREFIX_FULL                 = '\\.\pipe\';
  CC_FILE_FLAG_FIRST_PIPE_INSTANCE = $00080000;
  CC_PIPE_REJECT_REMOTE_CLIENTS    = $00000008;
  CC_SDDL_REVISION_1               = 1;
  CC_THREAD_TERMINATE              = $0001; { the access CancelSynchronousIo needs on the thread handle }
  AUDIT_DIR_NAME                   = 'drag-lint';
  AUDIT_FILE_NAME                  = 'control-channel-audit.log';
  TEST_HANG_STORE_CLOSE_VAR        = 'DRAGLINT_TEST_HANG_STORE_CLOSE_MS';
  TEST_STORE_CLOSE_GRACE_VAR       = 'DRAGLINT_TEST_STORE_CLOSE_GRACE_MS';

{ TEST SEAM, inert unless the environment variable names a positive number of
  milliseconds: DRAGLINT_TEST_STORE_CLOSE_GRACE_MS replaces CC_STORE_CLOSE_GRACE_MS so
  DLTester DLT.T4fs6.ControlChannelGuard (section H) can reach the 'stand-down started but
  not finished' reply in seconds instead of a minute. }
function StoreCloseGraceMs: Cardinal;
var
  V: Integer;
begin
  V:= StrToIntDef(GetEnvironmentVariable(TEST_STORE_CLOSE_GRACE_VAR), 0);
  Result:= if V > 0 then Cardinal(V) else CC_STORE_CLOSE_GRACE_MS;
end;

{ TEST SEAM, inert unless set: DRAGLINT_TEST_HANG_STORE_CLOSE_MS=N makes
  StandDownComplete sleep N ms before signalling FDone -- a host whose store
  close hangs (DLTester DLT.T4fs6.ControlChannelGuard section H). }
procedure HangStoreCloseForTests;
var
  V: Integer;
begin
  V:= StrToIntDef(GetEnvironmentVariable(TEST_HANG_STORE_CLOSE_VAR), 0);
  if V > 0 then Sleep(V);
end;

{ Not in Winapi.Windows (checked against the RTL source, not assumed). }
function ConvertStringSecurityDescriptorToSecurityDescriptorW(StringSecurityDescriptor: LPCWSTR; StringSDRevision: DWORD;
  var SecurityDescriptor: Pointer; SecurityDescriptorSize: PULONG): BOOL; stdcall; external advapi32;
function QueryFullProcessImageNameW(hProcess: THandle; dwFlags: DWORD; lpExeName: LPWSTR; var lpdwSize: DWORD): BOOL; stdcall; external kernel32;

{ ---- gate ---------------------------------------------------------------- }

var
  GInProcessHost: Boolean; { SetInProcessHost: no channel in a host that runs the CLI in-process }

procedure SetInProcessHost;
begin
  GInProcessHost:= True;
end;

function ControlChannelEnabledFor(const ACommand: string): Boolean;
begin
  { PROVISIONAL -- see the interface remarks. `lsp`, `cycles` (its --fix run), and (DEC-13, 2026-10-28)
    the long one-shot runs `index` and `lint-all`. }
  if GInProcessHost then Exit(False); { 1.66 TAILS166-D: a stand-down Halt would end the host }
  Result:= MatchText(ACommand, ['lsp', 'cycles', 'index', 'lint-all', 'warm-rule-cache',
    'narrow-param', 'redundant-cast', 'create-enum-helper', 'extract-interface', 'extract-superclass', 'lazy-init', 'create-overload', 'repo gen-param-array',
    'extract-method',  { 1.52 BK-GATE B21 }
    'change-signature',  { 2.1 R05: the gated --apply write }
    'unwith', 'find-unit', 'safe-delete',  { 1.62 OWED-FIX: their gated --apply writes }
    'move-member',     { 2.1 F21: the gated --apply write }
    'lint --fix',      { 1.61 GATE: the gated lint --fix --apply write }
    'data']);          { 1.67 TAILS167B B5: data export / resume (the job's output folder is its "database") }
end;

{ ---- batch channel (DEC-13) ---------------------------------------------- }

var
  GBatchChannel: TControlChannel;
  GBatchTaken  : Boolean;

function BatchChannelOpen(const ACommand: string; const ADbs: TArray<string>; const AVersion, AExtractor: string; ASilent: Boolean): Boolean;
var
  Err: string;
begin
  Result:= False;
  if (GBatchChannel <> nil) or not ControlChannelEnabledFor(ACommand) then Exit;
  GBatchTaken:= False;
  GBatchChannel:= TControlChannel.Create(ADbs, AVersion, AExtractor, ACommand);
  if GBatchChannel.Start(Err) then
  begin
    if not ASilent then
      Writeln(ErrOutput, 'drag-lint ', ACommand, ': control channel listening on ', GBatchChannel.PipeName, ' (accepts status and shutdown)');
    Exit(True);
  end;
  Writeln(ErrOutput, 'drag-lint ', ACommand, ': control channel NOT started: ', Err);
  FreeAndNil(GBatchChannel);
end;

function BatchChannel: TControlChannel;
begin
  Result:= GBatchChannel;
end;

function BatchStandDownTaken: Boolean;
begin
  if GBatchChannel = nil then Exit(False);
  if not GBatchTaken then GBatchTaken:= GBatchChannel.StandDownRequested or GBatchChannel.WasTaken;
  Result:= GBatchTaken;
end;

procedure RaiseIfBatchStandDownTaken;
begin
  { Opt-in: only a host that installed GBatchStandDownExit (index) can roll back and end the run; lint-all and
    data keep their own safe points. Main thread only: a worker never owns the writer's transaction. }
  if not Assigned(GBatchStandDownExit) or (GBatchChannel = nil) or (GetCurrentThreadId <> MainThreadID) then Exit;
  if BatchStandDownTaken then
    raise EStandDownTaken.Create('maintenance stand-down taken');
end;

procedure BatchStandDownExit(AStore: TObject);
begin
  if Assigned(GBatchStandDownExit) then GBatchStandDownExit(AStore);
end;

procedure BatchChannelClose;
begin
  if GBatchChannel = nil then Exit;
  if GBatchTaken or GBatchChannel.WasTaken then GBatchChannel.StandDownComplete;
  FreeAndNil(GBatchChannel);
end;

{ ---- heartbeat (1.40) ------------------------------------------------------ }

const
  BEAT_SEP = '|';

var
  GBeatLock   : TCriticalSection; { guards GBeat and GBeatTick; lives for the unit's lifetime }
  GBeat       : TEngineBeat;      { AgeMs is not kept here: BeatSnapshot computes it from GBeatTick }
  GBeatTick   : UInt64;           { GetTickCount64 of the last report }
  GBeatChannel: TControlChannel;  { the status-only listener, nil when this verb does not report }

{ Under GBeatLock: one more report. }
procedure BeatMarkLocked;
begin
  Inc(GBeat.Seq);
  GBeatTick:= GetTickCount64;
end;

procedure BeatBegin(const AAction: string);
begin
  GBeatLock.Enter;
  try
    GBeat.Action:= AAction;
    GBeat.Step  := '';
    GBeat.N     := 0;
    GBeat.Total := 0;
    BeatMarkLocked;
  finally
    GBeatLock.Leave;
  end;
end;

procedure BeatStep(const AStep: string; ATotal: Int64 = 0);
begin
  GBeatLock.Enter;
  try
    GBeat.Step := AStep;
    GBeat.N    := 0;
    GBeat.Total:= ATotal;
    BeatMarkLocked;
  finally
    GBeatLock.Leave;
  end;
end;

procedure BeatProgress(AN: Int64 = -1; ATotal: Int64 = -1);
begin
  GBeatLock.Enter;
  try
    GBeat.N:= if AN < 0 then GBeat.N + 1 else AN;
    if ATotal >= 0 then GBeat.Total:= ATotal;
    BeatMarkLocked;
  finally
    GBeatLock.Leave;
  end;
end;

procedure BeatTestHold;
const
  HOLD_SLICE_MS = 20;
var
  T0   : UInt64;
  Hold : Integer;
  Moves: Boolean;
begin
  Hold:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_TEST_RESOLVE_DELAY_MS'), 0);
  if Hold <= 0 then Exit;
  Moves:= GetEnvironmentVariable('DRAGLINT_TEST_BEAT_MOVES') <> '';
  T0:= GetTickCount64;
  while GetTickCount64 - T0 < UInt64(Hold) do
  begin
    Sleep(HOLD_SLICE_MS);
    if Moves then BeatProgress;
  end;
end;

procedure TestGate(const AName: string);
const
  GATE_SLICE_MS = 20;
  GATE_MAX_MS   = 60000;
begin
  var Dir: string:= GetEnvironmentVariable('DRAGLINT_TEST_GATE_' + AName);
  if Dir = '' then Exit;
  TFile.WriteAllText(TPath.Combine(Dir, AName + '.reached'), 'reached');
  var Go: string:= TPath.Combine(Dir, AName + '.go');
  var T0: UInt64:= GetTickCount64;
  while (not FileExists(Go)) and (GetTickCount64 - T0 < GATE_MAX_MS) do Sleep(GATE_SLICE_MS);
end;

function BeatSnapshot: TEngineBeat;
begin
  GBeatLock.Enter;
  try
    Result:= GBeat;
    Result.AgeMs:= if GBeat.Seq = 0 then 0 else Int64(GetTickCount64 - GBeatTick);
  finally
    GBeatLock.Leave;
  end;
end;

{ A name on the wire: the field separator, TAB and control characters become '_'. }
function BeatClean(const S: string): string;
var
  I: Integer;
begin
  Result:= S;
  for I:= 1 to Length(Result) do
    if (Result[I] < ' ') or (Result[I] = BEAT_SEP) then Result[I]:= '_';
end;

function BeatFieldText(const ABeat: TEngineBeat): string;
begin
  Result:= CONTROL_BEAT_FIELD_PREFIX + IntToStr(ABeat.Seq) + BEAT_SEP + BeatClean(ABeat.Action) + BEAT_SEP +
           BeatClean(ABeat.Step) + BEAT_SEP + IntToStr(ABeat.N) + BEAT_SEP + IntToStr(ABeat.Total) + BEAT_SEP +
           IntToStr(ABeat.AgeMs);
end;

function ParseBeatReply(const AReply: string; out ABeat: TEngineBeat): Boolean;
const
  BEAT_PARTS = 6; { seq, action, step, n, total, age -- in that order }
  I_SEQ    = 0;
  I_ACTION = 1;
  I_STEP   = 2;
  I_N      = 3;
  I_TOTAL  = 4;
  I_AGE    = 5;
var
  Field: string;
  Parts: TArray<string>;
begin
  ABeat:= Default(TEngineBeat);
  for Field in AReply.TrimRight([#13, #10]).Split([#9]) do
  begin
    if not Field.StartsWith(CONTROL_BEAT_FIELD_PREFIX, True) then Continue;
    Parts:= Field.Substring(Length(CONTROL_BEAT_FIELD_PREFIX)).Split([BEAT_SEP]);
    if Length(Parts) <> BEAT_PARTS then Exit(False);
    ABeat.Seq   := StrToInt64Def(Parts[I_SEQ], -1);
    ABeat.Action:= Parts[I_ACTION];
    ABeat.Step  := Parts[I_STEP];
    ABeat.N     := StrToInt64Def(Parts[I_N], 0);
    ABeat.Total := StrToInt64Def(Parts[I_TOTAL], 0);
    ABeat.AgeMs := StrToInt64Def(Parts[I_AGE], 0);
    Exit(ABeat.Seq >= 0);
  end;
  Result:= False;
end;

function BeatDisplayText(const ABeat: TEngineBeat): string;
begin
  if ABeat.Action = '' then Exit('idle');
  Result:= ABeat.Action;
  if ABeat.Step <> '' then Result:= Result + ': ' + ABeat.Step;
  if ABeat.Total > 0 then Result:= Result + ' ' + IntToStr(ABeat.N) + '/' + IntToStr(ABeat.Total)
  else if ABeat.N > 0 then Result:= Result + ' ' + IntToStr(ABeat.N);
end;

function BeatPipeNameFor(APid: Cardinal): string;
begin
  Result:= PIPE_PREFIX_FULL + BEAT_PIPE_PREFIX + CurrentUserSidString + '-s' + IntToStr(CurrentSessionId) + '-p' + IntToStr(APid);
end;

function RequestEngineBeat(APid: Cardinal; AConnectTimeoutMs: Integer; out ABeat: TEngineBeat): Boolean;
var
  Reply, Err: string;
begin
  ABeat:= Default(TEngineBeat);
  Result:= ControlRequest(BeatPipeNameFor(APid), CONTROL_MSG_STATUS + #9 + CONTROL_STATUS_ARG_BEAT, AConnectTimeoutMs, Reply, Err)
           and ParseBeatReply(Reply, ABeat);
end;

function IsInProcessHost: Boolean;
begin
  Result:= GInProcessHost;
end;

function BeatChannelEnabledFor(const ACommand: string): Boolean;
begin
  { 'cycles --fix' (lane 142-cyc, owner ruling D4): the CLI passes it for `cycles --fix` only, so a plain
    `cycles` list query keeps being judged by its CPU (no heartbeat that would stand still while it works) }
  if GInProcessHost then Exit(False); { 1.66 TAILS166-D: the pipe would outlive the Run in the host }
  Result:= MatchText(ACommand, ['lsp', 'index', 'lint-all', 'lint', 'context', 'cycles --fix']);
end;

function BeatChannelOpen(const ACommand, AVersion, AExtractor: string): Boolean;
var
  Err: string;
begin
  Result:= False;
  if (GBeatChannel <> nil) or not BeatChannelEnabledFor(ACommand) then Exit;
  BeatBegin(ACommand);
  GBeatChannel:= TControlChannel.Create([], AVersion, AExtractor, ACommand, {AStatusOnly=}True);
  if GBeatChannel.Start(Err) then Exit(True);
  FreeAndNil(GBeatChannel); { advisory: a run without a heartbeat is judged the old way by the plugin }
end;

procedure BeatChannelClose;
begin
  FreeAndNil(GBeatChannel);
end;

{ ---- writer publication (1.41) -------------------------------------------- }

const
  WRITING_SEP = '|'; { a Windows path cannot contain it }

var
  GWriterDbs: TDictionary<string, Integer>; { lower-cased full path -> open writer stores; under GBeatLock }

function WriterKey(const ADbPath: string): string;
begin
  Result:= LowerCase(ExpandFileName(ADbPath));
end;

procedure BeatWriterOpened(const ADbPath: string);
var
  N: Integer;
begin
  GBeatLock.Enter;
  try
    if not GWriterDbs.TryGetValue(WriterKey(ADbPath), N) then N:= 0;
    GWriterDbs.AddOrSetValue(WriterKey(ADbPath), N + 1);
  finally
    GBeatLock.Leave;
  end;
end;

procedure BeatWriterClosed(const ADbPath: string);
var
  N: Integer;
begin
  GBeatLock.Enter;
  try
    if not GWriterDbs.TryGetValue(WriterKey(ADbPath), N) then Exit;
    if N <= 1 then GWriterDbs.Remove(WriterKey(ADbPath))
    else GWriterDbs[WriterKey(ADbPath)]:= N - 1;
  finally
    GBeatLock.Leave;
  end;
end;

function WritingFieldText: string;
var
  Keys: TArray<string>;
  I   : Integer       ;
begin
  GBeatLock.Enter;
  try
    Keys:= GWriterDbs.Keys.ToArray;
  finally
    GBeatLock.Leave;
  end;
  for I:= 0 to High(Keys) do Keys[I]:= BeatClean(Keys[I]);
  Result:= CONTROL_WRITING_FIELD_PREFIX + string.Join(WRITING_SEP, Keys);
end;

{ True when AReply carries a writer field that names AKey (a WriterKey). }
function ReplyWrites(const AReply, AKey: string): Boolean;
var
  Field, P: string;
begin
  for Field in AReply.Split([#9]) do
  begin
    if not Field.StartsWith(CONTROL_WRITING_FIELD_PREFIX, True) then Continue;
    for P in Field.Substring(Length(CONTROL_WRITING_FIELD_PREFIX)).Split([WRITING_SEP]) do
      if SameText(P, AKey) then Exit(True);
  end;
  Result:= False;
end;

function SnapshotWritingBeats(const ADbPath: string; AConnectTimeoutMs: Integer): TArray<TWritingBeat>;
const
  REPLY_MS = 1000; { an engine that stands still takes the request and never answers: without a limit its silence would hold the caller too }
var
  Mine : string         ;
  OwnLeaf: string         ;
  Key  : string         ;
  H    : THandle        ;
  Found: TWin32FindDataW;
  Leafs: TArray<string> ;
  Leaf : string         ;
  Reply: string         ;
  Err  : string         ;
  W    : TWritingBeat   ;
  P    : Integer        ;
begin
  SetLength(Result, 0);
  try
    Key  := WriterKey(ADbPath);
    Mine := BEAT_PIPE_PREFIX + CurrentUserSidString + '-s' + IntToStr(CurrentSessionId) + '-p';
    OwnLeaf:= Mine + IntToStr(GetCurrentProcessId);
    SetLength(Leafs, 0);
    H:= FindFirstFileW(PIPE_PREFIX_FULL + '*', Found);
    if H = INVALID_HANDLE_VALUE then Exit;
    try
      repeat
        Leaf:= Found.cFileName;
        if Leaf.StartsWith(Mine, True) and not SameText(Leaf, OwnLeaf) then Leafs:= Leafs + [Leaf];
      until not FindNextFileW(H, Found);
    finally
      Winapi.Windows.FindClose(H);
    end;
    for Leaf in Leafs do
    begin
      if not ControlRequest(PIPE_PREFIX_FULL + Leaf, CONTROL_MSG_STATUS + #9 + CONTROL_STATUS_ARG_BEAT + #9 +
        CONTROL_STATUS_ARG_WRITING, AConnectTimeoutMs, Reply, Err, REPLY_MS) then Continue;
      if not ReplyWrites(Reply, Key) then Continue;
      W:= Default(TWritingBeat);
      if not ParseBeatReply(Reply, W.Beat) then Continue;
      P:= Leaf.LastIndexOf('-p');
      W.Pid:= StrToIntDef(Leaf.Substring(P + 2), 0);
      Result:= Result + [W];
    end;
  except  // dl:ok try-except-swallowed@a8f7 -- REVIEWED 2026-11-03: a failed probe means no holder with a beat, which the waiter treats as the fixed timeout
    on E: Exception do SetLength(Result, 0); { no answer = no holder with a beat }
  end;
end;
{ ---- identity ------------------------------------------------------------ }

function CurrentUserSidString: string;
var
  Token  : THandle    ;
  Needed : DWORD      ;
  Buf    : TBytes     ;
  SidStr : LPWSTR     ;
begin
  Result:= '';
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Token) then Exit;
  try
    Needed:= 0;
    GetTokenInformation(Token, TokenUser, nil, 0, Needed);
    if Needed = 0 then Exit;
    SetLength(Buf, Needed);
    if not GetTokenInformation(Token, TokenUser, @Buf[0], Needed, Needed) then Exit;
    if ConvertSidToStringSidW(PTokenUser(@Buf[0])^.User.Sid, SidStr) then
    begin
      try
        Result:= SidStr;
      finally
        LocalFree(HLOCAL(SidStr));
      end;
    end;
  finally
    CloseHandle(Token);
  end;
end;

function CurrentSessionId: Cardinal;
var
  S: DWORD;
begin
  S:= 0;
  if not ProcessIdToSessionId(GetCurrentProcessId, S) then S:= 0;
  Result:= S;
end;

function ControlPipeLeafFor(APid: Cardinal): string;
begin
  Result:= CONTROL_PIPE_PREFIX + CurrentUserSidString + '-s' + IntToStr(CurrentSessionId) + '-p' + IntToStr(APid);
end;

function ControlPipeNameFor(APid: Cardinal): string;
begin
  Result:= PIPE_PREFIX_FULL + ControlPipeLeafFor(APid);
end;

function PidFromControlPipeLeaf(const APipeLeaf: string): Cardinal;
var
  P: Integer;
begin
  Result:= 0;
  if not APipeLeaf.StartsWith(CONTROL_PIPE_PREFIX, True) then Exit;
  P:= APipeLeaf.LastIndexOf('-p');
  if P < 0 then Exit;
  Result:= StrToIntDef(APipeLeaf.Substring(P + 2), 0);
end;

function ListControlPipesForThisUser: TArray<string>;
var
  Mine  : string          ;
  H     : THandle         ;
  Found : TWin32FindDataW ;
  Leaf  : string          ;
begin
  SetLength(Result, 0);
  { Everything up to the pid: the SID and the session are ours by construction,
    so another user's or another session's engines are never even listed. }
  Mine:= CONTROL_PIPE_PREFIX + CurrentUserSidString + '-s' + IntToStr(CurrentSessionId) + '-p';
  H:= FindFirstFileW(PIPE_PREFIX_FULL + '*', Found);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    repeat
      Leaf:= Found.cFileName;
      if Leaf.StartsWith(Mine, True) and (PidFromControlPipeLeaf(Leaf) > 0) then
      begin
        Result:= Result + [PIPE_PREFIX_FULL + Leaf];
      end;
    until not FindNextFileW(H, Found);
  finally
    Winapi.Windows.FindClose(H);
  end;
end;

/// <summary>Where honoured and refused requests are appended.</summary>
/// <returns><c>%LOCALAPPDATA%\drag-lint\control-channel-audit.log</c>.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.ControlChannel.Audit (DRagLint.Core.ControlChannel.pas)</para>
/// <para>Calls: System.SysUtils.GetEnvironmentVariable</para>
/// <para>Returns: TPath.Combine(TPath.Combine(Base, AUDIT_DIR_NAME), AUDIT_FILE_NAME)</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ControlAuditLogPath: string;
var
  Base: string;
begin
  { Mirrors DRagLint.Core.EngineHold: LOCALAPPDATA is the one per-user place a
    shell, an editor and the IDE agree on; TEMP is per-process. }
  Base:= GetEnvironmentVariable('LOCALAPPDATA');
  if Base = '' then Base:= TPath.GetCachePath;
  if Base = '' then Base:= TPath.GetTempPath;
  Result:= TPath.Combine(TPath.Combine(Base, AUDIT_DIR_NAME), AUDIT_FILE_NAME);
end;

{ ---- wire ---------------------------------------------------------------- }

{ Reads ONE LF-terminated line from a pipe handle (either end uses it). Stops
  at the terminator, at EOF / a broken pipe, or at MAX_MSG bytes. }
function ReadLineFromPipe(AHandle: THandle): TBytes;
var
  Buf : array[0..CC_IO_BUF_BYTES - 1] of Byte;
  Got : DWORD  ;
  I   : Integer;
  Term: Boolean;
begin
  SetLength(Result, 0);
  Term:= False;
  while (not Term) and (Length(Result) < MAX_MSG) do
  begin
    Got:= 0;
    if not ReadFile(AHandle, Buf[0], Length(Buf), Got, nil) then Break;
    if Got = 0 then Break;
    I:= Length(Result);
    SetLength(Result, I + Integer(Got));
    Move(Buf[0], Result[I], Got);
    Term:= Buf[Got - 1] = CC_LF;
  end;
end;

{ ---- client -------------------------------------------------------------- }

{ One ReadFile / WriteFile on an OVERLAPPED handle, bounded by ADeadline (GetTickCount64). False on an error or at the
  deadline; at the deadline the I/O is cancelled and its completion awaited, so ABuf is free when this returns. }
function DeadlineIo(AHandle: THandle; AWrite: Boolean; var ABuf; ACount: DWORD; ADeadline: UInt64; out ADone: DWORD;
  out ATimedOut: Boolean): Boolean;
var
  Ov  : TOverlapped;
  Tick: UInt64     ;
begin
  ADone:= 0;
  ATimedOut:= False;
  FillChar(Ov, SizeOf(Ov), 0);
  Ov.hEvent:= CreateEvent(nil, True, False, nil);
  if Ov.hEvent = 0 then Exit(False);
  try
    Result:= if AWrite then WriteFile(AHandle, ABuf, ACount, ADone, @Ov) else ReadFile(AHandle, ABuf, ACount, ADone, @Ov);
    if Result or (GetLastError <> ERROR_IO_PENDING) then Exit;
    Tick:= GetTickCount64;
    if WaitForSingleObject(Ov.hEvent, if Tick >= ADeadline then 0 else Cardinal(ADeadline - Tick)) <> WAIT_OBJECT_0 then
    begin
      CancelIo(AHandle);
      GetOverlappedResult(AHandle, Ov, ADone, True);
      ATimedOut:= True;
      Exit(False);
    end;
    Result:= GetOverlappedResult(AHandle, Ov, ADone, False);
  finally
    CloseHandle(Ov.hEvent);
  end;
end;

{ The request / reply of ControlRequest with AReplyTimeoutMs > 0: write, then read ONE LF-terminated line, all of it
  before the deadline. }
function TimedExchange(AHandle: THandle; const ABytes: TBytes; AReplyTimeoutMs: Integer; out AAcc: TBytes;
  out AError: string): Boolean;
var
  Deadline: UInt64 ;
  Buf     : TBytes ;
  Got     : DWORD  ;
  TimedOut: Boolean;
begin
  AAcc:= nil;
  AError:= '';
  Deadline:= GetTickCount64 + UInt64(AReplyTimeoutMs);
  if not DeadlineIo(AHandle, True, PByte(ABytes)^, Length(ABytes), Deadline, Got, TimedOut) then
  begin
    AError:= if TimedOut then 'no reply within ' + IntToStr(AReplyTimeoutMs) + ' ms (the request was not taken)'
      else 'write failed: ' + SysErrorMessage(GetLastError);
    Exit(False);
  end;
  TimedOut:= False;
  SetLength(Buf, CC_IO_BUF_BYTES);
  while (Length(AAcc) < MAX_MSG) and ((Length(AAcc) = 0) or (AAcc[High(AAcc)] <> CC_LF)) do
  begin
    if not DeadlineIo(AHandle, False, PByte(Buf)^, Length(Buf), Deadline, Got, TimedOut) or (Got = 0) then Break;
    AAcc:= AAcc + Copy(Buf, 0, Integer(Got));
  end;
  if TimedOut then AError:= 'no reply within ' + IntToStr(AReplyTimeoutMs) + ' ms (the engine did not answer)';
  Result:= not TimedOut;
end;

{ WaitNamedPipe only says that an instance WAS free: another client can take it before our CreateFile, which then fails with
  ERROR_PIPE_BUSY although the engine is there and answering. So wait again for what is left of the one connect budget. }
function OpenControlPipe(const APipeName: string; AConnectTimeoutMs: Integer; AFlags: DWORD; out AError: string): THandle;
begin
  AError:= '';
  var Deadline: UInt64:= GetTickCount64 + UInt64(if AConnectTimeoutMs > 0 then AConnectTimeoutMs else 0);
  var Left: Cardinal:= Cardinal(AConnectTimeoutMs);
  while True do
  begin
    if not WaitNamedPipeW(PChar(APipeName), Left) then
    begin
      AError:= 'no free pipe instance within ' + IntToStr(AConnectTimeoutMs) + ' ms (' + SysErrorMessage(GetLastError) + ')';
      Exit(INVALID_HANDLE_VALUE);
    end;
    Result:= CreateFileW(PChar(APipeName), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, AFlags, 0);
    if Result <> INVALID_HANDLE_VALUE then Exit;
    var Code: DWORD:= GetLastError;
    var Tick: UInt64:= GetTickCount64;
    if (Code <> ERROR_PIPE_BUSY) or (Tick >= Deadline) then
    begin
      AError:= 'could not open the pipe: ' + SysErrorMessage(Code);
      Exit;
    end;
    Left:= Cardinal(Deadline - Tick);
  end;
end;
function ControlRequest(const APipeName, AMessage: string; AConnectTimeoutMs: Integer; out AReply, AError: string;
  AReplyTimeoutMs: Integer): Boolean;
var
  H      : THandle;
  Bytes  : TBytes ;
  Written: DWORD  ;
  Acc    : TBytes ;
begin
  Result:= False;
  AReply:= '';
  AError:= '';
  H:= OpenControlPipe(APipeName, AConnectTimeoutMs, if AReplyTimeoutMs > 0 then FILE_FLAG_OVERLAPPED else 0, AError);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    Bytes:= TEncoding.UTF8.GetBytes(AMessage + #10);
    if AReplyTimeoutMs > 0 then
    begin
      if not TimedExchange(H, Bytes, AReplyTimeoutMs, Acc, AError) then Exit;
    end
    else
    begin
      if not WriteFile(H, Bytes[0], Length(Bytes), Written, nil) then
      begin
        AError:= 'write failed: ' + SysErrorMessage(GetLastError);
        Exit;
      end;
      Acc:= ReadLineFromPipe(H);
    end;
    if Length(Acc) = 0 then
    begin
      AError:= 'no reply (the engine closed the pipe)';
      Exit;
    end;
    AReply:= TEncoding.UTF8.GetString(Acc).TrimRight([#13, #10]);
    Result:= True;
  finally
    CloseHandle(H);
  end;
end;

{ ---- audit --------------------------------------------------------------- }

function NowIso: string;
var
  ST: TSystemTime;
begin
  { The OS's UTC clock, not TTimeZone.ToUniversalTime(Now): the RTL conversion is an hour off for the
    whole of a DST-transition day (lane 140-cli DST). }
  GetSystemTime(ST);
  Result:= FormatDateTime('yyyy-mm-dd"T"hh:nn:ss"Z"', SystemTimeToDateTime(ST));
end;

{ ONE WriteFile per line, straight to the stderr handle: the listener runs on
  its own thread and Delphi's ErrOutput text file is not thread-safe. Encoded
  like ErrOutput (default ascii), not always UTF-8 as it was. }
procedure StderrLine(const S: string);
var
  B      : TBytes;
  Written: DWORD ;
  H      : THandle;
begin
  H:= GetStdHandle(STD_ERROR_HANDLE);
  if (H = 0) or (H = INVALID_HANDLE_VALUE) then Exit;
  B:= EncodeForOutput(S + sLineBreak); { the --output-encoding bytes ErrOutput writes (2026-10-26) }
  WriteFile(H, B[0], Length(B), Written, nil);
end;

procedure Audit(const ALine: string);
var
  P: string;
begin
  StderrLine('drag-lint LSP: control channel: ' + ALine);
  try
    P:= ControlAuditLogPath;
    CreateFolderIfMissing(ExtractFileDir(P));
    { The file is shared by every engine of this user: each line names its writer. }
    TFile.AppendAllText(P, 'engine pid ' + IntToStr(GetCurrentProcessId) + ': ' + ALine + sLineBreak, TEncoding.ASCII);
  except
    { best effort: the stderr line above is the record that always exists }
  end;
end;

{ ---- TControlChannel ----------------------------------------------------- }

constructor TControlChannel.Create(const ADbs: TArray<string>; const AVersion, AExtractor: string; const ARole: string = '';
  AStatusOnly: Boolean = False);
begin
  inherited Create;
  if GetCurrentThreadId <> MainThreadID then
    raise EInvalidOperation.Create('TControlChannel must be created on the main thread -- the one the listener has to wake');
  FDbs      := Copy(ADbs);
  FVersion  := AVersion;
  FExtractor:= AExtractor;
  FRole     := ARole;
  FState    := ST_IDLE;
  FInRead   := 0;
  FFirstPipe:= INVALID_HANDLE_VALUE;
  FWorkLock := TCriticalSection.Create;
  FDone     := TEvent.Create(nil, {ManualReset=}True, False, '');
  FReplied  := TEvent.Create(nil, {ManualReset=}True, False, '');
  FRequested:= TEvent.Create(nil, {ManualReset=}True, False, '');
  FOwnerSid := CurrentUserSidString;
  FStatusOnly:= AStatusOnly;
  FPipeName := if AStatusOnly then BeatPipeNameFor(GetCurrentProcessId) else ControlPipeNameFor(GetCurrentProcessId);
end;

destructor TControlChannel.Destroy;
var
  H: THandle;
  I: Integer;
begin
  if FListener <> nil then
  begin
    FListener.Terminate;
    if InterlockedCompareExchange(FState, ST_TAKEN, ST_TAKEN) = ST_TAKEN then
      { a request is being honoured: the listener is writing `exiting`; let it }
      FReplied.WaitFor(CC_REPLY_JOIN_MS)  // dl:ok waitfor-result-ignored@a5d2 -- v167 LOOPZERO-DL: bounded shutdown join: after CC_REPLY_JOIN_MS the listener is torn down either way, a timeout changes nothing
    else
    begin
      { Wake it out of ConnectNamedPipe with a throwaway client (the
        OpenSourceServer teardown, which is the one that does not freeze). }
      for I:= 1 to CC_WAKE_ATTEMPTS do
      begin
        if WaitForSingleObject(FListener.Handle, 0) = WAIT_OBJECT_0 then Break;
        if WaitNamedPipeW(PChar(FPipeName), CC_WAKE_PIPE_MS) then
        begin
          H:= CreateFileW(PChar(FPipeName), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, 0, 0);
          if H <> INVALID_HANDLE_VALUE then CloseHandle(H);
        end;
        if WaitForSingleObject(FListener.Handle, CC_WAKE_POLL_MS) = WAIT_OBJECT_0 then Break;
      end;
    end;
    if WaitForSingleObject(FListener.Handle, CC_LISTENER_JOIN_MS) = WAIT_OBJECT_0 then FreeAndNil(FListener)
    else
    begin
      { never block process exit on a stuck listener. It reads this object, its events and its strings when it goes on, so all of them stay (2.15:
        until 2.14 they were freed here), and the program ends without the finalization of its units. }
      FListenerLeft:= True;
      ThreadLeftBehind;
      Exit;
    end;
  end;
  if FFirstPipe <> INVALID_HANDLE_VALUE then CloseHandle(FFirstPipe);
  if FMainThread <> 0 then CloseHandle(FMainThread);
  if FSD <> nil then LocalFree(HLOCAL(FSD));
  FReplied.Free;
  FRequested.Free;
  FDone.Free;
  FWorkLock.Free;
  inherited Destroy;
end;

procedure TControlChannel.FreeInstance;
begin
  if not FListenerLeft then inherited FreeInstance;
end;

function TControlChannel.CreatePipeInstance(AFirst: Boolean; out AError: string): THandle;
var
  OpenMode: DWORD;
begin
  AError:= '';
  { The FIRST instance is first-instance-only: a second creator of this name -- which carries our own pid,
    so it could only be deliberate -- makes OUR create fail rather than silently sharing the name with a
    squatter. 1.69 CLI168-A: later instances (the listener keeps the next one ready while it serves) join
    the name we own; CC_MAX_INSTANCES caps them. The DACL is the same on every instance. }
  OpenMode:= PIPE_ACCESS_DUPLEX;
  if AFirst then OpenMode:= OpenMode or CC_FILE_FLAG_FIRST_PIPE_INSTANCE;
  Result:= CreateNamedPipeW(PChar(FPipeName), OpenMode,
    PIPE_TYPE_BYTE or PIPE_READMODE_BYTE or PIPE_WAIT or CC_PIPE_REJECT_REMOTE_CLIENTS,
    CC_MAX_INSTANCES, MAX_MSG, MAX_MSG, 0, @FSA);
  if Result = INVALID_HANDLE_VALUE then AError:= SysErrorMessage(GetLastError);
end;

function TControlChannel.Start(out AError: string): Boolean;
var
  Sddl: string;
begin
  Result:= False;
  AError:= '';
  if FOwnerSid = '' then
  begin
    AError:= 'cannot read the current user''s SID; refusing to listen with a weaker DACL';
    Exit;
  end;
  { EXPLICIT DACL, creating user only. P = protected (no inherited ACEs),
    A = allow, GA = generic all. Never nil (NULL DACL = Everyone). }
  Sddl:= 'D:P(A;;GA;;;' + FOwnerSid + ')';
  if not ConvertStringSecurityDescriptorToSecurityDescriptorW(PChar(Sddl), CC_SDDL_REVISION_1, FSD, nil) then
  begin
    AError:= 'security descriptor: ' + SysErrorMessage(GetLastError);
    Exit;
  end;
  FSA.nLength             := SizeOf(FSA);
  FSA.lpSecurityDescriptor:= FSD;
  FSA.bInheritHandle      := False;
  if not DuplicateHandle(GetCurrentProcess, GetCurrentThread, GetCurrentProcess, @FMainThread, CC_THREAD_TERMINATE, False, 0) then
  begin
    AError:= 'main thread handle: ' + SysErrorMessage(GetLastError);
    Exit;
  end;
  FFirstPipe:= CreatePipeInstance(True, AError);
  if FFirstPipe = INVALID_HANDLE_VALUE then
  begin
    AError:= 'CreateNamedPipe ' + FPipeName + ': ' + AError;
    Exit;
  end;
  FListener:= TControlListener.Create(Self);
  Result:= True;
end;

function TControlChannel.RequestEvent: THandle;
begin
  Result:= FRequested.Handle;
end;

function TControlChannel.StandDownRequested: Boolean;
begin
  Result:= InterlockedCompareExchange(FState, ST_TAKEN, ST_REQUESTED) = ST_REQUESTED;
end;

function TControlChannel.WasTaken: Boolean;
begin
  Result:= InterlockedCompareExchange(FState, ST_TAKEN, ST_TAKEN) = ST_TAKEN;
end;

procedure TControlChannel.EnterRead;
begin
  InterlockedExchange(FInRead, 1);
end;

procedure TControlChannel.LeaveRead;
begin
  InterlockedExchange(FInRead, 0);
end;

procedure TControlChannel.BeginWork(const AWhat: string);
begin
  FWorkLock.Enter;
  try
    FWork:= AWhat;
  finally
    FWorkLock.Leave;
  end;
end;

procedure TControlChannel.EndWork;
begin
  BeginWork('');
end;

function TControlChannel.CurrentWork: string;
begin
  FWorkLock.Enter;
  try
    Result:= FWork;
  finally
    FWorkLock.Leave;
  end;
end;

procedure TControlChannel.StandDownComplete;
begin
  { The host left its loop because the cancelled read returned nil, or because
    it took the request explicitly; either way the request is now TAKEN. }
  InterlockedCompareExchange(FState, ST_TAKEN, ST_REQUESTED);
  HangStoreCloseForTests;
  FDone.SetEvent;
end;

{ ---- TControlListener ---------------------------------------------------- }

constructor TControlListener.Create(AOwner: TControlChannel);
begin
  FOwner:= AOwner;
  FreeOnTerminate:= False;
  inherited Create(False);
end;

procedure TControlListener.Reply(APipe: THandle; const ALine: string);
var
  B      : TBytes;
  Written: DWORD ;
begin
  B:= TEncoding.UTF8.GetBytes(ALine + #10);
  if WriteFile(APipe, B[0], Length(B), Written, nil) then FlushFileBuffers(APipe);
end;

function TControlListener.RequesterText(APipe: THandle): string;
var
  Pid : ULONG                     ;
  H   : THandle                   ;
  Name: array[0..MAX_PATH] of Char;
  Len : DWORD                     ;
begin
  Result:= 'pid ? (unknown)';
  Pid:= 0;
  if not GetNamedPipeClientProcessId(APipe, Pid) then Exit;
  Result:= 'pid ' + IntToStr(Pid) + ' (unknown exe)';
  H:= OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION_ACCESS, False, Pid);
  if H = 0 then Exit;
  try
    Len:= Length(Name);
    if QueryFullProcessImageNameW(H, 0, @Name[0], Len) then Result:= 'pid ' + IntToStr(Pid) + ' (' + string(PChar(@Name[0])) + ')';
  finally
    CloseHandle(H);
  end;
end;

{ True when a status request's arguments (fields 1..) include AArg. Before 1.40
  only field 1 was read, so `status<TAB>role` is answered exactly as before. }
function StatusArgAsked(const AFields: TArray<string>; const AArg: string): Boolean;
var
  I: Integer;
begin
  for I:= 1 to High(AFields) do
    if SameText(Trim(AFields[I]), AArg) then Exit(True);
  Result:= False;
end;

procedure TControlListener.Serve(APipe: THandle);
var
  Acc     : TBytes               ;
  Fields  : TArray<string>       ;
  Verb    : string               ;
  Pid     : string               ;
  Line    : string               ;
  WaitMs  : Integer              ;
  D       : string               ;
begin
  Acc:= ReadLineFromPipe(APipe);
  if Length(Acc) = 0 then Exit; { the teardown wake-up, or a client that said nothing }
  Fields:= TEncoding.UTF8.GetString(Acc).TrimRight([#13, #10]).Split([#9]);
  Verb:= '';
  if Length(Fields) > 0 then Verb:= Trim(Fields[0]);
  Pid:= IntToStr(GetCurrentProcessId);

  if SameText(Verb, CONTROL_MSG_STATUS) then
  begin
    Line:= CONTROL_REPLY_STATUS + #9 + Pid + #9 + FOwner.FVersion + #9 + FOwner.FExtractor;
    { 1.39.1: the role only when asked, so every older parser of the reply (dbs from field 4 on) is unaffected. }
    if StatusArgAsked(Fields, CONTROL_STATUS_ARG_ROLE) and (FOwner.FRole <> '') then
      Line:= Line + #9 + CONTROL_ROLE_FIELD_PREFIX + FOwner.FRole;
    { 1.40: the heartbeat, likewise only when asked. }
    if StatusArgAsked(Fields, CONTROL_STATUS_ARG_BEAT) then Line:= Line + #9 + BeatFieldText(BeatSnapshot);
    { 1.41: the writer field, likewise only when asked (SQLITE-BUSY-BEAT). }
    if StatusArgAsked(Fields, CONTROL_STATUS_ARG_WRITING) then Line:= Line + #9 + WritingFieldText;
    for D in FOwner.FDbs do Line:= Line + #9 + D;
    Reply(APipe, Line);
  end
  else if SameText(Verb, CONTROL_MSG_SHUTDOWN) and not FOwner.FStatusOnly then
  begin
    WaitMs:= CONTROL_DEFAULT_WAIT_MS;
    if Length(Fields) > 1 then WaitMs:= StrToIntDef(Trim(Fields[1]), CONTROL_DEFAULT_WAIT_MS);
    if WaitMs < 0 then WaitMs:= 0;
    if WaitMs > CONTROL_MAX_WAIT_MS then WaitMs:= CONTROL_MAX_WAIT_MS;
    ServeStandDown(APipe, WaitMs);
  end
  else
    { ONE thing. Anything else is answered and changes nothing. }
    Reply(APipe, CONTROL_REPLY_UNKNOWN + #9 + Pid);
end;

{ How a program with this role ends after a stand-down. The verbs that write source files end with a code of their own. }
function ExitText(const ARole: string): string;
begin
  Result:= 'exiting';
  if ARole = 'lsp' then Result:= Result + ' 0'
  else if MatchStr(ARole, ['index', 'lint-all', 'warm-rule-cache', 'data']) then Result:= Result + ' ' + IntToStr(CONTROL_EXIT_STOOD_DOWN);
end;

procedure TControlListener.ServeStandDown(APipe: THandle; AWaitMs: Integer);
var
  Pid      : string ;
  Line     : string ;
  Started  : UInt64 ;
  Cancelled: Boolean;
  Who      : string ;
  D        : string ;
begin
  Pid:= IntToStr(GetCurrentProcessId);
  Who:= RequesterText(APipe);

  if InterlockedCompareExchange(FOwner.FState, TControlChannel.ST_REQUESTED, TControlChannel.ST_IDLE) <> TControlChannel.ST_IDLE then
  begin
    { a stand-down is already in flight -- report the same answer it will get }
    if FOwner.FDone.WaitFor(AWaitMs) = wrSignaled then Reply(APipe, CONTROL_REPLY_EXITING + #9 + Pid)
    else Reply(APipe, CONTROL_REPLY_BUSY + #9 + Pid + #9 + 'a stand-down is already in progress');
    Exit;
  end;
  FOwner.FRequested.SetEvent;

  Started  := GetTickCount64;
  Cancelled:= False;
  repeat
    { Cancel the host's stdin read -- and ONLY that read: never while it is
      inside a handler, where the synchronous I/O in flight would be SQLite's. }
    if ((not Cancelled) and (InterlockedCompareExchange(FOwner.FInRead, 1, 1) = 1)) and (CancelSynchronousIo(FOwner.FMainThread)) then Cancelled:= True;
    if FOwner.FDone.WaitFor(CC_POLL_MS) = wrSignaled then Break;
    { F5 (2026-10-25): leave as soon as the read is cancelled -- the host IS
      leaving, and the store-close grace below bounds the rest. The old exit
      `deadline and not Cancelled` could only end on FDone once Cancelled was
      set, so a host hanging in its store close pinned this thread and the
      'started but not finished' reply was unreachable. }
  until Cancelled or (GetTickCount64 - Started >= UInt64(AWaitMs));

  if FOwner.FDone.WaitFor(CC_NO_WAIT_MS) <> wrSignaled then
  begin
    if Cancelled then
    begin
      { the read is gone, so the host IS leaving: wait for the stores to close }
      if FOwner.FDone.WaitFor(StoreCloseGraceMs) <> wrSignaled then
      begin
        Audit('shutdown asked by ' + Who + ' at ' + NowIso + ' -- read cancelled but the host has not closed its stores after '
          + IntToStr(StoreCloseGraceMs) + ' ms');
        Reply(APipe, CONTROL_REPLY_BUSY + #9 + Pid + #9 + 'stand-down started but not finished');
        { the final reply IS written: without this the host's teardown, finding the state TAKEN,
          waited the whole CC_REPLY_JOIN_MS for a reply that had already gone (W5-C) }
        FOwner.FReplied.SetEvent;
        Exit;
      end;
    end
    else if InterlockedCompareExchange(FOwner.FState, TControlChannel.ST_IDLE, TControlChannel.ST_REQUESTED) = TControlChannel.ST_REQUESTED then
    begin
      { WITHDRAWN atomically: the host never took it, nothing changed }
      FOwner.FRequested.ResetEvent;
      Line:= FOwner.CurrentWork;
      if Line = '' then Line:= 'not idle';
      Audit('shutdown REFUSED at ' + NowIso + ' -- busy with ' + Line + '; asked by ' + Who + '; deadline ' + IntToStr(AWaitMs) + ' ms');
      Reply(APipe, CONTROL_REPLY_BUSY + #9 + Pid + #9 + Line);
      Exit;
    end
    else
      { the host took it in the same instant: it is exiting, wait for the stores }
      FOwner.FDone.WaitFor(StoreCloseGraceMs);
  end;

  Line:= CONTROL_REPLY_EXITING + #9 + Pid;
  for D in FOwner.FDbs do Line:= Line + #9 + D;
  Audit('shutdown honoured at ' + NowIso + ' -- asked by ' + Who + '; closed ' + IntToStr(Length(FOwner.FDbs)) + ' store(s), ' + ExitText(FOwner.FRole));
  Reply(APipe, Line);
  FOwner.FReplied.SetEvent;
  Terminate;
end;

function TControlListener.AcceptAndServe(APipe: THandle): THandle;
var
  Connected: Boolean;
  Err      : string;
begin
  Result:= INVALID_HANDLE_VALUE;
  try
    { Blocks until a client connects -- a tool, or the teardown's throwaway
      wake-up, which Serve then reads as an empty message and ignores. }
    Connected:= ConnectNamedPipe(APipe, nil) or (GetLastError = ERROR_PIPE_CONNECTED);
    { 1.69 CLI168-A: the NEXT instance exists before this one is served, so a client right behind this one
      finds the name (it waits on that instance for its reply) instead of "file not found". INVALID on a
      transient failure: Execute then creates it after the serve, as before. }
    if not Terminated then Result:= FOwner.CreatePipeInstance(False, Err);
    try
      if Connected and not Terminated then Serve(APipe);
    except
      { the listener stops: never leave a ready instance nobody will ever serve }
      if Result <> INVALID_HANDLE_VALUE then CloseHandle(Result);
      raise;
    end;
  finally
    DisconnectNamedPipe(APipe);
    CloseHandle(APipe);
  end;
end;

procedure TControlListener.Execute;
var
  Pipe: THandle;
  Err : string ;
begin
  NameThreadForDebugging('drag-lint control channel');
  { The first instance was created synchronously by Start, so the pipe already
    existed when the engine announced it. Every later instance is ours to make --
    each one BEFORE the one before it is served (AcceptAndServe). }
  Pipe:= FOwner.FFirstPipe;
  FOwner.FFirstPipe:= INVALID_HANDLE_VALUE;
  try
    try
      while not Terminated do
      begin
        if Pipe = INVALID_HANDLE_VALUE then Pipe:= FOwner.CreatePipeInstance(False, Err);
        if Pipe = INVALID_HANDLE_VALUE then Sleep(CC_RETRY_MS) { transient; the name is ours, retry }
        else
        begin
          var Cur: THandle:= Pipe;
          Pipe:= INVALID_HANDLE_VALUE; { AcceptAndServe closes Cur, even when it raises }  // dl:ok overwrite-before-read@6665 -- REVIEWED 2026-12-13 CLI168-A: read by the finally when AcceptAndServe raises (it already closed Cur); the rule does not model the exception edge
          Pipe:= AcceptAndServe(Cur);
        end;
      end;
    finally
      if Pipe <> INVALID_HANDLE_VALUE then CloseHandle(Pipe);
    end;
  except
    { a TThread swallows what escapes Execute: say it, or the channel just goes quiet }
    on E: Exception do StderrLine('drag-lint: control channel listener stopped: ' + E.ClassName + ': ' + E.Message);
  end;
end;

initialization
  GBeatLock:= TCriticalSection.Create;
  GWriterDbs:= TDictionary<string, Integer>.Create;

finalization
  { document --apply --reindex opens the batch channel inside its own index run and no dispatcher closes it: its
    listener answered clients until the process was gone }
  if not IsLibrary then { never wait for a thread under the loader lock: it cannot end there }
  begin
    BatchChannelClose;
    BeatChannelClose;
    EndWhenThreadLeft;
  end;
  TestGate('channels'); { TEST SEAM (v169cli168a): no listener is left from here on }
  FreeAndNil(GWriterDbs);
  FreeAndNil(GBeatLock);

end.
