unit DRagLint.V151.Api;

{ Wave v151 (1.51.0-alpha) registration scaffold, lane FRAME: the types every
  v151 rule-lane unit is written against. The lane units, the dispatcher
  (DRagLint.V151.Dispatch) and the CLI hooks all speak these records, so a rule
  lane never edits a shared unit. How-to for lanes:
  C:\TEMP\claude\lanes\v151\FRAME\HOWTO-RULE-LANE.md. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  , DRagLint.Lint.RuleCatalog
  , DRagLint.Lint.SharedScope  { TSiblingStoreResolver / TSiblingProjectLister (1.52 BK-XPROJ) }
  ;

type
  /// <summary>What a v151 catalog declaration announces.</summary>
  /// <remarks>
  /// vdkNewRule adds a catalog row (`rules --json` counts it).
  /// vdkHostExpansion adds NO row: it says "this lane also emits findings under
  /// the existing rule HostId", so `--rule HostId` still reaches the lane.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.Api.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151DeclKind = (vdkNewRule, vdkHostExpansion);

  /// <summary>Answers whether the linted file's program is a console program.</summary>
  /// <returns>True = console program; False = GUI program, library, package, or not decidable.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.APP.Support.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.CLI.ProgramConsoleProbe (DRagLint.CLI.pas), DRagLint.V151.APP.Support.TAppChecks.UiCallInConsoleOrService (DRagLint.V151.APP.Support.pas), DRagLint.V151.APP.Support.TAppChecks.WritelnInGuiApp (DRagLint.V151.APP.Support.pas) (+3 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TProgramConsoleProbe = reference to function: Boolean;
  /// <summary>Answers whether this run reports a rule (catalog default, --enable/--disable, --rule): the CLI's RuleKeptByRun.</summary>
  /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
  /// <returns><!-- drag-lint:auto type -->Boolean</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.Api.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleKeptProbe = reference to function(const ARuleId: string): Boolean;

  /// <summary>One rule id a v151 lane unit may emit.</summary>
  /// <remarks>
  /// Build it with <see cref="V151Rule"/> or <see cref="V151Host"/>,
  /// never by hand. Enabled = False makes the rule OFF by default on every
  /// surface (catalog, `lint`, `lint-all`, LSP completion): the catalog's
  /// BUILTIN_RULES_OFF_BY_DEFAULT folds every provider row declared OFF.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.Api.pas) ?, declaration (DRagLint.V151.APP.pas) ?, DRagLint.V151.Api.V151Host (DRagLint.V151.Api.pas), DRagLint.V151.Api.V151Rule (DRagLint.V151.Api.pas), DRagLint.V151.APP.TV151APPRules.Catalog (DRagLint.V151.APP.pas) ? (+142 more)</para>
  /// <para>Used in units: DRagLint.V151.Api, DRagLint.V151.APP, DRagLint.V151.CMP, DRagLint.V151.DFMA, DRagLint.V151.DFMB, DRagLint.V151.Dispatch, DRagLint.V151.DS, DRagLint.V151.EXC, DRagLint.V151.MEM, DRagLint.V151.OO (+61 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151RuleDecl = record
    Kind    : TV151DeclKind;
    Id      : string;
    Category: string;   // one of the existing categories (`rules --json`)
    Severity: string;   // 'hint' | 'info' | 'warning' | 'error'
    Title   : string;
    Enabled : Boolean;  // default state; False = OFF by default
    Params  : TArray<TRuleParam>;
  end;

  /// <summary>Everything a per-file v151 check gets about the file being linted.</summary>
  /// <remarks>
  /// Built by the CLI hook in DoLint and in the per-file loop of
  /// DoLintAll; read-only for the lanes. Store / LibStore may be nil (`lint`
  /// with no index, or a stale library) and FileId is 0 then: a store-backed
  /// check must degrade to "no finding", never raise.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.APP.pas) ?, DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.V151.Api.TV151FileCtx.Make (DRagLint.V151.Api.pas), DRagLint.V151.APP.TV151APPRules.CheckFile (DRagLint.V151.APP.pas) ? (+355 more)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.V151.Api, DRagLint.V151.APP, DRagLint.V151.CMP, DRagLint.V151.DFMA, DRagLint.V151.DFMB, DRagLint.V151.Dispatch, DRagLint.V151.DS, DRagLint.V151.EXC, DRagLint.V151.MEM (+71 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151FileCtx = record
    Path      : string;         // the .pas being linted, as the verb resolved it
    DfmPath   : string;         // sibling .dfm when it exists, else ''
    Cfg       : TLintConfig;
    Store     : ISymbolStore;   // project index, or nil
    FileId    : Int64;          // Path's id in Store, or 0
    LibStore  : ISymbolStore;   // platform library index, or nil
    NarrowRule: string;         // --rule of this run, '' = every rule
    /// <summary>Answers whether the program the file belongs to has a console; nil when the program is unknown.</summary>
    /// <remarks>1.54.1 CONSOLE: set by the verb after Make (a loose file leaves it nil). The first call reads the
    /// program source and its .dproj, later calls of the same run answer from memory.</remarks>
    ProgramHasConsole: TProgramConsoleProbe;
    /// <summary>True when this run reports ARuleId (no --rule, or --rule ARuleId).</summary>
    /// <param name="ARuleId">A rule id the lane is about to compute.</param>
    /// <returns>False when --rule names another rule, or when ARuleId already overran the
    /// per-rule time budget on this file (DRagLint.Core.LintBudget, 1.52 D9).</returns>
    /// <remarks>
    /// Also marks the start of ARuleId's time slice for that budget: call it right
    /// before computing the rule.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.APP.TV151APPRules.CheckFile (DRagLint.V151.APP.pas), DRagLint.V151.CMP.TCmpRun.CheckPaintRoutines (DRagLint.V151.CMP.pas), DRagLint.V151.CMP.TCmpRun.Run (DRagLint.V151.CMP.pas), DRagLint.V151.DFMA.TV151DFMARules.CheckDfm (DRagLint.V151.DFMA.pas), DRagLint.V151.DFMA.TV151DFMARules.CheckFile (DRagLint.V151.DFMA.pas) (+64 more)</para>
    /// <para>Calls: DRagLint.Core.LintBudget.RuleBudgetEnter, SameText</para>
    /// <para>Returns: ((NarrowRule = '') or SameText(NarrowRule, ARuleId)) and RuleBudgetEnter(ARuleId)</para>
    /// <para>Reads: NarrowRule</para>
    /// <seealso cref="DRagLint.Core.LintBudget.RuleBudgetEnter"/>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Make"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Wants(const ARuleId: string): Boolean;
    /// <summary>Builds the context; finds the sibling .dfm itself.</summary>
    /// <param name="APath">The .pas file.</param>
    /// <param name="ACfg">The run's lint configuration.</param>
    /// <param name="AStore">Project index or nil.</param>
    /// <param name="AFileId">APath's file id in AStore, or 0.</param>
    /// <param name="ALibStore">Library index or nil.</param>
    /// <param name="ANarrowRule">The run's --rule, '' for all.</param>
    /// <returns>The filled context.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Returns: Default(TV151FileCtx)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Make(const APath: string; const ACfg: TLintConfig; const AStore: ISymbolStore;
      AFileId: Int64; const ALibStore: ISymbolStore; const ANarrowRule: string): TV151FileCtx; static;
  end;

  /// <summary>Everything a project-wide v151 check gets (lint-all only).</summary>
  /// <remarks>
  /// Store is never nil here (lint-all requires an index); LibStore
  /// may be nil. FilePaths = every .pas lint-all walked; ProjectPath = the
  /// --project argument or ''.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.Api.pas) ?, declaration (DRagLint.V151.APP.pas) ?, DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.V151.Api.TV151ProjectCtx.Make (DRagLint.V151.Api.pas), DRagLint.V151.APP.TV151APPRules.CheckProject (DRagLint.V151.APP.pas) ? (+142 more)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.V151.Api, DRagLint.V151.APP, DRagLint.V151.CMP, DRagLint.V151.DFMA, DRagLint.V151.DFMB, DRagLint.V151.Dispatch, DRagLint.V151.DS, DRagLint.V151.EXC, DRagLint.V151.MEM (+63 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151ProjectCtx = record
    Store      : ISymbolStore;
    LibStore   : ISymbolStore;
    Cfg        : TLintConfig;
    NarrowRule : string;
    FilePaths  : TArray<string>;
    ProjectPath: string;
    /// <summary>Opens a sibling project's index by name (SHARED-UNIT-SCOPE); nil when the caller has none.</summary>
    /// <remarks>1.52 BK-XPROJ: set by lint-all after Make, so a project-wide rule can judge a unit other projects also compile (TSharedScope). Make leaves it nil.</remarks>
    SiblingStore: TSiblingStoreResolver;
    /// <summary>Lists the sibling project names the run can ask; nil when the caller has none.</summary>
    /// <remarks>1.52 BK-XPROJ: set together with SiblingStore. Make leaves it nil.</remarks>
    SiblingNames: TSiblingProjectLister;
    /// <summary>Answers whether the run's program has a console; nil when the program is unknown.</summary>
    /// <remarks>1.54.1 INT: set by lint-all after Make (the same probe writeln-in-gui-app gets); nil = each
    /// program's own .dpr text decides. Read by the cross-unit ui-call-in-console-or-service pass.</remarks>
    ProgramHasConsole: TProgramConsoleProbe;
    /// <summary>1.52.2 Q5: the library / third-party folders of the run's project (registry library
    /// paths plus the manifest Library "include" folders); nil when the caller has none.</summary>
    /// <remarks>Set by lint-all after Make; unit-not-in-dpr drops closure units under them. Make leaves it nil.</remarks>
    LibraryRoots: TArray<string>;
    /// <summary>Whether the run reports a rule at all, with the rule's catalog default; nil = judge by Cfg alone.</summary>
    /// <remarks>FIX165 item 4: set by lint-all after Make from RuleKeptByRun. Make leaves it nil, so a ctx built without the CLI still honours Cfg (--disable / --enable) but treats every rule as default-on.</remarks>
    RuleKept: TRuleKeptProbe;
    /// <summary>True when this run reports ARuleId.</summary>
    /// <param name="ARuleId">A rule id the lane is about to compute.</param>
    /// <returns>False when --rule names another rule, or when the run does not report ARuleId: --disable / config disabled it, or it is OFF by default and not enabled (FIX165 item 4; RuleKept, else Cfg alone).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.OO.TV151OORules.CheckProject (DRagLint.V151.OO.pas), DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckProject (DRagLint.V151.RTLCOLL.pas), DRagLint.V152.APP2.TV152APP2Rules.CheckProject (DRagLint.V152.APP2.pas), DRagLint.V152.ATLA.TV152ATLARules.CheckProject (DRagLint.V152.ATLA.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas) (+12 more)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.ShouldKeep, RuleKept, SameText</para>
    /// <para>Returns: (NarrowRule = '') or SameText(NarrowRule, ARuleId); if Assigned(RuleKept) then RuleKept(ARuleId)</para>
    /// <para>Reads: NarrowRule, RuleKept, Cfg</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ShouldKeep"/>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Make"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Wants(const ARuleId: string): Boolean;
    /// <summary>Builds the context.</summary>
    /// <param name="AStore">Project index (not nil).</param>
    /// <param name="ALibStore">Library index or nil.</param>
    /// <param name="ACfg">The run's lint configuration.</param>
    /// <param name="ANarrowRule">The run's --rule, '' for all.</param>
    /// <param name="AFilePaths">Files lint-all walked.</param>
    /// <param name="AProjectPath">--project or ''.</param>
    /// <returns>The filled context.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoLintAll (DRagLint.CLI.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Returns: Default(TV151ProjectCtx)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Wants"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Make(const AStore, ALibStore: ISymbolStore; const ACfg: TLintConfig;
      const ANarrowRule: string; const AFilePaths: TArray<string>; const AProjectPath: string): TV151ProjectCtx; static;
  end;

/// <summary>Declares a NEW rule id (adds one catalog row).</summary>
/// <param name="AId">Rule id, lowercase-with-dashes, unique across the catalog.</param>
/// <param name="ACategory">An existing category.</param>
/// <param name="ASeverity">'hint' | 'info' | 'warning' | 'error'.</param>
/// <param name="ATitle">One-line catalog title.</param>
/// <param name="AEnabled">False = OFF by default.</param>
/// <param name="AParams">Optional configurable parameters (MkParam rows).</param>
/// <returns>The declaration to Add to the lane's Catalog list.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.APP.TV151APPRules.Catalog (DRagLint.V151.APP.pas), DRagLint.V151.CMP.TV151CMPRules.Catalog (DRagLint.V151.CMP.pas), DRagLint.V151.DFMA.TV151DFMARules.Catalog (DRagLint.V151.DFMA.pas), DRagLint.V151.DFMB.TV151DFMBRules.Catalog (DRagLint.V151.DFMB.pas), DRagLint.V151.DS.TV151DSRules.Catalog (DRagLint.V151.DS.pas) (+60 more)</para>
/// <para>Calls: Default</para>
/// <para>Returns: Default(TV151RuleDecl)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function V151Rule(const AId, ACategory, ASeverity, ATitle: string; AEnabled: Boolean = True;
  const AParams: TArray<TRuleParam> = nil): TV151RuleDecl;

/// <summary>Declares that the lane emits under an EXISTING rule id (in-place expansion).</summary>
/// <param name="AHostId">The existing rule id; it gets no new catalog row.</param>
/// <returns>The declaration to Add to the lane's Catalog list.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.CMP.TV151CMPRules.Catalog (DRagLint.V151.CMP.pas), DRagLint.V151.DFMA.TV151DFMARules.Catalog (DRagLint.V151.DFMA.pas), DRagLint.V151.DS.TV151DSRules.Catalog (DRagLint.V151.DS.pas), DRagLint.V151.MEM.TV151MEMRules.Catalog (DRagLint.V151.MEM.pas), DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.Catalog (DRagLint.V151.RTLCOLL.pas) (+9 more)</para>
/// <para>Calls: Default</para>
/// <para>Returns: Default(TV151RuleDecl)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function V151Host(const AHostId: string): TV151RuleDecl;

/// <summary>Keeps only the findings ANarrowRule asks for.</summary>
/// <param name="AFindings">Findings of one check.</param>
/// <param name="ANarrowRule">--rule of the run, '' keeps all.</param>
/// <returns>AFindings filtered by rule id (case-insensitive).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.TV151Dispatch.CheckDfm (DRagLint.V151.Dispatch.pas), DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas), DRagLint.V151.Dispatch.TV151Dispatch.CheckProject (DRagLint.V151.Dispatch.pas), DRagLint.V151.Dispatch.TV151Dispatch.CheckRawBytes (DRagLint.V151.Dispatch.pas)</para>
/// <para>Calls: SameText</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function V151Narrow(const AFindings: TArray<TLintFinding>; const ANarrowRule: string): TArray<TLintFinding>;

/// <summary>1.68 LINTPERF3: opens a lint run scope (lint-all): until V151EndRun a lane may keep a store answer
/// it computed for one file and reuse it for the next file of the same run, because the index does not
/// change during the run.</summary>
/// <remarks>Every call starts a NEW generation, so a lane memo from an earlier run (or a scope a caller
/// failed to close) is never read again. Not thread-safe: one lint-all per process at a time.
/// <para>Called from: DRagLint.CLI.RunCommand (lint-all)</para></remarks>
procedure V151BeginRun;

/// <summary>1.68 LINTPERF3: closes the scope V151BeginRun opened; V151RunGeneration answers 0 again.</summary>
procedure V151EndRun;

/// <summary>1.68 LINTPERF3: the generation of the open lint run scope; 0 when none is open.</summary>
/// <returns>A positive number that changes with every V151BeginRun, or 0: a lane memoises across files only
/// while it is positive and drops its memo whenever it changes (and when the store does).</returns>
function V151RunGeneration: Integer;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , DRagLint.Core.LintBudget
  ;

var
  GRunGen : Integer;  { 1.68 LINTPERF3: generation of the last V151BeginRun }
  GRunOpen: Boolean;  { a scope is open }

procedure V151BeginRun;
begin
  Inc(GRunGen);
  GRunOpen:= True;
end;

procedure V151EndRun;
begin
  GRunOpen:= False;
end;

function V151RunGeneration: Integer;
begin
  Result:= if GRunOpen then GRunGen else 0;
end;
function V151Rule(const AId, ACategory, ASeverity, ATitle: string; AEnabled: Boolean;
  const AParams: TArray<TRuleParam>): TV151RuleDecl;
begin
  Result:= Default(TV151RuleDecl);
  Result.Kind    := vdkNewRule;
  Result.Id      := AId;
  Result.Category:= ACategory;
  Result.Severity:= ASeverity;
  Result.Title   := ATitle;
  Result.Enabled := AEnabled;
  Result.Params  := AParams;
end;

function V151Host(const AHostId: string): TV151RuleDecl;
begin
  Result:= Default(TV151RuleDecl);
  Result.Kind   := vdkHostExpansion;
  Result.Id     := AHostId;
  Result.Enabled:= True;
end;

function V151Narrow(const AFindings: TArray<TLintFinding>; const ANarrowRule: string): TArray<TLintFinding>;
begin
  if ANarrowRule = '' then Exit(AFindings);
  Result:= nil;
  for var F: TLintFinding in AFindings do
    if SameText(F.RuleId, ANarrowRule) then Result:= Result + [F];
end;

{ TV151FileCtx }

function TV151FileCtx.Wants(const ARuleId: string): Boolean;
begin
  { 1.52 BUDGET: report the rule to the per-file budget; False once it overran on this file }
  Result:= ((NarrowRule = '') or SameText(NarrowRule, ARuleId)) and RuleBudgetEnter(ARuleId);
end;

class function TV151FileCtx.Make(const APath: string; const ACfg: TLintConfig; const AStore: ISymbolStore;
  AFileId: Int64; const ALibStore: ISymbolStore; const ANarrowRule: string): TV151FileCtx;
begin
  Result:= Default(TV151FileCtx);
  Result.Path      := APath;
  Result.Cfg       := ACfg;
  Result.Store     := AStore;
  Result.FileId    := if AStore <> nil then AFileId else 0;
  Result.LibStore  := ALibStore;
  Result.NarrowRule:= ANarrowRule;
  var Dfm: string:= TPath.ChangeExtension(APath, '.dfm');
  Result.DfmPath   := if TFile.Exists(Dfm) then Dfm else '';
end;

{ TV151ProjectCtx }

function TV151ProjectCtx.Wants(const ARuleId: string): Boolean;
begin
  Result:= (NarrowRule = '') or SameText(NarrowRule, ARuleId);
  if Result then
    Result:= if Assigned(RuleKept) then RuleKept(ARuleId) else Cfg.ShouldKeep(ARuleId, False);
end;

class function TV151ProjectCtx.Make(const AStore, ALibStore: ISymbolStore; const ACfg: TLintConfig;
  const ANarrowRule: string; const AFilePaths: TArray<string>; const AProjectPath: string): TV151ProjectCtx;
begin
  Result:= Default(TV151ProjectCtx);
  Result.Store      := AStore;
  Result.LibStore   := ALibStore;
  Result.Cfg        := ACfg;
  Result.NarrowRule := ANarrowRule;
  Result.FilePaths  := AFilePaths;
  Result.ProjectPath:= AProjectPath;
end;

end.
