unit DRagLint.LSP.Proxy;

{ v1.7 Task 1 -- the transparent LSP relay.

  drag-lint registers as the IDE's Pascal Code Insight LSP server, spawns
  DelphiLSP as a child process, and relays the protocol between the IDE and
  DelphiLSP. This unit is the RELAY ONLY. It moves bytes and understands
  nothing: no LSP framing, no JSON, no merging.

  WHY A RELAY AT ALL. The IDE's Code Insight manager is EXCLUSIVE -- one
  manager per language. Registering drag-lint the obvious way would trade away
  the actual compiler front end (generics, `with`, inline vars, the unsaved
  buffer) in exchange for a symbol index. Sitting in FRONT of DelphiLSP removes
  the either/or: DelphiLSP keeps answering everything it answers today, and
  drag-lint's index-derived facts are added on top later.

  WHY THE PARSING COMES LATER, IN ITS OWN TASK. Parsing is the first
  opportunity to corrupt a stream that currently cannot be corrupted. As long
  as this unit only copies bytes, byte-identity with a direct DelphiLSP
  connection is a property of the design rather than a property of the tests.
  Framing lands in Task 4 and merging in Task 6+, each behind the guards that
  prove byte-identity still holds.

  THE RULE THAT OUTRANKS EVERY FEATURE: FAIL OPEN. As a proxy, a drag-lint bug
  no longer costs drag-lint features -- it costs the owner Code Insight
  entirely, in an IDE they would then have to repair through the very dialogs
  that are misbehaving. So there is no "degraded but running" mode here: if the
  child cannot be spawned this process reports on stderr and EXITS NON-ZERO,
  rather than accepting requests it cannot answer. A client that gets a dead
  server retries and eventually tells the user; a client that gets a silent
  server waits forever. }

interface

uses
    Winapi.Windows
  , DRagLint.Core.ControlChannel { TControlChannel: the stand-down channel `stop-now` reaches (v165 LSP-B) }
  , DRagLint.LSP.Proxy.Facts { TProxyFactsOptions: type facts on save (2.2 LSPS8) }
  ;

type
  /// <summary>Resolves the index databases a merge handler queries when no
  /// --db was given.</summary>
  /// <returns>The database paths; empty when none resolves.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Proxy.pas), DRagLint.CLI.MakeConsumerDbResolver (DRagLint.CLI.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspDbResolver = reference to function: TArray<string>;

  /// <summary>Installs the lint preprocessing the merge's diagnostics need
  /// (C14): the CLI passes the same setup routine plain `lsp` runs at startup.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Proxy.pas), DRagLint.CLI.MakeLspLintSetup (DRagLint.CLI.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspLintSetup = reference to procedure;

  /// <summary>Scope guard factory for one lint: file + owning project DB -> guard (nil = nothing to restore).</summary>
  TLspProxyUnitScope = reference to function(const APath, AProjectDb: string): IInterface;

  /// <summary>Everything the relay needs to start. All fields are optional;
  /// a zeroed record resolves DelphiLSP from the installed Studio and relays
  /// stdio.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.LSP.Proxy.Merge.pas) ?, declaration (DRagLint.LSP.Proxy.pas) ?, DRagLint.CLI.RunCommand (DRagLint.CLI.pas), DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.Create (DRagLint.LSP.Proxy.Merge.pas) ?, DRagLint.LSP.Proxy.RunLspProxy (DRagLint.LSP.Proxy.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.LSP.Proxy, DRagLint.LSP.Proxy.Merge</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspProxyOptions = record
    /// <summary>Full path to the DelphiLSP executable to spawn. Empty means
    /// resolve it from the installed RAD Studio. The test harness sets this to
    /// a stub server so the relay can be proven without RAD Studio in the
    /// loop.</summary>
    DelphiLspExe: string;
    /// <summary>Which installed DelphiLSP to resolve when DelphiLspExe is empty:
    /// 32 selects `bin\DelphiLSP.exe` (the 32-bit server the IDE launches
    /// itself), anything else selects `bin64\DelphiLSP.exe`. The caller sets 64
    /// by default; the zero a Default() record carries also means 64. Ignored
    /// when DelphiLspExe is non-empty.</summary>
    DelphiLspBits: Integer;
    /// <summary>Extra command line passed through to the child, appended after
    /// the executable. DelphiLSP itself takes no arguments (it self-configures
    /// from the IDE-generated `&lt;Project&gt;.delphilsp.json`), so this exists
    /// for stub servers and future diagnostics only.</summary>
    ChildArgs: string;
    /// <summary>When non-empty, every framed LSP message is appended to this
    /// file with a direction tag, in addition to being relayed. Off by
    /// default.</summary>
    /// <remarks>
    /// EXISTS SO A LIVE IDE SESSION PRODUCES EVIDENCE RATHER THAN ANECDOTES.
    /// Registering this relay as the IDE's Pascal language server is the step
    /// where a drag-lint bug stops costing drag-lint features and starts
    /// costing all of Code Insight. The questions that decides -- what the IDE
    /// really sends as initializationOptions, how often it cancels, whether it
    /// restarts the server per project activation -- cannot be answered from
    /// outside the stream.
    /// <para>A trace failure must NEVER perturb the relay. Writes are wrapped
    /// and swallowed, and the bytes recorded are the ones already being
    /// forwarded rather than a re-encoding of them, so the relay stays
    /// byte-identical with tracing on.</para>
    /// </remarks>
    TraceFile: string;
    /// <summary>1.70: give DelphiLSP the settings of the open file's project (its
    /// `.delphilsp.json`, or made from its .dproj when that file is missing or older) while the client
    /// sends none, as RAD Studio does not for a registered server. The CLI sets it unless --no-project-settings is given; a
    /// zeroed record relays only.</summary>
    /// <remarks>The message is traced as `P&gt;S`, every decision as a `NOTE` line and on
    /// stderr. DelphiLSP's replies are relayed unchanged either way. See TProxySettingsFeed.</remarks>
    ProjectSettings: Boolean;
    /// <summary>--merge-diagnostics: append drag-lint's lint findings to
    /// DelphiLSP's publishDiagnostics. Off by default.</summary>
    MergeDiagnostics: Boolean;
    /// <summary>--merge-completion: union drag-lint's completion items into
    /// DelphiLSP's reply, keyed on (label, kind). Off by default.</summary>
    MergeCompletion: Boolean;
    /// <summary>--merge-hover: append drag-lint's hover facts to DelphiLSP's
    /// hover (after a '---' rule), or answer with them alone when DelphiLSP
    /// has none. The symbol is the one DelphiLSP's declaration link names; no single
    /// indexed symbol there appends nothing (1.71). Off by default.</summary>
    MergeHover: Boolean;
    /// <summary>--merge-definition: answer textDocument/definition with
    /// drag-lint's locations when DelphiLSP's reply is null or empty, and
    /// answer textDocument/references and workspace/symbol in the proxy when
    /// DelphiLSP does not advertise them (its initialize reply gains both
    /// providers). Off by default.</summary>
    MergeDefinition: Boolean;
    /// <summary>--merge-navigation: answer the type and call hierarchy,
    /// textDocument/typeDefinition, documentHighlight and foldingRange requests
    /// in the proxy for every one of those providers DelphiLSP does not advertise
    /// (its initialize reply gains the provider). A provider DelphiLSP advertises
    /// stays DelphiLSP's: its requests are forwarded. Off by default.</summary>
    MergeNavigation: Boolean;
    /// <summary>--merge-budget-ms: per-frame budget for a merge handler, in
    /// milliseconds. Over budget, DelphiLSP's bytes are forwarded untouched.
    /// The CLI sets LSP_MERGE_BUDGET_DEFAULT_MS when the flag is absent; a
    /// zeroed record means a zero budget.</summary>
    MergeBudgetMs: Integer;
    /// <summary>The index databases a merge handler queries (the CLI's --db
    /// list, unresolved). Read only when a Merge* option is on, and then only
    /// lazily, so the relay's startup path still opens no database.</summary>
    DbPaths: TArray<string>;
    /// <summary>Called at most once, lazily, when a merge handler first needs
    /// the index and DbPaths is empty: the CLI's consumer-DB resolution
    /// (manifest / project / library), so `--proxy` without `--db` finds the
    /// same indexes plain `lsp` does. nil means DbPaths is the whole list.</summary>
    /// <remarks>It must write only to stderr: stdout carries the JSON-RPC
    /// stream. Called on the merge worker thread.</remarks>
    ResolveDbs: TLspDbResolver;
    /// <summary>Called at most once, on the merge worker, before the merge's
    /// linter is created: the CLI's lint preprocessing setup
    /// (TAstParseCache.SetPreprocess + the per-file define resolver), the SAME
    /// routine the plain `lsp` startup branch calls, so merged findings are linted
    /// from the preprocessed text and not from the raw bytes (C14). nil = no
    /// preprocessing (raw parse).</summary>
    /// <remarks>Lazy, like ResolveDbs, so the relay's startup path still resolves
    /// and opens no database. It must write only to stderr.</remarks>
    PrepareLint: TLspLintSetup;
    /// <summary>2.3 LSPPROXYSRC23: per-file used-unit source for the merge lint. Called on the merge worker with the file and
    /// the project DB that owns it; the returned guard is held for the lint and restores the startup source on release.
    /// nil = every file lints with the startup source.</summary>
    LintUnitScope: TLspProxyUnitScope;
    /// <summary>--full-rules with --merge-diagnostics: after each subset lint the
    /// FULL rule set runs out of process and its finding set replaces the subset in
    /// the merged publish, as plain lsp --full-rules does. Off by default.</summary>
    FullRules: Boolean;
    /// <summary>v165 LSP-B: the maintenance control channel (`stop-now`) this proxy
    /// stands down on, already started by the caller; nil = no channel.</summary>
    /// <remarks>Not owned, like TLSPServer.ControlChannel: the CLI creates and frees
    /// it. When a stand-down is taken the proxy sends the client one
    /// LSP_STAND_DOWN_METHOD notification, completes the stand-down (the
    /// `exiting` reply), frees the channel itself and ends the process with exit
    /// code 0 -- the kill-on-close job then reaps DelphiLSP, and every store the
    /// merge engine opened closes with the process.</remarks>
    ControlChannel: TControlChannel;
    /// <summary>2.2 --typefacts-on-save: on every didSave the proxy asks its own DelphiLSP (hover, one request in flight)
    /// for the saved unit's doubtful sites and writes the answers to the type-facts sidecar. A zeroed record (FactsPath '')
    /// is off: nothing is constructed and every frame takes the shipped path.</summary>
    /// <remarks>See TProxyFactsCollector. A failure of the collection never costs the client a frame.</remarks>
    TypeFacts: TProxyFactsOptions;
  end;

const
  /// <summary>v165 LSP-B: the notification `lsp --proxy` sends its client right
  /// before it stands down on a `stop-now` request. A client that sees it treats
  /// the exit that follows as planned and does not respawn the server at once
  /// (the VS Code extension waits for the engine hold to end, or a quiet period).</summary>
  LSP_STAND_DOWN_METHOD = 'draglint/standDown';
  /// <summary>Default per-frame merge budget, in milliseconds.</summary>
  LSP_MERGE_BUDGET_DEFAULT_MS = 300;
  /// <summary>--delphi-lsp-bits value selecting the 32-bit `bin\DelphiLSP.exe`.</summary>
  LSP_BITS_32 = 32;
  /// <summary>--delphi-lsp-bits value (and the default) selecting `bin64\DelphiLSP.exe`.</summary>
  LSP_BITS_64 = 64;

/// <summary>Resolves the DelphiLSP executable to spawn.</summary>
/// <param name="AOverride">An explicit path; returned as-is when non-empty,
/// whether or not it exists, so that a bad --delphi-lsp reports the path the
/// caller actually asked for rather than a silently substituted default.</param>
/// <param name="ABits">32 resolves `bin\DelphiLSP.exe`; any other value
/// resolves `bin64\DelphiLSP.exe` (the default).</param>
/// <returns>Full path to `bin64\DelphiLSP.exe` (`bin\DelphiLSP.exe` for 32), or an empty string when no
/// installed Studio could be located.</returns>
/// <remarks>
/// The 64-bit binary is deliberate. The IDE currently launches the
/// 32-bit one (CodeInsightUse64BitBinary = False), so proxying also moves the
/// Pascal LSP to x64, which is the build that copes with a large project.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.TypeFacts.RunTypeFacts (DRagLint.CLI.TypeFacts.pas), DRagLint.CLI.VerifyEdit.ReadOptions (DRagLint.CLI.VerifyEdit.pas), DRagLint.CLI.VerifyIndex.ResolveSetup (DRagLint.CLI.VerifyIndex.pas), DRagLint.LSP.Proxy.RunLspProxy (DRagLint.LSP.Proxy.pas)</para>
/// <para>Calls: DRagLint.Core.StudioEnv.TStudioEnv.TryRoot, DRagLint.LSP.Proxy.StdErrLine, System.SysUtils.FileExists</para>
/// <para>Returns: ''; Root + '\' + Sub + '\DelphiLSP.exe'</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.StudioEnv.TStudioEnv.TryRoot"/>
/// <seealso cref="DRagLint.LSP.Proxy.StdErrLine"/>
/// <seealso cref="System.SysUtils.FileExists"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveDelphiLspPath(const AOverride: string; ABits: Integer = LSP_BITS_64): string;

/// <summary>Runs the transparent relay until the child exits or either stream
/// closes, then returns the child's exit code.</summary>
/// <param name="AOptions">Child selection; see TLspProxyOptions.</param>
/// <returns>The child's exit code on a normal relay; 0 when the client's
/// `shutdown` request passed through before the child ended, whatever the child
/// exited with (the non-zero code is reported on stderr); 3 when the child could
/// not be found or spawned (criterion 3), which is reported on stderr.</returns>
/// <exception cref="EThread"><!-- drag-lint:auto exc -->via System.Classes.TThread.WaitFor</exception>
/// <remarks>
/// PROXY-AV (1.52.3): DelphiLSP.exe exits 0xC0000005 or 1 in about a third of
/// sessions AFTER a correct shutdown/exit sequence. The LSP contract (exit 0
/// after shutdown) is the proxy's to keep toward its client, so that crash is
/// not relayed as the proxy's own exit code. A child that dies BEFORE a
/// shutdown still has its code relayed. Guard: DLT.Ps2507.ProxyShutdown (DLTester twin).
/// Blocking; call from the main thread. Writes NOTHING to stdout
/// except bytes received from the child -- anything else would land inside the
/// JSON-RPC stream and desynchronise the client.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: AProc, CloseHandle, CreatePipe, DRagLint.Core.JobObject.AssignToDragLintJob, DRagLint.Core.JobObject.CreateProcessOwnHandles, DRagLint.LSP.Proxy.Facts.FactsDrainMs, DRagLint.LSP.Proxy.Facts.LspIdentity, DRagLint.LSP.Proxy.Facts.TProxyFactsCollector.Create, DRagLint.LSP.Proxy.Facts.TProxyFactsCollector.Summary, DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.Answer (+30 more)</para>
/// <para>Returns: EXIT_SPAWN_FAILED; Integer(Code); 0</para>
/// <para>Complexity: 32 (cyclomatic, outer body), 273 lines (full implementation)</para>
/// <para>Pure</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.Core.JobObject.AssignToDragLintJob"/>
/// <seealso cref="DRagLint.Core.JobObject.CreateProcessOwnHandles"/>
/// <seealso cref="DRagLint.LSP.Proxy.Facts.FactsDrainMs"/>
/// <seealso cref="DRagLint.LSP.Proxy.Facts.LspIdentity"/>
/// <seealso cref="DRagLint.LSP.Proxy.Facts.TProxyFactsCollector.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunLspProxy(const AOptions: TLspProxyOptions): Integer;

/// <summary>True when RunLspProxy returned while one of its threads still ran: a merge job (a long references search, a lint), a pump, the watcher
/// of the control channel.</summary>
/// <returns>False when all of them had ended.</returns>
/// <remarks>Then the process has to end without the finalization of its units: the thread still uses them.</remarks>
function LspProxyJobStillRuns: Boolean;

implementation

uses
    System.SysUtils
  , System.Classes
  , System.SyncObjs { TEvent: the stand-down watcher's quit signal (v165 LSP-B) }
  , System.JSON
  , DRagLint.Core.JobObject
  , DRagLint.Core.ThreadEnd { CallOffAndWait }
  , DRagLint.Core.StudioEnv { TStudioEnv: the ONLY source of a RAD Studio path }
  , DRagLint.LSP.TypeFacts { TextHash: the settings key of a stored fact }
  , DRagLint.LSP.Proxy.MakeSettings { MakeProjectSettings }
  , DRagLint.LSP.Proxy.Settings { TProxySettingsFeed: the project settings DelphiLSP gets from us }
  , DRagLint.LSP.Proxy.Merge { TFrameInterceptor, TProxyMergeEngine -- implementation-only: Merge's interface uses this unit }  // dl:ok circular-uses@5b36 -- implementation-only cycle forced by the P0 contract: Merge's interface takes TLspProxyOptions from this unit, this unit installs TProxyMergeEngine from Merge's implementation uses; it compiles
  ;

var
  { Merge plan P0: the frame interceptor. nil -- the default, and the state of
    every proxy started without a --merge-* flag -- is the shipped relay,
    byte-identical by construction because DrainFramed then takes the exact
    pre-P0 path. Assigned once by RunLspProxy before any pump starts, never
    cleared, so the pumps read it without a lock. }
  GInterceptor: TFrameInterceptor = nil;
  { 2.16: with a merge on, the proxy's own findings go through the engine, which attaches drag-lint's; True = sent }
  GPublisher  : TFunc<string, Boolean> = nil;
  { Merge plan A5: the C>S answerer. nil unless --merge-definition or --merge-navigation. A frame it
    takes (True) is answered by the merge engine and NOT forwarded. Assigned
    with GInterceptor, never cleared. }
  GAnswerer: TFrameAnswerer = nil;
  { 1.52.2 HOVER: called on the S>C pump under GClientLock right before an
    intercepted frame is written (TProxyMergeEngine.FinishServerFrame), so a
    publishDiagnostics composed before a lint ended is recomposed. Assigned
    with GInterceptor, never cleared. }
  GFinisher: TFrameFinisher = nil;
  { 1.70: nil without AOptions.ProjectSettings. Assigned once by RunLspProxy before the pumps
    start; used on the C>S pump only. Not freed while a pump may be inside it, like the merge engine. }
  GSettingsFeed: TProxySettingsFeed = nil;
  { 2.2 LSPS8: nil unless AOptions.TypeFacts is set. Assigned once by RunLspProxy before the pumps start, never freed
    (the pumps are unjoined daemons). }
  GFacts: TProxyFactsCollector = nil;
  { 2.2 LSPS8: serialises whole-frame writes to DelphiLSP's stdin while GFacts is set: the C>S pump and the facts worker
    both write there. GChildOpen goes False (under it) right before the C>S pump closes the pipe. }
  GChildLock: TRTLCriticalSection;
  GChildOpen: Boolean = True;
  { how long the C>S pump lets an unfinished save finish at the client's EOF }
  GFactsDrainMs: Cardinal = 0;
  { Test seam (DRAGLINT_MERGE_TEST_SC_WRITE_DELAY_MS): widens the S>C window
    between the interceptor's answer and the write, where the publish race
    lived. 0 outside the guards. }
  GTestScWriteDelayMs: Integer = 0;
  { PROXY-AV: set once by the C>S pump when the client's `shutdown` request
    has been seen (before it is forwarded, so it is set before the child can
    act on it); read by RunLspProxy after the child's stdout closed. Reset per
    RunLspProxy call.
    Thread-safety: the C>S pump thread writes it, the main thread reads and resets it with no
    lock, so EVERY access goes through TInterlocked (Exchange to write / reset, CompareExchange(x, 0, 0)
    to read -- a full-barrier atomic read); never read or assign it plainly. 0 = not seen, 1 = seen. }
  GShutdownSeen: Integer = 0;
  GClientEnded: Integer = 0;        { 1 = the client closed its end; set and read by the pump that reads it, atomic as GShutdownSeen }
  GJobStillRuns: Boolean = False;   { LspProxyJobStillRuns }
  { Serialises whole-frame writes to the client while an interceptor is set:
    the S>C pump and the merge worker (a proxy-answered request) both write
    there. Unused on the plain relay. }
  GClientLock: TRTLCriticalSection;
  { v165 LSP-B: set by RunLspProxy when a control channel is armed. The stand-down
    watcher then writes a whole frame to the client from its own thread, so the
    plain relay's S>C writes take GClientLock too (they need not otherwise). The
    bytes forwarded do not change, only who may write between two frames. }
  GLockClientWrites: Boolean = False;

const
  { The relay copies whatever a single ReadFile hands it. The size is a
    throughput knob and nothing more: a partial read is normal on a pipe and is
    forwarded as-is, because the byte STREAM is what must match, not the
    chunking of it. }
  PUMP_BUFFER_BYTES = 64 * 1024;

  { The Studio root and the registry key that names it moved to
    DRagLint.Core.StudioEnv, which is now the only place either is written. It
    stays pinned to 37.0 (Delphi 13 Florence) -- the one Studio this product
    supports, and the same root drag-lint-switch writes to. }

  EXIT_SPAWN_FAILED = 3;

  { How long to wait for a child that has already closed stdout to actually
    exit. It is a courtesy, not a contract: whatever is still running after it
    is terminated, because the relay has nothing left to relay. }
  CHILD_REAP_TIMEOUT_MS = 5000;
  { So long DelphiLSP may go on after the client has closed its end; what it still answers is relayed. One that has not ended then is ended: the
    proxy waited for it without a limit until 2.14. }
  SERVER_END_AFTER_SHUTDOWN_MS = 30 * 1000;
  SERVER_END_MS                = 120 * 1000;
  PUMP_END_TIMEOUT_MS = 2000;    { a pump that has not ended then is left, and the process ends without its finalization }
  ERR_PUMP_QUIET_MS = 50;        { what the child wrote to stderr at its end is still relayed }
  WATCHER_END_TIMEOUT_MS = 10000; { a stand-down it has taken ends the process sooner }
  LANES_STOP_TIMEOUT_MS = 500;    { after WaitForAnswers: a job that still runs then is a lint or a search nobody waits for }

type
  { A one-way byte pump. Two of these run as threads (client->child and the
    child's stderr->ours) while the main thread pumps child->client; the main
    thread is the one that must observe EOF, because that is what ends the
    session.

    EOF IS PART OF THE PROTOCOL, which is what the flags are for. When the
    client closes its end, the child must be TOLD -- by closing the write end
    of its stdin -- or it sits waiting for a request that is never coming, its
    stdout never closes, and the main pump blocks on a session both other
    parties consider finished. Relaying the bytes but not the end-of-stream is
    a deadlock that looks exactly like a hung language server.

    Once the child's stdout closes there is nothing left to relay. 2.15: both
    are then waited for, with a limit (EndPump); a ReadFile on the client's
    stdin is called off. Until 2.14 the end of the process ended them, and one
    that took a step between the end of the RTL and the end of the process
    crashed. }
  TPumpThread = class(TThread)
  private
    FSrc     : THandle;
    FDst     : THandle;
    FCloseSrc: Boolean;
    FCloseDst: Boolean;
    FFramed  : Boolean;
    FDir     : string ;
    FServer  : THandle;
    procedure WaitForServerEnd;
  protected
    procedure Execute; override;
  public
    constructor Create(ASrc, ADst: THandle; ACloseSrc, ACloseDst, AFramed: Boolean;
      const ADir: string = ''; AServer: THandle = 0);
  end;

{ Copies bytes from ASrc to ADst until either end closes. Returns when the
  source reports EOF (ReadFile succeeds with 0 bytes, or fails with
  ERROR_BROKEN_PIPE) or the destination stops accepting.

  A partial WriteFile is retried on the remainder rather than treated as done.
  This is the one place a "transparent" relay silently loses data if written
  the obvious way, and the loss would look like a truncated LSP message -- i.e.
  like DelphiLSP misbehaving, not like the proxy. }
procedure PumpBytes(ASrc, ADst: THandle);
var
  Buf     : array[0..PUMP_BUFFER_BYTES - 1] of Byte;
  Got     : DWORD;
  Written : DWORD;
  Offset  : DWORD;
begin
  if (ASrc = 0) or (ASrc = INVALID_HANDLE_VALUE) then Exit;
  if (ADst = 0) or (ADst = INVALID_HANDLE_VALUE) then Exit;
  while True do
  begin
    Got:= 0;
    if not ReadFile(ASrc, Buf, SizeOf(Buf), Got, nil) then Break; { closed }
    if Got = 0 then Break;                                        { EOF }
    Offset:= 0;
    while Offset < Got do
    begin
      Written:= 0;
      if not WriteFile(ADst, Buf[Offset], Got - Offset, Written, nil) then Exit;
      if Written = 0 then Exit;
      Inc(Offset, Written);
    end;
  end;
end;

{ ---- v1.7 Task 4: framing, still transparent -------------------------------

  The merge handlers of Tasks 6+ need whole JSON-RPC messages, so the relay has
  to learn where a message starts and ends. This is that step and ONLY that
  step: the bytes forwarded are still exactly the bytes received, in the same
  order. What changes is the CHUNKING -- a message is handed on complete rather
  than in whatever pieces a pipe read produced.

  The whole design constraint here is that a framer must never become a filter.
  Three ways that could happen, and what prevents each:

  * Bytes that are not part of any message must still be forwarded. A server
    that logs a line to stdout, or a preamble like the test stub's, would
    otherwise vanish -- and it would vanish SILENTLY, which is the worst
    possible way for a relay to fail. Anything before a header is passed
    straight through.
  * A malformed or unparseable header must not stall the stream. It is
    forwarded and the framer moves on, rather than waiting forever for a body
    whose length it never understood.
  * Whatever remains buffered at EOF is flushed. A partial message is still
    the client's data; dropping it would turn a truncated reply into no reply.

  The only bytes ever held back are those of a message that has genuinely not
  arrived in full yet, plus at most the 14 trailing bytes that could be the
  beginning of a "Content-Length:" header. }

const
  LSP_HEADER = 'Content-Length:';
  { The blank line that ends a header block; HeaderEnd points at its CR. }
  CRLF_CRLF = #13#10#13#10;

{ Writes ACount bytes from ABuf. Returns False if the destination closed. }
function WriteAll(ADst: THandle; const ABuf: TBytes; AStart, ACount: Integer): Boolean;
var
  Sent  : DWORD;
  Offset: Integer;
begin
  Result:= True;
  Offset:= 0;
  while Offset < ACount do
  begin
    Sent:= 0;
    if not WriteFile(ADst, ABuf[AStart + Offset], DWORD(ACount - Offset), Sent, nil) then Exit(False);
    if Sent = 0 then Exit(False);
    Inc(Offset, Integer(Sent));
  end;
end;

{ Case-insensitive search for the header literal, from AFrom. -1 when absent. }
function IndexOfHeader(const ABuf: TBytes; ALen, AFrom: Integer): Integer;
var
  I, J: Integer;
  Ok  : Boolean;
begin
  for I:= AFrom to ALen - Length(LSP_HEADER) do
  begin
    Ok:= True;
    for J:= 1 to Length(LSP_HEADER) do
      if UpCase(AnsiChar(ABuf[I + J - 1])) <> UpCase(AnsiChar(LSP_HEADER[J])) then
      begin
        Ok:= False;
        Break;
      end;
    if Ok then Exit(I);
  end;
  Result:= -1;
end;

{ How many trailing bytes could still turn into a header once more arrives.
  Without this the framer would forward "Content-Len" as junk and then fail to
  recognise the header when the rest of it showed up in the next read. }
function TrailingHeaderPrefix(const ABuf: TBytes; ALen: Integer): Integer;
var
  N, I: Integer;
  Ok  : Boolean;
begin
  for N:= Length(LSP_HEADER) - 1 downto 1 do
  begin
    if N > ALen then Continue;
    Ok:= True;
    for I:= 1 to N do
      if UpCase(AnsiChar(ABuf[ALen - N + I - 1])) <> UpCase(AnsiChar(LSP_HEADER[I])) then
      begin
        Ok:= False;
        Break;
      end;
    if Ok then Exit(N);
  end;
  Result:= 0;
end;

{ Offset of the CR LF CR LF that ends the header block, or -1. }
function FindHeaderEnd(const ABuf: TBytes; ALen, AFrom: Integer): Integer;
var
  I: Integer;
begin
  for I:= AFrom to ALen - 4 do
    if (ABuf[I] = 13) and (ABuf[I + 1] = 10) and (ABuf[I + 2] = 13) and (ABuf[I + 3] = 10) then Exit(I);
  Result:= -1;
end;

{ The Content-Length value from a header block known to start at 0, or -1 when
  it cannot be read as a non-negative integer. }
function ParseContentLength(const ABuf: TBytes; AHeaderEnd: Integer): Integer;
var
  I  : Integer;
  Val: Int64;
  Any: Boolean;
begin
  I:= Length(LSP_HEADER);
  while (I < AHeaderEnd) and ((ABuf[I] = 32) or (ABuf[I] = 9)) do Inc(I);
  Val:= 0;
  Any:= False;
  while (I < AHeaderEnd) and (ABuf[I] >= Ord('0')) and (ABuf[I] <= Ord('9')) do
  begin
    Val:= Val * 10 + (ABuf[I] - Ord('0'));
    if Val > MaxInt then Exit(-1);
    Any:= True;
    Inc(I);
  end;
  if not Any then Exit(-1);
  Result:= Integer(Val);
end;

{ Forwards every complete message (and every non-message byte) currently in
  ABuf, and compacts what is left to the front. Returns False if the
  destination closed. ALen is updated to the number of bytes still held. }
var
  GTracePath: string              = '';
  GTraceLock: TRTLCriticalSection;

{ Appends one framed message to the trace, verbatim. NEVER raises: a diagnostic
  that can take the session down is worse than no diagnostic, and this one is
  armed precisely when someone is registering the relay in a live IDE. }
procedure TraceFrame(const ADir: string; const ABuf: TBytes; ACount: Integer);
var
  FS : TFileStream;
  Hdr: TBytes     ;
begin
  if (GTracePath = '') or (ACount <= 0) then Exit;
  EnterCriticalSection(GTraceLock);
  try
    try
      FS:= if FileExists(GTracePath) then TFileStream.Create(GTracePath, fmOpenWrite or fmShareDenyNone) else TFileStream.Create(GTracePath, fmCreate or fmShareDenyNone);
      try
        FS.Seek(0, soEnd);
        Hdr:= TEncoding.ASCII.GetBytes(Format('%s===== %s %d bytes =====%s',
                                              [sLineBreak, ADir, ACount, sLineBreak]));
        FS.WriteBuffer(Hdr[0], Length(Hdr));
        FS.WriteBuffer(ABuf[0], ACount);
      finally
        FS.Free;
      end;
    except
      { swallowed on purpose -- see the header }
    end;
  finally
    LeaveCriticalSection(GTraceLock);
  end;
end;

{ Merge plan P0: forwards one complete frame through GInterceptor. FAIL OPEN:
  an interceptor that answers False or raises gets the original bytes
  forwarded; True forwards AReplacement instead. True with an EMPTY replacement
  is a decline, not a swallow: the original is forwarded, so a handler that
  leaves the buffer unset on one branch cannot drop a frame (fix round 1).
  Either way the trace records exactly the bytes written. }
function ForwardIntercepted(ADst: THandle; const ABuf: TBytes; ATotal: Integer;
  const ADir: string): Boolean;
var
  Dir   : TMergeDirection;
  Repl  : TBytes;
  Use   : Boolean;
  Traced: Boolean;
  LBuf  : TBytes;
  Fin   : TBytes;
begin
  Dir:= if ADir = 'C>S' then mdClientToServer else mdServerToClient;
  { A5: a C>S request the merge engine answers itself is consumed here; the
    engine has committed to exactly one reply. Any exception: forwarded.
    Group-4 P2: the C>P frame is traced from the answerer's commit callback,
    i.e. before the reply can be written (inline, or by the worker) and traced
    as P>C; the trace after the call only covers an answerer that never
    called back. }
  if (Dir = mdClientToServer) and Assigned(GAnswerer) then
  begin
    Traced:= False;
    LBuf  := ABuf;
    try
      Use:= GAnswerer(ABuf, ATotal,
        procedure
        begin
          TraceFrame('C>P', LBuf, ATotal);
          Traced:= True;
        end);
    except  // dl:ok bare-except@67c3 -- fail-open by design: any merge exception forwards the original frame
      Use:= False;
    end;
    if Use then
    begin
      if not Traced then TraceFrame('C>P', ABuf, ATotal);
      Exit(True);
    end;
  end;
  Repl:= nil;
  try
    Use:= GInterceptor(Dir, ABuf, ATotal, Repl);
  except  // dl:ok bare-except@67c3 -- fail-open by design: any merge exception forwards the original frame
    Use:= False;   { swallowed on purpose: a merge bug must not cost the session }
  end;
  if Dir = mdServerToClient then
  begin
    if GTestScWriteDelayMs > 0 then Sleep(GTestScWriteDelayMs);
    EnterCriticalSection(GClientLock);
  end;
  try
    if (Dir = mdServerToClient) and Assigned(GFinisher) then
    begin
      Fin:= GFinisher();   { never raises: the closure RunLspProxy assigns catches }
      if Length(Fin) > 0 then
      begin
        Repl:= Fin;
        Use := True;
      end;
    end;
    if Use and (Length(Repl) > 0) then
    begin
      TraceFrame(ADir, Repl, Length(Repl));
      Result:= WriteAll(ADst, Repl, 0, Length(Repl));
    end
    else
    begin
      TraceFrame(ADir, ABuf, ATotal);
      Result:= WriteAll(ADst, ABuf, 0, ATotal);
    end;
  finally
    if Dir = mdServerToClient then LeaveCriticalSection(GClientLock);
  end;
end;

{ Merge plan A5: the merge engine's way to the client -- one whole frame,
  written under GClientLock so it never lands inside a DelphiLSP frame, and
  traced as 'P>C'. Called on the merge worker (or the C>S pump). }
function WriteToClient(const AFrame: TBytes): Boolean;
begin
  EnterCriticalSection(GClientLock);
  try
    TraceFrame('P>C', AFrame, Length(AFrame));
    Result:= WriteAll(GetStdHandle(STD_OUTPUT_HANDLE), AFrame, 0, Length(AFrame));
  finally
    LeaveCriticalSection(GClientLock);
  end;
end;

{ 2.2 LSPS8: a write to DelphiLSP's stdin while the facts collector may write too: whole writes, one at a time,
  and none once the C>S pump has closed the pipe (the handle number could be reused). }
function WriteToChild(ADst: THandle; const ABuf: TBytes; AStart, ACount: Integer): Boolean;
begin
  EnterCriticalSection(GChildLock);
  try
    Result:= GChildOpen and WriteAll(ADst, ABuf, AStart, ACount);
  finally
    LeaveCriticalSection(GChildLock);
  end;
end;

{ A5 fix M1: a pass-through write (bytes outside a whole frame) on the S>C
  side takes GClientLock too while an interceptor is set, so a proxy-answered
  reply can never land inside them. The plain relay (no interceptor) and the
  C>S side write directly, as before. }
function WritePassThrough(ADst: THandle; const ABuf: TBytes; ACount: Integer; const ADir: string): Boolean;
begin
  if (ADir = 'C>S') and Assigned(GFacts) then Exit(WriteToChild(ADst, ABuf, 0, ACount));
  if not (Assigned(GInterceptor) or GLockClientWrites) or (ADir = 'C>S') then Exit(WriteAll(ADst, ABuf, 0, ACount));
  EnterCriticalSection(GClientLock);
  try
    Result:= WriteAll(ADst, ABuf, 0, ACount);
  finally
    LeaveCriticalSection(GClientLock);
  end;
end;

{ PROXY-AV: True when the frame body ABuf[AStart..AStart+ALen) is a JSON-RPC
  request whose top-level method is `shutdown`. Read-only. The byte scan for
  "shutdown" keeps every other frame (didOpen/didChange carry whole files) off
  the JSON parser; the parse then rejects the word inside a document text. }
function IsShutdownRequest(const ABuf: TBytes; AStart, ALen: Integer): Boolean;
const
  NEEDLE: array[0..9] of Byte = (34, 115, 104, 117, 116, 100, 111, 119, 110, 34);  { "shutdown" }
var
  I, J  : Integer;
  Hit   : Boolean;
  Json  : TJSONValue;
  Method: string;
begin
  Result:= False;
  Hit   := False;
  for I:= AStart to AStart + ALen - Length(NEEDLE) do
  begin
    J:= 0;
    while (J < Length(NEEDLE)) and (ABuf[I + J] = NEEDLE[J]) do Inc(J);
    if J = Length(NEEDLE) then
    begin
      Hit:= True;
      Break;
    end;
  end;
  if not Hit then Exit;
  { ALength of this overload is the END offset, not a count (System.JSON:
    the parse succeeds only when it stops exactly at ALength). }
  Json:= TJSONObject.ParseJSONValue(ABuf, AStart, AStart + ALen);
  try
    Result:= (Json is TJSONObject) and TJSONObject(Json).TryGetValue<string>('method', Method) and
             (Method = 'shutdown');
  finally
    Json.Free;
  end;
end;

procedure StdErrLine(const AText: string); forward;

{ 1.70: writes the project settings DelphiLSP needs for this client message, before it. FAIL OPEN:
  an exception costs the settings, never the message. Runs on the C>S pump, the only writer to
  DelphiLSP. Returns False only when DelphiLSP closed its end. }
function FeedSettings(ADst: THandle; const ABuf: TBytes; ATotal: Integer): Boolean;
var
  Frame: TBytes;
  Line : TBytes;
  Note : string;
begin
  Result:= True;
  if GSettingsFeed = nil then Exit;
  Frame:= nil;
  try
    Frame:= GSettingsFeed.Observe(ABuf, ATotal, Note);
  except
    on E: Exception do Note:= 'drag-lint lsp --proxy: project settings not sent (' + E.ClassName + ': ' + E.Message + ').';
  end;
  { the user sees no stderr }
  for var Told in GSettingsFeed.ForClient do
    if not (Assigned(GPublisher) and GPublisher(Told)) then WriteToClient(BuildFrame(TEncoding.UTF8.GetBytes(Told)));
  if Note <> '' then
  begin
    StdErrLine(Note);
    Line:= TEncoding.UTF8.GetBytes(Note);
    TraceFrame('NOTE', Line, Length(Line));
  end;
  if Length(Frame) = 0 then Exit;
  TraceFrame('P>S', Frame, Length(Frame));
  Result:= WriteAll(ADst, Frame, 0, Length(Frame));
end;

{ The settings DelphiLSP has for a saved file, as a hash (the typefacts sidecar's key part); '' when the proxy
  feeds none or none is usable. Runs on the C>S pump, the only thread GSettingsFeed allows. }
function SettingsHashFor(const AFile: string): string;
var
  Why: string;
  Cfg: TProxyProjectConfig;
begin
  Result:= '';
  if GSettingsFeed = nil then Exit;
  try
    Cfg:= GSettingsFeed.ConfigFor(AFile, Why);
    if (Cfg <> nil) and (Cfg.Settings <> '') then Result:= TextHash(Cfg.Settings);
  except
    on Exception do Result:= '';
  end;
end;

{ 2.2 LSPS8: after a client frame was forwarded, a didSave queues its unit for the type-facts worker. Cheap for
  every other frame (one byte scan). }
procedure ObserveSave(const ABuf: TBytes; AStart, ALen: Integer);
begin
  GFacts.Saved(ABuf, AStart, ALen,
    function(AFile: string): string
    begin
      Result:= SettingsHashFor(AFile);
    end);
end;
{ The traced write of one complete frame: through the interceptor when one is set, else the plain relay. }
function ForwardFrame(ADst: THandle; const ABuf: TBytes; ATotal: Integer; const ADir: string): Boolean;
begin
  if (ADir = 'C>S') and not FeedSettings(ADst, ABuf, ATotal) then Exit(False);
  { Traced HERE, on the complete frame, and BEFORE the write -- the recorded
    bytes are exactly the bytes forwarded. With no interceptor this is the
    shipped relay path, unchanged. }
  if Assigned(GInterceptor) then
    Result:= ForwardIntercepted(ADst, ABuf, ATotal, ADir)
  else
  begin
    TraceFrame(ADir, ABuf, ATotal);
    { v165 LSP-B: = WriteAll, locked only while a stand-down watcher may write }
    Result:= WritePassThrough(ADst, ABuf, ATotal, ADir);
  end;
end;

function DrainFramed(ADst: THandle; var ABuf: TBytes; var ALen: Integer;
  const ADir: string): Boolean;
var
  Idx      : Integer;
  HeaderEnd: Integer;
  BodyLen  : Integer;
  Total    : Integer;
  Keep     : Integer;
  Emit     : Integer;

  procedure Consume(ACount: Integer);
  begin
    if ACount >= ALen then ALen:= 0
    else
    begin
      Move(ABuf[ACount], ABuf[0], ALen - ACount);
      Dec(ALen, ACount);
    end;
  end;

begin
  Result:= True;
  while ALen > 0 do
  begin
    Idx:= IndexOfHeader(ABuf, ALen, 0);

    if Idx < 0 then
    begin
      { No header in sight. Everything here is pass-through, except a tail that
        might yet become one. }
      Keep:= TrailingHeaderPrefix(ABuf, ALen);
      Emit:= ALen - Keep;
      if Emit <= 0 then Exit;
      if not WritePassThrough(ADst, ABuf, Emit, ADir) then Exit(False);
      Consume(Emit);
      Exit;
    end;

    if Idx > 0 then
    begin
      { Junk before the header: forward it now, unchanged, and re-examine. }
      if not WritePassThrough(ADst, ABuf, Idx, ADir) then Exit(False);
      Consume(Idx);
      Continue;
    end;

    HeaderEnd:= FindHeaderEnd(ABuf, ALen, 0);
    if HeaderEnd < 0 then Exit;   { header still arriving }

    BodyLen:= ParseContentLength(ABuf, HeaderEnd);
    if BodyLen < 0 then
    begin
      { A header we cannot read. Forward it and carry on rather than wait for a
        body whose length is unknown -- stalling here would hang the session on
        a malformed message we were never going to interpret anyway. }
      if not WritePassThrough(ADst, ABuf, HeaderEnd + Length(CRLF_CRLF), ADir) then Exit(False);
      Consume(HeaderEnd + Length(CRLF_CRLF));
      Continue;
    end;

    Total:= HeaderEnd + 4 + BodyLen;
    if ALen < Total then Exit;    { body still arriving }

    { PROXY-AV: observed, never altered -- set BEFORE the frame is forwarded. }
    if (ADir = 'C>S') and (TInterlocked.CompareExchange(GShutdownSeen, 0, 0) = 0) and
       IsShutdownRequest(ABuf, HeaderEnd + Length(CRLF_CRLF), BodyLen) then
      TInterlocked.Exchange(GShutdownSeen, 1);

    { 2.2 LSPS8: a reply to a request of the type-facts collector is its own, never the client's. }
    if (ADir = 'S>C') and Assigned(GFacts) and GFacts.TakeReply(ABuf, HeaderEnd + Length(CRLF_CRLF), BodyLen) then
    begin
      Consume(Total);
      Continue;
    end;

    if (ADir = 'C>S') and Assigned(GFacts) then
    begin
      { the facts worker writes to the same pipe: one whole frame at a time }
      EnterCriticalSection(GChildLock);
      try
        if not ForwardFrame(ADst, ABuf, Total, ADir) then Exit(False);
      finally
        LeaveCriticalSection(GChildLock);
      end;
      ObserveSave(ABuf, HeaderEnd + Length(CRLF_CRLF), BodyLen);
    end
    else if not ForwardFrame(ADst, ABuf, Total, ADir) then Exit(False);
    Consume(Total);
  end;
end;

{ As PumpBytes, but hands on whole LSP messages. See the Task 4 note above for
  why every byte still reaches the far end regardless of framing. }
procedure PumpFramed(ASrc, ADst: THandle; const ADir: string);
var
  Chunk: array[0..PUMP_BUFFER_BYTES - 1] of Byte;
  Acc  : TBytes;
  Len  : Integer;
  Got  : DWORD;
begin
  if (ASrc = 0) or (ASrc = INVALID_HANDLE_VALUE) then Exit;
  if (ADst = 0) or (ADst = INVALID_HANDLE_VALUE) then Exit;
  SetLength(Acc, PUMP_BUFFER_BYTES * 2);
  Len:= 0;
  while True do
  begin
    Got:= 0;
    if not ReadFile(ASrc, Chunk, SizeOf(Chunk), Got, nil) then Break;
    if Got = 0 then Break;
    if Len + Integer(Got) > Length(Acc) then SetLength(Acc, (Len + Integer(Got)) * 2);
    Move(Chunk[0], Acc[Len], Got);
    Inc(Len, Integer(Got));
    if not DrainFramed(ADst, Acc, Len, ADir) then Exit;
  end;
  { EOF. Whatever is still buffered is an incomplete message -- forward it
    anyway. It is the client's data, and a silently swallowed tail is
    indistinguishable from a server that stopped talking. }
  if Len > 0 then WritePassThrough(ADst, Acc, Len, ADir);
  if ADir = 'C>S' then TInterlocked.Exchange(GClientEnded, 1);
end;

constructor TPumpThread.Create(ASrc, ADst: THandle; ACloseSrc, ACloseDst, AFramed: Boolean;
  const ADir: string = ''; AServer: THandle = 0);
begin
  FServer  := AServer;
  FDir     := ADir;
  FSrc     := ASrc;
  FDst     := ADst;
  FCloseSrc:= ACloseSrc;
  FCloseDst:= ACloseDst;
  FFramed  := AFramed;
  FreeOnTerminate:= False; { RunLspProxy waits for it }
  inherited Create(False);
end;

{ The client is gone and DelphiLSP's stdin is closed: it ends by itself, or it is ended. The main thread then reads the end of its stdout. }
procedure TPumpThread.WaitForServerEnd;
begin
  var Limit: Cardinal:= if TInterlocked.CompareExchange(GShutdownSeen, 0, 0) <> 0 then SERVER_END_AFTER_SHUTDOWN_MS else SERVER_END_MS;
  if WaitForSingleObject(FServer, Limit) <> WAIT_TIMEOUT then Exit;
  StdErrLine(Format('drag-lint lsp --proxy: DelphiLSP did not end within %d s after the client had closed the session; it is ended.', [Limit div 1000]));
  TerminateProcess(FServer, 0);
end;

procedure TPumpThread.Execute;
begin
  try
    try
      if FFramed then PumpFramed(FSrc, FDst, FDir) else PumpBytes(FSrc, FDst);
    finally
      { Owned handles are closed HERE rather than by the caller, because the caller
        cannot know when this thread stopped touching them. The destination close
        is what forwards end-of-stream to the child -- on an exception too. }
      { 2.2 LSPS8: a save still being asked about finishes (bounded) before DelphiLSP's stdin closes; after this
        no frame of the facts worker is written, whatever the handle is reused for. }
      if (FDir = 'C>S') and Assigned(GFacts) then
      begin
        GFacts.WaitIdle(GFactsDrainMs);
        EnterCriticalSection(GChildLock);
        try
          GChildOpen:= False;
        finally
          LeaveCriticalSection(GChildLock);
        end;
        GFacts.Detach;
      end;
      if FCloseDst and (FDst <> 0) then CloseHandle(FDst);
      if FCloseSrc and (FSrc <> 0) then CloseHandle(FSrc);
    end;
    if (FServer <> 0) and (TInterlocked.CompareExchange(GClientEnded, 0, 0) <> 0) then WaitForServerEnd;
  except
    { a TThread swallows what escapes Execute: say it, or the pump just goes quiet }
    on E: Exception do StdErrLine('drag-lint proxy: pump stopped: ' + E.ClassName + ': ' + E.Message);
  end;
end;

{ Waits for a pump that has nothing to relay any more. True = it has ended and is freed. }
function EndPump(var APump: TPumpThread; AQuietMs: Cardinal): Boolean;
begin
  APump.Terminate; { one that has not taken its first step never enters Execute }
  Result:= CallOffAndWait(APump.Handle, AQuietMs, PUMP_END_TIMEOUT_MS);
  if Result then FreeAndNil(APump);
end;

{ Writes a diagnostic line to the real stderr handle.

  Not Writeln(ErrOutput): this process may be started by a client that gave it
  no console, and the point of these messages is that they survive to whatever
  the client logs. WriteFile on the handle does that and cannot accidentally
  land on stdout. }
procedure StdErrLine(const AText: string);
var
  H  : THandle;
  Raw: RawByteString;
  N  : DWORD;
begin
  H:= GetStdHandle(STD_ERROR_HANDLE);
  if (H = 0) or (H = INVALID_HANDLE_VALUE) then Exit;
  Raw:= RawByteString(AnsiString(AText + sLineBreak));
  if Raw = '' then Exit;
  N:= 0;
  WriteFile(H, Raw[1], Length(Raw), N, nil);
end;

function ResolveDelphiLspPath(const AOverride: string; ABits: Integer): string;
var
  Root: string;
  Diag: string;
  Sub : string;
begin
  if AOverride <> '' then Exit(AOverride);

  { TryRoot, not Root: this function owns its failure mode. The proxy answers a
    missing Studio with EXIT_SPAWN_FAILED and a printed reason, and an
    unhandled exception here would replace that with a stack-trace line on a
    stream the IDE is reading as JSON-RPC. The diagnostic names every source
    that was tried, so a wrong-Studio DelphiLSP is never presented silently as
    the configured one. }
  if not TStudioEnv.TryRoot(Root, Diag) then
  begin
    StdErrLine('drag-lint lsp --proxy: ' + Diag);
    Exit('');
  end;

  Sub:= if ABits = LSP_BITS_32 then 'bin' else 'bin64';
  Result:= Root + '\' + Sub + '\DelphiLSP.exe';
  if not FileExists(Result) then
  begin
    StdErrLine('drag-lint lsp --proxy: no ' + Sub + '\DelphiLSP.exe under the ' +
               'resolved RAD Studio root ' + Root + '.');
    Result:= '';
  end;
end;

{ v165 LSP-B: the whole LSP_STAND_DOWN_METHOD notification frame, header included. }
function StandDownFrame: TBytes;
var
  Body: TBytes;
begin
  Body  := TEncoding.UTF8.GetBytes('{"jsonrpc":"2.0","method":"' + LSP_STAND_DOWN_METHOD + '","params":{"reason":"stop-now"}}');
  Result:= TEncoding.ASCII.GetBytes('Content-Length: ' + IntToStr(Length(Body)) + #13#10#13#10) + Body;
end;

{ v165 LSP-B: waits for a stand-down on ACtl (or AQuit, the end of the session). Taking
  one commits the process to exiting: the client is told (LSP_STAND_DOWN_METHOD), the
  stand-down is completed and the channel freed -- which waits for the `exiting`
  reply -- and the process ends with 0. Nothing is closed by hand: the merge engine is
  never freed (its daemons may be inside it) and the job reaps DelphiLSP, so process
  exit IS the store close, as in warm-rule-cache. The main thread is still blocked in
  the S>C pump then (DelphiLSP is alive), so the CLI never frees ACtl beside us. }
function StartStandDownWatcher(ACtl: TControlChannel; AQuit: THandle): TThread;
begin
  Result:= TThread.CreateAnonymousThread(
    procedure
    const
      TAKE_RETRY_MS = 25; { a request withdrawn in the same instant: look again }
    var
      Handles: array[0..1] of THandle;
    begin
      Handles[0]:= ACtl.RequestEvent;
      Handles[1]:= AQuit;
      while WaitForMultipleObjects(Length(Handles), @Handles[0], False, INFINITE) = WAIT_OBJECT_0 do
      begin
        if not ACtl.StandDownRequested then
        begin
          Sleep(TAKE_RETRY_MS);
          Continue;
        end;
        { Taken: the process exits whatever happens below -- a failed notice or
          channel teardown must not leave a proxy that promised to leave running. }
        try
          StdErrLine('drag-lint lsp --proxy: stand-down requested over the control channel; telling the client and exiting 0 (DelphiLSP ends with this process).');
          WriteToClient(StandDownFrame);
          ACtl.StandDownComplete;
          ACtl.Free;  // dl:ok free-of-parameter@5bad -- REVIEWED 2026-12-03 v165 LSP-B: the channel's owner (the CLI) never runs again: the next line ends the process; Free waits for the `exiting` reply
        except
          on E: Exception do StdErrLine('drag-lint lsp --proxy: stand-down teardown raised ' + E.ClassName + ': ' + E.Message + '; exiting anyway.');
        end;
        ExitProcess(0);  // dl:ok halt-in-library@dcf8 -- REVIEWED 2026-12-03 v165 LSP-B: the proxy's own watcher thread; the main thread is blocked in the relay pump, Halt would run finalization beside it
      end;
    end);
  Result.FreeOnTerminate:= False;
  Result.Start;
end;

{ The end of a session: its watcher (nil without a channel), the facts worker and both pumps. True = all have ended. }
function EndSessionThreads(var AWatcher: TThread; var AQuit: TEvent; var AFromClient, AChildErrors: TPumpThread): Boolean;
begin
  Result:= True;
  if AWatcher <> nil then
  begin
    { Joined BEFORE the session returns: the caller frees the channel next. A watcher that
      took a stand-down meanwhile ends the process, so this wait never returns then. }
    AQuit.SetEvent;
    Result:= WaitForSingleObject(AWatcher.Handle, WATCHER_END_TIMEOUT_MS) = WAIT_OBJECT_0;
    if Result then FreeAndNil(AWatcher);
  end;
  if Result then FreeAndNil(AQuit); { else the watcher still waits for it }
  { the client's pump waits for the facts of a save before it ends: DelphiLSP is gone, none come }
  if (GFacts <> nil) and not GFacts.Stop(LANES_STOP_TIMEOUT_MS) then Result:= False;
  if not EndPump(AChildErrors, ERR_PUMP_QUIET_MS) then Result:= False;
  if not EndPump(AFromClient, 0) then Result:= False;
end;

function LspProxyJobStillRuns: Boolean;
begin
  Result:= GJobStillRuns;
end;

function RunLspProxy(const AOptions: TLspProxyOptions): Integer;
var
  SA         : TSecurityAttributes;
  SI         : TStartupInfo;
  PI         : TProcessInformation;
  ChildInRd  : THandle;   { child's stdin  -- read end,  child keeps }
  ChildInWr  : THandle;   { child's stdin  -- write end, we keep     }
  ChildOutRd : THandle;   { child's stdout -- read end,  we keep     }
  ChildOutWr : THandle;   { child's stdout -- write end, child keeps }
  ChildErrRd : THandle;
  ChildErrWr : THandle;
  Exe        : string;
  CmdLine    : string;
  Code       : DWORD;
  MergeEngine: TProxyMergeEngine;
  Watcher    : TThread;   { v165 LSP-B: the stand-down watcher, nil without a channel }
  WatchQuit  : TEvent;    { v165 LSP-B: ends the watcher when the session ends }
  FromClient : TPumpThread;
  ChildErrors: TPumpThread;
begin
  Watcher:= nil;
  { Armed BEFORE the child is spawned, so the very first frame -- the IDE's
    `initialize`, which carries initializationOptions -- is captured. Empty
    leaves tracing off, which is the default. }
  GTracePath:= AOptions.TraceFile;
  { A second in-process call with merge OFF must not inherit the first call's
    interceptor. }
  GInterceptor:= nil;
  GPublisher  := nil;
  GAnswerer   := nil;
  GFinisher   := nil;
  GSettingsFeed:= nil;
  TInterlocked.Exchange(GShutdownSeen, 0);
  TInterlocked.Exchange(GClientEnded, 0);
  GFacts:= nil;
  GChildOpen:= True;
  MergeEngine := nil;
  Exe:= ResolveDelphiLspPath(AOptions.DelphiLspExe, AOptions.DelphiLspBits);
  if Exe = '' then
  begin
    { ResolveDelphiLspPath has already printed WHICH step failed -- the root, or
      the exe under a root that did resolve. This line adds only the remedy. }
    StdErrLine('drag-lint lsp --proxy: DelphiLSP.exe not found. Pass ' +
               '--delphi-lsp <path> to override.');
    Exit(EXIT_SPAWN_FAILED);
  end;
  if not FileExists(Exe) then
  begin
    StdErrLine('drag-lint lsp --proxy: --delphi-lsp path does not exist: ' + Exe);
    Exit(EXIT_SPAWN_FAILED);
  end;

  if AOptions.ProjectSettings then
  begin
    GSettingsFeed:= TProxySettingsFeed.Create;  // never freed, like MergeEngine below: the unjoined C>S pump may still be inside it at return; lives until process exit
    GSettingsFeed.Maker:= MakeProjectSettings;
    GLockClientWrites:= True;                   { its warning goes to the client from the C>S pump }
  end;

  { Merge plan P0, criterion 19: with every merge flag off NOTHING is
    constructed and GInterceptor stays nil. The engine is deliberately never
    freed -- the pumps are unjoined daemons that may still be inside it when
    this function returns (see TProxyMergeEngine). }
  if AOptions.MergeDiagnostics or AOptions.MergeCompletion or
     AOptions.MergeHover or AOptions.MergeDefinition or AOptions.MergeNavigation then
  begin
    MergeEngine:= TProxyMergeEngine.Create(AOptions);  // dl:ok maybe-object-leak@d16a -- deliberate: unjoined daemon pumps may still be inside the engine at return; lives until process exit
    GInterceptor:=
      function(ADir: TMergeDirection; const AFrame: TBytes; ALen: Integer;
        out AReplacement: TBytes): Boolean
      begin
        Result:= MergeEngine.Intercept(ADir, AFrame, ALen, AReplacement);
      end;
    GPublisher:=
      function(ABody: string): Boolean
      begin
        Result:= MergeEngine.PublishForServer(ABody);
      end;
    MergeEngine.ClientWriter:= WriteToClient;
    MergeEngine.ClientLocker:=
      procedure(const AProc: TProc)
      begin
        EnterCriticalSection(GClientLock);
        try
          AProc();
        finally
          LeaveCriticalSection(GClientLock);
        end;
      end;
    GFinisher:=
      function: TBytes
      begin
        Result:= nil;
        try
          Result:= MergeEngine.FinishServerFrame;
        except  // fail-open: a finisher fault forwards what the interceptor answered
          on E: Exception do StdErrLine('drag-lint lsp --proxy: merge finisher skipped a frame (' + E.ClassName + ': ' + E.Message + ').');
        end;
      end;
    GTestScWriteDelayMs:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_MERGE_TEST_SC_WRITE_DELAY_MS'), 0);    { 1.52.2: hover (the deferred hover's whole step) and diagnostics (the
      client's replies to our progress create) need the answerer too. }
    if AOptions.MergeDefinition or AOptions.MergeNavigation or AOptions.MergeHover or AOptions.MergeDiagnostics then
    begin
      GAnswerer:=
        function(const AFrame: TBytes; ALen: Integer; const AOnTake: TProc): Boolean
        begin
          Result:= MergeEngine.Answer(AFrame, ALen, AOnTake);
        end;
    end;
  end;

  ChildInRd := 0;
  ChildInWr := 0;
  ChildOutRd:= 0;
  ChildOutWr:= 0;
  ChildErrRd:= 0;
  ChildErrWr:= 0;

  FillChar(SA, SizeOf(SA), 0);
  SA.nLength             := SizeOf(SA);
  SA.lpSecurityDescriptor:= nil;
  SA.bInheritHandle      := True;

  { Each pipe is created inheritable, then OUR end is made non-inheritable.
    Skipping that second step is the classic hang: the child inherits a copy of
    the write end of its own stdout, so the pipe never reaches EOF when the
    child exits and the relay waits forever on a dead process. }
  if not CreatePipe(ChildInRd, ChildInWr, @SA, 0) then
  begin
    StdErrLine('drag-lint lsp --proxy: CreatePipe (stdin) failed, error ' + IntToStr(GetLastError));
    Exit(EXIT_SPAWN_FAILED);
  end;
  SetHandleInformation(ChildInWr, HANDLE_FLAG_INHERIT, 0);

  if not CreatePipe(ChildOutRd, ChildOutWr, @SA, 0) then
  begin
    StdErrLine('drag-lint lsp --proxy: CreatePipe (stdout) failed, error ' + IntToStr(GetLastError));
    CloseHandle(ChildInRd);
    CloseHandle(ChildInWr);
    Exit(EXIT_SPAWN_FAILED);
  end;
  SetHandleInformation(ChildOutRd, HANDLE_FLAG_INHERIT, 0);

  if not CreatePipe(ChildErrRd, ChildErrWr, @SA, 0) then
  begin
    StdErrLine('drag-lint lsp --proxy: CreatePipe (stderr) failed, error ' + IntToStr(GetLastError));
    CloseHandle(ChildInRd );
    CloseHandle(ChildInWr );
    CloseHandle(ChildOutRd);
    CloseHandle(ChildOutWr);
    Exit(EXIT_SPAWN_FAILED);
  end;
  SetHandleInformation(ChildErrRd, HANDLE_FLAG_INHERIT, 0);

  FillChar(SI, SizeOf(SI), 0);
  SI.cb        := SizeOf(SI);
  SI.dwFlags   := STARTF_USESTDHANDLES;
  SI.hStdInput := ChildInRd;
  SI.hStdOutput:= ChildOutWr;
  SI.hStdError := ChildErrWr;

  CmdLine:= '"' + Exe + '"';
  if AOptions.ChildArgs <> '' then CmdLine:= CmdLine + ' ' + AOptions.ChildArgs;

  { CREATE_SUSPENDED so the child is inside the kill-on-close job BEFORE it can
    run a single instruction. DelphiLSP starts helper processes of its own
    (Agent0, Agent1); a child assigned to the job after it has already spawned
    them leaves those grandchildren outside it, and an orphan holding the index
    open is the failure this whole mechanism exists to prevent. }
  FillChar(PI, SizeOf(PI), 0);
  { The command line cannot be a literal: spawning a resolved path IS this
    verb's purpose. It is not attacker-influenced either -- it comes from the
    Studio registry root or from --delphi-lsp on our own command line, and it
    is quoted and passed as lpCommandLine with lpApplicationName nil after
    FileExists has confirmed it. Reviewed, not suppressed. }
  if not CreateProcessOwnHandles(nil, PChar(CmdLine), CREATE_NO_WINDOW or CREATE_SUSPENDED, SI, PI) then
  begin
    StdErrLine('drag-lint lsp --proxy: cannot spawn ' + Exe +
               ' (CreateProcess error ' + IntToStr(GetLastError) + ')');
    CloseHandle(ChildInRd );
    CloseHandle(ChildInWr );
    CloseHandle(ChildOutRd);
    CloseHandle(ChildOutWr);
    CloseHandle(ChildErrRd);
    CloseHandle(ChildErrWr);
    Exit(EXIT_SPAWN_FAILED);
  end;

  { Criterion 5: the child dies with us even when we are killed outright. This
    process holds the only handle to the job, so TerminateProcess on the relay
    still reaps DelphiLSP -- no cleanup code of ours has to run, which is
    fortunate, because in that case none does. }
  AssignToDragLintJob(PI.hProcess);
  ResumeThread(PI.hThread);

  { The child now owns its ends. Ours must be closed or no EOF ever arrives --
    see the note on inheritance above; this is the other half of the same trap. }
  CloseHandle(ChildInRd );
  CloseHandle(ChildOutWr);
  CloseHandle(ChildErrWr);

  { Each pump owns the handles only it can know are finished with -- see
    TPumpThread. The main thread keeps ChildOutRd and closes it below. }
  { They are ended and freed below (EndPump). }
  { The two LSP directions are framed; the child's stderr is NOT -- it carries
    log lines, not JSON-RPC, and framing it would hold a partial line back
    exactly when someone is reading the log to find out what went wrong. }
  { ChildInWr and ChildErrRd now belong to those threads, which close them; the
    main thread must not touch either again. ChildOutRd stays ours. }
  if (AOptions.TypeFacts.FactsPath <> '') and Assigned(AOptions.TypeFacts.Sites) then
  begin
    var FactsOpts: TProxyFactsOptions:= AOptions.TypeFacts;
    var ToChild: THandle:= ChildInWr;
    FactsOpts.LspVersion:= LspIdentity(Exe);
    GFactsDrainMs:= FactsDrainMs(FactsOpts);
    GFacts:= TProxyFactsCollector.Create(FactsOpts,
      function(const AFrame: TBytes): Boolean
      begin
        Result:= WriteToChild(ToChild, AFrame, 0, Length(AFrame));
      end);
  end;
  FromClient:= TPumpThread.Create(GetStdHandle(STD_INPUT_HANDLE), ChildInWr , False, True , True , 'C>S', PI.hProcess);
  ChildErrors:= TPumpThread.Create(ChildErrRd, GetStdHandle(STD_ERROR_HANDLE), True , False, False);
  WatchQuit:= TEvent.Create(nil, {ManualReset=}True, False, '');
  if AOptions.ControlChannel <> nil then
  begin
    GLockClientWrites:= True;
    Watcher:= StartStandDownWatcher(AOptions.ControlChannel, WatchQuit.Handle);
  end;
  try
    { Child -> client on THIS thread. When it returns, the child has closed
      stdout, which is the only reliable signal that the session is over: a
      language server that has exited is not coming back, and waiting on the
      client's stdin instead would hang until the IDE happened to type. }
    try
      PumpFramed(ChildOutRd, GetStdHandle(STD_OUTPUT_HANDLE), 'S>C');
      if GFacts <> nil then StdErrLine(GFacts.Summary);   { counted, on stderr only: never in the JSON-RPC stream }
      { A5: a request the proxy took is owed exactly one reply; let the worker
        write the ones still being computed before the session ends. }
      if MergeEngine <> nil then MergeEngine.WaitForAnswers(CHILD_REAP_TIMEOUT_MS);
    finally
      { also when the relay ends with an error: its threads must not outlive the program }
      if MergeEngine <> nil then GJobStillRuns:= not MergeEngine.Stop(LANES_STOP_TIMEOUT_MS);
    end;

    WaitForSingleObject(PI.hProcess, CHILD_REAP_TIMEOUT_MS);
    Code:= 0;
    if not GetExitCodeProcess(PI.hProcess, Code) then Code:= 0;
    if Code = STILL_ACTIVE then
    begin
      { It closed stdout but is still running. Nothing further can be relayed,
        so end the session rather than sit on a half-dead child. }
      TerminateProcess(PI.hProcess, 0);
      Code:= 0;
    end;
    Result:= Integer(Code);
    if (Code <> 0) and (TInterlocked.CompareExchange(GShutdownSeen, 0, 0) = 0) then
      { PROXY-KILLED (2026-11-21 owner crash): DelphiLSP died mid-session --
        crashed, or killed from outside (a test's machine-wide reap gave it
        TerminateProcess -1). The code is still relayed, but say so: without
        this line the client's log showed only the proxy's own exit code and
        the cause looked like a drag-lint crash. }
      StdErrLine(Format('drag-lint lsp --proxy: DelphiLSP exited with code 0x%.8X before the client''s ' +
                        'shutdown request (it crashed or was killed); the proxy exits with the same code.', [Code]));
    if (Code <> 0) and (TInterlocked.CompareExchange(GShutdownSeen, 0, 0) <> 0) then
    begin
      { PROXY-AV: DelphiLSP's own crash at exit, after the session ended
        cleanly. Visible on stderr, not in the proxy's exit code. }
      StdErrLine(Format('drag-lint lsp --proxy: DelphiLSP exited with code 0x%.8X after the client''s ' +
                        'shutdown request; the session ended cleanly, so the proxy exits 0.', [Code]));
      Result:= 0;
    end;
  finally
    if not EndSessionThreads(Watcher, WatchQuit, FromClient, ChildErrors) then GJobStillRuns:= True;
    if ChildOutRd <> 0 then CloseHandle(ChildOutRd);
    CloseHandle(PI.hThread );
    CloseHandle(PI.hProcess);
  end;
end;

initialization
  InitializeCriticalSection(GTraceLock);
  InitializeCriticalSection(GClientLock);
  InitializeCriticalSection(GChildLock);

finalization
  DeleteCriticalSection(GClientLock);
  DeleteCriticalSection(GChildLock);
  DeleteCriticalSection(GTraceLock);

end.
