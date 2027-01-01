unit DRagLint.Lint.Config;

interface

uses
  System.SysUtils, System.JSON, System.IOUtils, System.Generics.Collections,
  System.Masks; { IsPathExcluded's glob match }

const
  /// <summary>The exceptions unit assumed when an "exceptions" block is present
  /// but names no unit.</summary>
  /// <remarks>
  /// <para>Owner ruling 2026-08-29: *"create a simple unit, say
  /// uExceptionDefinitions.pas -- the name is in the default settings as
  /// default"*. So writing the block is enough; naming the unit is optional.</para>
  /// <para>An ABSENT block still means OFF, and that is deliberate rather than a
  /// half-measure. Defaulting the NAME is not the same as defaulting the
  /// FEATURE: the enrichment costs an extra AST walk on every linted file, and
  /// ExceptionsUnit's own contract says the unconfigured case must stay
  /// genuinely free -- the walk is skipped, not filtered. Turning it on for
  /// every project on the box would tax all of them to serve the one that opted
  /// in.</para>
  /// </remarks>
  DEFAULT_EXCEPTIONS_UNIT = 'uExceptionDefinitions';
  /// <summary>Ancestor for every generated exception class, from
  /// "exceptions" key "root". Defaults to the RTL's own Exception.</summary>
  /// <remarks>A project with a house base class (EMicroniteError) wants every
  /// generated class under it, because that is what its top-level handlers
  /// catch. Defaulting to Exception rather than to a house name keeps the
  /// generated unit compilable in a project that has no such base -- a
  /// generated unit that does not compile is the one failure this feature
  /// cannot survive.</remarks>
  DEFAULT_EXCEPTIONS_ROOT = 'Exception';
  /// <summary>Per-rule, per-file runtime budget in milliseconds when the config has no
  /// "rule_time_budget_ms" key (PLAN 1.52 D9; lane BUDGET enforces it).</summary>
  DEFAULT_RULE_TIME_BUDGET_MS = 2000;
  /// <summary>String option "header" (INBOX-151 #18): the file-header template text, or the path
  /// of a template file (relative to the config file's folder). Absent or empty: file-header
  /// falls back to drag-lint-header.txt found from the unit's folder upwards.</summary>
  STROPT_HEADER = 'header';
  /// <summary>String option `accepted_time_source`: the time functions the project uses on purpose (a string, or an array of
  /// strings). Read by local-time-as-instant; "Now" in it accepts stored and sent local times.</summary>
  STROPT_TIME_SOURCE = 'accepted_time_source';
  /// <summary>Option `lowest_windows`, 10 (default) or 11: the oldest Windows the program runs on. Read by the font rules.</summary>
  STROPT_LOWEST_WINDOWS = 'lowest_windows';
  /// <summary>Option `office_installed`, true or false (default): every PC has Microsoft Office. Read by the font rules.</summary>
  STROPT_OFFICE_INSTALLED = 'office_installed';
  /// <summary>Option `allowed_fonts` (a string or an array of strings): fonts and font files the project uses on purpose, such as
  /// a font its setup installs; a * at the end is any rest. Read by the font rules.</summary>
  STROPT_ALLOWED_FONTS = 'allowed_fonts';
  /// <summary>Prefix that marks a "disallowed"."names" entry as a form-file property policy
  /// (disallowed-dfm-property). Kept as the fallback of the dedicated key
  /// "disallowed"."dfm_properties" (INBOX-151 #3).</summary>
  DFM_POLICY_PREFIX = 'dfm:';
  /// <summary>The built-in house-style profiles file, in the rules folder (2.3 HOUSEPROF23).</summary>
  HOUSE_PROFILES_FILE = 'house-profiles.json';
  /// <summary>The top-level key of drag-lint-lint.json that names the profile every run of the project uses.</summary>
  KEY_PROFILE = 'profile';
  /// <summary>missing-begin-end parameter: true accepts a body on the same line as its then / else / do.</summary>
  PARAM_ALLOW_SAME_LINE = 'allow-same-line';
  /// <summary>missing-begin-end parameter: which bodies are reported, 'complex' (default), 'all' or 'compound'.</summary>
  PARAM_BODIES = 'bodies';
  /// <summary>The bodies value that reports only a body complex enough to need begin-end (2.18), see TBodyShape.</summary>
  BODIES_COMPLEX = 'complex';
  /// <summary>The bodies value that reports every single statement but a try or a case.</summary>
  BODIES_ALL = 'all';
  /// <summary>The bodies value that reports only a body that is itself a compound statement: if, for, while, repeat, with, try, case.</summary>
  BODIES_COMPOUND = 'compound';
  /// <summary>unused-global parameter: which part of a unit is judged, 'implementation' (default) or 'all', the interface part too.</summary>
  PARAM_SECTIONS = 'sections';
  /// <summary>The sections value that judges only the names of the implementation part, which no other unit can see.</summary>
  SECTIONS_IMPLEMENTATION = 'implementation';
  /// <summary>The sections value that judges the names of the interface part too.</summary>
  SECTIONS_ALL = 'all';
  /// <summary>nil-comparison parameter: 'assigned' (default, the rule fires) or 'equals' (X = nil is the house style).</summary>
  PARAM_PREFER = 'prefer';
  /// <summary>The nil-comparison prefer value that accepts X = nil / X &lt;&gt; nil.</summary>
  PREFER_EQUALS = 'equals';
  /// <summary>The nil-comparison prefer default: Assigned(X) is preferred.</summary>
  PREFER_ASSIGNED = 'assigned';
  /// <summary>Rule id of the project rule that reports a unit-level name nothing uses.</summary>
  RULE_UNUSED_GLOBAL = 'unused-global';
  /// <summary>Rule id of the nil-comparison style rule.</summary>
  RULE_NIL_COMPARISON = 'nil-comparison';
  /// <summary>Rule id of the opt-in missing-begin-end style rule (ShouldKeep lets it win over redundant-begin-end).</summary>
  RULE_MISSING_BEGIN_END = 'missing-begin-end';

type
  /// <summary>A parameter under "params" that takes one of a few fixed values.</summary>
  TValueParam = record
    RuleId: string;
    Name  : string;
    /// <summary>The accepted values, separated by commas.</summary>
    Values: string;
    /// <summary>The value that counts when no config sets one.</summary>
    Preset: string;
  end;

const
  /// <summary>The parameters with fixed values: checked on load, listed by the catalog (rules --json, explain) and
  /// written by the settings page.</summary>
  VALUE_PARAMS: array[0..3] of TValueParam = (
    (RuleId: RULE_UNUSED_GLOBAL; Name: PARAM_SECTIONS; Values: SECTIONS_IMPLEMENTATION + ',' + SECTIONS_ALL; Preset: SECTIONS_IMPLEMENTATION),
    (RuleId: RULE_MISSING_BEGIN_END; Name: PARAM_BODIES; Values: BODIES_COMPLEX + ',' + BODIES_ALL + ',' + BODIES_COMPOUND; Preset: BODIES_COMPLEX),
    (RuleId: RULE_MISSING_BEGIN_END; Name: PARAM_ALLOW_SAME_LINE; Values: 'true,false'; Preset: 'false'),
    (RuleId: RULE_NIL_COMPARISON; Name: PARAM_PREFER; Values: PREFER_ASSIGNED + ',' + PREFER_EQUALS; Preset: PREFER_ASSIGNED));

type
  /// <summary>Raised by TLintConfig.Load when a config key is present but malformed
  /// (v1: only the "disallowed" block is validated this strictly).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Lint.Config.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.ApplyConfigObject (DRagLint.Lint.Config.pas), [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject (DRagLint.Lint.Config.pas), [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject.ApplyEntries (DRagLint.Lint.Config.pas), [drag-lint]DRagLint.Lint.Config.TLintConfig.ApplyRuleParams (DRagLint.Lint.Config.pas), [drag-lint]DRagLint.Lint.Config.TLintConfig.ApplyStringOptions (DRagLint.Lint.Config.pas), [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.ApplyV152Keys (DRagLint.Lint.Config.pas), [drag-lint]DRagLint.Lint.Config.TLintConfig.ApplyV152Keys.ReadNames (DRagLint.Lint.Config.pas), [drag-lint]DRagLint.Lint.Config.TLintConfig.Load (DRagLint.Lint.Config.pas), [drag-lint]DRagLint.Lint.TaintRules.AppendSinks (DRagLint.Lint.TaintRules.pas),
  /// [drag-lint]DRagLint.Lint.TaintRules.AppendSources (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.Lint.TaintRules.ApplyScalars (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.Lint.TaintRules.ParseObject (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.ProfileProblem (DRagLint.LSP.Completion.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Lint.Config, [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.LSP.Completion</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ELintConfigError = class(Exception);

  /// <summary>Raised when a run names a profile that does not exist, on the command line or in a settings file.</summary>
  /// <remarks>The message lists the names that exist (TLintConfig.UnknownProfileText).</remarks>
  EUnknownProfile = class(ELintConfigError);

  /// <summary>One entry of the "disallowed" config block: an identifier the project
  /// bans, why, and the files exempt from the ban.</summary>
  /// <remarks>
  /// Plain value record. Name may be dotted (TFile.Delete); matching is
  /// case-insensitive and textual (see TDisallowedChecker).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Lint.Config.pas) ?, [drag-lint]DRagLint.Diagnostics.DisallowedChecks.MakeFinding (DRagLint.Diagnostics.DisallowedChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DisallowedChecks.ScanKind (DRagLint.Diagnostics.DisallowedChecks.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject.ApplyEntries (DRagLint.Lint.Config.pas), [drag-lint]DRagLint.Lint.Config.TLintConfig.DfmPolicyEntries (DRagLint.Lint.Config.pas) ?, [drag-lint]DRagLint.V151.DFMB.Support.CheckDisallowed (DRagLint.V151.DFMB.Support.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Diagnostics.DisallowedChecks, [dclDragLintWizard,drag-lint]DRagLint.Lint.Config, [drag-lint]DRagLint.V151.DFMB.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDisallowedEntry = record
    /// <summary>Banned identifier or dotted identifier path; never empty.</summary>
    Name  : string;
    /// <summary>Why it is banned; shown in the finding. May be empty.</summary>
    Reason: string;
    /// <summary>Case-insensitive path globs (as exclude_paths); a file matching any
    /// is exempt from this entry only.</summary>
    Exempt: TArray<string>;
  end;

  /// <summary>One entry of the "rule_overrides" config block (PLAN 1.52 D1, "Disable rule"
  /// in this unit / in this project): "rule_overrides": { "&lt;rule-id&gt;": { "exclude_units":
  /// ["UnitName"], "enabled": false, "reason": "...", "date": "yyyy-mm-dd" } }.</summary>
  /// <remarks>
  /// Plain value record. RuleId is never empty. HasEnabled = False when the entry
  /// names no "enabled" key (then Enabled is meaningless). Written by `rules disable` /
  /// `rules enable` (DRagLint.CLI.RuleScope) and the IDE's Disable rule command.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Lint.Config.pas) ?, [dclDragLintWizard]declaration (DragLint.Plugin.PlugUiCore.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.ApplyV152Keys (DRagLint.Lint.Config.pas), [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.FindRuleOverride (DRagLint.Lint.Config.pas), [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.IsRuleExcludedInUnit (DRagLint.Lint.Config.pas) ?, [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas) ?, [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TOverridesDialog.Fill (DragLint.Plugin.LintOptionsFrame.pas) ?, [dclDragLintWizard]DragLint.Plugin.PlugUiCore.RuleOverrideCaption (DragLint.Plugin.PlugUiCore.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [dclDragLintWizard,drag-lint]DRagLint.Lint.Config, [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame, [dclDragLintWizard]DragLint.Plugin.PlugUiCore</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleOverride = record
    /// <summary>The rule id the entry is keyed by (case as written).</summary>
    RuleId      : string;
    /// <summary>Unit names (no path, no extension) in which the rule is silent.</summary>
    ExcludeUnits: TArray<string>;
    /// <summary>True when the entry has an "enabled" key.</summary>
    HasEnabled  : Boolean;
    /// <summary>The "enabled" value; False = disabled in this project.</summary>
    Enabled     : Boolean;
    /// <summary>The one-line reason the user gave; '' when absent.</summary>
    Reason      : string;
    /// <summary>The date the entry was written (yyyy-mm-dd); '' when absent.</summary>
    Date        : string;
  end;

  /// <summary>Configurable naming conventions read from the drag-lint-lint.json
  /// "naming" block. Empty-string prefixes disable that prefix check; empty
  /// ConstCase disables const casing. KeywordCase='' disables reserved-word-casing;
  /// ShortIdentifierCheck=False (default) disables hungarian-or-short-identifier.
  /// Defaults match the project conventions (TMyClass / EMyException / IMyIntf /
  /// PMyType / FMyField / pMyParam, PascalCase, lowercase keywords).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Diagnostics.NamingChecks.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Lint.Config.pas) ?, [drag-lint]declaration (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]declaration (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.CLI.LintRun.EmitFixDiff (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FixPossibleCommand (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.PlanMultiOwnerNaming (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.Diagnostics.NamingChecks.ExpectedClassPrefix (DRagLint.Diagnostics.NamingChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check (DRagLint.Diagnostics.NamingChecks.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.Load (DRagLint.Lint.Config.pas), [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject (DRagLint.Lint.ConfigWriter.pas) ?,
  /// [drag-lint]DRagLint.Refactor.MultiProjectRename.OpenOwners (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.PlanMultiProjectRename (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.BuildNamingFixEdits (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.BuildNamingTargets (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.NamingCandidates (DRagLint.Refactor.NamingFix.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.Diagnostics.NamingChecks, [dclDragLintWizard,drag-lint]DRagLint.Lint.Config, [dclDragLintWizard]DRagLint.Lint.ConfigWriter, [drag-lint]DRagLint.Refactor.MultiProjectRename, [drag-lint]DRagLint.Refactor.NamingFix</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNamingConfig = record
    ClassPrefix, ExceptionPrefix, InterfacePrefix, PointerPrefix: string;
    FieldPrefix, ParamPrefix: string;
    MethodCase, LocalCase   : string;        // 'PascalCase' | 'UPPER_CASE' | 'camelCase'
    ConstCase               : TArray<string>;
    /// <returns><!-- drag-lint:auto type -->TNamingConfig</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.Load (DRagLint.Lint.Config.pas), DragLint.Plugin.Editor.FetchHoverModel (DragLint.Plugin.Editor.pas) ?, DragLint.Plugin.Editor.ParseHoverBundleReply (DragLint.Plugin.Editor.pas) ?, DragLint.Plugin.Editor.ParseHoverModelJson (DragLint.Plugin.Editor.pas) ?, DragLint.Plugin.Editor.RequestHoverBundleAsync (DragLint.Plugin.Editor.pas) ? (+9 more)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    KeywordCase             : string;        // 'lowercase' (default) | '' disables reserved-word-casing
    MinIdentifierLen        : Integer;       // shortest allowed identifier (hungarian-or-short rule)
    HungarianPrefixes       : TArray<string>;// type-prefix denylist for the hungarian rule
    ShortIdentifierCheck    : Boolean;       // master on/off for hungarian-or-short-identifier (default False)
    ParamPrefixes           : TArray<string>;// param-name-prefix: ACCEPTED prefixes (default p, A); empty disables the rule
    ParamExempt             : TArray<string>;// param-name-prefix: parameter names never reported (whole name, case-insensitive; default Value, Source, Owner)
    ParamHungarian          : string;        // 'allowed' (default): a hungarian_prefixes typed prefix also satisfies param-name-prefix; 'off': it does not
    /// <returns><!-- drag-lint:auto type -->TNamingConfig</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Ai.Remarks.PlanAiRemarksEdit (DRagLint.Ai.Remarks.pas) ?, DRagLint.Ai.Remarks.ReadAiBundleDescription (DRagLint.Ai.Remarks.pas) ?, DRagLint.Charts.AskVerb.AskCommandOf (DRagLint.Charts.AskVerb.pas) ?, DRagLint.Charts.AskVerb.ParseAskArgs (DRagLint.Charts.AskVerb.pas) ?, DRagLint.Lint.Config.TLintConfig.Load (DRagLint.Lint.Config.pas) (+1941 more)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Default: TNamingConfig; static;
  end;

  /// <summary>Per-project lint configuration loaded from drag-lint-lint.json:
  /// severity overrides, enable/disable lists, metric thresholds, and named
  /// profiles. A value type -- Load returns a fresh copy; AddEnabled/AddDisabled
  /// mutate the local copy in place. An unloaded (default) config is a no-op:
  /// every rule kept at its declared severity, every threshold = the passed
  /// default.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.LintRun.pas) ?, [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.CLI.TeamExport.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ConcurrencyChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ControlFlowChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.DeclChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.DeclParityChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.DisallowedChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ExceptionThreadChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ExprChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ModernizeChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.OwnershipChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ParityExtChecks.pas) ?,
  /// [drag-lint]declaration (DRagLint.Diagnostics.PpChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.SizeChecks.pas) ?, [drag-lint]declaration (DRagLint.Lint.ClassMetrics.pas), [dclDragLintWizard,drag-lint]declaration (DRagLint.Lint.Config.pas), [dclDragLintWizard]declaration (DRagLint.Lint.ConfigWriter.pas) ?, [drag-lint]declaration (DRagLint.Lint.HouseStyle.pas) ?, [drag-lint]declaration (DRagLint.Lint.OwnFilter.pas) ?, [dclDragLintWizard]declaration (DragLint.Plugin.LintOptionsFrame.pas) ?, [drag-lint]declaration (DRagLint.V151.Api.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMB.Support.pas) ?, [drag-lint]declaration (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]declaration (DRagLint.V156.THR.Support.pas) ?, [drag-lint]declaration (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]declaration (DRagLint.V270.OptIn.pas) ?, [drag-lint]declaration (DRagLint.V280.FontSettings.pas) ?, [drag-lint]declaration (DRagLint.V290.NewaSameValue.pas) ?,
  /// [drag-lint]declaration (DRagLint.V290.NewaUnusedResult.pas) ?, [drag-lint]declaration (DRagLint.V300.VisualColours.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.FontReplace.CheckForms (DRagLint.CLI.FontReplace.pas), [drag-lint]DRagLint.CLI.LintRun.BuildExceptionRewriteEdits (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DropUnitExcludedFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LayeringAsked (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LayeringFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LibraryRulesNotRun (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.LintFileOptIn (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProgramFileRulesNotRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRuleFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRulesNotAsked (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRulesNotRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRulesOptIn (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRulesWanted (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.QueryRulesLeftOff (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.RuleKeptByRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.RunTaintRules (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.SharedChecksWithheld (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.TaintFindings (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.OldPrograms.StyleRules (DRagLint.CLI.OldPrograms.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.Support.ApplyComplianceProfile (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.DocExcludePredicate (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.RoutineMetricFindings (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBoundsNilChecker.Check (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check (DRagLint.Diagnostics.ConcurrencyChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ControlFlowChecks.TControlFlowChecker.Check (DRagLint.Diagnostics.ControlFlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclChecks.TDeclChecker.Check (DRagLint.Diagnostics.DeclChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TDeclParityChecker.Check (DRagLint.Diagnostics.DeclParityChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DisallowedChecks.MakeFinding (DRagLint.Diagnostics.DisallowedChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DisallowedChecks.ScanKind (DRagLint.Diagnostics.DisallowedChecks.pas), [drag-lint]DRagLint.Diagnostics.DisallowedChecks.TDisallowedChecker.Check (DRagLint.Diagnostics.DisallowedChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check (DRagLint.Diagnostics.ExceptionThreadChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ExprChecks.TExprChecker.Check (DRagLint.Diagnostics.ExprChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ModernizeChecks.TModernizeChecker.Check (DRagLint.Diagnostics.ModernizeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.OwnershipChecks.TOwnershipChecker.Check (DRagLint.Diagnostics.OwnershipChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.ParityExtChecks.TParityExtChecker.Check (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.PpChecks.TPpChecker.Check (DRagLint.Diagnostics.PpChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check (DRagLint.Diagnostics.SizeChecks.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run (DRagLint.Lint.ClassMetrics.pas), [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.Load (DRagLint.Lint.Config.pas), [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject (DRagLint.Lint.ConfigWriter.pas) ?, [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.LoadOrDefault (DRagLint.Lint.ConfigWriter.pas), [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SaveToFile (DRagLint.Lint.ConfigWriter.pas) ?, [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SaveToProfile (DRagLint.Lint.ConfigWriter.pas) ?,
  /// [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleDisabled (DRagLint.Lint.ConfigWriter.pas) ?, [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleEnabled (DRagLint.Lint.ConfigWriter.pas) ?, [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetSeverity (DRagLint.Lint.ConfigWriter.pas) ?, [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetThreshold (DRagLint.Lint.ConfigWriter.pas) ?, [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.ToJson (DRagLint.Lint.ConfigWriter.pas) ?, [drag-lint]DRagLint.Lint.HouseStyle.THouseStyleFilter.Create (DRagLint.Lint.HouseStyle.pas) ?, [drag-lint]DRagLint.Lint.OwnFilter.TOwnFilter.Classify (DRagLint.Lint.OwnFilter.pas), [drag-lint]DRagLint.Lint.OwnFilter.TOwnFilter.VendoredReason (DRagLint.Lint.OwnFilter.pas), [drag-lint]DRagLint.LSP.Completion.EditorConfig (DRagLint.LSP.Completion.pas),
  /// [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.LintConfigTargetCompiler (DRagLint.LSP.Completion.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.GetNamingString (DragLint.Plugin.LintOptionsFrame.pas) ?, [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.LoadParamInitText (DragLint.Plugin.LintOptionsFrame.pas) ?, [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.SetNamingString (DragLint.Plugin.LintOptionsFrame.pas) ?, [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Create (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ProfileSelected (DragLint.Plugin.LintOptionsFrame.pas),
  /// [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ShowCatalog (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TOverridesDialog.RevertClick (DragLint.Plugin.LintOptionsFrame.pas), [drag-lint]DRagLint.Query.Flow.ProjectPaths (DRagLint.Query.Flow.pas), [drag-lint]DRagLint.Report.CodeLists.TCodeListReader.ReadVarParams (DRagLint.Report.CodeLists.pas), [drag-lint]DRagLint.Report.FormCheck.TFormCheck.MakeContext (DRagLint.Report.FormCheck.pas), [drag-lint]DRagLint.V151.Api.TV151FileCtx.Make (DRagLint.V151.Api.pas) ?, [drag-lint]DRagLint.V151.Api.TV151ProjectCtx.Make (DRagLint.V151.Api.pas) ?, [drag-lint]DRagLint.V151.DFMB.Support.CheckCircular (DRagLint.V151.DFMB.Support.pas) ?,
  /// [drag-lint]DRagLint.V151.DFMB.Support.CheckDisallowed (DRagLint.V151.DFMB.Support.pas), [drag-lint]DRagLint.V151.DFMB.Support.CheckDupBinding (DRagLint.V151.DFMB.Support.pas) ?, [drag-lint]DRagLint.V151.DFMB.Support.CheckMasterFields (DRagLint.V151.DFMB.Support.pas) ?, [drag-lint]DRagLint.V151.DFMB.Support.CheckRequired (DRagLint.V151.DFMB.Support.pas) ?, [drag-lint]DRagLint.V151.DFMB.Support.CheckTypeMismatch (DRagLint.V151.DFMB.Support.pas) ?, [drag-lint]DRagLint.V151.DFMB.Support.NewFinding (DRagLint.V151.DFMB.Support.pas) ?, [drag-lint]DRagLint.V151.DFMB.Support.TDfmBChecker.Run (DRagLint.V151.DFMB.Support.pas) ?, [drag-lint]DRagLint.V152.DEFAULTS.V152FormObjectExemptList (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]DRagLint.V154.DFM.PolicyNamesProp (DRagLint.V154.DFM.pas) ?, [drag-lint]DRagLint.V156.THR.Support.LockOrderInversions (DRagLint.V156.THR.Support.pas) ?, [drag-lint]DRagLint.V156.THR.Support.TLockOrderRun.Run (DRagLint.V156.THR.Support.pas) ?,
  /// [drag-lint]DRagLint.V167.RCG4.NewFinding (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.Create (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V270.OptIn.V270OptIn (DRagLint.V270.OptIn.pas) ?, [drag-lint]DRagLint.V280.FontSettings.TFontSettings.Read (DRagLint.V280.FontSettings.pas) ?, [drag-lint]DRagLint.V290.NewaSameValue.CheckSameValues (DRagLint.V290.NewaSameValue.pas) ?, [drag-lint]DRagLint.V290.NewaSameValue.FindingOf (DRagLint.V290.NewaSameValue.pas) ?, [drag-lint]DRagLint.V290.NewaUnusedResult.CheckUnusedResults (DRagLint.V290.NewaUnusedResult.pas) ?, [drag-lint]DRagLint.V290.NewaUnusedResult.FindingOf (DRagLint.V290.NewaUnusedResult.pas) ?, [drag-lint]DRagLint.V300.VisualColours.MeaningNames (DRagLint.V300.VisualColours.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.FontReplace, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OldPrograms, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.TeamExport, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks, [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks, [drag-lint]DRagLint.Diagnostics.ControlFlowChecks, [drag-lint]DRagLint.Diagnostics.DeclChecks, [drag-lint]DRagLint.Diagnostics.DeclParityChecks, [drag-lint]DRagLint.Diagnostics.DisallowedChecks, [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks, [drag-lint]DRagLint.Diagnostics.ExprChecks, [drag-lint]DRagLint.Diagnostics.ModernizeChecks, [drag-lint]DRagLint.Diagnostics.OwnershipChecks, [drag-lint]DRagLint.Diagnostics.ParityExtChecks, [drag-lint]DRagLint.Diagnostics.PpChecks, [drag-lint]DRagLint.Diagnostics.SizeChecks, [drag-lint]DRagLint.Lint.ClassMetrics, [dclDragLintWizard,drag-lint]DRagLint.Lint.Config,
  /// [dclDragLintWizard]DRagLint.Lint.ConfigWriter, [drag-lint]DRagLint.Lint.HouseStyle, [drag-lint]DRagLint.Lint.OwnFilter, [drag-lint]DRagLint.LSP.Completion, [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame, [drag-lint]DRagLint.Query.Flow, [drag-lint]DRagLint.Report.CodeLists, [drag-lint]DRagLint.Report.FormCheck, [drag-lint]DRagLint.V151.Api, [drag-lint]DRagLint.V151.DFMB.Support, [drag-lint]DRagLint.V152.DEFAULTS, [drag-lint]DRagLint.V154.DFM, [drag-lint]DRagLint.V156.THR.Support, [drag-lint]DRagLint.V167.RCG4, [drag-lint]DRagLint.V200.RuleSec2, [drag-lint]DRagLint.V270.OptIn, [drag-lint]DRagLint.V280.FontSettings, [drag-lint]DRagLint.V290.NewaSameValue, [drag-lint]DRagLint.V290.NewaUnusedResult, [drag-lint]DRagLint.V300.VisualColours</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLintConfig = record
  strict private
    FDisabled    : TArray<string> ;
    FEnabled     : TArray<string> ;
    FNamed       : TArray<string> ; { the part of FEnabled that this run named itself (AddEnabled: --enable, --fix-rule) }
    FOvDisabled  : TArray<string> ; { ids disabled ONLY by a rule_overrides entry: effective, never written to the top-level "disabled" (B44) }
    FOvEnabled   : TArray<string> ; { ids enabled ONLY by a rule_overrides entry }
    FAutoFix     : TArray<string> ;
    FAutoFixOff  : TArray<string> ;
    FSevNames    : TArray<string> ; // parallel arrays: rule id -> severity
    FSevValues   : TArray<string> ;
    FThreshNames : TArray<string> ; // parallel arrays: metric name -> value
    FThreshValues: TArray<Integer>;
    { v(2026-08-10): "exclude_paths" -- case-insensitive globs matched against a
      file's FULL path. A match drops the file from the lint scan entirely.

      This is a LINT-scope filter, deliberately NOT an index-scope one. Vendored
      code (third_party\delphi-tree-sitter) is in the index because it is part of
      the .dproj compile closure -- excluding it there would strand symbol
      resolution for everything that uses it. But it is not this repo's code to
      restyle: 134 of drag-lint's own 2,765 findings sat in it, 95 of them
      method-pascalcase on C bindings (ts_query_cursor_new), where "fixing" the
      name would diverge from upstream and make every future sync a conflict.
      the byte guard (DLT.V311nops.Bytes) already exempts the same directory
      for the same stated reason; lint did not, and the two should agree. }
    FExcludePaths: TArray<string> ;
    FStrNames    : TArray<string> ; // parallel arrays: string option name -> value (INBOX-151 #18)
    FStrValues   : TArray<string> ;
    /// <summary>Reads the top-level string options (STRING_OPTION_KEYS) of AObj; a key that is
    /// present replaces the value held, so a profile overrides the top level.</summary>
    /// <param name="AObj">Top-level or profile object.</param>
    /// <exception cref="ELintConfigError">A string option is neither a string nor an array of strings.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.ApplyConfigObject (DRagLint.Lint.Config.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.HasStringOption, DRagLint.Lint.Config.TLintConfig.SetStringOption, DRagLint.Lint.Config.TLintConfig.StringOption, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONObject.GetValue, System.StrUtils.MatchStr, System.StrUtils.MatchText, System.SysUtils.Exception.CreateFmt, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 30 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.HasStringOption"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.SetStringOption"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.StringOption"/>
    /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
    /// <seealso cref="System.JSON.TJSONArray.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyStringOptions(const AObj: TJSONObject);
    /// <param name="AArr"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AId"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.HasStringOption (DRagLint.Lint.Config.pas), DRagLint.Lint.Config.TLintConfig.IsAutoFix (DRagLint.Lint.Config.pas), DRagLint.Lint.Config.TLintConfig.IsAutoFixOff (DRagLint.Lint.Config.pas), DRagLint.Lint.Config.TLintConfig.IsNamedByRun (DRagLint.Lint.Config.pas), DRagLint.Lint.Config.TLintConfig.ShouldKeep (DRagLint.Lint.Config.pas) (+3 more)</para>
    /// <para>Calls: System.SysUtils.SameText/2, System.SysUtils.Trim</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Contains(const AArr: TArray<string>; const AId: string): Boolean; static;
    /// <summary>Parses a "naming" JSON object and applies each present field
    /// over the current Naming record (field-wise; absent keys are left
    /// unchanged).</summary>
    /// <param name="ANaming"><!-- drag-lint:auto type -->const TJSONObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.ApplyConfigObject (DRagLint.Lint.Config.pas)</para>
    /// <para>Calls: System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONObject.GetValue, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.StrToIntDef, System.SysUtils.Trim</para>
    /// <para>Complexity: 24 (cyclomatic, outer body), 61 lines (full implementation)</para>
    /// <para>Reads: Naming</para>
    /// <para>Pure</para>
    /// <seealso cref="System.JSON.TJSONArray.GetEnumerator"/>
    /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.StrToIntDef"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyNamingObject(const ANaming: TJSONObject);
    /// <summary>Applies a config JSON object to this instance. When AReplace
    /// is True the disabled/enabled/severity/thresholds arrays are cleared
    /// before merging (profile-override semantics); when False they are
    /// appended (top-level base semantics).</summary>
    /// <param name="AObj"><!-- drag-lint:auto type -->const TJSONObject</param>
    /// <param name="AReplace"><!-- drag-lint:auto type -->Boolean</param>
    /// <exception cref="ELintConfigError"><!-- drag-lint:auto exc -->config: "disallowed" must be an object with methods/types/names/dfm_properties lists; config: params.index-possibly-out-of-range.exception_class must be a Pascal class name; via DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject: config: disallowed.%s must be an array of objects; via DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject: config: disallowed.%s[%d] "%s" must be Class.Property or Class.Property=Value; via DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject: config: disallowed.%s[%d] must be an object with "name" (+7 more)</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.ApplyHouseProfile (DRagLint.Lint.Config.pas), DRagLint.Lint.Config.TLintConfig.Load (DRagLint.Lint.Config.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.HasNameForm, DRagLint.Lint.Config.TLintConfig.ApplyConfigObject.ApplyList, DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject, DRagLint.Lint.Config.TLintConfig.ApplyNamingObject, DRagLint.Lint.Config.TLintConfig.ApplyRuleParams, DRagLint.Lint.Config.TLintConfig.ApplyStringOptions, DRagLint.Lint.Config.TLintConfig.ApplyV152Keys, DRagLint.Lint.Config.TLintConfig.SetSeverityPair, System.JSON.TJSONAncestor.Value, System.JSON.TJSONObject.GetEnumerator (+6 more)</para>
    /// <para>Complexity: 25 (cyclomatic, outer body), 114 lines (full implementation)</para>
    /// <para>Reads: FDisabled, FEnabled, FAutoFix, FAutoFixOff, FExcludePaths, IfdefAllow, PlatformDivergentAllow, VendoredFolders (+5 more)   Writes: GodClassIncludeVendored, TargetCompiler, FThreshValues, FThreshNames, IndexGuardExceptionClass, MemberPrivateSuggestStrict, TaintJson, ExceptionsUnit (+1 more)</para>
    /// <seealso cref="DRagLint.Core.DelphiName.HasNameForm"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject.ApplyList"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyNamingObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyRuleParams"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyConfigObject(const AObj: TJSONObject; AReplace: Boolean);
    /// <summary>Parses the 1.52 keys "rule_overrides", "form_object_without_field" and
    /// "rule_time_budget_ms" (PLAN section 5 D1 / D3 / D9).</summary>
    /// <param name="AObj">Top-level or profile object.</param>
    /// <exception cref="ELintConfigError">A key is present with the wrong JSON shape.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.ApplyConfigObject (DRagLint.Lint.Config.pas)</para>
    /// <para>Calls: Default, DRagLint.Lint.Config.TLintConfig.ApplyV152Keys.ReadNames, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONObject.GetEnumerator, System.JSON.TJSONObject.GetValue, System.JSON.TJSONString.Value, System.SysUtils.Exception.Create/1, System.SysUtils.StrToIntDef, System.SysUtils.Trim</para>
    /// <para>Complexity: 24 (cyclomatic, outer body), 84 lines (full implementation)</para>
    /// <para>Reads: AuthorizationChecks, AuthorizationActions, AuthorizationHandlers, FOvEnabled, FOvDisabled, RuleOverrides, FormObjectExemptClasses   Writes: FOvEnabled, FOvDisabled, RuleOverrides, FormObjectExemptClasses, FormObjectNoDefaultList, SchemaLocalNamingMatch, RuleTimeBudgetSet, RuleTimeBudgetRaw</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyV152Keys.ReadNames"/>
    /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
    /// <seealso cref="System.JSON.TJSONArray.GetEnumerator"/>
    /// <seealso cref="System.JSON.TJSONObject.GetEnumerator"/>
    /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyV152Keys(const AObj: TJSONObject);
    { 2.3 HOUSEPROF23: stores every scalar of params -> rule -> name for RuleParam and checks the values of
      VALUE_PARAMS. }
    procedure ApplyRuleParams(const AParams: TJSONObject);
    /// <summary>Parses the "disallowed" block into DisallowedMethods / Types / Names /
    /// DfmProperties.</summary>
    /// <param name="ABlock">The "disallowed" JSON object.</param>
    /// <param name="AReplace">True for a profile (lists replaced), False to append.</param>
    /// <exception cref="ELintConfigError">Block, list or entry is malformed.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.ApplyConfigObject (DRagLint.Lint.Config.pas)</para>
    /// <para>Calls: Copy, Default, DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject.ApplyEntries, Pos, System.JSON.TJSONObject.GetEnumerator, System.JSON.TJSONObject.GetValue, System.JSON.TJSONObject.TEnumerator.GetCurrent, System.JSON.TJSONObject.TEnumerator.MoveNext, System.JSON.TJSONString.Value, System.StrUtils.StartsText, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 79 lines (full implementation)</para>
    /// <para>Reads: DisallowedMethods, DisallowedTypes, DisallowedNames, DisallowedDfmProperties   Writes: DisallowedDfmProperties</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject.ApplyEntries"/>
    /// <seealso cref="System.JSON.TJSONObject.GetEnumerator"/>
    /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
    /// <seealso cref="System.JSON.TJSONObject.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.JSON.TJSONObject.TEnumerator.MoveNext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyDisallowedObject(const ABlock: TJSONObject; AReplace: Boolean);
  public
    /// <summary>Entries of "disallowed"."methods" (disallowed-method rule). Empty when
    /// absent, which keeps the rule silent.</summary>
    DisallowedMethods: TArray<TDisallowedEntry>;
    /// <summary>Entries of "disallowed"."types" (disallowed-type rule).</summary>
    DisallowedTypes: TArray<TDisallowedEntry>;
    /// <summary>Entries of "disallowed"."names" (disallowed-name rule).</summary>
    DisallowedNames: TArray<TDisallowedEntry>;
    /// <summary>Entries of "disallowed"."dfm_properties" (disallowed-dfm-property, INBOX-151 #3):
    /// Name is Class.Property or Class.Property=Value ('*' = any class), without the 'dfm:'
    /// prefix (a prefix written there is stripped on load).</summary>
    /// <remarks>Read the form policy through DfmPolicyEntries, which adds the 'dfm:' entries of
    /// DisallowedNames (the older spelling, kept as the fallback).</remarks>
    DisallowedDfmProperties: TArray<TDisallowedEntry>;
    /// <summary>Folder of the loaded config file, with a trailing path delimiter; empty for an
    /// unloaded (default) config. Relative paths in string options resolve against it.</summary>
    ConfigDir: string;
    /// <summary>The text of the loaded config file; empty when none was loaded.</summary>
    LoadedText: string;
    /// <summary>The profile name Load was given; empty for none.</summary>
    LoadedProfile: string;
    /// <summary>Naming conventions parsed from the "naming" block; always
    /// populated with TNamingConfig.Default when no block is present.</summary>
    Naming: TNamingConfig;
    /// <summary>The `taint` objects of the config, as JSON text, in the order they were read (top level,
    /// then the profile); TTaintRules.LoadConfig merges them over the built-in catalogues.</summary>
    /// <remarks>Kept as text so this unit does not depend on the taint unit; additive on purpose --
    /// a profile adds to the top level rather than replacing it (the merge is additive by design).</remarks>
    TaintJson: TArray<string>;
    /// <summary>The unit that owns this project's exception classes, from
    /// "exceptions": { "unit": "..." }. EMPTY when the block is absent, and that
    /// is the OFF switch for the whole feature: raise-bare-exception then reports
    /// exactly the text it always did.</summary>
    /// <remarks>Opting in costs one extra AST walk per linted file, so the empty
    /// case must stay genuinely free -- the walk is skipped, not filtered.</remarks>
    ExceptionsUnit: string;
    /// <summary>Ancestor of every generated exception class, from
    /// "exceptions" key "root". DEFAULT_EXCEPTIONS_ROOT when the block is
    /// present but names none; empty when the block is absent.</summary>
    /// <remarks>Its declaring unit is resolved through the index and added to
    /// the generated unit's uses clause, so a house base class in another unit
    /// works without the user editing the generated file -- which they must
    /// never have to do, because the block is rewritten on every run.</remarks>
    ExceptionsRoot: string;
    /// <summary>The exception class the index-possibly-out-of-range autofix raises, from
    /// "params" -> "index-possibly-out-of-range" -> "exception_class". EMPTY when not
    /// configured; the rule then uses EArgumentOutOfRangeException.</summary>
    /// <remarks>Validated as a (dotted) Pascal identifier on load; anything else raises
    /// ELintConfigError, because the text is pasted into source by the fix.</remarks>
    IndexGuardExceptionClass: string;
    /// <summary>member-could-be-private: also propose the strict forms (private to strict private, protected to strict protected / strict private), from "params" -> "member-could-be-private" -> "suggest-strict" (true / false). False when absent.</summary>
    /// <remarks>Off by default (1.7 MEMBERPRIV23, gap G-24): a private member is already tight enough for the default advice, which only reports visibility WIDER than private.</remarks>
    MemberPrivateSuggestStrict: Boolean;
    /// <summary>Conditional symbols the ifdef-undefined-symbol rule treats as
    /// defined, from the top-level "ifdef_allow" string array. For defines set
    /// in third-party .inc files the project never includes directly (a
    /// library version symbol, for example). Compared case-insensitively.</summary>
    /// <remarks>Empty when the key is absent. A profile that names the key
    /// replaces the list; the top level appends.</remarks>
    IfdefAllow: TArray<string>;
    /// <summary>Conditional symbols whose Win32 / Win64 split is deliberate, so
    /// platform-divergent-define does not report them; from the top-level
    /// "platform_divergent_allow" string array. Compared case-insensitively.</summary>
    /// <remarks>Empty when the key is absent. A profile that names the key
    /// replaces the list; the top level appends. Not written by
    /// TLintConfigWriter, which preserves the key verbatim.</remarks>
    PlatformDivergentAllow: TArray<string>;
    /// <summary>Folder names lint-all treats as vendored code besides the built-in ones, from the
    /// top-level "vendored_folders" string array; "-name" takes a built-in name out.</summary>
    /// <remarks>Whole folder names, case-insensitive. A profile that names the key replaces the
    /// list; the top level appends. Read by DRagLint.Lint.OwnFilter.</remarks>
    VendoredFolders: TArray<string>;
    /// <summary>Path globs (as exclude_paths) lint-all always treats as the project's own code, from
    /// the top-level "own_paths" string array.</summary>
    /// <remarks>Beats a vendored folder name, a library path and "outside the ownRoots"; loses to
    /// exclude_paths and excludeRoots. Same profile rule as VendoredFolders.</remarks>
    OwnPaths: TArray<string>;
    /// <summary>True = god-class also reports classes of vendored / third-party units; from the top-level
    /// "god_class_include_vendored" boolean.</summary>
    /// <remarks>Default False: god-class (and only it) skips a unit the run classifies as vendored (a vendored
    /// folder name, a library path, a conditional copy), because a vendor class is not this codebase's design
    /// debt. A scalar, so a profile simply overrides it; lint-all --lint-third-party has the same effect for
    /// one run.</remarks>
    GodClassIncludeVendored: Boolean;
    /// <summary>The raw "target_compiler" token (two-way modernize, 1.38): a
    /// product version (13, 12, 10.4, XE7 ...), a CompilerVersion (37, 36 ...)
    /// or "auto". Empty when the key is absent.</summary>
    /// <remarks>Not validated here -- DRagLint.Lint.TargetCompiler.
    /// ResolveTargetCompiler parses it (and refuses an unknown token) after the
    /// command line had its say. A profile that names the key replaces the
    /// top-level value, so a "legacy" profile can pin 12 while the top level
    /// stays 13.</remarks>
    TargetCompiler: string;
    /// <summary>The "rule_overrides" block (PLAN 1.52 D1), one entry per rule id, file order.</summary>
    /// <remarks>An entry with "enabled": false also lands in the disabled list (and true in the
    /// enabled list), so ShouldKeep honours project scope with no further wiring; unit scope is
    /// asked per finding through IsRuleExcludedInUnit. A profile appends its entries.</remarks>
    RuleOverrides: TArray<TRuleOverride>;
    /// <summary>"form_object_without_field" -> "exempt_classes" (PLAN 1.52 D3): class names
    /// the rule never reports; a trailing '*' is the only wildcard. Empty when absent.</summary>
    FormObjectExemptClasses: TArray<string>;
    /// <summary>True when "form_object_without_field" -> "use_default_list" is false: the
    /// shipped rules\form-object-without-field.exempt.txt is then ignored.</summary>
    /// <remarks>Stored negated so an unloaded (Default) config keeps the list ON.</remarks>
    FormObjectNoDefaultList: Boolean;
    /// <summary>"ide_required_units" (v162 FP-WITH2.1b): unit-name PREFIXES the IDE re-adds to the uses clause
    /// of a form that carries a matching component (unused-unit-in-uses skips them for a unit whose sibling .dfm
    /// instantiates a Tcx / Tdx component). Empty when absent.</summary>
    /// <remarks>A non-empty list REPLACES the built-in default (cx, dx); list both to keep it. Per config (see
    /// EffectiveIdeRequiredUnits): nothing is shared between two loaded configs.</remarks>
    IdeRequiredUnits: TArray<string>;
    /// <summary>"schema_rules" -> "local_naming_match" (owner FR-6, 1.54 G-72): a local named after a
    /// field (tDIMABBR, fldDIMABBR) counts as that field for the schema rules. False when absent.</summary>
    SchemaLocalNamingMatch: Boolean;
    /// <summary>"authorization" -> "checks": the routines, flags and attributes that check the rights of the caller
    /// (rule privileged-action-without-check). Empty when absent.</summary>
    /// <remarks>Name patterns with `*` and `?`; a profile's list is appended to the top-level one.</remarks>
    AuthorizationChecks: TArray<string>;
    /// <summary>"authorization" -> "actions": the project routines only a checked caller may reach. Empty when absent.</summary>
    AuthorizationActions: TArray<string>;
    /// <summary>"authorization" -> "handlers": when given, only a path that starts in a routine of this list is reported.</summary>
    AuthorizationHandlers: TArray<string>;
    /// <summary>True when the config gave "rule_time_budget_ms" (PLAN 1.52 D9).</summary>
    RuleTimeBudgetSet: Boolean;
    /// <summary>The "rule_time_budget_ms" value as given (0 = budget off); read it through
    /// RuleTimeBudgetMs, which applies the default when the key is absent.</summary>
    RuleTimeBudgetRaw: Integer;
    /// <summary>True when Load found a profile named AProfile under "profiles" in the
    /// config file. A built-in compliance profile name applies only when this is False
    /// (a user-defined profile of the same name wins).</summary>
    UserProfileFound: Boolean;
    /// <summary>The profile the config file asks for in its top-level "profile" key, trimmed; '' without the key.
    /// It applies when neither --profile nor the project setting lint.profile names one.</summary>
    ActiveProfile: string;
    /// <summary>The names under "profiles" of the config that was loaded.</summary>
    OwnProfileNames: TArray<string>;
    /// <summary>LoadForIde: the sentence for a profile name that does not exist, '' when all is well. The editor has no run
    /// to refuse, so it lints with the plain config and shows this.</summary>
    ProfileProblem: string;
    /// <summary>The per-rule, per-file runtime budget (PLAN 1.52 D9).</summary>
    /// <returns>"rule_time_budget_ms" when given (0 = off), else DEFAULT_RULE_TIME_BUDGET_MS.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: if RuleTimeBudgetSet then RuleTimeBudgetRaw</para>
    /// <para>Reads: RuleTimeBudgetSet, RuleTimeBudgetRaw</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RuleTimeBudgetMs: Integer;
    /// <summary>Whether form-object-without-field also reads the shipped exempt-class list.</summary>
    /// <returns>False only when the config says "use_default_list": false.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V152.DEFAULTS.V152FormObjectExemptList (DRagLint.V152.DEFAULTS.pas)</para>
    /// <para>Returns: not FormObjectNoDefaultList</para>
    /// <para>Reads: FormObjectNoDefaultList</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FormObjectUseDefaultList: Boolean;
    /// <summary>REVFIX-162A S2: the "ide_required_units" prefixes THIS config gives.</summary>
    /// <returns>Lower-case, trimmed prefixes; the built-in pair cx, dx when the key is absent or empty.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ProjectRuleFindings (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
    /// <para>Reads: IdeRequiredUnits</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EffectiveIdeRequiredUnits: TArray<string>;
    /// <summary>Unit-scope "Disable rule" (PLAN 1.52 D1): is ARuleId silenced in this unit?</summary>
    /// <param name="ARuleId">Rule id of the finding (case-insensitive).</param>
    /// <param name="AUnitOrPath">A unit name or a file path; the path is reduced to its
    /// base name without extension before the case-insensitive compare.</param>
    /// <returns>True when a "rule_overrides" entry for ARuleId lists the unit in "exclude_units".</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DropUnitExcludedFindings (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.WithoutSourceExt, System.SysUtils.ExtractFileName, System.SysUtils.SameText/2</para>
    /// <para>Returns: False</para>
    /// <para>Reads: RuleOverrides</para>
    /// <seealso cref="DRagLint.Lint.Config.WithoutSourceExt"/>
    /// <seealso cref="System.SysUtils.ExtractFileName"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsRuleExcludedInUnit(const ARuleId, AUnitOrPath: string): Boolean;
    /// <summary>The "rule_overrides" entry of one rule (for `rules --json` disabled_by).</summary>
    /// <param name="ARuleId">Rule id (case-insensitive).</param>
    /// <param name="AOverride">The entry when found; Default otherwise.</param>
    /// <returns>True when the config has an entry for ARuleId.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: Default, System.SysUtils.SameText/2</para>
    /// <para>Returns: True; False</para>
    /// <para>Reads: RuleOverrides</para>
    /// <para>Mutates: AOverride (out)</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindRuleOverride(const ARuleId: string; out AOverride: TRuleOverride): Boolean;
    /// <summary>True when AFilePath matches any glob in AGlobs (case-insensitive;
    /// '/' and '\' equivalent). The matcher behind IsPathExcluded and the
    /// per-entry "except" lists.</summary>
    /// <param name="AFilePath">Full path of the file.</param>
    /// <param name="AGlobs">Globs; empty entries are ignored.</param>
    /// <returns>False for an empty list or empty path.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.DisallowedChecks.ScanKind (DRagLint.Diagnostics.DisallowedChecks.pas), DRagLint.Lint.Config.TLintConfig.IsPathExcluded (DRagLint.Lint.Config.pas), DRagLint.Lint.OwnFilter.TOwnFilter.Classify (DRagLint.Lint.OwnFilter.pas), DRagLint.Lint.OwnFilter.TOwnFilter.VendoredReason (DRagLint.Lint.OwnFilter.pas), DRagLint.V151.DFMB.Support.CheckDisallowed (DRagLint.V151.DFMB.Support.pas)</para>
    /// <para>Calls: MatchesMask, System.SysUtils.LowerCase/1, System.SysUtils.StringReplace</para>
    /// <para>Returns: False; True</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MatchesAnyGlob(const AFilePath: string; const AGlobs: TArray<string>): Boolean; static;
    /// <summary>Loads config from APath (JSON). Empty/missing APath yields a
    /// no-op default config. If AProfile is non-empty and present under
    /// "profiles", the profile is merged over the top-level values: list fields
    /// (disabled, enabled) are replaced wholesale; map fields (severity,
    /// thresholds, naming) are updated per-key so base entries the profile
    /// omits are inherited unchanged.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AProfile"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TLintConfig -- Observed: Default(TLintConfig).</returns>
    /// <exception cref="ELintConfigError"><!-- drag-lint:auto exc -->via DRagLint.Lint.Config.TLintConfig.ApplyConfigObject: config: "disallowed" must be an object with methods/types/names/dfm_properties lists; via DRagLint.Lint.Config.TLintConfig.ApplyConfigObject: config: params.index-possibly-out-of-range.exception_class must be a Pascal class name</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.OldPrograms.StyleRules (DRagLint.CLI.OldPrograms.pas), [drag-lint]DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.Lint.Config.TLintConfig.LoadForIde (DRagLint.Lint.Config.pas), [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.LoadOrDefault (DRagLint.Lint.ConfigWriter.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.LintConfigTargetCompiler (DRagLint.LSP.Completion.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Create (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ProfileSelected (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig (DragLint.Plugin.LintOptionsFrame.pas),
    /// [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ShowCatalog (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TOverridesDialog.RevertClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Core.JsonFile.ReadSettled, DRagLint.Lint.Config.TLintConfig.ApplyConfigObject, DRagLint.Lint.Config.TNamingConfig.Default, System.JSON.TJSONObject.GetEnumerator, System.JSON.TJSONObject.GetValue, System.JSON.TJSONObject.TEnumerator.GetCurrent, System.JSON.TJSONObject.TEnumerator.MoveNext, System.JSON.TJSONString.Value, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Exception.Create/1, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFilePath, System.SysUtils.Trim</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.JsonFile.ReadSettled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TNamingConfig.Default"/>
    /// <seealso cref="System.JSON.TJSONObject.GetEnumerator"/>
    /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Load(const APath, AProfile: string): TLintConfig; static;
    /// <summary>Returns the configured severity for ARuleId, else ADefault.</summary>
    /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADefault"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ADefault.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FinalizeAndOutput.HandOverRun (DRagLint.CLI.LintRun.pas), DRagLint.CLI.Support.ApplyComplianceProfile (DRagLint.CLI.Support.pas), DRagLint.Diagnostics.DisallowedChecks.MakeFinding (DRagLint.Diagnostics.DisallowedChecks.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas) (+23 more)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Reads: FSevNames, FSevValues</para>
    /// <para>Pure</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ApplySeverity(const ARuleId, ADefault: string): string;
    /// <summary>Keep policy for a finding's rule. Dropped if disabled; an
    /// off-by-default rule (ADefaultDisabled) is dropped unless re-enabled.
    /// redundant-begin-end is dropped while missing-begin-end is kept: the two
    /// ask for opposite styles, and the opt-in one wins (the pair table is RuleYieldsTo).</summary>
    /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADefaultDisabled"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput.HandOverRun (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput.MarkerRuleKeptByRun (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.LibraryRulesNotRun (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.LintFileOptIn (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.ProgramFileRulesNotRun (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.ProjectRulesNotRun (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.ProjectRulesOptIn (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.QueryRulesLeftOff (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.RuleKeptByRun (DRagLint.CLI.LintRun.pas),
    /// [drag-lint]DRagLint.CLI.LintRun.SharedChecksWithheld (DRagLint.CLI.LintRun.pas), [dclDragLintWizard,drag-lint]DRagLint.Lint.Config.TLintConfig.IsEnabled (DRagLint.Lint.Config.pas), [drag-lint]DRagLint.Lint.Config.TLintConfig.ShouldKeep (DRagLint.Lint.Config.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics.KeepRule (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics (DRagLint.LSP.Completion.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas), [drag-lint]DRagLint.V151.Api.TV151ProjectCtx.Wants (DRagLint.V151.Api.pas), [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.CheckFile (DRagLint.V152.RTTI5.pas), [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.CheckFile.Wanted (DRagLint.V154.FLOW.pas), [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.CheckFile.Wanted (DRagLint.V156.MEMB.pas),
    /// [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.CheckFile (DRagLint.V156.OOB2.pas), [drag-lint]DRagLint.V164.REPO.Dfm.TV164REPODfmRules.CheckProject (DRagLint.V164.REPO.Dfm.pas), [drag-lint]DRagLint.V164.REPO.Lookup.RuleRuns (DRagLint.V164.REPO.Lookup.pas), [drag-lint]DRagLint.V167.DataModule.TV167DataModuleRules.AddUnused (DRagLint.V167.DataModule.pas), [drag-lint]DRagLint.V167.DataModule.TV167DataModuleRules.CheckProject (DRagLint.V167.DataModule.pas), [drag-lint]DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckFile.Enabled (DRagLint.V200.RuleSec2.pas), [drag-lint]DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckProject (DRagLint.V200.RuleSec2.pas), [drag-lint]DRagLint.V270.OptIn.V270OptIn (DRagLint.V270.OptIn.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.RuleYieldsTo, DRagLint.Lint.Config.TLintConfig.Contains, DRagLint.Lint.Config.TLintConfig.ShouldKeep, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 14 lines (full implementation)</para>
    /// <para>Reads: FDisabled, FOvDisabled, FEnabled, FOvEnabled, Naming</para>
    /// <para>Pure</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.Lint.Config.RuleYieldsTo"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Contains"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ShouldKeep(const ARuleId: string; ADefaultDisabled: Boolean): Boolean;
    /// <summary>True when the command line of this run names the rule (--enable, --fix-rule) and nothing switches it off.</summary>
    /// <param name="pRuleId">A rule id, case-insensitive.</param>
    /// <returns>False for a rule that only a settings file or a profile switches on.</returns>
    /// <remarks>2.11: a rule with a wider form for a run that asks for it (identifier-case-mismatch) keeps its usual form under a
    /// profile and under the "enabled" list. --rule is not seen here: the callers know it. Effect-free.</remarks>
    function IsNamedByRun(const pRuleId: string): Boolean;
    /// <summary>Every rule id this configuration switches off explicitly: the
    /// top-level "disabled" list (with --disable) plus the rule_overrides
    /// entries that disable. ShouldKeep is False for each of them whatever the
    /// rule's default.</summary>
    /// <returns>The ids, possibly with duplicates; empty when none.</returns>
    /// <remarks>
    /// DISABLEFIX-167: lets a lint run skip the work for these ids
    /// (TLinter.DisabledRuleIds) instead of filtering its output only.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OldPrograms.StyleRules (DRagLint.CLI.OldPrograms.pas)</para>
    /// <para>Returns: FDisabled + FOvDisabled</para>
    /// <para>Reads: FDisabled, FOvDisabled</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ExplicitlyDisabledIds: TArray<string>;
    /// <summary>Convenience: ShouldKeep(ARuleId, False).</summary>
    /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ShouldKeep(ARuleId, False).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.Lint.Config.TLintConfig.IsNamedByRun (DRagLint.Lint.Config.pas), DRagLint.V151.THRA.TV151THRARules.CheckFile (DRagLint.V151.THRA.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckFile (DRagLint.V152.ATLB.pas) (+54 more)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.ShouldKeep</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ShouldKeep"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsEnabled(const ARuleId: string): Boolean;
    /// <summary>Returns True when ARuleId is in the configured auto-fix set.
    /// Independent of enabled/disabled -- a rule may be enabled without being
    /// auto-fixed, or auto-fixed while off by default.</summary>
    /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: Contains(FAutoFix, ARuleId).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.Contains</para>
    /// <para>Reads: FAutoFix</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Contains"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsAutoFix(const ARuleId: string): Boolean;
    /// <summary>True when AFilePath matches any configured "exclude_paths"
    /// glob and must therefore not be linted at all.</summary>
    /// <param name="AFilePath">Full path of the candidate source file.</param>
    /// <returns>True to SKIP the file; False to lint it. Always False when no
    /// exclude_paths are configured, so behaviour is unchanged by default.</returns>
    /// <remarks>
    /// Case-insensitive, and matched against the WHOLE path so a glob
    /// like <c>*\third_party\*</c> selects a directory subtree. This drops the
    /// file before any rule runs -- it is a scope decision, not a per-rule
    /// suppression, because vendored code is not this codebase's quality
    /// signal for ANY rule.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.Support.DocExcludePredicate (DRagLint.CLI.Support.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.MatchesAnyGlob</para>
    /// <para>Returns: MatchesAnyGlob(AFilePath, FExcludePaths)</para>
    /// <para>Reads: FExcludePaths</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.MatchesAnyGlob"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsPathExcluded(const AFilePath: string): Boolean;
    /// <summary>Returns the configured threshold for AName, else ADefault.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADefault"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: ADefault.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.Support.RoutineMetricFindings (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check (DRagLint.Diagnostics.SizeChecks.pas), [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run (DRagLint.Lint.ClassMetrics.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas), [drag-lint]DRagLint.V154.SQL.TV154SQLRules.CheckFile (DRagLint.V154.SQL.pas), [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.CheckDfm (DRagLint.V156.DFMR.pas), [drag-lint]DRagLint.V167.DataModule.TV167DataModuleRules.CheckProject (DRagLint.V167.DataModule.pas), [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckRawBytes (DRagLint.V167.RCF2.pas),
    /// [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile (DRagLint.V167.RCF3.pas), [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile (DRagLint.V167.RCG1.pas)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Reads: FThreshNames, FThreshValues</para>
    /// <para>Pure</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ThresholdFor(const AName: string; ADefault: Integer): Integer;
    /// <summary>The value of a string option (INBOX-151 #18), else ADefault.</summary>
    /// <param name="AName">Option name, case-insensitive (e.g. STROPT_HEADER).</param>
    /// <param name="ADefault">Returned when the config does not set the option.</param>
    /// <returns>The configured text (an array value is joined with sLineBreak), else ADefault.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.ApplyStringOptions (DRagLint.Lint.Config.pas), DRagLint.Lint.Config.TLintConfig.RuleParam (DRagLint.Lint.Config.pas), DRagLint.V151.TXT.TV151TXTRules.CheckRawBytes (DRagLint.V151.TXT.pas), DRagLint.V171.LocalTime.TLocalTimeScan.ReadOption (DRagLint.V171.LocalTime.pas), DRagLint.V280.FontSettings.TFontSettings.Read (DRagLint.V280.FontSettings.pas)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Returns: ADefault</para>
    /// <para>Reads: FStrNames, FStrValues</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function StringOption(const AName, ADefault: string): string;
    /// <summary>True when the config sets the string option AName (even to '').</summary>
    /// <param name="AName">Option name, case-insensitive.</param>
    /// <returns>True when the top level or the applied profile names the key.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.ApplyStringOptions (DRagLint.Lint.Config.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.Contains</para>
    /// <para>Returns: Contains(FStrNames, AName)</para>
    /// <para>Reads: FStrNames</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Contains"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasStringOption(const AName: string): Boolean;
    /// <summary>Sets or replaces the string option AName.</summary>
    /// <param name="AName">Option name; the case of the first write is kept.</param>
    /// <param name="AValue">The text; may be empty.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.ApplyRuleParams (DRagLint.Lint.Config.pas), DRagLint.Lint.Config.TLintConfig.ApplyStringOptions (DRagLint.Lint.Config.pas)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Reads: FStrNames, FStrValues   Writes: FStrValues, FStrNames</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetStringOption(const AName, AValue: string);
    /// <summary>A rule parameter from the config's "params" object: params -> rule id -> name.</summary>
    /// <param name="ARuleId">The rule id, case-insensitive.</param>
    /// <param name="AName">The parameter name, case-insensitive.</param>
    /// <param name="ADefault">Returned when neither the config nor the applied profile sets it.</param>
    /// <returns>The parameter as text (a JSON true reads 'true'), else ADefault.</returns>
    /// <remarks>2.3 HOUSEPROF23. Stored among the string options under 'param:&lt;rule&gt;:&lt;name&gt;'; a
    /// profile sets it the same way, so the later write wins.</remarks>
    function RuleParam(const ARuleId, AName, ADefault: string): string;
    /// <summary>Sets a rule parameter in memory; RuleParam reads it back.</summary>
    /// <param name="ARuleId">The rule id.</param>
    /// <param name="AName">The parameter name.</param>
    /// <param name="AValue">The value as text; not checked here.</param>
    procedure SetRuleParam(const ARuleId, AName, AValue: string);
    /// <summary>Applies one built-in house-style profile from a profiles file to this config.</summary>
    /// <param name="AFile">The profiles file (rules\house-profiles.json); a missing file applies nothing.</param>
    /// <param name="AProfile">The profile name, case-insensitive.</param>
    /// <returns>True when the file names the profile and it was applied.</returns>
    /// <exception cref="ELintConfigError">Raised when the profile holds a malformed value (as a config would).</exception>
    /// <remarks>2.3 HOUSEPROF23. The profile MERGES into the config (its lists append, its params replace), so a
    /// project's own enabled / disabled lists stay; a "disabled" entry beats --enable, as in a config.</remarks>
    function ApplyHouseProfile(const AFile, AProfile: string): Boolean;
    /// <summary>The names of the built-in profiles of a profiles file, in its order.</summary>
    /// <param name="AFile">The profiles file (rules\house-profiles.json).</param>
    /// <returns>Nil when the file is missing or no profiles file.</returns>
    class function HouseProfileNames(const AFile: string): TArray<string>; static;
    /// <summary>The sentence for a profile name that does not exist.</summary>
    /// <param name="AName">The name that was asked for.</param>
    /// <param name="ASource">Where it stands: --profile, or a setting and its file.</param>
    /// <param name="AHouseFile">The profiles file of the engine (rules\house-profiles.json).</param>
    /// <returns>unknown profile "x" (source), then the known names: the config's own, the built-in ones of AHouseFile, the compliance ones.</returns>
    function UnknownProfileText(const AName, ASource, AHouseFile: string): string;
    /// <summary>Loads the config the IDE / LSP path lints with: Load, then the profile the config names under its
    /// "lint.profile" setting of the file's project (_D-RAG\drag-lint-project.json, the setting the CLI reads), a config profile of that name else a built-in house-style profile.</summary>
    /// <param name="APath">The drag-lint-lint.json; empty or missing gives the default config.</param>
    /// <param name="ARulesDir">The folder holding house-profiles.json (the engine's rules folder).</param>
    /// <param name="AFile">The unit being linted; its project anchor (the nearest folder holding _D-RAG) names the settings.</param>
    /// <returns>The effective config; without a lint.profile setting and without a "profile" key exactly Load(APath, '').</returns>
    /// <exception cref="ELintConfigError">Raised when the config or the named house profile is malformed.</exception>
    /// <remarks>2.4 HOUSEPROFB24. The CLI picks a profile with --profile; the LSP has no flag, so the project setting lint.profile names it.
    /// A name that does not exist applies nothing and sets ProfileProblem; the CLI refuses such a run (EUnknownProfile).
    /// A compliance profile (cwe, cert, misra, cwe-top25) applies in the CLI only.</remarks>
    class function LoadForIde(const APath, ARulesDir, AFile: string): TLintConfig; static;
    /// <summary>The form-file property policy of disallowed-dfm-property: every
    /// "dfm_properties" entry, then every "names" entry that starts with 'dfm:' (prefix removed).</summary>
    /// <returns>Entries whose Name is Class.Property[=Value]; empty when neither key has one.</returns>
    /// <remarks>
    /// Both spellings are honoured on purpose: the dedicated key is the documented one,
    /// the 'dfm:' prefix keeps every existing config working (owner, INBOX-151 #3).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DFMB.Support.CheckDisallowed (DRagLint.V151.DFMB.Support.pas), DRagLint.V154.DFM.PolicyNamesProp (DRagLint.V154.DFM.pas)</para>
    /// <para>Calls: Copy, System.StrUtils.StartsText, System.SysUtils.Trim</para>
    /// <para>Reads: DisallowedDfmProperties, DisallowedNames</para>
    /// <seealso cref="System.StrUtils.StartsText"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DfmPolicyEntries: TArray<TDisallowedEntry>;
    /// <summary>Appends ids to the effective enabled set (for --enable).</summary>
    /// <param name="AIds"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas)</para>
    /// <para>Calls: System.SysUtils.Trim</para>
    /// <para>Reads: FEnabled, FNamed   Writes: FEnabled, FNamed</para>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddEnabled(const AIds: TArray<string>);
    /// <summary>Appends ids to the effective disabled set (for --disable).</summary>
    /// <param name="AIds"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas)</para>
    /// <para>Calls: System.SysUtils.Trim</para>
    /// <para>Reads: FDisabled   Writes: FDisabled</para>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddDisabled(const AIds: TArray<string>);
    /// <summary>Applies the per-project settings the lint path reads (spec 2026-11-20-settings-store-design section 7).</summary>
    /// <param name="pTaintEnvSource">taint.envSource; False appends a taint "disable" of getenvironmentvariable (union with the config's own taint lists).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas)</para>
    /// <para>Reads: TaintJson   Writes: TaintJson</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyProjectSettings(pTaintEnvSource: Boolean);
    /// <summary>Appends ids to the effective auto-fix set.</summary>
    /// <param name="AIds"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: System.SysUtils.Trim</para>
    /// <para>Reads: FAutoFix   Writes: FAutoFix</para>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddAutoFix(const AIds: TArray<string>);
    // -- Read accessors (for serialization) --
    /// <summary>Returns a copy of the disabled rule-id list.</summary>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: FDisabled.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.TeamExport.ConfigDigest (DRagLint.CLI.TeamExport.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject (DRagLint.Lint.ConfigWriter.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleDisabled (DRagLint.Lint.ConfigWriter.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleEnabled (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Reads: FDisabled</para>
    /// <para>Owns returned: borrowed</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DisabledIds: TArray<string>;
    /// <summary>Returns a copy of the enabled rule-id list.</summary>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: FEnabled.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.LintRun.LayeringAsked (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.TeamExport.ConfigDigest (DRagLint.CLI.TeamExport.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject (DRagLint.Lint.ConfigWriter.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleDisabled (DRagLint.Lint.ConfigWriter.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleEnabled (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Reads: FEnabled</para>
    /// <para>Owns returned: borrowed</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EnabledIds: TArray<string>;
    /// <summary>Returns a copy of the auto-fix rule-id list.</summary>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: FAutoFix.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FAutoFix</para>
    /// <para>Owns returned: borrowed</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AutoFixIds: TArray<string>;
    /// <summary>Returns severity pairs (rule id, severity string).</summary>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TPair&lt;string,string&gt;&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Calls: System.Generics.Collections.TPair.Create</para>
    /// <para>Reads: FSevNames, FSevValues</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TPair.Create"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SeverityPairs: TArray<TPair<string,string>>;
    /// <summary>Returns threshold pairs (metric name, integer value).</summary>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TPair&lt;string,Integer&gt;&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Calls: System.Generics.Collections.TPair.Create</para>
    /// <para>Reads: FThreshNames, FThreshValues</para>
    /// <para>Pure</para>
    /// <seealso cref="System.Generics.Collections.TPair.Create"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ThresholdPairs: TArray<TPair<string,Integer>>;
    // -- Write mutators (for config writer) --
    /// <summary>Replaces the disabled list with AIds.</summary>
    /// <param name="AIds"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.Support.ApplyComplianceProfile (DRagLint.CLI.Support.pas), [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleDisabled (DRagLint.Lint.ConfigWriter.pas), [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleEnabled (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Writes: FDisabled</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetDisabled(const AIds: TArray<string>);
    /// <summary>Replaces the enabled list with AIds.</summary>
    /// <param name="AIds"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.Support.ApplyComplianceProfile (DRagLint.CLI.Support.pas), [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleDisabled (DRagLint.Lint.ConfigWriter.pas), [dclDragLintWizard]DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleEnabled (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Writes: FEnabled</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetEnabled(const AIds: TArray<string>);
    /// <summary>Replaces the auto-fix list with AIds.</summary>
    /// <param name="AIds"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Writes: FAutoFix</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetAutoFix(const AIds: TArray<string>);
    /// <summary>True when ARuleId is in the configured "autofix_off" list --
    /// the ONLY brake on the default-on autofixes (1.37.0).</summary>
    /// <param name="ARuleId">A lint rule id; compared case-insensitively.</param>
    /// <returns>True when the rule's fix must not be applied.</returns>
    /// <remarks>
    /// Pure. Independent of enabled/disabled: a rule still reports
    /// findings, only its fix is withheld.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.Contains</para>
    /// <para>Returns: Contains(FAutoFixOff, ARuleId)</para>
    /// <para>Reads: FAutoFixOff</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Contains"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsAutoFixOff(const ARuleId: string): Boolean;
    /// <summary>Returns a copy of the "autofix_off" rule-id list.</summary>
    /// <returns>The ids whose fix is withheld.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Returns: FAutoFixOff</para>
    /// <para>Reads: FAutoFixOff</para>
    /// <para>Owns returned: borrowed</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AutoFixOffIds: TArray<string>;
    /// <summary>Replaces the "autofix_off" list with AIds.</summary>
    /// <param name="AIds">The ids whose fix is to be withheld.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Writes: FAutoFixOff</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetAutoFixOff(const AIds: TArray<string>);
    /// <summary>True when the loaded config still carries the retired
    /// "autofix": [...] key (read and ignored since 1.37.0).</summary>
    /// <returns>True when that key listed at least one id.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Returns: Length(FAutoFix) &gt; 0</para>
    /// <para>Reads: FAutoFix</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyDisallowedObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasLegacyAutoFix: Boolean;    /// <summary>Sets or updates the severity override for AId.</summary>
    /// <param name="AId"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASev"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Config.TLintConfig.ApplyConfigObject (DRagLint.Lint.Config.pas)</para>
    /// <para>Calls: SameText</para>
    /// <para>Reads: FSevNames, FSevValues   Writes: FSevValues, FSevNames</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyNamingObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetSeverityPair(const AId, ASev: string);
    /// <summary>Sets or updates the threshold override for AName.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AValue"><!-- drag-lint:auto type -->Integer</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetThreshold (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Reads: FThreshNames, FThreshValues   Writes: FThreshValues, FThreshNames</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddAutoFix"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AddEnabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplyConfigObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetThresholdPair(const AName: string; AValue: Integer);
  end;

const
  /// <summary>The ONE format of every type-name-prefix finding message:
  /// kind word, type name, expected prefix.</summary>
  /// <remarks>Build messages with TypePrefixFindingMessage and read the prefix
  /// back with TryExpectedPrefixFromTypePrefixMessage; never hand-format or
  /// hand-parse it (the checker emits it, the fixer consumes it).</remarks>
  TYPE_PREFIX_MSG_FMT = '%s "%s" should start with the "%s" prefix';

  /// <summary>Format of the ERROR finding the type-name-prefix rule raises when a
  /// class ancestor is in neither the project nor the library index, so the
  /// E/T prefix cannot be decided. Args: ancestor name, class name.</summary>
  /// <remarks>Build with TypePrefixGapMessage; recognise with
  /// IsTypePrefixGapMessage. The fixer never acts on it.</remarks>
  TYPE_PREFIX_GAP_MSG_FMT = 'Ancestor "%s" of class "%s" is in neither the project nor the library index -- cannot decide the E/T prefix (index gap: reindex, or add the library root)';

/// <summary>Builds the type-name-prefix finding message from TYPE_PREFIX_MSG_FMT.</summary>
/// <param name="AKindWord">One of 'Exception class', 'Class', 'Record', 'Interface', 'Pointer type'.</param>
/// <param name="AName">The offending type name.</param>
/// <param name="APrefix">The expected prefix (e.g. 'T', 'E').</param>
/// <returns>The finding message text.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check.Visit (DRagLint.Diagnostics.NamingChecks.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <para>Returns: Format(TYPE_PREFIX_MSG_FMT, [AKindWord, AName, APrefix])</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TypePrefixFindingMessage(const AKindWord, AName, APrefix: string): string;

/// <summary>Reads the expected prefix back out of a message built by
/// TypePrefixFindingMessage.</summary>
/// <param name="AMessage">A finding message.</param>
/// <param name="APrefix">The prefix inside the message; '' when it is not a type-prefix message.</param>
/// <returns>True when AMessage has the TYPE_PREFIX_MSG_FMT shape with a non-empty prefix.</returns>
/// <remarks>
/// Pure. The inverse of TypePrefixFindingMessage on its prefix argument.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.NamingFix.NamingCandidates (DRagLint.Refactor.NamingFix.pas)</para>
/// <para>Calls: Copy, Pos</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: APrefix (out)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TryExpectedPrefixFromTypePrefixMessage(const AMessage: string; out APrefix: string): Boolean;

/// <summary>Builds the index-gap error message from TYPE_PREFIX_GAP_MSG_FMT.</summary>
/// <param name="AAncestor">The ancestor name known to neither index.</param>
/// <param name="AClassName">The class whose prefix cannot be decided.</param>
/// <returns>The finding message text.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check.Visit (DRagLint.Diagnostics.NamingChecks.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <para>Returns: Format(TYPE_PREFIX_GAP_MSG_FMT, [AAncestor, AClassName])</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TypePrefixGapMessage(const AAncestor, AClassName: string): string;

/// <summary>True when AMessage is an index-gap message (TypePrefixGapMessage).</summary>
/// <param name="AMessage">A finding message.</param>
/// <returns>True for the gap shape; the fixer must skip such a finding.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.NamingFix.NamingCandidates (DRagLint.Refactor.NamingFix.pas)</para>
/// <para>Calls: System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: AMessage.Contains(TYPE_PREFIX_GAP_MARK)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsTypePrefixGapMessage(const AMessage: string): Boolean;

/// <summary>The rule that pRuleId stands down for: when both are enabled, TLintConfig.ShouldKeep drops pRuleId's
/// findings, because the two ask for opposite spellings of one construct and no source could satisfy both.</summary>
/// <param name="pRuleId">A rule id (case-insensitive).</param>
/// <returns>The winning rule id, or '' when pRuleId yields to no rule. Today only redundant-begin-end yields, to
/// missing-begin-end.</returns>
/// <remarks>The single table behind ShouldKeep's precedence and the yields_to field of `rules --json`.
/// Invariant (DLTester v250ruleconflict25): the winner is off by default, so switching it on is the deliberate choice and no
/// default-profile count changes. The yielding rule is off by default too since 2.11; the profile style switches it on.
/// Effect-free.</remarks>
function RuleYieldsTo(const pRuleId: string): string;

implementation

uses
  DRagLint.Core.DelphiName,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.JsonFile, { ReadSettled }
  DRagLint.Lint.Compliance, { COMPLIANCE_PROFILE_NAMES }  // dl:unit DRagLint.Lint.Compliance accepted -- the names of these constants belong to that unit
  System.StrUtils, { DfmPolicyEntries' StartsText }
  DRagLint.Project.Settings; { LoadForIde: the project's lint.profile }

const
  TYPE_PREFIX_MSG_MARK = ' should start with the "';
  TYPE_PREFIX_MSG_TAIL = '" prefix';
  TYPE_PREFIX_GAP_MARK = 'is in neither the project nor the library index';
  SHORT_IDENTIFIER_RULE = 'hungarian-or-short-identifier';
  RULE_REDUNDANT_BEGIN_END = 'redundant-begin-end'; { its opposite; on in the profile style }

function RuleYieldsTo(const pRuleId: string): string;
begin
  Result:= if SameText(pRuleId, RULE_REDUNDANT_BEGIN_END) then RULE_MISSING_BEGIN_END else '';
end;

function TypePrefixFindingMessage(const AKindWord, AName, APrefix: string): string;
begin
  Result:= Format(TYPE_PREFIX_MSG_FMT, [AKindWord, AName, APrefix]);
end;

function TryExpectedPrefixFromTypePrefixMessage(const AMessage: string; out APrefix: string): Boolean;
var
  P   : Integer;
  Rest: string ;
begin
  APrefix:= '';
  Result := False;
  P:= Pos(TYPE_PREFIX_MSG_MARK, AMessage);
  if P = 0 then Exit;
  Rest:= Copy(AMessage, P + Length(TYPE_PREFIX_MSG_MARK), MaxInt);
  if (Length(Rest) <= Length(TYPE_PREFIX_MSG_TAIL))
    or (Copy(Rest, Length(Rest) - Length(TYPE_PREFIX_MSG_TAIL) + 1, MaxInt) <> TYPE_PREFIX_MSG_TAIL) then Exit;
  APrefix:= Copy(Rest, 1, Length(Rest) - Length(TYPE_PREFIX_MSG_TAIL));
  Result := True;
end;

function TypePrefixGapMessage(const AAncestor, AClassName: string): string;
begin
  Result:= Format(TYPE_PREFIX_GAP_MSG_FMT, [AAncestor, AClassName]);
end;

function IsTypePrefixGapMessage(const AMessage: string): Boolean;
begin
  Result:= AMessage.Contains(TYPE_PREFIX_GAP_MARK);
end;

class function TNamingConfig.Default: TNamingConfig;
begin
  Result.ClassPrefix    := 'T';
  Result.ExceptionPrefix:= 'E';
  Result.InterfacePrefix:= 'I';
  Result.PointerPrefix  := 'P';
  Result.FieldPrefix    := 'F';
  Result.ParamPrefix    := 'p'; { the PREFERRED param prefix: the one the autofix adds (owner Q7, 1.52.2) }
  Result.MethodCase     := 'PascalCase';
  Result.LocalCase      := 'PascalCase';
  Result.ConstCase      := ['PascalCase', 'UPPER_CASE'];
  Result.KeywordCase         := 'lowercase';  { reserved-word-casing ON by default }
  Result.MinIdentifierLen    := 3;
  Result.HungarianPrefixes   := ['lpsz', 'psz', 'sz', 'lp', 'int', 'str', 'dw', 'b', 'p', 'n'];
  Result.ShortIdentifierCheck:= False;        { hungarian-or-short-identifier OFF by default }
  Result.ParamPrefixes       := ['p', 'A'];   { param-name-prefix ON by default (owner Q7, 1.52.2) }
  Result.ParamExempt         := ['Value', 'Source', 'Owner'];  { owner ruling 2026-11-23 }
  Result.ParamHungarian      := 'allowed';    { a typed (Hungarian) prefix is accepted, not required }
end;

class function TLintConfig.Contains(const AArr: TArray<string>; const AId: string): Boolean;
var
  S: string;
begin
  for S in AArr do
    if SameText(Trim(S), AId) then Exit(True);
  Result:= False;
end;

procedure TLintConfig.ApplyNamingObject(const ANaming: TJSONObject);
var
  NJ: TJSONObject;
  TP: TJSONObject;
begin
  if ANaming = nil then Exit;
  NJ:= ANaming;
  if NJ.GetValue('type_prefix') is TJSONObject then
  begin
    TP:= NJ.GetValue('type_prefix') as TJSONObject;
    if TP.GetValue('class')     <> nil then Naming.ClassPrefix    := TP.GetValue('class').Value;
    if TP.GetValue('exception') <> nil then Naming.ExceptionPrefix:= TP.GetValue('exception').Value;
    if TP.GetValue('interface') <> nil then Naming.InterfacePrefix:= TP.GetValue('interface').Value;
    if TP.GetValue('pointer')   <> nil then Naming.PointerPrefix  := TP.GetValue('pointer').Value;
  end;
  if NJ.GetValue('field_prefix') <> nil then Naming.FieldPrefix:= NJ.GetValue('field_prefix').Value;
  { Legacy single param_prefix: it is BOTH the preferred (autofix) prefix and
    the whole accepted list; "" disables param-name-prefix. A param_prefixes
    list read afterwards replaces the accepted list and, when param_prefix is
    absent, its first entry becomes the preferred prefix. }
  if NJ.GetValue('param_prefix') <> nil then
  begin
    Naming.ParamPrefix:= NJ.GetValue('param_prefix').Value;
    Naming.ParamPrefixes:= if Naming.ParamPrefix = '' then nil else [Naming.ParamPrefix];
  end;
  if NJ.GetValue('param_prefixes') is TJSONArray then
  begin
    Naming.ParamPrefixes:= nil;
    for var PV in (NJ.GetValue('param_prefixes') as TJSONArray) do
      if Trim(PV.Value) <> '' then Naming.ParamPrefixes:= Naming.ParamPrefixes + [Trim(PV.Value)];
    if NJ.GetValue('param_prefix') = nil then
      Naming.ParamPrefix:= if Length(Naming.ParamPrefixes) > 0 then Naming.ParamPrefixes[0] else '';
  end;
  if NJ.GetValue('param_exempt') is TJSONArray then
  begin
    Naming.ParamExempt:= nil;
    for var EV in (NJ.GetValue('param_exempt') as TJSONArray) do
      if Trim(EV.Value) <> '' then Naming.ParamExempt:= Naming.ParamExempt + [Trim(EV.Value)];
  end;
  if NJ.GetValue('param_hungarian') <> nil then
    Naming.ParamHungarian:= LowerCase(Trim(NJ.GetValue('param_hungarian').Value));
  if NJ.GetValue('method_case')  <> nil then Naming.MethodCase := NJ.GetValue('method_case').Value;
  if NJ.GetValue('local_case')   <> nil then Naming.LocalCase  := NJ.GetValue('local_case').Value;
  if NJ.GetValue('const_case') is TJSONArray then
  begin
    Naming.ConstCase:= nil;
    for var V in (NJ.GetValue('const_case') as TJSONArray) do
      Naming.ConstCase:= Naming.ConstCase + [V.Value];
  end;
  if NJ.GetValue('keyword_case') <> nil then
    Naming.KeywordCase:= NJ.GetValue('keyword_case').Value;
  if NJ.GetValue('min_identifier_len') <> nil then
    Naming.MinIdentifierLen:= StrToIntDef(NJ.GetValue('min_identifier_len').Value, 3);  // dl:ok magic-literal@3a50 -- REVIEWED 2026-11-21 SLZ-S05: literal 3; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
  if NJ.GetValue('short_identifier_check') <> nil then
    Naming.ShortIdentifierCheck:= SameText(NJ.GetValue('short_identifier_check').Value, 'true');
  if NJ.GetValue('hungarian_prefixes') is TJSONArray then
  begin
    Naming.HungarianPrefixes:= nil;
    for var HV in (NJ.GetValue('hungarian_prefixes') as TJSONArray) do
      Naming.HungarianPrefixes:= Naming.HungarianPrefixes + [HV.Value];
  end;
end;

procedure TLintConfig.ApplyDisallowedObject(const ABlock: TJSONObject; AReplace: Boolean);

  { One list key into AList; ALabel names it in errors. }
  procedure ApplyEntries(const AKey: string; var AList: TArray<TDisallowedEntry>);
  var
    Arr  : TJSONArray;
    V, G : TJSONValue;
    O    : TJSONObject;
    E    : TDisallowedEntry;
    Idx  : Integer;
  begin
    if ABlock.GetValue(AKey) = nil then Exit;
    if (ABlock.GetValue(AKey) is not TJSONArray) then
      raise ELintConfigError.CreateFmt('config: disallowed.%s must be an array of objects', [AKey]);
    Arr:= ABlock.GetValue(AKey) as TJSONArray;
    if AReplace then AList:= nil;
    Idx:= 0;
    for V in Arr do
    begin
      if (V is not TJSONObject) then
        raise ELintConfigError.CreateFmt('config: disallowed.%s[%d] must be an object with "name"', [AKey, Idx]);
      O:= V as TJSONObject;
      E:= Default(TDisallowedEntry);
      if (O.GetValue('name') is not TJSONString) or (Trim(O.GetValue('name').Value) = '') then
        raise ELintConfigError.CreateFmt('config: disallowed.%s[%d] needs a non-empty string "name"', [AKey, Idx]);
      E.Name:= Trim(O.GetValue('name').Value);
      if O.GetValue('reason') <> nil then
      begin
        if (O.GetValue('reason') is not TJSONString) then
          raise ELintConfigError.CreateFmt('config: disallowed.%s[%d].reason must be a string', [AKey, Idx]);
        E.Reason:= O.GetValue('reason').Value;
      end;
      if O.GetValue('except') <> nil then
      begin
        if (O.GetValue('except') is not TJSONArray) then
          raise ELintConfigError.CreateFmt('config: disallowed.%s[%d].except must be an array of glob strings', [AKey, Idx]);
        for G in (O.GetValue('except') as TJSONArray) do
        begin
          if (G is not TJSONString) then
            raise ELintConfigError.CreateFmt('config: disallowed.%s[%d].except holds a non-string', [AKey, Idx]);
          E.Exempt:= E.Exempt + [G.Value];
        end;
      end;
      AList:= AList + [E];
      Inc(Idx);
    end;
  end;

const
  KEY_DFM_PROPS = 'dfm_properties';
var
  Pair: TJSONPair;
begin
  for Pair in ABlock do
    if not (SameText(Pair.JsonString.Value, 'methods') or SameText(Pair.JsonString.Value, 'types')
      or SameText(Pair.JsonString.Value, 'names') or SameText(Pair.JsonString.Value, KEY_DFM_PROPS)) then
      raise ELintConfigError.CreateFmt('config: unknown key disallowed.%s (expected methods, types, names or %s)',
        [Pair.JsonString.Value, KEY_DFM_PROPS]);
  ApplyEntries('methods', DisallowedMethods);
  ApplyEntries('types', DisallowedTypes);
  ApplyEntries('names', DisallowedNames);
  if ABlock.GetValue(KEY_DFM_PROPS) = nil then Exit;
  { INBOX-151 #3: the dedicated key of disallowed-dfm-property. The name is the 'dfm:' body
    (a prefix written here anyway is dropped); a name the rule could never match is an error
    here, where the 'dfm:' spelling skips it silently. }
  var Before: Integer:= if AReplace then 0 else Length(DisallowedDfmProperties);
  ApplyEntries(KEY_DFM_PROPS, DisallowedDfmProperties);
  for var I: Integer:= Before to High(DisallowedDfmProperties) do
  begin
    var Body: string:= DisallowedDfmProperties[I].Name;
    if StartsText(DFM_POLICY_PREFIX, Body) then Body:= Trim(Copy(Body, Length(DFM_POLICY_PREFIX) + 1, MaxInt));
    DisallowedDfmProperties[I].Name:= Body;
    var Eq: Integer:= Pos('=', Body);
    var Target: string:= if Eq > 0 then Trim(Copy(Body, 1, Eq - 1)) else Body;
    var Dot: Integer:= Pos('.', Target);
    if (Dot <= 1) or (Dot >= Length(Target)) then
      raise ELintConfigError.CreateFmt('config: disallowed.%s[%d] "%s" must be Class.Property or Class.Property=Value',
        [KEY_DFM_PROPS, I - Before, Body]);
  end;
end;

procedure TLintConfig.ApplyConfigObject(const AObj: TJSONObject; AReplace: Boolean);

  { One top-level string-array key into AList: a profile (AReplace) replaces
    the list, the top level appends. An absent or non-array key leaves it. }
  procedure ApplyList(const AKey: string; var AList: TArray<string>);
  var
    V: TJSONValue;
  begin
    if (AObj.GetValue(AKey) is not TJSONArray) then Exit;
    if AReplace then AList:= nil;
    for V in (AObj.GetValue(AKey) as TJSONArray) do AList:= AList + [V.Value];
  end;

var
  Pair: TJSONPair;
begin
  if AObj = nil then Exit;
  ApplyList('disabled', FDisabled);
  ApplyList('enabled', FEnabled);
  ApplyList('autofix', FAutoFix);
  ApplyList('autofix_off', FAutoFixOff);
  ApplyList('exclude_paths', FExcludePaths);
  ApplyList('ifdef_allow', IfdefAllow);
  ApplyList('platform_divergent_allow', PlatformDivergentAllow);
  ApplyList('vendored_folders', VendoredFolders);
  ApplyList('own_paths', OwnPaths);
  if AObj.GetValue('god_class_include_vendored') is TJSONBool then
    GodClassIncludeVendored:= (AObj.GetValue('god_class_include_vendored') as TJSONBool).AsBoolean;
  ApplyList('ide_required_units', IdeRequiredUnits); { v162 FP-WITH2.1b; per config since REVFIX-162A S2 }
  { two-way modernize (1.38): a scalar, so a profile simply overrides it }
  if AObj.GetValue('target_compiler') <> nil then TargetCompiler:= Trim(AObj.GetValue('target_compiler').Value);
  ApplyStringOptions(AObj); { INBOX-151 #18: "header" and later string keys; scalars, so a profile overrides }
  if AObj.GetValue('severity') is TJSONObject then
  begin
    { profile semantics: update-or-add each severity key; base keys not
      mentioned in the profile are inherited unchanged (consistent with thresholds) }
    for Pair in (AObj.GetValue('severity') as TJSONObject) do
      SetSeverityPair(Pair.JsonString.Value, Pair.JsonValue.Value);
  end;
  if AObj.GetValue('thresholds') is TJSONObject then
  begin
    if AReplace then
    begin
      { profile semantics: update-or-add each threshold key; base keys not
        mentioned in the profile are inherited unchanged }
      for Pair in (AObj.GetValue('thresholds') as TJSONObject) do
      begin
        var I: Integer;
        var Found: Boolean:= False;
        for I:= 0 to High(FThreshNames) do
          if SameText(FThreshNames[I], Pair.JsonString.Value) then
          begin
            FThreshValues[I]:= StrToIntDef(Pair.JsonValue.Value, 0);
            Found:= True;
            Break;
          end;
        if not Found then
        begin
          FThreshNames := FThreshNames  + [Pair.JsonString.Value              ];
          FThreshValues:= FThreshValues + [StrToIntDef(Pair.JsonValue.Value, 0)];
        end;
      end;
    end
    else
    begin
      for Pair in (AObj.GetValue('thresholds') as TJSONObject) do
      begin
        FThreshNames := FThreshNames  + [Pair.JsonString.Value                    ];
        FThreshValues:= FThreshValues + [StrToIntDef(Pair.JsonValue.Value, 0)];
      end;
    end;
  end;
  if AObj.GetValue('disallowed') <> nil then
  begin
    if (AObj.GetValue('disallowed') is not TJSONObject) then
      raise ELintConfigError.Create('config: "disallowed" must be an object with methods/types/names/dfm_properties lists');
    ApplyDisallowedObject(AObj.GetValue('disallowed') as TJSONObject, AReplace);
  end;
  if AObj.GetValue('naming') is TJSONObject then
    ApplyNamingObject(AObj.GetValue('naming') as TJSONObject);
  { string rule params (1.52 IDXRANGE): params -> <rule id> -> <name>. 2.3 HOUSEPROF23: every scalar is kept
    for RuleParam; the house-style params are checked here so a misspelt value fails loudly. }
  if AObj.GetValue('params') is TJSONObject then ApplyRuleParams(AObj.GetValue('params') as TJSONObject);
  if (AObj.GetValue('params') is TJSONObject) and ((AObj.GetValue('params') as TJSONObject).GetValue('index-possibly-out-of-range') is TJSONObject) then
  begin
    var IxObj: TJSONObject:= (AObj.GetValue('params') as TJSONObject).GetValue('index-possibly-out-of-range') as TJSONObject;
    if IxObj.GetValue('exception_class') <> nil then
    begin
      if not HasNameForm(IxObj.GetValue('exception_class').Value, True) then
        raise ELintConfigError.Create('config: params.index-possibly-out-of-range.exception_class must be a Pascal class name');
      IndexGuardExceptionClass:= IxObj.GetValue('exception_class').Value;
    end;
  end;
  { MEMBERPRIV23: params -> member-could-be-private -> suggest-strict (JSON true / false) }
  if (AObj.GetValue('params') is TJSONObject) and ((AObj.GetValue('params') as TJSONObject).GetValue('member-could-be-private') is TJSONObject) then
  begin
    var MpObj: TJSONObject:= (AObj.GetValue('params') as TJSONObject).GetValue('member-could-be-private') as TJSONObject;
    if MpObj.GetValue('suggest-strict') <> nil then
      MemberPrivateSuggestStrict:= SameText(MpObj.GetValue('suggest-strict').Value, 'true');
  end;
  { taint wave T2: the `taint` object is merged by TTaintRules.LoadConfig }
  if AObj.GetValue('taint') is TJSONObject then
    TaintJson:= TaintJson + [AObj.GetValue('taint').ToJSON];
  { The "exceptions" block, key "unit" -- names the unit that owns the project's
    exception classes. Absent leaves ExceptionsUnit empty, which is the feature's
    off switch. NB: no JSON braces in this comment on purpose; a closing brace
    inside a brace comment ENDS it, which cost a build here on 2026-08-25. }
  if AObj.GetValue('exceptions') is TJSONObject then
  begin
    var ExcObj: TJSONObject:= AObj.GetValue('exceptions') as TJSONObject;
    ExceptionsUnit:= if ExcObj.GetValue('unit') <> nil then ExcObj.GetValue('unit').Value else DEFAULT_EXCEPTIONS_UNIT;
    ExceptionsRoot:= if ExcObj.GetValue('root') <> nil then ExcObj.GetValue('root').Value else DEFAULT_EXCEPTIONS_ROOT;
  end;
  ApplyV152Keys(AObj);
end;

procedure TLintConfig.ApplyV152Keys(const AObj: TJSONObject);
{ 1.52 FRAME F2: the PLAN section 5 keys (D1 rule_overrides, D3 form_object_without_field,
  D9 rule_time_budget_ms); 1.54: schema_rules. A malformed value raises ELintConfigError, as "disallowed" does:
  a silently ignored "Disable rule" entry would look like a rule that ignores its config. }
const
  KEY_OVERRIDES = 'rule_overrides';
  KEY_FORM_OBJ  = 'form_object_without_field';
  KEY_BUDGET    = 'rule_time_budget_ms';
  KEY_SCHEMA    = 'schema_rules';       { 1.54 FRAME: owner FR-6 }
  KEY_LOCALS    = 'local_naming_match';
  KEY_AUTH      = 'authorization';

  { The name list AKey of the authorization block, appended to AList. }
  procedure ReadNames(const ABlock: TJSONObject; const AKey: string; var AList: TArray<string>);
  begin
    var LValue: TJSONValue:= ABlock.GetValue(AKey);
    if LValue = nil then Exit;
    if LValue is not TJSONArray then
      raise ELintConfigError.Create('config: "' + KEY_AUTH + '.' + AKey + '" must be a list of names');
    for var LName: TJSONValue in (LValue as TJSONArray) do
      if Trim(LName.Value) <> '' then AList:= AList + [Trim(LName.Value)];
  end;

begin
  if AObj.GetValue(KEY_AUTH) <> nil then
  begin
    if AObj.GetValue(KEY_AUTH) is not TJSONObject then
      raise ELintConfigError.Create('config: "' + KEY_AUTH + '" must be an object with checks/actions/handlers lists');
    var LAuth: TJSONObject:= AObj.GetValue(KEY_AUTH) as TJSONObject;
    ReadNames(LAuth, 'checks', AuthorizationChecks);
    ReadNames(LAuth, 'actions', AuthorizationActions);
    ReadNames(LAuth, 'handlers', AuthorizationHandlers);
  end;
  if AObj.GetValue(KEY_OVERRIDES) <> nil then
  begin
    if AObj.GetValue(KEY_OVERRIDES) is not TJSONObject then
      raise ELintConfigError.Create('config: "' + KEY_OVERRIDES + '" must be an object of rule id -> entry');
    for var Pair: TJSONPair in (AObj.GetValue(KEY_OVERRIDES) as TJSONObject) do
    begin
      if Pair.JsonValue is not TJSONObject then
        raise ELintConfigError.Create('config: "' + KEY_OVERRIDES + '.' + Pair.JsonString.Value + '" must be an object');
      var O: TJSONObject:= Pair.JsonValue as TJSONObject;
      var R: TRuleOverride:= Default(TRuleOverride);
      R.RuleId:= Trim(Pair.JsonString.Value);
      if O.GetValue('exclude_units') is TJSONArray then
        for var V: TJSONValue in (O.GetValue('exclude_units') as TJSONArray) do
          if Trim(V.Value) <> '' then R.ExcludeUnits:= R.ExcludeUnits + [Trim(V.Value)];
      if O.GetValue('enabled') is TJSONBool then
      begin
        R.HasEnabled:= True;
        R.Enabled   := (O.GetValue('enabled') as TJSONBool).AsBoolean;
        if R.Enabled then FOvEnabled:= FOvEnabled + [R.RuleId] else FOvDisabled:= FOvDisabled + [R.RuleId];
      end;
      if O.GetValue('reason') <> nil then R.Reason:= O.GetValue('reason').Value;
      if O.GetValue('date') <> nil then R.Date:= O.GetValue('date').Value;
      if R.RuleId <> '' then RuleOverrides:= RuleOverrides + [R];
    end;
  end;
  if AObj.GetValue(KEY_FORM_OBJ) is TJSONObject then
  begin
    var F: TJSONObject:= AObj.GetValue(KEY_FORM_OBJ) as TJSONObject;
    if F.GetValue('exempt_classes') is TJSONArray then
      for var V: TJSONValue in (F.GetValue('exempt_classes') as TJSONArray) do
        if Trim(V.Value) <> '' then FormObjectExemptClasses:= FormObjectExemptClasses + [Trim(V.Value)];
    if F.GetValue('use_default_list') is TJSONBool then
      FormObjectNoDefaultList:= not (F.GetValue('use_default_list') as TJSONBool).AsBoolean;
  end;
  if AObj.GetValue(KEY_SCHEMA) <> nil then
  begin
    if AObj.GetValue(KEY_SCHEMA) is not TJSONObject then
      raise ELintConfigError.Create('config: "' + KEY_SCHEMA + '" must be an object');
    var Locals: TJSONValue:= (AObj.GetValue(KEY_SCHEMA) as TJSONObject).GetValue(KEY_LOCALS);
    if (Locals <> nil) and (Locals is not TJSONBool) then
      raise ELintConfigError.Create('config: "' + KEY_SCHEMA + '.' + KEY_LOCALS + '" must be true or false');
    if Locals is TJSONBool then SchemaLocalNamingMatch:= (Locals as TJSONBool).AsBoolean;
  end;
  if AObj.GetValue(KEY_BUDGET) <> nil then
  begin
    var Ms: Integer:= StrToIntDef(AObj.GetValue(KEY_BUDGET).Value, -1);
    if Ms < 0 then
      raise ELintConfigError.Create('config: "' + KEY_BUDGET + '" must be a non-negative integer (0 = off)');
    RuleTimeBudgetSet:= True;
    RuleTimeBudgetRaw:= Ms;
  end;
end;

function TLintConfig.RuleTimeBudgetMs: Integer;
begin
  Result:= if RuleTimeBudgetSet then RuleTimeBudgetRaw else DEFAULT_RULE_TIME_BUDGET_MS;
end;

function TLintConfig.FormObjectUseDefaultList: Boolean;
begin
  Result:= not FormObjectNoDefaultList;
end;

function TLintConfig.EffectiveIdeRequiredUnits: TArray<string>;
begin
  { PER CONFIG (REVFIX-162A S2). This was a process-wide global set by every load and kept when a
    later config had no key, so serve / LSP linting two projects used whichever loaded last. }
  Result:= nil;
  for var U: string in IdeRequiredUnits do
    if Trim(U) <> '' then Result:= Result + [LowerCase(Trim(U))];
  if Length(Result) = 0 then Result:= ['cx', 'dx'];
end;

{ The name without the ending of a source file; a dotted unit name keeps its dots. }
function WithoutSourceExt(const pName: string): string;
begin
  Result:= if MatchText(ExtractFileExt(pName), ['.pas', '.dfm', '.dpr', '.dpk', '.lpr']) then ChangeFileExt(pName, '') else pName;
end;

function TLintConfig.IsRuleExcludedInUnit(const ARuleId, AUnitOrPath: string): Boolean;
begin
  var UnitName: string:= WithoutSourceExt(ExtractFileName(AUnitOrPath));
  for var R: TRuleOverride in RuleOverrides do
    if SameText(R.RuleId, ARuleId) then
      for var U: string in R.ExcludeUnits do
        if SameText(WithoutSourceExt(U), UnitName) then Exit(True); { MSG312: "App" and "App.dpr" both name the program }
  Result:= False;
end;

function TLintConfig.FindRuleOverride(const ARuleId: string; out AOverride: TRuleOverride): Boolean;
begin
  AOverride:= Default(TRuleOverride);
  for var R: TRuleOverride in RuleOverrides do
    if SameText(R.RuleId, ARuleId) then
    begin
      AOverride:= R;
      Exit(True);
    end;
  Result:= False;
end;

class function TLintConfig.Load(const APath, AProfile: string): TLintConfig;
var
  Root    : TJSONObject;
  Profiles: TJSONObject;
  RawText : string     ;
  RootVal : TJSONValue ;
begin
  Result:= Default(TLintConfig);
  Result.Naming:= TNamingConfig.Default;
  Result.LoadedProfile:= AProfile;
  if not ReadSettled(APath, TSourceFile.ReadSettings, RawText) then Exit; { 2.7 LOCK27: a locked config stops the run, it never lints with the defaults }
  Result.ConfigDir:= ExtractFilePath(ExpandFileName(APath));
  Result.LoadedText:= RawText;
  RootVal:= TJSONObject.ParseJSONValue(RawText);
  if (RootVal is not TJSONObject) then begin RootVal.Free;
  Exit; end;
  try
    Root:= RootVal as TJSONObject;
    Result.ApplyConfigObject(Root, False);
    if Root.GetValue(KEY_PROFILE) <> nil then
    begin
      if Root.GetValue(KEY_PROFILE) is not TJSONString then raise ELintConfigError.Create('config: "' + KEY_PROFILE + '" must be the name of a profile');
      Result.ActiveProfile:= Trim(Root.GetValue(KEY_PROFILE).Value);
    end;
    if Root.GetValue('profiles') is TJSONObject then
    begin
      Profiles:= Root.GetValue('profiles') as TJSONObject;
      for var Pair: TJSONPair in Profiles do Result.OwnProfileNames:= Result.OwnProfileNames + [Pair.JsonString.Value];
      if (AProfile <> '') and (Profiles.GetValue(AProfile) is TJSONObject) then
      begin
        Result.UserProfileFound:= True;
        Result.ApplyConfigObject(Profiles.GetValue(AProfile) as TJSONObject, True);
      end;
    end;
  finally
    RootVal.Free;
  end;
end;

function TLintConfig.ApplySeverity(const ARuleId, ADefault: string): string;
var
  i: Integer;
begin
  for i:= 0 to High(FSevNames) do
    if SameText(FSevNames[i], ARuleId) then Exit(FSevValues[i]);
  Result:= ADefault;
end;

function TLintConfig.ShouldKeep(const ARuleId: string; ADefaultDisabled: Boolean): Boolean;
begin
  if Contains(FDisabled, ARuleId) or Contains(FOvDisabled, ARuleId) then Exit(False);
  { naming.short_identifier_check is a switch of its own: it asks for the rule like an entry in "enabled" }
  if ADefaultDisabled and (not Contains(FEnabled, ARuleId)) and (not Contains(FOvEnabled, ARuleId))
    and not (Naming.ShortIdentifierCheck and SameText(ARuleId, SHORT_IDENTIFIER_RULE)) then Exit(False);
  { 2.1 TAILS21A (N32): missing-begin-end (OFF by default) and redundant-begin-end
    (OFF since 2.11, ON in the profile style) ask for opposite styles of the same one-statement body, so with both on
    no source is clean and --fix undoes itself on the next run. Switching the
    OFF rule on is the deliberate style choice, so it wins. 2.5 RULECONFLICT25: the pair
    lives in RuleYieldsTo, which rules --json also reports (yields_to). }
  var LWinner: string:= RuleYieldsTo(ARuleId);
  if (LWinner <> '') and ShouldKeep(LWinner, True) then Exit(False);
  Result:= True;
end;

function TLintConfig.IsNamedByRun(const pRuleId: string): Boolean;
begin
  Result:= Contains(FNamed, pRuleId) and IsEnabled(pRuleId);
end;

function TLintConfig.ExplicitlyDisabledIds: TArray<string>;
begin
  Result:= FDisabled + FOvDisabled;
end;

function TLintConfig.IsEnabled(const ARuleId: string): Boolean;
begin
  Result:= ShouldKeep(ARuleId, False);
end;

function TLintConfig.IsAutoFix(const ARuleId: string): Boolean;
begin
  Result:= Contains(FAutoFix, ARuleId);
end;

function TLintConfig.IsPathExcluded(const AFilePath: string): Boolean;
begin
  Result:= MatchesAnyGlob(AFilePath, FExcludePaths);
end;

class function TLintConfig.MatchesAnyGlob(const AFilePath: string; const AGlobs: TArray<string>): Boolean;
var
  G: string;
begin
  Result:= False;
  if (Length(AGlobs) = 0) or (AFilePath = '') then Exit;
  { MatchesMask on the LOWERCASED path, with '/' folded to '\': an author writes
    the glob one way and Windows hands us the other, and a filter that silently
    fails to match is the worst outcome here -- it reports a full scan while
    quietly linting what the config said to skip. }
  var P: string:= LowerCase(StringReplace(AFilePath, '/', '\', [rfReplaceAll]));
  for G in AGlobs do
    if (G <> '') and MatchesMask(P, LowerCase(StringReplace(G, '/', '\', [rfReplaceAll]))) then
      Exit(True);
end;

function TLintConfig.ThresholdFor(const AName: string; ADefault: Integer): Integer;
var
  i: Integer;
begin
  for i:= 0 to High(FThreshNames) do
    if SameText(FThreshNames[i], AName) then Exit(FThreshValues[i]);
  Result:= ADefault;
end;

function TLintConfig.StringOption(const AName, ADefault: string): string;
begin
  Result:= ADefault;
  for var I: Integer:= 0 to High(FStrNames) do
    if SameText(FStrNames[I], AName) then Exit(FStrValues[I]);
end;

function TLintConfig.HasStringOption(const AName: string): Boolean;
begin
  Result:= Contains(FStrNames, AName);
end;

procedure TLintConfig.SetStringOption(const AName, AValue: string);
begin
  for var I: Integer:= 0 to High(FStrNames) do
    if SameText(FStrNames[I], AName) then
    begin
      FStrValues[I]:= AValue;
      Exit;
    end;
  FStrNames := FStrNames  + [AName ];
  FStrValues:= FStrValues + [AValue];
end;

function TLintConfig.RuleParam(const ARuleId, AName, ADefault: string): string;
begin
  Result:= StringOption('param:' + ARuleId + ':' + AName, ADefault);
end;

procedure TLintConfig.SetRuleParam(const ARuleId, AName, AValue: string);
begin
  SetStringOption('param:' + ARuleId + ':' + AName, AValue);
end;

procedure TLintConfig.ApplyRuleParams(const AParams: TJSONObject);
begin
  for var RulePair: TJSONPair in AParams do
  begin
    if (RulePair.JsonValue is not TJSONObject) then Continue;
    var RuleId: string:= RulePair.JsonString.Value;
    for var P: TJSONPair in (RulePair.JsonValue as TJSONObject) do
    begin
      if (P.JsonValue is TJSONObject) or (P.JsonValue is TJSONArray) then Continue;
      var Name: string:= P.JsonString.Value;
      var Value: string:= LowerCase(Trim(P.JsonValue.Value));
      for var Known: TValueParam in VALUE_PARAMS do
        if SameText(RuleId, Known.RuleId) and SameText(Name, Known.Name) and not MatchText(Value, Known.Values.Split([','])) then
          raise ELintConfigError.CreateFmt('config: params.%s.%s must be %s, not "%s"',
            [RuleId, Name, Known.Values.Replace(',', ' or '), Value]);
      SetRuleParam(RuleId, Name, Value);
    end;
  end;
end;

function TLintConfig.ApplyHouseProfile(const AFile, AProfile: string): Boolean;
begin
  Result:= False;
  var Text: string;
  if (AProfile = '') or not ReadSettled(AFile, TSourceFile.ReadSettings, Text) then Exit;
  var RootVal: TJSONValue:= TJSONObject.ParseJSONValue(Text);
  try
    if (RootVal is not TJSONObject) or ((RootVal as TJSONObject).GetValue('profiles') is not TJSONObject) then Exit;
    for var Pair: TJSONPair in ((RootVal as TJSONObject).GetValue('profiles') as TJSONObject) do
      if SameText(Pair.JsonString.Value, AProfile) and (Pair.JsonValue is TJSONObject) then
      begin
        ApplyConfigObject(Pair.JsonValue as TJSONObject, False);
        Exit(True);
      end;
  finally
    RootVal.Free;
  end;
end;

class function TLintConfig.HouseProfileNames(const AFile: string): TArray<string>;
begin
  Result:= nil;
  var Text: string;
  if not ReadSettled(AFile, TSourceFile.ReadSettings, Text) then Exit;
  var RootVal: TJSONValue:= TJSONObject.ParseJSONValue(Text);
  try
    if (RootVal is not TJSONObject) or ((RootVal as TJSONObject).GetValue('profiles') is not TJSONObject) then Exit;
    for var Pair: TJSONPair in ((RootVal as TJSONObject).GetValue('profiles') as TJSONObject) do Result:= Result + [Pair.JsonString.Value];
  finally
    RootVal.Free;
  end;
end;

class function TLintConfig.LoadForIde(const APath, ARulesDir, AFile: string): TLintConfig;
begin
  Result:= Load(APath, '');
  var LName: string:= '';
  var LAnchor: string:= TProjectSettings.ResolveAnchor('', AFile, '', '');
  if LAnchor <> '' then
  try
    var LSettings: TProjectSettings:= TProjectSettings.Create(LAnchor);
    try
      LName:= Trim(LSettings.AsString('lint.profile'));
    finally
      LSettings.Free;
    end;
  except
    on ESettingsError do LName:= ''; { a malformed settings file: lint with the plain config, as an unset profile }
  end;
  var LSource: string:= 'the setting lint.profile of ' + LAnchor;
  if LName = '' then
  begin
    LName:= Result.ActiveProfile;
    LSource:= Format('"%s" in %s', [KEY_PROFILE, APath]);
  end;
  if LName = '' then Exit;
  Result:= Load(APath, LName);
  var LHouse: string:= TPath.Combine(ARulesDir, HOUSE_PROFILES_FILE);
  if not Result.UserProfileFound and not Result.ApplyHouseProfile(LHouse, LName) and not IsComplianceProfile(LName) then
    Result.ProfileProblem:= Result.UnknownProfileText(LName, LSource, LHouse);
end;

function TLintConfig.UnknownProfileText(const AName, ASource, AHouseFile: string): string;
begin
  var Known: TArray<string>:= OwnProfileNames + HouseProfileNames(AHouseFile);
  for var Name: string in COMPLIANCE_PROFILE_NAMES do Known:= Known + [Name];
  Result:= Format('unknown profile "%s" (%s). Known profiles: %s.', [AName, ASource, string.Join(', ', Known)]);
  if not TFile.Exists(AHouseFile) then Result:= Result + ' The built-in ones cannot be read: no file ' + AHouseFile + '.';
end;

function TLintConfig.DfmPolicyEntries: TArray<TDisallowedEntry>;
begin
  Result:= Copy(DisallowedDfmProperties);
  for var E: TDisallowedEntry in DisallowedNames do
    if StartsText(DFM_POLICY_PREFIX, E.Name) then
    begin
      var Body: TDisallowedEntry:= E;
      Body.Name:= Trim(Copy(E.Name, Length(DFM_POLICY_PREFIX) + 1, MaxInt));
      Result:= Result + [Body];
    end;
end;

procedure TLintConfig.ApplyStringOptions(const AObj: TJSONObject);
const
  { the top-level keys read as string options; one row per option }
  STRING_OPTION_KEYS: array[0..4] of string = (STROPT_HEADER, STROPT_TIME_SOURCE, STROPT_LOWEST_WINDOWS, STROPT_OFFICE_INSTALLED, STROPT_ALLOWED_FONTS);
  { the keys with a fixed set of values; a value outside it is an error, not a silent default }
  FIXED_VALUES: array[0..1, 0..2] of string = ((STROPT_LOWEST_WINDOWS, '10', '11'), (STROPT_OFFICE_INSTALLED, 'true', 'false'));
begin
  for var Key: string in STRING_OPTION_KEYS do
  begin
    var V: TJSONValue:= AObj.GetValue(Key);
    if V = nil then Continue;
    if (V is TJSONString) or (((V is TJSONNumber) or (V is TJSONBool)) and MatchStr(Key, [STROPT_LOWEST_WINDOWS, STROPT_OFFICE_INSTALLED])) then
      SetStringOption(Key, V.Value)
    else if V is TJSONArray then
    begin
      var Lines: TArray<string>:= nil;
      for var Item: TJSONValue in (V as TJSONArray) do
      begin
        if (Item is not TJSONString) then
          raise ELintConfigError.CreateFmt('config: "%s" must be a string or an array of strings', [Key]);
        Lines:= Lines + [Item.Value];
      end;
      SetStringOption(Key, string.Join(sLineBreak, Lines));
    end
    else
      raise ELintConfigError.CreateFmt('config: "%s" must be a string or an array of strings', [Key]);
  end;
  for var I: Integer:= 0 to High(FIXED_VALUES) do
    if HasStringOption(FIXED_VALUES[I, 0]) and not MatchText(StringOption(FIXED_VALUES[I, 0], ''), [FIXED_VALUES[I, 1], FIXED_VALUES[I, 2]]) then
      raise ELintConfigError.CreateFmt('config: "%s" must be %s or %s', [FIXED_VALUES[I, 0], FIXED_VALUES[I, 1], FIXED_VALUES[I, 2]]);
end;

procedure TLintConfig.AddEnabled(const AIds: TArray<string>);
var
  S: string;
begin
  for S in AIds do
    if Trim(S) <> '' then
    begin
      FEnabled:= FEnabled + [Trim(S)];
      FNamed:= FNamed + [Trim(S)];
    end;
end;

procedure TLintConfig.ApplyProjectSettings(pTaintEnvSource: Boolean);
begin
  if not pTaintEnvSource then TaintJson:= TaintJson + ['{"disable":["getenvironmentvariable"]}'];
end;

procedure TLintConfig.AddDisabled(const AIds: TArray<string>);
var
  S: string;
begin
  for S in AIds do
    if Trim(S) <> '' then FDisabled:= FDisabled + [Trim(S)];
end;

procedure TLintConfig.AddAutoFix(const AIds: TArray<string>);
var
  S: string;
begin
  for S in AIds do
    if Trim(S) <> '' then FAutoFix:= FAutoFix + [Trim(S)];
end;

function TLintConfig.DisabledIds: TArray<string>;
begin
  Result:= FDisabled;
end;

function TLintConfig.EnabledIds: TArray<string>;
begin
  Result:= FEnabled;
end;

function TLintConfig.AutoFixIds: TArray<string>;
begin
  Result:= FAutoFix;
end;

function TLintConfig.SeverityPairs: TArray<TPair<string,string>>;
var
  i: Integer;
begin
  SetLength(Result, Length(FSevNames));
  for i:= 0 to High(FSevNames) do
    Result[i]:= TPair<string,string>.Create(FSevNames[i], FSevValues[i]);
end;

function TLintConfig.ThresholdPairs: TArray<TPair<string,Integer>>;
var
  i: Integer;
begin
  SetLength(Result, Length(FThreshNames));
  for i:= 0 to High(FThreshNames) do
    Result[i]:= TPair<string,Integer>.Create(FThreshNames[i], FThreshValues[i]);
end;

procedure TLintConfig.SetDisabled(const AIds: TArray<string>);
begin
  FDisabled:= AIds;
end;

procedure TLintConfig.SetEnabled(const AIds: TArray<string>);
begin
  FEnabled:= AIds;
end;

procedure TLintConfig.SetAutoFix(const AIds: TArray<string>);
begin
  FAutoFix:= AIds;
end;

function TLintConfig.IsAutoFixOff(const ARuleId: string): Boolean;
begin
  Result:= Contains(FAutoFixOff, ARuleId);
end;

function TLintConfig.AutoFixOffIds: TArray<string>;
begin
  Result:= FAutoFixOff;
end;

procedure TLintConfig.SetAutoFixOff(const AIds: TArray<string>);
begin
  FAutoFixOff:= AIds;
end;

function TLintConfig.HasLegacyAutoFix: Boolean;
begin
  Result:= Length(FAutoFix) > 0;
end;

procedure TLintConfig.SetSeverityPair(const AId, ASev: string);
var
  i: Integer;
begin
  for i:= 0 to High(FSevNames) do
    if SameText(FSevNames[i], AId) then
    begin
      FSevValues[i]:= ASev;
      Exit;
    end;
  FSevNames := FSevNames  + [AId];
  FSevValues:= FSevValues + [ASev];
end;

procedure TLintConfig.SetThresholdPair(const AName: string; AValue: Integer);
var
  i: Integer;
begin
  for i:= 0 to High(FThreshNames) do
    if SameText(FThreshNames[i], AName) then
    begin
      FThreshValues[i]:= AValue;
      Exit;
    end;
  FThreshNames := FThreshNames  + [AName];
  FThreshValues:= FThreshValues + [AValue];
end;

end.
