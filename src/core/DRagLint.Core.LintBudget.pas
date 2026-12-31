unit DRagLint.Core.LintBudget;

{ Time budgets of the lint machinery, in one unit.

  1. How long a caller waits for ONE out-of-process `drag-lint lint <file>` run.
  Two callers spawn that child with a hard budget and fall back (or show
  nothing) when it runs out: the LSP's `--full-rules` publish
  (DRagLint.LSP.Server.RunFullRulesLint) and the IDE plugin's live runner
  (DragLint.Plugin.LiveDiagnostics). Both used to carry their own 8000. A
  platform-library unit (an RTL/VCL file whose owning index is a
  `library-*.sqlite`) skips the flow, type-aware and project rules (LSP C11/C12)
  and still measured 7.8 s on a 100%-CPU box, so it gets twice the budget. One
  unit, compiled into both the engine and the plugin package, so the two can no
  longer drift. Pure: no I/O, no globals. Pinned by
  tests\autotest\fixtures\lintbudget\LintBudgetHarness.dpr
  (tests\autotest\run_plugin_library_timeout_guard.ps1).

  2. The per-rule, per-file runtime budget of the v151/v152 rule frame
  (PLAN 1.52 D9, lane BUDGET). The frame (DRagLint.V151.Dispatch) opens a
  budget for each file, wraps every lane call in RuleBudgetBeginCall /
  RuleBudgetEndCall, and every TV151FileCtx.Wants(<rule>) reports the rule the
  lane is about to compute through RuleBudgetEnter. The PROCESSOR time of the
  thread between two such marks (2.10; until 2.9 the wall time, so a busy machine
  lost findings) is charged to the rule last entered (time before the first Wants of a
  call is charged to the lane, key 'lane:<NAME>'). A rule whose time on the
  file passes the budget is SKIPPED for the rest of that file: Wants answers
  False for it, the frame drops its findings for the file, and the file gets
  one rule-skipped-budget note. A running rule is never interrupted (there is
  no safe pre-emption in-process): the skip takes effect when the rule hands
  control back. State is per thread (threadvar), so parallel lint-all workers
  do not share a clock. DRagLint.Lint.RuleGuard keeps the list of all skips of a run.

  4. A rule that never hands control back (2.10), or that leaves its thread unusable
  (2.15, RuleWatchGiveUp). RuleWatchArm marks the thread of
  the run; every rule that starts there leaves a mark (RuleWatchEnter). Another
  thread asks RuleWatchOverdue; when a mark stands still too long it ends the
  process and does the run again with that rule left out on that file
  (DRagLint.CLI.RuleWatch, and the pool of lint-all --jobs).

  3. The near-parse-limit warning of the index walker (IsNearParseLimit).

  No unit of the lint engine is used here: the plugin package compiles this
  unit too. }

interface

const
  /// <summary>Budget for one lint child of a project (non-library) file, in ms.</summary>
  LINT_CHILD_TIMEOUT_MS = 8000;
  /// <summary>Budget for one lint child of a platform-library unit, in ms (2x the
  /// project budget; see the unit comment for the measurement).</summary>
  LINT_CHILD_LIBRARY_TIMEOUT_MS = 2 * LINT_CHILD_TIMEOUT_MS;

  /// <summary>Exit code of a lint run whose answer is not complete (a rule failed, a file was locked) and that has no finding.</summary>
  LINT_EXIT_INCOMPLETE = 2;
  /// <summary>Exit code of a scan process of lint-all --jobs that ended itself because a rule stood still.</summary>
  LINT_EXIT_STANDSTILL = 7;
  /// <summary>A run is not tried again when more rules than this stood still in it.</summary>
  MAX_STANDSTILLS = 8;
  /// <summary>Rule id of the note a file gets when a rule overran its budget there.</summary>
  RULE_SKIPPED_BUDGET_ID = 'rule-skipped-budget';
  /// <summary>Catalog title of RULE_SKIPPED_BUDGET_ID.</summary>
  RULE_SKIPPED_BUDGET_TITLE = 'A rule exceeded its per-file time budget and was skipped for this file';
  /// <summary>Prefix of the budget key that charges time spent in a lane call before
  /// the lane asked for any rule (key = prefix + lane name).</summary>
  RULE_BUDGET_LANE_PREFIX = 'lane:';
  /// <summary>Environment switch: any non-empty value other than '0' turns the budget
  /// off for the whole process (same effect as the CLI's --no-budget).</summary>
  ENV_RULE_BUDGET_OFF = 'DRAGLINT_NO_BUDGET';
  /// <summary>Test seam: '&lt;rule-id&gt;=&lt;ms&gt;' WAITS that long, without processor time, the first time the rule
  /// starts on a file: a machine that is busy with something else.</summary>
  ENV_RULE_BUDGET_TEST_SLEEP = 'DRAGLINT_TEST_RULE_SLEEP_MS';
  /// <summary>Test seam: '&lt;rule-id&gt;=&lt;ms&gt;' WORKS until the thread has used that much processor time, the first time
  /// the rule starts on a file: a slow rule.</summary>
  ENV_RULE_BUDGET_TEST_WORK = 'DRAGLINT_TEST_RULE_WORK_MS';
  /// <summary>Test seam: milliseconds that replace the three limits of a standstill below.</summary>
  ENV_RULE_TEST_STANDSTILL = 'DRAGLINT_TEST_RULE_STANDSTILL_MS';
  /// <summary>The rules this process leaves out because an earlier try stood still in them; the parent sets it.</summary>
  ENV_RULES_LEFT_OUT = 'DRAGLINT_RULES_LEFT_OUT';
  /// <summary>A rule that has not come back after this many times its budget is ended; its findings were lost at the budget already.</summary>
  STANDSTILL_BUDGETS = 10;
  /// <summary>Units of ThreadCpuTicks in a millisecond.</summary>
  CPU_TICKS_PER_MS = 10_000;
  /// <summary>... but not before it has used this much processor time.</summary>
  STANDSTILL_CPU_MS = 60_000;
  /// <summary>Wall time after which one rule on one file counts as standing still: 30 minutes.</summary>
  STANDSTILL_FILE_MS = 30 * 60_000;
  /// <summary>The same for a rule over the whole project: 2 hours.</summary>
  STANDSTILL_PROJECT_MS = 120 * 60_000;
  /// <summary>v164: the budget grows by one base budget per this many KB of the file (see RuleBudgetScaledMs).</summary>
  RULE_BUDGET_SCALE_STEP_KB = 256;
  /// <summary>2.5 NONDET25: lint-all's per-rule, per-file ceiling when the lint config gives no budget, in ms. 30x the
  /// lint default, so only a pathological rule/unit (LINTSLOW24: VARINSP.PAS over 900 s) reaches it; scaled with the
  /// file like any budget and reported with the same rule-skipped-budget note.</summary>
  LINT_ALL_RULE_CEILING_MS = 60000;
  /// <summary>v164: the scaled budget is at most this many times the base budget.</summary>
  RULE_BUDGET_SCALE_MAX = 8;
  /// <summary>A unit this close (percent) below the parse limit gets a warning at index time.</summary>
  PARSE_LIMIT_WARN_PERCENT = 10;

type
  /// <summary>One rule (or lane key) that overran the budget on one file.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.LintBudget.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.LintBudget.RuleBudgetEndFile (DRagLint.Core.LintBudget.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.LintBudget.RuleBudgetNoteMessage (DRagLint.Core.LintBudget.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.LintBudget.TRuleBudgetClock.CloseSlice (DRagLint.Core.LintBudget.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.LintBudget.TRuleBudgetClock.Create (DRagLint.Core.LintBudget.pas), [drag-lint]DRagLint.Core.LintBudget.TRuleBudgetClock.LeaveOut (DRagLint.Core.LintBudget.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.LintBudget.TRuleBudgetClock.Skips (DRagLint.Core.LintBudget.pas), [drag-lint]DRagLint.V151.Dispatch.CloseBudget (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.Core.LintBudget, DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleBudgetSkip = record
    /// <summary>Rule id, or RULE_BUDGET_LANE_PREFIX + lane name.</summary>
    RuleId   : string;
    /// <summary>Processor time charged to it on the file when the overrun was seen, in ms.</summary>
    ElapsedMs: Int64;
    /// <summary>How long it ran before it was ended, for a rule that never came back; empty for one that did.</summary>
    Stopped: string;
  end;

/// <summary>Chooses the lint-child budget for a file from the index that OWNS it.</summary>
/// <param name="pOwningDbPath">The first index, in the order the child lint is given
/// them, that contains the file; '' when none does.</param>
/// <returns>LINT_CHILD_LIBRARY_TIMEOUT_MS for a library index, else
/// LINT_CHILD_TIMEOUT_MS (also for '').</returns>
/// <remarks>
/// Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.RunFullRulesChild (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.RunFullRulesLint (DRagLint.LSP.Server.pas), [dclDragLintWizard]DragLint.Plugin.LiveDiagnostics.TLintDiagnosticProvider.GetDiagnostics (DragLint.Plugin.LiveDiagnostics.pas)</para>
/// <para>Calls: DRagLint.Core.LintBudget.IsLibraryIndexPath</para>
/// <para>Returns: if IsLibraryIndexPath(pOwningDbPath) then LINT_CHILD_LIBRARY_TIMEOUT_MS</para>
/// <seealso cref="DRagLint.Core.LintBudget.IsLibraryIndexPath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LintChildTimeoutMs(const pOwningDbPath: string): Cardinal;

/// <summary>Tells whether a source file is read-only library code that the IDE
/// plugin must not lint or request diagnostics for (PERF3.1, 1.62).</summary>
/// <param name="pFilePath">Full path of the source file; '' answers False.</param>
/// <param name="pLibraryRoots">Install roots whose files are library code (the RAD
/// Studio root, $(BDS)); empty entries are ignored; matched case-insensitively on
/// whole folder names (a sibling folder sharing the prefix does not match).</param>
/// <param name="pOwningDbs">The indexes that contain the file (resolve-dbs --in);
/// may be empty when unknown.</param>
/// <returns>True when the file lies under one of pLibraryRoots, or when pOwningDbs
/// is non-empty and EVERY entry is a platform-library index (IsLibraryIndexPath).
/// A unit owned by a library AND a project index stays analysable.</returns>
/// <remarks>
/// Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.Core.LintBudget.IsLibraryIndexPath, System.SysUtils.IncludeTrailingPathDelimiter, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: True</para>
/// <seealso cref="DRagLint.Core.LintBudget.IsLibraryIndexPath"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsLibrarySourceFile(const pFilePath: string; const pLibraryRoots: array of string;  // dl:ok unused-public-symbol@bfd4 -- REVIEWED 2026-12-01 INT 3b:
  const pOwningDbs: TArray<string>): Boolean;

/// <summary>Turns the per-rule budget off (or back on) for the whole process.</summary>
/// <param name="pDisabled">True = no rule is ever skipped (the CLI's --no-budget).</param>
/// <remarks>
/// Set once before linting starts; not meant to change while files are linted.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SetRuleBudgetDisabled(pDisabled: Boolean);

/// <summary>Makes the per-rule budget opt-in for the whole process (2.5 NONDET25: lint-all).</summary>
/// <param name="pExplicitOnly">True = only a budget the lint config gives explicitly ("rule_time_budget_ms")
/// applies; without one the coarse LINT_ALL_RULE_CEILING_MS does. False = the default applies when the config gives
/// none (lint).</param>
/// <remarks>
/// Processor time still differs a little between two machines and two runs, and a rule near a tight budget could fall
/// on either side. A batch run (lint-all) must be a function of its inputs, so it sets this; an explicit
/// config value is an input and still applies. Set once before linting starts; lint-all takes it through
/// RuleBudgetExplicitOnlyScope so a long-running host gets the default back.
/// </remarks>
procedure SetRuleBudgetExplicitOnly(pExplicitOnly: Boolean);

/// <summary>Turns the explicit-only mode on until the returned guard is released (2.5 NONDET25 follow-up).</summary>
/// <returns>A guard; releasing it (end of the holder's scope, or := nil) restores the mode that was in force before.</returns>
/// <remarks>lint-all holds it for its whole run, so an LSP / MCP / test host that runs lint-all and then lints
/// in-process without the lint verb still gets the 2000 ms default. Not re-entrant across threads.</remarks>
function RuleBudgetExplicitOnlyScope: IInterface;

/// <summary>The budget the lint config asks for, after the explicit-only mode (SetRuleBudgetExplicitOnly).</summary>
/// <param name="pConfigMs">The config's budget with the default applied (TLintConfig.RuleTimeBudgetMs).</param>
/// <param name="pConfigGiven">True when the config gave "rule_time_budget_ms" itself.</param>
/// <returns>LINT_ALL_RULE_CEILING_MS when the explicit-only mode is on and pConfigGiven is False; else pConfigMs.</returns>
/// <remarks>Pure apart from the process-wide mode; thread-safe.</remarks>
function RuleBudgetConfiguredMs(pConfigMs: Integer; pConfigGiven: Boolean): Integer;

/// <summary>The budget that applies to a file, after the process-wide switches.</summary>
/// <param name="pConfigMs">The lint config's rule_time_budget_ms (0 = off).</param>
/// <returns>0 when SetRuleBudgetDisabled(True) was called, when ENV_RULE_BUDGET_OFF is set
/// to anything but '' or '0', or when pConfigMs &lt;= 0; else pConfigMs.</returns>
/// <remarks>
/// Reads the environment on every call; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RuleWatch.WatchRules (DRagLint.CLI.RuleWatch.pas), DRagLint.Diagnostics.BoundsNilChecks.TBnRun.CheckIndexFlow (DRagLint.Diagnostics.BoundsNilChecks.pas), DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: System.SysUtils.GetEnvironmentVariable, System.SysUtils.Trim</para>
/// <para>Returns: pConfigMs</para>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RuleBudgetEffectiveMs(pConfigMs: Integer): Integer;

/// <summary>Scales the per-rule budget with the size of the file it applies to (v164 CLI-TAILS).</summary>
/// <param name="pBudgetMs">The effective budget, in ms (RuleBudgetEffectiveMs); 0 or less stays 0 (off).</param>
/// <param name="pSizeBytes">Size of the source file, in bytes; 0 or less = unknown (no scaling).</param>
/// <returns>pBudgetMs for a file up to RULE_BUDGET_SCALE_STEP_KB; one more pBudgetMs for every further
/// RULE_BUDGET_SCALE_STEP_KB, at most RULE_BUDGET_SCALE_MAX times pBudgetMs. A rule's time grows with the file, so a flat
/// budget skipped rules on the largest units (CLI.pas, Storage.SQLite.pas) as soon as the machine was busy; the unit is
/// never edited to fit the budget.</returns>
/// <remarks>
/// Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: Int64, Integer, System.Math.Min/2</para>
/// <para>Returns: pBudgetMs; pBudgetMs * Integer(Min(Steps + 1, RULE_BUDGET_SCALE_MAX))</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.Math.Min"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RuleBudgetScaledMs(pBudgetMs: Integer; pSizeBytes: Int64): Integer;

/// <summary>Opens the budget of one file on the calling thread.</summary>
/// <param name="pBudgetMs">Per-rule budget in ms of processor time; 0 or less = off (no rule is skipped).</param>
/// <param name="pFile">The source file, for the rules an earlier try of this run stood still in; empty = none are left out.</param>
/// <remarks>
/// Discards a budget the thread left open. With the budget off and no test seam
/// in the environment no state is created, so every other call is a no-op that costs a
/// threadvar read. Pair with RuleBudgetEndFile in a try-finally.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: DRagLint.Core.LintBudget.TRuleBudgetClock.Create, System.SysUtils.FreeAndNil</para>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.Create"/>
/// <seealso cref="System.SysUtils.FreeAndNil"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RuleBudgetBeginFile(pBudgetMs: Integer; const pFile: string = '');

/// <summary>Starts one lane call of the frame (charges time to 'lane:' + pLane until
/// the lane asks for a rule).</summary>
/// <param name="pLane">Lane name as the frame lists it.</param>
/// <returns>False when the lane key already overran on this file: the frame skips the call.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.Budgeted (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: DRagLint.Core.LintBudget.TRuleBudgetClock.BeginCall, DRagLint.Core.LintBudget.TRuleBudgetClock.IsSkipped</para>
/// <para>Returns: True</para>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.BeginCall"/>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.IsSkipped"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RuleBudgetBeginCall(const pLane: string): Boolean;

/// <summary>Records that the running lane is about to compute pRuleId.</summary>
/// <param name="pRuleId">Rule id the lane asks for (TV151FileCtx.Wants).</param>
/// <returns>False when pRuleId already overran its budget on this file (the lane must not
/// compute it); True otherwise, and always True with no budget open.</returns>
/// <remarks>
/// Closes the time slice of the rule entered before; applies the test seam.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Api.TV151FileCtx.Wants (DRagLint.V151.Api.pas)</para>
/// <para>Calls: DRagLint.Core.LintBudget.TRuleBudgetClock.Delay, DRagLint.Core.LintBudget.TRuleBudgetClock.IsSkipped, DRagLint.Core.LintBudget.TRuleBudgetClock.Switch</para>
/// <para>Returns: True</para>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.Delay"/>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.IsSkipped"/>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.Switch"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RuleBudgetEnter(const pRuleId: string): Boolean;

/// <summary>Ends the lane call opened by RuleBudgetBeginCall and charges its last slice.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.Budgeted (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: DRagLint.Core.LintBudget.TRuleBudgetClock.EndCall</para>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.EndCall"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RuleBudgetEndCall;

/// <summary>Has this rule (or lane key) overrun its budget on the current file?</summary>
/// <param name="pRuleId">Rule id, or RULE_BUDGET_LANE_PREFIX + lane name.</param>
/// <returns>True when skipped; False with no budget open.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.Budgeted (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: DRagLint.Core.LintBudget.TRuleBudgetClock.IsSkipped</para>
/// <para>Returns: (GClock &lt;&gt; nil) and GClock.IsSkipped(pRuleId)</para>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.IsSkipped"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RuleBudgetIsSkipped(const pRuleId: string): Boolean;

/// <summary>Closes the file's budget, adds its skips to the run-wide summary and frees the state.</summary>
/// <returns>Every rule / lane key that overran on the file, in the order the overruns were seen;
/// nil when none did or no budget was open.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.CloseBudget (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: DRagLint.Core.LintBudget.TRuleBudgetClock.EndCall, DRagLint.Core.LintBudget.TRuleBudgetClock.Skips, System.SysUtils.FreeAndNil</para>
/// <para>Returns: nil; GClock.Skips</para>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.EndCall"/>
/// <seealso cref="DRagLint.Core.LintBudget.TRuleBudgetClock.Skips"/>
/// <seealso cref="System.SysUtils.FreeAndNil"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RuleBudgetEndFile: TArray<TRuleBudgetSkip>;

/// <summary>Text of the one rule-skipped-budget note of a file.</summary>
/// <param name="pSkips">The file's skips (RuleBudgetEndFile); must not be empty.</param>
/// <param name="pBudgetMs">The budget that applied, in ms.</param>
/// <returns>One line naming every skipped rule with its time, the budget, and the way to change it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.CloseBudget (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: DRagLint.Core.LintBudget.StoppedText, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: string.Join('; ', Ended)</para>
/// <seealso cref="DRagLint.Core.LintBudget.StoppedText"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RuleBudgetNoteMessage(const pSkips: TArray<TRuleBudgetSkip>; pBudgetMs: Integer): string;

type
  /// <summary>One or more rules that never came back.</summary>
  TRuleStandstill = record
    /// <summary>The rules of the gate, or one rule or lane key.</summary>
    Rules: TArray<string>;
    /// <summary>The source file; empty for a rule over the whole project.</summary>
    FilePath: string;
    /// <summary>How long it ran, such as 'after 60 s of processor time'.</summary>
    After: string;
    /// <summary>For one line of an environment variable or a file.</summary>
    /// <returns>Three fields.</returns>
    function Pack: string;
    /// <summary>Reads what Pack wrote.</summary>
    /// <param name="pText">The line.</param>
    /// <param name="pFound">The record.</param>
    /// <returns>False when it is no such line.</returns>
    class function Unpack(const pText: string; out pFound: TRuleStandstill): Boolean; static;
  end;

  /// <summary>What a watched thread is doing: the value RuleWatchEnter gives back and RuleWatchRestore takes.</summary>
  TRuleWatchMark = record
    /// <summary>The rules that run; empty = nothing is watched.</summary>
    Rules: TArray<string>;
    /// <summary>What is left out when Rules are left out already; '' = nothing.</summary>
    Lane: string;
    /// <summary>The source file; empty for the whole project.</summary>
    FilePath: string;
    /// <summary>Limit in ms of processor time; 0 = none.</summary>
    CpuLimitMs: Int64;
    /// <summary>Processor time of the thread at the start, in units of 100 ns.</summary>
    CpuStart: Int64;
    /// <summary>GetTickCount64 at the start.</summary>
    Started: UInt64;
  end;

/// <summary>Processor time a thread has used, in the program and in Windows for it.</summary>
/// <param name="pThread">The thread; 0 = the calling one.</param>
/// <returns>Units of 100 ns; 0 when Windows does not say.</returns>
/// <remarks>Windows counts in steps of about 16 ms. Any thread.</remarks>
function ThreadCpuTicks(pThread: THandle = 0): Int64;

/// <summary>From now on the rules of the calling thread leave a mark for RuleWatchOverdue.</summary>
/// <remarks>One thread of the process. Pair with RuleWatchDisarm on the same thread.</remarks>
procedure RuleWatchArm;

/// <summary>Ends the watch.</summary>
procedure RuleWatchDisarm;

/// <summary>Says which rules start now. Costs nothing on a thread that is not watched.</summary>
/// <param name="pRules">The rules; nil = something that is not watched.</param>
/// <param name="pFile">The source file; empty for the whole project.</param>
/// <param name="pBudgetMs">The budget of a rule that has one, else 0: then only the wall time counts.</param>
/// <param name="pLane">What to leave out when leaving out the rules did not help.</param>
/// <returns>What ran before, for RuleWatchRestore.</returns>
function RuleWatchEnter(const pRules: TArray<string>; const pFile: string; pBudgetMs: Integer = 0; const pLane: string = ''): TRuleWatchMark;

/// <summary>The rules have come back.</summary>
/// <param name="pBefore">What RuleWatchEnter gave.</param>
procedure RuleWatchRestore(const pBefore: TRuleWatchMark);

/// <summary>2.15: the calling thread cannot go on safely after the rule that left the last mark: the run is done again without that rule on that file.</summary>
/// <param name="pAfter">The end of the sentence "rule X did not end on F: ended ...".</param>
/// <remarks>Does not come back in a watched run: the watcher ends the process or starts it again. Comes back at once on a thread that is not watched,
/// when no rule has left a mark, and when MAX_STANDSTILLS rules are left out already: a run that goes on with a risk is worth more than no report.</remarks>
procedure RuleWatchGiveUp(const pAfter: string);

/// <summary>Does the watched thread stand still in a rule?</summary>
/// <param name="pFound">Which one, on which file.</param>
/// <returns>True when it has used STANDSTILL_BUDGETS times its budget and STANDSTILL_CPU_MS of processor time, or when it is there longer than STANDSTILL_FILE_MS (STANDSTILL_PROJECT_MS), or has called RuleWatchGiveUp.</returns>
/// <remarks>For another thread than the watched one.</remarks>
function RuleWatchOverdue(out pFound: TRuleStandstill): Boolean;

/// <summary>Leaves the rules out on the file for the rest of this process and in every process it starts.</summary>
/// <param name="pFound">What stood still.</param>
/// <returns>How many are left out now.</returns>
/// <remarks>Any thread. The names go to the children through ENV_RULES_LEFT_OUT.</remarks>
function LeaveRuleOut(const pFound: TRuleStandstill): Integer;

/// <summary>Did an earlier try of this run stand still in these rules on this file?</summary>
/// <param name="pRules">The rules of a gate, as they are given to it.</param>
/// <param name="pFile">The source file; empty for the whole project.</param>
/// <param name="pMessage">The sentence for the user.</param>
/// <returns>True: do not run them.</returns>
function RuleIsLeftOut(const pRules: array of string; const pFile: string; out pMessage: string): Boolean;

/// <summary>The test seams ENV_RULE_BUDGET_TEST_SLEEP and ENV_RULE_BUDGET_TEST_WORK for a rule outside the frame.</summary>
/// <param name="pRules">The rules that start.</param>
procedure RuleTestDelay(const pRules: array of string);
/// <summary>Is a unit of this size within PARSE_LIMIT_WARN_PERCENT below the parse limit?</summary>
/// <param name="pSizeBytes">File size in bytes.</param>
/// <param name="pLimitKB">The index walker's parse limit in KB; 0 or less = unlimited.</param>
/// <returns>True when pLimitKB &gt; 0 and pSizeBytes is above 90 percent of the limit and
/// not above the limit itself (the walker skips those with its own line).</returns>
/// <remarks>
/// Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas)</para>
/// <para>Calls: Int64</para>
/// <para>Returns: (pSizeBytes &lt;= Limit) and (pSizeBytes * PERCENT_WHOLE &gt; Limit * (PERCENT_WHOLE - PARSE_LIMIT_WARN_PERCENT))</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsNearParseLimit(pSizeBytes: Int64; pLimitKB: Integer): Boolean;

/// <summary>The index walker's warning line for a unit near the parse limit.</summary>
/// <param name="pPath">The unit's path.</param>
/// <param name="pSizeBytes">Its size in bytes.</param>
/// <param name="pLimitKB">The parse limit in KB.</param>
/// <returns>'  WARN &lt;path&gt;: &lt;n&gt; KB is within 10% of the parse limit (&lt;limit&gt; KB) ...'.</returns>
/// <remarks>
/// Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseLimitWarning(const pPath: string; pSizeBytes: Int64; pLimitKB: Integer): string;

implementation

uses
  Winapi.Windows
  , System.SysUtils
  , System.Math
  , System.Classes
  , System.StrUtils
  , System.SyncObjs
  , System.Generics.Collections
  , System.Generics.Defaults
  ;

const
  MS_PER_SECOND  = 1000;
  PACK_FIELD     = '|'; { no file name and no rule id holds one of these two }
  PACK_ENTRY     = '>';
  PACK_FIELDS    = 3;
  SPIN_ROUNDS    = 1000;
  BYTES_PER_KB   = 1024;
  PERCENT_WHOLE  = 100;

type
  { The budget state of one file on one thread. }
  TRuleBudgetClock = class
  strict private
    FBudgetTicks: Int64;                       // 0 = off (only the test seam is live)
    FCurrent    : string;                      // key the running slice is charged to, '' = none
    FMark       : Int64;                       // ThreadCpuTicks when the slice started
    FSpent      : TDictionary<string, Int64>;  // key -> ticks charged on this file
    FSkipped    : TDictionary<string, Boolean>;
    FSkips      : TList<TRuleBudgetSkip>;
    FDelayed    : Boolean;                     // the test seam has done its work on this file
    FBudgetMs   : Integer;
    FFile       : string;
    FLane       : string;                      // the lane key of the call
    FBefore     : TRuleWatchMark;              // what the watch saw before the call
    procedure CloseSlice;
    procedure LeaveOut;
  public
    constructor Create(pBudgetMs: Integer; const pFile: string);
    destructor Destroy; override;
    procedure BeginCall(const pLane: string);
    procedure Switch(const pKey: string);
    procedure EndCall;
    function IsSkipped(const pKey: string): Boolean;
    procedure Delay(const pRuleId: string);
    function Skips: TArray<TRuleBudgetSkip>;
  end;

threadvar
  GClock: TRuleBudgetClock;

var
  GDisabled    : Boolean;
  GExplicitOnly: Boolean;
  GLock        : TCriticalSection;       { guards what follows }
  GLeftOut     : TArray<TRuleStandstill>;
  GMark        : TRuleWatchMark;
  GWatched     : THandle;                { the watched thread, 0 = none }
  GWatchedId   : DWORD;
  GStandstill  : Int64;                  { the test seam, 0 = the constants }
  GGaveUp      : string;                 { RuleWatchGiveUp: why; '' = the thread goes on }
  GSeams       : array[Boolean] of TPair<string, Integer>; { rule and ms; True = work, False = wait }

/// <summary>Tells whether an index path names a platform-library index.</summary>
/// <param name="pDbPath">Path (or bare file name) of a .sqlite index; may be ''.</param>
/// <returns>True when the file name starts with <c>library-</c>, case-insensitively
/// -- the same test the engine's lint gates (FlowIsLibrary) use.</returns>
/// <remarks>
/// Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.LintBudget.IsLibrarySourceFile (DRagLint.Core.LintBudget.pas), DRagLint.Core.LintBudget.LintChildTimeoutMs (DRagLint.Core.LintBudget.pas)</para>
/// <para>Calls: System.SysUtils.ExtractFileName, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: LowerCase(ExtractFileName(pDbPath)).StartsWith('library-')</para>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsLibraryIndexPath(const pDbPath: string): Boolean;
begin
  Result:= LowerCase(ExtractFileName(pDbPath)).StartsWith('library-');
end; // function

function IsLibrarySourceFile(const pFilePath: string; const pLibraryRoots: array of string;
  const pOwningDbs: TArray<string>): Boolean;
begin
  if pFilePath = '' then Exit(False);
  var Lower: string:= LowerCase(pFilePath);
  for var Root: string in pLibraryRoots do
    if (Root <> '') and Lower.StartsWith(LowerCase(IncludeTrailingPathDelimiter(Root))) then Exit(True);
  if Length(pOwningDbs) = 0 then Exit(False);
  for var Db: string in pOwningDbs do
    if not IsLibraryIndexPath(Db) then Exit(False);
  Result:= True;
end; // function

function LintChildTimeoutMs(const pOwningDbPath: string): Cardinal;
begin
  Result:= if IsLibraryIndexPath(pOwningDbPath) then LINT_CHILD_LIBRARY_TIMEOUT_MS else LINT_CHILD_TIMEOUT_MS;
end; // function

{ TRuleBudgetClock }

constructor TRuleBudgetClock.Create(pBudgetMs: Integer; const pFile: string);
begin
  inherited Create;
  FBudgetMs   := Max(0, pBudgetMs);
  FBudgetTicks:= Int64(FBudgetMs) * CPU_TICKS_PER_MS;
  FFile       := pFile;
  FSpent  := TDictionary<string, Int64>.Create(TIStringComparer.Ordinal);
  FSkipped:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  FSkips  := TList<TRuleBudgetSkip>.Create;
  if pFile <> '' then LeaveOut;
end;

{ The rules an earlier try of the run stood still in on this file count as skipped from the start. }
procedure TRuleBudgetClock.LeaveOut;
begin
  for var Left: TRuleStandstill in GLeftOut do
    if SameText(Left.FilePath, FFile) and (Length(Left.Rules) = 1) and not FSkipped.ContainsKey(Left.Rules[0]) then
    begin
      FSkipped.Add(Left.Rules[0], True);
      var Skip: TRuleBudgetSkip:= Default(TRuleBudgetSkip);
      Skip.RuleId := Left.Rules[0];
      Skip.Stopped:= Left.After;
      FSkips.Add(Skip);
    end;
end;

destructor TRuleBudgetClock.Destroy;
begin
  FSkips.Free;
  FSkipped.Free;
  FSpent.Free;
  inherited Destroy;
end;

procedure TRuleBudgetClock.BeginCall(const pLane: string);
begin
  FBefore:= RuleWatchEnter(nil, FFile);
  FLane  := pLane;
  Switch(pLane);
end;
procedure TRuleBudgetClock.CloseSlice;
var
  Total: Int64;
begin
  if FCurrent = '' then Exit;
  var Stamp: Int64:= ThreadCpuTicks;
  if not FSpent.TryGetValue(FCurrent, Total) then Total:= 0;
  Total:= Total + (Stamp - FMark);
  FSpent.AddOrSetValue(FCurrent, Total);
  FMark:= Stamp;
  if (FBudgetTicks > 0) and (Total > FBudgetTicks) and not FSkipped.ContainsKey(FCurrent) then
  begin
    FSkipped.Add(FCurrent, True);
    var S: TRuleBudgetSkip:= Default(TRuleBudgetSkip);
    S.RuleId   := FCurrent;
    S.ElapsedMs:= Total div CPU_TICKS_PER_MS;
    FSkips.Add(S);
  end;
end;

procedure TRuleBudgetClock.Switch(const pKey: string);
begin
  if pKey = FCurrent then Exit;
  if FCurrent = '' then FMark:= ThreadCpuTicks
  else CloseSlice;
  FCurrent:= pKey;
  if FBudgetMs > 0 then RuleWatchEnter([pKey], FFile, FBudgetMs, FLane); { a budget that is off is off for the watch too }
end;

procedure TRuleBudgetClock.EndCall;
begin
  CloseSlice;
  if FCurrent <> '' then RuleWatchRestore(FBefore);
  FCurrent:= '';
end;

function TRuleBudgetClock.IsSkipped(const pKey: string): Boolean;
begin
  Result:= FSkipped.ContainsKey(pKey);
end;

procedure TRuleBudgetClock.Delay(const pRuleId: string);
begin
  if FDelayed or not (SameText(pRuleId, GSeams[False].Key) or SameText(pRuleId, GSeams[True].Key)) then Exit;
  FDelayed:= True;
  RuleTestDelay([pRuleId]);
end;
function TRuleBudgetClock.Skips: TArray<TRuleBudgetSkip>;
begin
  Result:= FSkips.ToArray;
end;

{ per-rule budget }

procedure SetRuleBudgetDisabled(pDisabled: Boolean);
begin
  GDisabled:= pDisabled;
end;

procedure SetRuleBudgetExplicitOnly(pExplicitOnly: Boolean);
begin
  GExplicitOnly:= pExplicitOnly;
end;

function RuleBudgetConfiguredMs(pConfigMs: Integer; pConfigGiven: Boolean): Integer;
begin
  Result:= if GExplicitOnly and not pConfigGiven then LINT_ALL_RULE_CEILING_MS else pConfigMs;
end;

type
  { Restores the explicit-only mode that was in force when it was made. }
  TExplicitOnlyScope = class(TInterfacedObject)
  strict private
    FWas: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TExplicitOnlyScope.Create;
begin
  inherited Create;
  FWas:= GExplicitOnly;
  GExplicitOnly:= True;
end;

destructor TExplicitOnlyScope.Destroy;
begin
  GExplicitOnly:= FWas;
  inherited Destroy;
end;

function RuleBudgetExplicitOnlyScope: IInterface;
begin
  Result:= TExplicitOnlyScope.Create;
end;

function RuleBudgetEffectiveMs(pConfigMs: Integer): Integer;
begin
  var Env: string:= Trim(GetEnvironmentVariable(ENV_RULE_BUDGET_OFF));
  if GDisabled or ((Env <> '') and (Env <> '0')) or (pConfigMs <= 0) then Exit(0);
  Result:= pConfigMs;
end;

{ '<rule>=<ms>' of a test seam; an empty rule when the variable is not set or is something else. }
function SeamOf(const pVariable: string): TPair<string, Integer>;
begin
  Result:= Default(TPair<string, Integer>);
  var Parts: TArray<string>:= GetEnvironmentVariable(pVariable).Split(['=']);
  if Length(Parts) = 2 then Result:= TPair<string, Integer>.Create(Trim(Parts[0]), StrToIntDef(Trim(Parts[1]), 0));
end;

procedure RuleTestDelay(const pRules: array of string);
begin
  if (GSeams[False].Key <> '') and MatchText(GSeams[False].Key, pRules) then TThread.Sleep(GSeams[False].Value);
  if (GSeams[True].Key = '') or not MatchText(GSeams[True].Key, pRules) then Exit;
  var Stop: Int64:= ThreadCpuTicks + Int64(GSeams[True].Value) * CPU_TICKS_PER_MS;
  while ThreadCpuTicks < Stop do TThread.SpinWait(SPIN_ROUNDS);
end;

{ ---- the watch ------------------------------------------------------------------------------- }

function ThreadCpuTicks(pThread: THandle): Int64;
var
  Born, Ended, Kernel, User: TFileTime;
begin
  if pThread = 0 then pThread:= GetCurrentThread;
  Result:= if GetThreadTimes(pThread, Born, Ended, Kernel, User) then Int64(Kernel) + Int64(User) else 0;
end;

{ How long is a standstill in this run: the test seam or the constant. }
function StandstillMs(pDefaultMs: Int64): Int64;
begin
  Result:= if GStandstill > 0 then GStandstill else pDefaultMs;
end;

procedure RuleWatchArm;
begin
  GMark:= Default(TRuleWatchMark);
  if not DuplicateHandle(GetCurrentProcess, GetCurrentThread, GetCurrentProcess, @GWatched, 0, False, DUPLICATE_SAME_ACCESS) then GWatched:= 0;
  GWatchedId:= if GWatched = 0 then 0 else GetCurrentThreadId;
end;

procedure RuleWatchDisarm;
begin
  GLock.Enter;
  try
    GWatchedId:= 0;
    GMark:= Default(TRuleWatchMark);
    if GWatched <> 0 then CloseHandle(GWatched);
    GWatched:= 0;
  finally
    GLock.Leave;
  end;
end;

procedure SetMark(const pMark: TRuleWatchMark; out pBefore: TRuleWatchMark);
begin
  GLock.Enter;
  try
    pBefore:= GMark;
    GMark  := pMark;
  finally
    GLock.Leave;
  end;
end;

function RuleWatchEnter(const pRules: TArray<string>; const pFile: string; pBudgetMs: Integer; const pLane: string): TRuleWatchMark;
begin
  if GWatchedId <> GetCurrentThreadId then Exit(Default(TRuleWatchMark));
  var Mark: TRuleWatchMark:= Default(TRuleWatchMark);
  Mark.Rules     := pRules;
  Mark.Lane      := pLane;
  Mark.FilePath  := pFile;
  Mark.CpuLimitMs:= if pBudgetMs > 0 then Max(Int64(pBudgetMs) * STANDSTILL_BUDGETS, StandstillMs(STANDSTILL_CPU_MS)) else 0;
  Mark.CpuStart  := ThreadCpuTicks;
  Mark.Started   := GetTickCount64;
  SetMark(Mark, Result);
end;

procedure RuleWatchRestore(const pBefore: TRuleWatchMark);
begin
  if GWatchedId <> GetCurrentThreadId then Exit;
  var Ended: TRuleWatchMark;
  SetMark(pBefore, Ended);
end;

procedure RuleWatchGiveUp(const pAfter: string);
begin
  if GWatchedId <> GetCurrentThreadId then Exit;
  GLock.Enter;
  try
    if (GMark.Rules = nil) or (Length(GLeftOut) >= MAX_STANDSTILLS) then Exit;
    GGaveUp:= pAfter;
  finally
    GLock.Leave;
  end;
  Sleep(INFINITE); { the watcher ends the process }
end;

function RuleWatchOverdue(out pFound: TRuleStandstill): Boolean;
begin
  pFound:= Default(TRuleStandstill);
  Result:= False;
  GLock.Enter;
  try
    if (GWatched = 0) or (GMark.Rules = nil) then Exit;
    var CpuMs : Int64:= (ThreadCpuTicks(GWatched) - GMark.CpuStart) div CPU_TICKS_PER_MS;
    var WallMs: Int64:= GetTickCount64 - GMark.Started;
    if GGaveUp <> '' then pFound.After:= GGaveUp
    else if (GMark.CpuLimitMs > 0) and (CpuMs >= GMark.CpuLimitMs) then pFound.After:= Format('after %d s of processor time', [CpuMs div MS_PER_SECOND])
    else if WallMs >= StandstillMs(if GMark.FilePath = '' then STANDSTILL_PROJECT_MS else STANDSTILL_FILE_MS) then
      pFound.After:= Format('after %d s', [WallMs div MS_PER_SECOND])
    else Exit;
    pFound.Rules   := GMark.Rules;
    pFound.FilePath:= GMark.FilePath;
    var Lane: string:= GMark.Lane;
    var Said: string;
    if (Lane <> '') and RuleIsLeftOut(pFound.Rules, pFound.FilePath, Said) then pFound.Rules:= [Lane];
    Result:= True;
  finally
    GLock.Leave;
  end;
end;

function TRuleStandstill.Pack: string;
begin
  Result:= string.Join(',', Rules) + PACK_FIELD + FilePath + PACK_FIELD + After;
end;

class function TRuleStandstill.Unpack(const pText: string; out pFound: TRuleStandstill): Boolean;
begin
  pFound:= Default(TRuleStandstill);
  var Parts: TArray<string>:= pText.Trim.Split([PACK_FIELD]);
  Result:= (Length(Parts) = PACK_FIELDS) and (Parts[0] <> '');
  if not Result then Exit;
  pFound.Rules   := Parts[0].Split([',']);
  pFound.FilePath:= Parts[1];
  pFound.After   := Parts[2];
end;

function LeaveRuleOut(const pFound: TRuleStandstill): Integer;
begin
  GLock.Enter;
  try
    GLeftOut:= GLeftOut + [pFound];
    var Texts: TArray<string>:= nil;
    for var Left: TRuleStandstill in GLeftOut do Texts:= Texts + [Left.Pack];
    SetEnvironmentVariable(ENV_RULES_LEFT_OUT, PChar(string.Join(PACK_ENTRY, Texts)));
    Result:= Length(GLeftOut);
  finally
    GLock.Leave;
  end;
end;

{ '%s did not end' and so on: one wording for the note of a file and for the list of the run. }
function StoppedText(const pRules, pAfter: string; pProject: Boolean): string;
begin
  Result:= Format('%s did not end on %s: ended %s and left out', [pRules, if pProject then 'the project' else 'this file', pAfter]);
end;

function RuleIsLeftOut(const pRules: array of string; const pFile: string; out pMessage: string): Boolean;
begin
  pMessage:= '';
  Result:= False;
  if GLeftOut = nil then Exit;
  for var Left: TRuleStandstill in GLeftOut do
  begin
    Result:= SameText(Left.FilePath, pFile) and (Length(Left.Rules) = Length(pRules));
    for var I: Integer:= 0 to High(pRules) do Result:= Result and SameText(Left.Rules[I], pRules[I]);
    if not Result then Continue;
    pMessage:= StoppedText(string.Join(', ', Left.Rules), Left.After, pFile = '');
    Exit;
  end;
end;

procedure ReadLeftOut;
begin
  var Found: TRuleStandstill;
  for var Text: string in GetEnvironmentVariable(ENV_RULES_LEFT_OUT).Split([PACK_ENTRY]) do
    if TRuleStandstill.Unpack(Text, Found) then GLeftOut:= GLeftOut + [Found];
end;

{ ---- the budget of a file -------------------------------------------------------------------- }
function RuleBudgetScaledMs(pBudgetMs: Integer; pSizeBytes: Int64): Integer;
begin
  Result:= pBudgetMs;
  if (pBudgetMs <= 0) or (pSizeBytes <= 0) then Exit;
  var Steps: Int64:= pSizeBytes div (Int64(RULE_BUDGET_SCALE_STEP_KB) * BYTES_PER_KB);
  Result:= pBudgetMs * Integer(Min(Steps + 1, RULE_BUDGET_SCALE_MAX));
end;

procedure RuleBudgetBeginFile(pBudgetMs: Integer; const pFile: string);
begin
  FreeAndNil(GClock);
  if (pBudgetMs <= 0) and (GLeftOut = nil) and (GSeams[False].Key + GSeams[True].Key = '') then Exit;
  GClock:= TRuleBudgetClock.Create(pBudgetMs, pFile);
end;

function RuleBudgetBeginCall(const pLane: string): Boolean;
begin
  if GClock = nil then Exit(True);
  var Key: string:= RULE_BUDGET_LANE_PREFIX + pLane;
  if GClock.IsSkipped(Key) then Exit(False);
  GClock.BeginCall(Key);
  Result:= True;
end;

function RuleBudgetEnter(const pRuleId: string): Boolean;
begin
  if GClock = nil then Exit(True);
  GClock.Switch(pRuleId);
  if GClock.IsSkipped(pRuleId) then Exit(False);
  GClock.Delay(pRuleId);
  Result:= True;
end;
procedure RuleBudgetEndCall;
begin
  if GClock <> nil then GClock.EndCall;
end;

function RuleBudgetIsSkipped(const pRuleId: string): Boolean;
begin
  Result:= (GClock <> nil) and GClock.IsSkipped(pRuleId);
end;

function RuleBudgetEndFile: TArray<TRuleBudgetSkip>;
begin
  Result:= nil;
  if GClock = nil then Exit;
  try
    GClock.EndCall;
    Result:= GClock.Skips;
  finally
    FreeAndNil(GClock);
  end;
end;

function RuleBudgetNoteMessage(const pSkips: TArray<TRuleBudgetSkip>; pBudgetMs: Integer): string;
begin
  var Parts: TArray<string>:= nil;
  var Ended: TArray<string>:= nil;
  for var S: TRuleBudgetSkip in pSkips do
    if S.Stopped <> '' then Ended:= Ended + [StoppedText(S.RuleId, S.Stopped, {pProject=}False)]
    else Parts:= Parts + [Format('%s (%d ms)', [S.RuleId, S.ElapsedMs])];
  if Parts <> nil then
    Ended:= [Format('%s exceeded the per-rule time budget of %d ms of processor time on this file and %s skipped for it; ' +
      'raise rule_time_budget_ms in the lint config (0 = off) or run with --no-budget to get its findings',
      [string.Join(', ', Parts), pBudgetMs, if Length(Parts) = 1 then 'was' else 'were'])] + Ended;
  Result:= string.Join('; ', Ended);
end;
{ parse limit }

function IsNearParseLimit(pSizeBytes: Int64; pLimitKB: Integer): Boolean;
begin
  if pLimitKB <= 0 then Exit(False);
  var Limit: Int64:= Int64(pLimitKB) * BYTES_PER_KB;
  Result:= (pSizeBytes <= Limit) and (pSizeBytes * PERCENT_WHOLE > Limit * (PERCENT_WHOLE - PARSE_LIMIT_WARN_PERCENT));
end;

function ParseLimitWarning(const pPath: string; pSizeBytes: Int64; pLimitKB: Integer): string;
begin
  Result:= Format('  WARN %s: %d KB is within %d%% of the parse limit (%d KB); a little more code and the unit is no longer indexed (settings.maxParseFileKB)',
    [pPath, pSizeBytes div BYTES_PER_KB, PARSE_LIMIT_WARN_PERCENT, pLimitKB]);
end;

initialization
  GLock:= TCriticalSection.Create;
  GSeams[False]:= SeamOf(ENV_RULE_BUDGET_TEST_SLEEP);
  GSeams[True] := SeamOf(ENV_RULE_BUDGET_TEST_WORK);
  GStandstill  := StrToInt64Def(GetEnvironmentVariable(ENV_RULE_TEST_STANDSTILL), 0);
  ReadLeftOut;

finalization
  GLock.Free;

end.
