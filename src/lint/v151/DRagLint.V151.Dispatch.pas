unit DRagLint.V151.Dispatch;

{ Wave v151 (1.51.0-alpha) lane FRAME: the ONE place that calls the fifteen v151
  rule-lane units, (1.52 FRAME F2) the eleven v152, (1.54) the five v154 and (1.56) the eight v156 ones. The CLI hooks call only this unit; the catalog learns the v151
  rows through TRuleCatalog's provider list (RegisterProviderRules), filled in
  this unit's initialization. The lane order below is fixed and alphabetical:
  APP CMP DFMA DFMB DS EXC MEM OO RTLCOLL RTLSTR STY THRA THRB TXT TYP, then the
  v152 lanes APP2 ATLA ATLB DEFAULTS DOCPOL FPS PROJ2 PTW RTTI5 UNCONN XCONST, then
  the v154 lanes DFM EXPR FLOW SCHEMA SQL, then the v156 lanes FACTA MEMA MEMB OOA1 OOA2
  OOB1 OOB2 THR.
  Owned by FRAME; a rule lane never edits it. }

interface

uses
  System.SysUtils
  , DRagLint.Core.Model
  , DRagLint.Lint.RuleCatalog
  , DRagLint.V151.Api
  ;

type
  /// <summary>Calls every v151 lane unit in a fixed order and merges their findings.</summary>
  /// <remarks>
  /// Stateless after unit initialization (the declaration list is built
  /// once there), so every method is safe to call from any thread the caller
  /// already lints on. With no lane declaring a rule, Wants is always False and
  /// the CLI hooks cost one boolean test per file. The one exception is the opt-in per-lane
  /// clock (SetProfiling, 1.68 LINTPERF3): lint-all turns it on under DRAGLINT_PROFILE on its single
  /// scan thread; while it is off no state is touched.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.LaneRulesOff (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.V151.Dispatch.finalization (DRagLint.V151.Dispatch.pas), [drag-lint]DRagLint.V151.Dispatch.initialization (DRagLint.V151.Dispatch.pas), [drag-lint]DRagLint.V151.Dispatch.RetryLane (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151Dispatch = class
  public
    /// <summary>Every declaration of every lane (new rules and host expansions), lane order.</summary>
    /// <returns>A copy of the start-up list.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.LaneRulesOff (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: Copy</para>
    /// <para>Returns: Copy(GDecls)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CatalogRows"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckFile"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckProject"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Decls: TArray<TV151RuleDecl>; static;
    /// <summary>The catalog rows of the NEW v151 rules (host expansions excluded).</summary>
    /// <returns>One TRuleInfo per vdkNewRule declaration, Source = 'builtin'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.initialization (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckFile"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckProject"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckRawBytes"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.Decls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CatalogRows: TArray<TRuleInfo>; static;
    /// <summary>Every rule id a lane may emit (new ids and host ids), lowercase.</summary>
    /// <returns>Distinct ids; empty while every lane is a stub.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: Copy</para>
    /// <para>Returns: Copy(GIds)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CatalogRows"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckFile"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckProject"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RuleIds: TArray<string>; static;
    /// <summary>Does this run need the v151 lanes at all?</summary>
    /// <param name="ANarrowRule">The run's --rule, '' for all.</param>
    /// <returns>False when no lane declares anything, or when --rule names an id no lane declares.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Returns: False</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CatalogRows"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckFile"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Wants(const ANarrowRule: string): Boolean; static;
    /// <summary>Per-file pass: every lane's CheckFile, then CheckRawBytes on the .pas, then
    /// (sibling form present) CheckDfm and CheckRawBytes on the .dfm.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>All findings, narrowed to ACtx.NarrowRule.</returns>
    /// <remarks>
    /// An exception in one lane is reported on stderr and that lane's
    /// findings for this file are dropped; the other lanes still run.
    /// The per-rule time budget is scaled by the size of the unit PLUS its sibling form file (v169 DFMFLAKY).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Core.LintBudget.RuleBudgetBeginFile, DRagLint.Core.LintBudget.RuleBudgetConfiguredMs, DRagLint.Core.LintBudget.RuleBudgetEffectiveMs, DRagLint.Core.LintBudget.RuleBudgetScaledMs, DRagLint.Lint.Config.TLintConfig.RuleTimeBudgetMs, DRagLint.V151.Api.V151Narrow, DRagLint.V151.Dispatch.Budgeted, DRagLint.V151.Dispatch.ChargeLane, DRagLint.V151.Dispatch.CloseBudget, DRagLint.V151.Dispatch.LaneStamp (+7 more)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.LintBudget.RuleBudgetBeginFile"/>
    /// <seealso cref="DRagLint.Core.LintBudget.RuleBudgetConfiguredMs"/>
    /// <seealso cref="DRagLint.Core.LintBudget.RuleBudgetEffectiveMs"/>
    /// <seealso cref="DRagLint.Core.LintBudget.RuleBudgetScaledMs"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.RuleTimeBudgetMs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Every lane's CheckDfm for ACtx.DfmPath (nil when there is no sibling form).</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Findings, narrowed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Narrow, DRagLint.V151.Dispatch.Budgeted, DRagLint.V151.Dispatch.ChargeLane, DRagLint.V151.Dispatch.LaneStamp, DRagLint.V151.Dispatch.LaneWanted, DRagLint.V151.Dispatch.OnlyRule, DRagLint.V151.Dispatch.RetryLane</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Narrow"/>
    /// <seealso cref="DRagLint.V151.Dispatch.Budgeted"/>
    /// <seealso cref="DRagLint.V151.Dispatch.ChargeLane"/>
    /// <seealso cref="DRagLint.V151.Dispatch.LaneStamp"/>
    /// <seealso cref="DRagLint.V151.Dispatch.LaneWanted"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Every lane's CheckRawBytes for one file's bytes.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">ACtx.Path or ACtx.DfmPath; read from disk here.</param>
    /// <returns>Findings, narrowed; nil when the file cannot be read.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Core.Encoding.TSourceFile.Report, DRagLint.V151.Api.V151Narrow, DRagLint.V151.Dispatch.Budgeted, DRagLint.V151.Dispatch.ChargeLane, DRagLint.V151.Dispatch.LaneStamp, DRagLint.V151.Dispatch.LaneWanted, DRagLint.V151.Dispatch.OnlyRule, DRagLint.V151.Dispatch.RetryLane, System.SysUtils.ExtractFileName, System.SysUtils.Format/2, Writeln</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.Report"/>
    /// <seealso cref="DRagLint.V151.Api.V151Narrow"/>
    /// <seealso cref="DRagLint.V151.Dispatch.Budgeted"/>
    /// <seealso cref="DRagLint.V151.Dispatch.ChargeLane"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string): TArray<TLintFinding>; static;
    /// <summary>Project-wide pass (lint-all): every lane's CheckProject.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Findings, narrowed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Core.LintBudget.RuleWatchEnter, DRagLint.Core.LintBudget.RuleWatchRestore, DRagLint.V151.Api.V151Narrow, DRagLint.V151.Dispatch.ChargeLane, DRagLint.V151.Dispatch.LaneStamp, DRagLint.V151.Dispatch.LeftOut, DRagLint.V151.Dispatch.OnlyProjectRule, DRagLint.V151.Dispatch.ProjectLaneWanted, DRagLint.V151.Dispatch.RetryLane, DRagLint.V300.VisualRun.TVisualSharing.Close, DRagLint.V300.VisualRun.TVisualSharing.Open</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.LintBudget.RuleWatchEnter"/>
    /// <seealso cref="DRagLint.Core.LintBudget.RuleWatchRestore"/>
    /// <seealso cref="DRagLint.V151.Api.V151Narrow"/>
    /// <seealso cref="DRagLint.V151.Dispatch.ChargeLane"/>
    /// <seealso cref="DRagLint.V151.Dispatch.LaneStamp"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
    /// <summary>Runs rules one at a time, so that a rule that raises costs only its own findings.</summary>
    /// <param name="AIds">The rules.</param>
    /// <param name="ARun">Runs the group for one rule; findings of other rules in its answer are left out.</param>
    /// <param name="AFailed">Called with the rule and the exception for each rule that raised.</param>
    /// <returns>The findings of the rules that ran, in the order of AIds.</returns>
    /// <remarks>Used after a whole group raised: a second run is paid only then.</remarks>
    class function RuleByRule(const AIds: TArray<string>; const ARun: TFunc<string, TArray<TLintFinding>>;
      const AFailed: TProc<string, Exception>): TArray<TLintFinding>; static;
    /// <summary>1.68 LINTPERF3: switches the per-lane wall-clock accounting of CheckFile / CheckDfm /
    /// CheckRawBytes (per file) and CheckProject on or off and clears what was accounted.</summary>
    /// <param name="AOn">True to account (lint-all under DRAGLINT_PROFILE); False stops and clears.</param>
    /// <remarks>
    /// Off by default: the dispatch then reads no clock. Not thread-safe, like the dispatch.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.V151.Dispatch.finalization (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.SysUtils.FreeAndNil</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.SysUtils.FreeAndNil"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CatalogRows"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.Dispatch.TV151Dispatch.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetProfiling(AOn: Boolean); static;
    /// <summary>1.68 LINTPERF3: the accounted lanes, costliest first, one line each:
    /// lane name, seconds and calls -- what the lint-all profile prints under its per-file and
    /// v151-project rows, which were a single number for all lanes before.</summary>
    /// <param name="AProject">True for the CheckProject pass, False for the per-file passes.</param>
    /// <param name="ATop">At most this many lanes; the rest are summed into one line.</param>
    /// <returns>Formatted lines without indentation; empty when profiling is off or nothing ran.</returns>
    class function ProfileLines(AProject: Boolean; ATop: Integer): TArray<string>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.Generics.Collections
  , System.Generics.Defaults
  , System.Diagnostics
  , System.IOUtils
  , DRagLint.Lint.RuleGuard
  , DRagLint.Core.LintBudget  // dl:unit DRagLint.Core.LintBudget accepted -- 1.52 BUDGET: the frame drives the per-rule budget clock and emits its rule-skipped-budget note, so the ids travel with the clock
  , DRagLint.V151.APP
  , DRagLint.V151.CMP
  , DRagLint.V151.DFMA
  , DRagLint.V151.DFMB
  , DRagLint.V151.DS
  , DRagLint.V151.EXC
  , DRagLint.V151.MEM
  , DRagLint.V151.OO
  , DRagLint.V151.RTLCOLL
  , DRagLint.V151.RTLSTR
  , DRagLint.V151.STY
  , DRagLint.V151.THRA
  , DRagLint.V151.THRB
  , DRagLint.V151.TXT
  , DRagLint.V151.TYP
  , DRagLint.V152.APP2
  , DRagLint.V152.ATLA
  , DRagLint.V152.ATLB
  , DRagLint.V152.DEFAULTS
  , DRagLint.V152.DOCPOL
  , DRagLint.V152.FPS
  , DRagLint.V152.PROJ2
  , DRagLint.V152.PTW
  , DRagLint.V152.RTTI5
  , DRagLint.V152.UNCONN
  , DRagLint.V152.XCONST
  , DRagLint.V154.DFM
  , DRagLint.V154.EXPR
  , DRagLint.V154.FLOW
  , DRagLint.V154.SCHEMA
  , DRagLint.V220.TypedRules2
  , DRagLint.V154.SQL
  , DRagLint.V156.FACTA
  , DRagLint.V156.G32
  , DRagLint.V156.MEMA
  , DRagLint.V156.MEMB
  , DRagLint.V156.DFMR
  , DRagLint.V156.OOA1
  , DRagLint.V156.OOA2
  , DRagLint.V156.OOB1
  , DRagLint.V156.OOB2
  , DRagLint.V156.THR
  , DRagLint.V163.SMELL
  , DRagLint.V164.DI.Project
  , V164.DI.Ast
  , DRagLint.V164.Sonar
  , DRagLint.V165.RCA
  , DRagLint.V165.RCB
  , DRagLint.V165.RCC
  , DRagLint.V166.RCE1
  , DRagLint.V166.RCE2
  , DRagLint.V165.RCD
  , DRagLint.V165.Sonar2
  , DRagLint.V166.R4
  , DRagLint.V165.DivZeroFlow
  , DRagLint.V164.NOUI
  , DRagLint.V164.EnumCand
  , DRagLint.V165.EnumRules
  , DRagLint.V165.REPO.Ext
  , DRagLint.V165.REPO.Ext2
  , DRagLint.V164.REPO.Dfm
  , DRagLint.V164.REPO.Lookup
  , DRagLint.V167.RCG2
  , DRagLint.V166.VariantPunning
  , DRagLint.V167.RCG1
  , DRagLint.V167.RCG3
  , DRagLint.V167.RCG4
  , DRagLint.V167.RCF3
  , DRagLint.V167.RCF2
  , DRagLint.V167.RCF1
  , DRagLint.V167.DataModule
  , DRagLint.V168.SCA
  , DRagLint.V169.ConstStr
  , DRagLint.V169.RcH1
  , DRagLint.V169.RcH2
  , DRagLint.V169.AliasRules
  , DRagLint.V169.Sonar4
  , DRagLint.V200.SqlRules
  , DRagLint.V210.BugShapes
  , DRagLint.V210.ThreadRules
  , DRagLint.V210.LockRules
  , DRagLint.V210.SecretFiles
  , DRagLint.V280.FontRules
  , DRagLint.V290.ProofRules
  , DRagLint.V280.FontFiles
  , DRagLint.V290.SilentShapes
  , DRagLint.V290.LocalRules
  , DRagLint.V290.OtherShapes
  , DRagLint.V290.DprForms
  , DRagLint.V230.LabelFocus
  , DRagLint.V270.PathRules
  , DRagLint.V290.NewaRules
  , DRagLint.V300.VisualCut
  , DRagLint.V300.VisualOutside
  , DRagLint.V300.VisualLoad
  , DRagLint.V300.VisualOverlap
  , DRagLint.V300.VisualIdeas
  , DRagLint.V311.FaultRules
  , DRagLint.V311.MessageRules
  , DRagLint.V311.UiRules
  , DRagLint.V311.UiRulesB
  , DRagLint.V311.WordingRules
  , DRagLint.V312.FontSizeRules
  , DRagLint.V313.ComponentNames
  , DRagLint.V313.OldBevels
  , DRagLint.V313.AllowedFonts
  , DRagLint.V300.StyleCode
  , DRagLint.V300.VisualRun
  , DRagLint.V290.NewbRules
  , DRagLint.V300.OwnFaults
  , DRagLint.V311.ScanRules
  , DRagLint.V312.TypedSql
  , DRagLint.V311.SystemCalls
  , DRagLint.V314.GapRules
  , DRagLint.V314.RepoValueRules
  , DRagLint.V315.SensitiveFields
  , DRagLint.V314.RepoQueryRules
  , DRagLint.V315.ThreadRules
  , DRagLint.V200.RuleSec2
  , DRagLint.V171.RuleRes
  , DRagLint.V210.Modern
  , DRagLint.V210.RootDelete
  , DRagLint.V210.RegexInLoop
  , DRagLint.V210.NotImplemented
  , DRagLint.V210.LastError
  , DRagLint.V210.HResult
  , DRagLint.V210.EvalOrder
  , DRagLint.V210.DroppedFresh
  , DRagLint.V210.DataShapes
  , DRagLint.V210.NumRules
  , DRagLint.V210.SchemaRules
  ;

type
  TFileCheck  = reference to function(const ACtx: TV151FileCtx): TArray<TLintFinding>;
  TBytesCheck = reference to function(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;
  TProjCheck  = reference to function(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
  TCatalogFn  = reference to procedure(const ADecls: TList<TV151RuleDecl>);

  { One lane's five entry points, so the fixed order is written exactly once. }
  TLaneEntry = record
    Name   : string;
    Catalog: TCatalogFn;
    OnFile : TFileCheck;
    OnDfm  : TFileCheck;
    OnBytes: TBytesCheck;
    OnProj : TProjCheck;
    Ids    : TArray<string>; { the rules its catalog declares; BuildDecls fills it }
  end;

  { 1.68 LINTPERF3: one lane's accounted wall clock. }
  TLaneCost = record
    Ticks: Int64;
    Calls: Int64;
  end;

var
  GLanes: TArray<TLaneEntry>;
  GDecls: TArray<TV151RuleDecl>;
  GIds  : TArray<string>;
  GFileCost: TDictionary<string, TLaneCost>;  { nil = profiling off }
  GProjCost: TDictionary<string, TLaneCost>;

{ Charges the time since AT0 to ALane (no-op while profiling is off). }
procedure ChargeLane(ACost: TDictionary<string, TLaneCost>; const ALane: string; AT0: Int64);
var
  C: TLaneCost;
begin
  if ACost = nil then Exit;
  if not ACost.TryGetValue(ALane, C) then C:= Default(TLaneCost);
  Inc(C.Ticks, TStopwatch.GetTimeStamp - AT0);
  Inc(C.Calls);
  ACost.AddOrSetValue(ALane, C);
end;

function LaneStamp: Int64;
begin
  Result:= if GFileCost = nil then 0 else TStopwatch.GetTimeStamp;
end;

function Lane(const AName: string; const ACatalog: TCatalogFn; const AOnFile, AOnDfm: TFileCheck;
  const AOnBytes: TBytesCheck; const AOnProj: TProjCheck): TLaneEntry;
begin
  Result.Name   := AName;
  Result.Catalog:= ACatalog;
  Result.OnFile := AOnFile;
  Result.OnDfm  := AOnDfm;
  Result.OnBytes:= AOnBytes;
  Result.OnProj := AOnProj;
end;

{ Per-file / raw-byte entry point of a lane that checks the project only (v164 REPODFM). }
function NoFileCheck(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
end;

{ Raw-byte entry point of a lane that checks the project only (v164 REPODFM). }
function NoBytesCheck(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
end;

{ Project-wide entry point of a lane that checks single files only. }
{ Project entry point of a lane that checks single files only (2.1 rules). }
{ Project-wide entry point of a lane that checks single files only (2.1 NUM210). }
function NoProjectCheck(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
end;

procedure BuildLanes;
begin
  GLanes:= [
    Lane('APP',     TV151APPRules.Catalog,     TV151APPRules.CheckFile,     TV151APPRules.CheckDfm,     TV151APPRules.CheckRawBytes,     TV151APPRules.CheckProject),
    Lane('CMP',     TV151CMPRules.Catalog,     TV151CMPRules.CheckFile,     TV151CMPRules.CheckDfm,     TV151CMPRules.CheckRawBytes,     TV151CMPRules.CheckProject),
    Lane('DFMA',    TV151DFMARules.Catalog,    TV151DFMARules.CheckFile,    TV151DFMARules.CheckDfm,    TV151DFMARules.CheckRawBytes,    TV151DFMARules.CheckProject),
    Lane('DFMB',    TV151DFMBRules.Catalog,    TV151DFMBRules.CheckFile,    TV151DFMBRules.CheckDfm,    TV151DFMBRules.CheckRawBytes,    TV151DFMBRules.CheckProject),
    Lane('DS',      TV151DSRules.Catalog,      TV151DSRules.CheckFile,      TV151DSRules.CheckDfm,      TV151DSRules.CheckRawBytes,      TV151DSRules.CheckProject),
    Lane('EXC',     TV151EXCRules.Catalog,     TV151EXCRules.CheckFile,     TV151EXCRules.CheckDfm,     TV151EXCRules.CheckRawBytes,     TV151EXCRules.CheckProject),
    Lane('MEM',     TV151MEMRules.Catalog,     TV151MEMRules.CheckFile,     TV151MEMRules.CheckDfm,     TV151MEMRules.CheckRawBytes,     TV151MEMRules.CheckProject),
    Lane('OO',      TV151OORules.Catalog,      TV151OORules.CheckFile,      TV151OORules.CheckDfm,      TV151OORules.CheckRawBytes,      TV151OORules.CheckProject),
    Lane('RTLCOLL', TV151RTLCOLLRules.Catalog, TV151RTLCOLLRules.CheckFile, TV151RTLCOLLRules.CheckDfm, TV151RTLCOLLRules.CheckRawBytes, TV151RTLCOLLRules.CheckProject),
    Lane('RTLSTR',  TV151RTLSTRRules.Catalog,  TV151RTLSTRRules.CheckFile,  TV151RTLSTRRules.CheckDfm,  TV151RTLSTRRules.CheckRawBytes,  TV151RTLSTRRules.CheckProject),
    Lane('STY',     TV151STYRules.Catalog,     TV151STYRules.CheckFile,     TV151STYRules.CheckDfm,     TV151STYRules.CheckRawBytes,     TV151STYRules.CheckProject),
    Lane('THRA',    TV151THRARules.Catalog,    TV151THRARules.CheckFile,    TV151THRARules.CheckDfm,    TV151THRARules.CheckRawBytes,    TV151THRARules.CheckProject),
    Lane('THRB',    TV151THRBRules.Catalog,    TV151THRBRules.CheckFile,    TV151THRBRules.CheckDfm,    TV151THRBRules.CheckRawBytes,    TV151THRBRules.CheckProject),
    Lane('TXT',     TV151TXTRules.Catalog,     TV151TXTRules.CheckFile,     TV151TXTRules.CheckDfm,     TV151TXTRules.CheckRawBytes,     TV151TXTRules.CheckProject),
    Lane('TYP',     TV151TYPRules.Catalog,     TV151TYPRules.CheckFile,     TV151TYPRules.CheckDfm,     TV151TYPRules.CheckRawBytes,     TV151TYPRules.CheckProject),
    // v152 lanes (1.52.0-alpha, FRAME F2): same provider mechanism, alphabetical after the v151 block.
    Lane('APP2',     TV152APP2Rules.Catalog, TV152APP2Rules.CheckFile, TV152APP2Rules.CheckDfm, TV152APP2Rules.CheckRawBytes, TV152APP2Rules.CheckProject),
    Lane('ATLA',     TV152ATLARules.Catalog, TV152ATLARules.CheckFile, TV152ATLARules.CheckDfm, TV152ATLARules.CheckRawBytes, TV152ATLARules.CheckProject),
    Lane('ATLB',     TV152ATLBRules.Catalog, TV152ATLBRules.CheckFile, TV152ATLBRules.CheckDfm, TV152ATLBRules.CheckRawBytes, TV152ATLBRules.CheckProject),
    Lane('DEFAULTS', TV152DEFAULTSRules.Catalog, TV152DEFAULTSRules.CheckFile, TV152DEFAULTSRules.CheckDfm, TV152DEFAULTSRules.CheckRawBytes, TV152DEFAULTSRules.CheckProject),
    Lane('DOCPOL',   TV152DOCPOLRules.Catalog, TV152DOCPOLRules.CheckFile, TV152DOCPOLRules.CheckDfm, TV152DOCPOLRules.CheckRawBytes, TV152DOCPOLRules.CheckProject),
    Lane('FPS',      TV152FPSRules.Catalog, TV152FPSRules.CheckFile, TV152FPSRules.CheckDfm, TV152FPSRules.CheckRawBytes, TV152FPSRules.CheckProject),
    Lane('PROJ2',    TV152PROJ2Rules.Catalog, TV152PROJ2Rules.CheckFile, TV152PROJ2Rules.CheckDfm, TV152PROJ2Rules.CheckRawBytes, TV152PROJ2Rules.CheckProject),
    Lane('PTW',      TV152PTWRules.Catalog, TV152PTWRules.CheckFile, TV152PTWRules.CheckDfm, TV152PTWRules.CheckRawBytes, TV152PTWRules.CheckProject),
    Lane('RTTI5',    TV152RTTI5Rules.Catalog, TV152RTTI5Rules.CheckFile, TV152RTTI5Rules.CheckDfm, TV152RTTI5Rules.CheckRawBytes, TV152RTTI5Rules.CheckProject),
    Lane('UNCONN',   TV152UNCONNRules.Catalog, TV152UNCONNRules.CheckFile, TV152UNCONNRules.CheckDfm, TV152UNCONNRules.CheckRawBytes, TV152UNCONNRules.CheckProject),
    Lane('XCONST',   TV152XCONSTRules.Catalog, TV152XCONSTRules.CheckFile, TV152XCONSTRules.CheckDfm, TV152XCONSTRules.CheckRawBytes, TV152XCONSTRules.CheckProject),
    // v154 lanes (1.54.0-alpha): same provider mechanism, alphabetical after the v152 block.
    Lane('DFM',      TV154DFMRules.Catalog, TV154DFMRules.CheckFile, TV154DFMRules.CheckDfm, TV154DFMRules.CheckRawBytes, TV154DFMRules.CheckProject),
    Lane('EXPR',     TV154EXPRRules.Catalog, TV154EXPRRules.CheckFile, TV154EXPRRules.CheckDfm, TV154EXPRRules.CheckRawBytes, TV154EXPRRules.CheckProject),
    Lane('FLOW',     TV154FLOWRules.Catalog, TV154FLOWRules.CheckFile, TV154FLOWRules.CheckDfm, TV154FLOWRules.CheckRawBytes, TV154FLOWRules.CheckProject),
    Lane('SCHEMA',   TV154SCHEMARules.Catalog, TV154SCHEMARules.CheckFile, TV154SCHEMARules.CheckDfm, TV154SCHEMARules.CheckRawBytes, TV154SCHEMARules.CheckProject),
    Lane('TYPED2',   TV220TypedRules2.Catalog, TV220TypedRules2.CheckFile, TV220TypedRules2.CheckDfm, TV220TypedRules2.CheckRawBytes, TV220TypedRules2.CheckProject),
    Lane('SQL',      TV154SQLRules.Catalog, TV154SQLRules.CheckFile, TV154SQLRules.CheckDfm, TV154SQLRules.CheckRawBytes, TV154SQLRules.CheckProject),
    // v156 lanes (1.56.0-alpha): same provider mechanism, alphabetical after the v154 block. Scaffolds: no rule declared yet.
    Lane('DFMR',   TV156DFMRRules.Catalog, TV156DFMRRules.CheckFile, TV156DFMRRules.CheckDfm, TV156DFMRRules.CheckRawBytes, TV156DFMRRules.CheckProject),
    Lane('FACTA',  TV156FACTARules.Catalog, TV156FACTARules.CheckFile, TV156FACTARules.CheckDfm, TV156FACTARules.CheckRawBytes, TV156FACTARules.CheckProject),
    Lane('G32',    TV156G32Rules.Catalog, TV156G32Rules.CheckFile, TV156G32Rules.CheckDfm, TV156G32Rules.CheckRawBytes, TV156G32Rules.CheckProject),
    Lane('MEMA',   TV156MEMARules.Catalog, TV156MEMARules.CheckFile, TV156MEMARules.CheckDfm, TV156MEMARules.CheckRawBytes, TV156MEMARules.CheckProject),
    Lane('MEMB',   TV156MEMBRules.Catalog, TV156MEMBRules.CheckFile, TV156MEMBRules.CheckDfm, TV156MEMBRules.CheckRawBytes, TV156MEMBRules.CheckProject),
    Lane('OOA1',   TV156OOA1Rules.Catalog, TV156OOA1Rules.CheckFile, TV156OOA1Rules.CheckDfm, TV156OOA1Rules.CheckRawBytes, TV156OOA1Rules.CheckProject),
    Lane('OOA2',   TV156OOA2Rules.Catalog, TV156OOA2Rules.CheckFile, TV156OOA2Rules.CheckDfm, TV156OOA2Rules.CheckRawBytes, TV156OOA2Rules.CheckProject),
    Lane('OOB1',   TV156OOB1Rules.Catalog, TV156OOB1Rules.CheckFile, TV156OOB1Rules.CheckDfm, TV156OOB1Rules.CheckRawBytes, TV156OOB1Rules.CheckProject),
    Lane('OOB2',   TV156OOB2Rules.Catalog, TV156OOB2Rules.CheckFile, TV156OOB2Rules.CheckDfm, TV156OOB2Rules.CheckRawBytes, TV156OOB2Rules.CheckProject),
    Lane('THR',    TV156THRRules.Catalog, TV156THRRules.CheckFile, TV156THRRules.CheckDfm, TV156THRRules.CheckRawBytes, TV156THRRules.CheckProject),
    // v163 lanes (1.63.0-alpha): same provider mechanism.
    Lane('SMELL',  TV163SmellRules.Catalog, TV163SmellRules.CheckFile, TV163SmellRules.CheckDfm, TV163SmellRules.CheckRawBytes, TV163SmellRules.CheckProject),
    // v164 lanes (1.64.0-alpha): same provider mechanism. REPODFM is project-wide only (no per-file entry points).
    Lane('DIPROJ',   TV164DIProjectRules.Catalog, TV164DIProjectRules.CheckFile, TV164DIProjectRules.CheckDfm, TV164DIProjectRules.CheckRawBytes, TV164DIProjectRules.CheckProject),
    Lane('DIAST',    TV164DiAstRules.Catalog, TV164DiAstRules.CheckFile, TV164DiAstRules.CheckDfm, TV164DiAstRules.CheckRawBytes, TV164DiAstRules.CheckProject),
    Lane('ENUMCAND', TV164EnumCandRules.Catalog, TV164EnumCandRules.CheckFile, TV164EnumCandRules.CheckDfm, TV164EnumCandRules.CheckRawBytes, TV164EnumCandRules.CheckProject),
    Lane('NOUI',     TV164NoUiRules.Catalog, TV164NoUiRules.CheckFile, TV164NoUiRules.CheckDfm, TV164NoUiRules.CheckRawBytes, TV164NoUiRules.CheckProject),
    Lane('REPODFM',  TV164REPODfmRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV164REPODfmRules.CheckProject),
    Lane('REPOLOOKUP', TV164RepoLookupRules.Catalog, TV164RepoLookupRules.CheckFile, TV164RepoLookupRules.CheckDfm, TV164RepoLookupRules.CheckRawBytes, TV164RepoLookupRules.CheckProject),
    Lane('SONAR',    TV164SonarRules.Catalog, TV164SonarRules.CheckFile, TV164SonarRules.CheckDfm, TV164SonarRules.CheckRawBytes, TV164SonarRules.CheckProject),
    // v165 lanes (1.65.0-alpha): same provider mechanism.
    Lane('RCA',      TV165RCARules.Catalog, TV165RCARules.CheckFile, TV165RCARules.CheckDfm, TV165RCARules.CheckRawBytes, TV165RCARules.CheckProject),
    Lane('RCC',      TV165RCCRules.Catalog, TV165RCCRules.CheckFile, TV165RCCRules.CheckDfm, TV165RCCRules.CheckRawBytes, TV165RCCRules.CheckProject),
    Lane('RCE1',     TV166RCE1Rules.Catalog, TV166RCE1Rules.CheckFile, TV166RCE1Rules.CheckDfm, TV166RCE1Rules.CheckRawBytes, TV166RCE1Rules.CheckProject),
    Lane('RCE2',     TV166RCE2Rules.Catalog, TV166RCE2Rules.CheckFile, TV166RCE2Rules.CheckDfm, TV166RCE2Rules.CheckRawBytes, TV166RCE2Rules.CheckProject),
    Lane('RCB',      TV165RCBRules.Catalog, TV165RCBRules.CheckFile, TV165RCBRules.CheckDfm, TV165RCBRules.CheckRawBytes, NoProjectCheck),
    Lane('RCD',      TV165RCDRules.Catalog, TV165RCDRules.CheckFile, TV165RCDRules.CheckDfm, TV165RCDRules.CheckRawBytes, TV165RCDRules.CheckProject),
    Lane('SONAR2',   TV165Sonar2Rules.Catalog, TV165Sonar2Rules.CheckFile, TV165Sonar2Rules.CheckDfm, TV165Sonar2Rules.CheckRawBytes, TV165Sonar2Rules.CheckProject),
    Lane('ENUMRULES', TV165EnumRules.Catalog, TV165EnumRules.CheckFile, TV165EnumRules.CheckDfm, TV165EnumRules.CheckRawBytes, TV165EnumRules.CheckProject),
    Lane('REPOEXT',  TV165RepoExtRules.Catalog, TV165RepoExtRules.CheckFile, TV165RepoExtRules.CheckDfm, TV165RepoExtRules.CheckRawBytes, TV165RepoExtRules.CheckProject),
    Lane('REPOEXT2', TV165RepoExt2Rules.Catalog, TV165RepoExt2Rules.CheckFile, TV165RepoExt2Rules.CheckDfm, TV165RepoExt2Rules.CheckRawBytes, TV165RepoExt2Rules.CheckProject),
    Lane('DIVZFLOW', TV165DivZeroFlowRules.Catalog, TV165DivZeroFlowRules.CheckFile, TV165DivZeroFlowRules.CheckDfm, TV165DivZeroFlowRules.CheckRawBytes, TV165DivZeroFlowRules.CheckProject),
    // v167 lane RC-G2: same provider mechanism.
    Lane('RCG2',     TV167RCG2Rules.Catalog, TV167RCG2Rules.CheckFile, TV167RCG2Rules.CheckDfm, TV167RCG2Rules.CheckRawBytes, TV167RCG2Rules.CheckProject),
    // v166 lanes (1.66.0-alpha): same provider mechanism.
    Lane('R4',       TV166R4Rules.Catalog, TV166R4Rules.CheckFile, TV166R4Rules.CheckDfm, TV166R4Rules.CheckRawBytes, TV166R4Rules.CheckProject),
    Lane('VRPUN',    TV166VariantPunningRules.Catalog, TV166VariantPunningRules.CheckFile, TV166VariantPunningRules.CheckDfm, TV166VariantPunningRules.CheckRawBytes, TV166VariantPunningRules.CheckProject),
    // v167 lanes: same provider mechanism.
    Lane('RCG1',     TV167RCG1Rules.Catalog, TV167RCG1Rules.CheckFile, TV167RCG1Rules.CheckDfm, TV167RCG1Rules.CheckRawBytes, TV167RCG1Rules.CheckProject),
    Lane('RCG3',     TV167RCG3Rules.Catalog, TV167RCG3Rules.CheckFile, TV167RCG3Rules.CheckDfm, TV167RCG3Rules.CheckRawBytes, TV167RCG3Rules.CheckProject),
    Lane('RCG4',     TV167RCG4Rules.Catalog, TV167RCG4Rules.CheckFile, TV167RCG4Rules.CheckDfm, TV167RCG4Rules.CheckRawBytes, TV167RCG4Rules.CheckProject),
    Lane('RCF3',     TV167RCF3Rules.Catalog, TV167RCF3Rules.CheckFile, TV167RCF3Rules.CheckDfm, TV167RCF3Rules.CheckRawBytes, TV167RCF3Rules.CheckProject),
    Lane('RCF2',     TV167RCF2Rules.Catalog, TV167RCF2Rules.CheckFile, TV167RCF2Rules.CheckDfm, TV167RCF2Rules.CheckRawBytes, TV167RCF2Rules.CheckProject),
    // v167 lanes (1.67.0-alpha): same provider mechanism.
    Lane('RCF1',     TV167RCF1Rules.Catalog, TV167RCF1Rules.CheckFile, TV167RCF1Rules.CheckDfm, TV167RCF1Rules.CheckRawBytes, TV167RCF1Rules.CheckProject),
    // v167 lanes (1.67.0-alpha): same provider mechanism. DATAMOD is project-wide only (no per-file entry points).
    Lane('DATAMOD',  TV167DataModuleRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV167DataModuleRules.CheckProject),
    // v168 lane SCAGAPS (1.68): the StaticCodeAnalyser gap rules (encoding, param names, inherited twice).
    Lane('SCAGAPS',  TV168SCARules.Catalog, TV168SCARules.CheckFile, TV168SCARules.CheckDfm, TV168SCARules.CheckRawBytes, TV168SCARules.CheckProject),
    // v169 lane CONSTSTR-RULE: const-string-param-mutated.
    Lane('CONSTSTR', TV169ConstStrRules.Catalog, TV169ConstStrRules.CheckFile, TV169ConstStrRules.CheckDfm, TV169ConstStrRules.CheckRawBytes, TV169ConstStrRules.CheckProject),
    // v169 lane RC-H-1 (1.69): implicit-ansi-string-conversion, inconsistent-lock-protection (both OFF, need --db).
    Lane('RCH1',     TV169RcH1Rules.Catalog, TV169RcH1Rules.CheckFile, TV169RcH1Rules.CheckDfm, TV169RcH1Rules.CheckRawBytes, TV169RcH1Rules.CheckProject),
    // v169 lane RC-H-2 (1.69): setlength-uninitialized-read, thread-writes-global-unlocked (both OFF, need --db).
    Lane('RCH2',     TV169RcH2Rules.Catalog, TV169RcH2Rules.CheckFile, TV169RcH2Rules.CheckDfm, TV169RcH2Rules.CheckRawBytes, TV169RcH2Rules.CheckProject),
    // v169 lane READ169-ALIAS (1.69): interface-object-mixing-across-routines (OFF, needs --db; reads the G-57 alias facts).
    Lane('ALIASMIX', TV169AliasRules.Catalog, TV169AliasRules.CheckFile, NoFileCheck, NoBytesCheck, TV169AliasRules.CheckProject),
    // v169 lane SONAR-4 (1.69): secret-in-config-file (SQ-4), sent-not-handled (G-71, lint-all --counterpart-db).
    Lane('SONAR4',   TV169Sonar4Rules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV169Sonar4Rules.CheckProject),
    // 2.0: SQL text rules over Pascal strings, form properties and .sql files.
    Lane('SQLTEXT',  TV200SqlRules.Catalog, TV200SqlRules.CheckFile, TV200SqlRules.CheckDfm, NoBytesCheck, TV200SqlRules.CheckProject),
    // v210 (2.1) bug shapes: one unit per rule behind one provider.
    Lane('BUGSHAPE', TV210BugShapeRules.Catalog, TV210BugShapeRules.CheckFile, NoFileCheck, NoBytesCheck, TV210BugShapeRules.CheckProject),
    // 2.1 thread rules (need --db).
    Lane('THREADS',  TV210ThreadRules.Catalog, TV210ThreadRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    // 2.1 lock misuse: lock-release-kind-mismatch, lock-empty-region, lock-record-copied, lock-on-unsuitable-object (need --db).
    Lane('LOCKS',    TV210LockRules.Catalog, TV210LockRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    // 2.1 N41: secrets by key name in config files (project-wide) and secret reads with no decryption (per file); both OFF.
    Lane('SECFILES', TV210SecretFilesRules.Catalog, TV210SecretFilesRules.CheckFile, NoFileCheck, NoBytesCheck, TV210SecretFilesRules.CheckProject),
    // 2.8 FONTLIC28: fonts a PC may not have (form and code), and font files that go out with the program (also setup scripts); all OFF.
    Lane('FONTS',    TV280FontRules.Catalog, TV280FontRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('FONTFILES', TV280FontFileRules.Catalog, TV280FontFileRules.CheckFile, NoFileCheck, NoBytesCheck, TV280FontFileRules.CheckProject),
    // 2.9 W3-1: more shapes for six older rules; no rule of its own.
    Lane('SILENT29', TV290SilentShapes.Catalog, TV290SilentShapes.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('LOCAL29', TV290LocalRules.Catalog, TV290LocalRules.CheckFile, NoFileCheck, NoBytesCheck, TV290LocalRules.CheckProject),
    Lane('PROOF29',  TV290ProofRules.Catalog, TV290ProofRules.CheckFile, NoFileCheck, NoBytesCheck, TV290ProofRules.CheckProject),
    // 2.9 W3-2: more shapes for double-free and needless-exit; no rule of its own.
    Lane('OTHER29', TV290OtherShapes.Catalog, TV290OtherShapes.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('DPRFORM29', TV290DprForms.Catalog, TV290DprForms.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    // 2.3 LABELFOCUS23: label-accelerator-without-focuscontrol (form file only).
    Lane('LABELFOCUS', TV230LabelFocusRules.Catalog, NoFileCheck, TV230LabelFocusRules.CheckDfm, NoBytesCheck, NoProjectCheck),
    // 2.7: user-input-inside-transaction, ui-handler-reaches-blocking-wait; 2.8: main-thread-deadlock and
    // waitfor-synchronize-deadlock (project-wide, over resolved calls).
    Lane('NEWA29',   TV290NewaRules.Catalog, NoFileCheck, TV290NewaRules.CheckDfm, NoBytesCheck, TV290NewaRules.CheckProject),
    Lane('NEWB29',   TV290NewbRules.Catalog, TV290NewbRules.CheckFile, NoFileCheck, NoBytesCheck, TV290NewbRules.CheckProject),
    Lane('SCANRULES', TV311ScanRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV311ScanRules.CheckProject),
    Lane('TYPEDSQL', TV312TypedSqlRules.Catalog, TV312TypedSqlRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('SYSCALLS', TV311SystemCallRules.Catalog, TV311SystemCallRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('GAPS314', TV314GapRules.Catalog, TV314GapRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('REPOVALUES', TV314RepoValueRules.Catalog, TV314RepoValueRules.CheckFile, TV314RepoValueRules.CheckDfm, NoBytesCheck, TV314RepoValueRules.CheckProject),
    Lane('SENSITIVE315', TV315SensitiveRules.Catalog, TV315SensitiveRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('REPOQUERIES', TV314RepoQueryRules.Catalog, TV314RepoQueryRules.CheckFile, TV314RepoQueryRules.CheckDfm, NoBytesCheck, NoProjectCheck),
    // 2.15: thread-not-waited-for (OFF).
    Lane('THREADEND', TV315ThreadRules.Catalog, TV315ThreadRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('OWNFAULT', TV300OwnFaultRules.Catalog, NoFileCheck, NoFileCheck, TV300OwnFaultRules.CheckRawBytes, TV300OwnFaultRules.CheckProject),
    Lane('VISUAL', TV300VisualCutRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV300VisualCutRules.CheckProject),
    Lane('VISUALOUTSIDE', TV300VisualOutsideRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV300VisualOutsideRules.CheckProject),
    Lane('VISUALLOAD', TV300VisualLoadRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV300VisualLoadRules.CheckProject),
    Lane('VISUALOVERLAP', TV300VisualOverlapRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV300VisualOverlapRules.CheckProject),
    Lane('VISUALIDEAS', TV300VisualIdeasRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV300VisualIdeasRules.CheckProject),
    Lane('FONTSIZE', TV312FontSizeRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV312FontSizeRules.CheckProject),
    Lane('COMPNAMES', TV313ComponentNameRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV313ComponentNameRules.CheckProject),
    // 2.13: forms that are modernised: 3D borders, one list of fonts; both OFF.
    Lane('OLDBEVELS', TV313OldBevelRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV313OldBevelRules.CheckProject),
    Lane('ALLOWEDFONTS', TV313AllowedFontRules.Catalog, TV313AllowedFontRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('UIGUIDE', TV311UiRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV311UiRules.CheckProject),
    Lane('UIGUIDE2', TV311UiRulesB.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV311UiRulesB.CheckProject),
    Lane('UIWORDING', TV311WordingRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV311WordingRules.CheckProject),
    Lane('UIFAULT', TV311FaultRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV311FaultRules.CheckProject),
    Lane('UIMESSAGE', TV311MessageRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV311MessageRules.CheckProject),
    Lane('STYLECODE', TV300StyleCodeRules.Catalog, TV300StyleCodeRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('CALLPATHS', TV270PathRules.Catalog, NoFileCheck, NoFileCheck, NoBytesCheck, TV270PathRules.CheckProject),
    // v200 security rules: data-sized allocations, kernel-object access, authorization of privileged actions.
    Lane('RULESEC2', TV200RuleSec2Rules.Catalog, TV200RuleSec2Rules.CheckFile, NoFileCheck, NoBytesCheck, TV200RuleSec2Rules.CheckProject),
    // v171 lane RULERES: field-object-overwritten, guarded-variable-reassigned, local-time-as-instant (all need --db).
    Lane('RULERES',  TV171RuleResRules.Catalog, TV171RuleResRules.CheckFile, NoFileCheck, NoBytesCheck, TV171RuleResRules.CheckProject),
    // v210 (2.1) simplifications (OFF) and platform calls: one unit per rule behind one provider.
    Lane('MODERN', TV210ModernRules.Catalog, TV210ModernRules.CheckFile, NoFileCheck, NoBytesCheck, TV210ModernRules.CheckProject),
    // 2.1: one rule per lane, each in DRagLint.V210.*; per-file checks only.
    Lane('ROOTDEL', TV210RootDelete.Catalog, TV210RootDelete.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('REGEXLOOP', TV210RegexInLoop.Catalog, TV210RegexInLoop.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('NOTIMPL', TV210NotImplemented.Catalog, TV210NotImplemented.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('LASTERR', TV210LastError.Catalog, TV210LastError.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('HRESULT', TV210HResult.Catalog, TV210HResult.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('EVALORDER', TV210EvalOrder.Catalog, TV210EvalOrder.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    Lane('FRESHDROP', TV210DroppedFresh.Catalog, TV210DroppedFresh.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    // v210 (2.1) data shapes: record layout, dictionary keys, guards under full evaluation, exceptions as jumps.
    Lane('DATASHAPE', TV210DataShapeRules.Catalog, TV210DataShapeRules.CheckFile, NoFileCheck, NoBytesCheck, TV210DataShapeRules.CheckProject),
    // 2.1 number rules: overflow test, floating-point counter, domain, NaN, smallest integer, xor, random.
    Lane('NUM210',   TV210NumRules.Catalog, TV210NumRules.CheckFile, NoFileCheck, NoBytesCheck, NoProjectCheck),
    // 2.1: SQL queries, Firebird procedure code and table definitions in the same texts.
    Lane('SQLSCHEMA', TV210SchemaRules.Catalog, TV210SchemaRules.CheckFile, TV210SchemaRules.CheckDfm, NoBytesCheck, TV210SchemaRules.CheckProject)];
end;

procedure BuildDecls;
var
  L   : TList<TV151RuleDecl>;
  Seen: TDictionary<string, Boolean>;
begin
  L:= TList<TV151RuleDecl>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  try
    for var I: Integer:= 0 to High(GLanes) do
    begin
      var Before: Integer:= L.Count;
      GLanes[I].Catalog(L);
      for var K: Integer:= Before to L.Count - 1 do GLanes[I].Ids:= GLanes[I].Ids + [L[K].Id];
    end;
    // 1.52 BUDGET (D7/D9): the frame's own note, emitted by CheckFile when a rule overran its budget
    L.Add(V151Rule(RULE_SKIPPED_BUDGET_ID, 'other', 'info', RULE_SKIPPED_BUDGET_TITLE));
    GDecls:= L.ToArray;
    GIds:= nil;
    for var D: TV151RuleDecl in GDecls do
      if not Seen.ContainsKey(LowerCase(D.Id)) then
      begin
        Seen.Add(LowerCase(D.Id), True);
        GIds:= GIds + [LowerCase(D.Id)];
      end;
  finally
    Seen.Free;
    L.Free;
  end;
end;

{ 2.9 LINTSPEED29: does the run report any rule of the lane? A lane that has none is not called. The filter is asked here and not
  ACtx.Wants, which would open the time slice of a rule that is not computed yet. }
function LaneWanted(const ALane: TLaneEntry; const ACtx: TV151FileCtx): Boolean;
begin
  Result:= False;
  var Dropped: Integer:= 0;
  for var Id: string in ALane.Ids do
  begin
    if (ACtx.NarrowRule <> '') and not SameText(ACtx.NarrowRule, Id) then Continue;
    if not Assigned(ACtx.Keep) or ACtx.Keep(Id) then Exit(True);
    Inc(Dropped);
  end;
  V151NoteDropped(Dropped);
end;

{ The project form of LaneWanted. }
function ProjectLaneWanted(const ALane: TLaneEntry; const ACtx: TV151ProjectCtx): Boolean;
begin
  for var Id: string in ALane.Ids do
    if ACtx.Wants(Id) then Exit(True);
  Result:= False;
end;

{ Test hook: DRAGLINT_TEST_FAULT=<lane> makes every per-file check of that lane raise; a rule id in it only the ones that run
  this rule (TRuleGuard.TestFault). ARule is the rule of a second run, '' in the first one, which runs them all. }
procedure RaiseTestFault(const ALane: TLaneEntry; const ARule: string);
begin
  var Asked: string:= GetEnvironmentVariable('DRAGLINT_TEST_FAULT');
  if Asked = '' then Exit;
  if SameText(Asked, ALane.Name) then raise EInvalidOpException.Create('test fault in ' + Asked);
  if ARule = '' then TRuleGuard.TestFault(ALane.Ids)
  else TRuleGuard.TestFault([ARule]);
end;

{ The rules of a group that raised, one at a time: the rule that raises is recorded as skipped (NoteRuleSkipped: stderr, a row of the
  JSON answer, exit code 2), the others keep their findings. A group that does not ask which rule is wanted raises every time;
  it is recorded as a whole. What is no fault of a rule, such as an index that is too old, ends the run. AFile is '' for a
  project check. Called behind the except block of the first run, not in it: see TRuleGuard.MendStack. }
function RetryLane(const ALane: TLaneEntry; const AFile: string; ACause: Exception; const ARun: TFunc<string, TArray<TLintFinding>>): TArray<TLintFinding>;
begin
  var Ids: TArray<string>:= ALane.Ids;
  var Failed: TArray<string>:= nil;
  var Causes: TObjectList<Exception>:= TObjectList<Exception>.Create(True);
  try
    Result:= TV151Dispatch.RuleByRule(Ids, ARun,
      procedure(AId: string; AFail: Exception)
      begin
        if TRuleGuard.MustPass(AFail, AFile) then raise Exception(AcquireExceptionObject);
        Failed:= Failed + [AId];
        Causes.Add(Exception(AcquireExceptionObject));
      end);
    if Length(Failed) = Length(Ids) then
      NoteRuleSkipped(Ids, AFile, ACause)
    else
      for var I: Integer:= 0 to High(Failed) do NoteRuleSkipped([Failed[I]], AFile, Causes[I]);
  finally
    Causes.Free;
  end;
end;

{ The findings of a group on one file (or the project, AFile = ''). When ACall raises, its rules run one at a time (RetryLane). }
function LaneFindings(const ALane: TLaneEntry; const AFile: string; const ACall: TFunc<TArray<TLintFinding>>;
  const AOne: TFunc<string, TArray<TLintFinding>>): TArray<TLintFinding>;
begin
  var Cause: Exception:= nil;
  try
    Exit(ACall());
  except
    on X: Exception do
    begin
      if TRuleGuard.MustPass(X, AFile) then raise;
      Cause:= Exception(AcquireExceptionObject);
    end;
  end;
  try
    var Before: TRuleWatchMark:= RuleWatchEnter([RULE_BUDGET_LANE_PREFIX + ALane.Name], AFile); { what a run without a usable stack leaves out }
    TRuleGuard.MendStack;
    RuleWatchRestore(Before);
    Result:= RetryLane(ALane, AFile, Cause, AOne);
  finally
    Cause.Free;
  end;
end;

{ ACtx for one rule: what the run filters out stays out. }
function OnlyRule(const ACtx: TV151FileCtx; const AId: string): TV151FileCtx;
begin
  Result:= ACtx;
  var Kept: TFunc<string, Boolean>:= ACtx.Keep;
  Result.Keep:= function(AAsked: string): Boolean
    begin
      Result:= SameText(AAsked, AId) and (not Assigned(Kept) or Kept(AAsked));
    end;
end;

{ The project form of OnlyRule. }
function OnlyProjectRule(const ACtx: TV151ProjectCtx; const AId: string): TV151ProjectCtx;
begin
  Result:= ACtx;
  var Run: TV151ProjectCtx:= ACtx;
  Result.RuleKept:= function(const AAsked: string): Boolean
    begin
      Result:= SameText(AAsked, AId) and Run.Wants(AAsked);
    end;
end;

{ 1.52 BUDGET: one lane call under the per-rule budget. Skips the call when the lane key
  already overran on this file; drops the findings of every rule (or of the whole call, for
  the lane key) that overran on it. }
function Budgeted(const ALane: string; const ACall: TFunc<TArray<TLintFinding>>): TArray<TLintFinding>;
begin
  Result:= nil;
  if not RuleBudgetBeginCall(ALane) then Exit;
  var Got: TArray<TLintFinding>;
  try
    Got:= ACall();
  finally
    RuleBudgetEndCall;
  end;
  if RuleBudgetIsSkipped(RULE_BUDGET_LANE_PREFIX + ALane) then Exit;
  for var F: TLintFinding in Got do
    if not RuleBudgetIsSkipped(F.RuleId) then Result:= Result + [F];
end;

{ 1.52 BUDGET: closes the file's budget; drops the findings of rules that overran after they
  were collected and records the skip: every output names it, whatever --rule or the config keeps (2.8). }
function CloseBudget(const ACtx: TV151FileCtx; ABudgetMs: Integer; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;
begin
  var Skips: TArray<TRuleBudgetSkip>:= RuleBudgetEndFile;
  if Length(Skips) = 0 then Exit(AFindings);
  Result:= nil;
  for var F: TLintFinding in AFindings do
  begin
    var Dropped: Boolean:= False;
    for var S: TRuleBudgetSkip in Skips do
      if SameText(S.RuleId, F.RuleId) then Dropped:= True;
    if not Dropped then Result:= Result + [F];
  end;
  var Ids: TArray<string>:= nil;
  for var S: TRuleBudgetSkip in Skips do Ids:= Ids + [S.RuleId];
  NoteRulesOverBudget(Ids, ACtx.Path, RuleBudgetNoteMessage(Skips, ABudgetMs));
end;

{ TV151Dispatch }

class function TV151Dispatch.Decls: TArray<TV151RuleDecl>;
begin
  Result:= Copy(GDecls);
end;

class function TV151Dispatch.CatalogRows: TArray<TRuleInfo>;
begin
  Result:= nil;
  for var D: TV151RuleDecl in GDecls do
    if D.Kind = vdkNewRule then
    begin
      var R: TRuleInfo:= Default(TRuleInfo);
      R.Id             := D.Id;
      R.Category       := D.Category;
      R.DefaultSeverity:= D.Severity;
      R.Title          := D.Title;
      R.Source         := 'builtin';
      R.DefaultEnabled := D.Enabled;
      R.Params         := D.Params;
      Result:= Result + [R];
    end;
end;

class function TV151Dispatch.RuleIds: TArray<string>;
begin
  Result:= Copy(GIds);
end;

class function TV151Dispatch.Wants(const ANarrowRule: string): Boolean;
begin
  if Length(GIds) = 0 then Exit(False);
  if ANarrowRule = '' then Exit(True);
  for var Id: string in GIds do
    if SameText(Id, ANarrowRule) then Exit(True);
  Result:= False;
end;

{ v164 CLI-TAILS: the size of the linted source in bytes, 0 when it cannot be read (the budget then stays unscaled). }
function SourceSizeOf(const APath: string): Int64;
begin
  try
    Result:= if (APath <> '') and TFile.Exists(APath) then TFile.GetSize(APath) else 0;
  except
    on Exception do Result:= 0;
  end;
end;

class function TV151Dispatch.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if Length(GIds) = 0 then Exit;
  { v169 DFMFLAKY: the form file counts too -- the form lanes below (CheckDfm) run under this same budget and
    their time grows with the .dfm, so a large form beside a small unit no longer runs on the flat budget }
  { 2.5 NONDET25: lint-all applies only an explicitly configured budget (RuleBudgetConfiguredMs) }
  var BudgetMs: Integer:= RuleBudgetScaledMs(RuleBudgetEffectiveMs(
    RuleBudgetConfiguredMs(ACtx.Cfg.RuleTimeBudgetMs, ACtx.Cfg.RuleTimeBudgetSet)),
    SourceSizeOf(ACtx.Path) + SourceSizeOf(ACtx.DfmPath));
  RuleBudgetBeginFile(BudgetMs, ACtx.Path);
  try
    for var E: TLaneEntry in GLanes do
    begin
      if not LaneWanted(E, ACtx) then Continue;
      var T0: Int64:= LaneStamp;
      Result:= Result + LaneFindings(E, ACtx.Path,
        function: TArray<TLintFinding>
        begin
          Result:= Budgeted(E.Name, function: TArray<TLintFinding>
            begin
              RaiseTestFault(E, '');
              Result:= E.OnFile(ACtx);
            end);
        end,
        function(AId: string): TArray<TLintFinding>
        begin
          Result:= Budgeted(E.Name, function: TArray<TLintFinding>
            begin
              RaiseTestFault(E, AId);
              Result:= E.OnFile(OnlyRule(ACtx, AId));
            end);
        end);
      ChargeLane(GFileCost, E.Name, T0);
    end;
    Result:= V151Narrow(Result, ACtx.NarrowRule) + CheckRawBytes(ACtx, ACtx.Path) + CheckDfm(ACtx);
    if ACtx.DfmPath <> '' then Result:= Result + CheckRawBytes(ACtx, ACtx.DfmPath);
  finally
    Result:= CloseBudget(ACtx, BudgetMs, Result);
  end;
end;

class function TV151Dispatch.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (Length(GIds) = 0) or (ACtx.DfmPath = '') then Exit;
  for var E: TLaneEntry in GLanes do
  begin
    if not LaneWanted(E, ACtx) then Continue;
    var T0: Int64:= LaneStamp;
    Result:= Result + LaneFindings(E, ACtx.DfmPath,
      function: TArray<TLintFinding> begin Result:= Budgeted(E.Name, function: TArray<TLintFinding> begin Result:= E.OnDfm(ACtx); end); end,
      function(AId: string): TArray<TLintFinding>
        begin Result:= Budgeted(E.Name, function: TArray<TLintFinding> begin Result:= E.OnDfm(OnlyRule(ACtx, AId)); end); end);
    ChargeLane(GFileCost, E.Name, T0);
  end;
  Result:= V151Narrow(Result, ACtx.NarrowRule);
end;

class function TV151Dispatch.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string): TArray<TLintFinding>;
var
  Bytes: TBytes;
begin
  Result:= nil;
  if (Length(GIds) = 0) or (AFilePath = '') then Exit;
  try
    Bytes:= TSourceFile.ReadAllBytes(AFilePath);
  except
    on X: Exception do
    begin
      if not TSourceFile.Report(AFilePath, X.ClassName + ': ' + X.Message) then
        Writeln(ErrOutput, Format('drag-lint: note: %s cannot be read: the rules that read raw bytes did not run (%s: %s)', [ExtractFileName(AFilePath), X.ClassName, X.Message]));
      Exit;
    end;
  end;
  for var E: TLaneEntry in GLanes do
  begin
    if not LaneWanted(E, ACtx) then Continue;
    var T0: Int64:= LaneStamp;
    Result:= Result + LaneFindings(E, AFilePath,
      function: TArray<TLintFinding> begin Result:= Budgeted(E.Name, function: TArray<TLintFinding> begin Result:= E.OnBytes(ACtx, AFilePath, Bytes); end); end,
      function(AId: string): TArray<TLintFinding>
        begin Result:= Budgeted(E.Name, function: TArray<TLintFinding> begin Result:= E.OnBytes(OnlyRule(ACtx, AId), AFilePath, Bytes); end); end);
    ChargeLane(GFileCost, E.Name, T0);
  end;
  Result:= V151Narrow(Result, ACtx.NarrowRule);
end;

{ An earlier try of this run stood still in the project-wide part of the lane: it is named and not run again. }
function LeftOut(const ALane: string): Boolean;
begin
  var Said: string;
  Result:= RuleIsLeftOut([RULE_BUDGET_LANE_PREFIX + ALane], '', Said);
  if Result then NoteRulesOverBudget([RULE_BUDGET_LANE_PREFIX + ALane], '', Said);
end;

class function TV151Dispatch.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if Length(GIds) = 0 then Exit;
  TVisualSharing.Open; // the visual lanes read the form files once
  try
    for var E: TLaneEntry in GLanes do
    begin
      if not ProjectLaneWanted(E, ACtx) or LeftOut(E.Name) then Continue;
      var T0: Int64:= LaneStamp;
      var Before: TRuleWatchMark:= RuleWatchEnter([RULE_BUDGET_LANE_PREFIX + E.Name], '');
      Result:= Result + LaneFindings(E, '', function: TArray<TLintFinding> begin Result:= E.OnProj(ACtx); end,
        function(AId: string): TArray<TLintFinding> begin Result:= E.OnProj(OnlyProjectRule(ACtx, AId)); end);
      RuleWatchRestore(Before);
      ChargeLane(GProjCost, E.Name, T0);
    end;
  finally
    TVisualSharing.Close;
  end;
  Result:= V151Narrow(Result, ACtx.NarrowRule);
end;

class function TV151Dispatch.RuleByRule(const AIds: TArray<string>; const ARun: TFunc<string, TArray<TLintFinding>>;
  const AFailed: TProc<string, Exception>): TArray<TLintFinding>;
begin
  Result:= nil;
  for var Id: string in AIds do
  begin
    try
      for var F: TLintFinding in ARun(Id) do
        if SameText(F.RuleId, Id) then Result:= Result + [F];
    except
      on X: Exception do AFailed(Id, X);
    end;
    TRuleGuard.MendStack;
  end;
end;

class procedure TV151Dispatch.SetProfiling(AOn: Boolean);
begin
  FreeAndNil(GFileCost);
  FreeAndNil(GProjCost);
  if not AOn then Exit;
  GFileCost:= TDictionary<string, TLaneCost>.Create;
  GProjCost:= TDictionary<string, TLaneCost>.Create;
end;

class function TV151Dispatch.ProfileLines(AProject: Boolean; ATop: Integer): TArray<string>;
begin
  Result:= nil;
  var Cost: TDictionary<string, TLaneCost>:= if AProject then GProjCost else GFileCost;
  if (Cost = nil) or (Cost.Count = 0) then Exit;
  var Rows: TArray<TPair<string, TLaneCost>>:= Cost.ToArray;
  TArray.Sort<TPair<string, TLaneCost>>(Rows, TComparer<TPair<string, TLaneCost>>.Construct(
    function(const A, B: TPair<string, TLaneCost>): Integer
    begin
      Result:= if A.Value.Ticks > B.Value.Ticks then -1 else if A.Value.Ticks < B.Value.Ticks then 1 else CompareText(A.Key, B.Key);
    end));
  var RestTicks: Int64:= 0;
  for var I: Integer:= 0 to High(Rows) do
    if I < ATop then
      Result:= Result + [Format('%-24s %9.2f s  (%d call(s))', [Rows[I].Key, Rows[I].Value.Ticks / TStopwatch.Frequency, Rows[I].Value.Calls])]
    else Inc(RestTicks, Rows[I].Value.Ticks);
  if Length(Rows) > ATop then
    Result:= Result + [Format('%-24s %9.2f s', [Format('... %d cheaper lane(s)', [Length(Rows) - ATop]), RestTicks / TStopwatch.Frequency])];
end;

initialization
  BuildLanes;
  BuildDecls;
  RegisterProviderRules(TV151Dispatch.CatalogRows);

finalization
  TV151Dispatch.SetProfiling(False);

end.
