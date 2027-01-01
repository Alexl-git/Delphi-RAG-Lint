unit DRagLint.Lint.ProjectRules;  // dl:ok unit-too-large@b772 -- REVIEWED 2026-11-21 SLZ-S05: 5748 lines; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

{ Index-wide ("project") lint rules that need the whole symbol/refs graph rather
  than a single file's AST -- the cross-file complement to the per-file `lint`
  command and the external .scm rules. Run via `drag-lint lint-project --db`.

  These deliberately do NOT duplicate the existing find-deadcode / cycles /
  uses-audit commands; they add structure + cross-unit-API checks. }

interface

uses
  System.SysUtils
  , System.Classes
  , System.DateUtils { DateTimeToUnix / UnixToDateTime -- R2 dates against the CURRENT disk mtime, not the stored one }
  , System.IOUtils
  , System.JSON
  , System.Diagnostics { TStopwatch -- DRAGLINT_PROFILE per-rule attribution in Run }
  , System.Generics.Collections
  , System.Generics.Defaults
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.SharedScope { TSharedScope -- a shared unit is judged by every project that lists it }
  ;

type
  { TSiblingStoreResolver / TSiblingProjectLister moved to DRagLint.Lint.SharedScope (1.41). }

  /// <summary>Index-wide lint rules (oversized classes; unused exported routines).</summary>
  /// <remarks>
  /// Stateless; reads the supplied open store. Never raises.
  /// <!-- drag-lint:auto -->TSiblingStoreResolver / TSiblingProjectLister moved to
  /// DRagLint.Lint.SharedScope (1.41).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.LayeringFindings (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.ProjectRuleFindings (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.WholeGraphProvider (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.Support.ComputeRuleCacheEntry (DRagLint.CLI.Support.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.CLI.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TProjectLintRules = class  // dl:ok high-response@09ab -- REVIEWED 2026-11-21 SLZ-S05: RFC 99; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  public
    /// <summary>Runs the project rules over AStore and returns all findings.</summary>
    /// <param name="AStore">An open, migrated symbol store; nil yields no findings.</param>
    /// <param name="ARuleId">If non-empty, only that rule id is evaluated; a comma list ('a,b') evaluates each listed id.</param>
    /// <param name="ASiblingStore">Optional. When supplied, `unused-public-symbol`
    /// CONSULTS the sibling projects a shared unit's own `dl:shared` header names
    /// and suppresses the finding when the routine is referenced in one of them.
    /// nil (the default) keeps the historic behaviour: report, and tell the
    /// reader to check the siblings by hand.</param>
    /// <param name="ALibraryStore">The platform LIBRARY index, or nil. Needed by
    /// unused-unit-in-uses: a project store cannot see System.IniFiles, so
    /// without this the rule's own "is the unit indexed?" gate answered False
    /// for every RTL/VCL import and the rule reported ZERO, everywhere.</param>
    /// <param name="AOptInRules"><!-- drag-lint:auto type -->const TArray&lt;string&gt; = nil</param>
    /// <param name="AOnlyFileId">0 (the default): the per-file rules (unused-unit-in-uses,
    /// god-class, unused-public-symbol, unused-private-member) visit every file in AStore.
    /// &gt; 0: they visit only that file id. The cross-file "is it referenced anywhere"
    /// sets are still built from the WHOLE store, and every per-file finding is stamped
    /// with its own file, so this file's findings are identical to an unscoped run's --
    /// only the other files' per-file findings are not computed. The whole-store
    /// collectors (circular-uses, repeated-type-switch, ...) are NOT narrowed by this;
    /// callers still filter the result by path.</param>
    /// <param name="AWholeGraph">nil (the default): circular-uses, duplicate-global-decl,
    /// enum-helper-separate-units and repeated-type-switch are computed here. Assigned: each
    /// of those four sites asks AWholeGraph(ruleId) instead -- the `lint &lt;file&gt;` rule
    /// cache (DRagLint.Lint.RuleCache). Emit order is unchanged either way.</param>
    /// <param name="ASiblingNames">Lists the manifest's project sections (SHARED-UNIT-SCOPE, 1.41).
    /// With ASiblingStore, unused-public-symbol and unused-global judge a unit by EVERY project
    /// whose index lists it (plus its dl:shared header): reported only when none uses the symbol,
    /// and not reported when a listing project's index is missing or stale. nil = header only.</param>
    /// <param name="AIdeRequiredUnits">REVFIX-162A S2: the "ide_required_units" prefixes of the config
    /// this run belongs to (TLintConfig.EffectiveIdeRequiredUnits); nil = the built-in cx, dx. Passed per
    /// run, never shared between runs, so two projects linted in one process do not leak lists.</param>
    /// <param name="ACounterpartStore">2.3 TESTREFS23: the lint-all --counterpart-db index (typically the repo's test
    /// project), or nil. unused-public-symbol (both tiers) is not reported for a routine whose name has a reference
    /// in it; matched by name, so a same-named routine there also counts (conservative: suppresses, never adds).</param>
    /// <returns>Findings (file paths + lines); empty if none. With AOnlyFileId &gt; 0 the
    /// per-file rules contribute findings for that file only.</returns>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ProjectRuleFindings (DRagLint.CLI.LintRun.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?</para>
    /// <para>Calls: AddExport, AWholeGraph, CanonUnit, CollectFrom, CollectWholeGraphRule, CompareDottedVersions, Copy, Declares, Default, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3 (+145 more)</para>
    /// <para>Returns: TDictionary&lt;string, Boolean&gt;.Create; Flags &lt;&gt; 0; InfoIn(AStore, Found); InfoIn(ALibraryStore, Found); False; nil</para>
    /// <para>Complexity: 183 (cyclomatic, outer body), 1587 lines (full implementation)</para>
    /// <para>Pure</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindAllChildSymbols"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Run(const AStore: ISymbolStore; const ARuleId: string = '';
                       const ASiblingStore: TSiblingStoreResolver = nil;
                       const ALibraryStore: ISymbolStore = nil;
                       const AOptInRules: TArray<string> = nil;
                       const AOnlyFileId: Int64 = 0;
                       const AWholeGraph: TFunc<string, TArray<TLintFinding>> = nil;
                       const ASiblingNames: TSiblingProjectLister = nil;
                       const AIdeRequiredUnits: TArray<string> = nil;
                       const ACounterpartStore: ISymbolStore = nil): TArray<TLintFinding>;
    /// <summary>Computes ONE of the six whole-graph rules over AStore, exactly as Run does.</summary>
    /// <param name="ARuleId">circular-uses, duplicate-global-decl, enum-helper-separate-units,
    /// repeated-type-switch, enum-ordinal-persisted or dfm-event-handler-missing; any other id
    /// yields no findings.</param>
    /// <param name="AStore">The project index; nil yields no findings.</param>
    /// <param name="ALibraryStore">The library index or nil (read by duplicate-global-decl and
    /// dfm-event-handler-missing only).</param>
    /// <returns>That rule's findings over the whole index.</returns>
    /// <remarks>
    /// Exists so the `lint &lt;file&gt;` rule cache can compute live on a miss and
    /// the indexer can warm it. Never raises.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.WholeGraphProvider (DRagLint.CLI.LintRun.pas), DRagLint.CLI.Support.ComputeRuleCacheEntry (DRagLint.CLI.Support.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run.WholeGraph (DRagLint.Lint.ProjectRules.pas)</para>
    /// <para>Calls: DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted, DRagLint.Lint.ProjectRules.CollectCircularUses, DRagLint.Lint.ProjectRules.CollectDfmEventHandlerMissing, DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls, DRagLint.Lint.ProjectRules.CollectEnumHelperSeparateUnits, DRagLint.Lint.ProjectRules.CollectRepeatedTypeSwitch, System.SysUtils.SameText/2</para>
    /// <para>Returns: nil; CollectCircularUses(AStore); CollectDuplicateGlobalDecls(AStore, ALibraryStore); CollectEnumHelperSeparateUnits(AStore); CollectRepeatedTypeSwitch(AStore); CollectEnumOrdinalPersisted(AStore)</para>
    /// <seealso cref="DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted"/>
    /// <seealso cref="DRagLint.Lint.ProjectRules.CollectCircularUses"/>
    /// <seealso cref="DRagLint.Lint.ProjectRules.CollectDfmEventHandlerMissing"/>
    /// <seealso cref="DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls"/>
    /// <seealso cref="DRagLint.Lint.ProjectRules.CollectEnumHelperSeparateUnits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CollectWholeGraphRule(const ARuleId: string; const AStore: ISymbolStore;
                       const ALibraryStore: ISymbolStore = nil): TArray<TLintFinding>;
    /// <summary>Flags forbidden cross-layer 'uses' edges per a layer-config JSON file.</summary>
    /// <param name="AStore">An open, migrated symbol store; nil yields no findings.</param>
    /// <param name="AConfigPath">Path to a layers JSON file (see remarks).</param>
    /// <returns>'layering-violation' findings; empty if none.</returns>
    /// <exception cref="ELayersFile">The layers file is missing or describes no layer.</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// Config: { "layers":[{"name":"UI","match":["*.UI.*"]},...], "allow":[{"from":"UI","to":["Business"]},...] }.
    /// A unit's layer is the first whose match-globs accept its (qualified) unit name. Default-deny among
    /// DEFINED layers: a use A(layerX)->B(layerY), X&lt;&gt;Y, is a violation unless Y is in allow[X]. Units
    /// matching no layer are ignored (e.g. RTL/third-party).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.LayeringFindings (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Core.Model.TUnitUse.HostCol, DRagLint.Core.Model.TUnitUse.HostLine, DRagLint.Core.Model.TUnitUse.IncludeSuffix, DRagLint.Lint.LayersFile.ReadLayersFile, DRagLint.Lint.ProjectRules.TProjectLintRules.CheckLayering.LayerOf (+24 more)</para>
    /// <para>Returns: nil; Findings.ToArray</para>
    /// <para>Complexity: 26 (cyclomatic, outer body), 124 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.HostCol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckLayering(const AStore: ISymbolStore; const AConfigPath: string): TArray<TLintFinding>;
  end;

  /// <summary>One circular-uses cycle: the finding a tool consumes, plus the
  /// human narrative explaining what to extract to break it.</summary>
  /// <remarks>
  /// Detail lines are pre-indented and ready to print, one per coupling
  /// edge, and are EMPTY when the cycle's symbols could not be attributed. They
  /// belong in a report section, never in Finding.Message -- a finding line is a
  /// single parsed record and a newline in it corrupts every consumer.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectCircularUses (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed.StrongConnect (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectCycleEdgeInIncludeRule (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectCycleParticipants (DRagLint.Lint.ProjectRules.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.Lint.ProjectRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCycleCoupling = record
    Finding: TLintFinding ;
    Detail : TArray<string>;
    /// <summary>Every unit of the cycle, sorted by name: file path, unit name
    /// and the line of its `unit` clause (1 when unknown). Feeds the per-unit
    /// view, cycle-participant-unit.</summary>
    MemberPaths: TArray<string>;
    MemberNames: TArray<string>;
    MemberLines: TArray<Integer>;
    /// <summary>True when some edge of the cycle runs through an INTERFACE
    /// uses clause -- the shape `cycles` calls "interface coupling".</summary>
    HasIntfEdge: Boolean;
  end;

/// <summary>Every circular unit dependency, each with the per-edge symbol
/// detail that says WHICH declarations couple the units.</summary>
/// <param name="AStore">An open, migrated symbol store; nil yields no cycles.</param>
/// <returns>One entry per strongly-connected component of 2+ units.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Runs ONE Tarjan pass over the unit graph and is the single
/// implementation; the finding-only view is a projection of this. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.Lint.ProjectRules.CollectCircularUses (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectCycleEdgeInIncludeRule (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectCycleParticipants (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: BareUsesBinding, ChangeFileExt, Copy, CouplingLines, CycleFixPointer, CycleUsesLine, Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath (+32 more)</para>
/// <para>Returns: nil; Findings.ToArray</para>
/// <para>Complexity: 15 (cyclomatic, outer body), 439 lines (full implementation)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
/// <seealso cref="DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed.MapBareNames"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectCircularUsesDetailed(const AStore: ISymbolStore): TArray<TCycleCoupling>;

/// <summary>The command pointer every circular-uses message ends with (E18 T16):
/// ` fix: drag-lint cycles --fix --project <X.dproj> --unit <stem>`. The IDE Messages pane
/// shows the finding's message, so this is how the command reaches it (fix_hint is JSON only).</summary>
/// <param name="pProject">The project file to name; '' gives the placeholder `<X.dproj>`. A path
/// holding a space is double-quoted.</param>
/// <param name="pStem">The unit stem for --unit, as given (lower-case by convention).</param>
/// <returns>The pointer, starting with a space.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed.StrongConnect (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.WithCycleFixPointer (DRagLint.Lint.ProjectRules.pas)</para>
/// <para>Calls: System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: CCycleFixPointerHead + Proj + ' --unit ' + pStem</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CycleFixPointer(const pProject, pStem: string): string;  // dl:ok unused-public-symbol@9543 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

/// <summary>pMessage with its cycle-fix pointer (see CycleFixPointer), if it has one, replaced by
/// the pointer for pProject / pStem; a message without one gets it appended.</summary>
/// <param name="pMessage">A circular-uses finding message.</param>
/// <param name="pProject">As for CycleFixPointer.</param>
/// <param name="pStem">As for CycleFixPointer.</param>
/// <returns>The message ending in exactly one pointer.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.CircularUsesForFile (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: Copy, DRagLint.Lint.ProjectRules.CycleFixPointer, Pos</para>
/// <para>Returns: (if At &gt; 0 then Copy(pMessage, 1, At - 1) else pMessage) + CycleFixPointer(pProject, pStem)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.Lint.ProjectRules.CycleFixPointer"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WithCycleFixPointer(const pMessage, pProject, pStem: string): string;

implementation

uses
  DRagLint.Refactor.DocStub,
  DRagLint.Analysis.Purity,
  DRagLint.Lint.SharedUnit,
  System.StrUtils, { StartsText / PosEx -- the .dfm text scan in global-only-uses-edge }
  System.Math,
  System.RegularExpressions, DRagLint.Core.NameRegEx, { TRegEx -- EndsInIfExpression in discarded-effect-free-result }
  DRagLint.Lint.InReach,
  DRagLint.Lint.PackagedUnits,
  DRagLint.Lint.SchemaRules, { IndexRecordedProject }
  DRagLint.Diagnostics.OncePerCause, { FewNames }
  DRagLint.V270.ClassChain,
  DRagLint.Lint.ReviewMarker,
  DRagLint.Lint.SwitchGroups,
  TreeSitter,
  DRagLint.Index.Glob,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Core.Encoding, DRagLint.Core.FileTime,
  DRagLint.Lint.DfmLoad, { the three rules that ask whether TReader gets through a .dfm }
  DRagLint.Core.Versions, { CompareDottedVersions -- the resolver-version gate of InitSectionInfo (145 lane lf) }
  DRagLint.Report.CycleEdge, { BareUsesBinding / ProjectUnitScopes -- circular-uses binds a bare
                               uses name exactly as the cycles graph does (A3-b) }
  DRagLint.Lint.EnumOrdinalPersisted, { CollectEnumOrdinalPersisted -- lane X6 }
  DRagLint.Lint.UnusedEnumValue, { CollectUnusedEnumValue -- lane B-ENUM } // dl:unit DRagLint.Lint.UnusedEnumValue accepted -- UNUSED_ENUM_VALUE_RULE is the rule id the dispatch (WantRule / OptedIn) names; it travels with CollectUnusedEnumValue, the collector this unit calls
  DRagLint.Lint.LookupSourceFiltered, { CollectLookupSourceFiltered -- 1.62 lane LOOKUP-LINT } // dl:unit DRagLint.Lint.LookupSourceFiltered accepted -- LOOKUP_SOURCE_FILTERED_RULE is the rule id the dispatch (WantRule / OptedIn) names; it travels with CollectLookupSourceFiltered, the collector this unit calls
  DRagLint.Lint.UnusedGlobal, { CollectUnusedGlobal -- 1.40 lane unusedg } // dl:unit DRagLint.Lint.UnusedGlobal accepted -- UNUSED_GLOBAL_RULE is the rule id the dispatch (WantRule / OptedIn) names; it travels with CollectUnusedGlobal, the collector this unit calls
  DRagLint.Lint.RefTypeRules, { CollectRefTypeRules -- 1.44 lane rulesf1 } // dl:unit DRagLint.Lint.RefTypeRules accepted -- the rule-id constants the dispatch names travel with CollectRefTypeRules, the collector this unit calls
  DRagLint.Lint.DataModuleFormGlobal, { CollectDataModuleFormGlobal -- 1.42 lane ruleset } // dl:unit DRagLint.Lint.DataModuleFormGlobal accepted -- DATAMODULE_FORM_GLOBAL_RULE is the rule id the dispatch (WantRule / OptedIn) names; it travels with CollectDataModuleFormGlobal, the collector this unit calls
  DRagLint.Lint.ParamTooWide, { CollectParamTooWide -- 1.46 lane t4 } // dl:unit DRagLint.Lint.ParamTooWide accepted -- PARAM_TOO_WIDE_RULE is the rule id the dispatch (WantRule / OptedIn) names; it travels with CollectParamTooWide, the collector this unit calls
  DRagLint.Lint.InitSections, { the F2 section rules -- 1.44 lane rulesf2 } // dl:unit DRagLint.Lint.InitSections accepted -- the *_RULE ids are what the dispatch (WantRule / OptedIn) names; they travel with the collectors this unit calls
  DRagLint.Lint.FormatSettingsWrites, { CollectFormatSettingsNonAssignWrites -- v163 FP-TAIL163, X6-1 arm of global-formatsettings-modified }
  DRagLint.V270.FieldNeverRead, { field-written-never-read -- 2.7 NEWRULE27-A }
  DRagLint.V270.ResetMisses, { reset-misses-field -- 2.7 NEWRULE27-A }
  DRagLint.V270.OverrideDefault, { override-changes-default-param -- 2.7 NEWRULE27-A }
  DRagLint.Lint.DeclBody, { record / class / enum bodies and NormSig / ReferencedNames for duplicate-global-decl -- 1.69 EXT-FP }
  DRagLint.Lint.ReadNeverAssigned, { CollectReadNeverAssigned -- owner request #5b } // dl:unit DRagLint.Lint.ReadNeverAssigned accepted -- READ_NEVER_ASSIGNED_RULE is the rule id the dispatch (WantRule / OptedIn) names; it travels with CollectReadNeverAssigned, the collector this unit calls
  DRagLint.Query.Effects,
  DRagLint.Lint.EffectRules, { the three B-EFFECT purity / ui_affinity readers }
  DRagLint.Diagnostics.AstChecks, { RoutineAtWritesOnlyMemo -- query-name-with-effect memo exemption (2.3 CQSMEMO23) }
  DRagLint.Lint.AncestorNotInProject, { ancestor-not-in-project (1.42 enum) }
  DRagLint.Lint.OpaqueToAnalysis, { opaque-to-analysis (1.42 opaque) } // dl:unit DRagLint.Lint.OpaqueToAnalysis accepted -- OPAQUE_TO_ANALYSIS_RULE is the rule id the dispatch names; it travels with CollectOpaqueToAnalysis, the collector this unit calls
  DRagLint.Lint.RttiRules, { rtti-unavailable (wave 152b lane RTTI) } // dl:unit DRagLint.Lint.RttiRules accepted -- RTTI_UNAVAILABLE_RULE is the rule id the dispatch names; it travels with the rule unit, as OPAQUE_TO_ANALYSIS_RULE does
  DRagLint.Lint.DataClump, { data-clump (v162 Q2RULES G-58) } // dl:unit DRagLint.Lint.DataClump accepted -- the rule id const travels with the collector ProjectRules dispatches to
  DRagLint.Lint.SpeculativeGenerality, { speculative-generality (v162 Q2RULES G-59) } // dl:unit DRagLint.Lint.SpeculativeGenerality accepted -- the rule id const travels with the collector ProjectRules dispatches to
  DRagLint.Lint.IncludeCycleRules, { cycle-edge-in-include (wave 152c lane INCR) } // dl:unit DRagLint.Lint.IncludeCycleRules accepted -- CYCLE_EDGE_IN_INCLUDE_RULE is the rule id the dispatch names; it travels with CollectCycleEdgeInInclude, the collector this unit calls
  DRagLint.Lint.RuleGuard, { 2.7: a rule that raises costs only its own findings }
  DRagLint.Lint.LayersFile, { ReadLayersFile -- layering-violation }
  DRagLint.Lint.UsesCertainty, { TUsesCertainty -- certain / possible of the two uses rules (2.4 UNUSEDUNIT24) }
  DRagLint.Lint.DirectiveNames,
  DRagLint.Lint.UsesAudit; { TUsesAuditor -- uses-movable-to-implementation (lane G8) } // dl:unit DRagLint.Lint.UsesAudit accepted -- USES_VERDICT_MOVE is how this unit reads the verdict TUsesAuditor returns; it travels with TUsesAuditor, the auditor this unit calls

{ Side-effect / operator / helper units that are legitimately used without any
  named symbol reference. Stored lowercase for fast SameText comparison. }
const
  KSideEffectUnits: array[0..9] of string = (
    'vcl.themes', 'system.uitypes', 'winapi.messages',
    'winapi.windows', 'vcl.forms', 'fmx.forms',
    'system.typinfo', 'system.rtti',
    'designintf', 'designeditors'
  );

{ REGISTRATION FAMILIES, matched by PREFIX rather than by name.

  A unit whose whole purpose is its initialization section exports nothing you
  would ever reference, so "no symbols from it are referenced" is TRUE of it and
  says nothing. Removing it is what breaks the program.

  Measured on DataCopy 2026-08-26, when unused-unit-in-uses first produced
  findings at all: 7 of 79 were exactly this -- dxSkinWXI (a DevExpress skin,
  which registers a painter), ExceptionLog7 and EExceptionManager (EurekaLog's
  injected block, which installs the exception hook). All three are correct to
  list and wrong to report.

  A prefix list, not an exact list: dxSkin* alone is dozens of units and every
  DevExpress release adds more, so enumerating them is a losing game. }
  KSideEffectPrefixes: array[0..6] of string = (
    'dxskin',        { DevExpress skins -- register a painter, export nothing }
    'vectorskin',    { the same, vector family }
    'exceptionlog',  { EurekaLog: installs the hook in initialization }
    'ememleaks', 'eresleaks', 'eappvcl', 'eexceptionmanager'
  );

  { 1.52.1 INITDEP: unit scope prefixes tried when a bare uses name ('Classes') is not an indexed
    unit -- the default unit scope names of a VCL/RTL project. }
  KUnitScopePrefixes: array[0..7] of string = (
    'System.', 'Winapi.', 'Vcl.', 'Data.', 'Xml.', 'Soap.', 'Web.', 'Datasnap.'
  );
  { InitDepVerdict's answers (unused-unit-in-uses). }
  CInitDepNone   = 0;
  CInitDepNeeded = 1;
  CInitDepDead   = 2;

  CCycleFixPointerHead = ' fix: drag-lint cycles --fix --project ';
  { 2.4 FPFIX24-4 D5: units named in a circular-uses message; a 114-unit cycle is not a 2 KB message. }
  CCycleNameCap = 12;

function CycleFixPointer(const pProject, pStem: string): string;
begin
  var Proj:= if pProject = '' then '<X.dproj>' else if pProject.Contains(' ') then '"' + pProject + '"' else pProject;
  Result:= CCycleFixPointerHead + Proj + ' --unit ' + pStem;
end;

function IsStudioLibraryPath(const pPath: string): Boolean;
begin
  Result:= LowerCase(pPath).Contains('\embarcadero\studio\');
end;

function WithCycleFixPointer(const pMessage, pProject, pStem: string): string;
begin
  var At:= Pos(CCycleFixPointerHead, pMessage);
  Result:= (if At > 0 then Copy(pMessage, 1, At - 1) else pMessage) + CycleFixPointer(pProject, pStem);
end;

/// <summary>Does the indexed unit declare a `class constructor` or `class destructor`?
/// Such a unit is linked for its side effect exactly like one with an `initialization`
/// section, so unused-unit-in-uses must not call its import dead.</summary>
/// <param name="AStore">The store that indexed the unit; nil answers False.</param>
/// <param name="AUnit">The unit's skUnit symbol in AStore.</param>
/// <returns>True when a symbol of the unit's file has Kind skConstructor or skDestructor
/// AND IsClassMethod; False otherwise.</returns>
/// <remarks>KIND-FOLLOWUP (1.41): an index read, no source scan. It needs a DB written by
/// extractor 1.29.0 or later (kind constructor / destructor + symbols.is_class_method);
/// an older row reads IsClassMethod False until the DB is re-parsed.</remarks>
function UnitDeclaresClassCtorDtor(const AStore: ISymbolStore; const AUnit: TSymbol): Boolean;
var
  S: TSymbol;
begin
  Result:= False;
  if AStore = nil then Exit;
  for S in AStore.FindSymbolsByFile(AStore.GetFilePath(AUnit.FileId)) do
    if S.IsClassMethod and (S.Kind in [skConstructor, skDestructor]) then Exit(True);
end;

function IsSideEffectUnit(const AUnitName: string): Boolean;
var
  Low: string;
  S  : string;
begin
  Low:= LowerCase(AUnitName);
  for S in KSideEffectUnits do
    if Low = S then Exit(True);
  for S in KSideEffectPrefixes do
    if Low.StartsWith(S) then Exit(True);
  Result:= False;
end;

/// <summary>v161 FP-SCOPE (FP-NOISE request 4, `ide_required_units`): True when AUnitName is a DevExpress unit
/// (cx* / dx*) -- a unit the IDE re-adds to the uses clause of a form that carries a DevExpress component.</summary>
/// <param name="AUnitName">The uses-clause unit name, any case.</param>
/// <param name="APrefixes">The run's "ide_required_units" prefixes (REVFIX-162A S2: per config, passed in);
/// empty = the built-in cx, dx.</param>
/// <returns>True when the lower-cased name starts with one of the prefixes.</returns>
/// <remarks>Only a candidate: the caller applies it to a unit whose sibling .dfm instantiates a Tcx / Tdx component,
/// so a cx / dx import of a unit with no such component is still reported. The prefix list is the
/// "ide_required_units" config key (v162 FP-WITH2.1b; default cx, dx) -- the units a DFM needs are not nameable per
/// component without the DevExpress catalogue.</remarks>
function IsIdeRequiredUnit(const AUnitName: string; const APrefixes: TArray<string>): Boolean;
begin
  var Low: string:= LowerCase(AUnitName);
  Result:= False;
  var Prefixes: TArray<string>:= APrefixes;
  if Length(Prefixes) = 0 then Prefixes:= ['cx', 'dx'];
  for var Prefix: string in Prefixes do
    if Low.StartsWith(LowerCase(Prefix)) then Exit(True);
end;
/// <summary>v156 FP-INJ: True when an attribute name is a dependency-injection attribute (Spring4D Inject / InjectAttribute), bare or unit-qualified.</summary>
/// <param name="AName">Attribute name as indexed, possibly dotted (Spring.Container.Common.Inject).</param>
/// <returns>True when the last dotted segment is Inject or InjectAttribute (case-insensitive).</returns>
/// <remarks>Fixed list; only the last segment is compared so a qualified form matches the bare one.</remarks>
function IsDiInjectAttribute(const AName: string): Boolean;
begin
  var Last: string:= AName;
  var Dot: Integer:= Last.LastIndexOf('.');
  if Dot >= 0 then Last:= Last.Substring(Dot + 1);
  Result:= SameText(Last, 'Inject') or SameText(Last, 'InjectAttribute');
end;

{ Walk the tree-sitter AST for AFile and collect every identifier that appears
  as a getter ('read'), setter ('write'), 'stored', 'index' or 'default'
  specifier in a declProp node, plus
  the property's own backing-field name when it appears literally in those
  clauses.  Returns a lowercased-name set (TDictionary<string,Boolean>) that
  the caller must free.  Returns nil when the file cannot be parsed.

  Grammar reference (tree-sitter-delphi13/grammar.js, declProp rule):
    seq($.kRead,  field('getter', $._ref))
    seq($.kWrite, field('setter', $._ref))
  _ref is an identifier in the simple case; for qualified/array refs we
  extract only the base (leftmost) identifier so that 'FField.Sub' -> 'ffield'.
  This is an exact AST-based guard: nearly zero false negatives (a private
  method whose name matches a property accessor is correctly excluded). }
{ 2.8 PREC28-B, unused-private-member: True when the text of AFile uses the generic routine AName with written type
  arguments -- `CheckWriter<TFoo>`, `GetValue<T>(V)`. The index keeps no reference for that form, so the member looked
  dead. A line that declares or implements it (`function TBar.CheckWriter<T>`) and a comment line are no use. 2.9 W52: a member
  declared without type parameters (ALine) cannot be meant, Crate.Take<Integer> is another one. }
function UsedWithTypeArguments(const AFile, AName: string; ALine: Integer): Boolean;
begin
  Result:= False;
  if not TFile.Exists(AFile) then Exit;
  var Use: TRegEx:= TRegEx.Create('(?i)(?<![\w&])' + TRegEx.Escape(AName) + '\s*<[\w\s.,<>]+>');
  var Lines: TArray<string>:= TSourceFile.ReadAllLines(AFile, TSourcePage.Machine);
  if (ALine > 0) and (ALine <= Length(Lines)) and TRegEx.IsMatch(Lines[ALine - 1], '\b' + TRegEx.Escape(AName) + '\s*(?:[(:;=]|$)', [roIgnoreCase]) then Exit;
  for var Line: string in Lines do
  begin
    var T: string:= Line.TrimLeft;
    if T.StartsWith('//') or not Use.IsMatch(T) then Continue;
    if TRegEx.IsMatch(T, '(?i)^(class\s+)?(function|procedure|constructor|destructor)\b') then Continue;  // dl:ok regex-created-in-loop@c1f6 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
    Exit(True);
  end;
end;

{ 2.8 PREC28-B, unused-private-member: a class without a routine that the unit casts over a foreign object,
  TNamesOnly(Item).FCount, repeats the fields of that object in order; the ones nobody names keep the offsets right.
  2.9 GUARDS28: a class the project makes objects of, TData.Create, describes no foreign object. }
function KeepsForeignLayout(const AStore: ISymbolStore; const AFile: string; const AField: TSymbol): Boolean;
begin
  Result:= False;
  if AField.Kind <> skField then Exit;
  var Owner: TSymbol:= AStore.GetSymbolById(AField.ParentId);
  if (Owner.Id <> AField.ParentId) or (Owner.Kind <> skClass) or not TFile.Exists(AFile) then Exit;
  for var Ch: TSymbol in AStore.FindAllChildSymbols(Owner.Id) do
    if Ch.Kind in [skMethod, skFunction, skProcedure, skConstructor, skDestructor] then Exit;
  Result:= TRegEx.IsMatch(TSourceFile.ReadAllText(AFile, TSourcePage.Machine), '\b' + TRegEx.Escape(Owner.Name) + '\s*\([^()]+\)\s*\.',
    [roIgnoreCase]);
  if not Result then Exit;
  for var Ref: TReference in AStore.FindReferencesTo(Owner.Id) do
  begin
    var Path: string:= AStore.GetFilePath(Ref.FileId);
    if not TFile.Exists(Path) then Continue;
    var Lines: TArray<string>:= TSourceFile.ReadAllText(Path, TSourcePage.Machine).Split([#10]);
    if InRange(Ref.StartLine, 1, Length(Lines))
       and TRegEx.IsMatch(Lines[Ref.StartLine - 1], '\b' + TRegEx.Escape(Owner.Name) + '\s*\.\s*Create\b', [roIgnoreCase]) then Exit(False);
  end;
end;

function BuildPropertyAccessorSet(const AFile: string): TDictionary<string, Boolean>;
var
  PF   : TParsedFile;
  Src  : TBytes     ;
  Dict : TDictionary<string, Boolean>;

  { Extract raw bytes from a TTSNode. }
  function NodeStr(const N: TTSNode): string;
  var
    S, E, L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, S, L);
  end;

  { Return the bare base identifier from a _ref node (e.g. 'FCount',
    'FList[0]' -> 'flist', 'Provider.Data' -> 'provider').
    We take the full text and strip everything from the first '.' or '['. }
  function BaseIdentOf(const ARefNode: TTSNode): string;
  var
    Raw  : string ;
    I    : Integer;
    Stop : Integer;
  begin
    Result:= '';
    Raw:= Trim(NodeStr(ARefNode));
    if Raw = '' then Exit;
    Stop:= Length(Raw) + 1;
    for I:= 1 to Length(Raw) do
      if (Raw[I] = '.') or (Raw[I] = '[') then
      begin
        Stop:= I;
        Break;
      end;
    Result:= LowerCase(Trim(Copy(Raw, 1, Stop - 1)));
  end;

  { Recursively walk AST, collecting getter/setter accessor names from
    every declProp node encountered. }
  procedure Walk(const N: TTSNode);
  var
    I      : Integer;
    GNode  : TTSNode;
    GName  : string ;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declProp' then
    begin
      { getter = read, setter = write; stored / index / defaultValue name a
        private method or const just as often (`stored IsXStored`,
        `index IDX_Y`, `default DEF_X`) and get no ref in the index either. }
      for var Field in ['getter', 'setter', 'stored', 'index', 'defaultValue'] do
      begin
        GNode:= N.ChildByField(Field);
        if GNode.IsNull then Continue;
        GName:= BaseIdentOf(GNode);
        if GName <> '' then Dict.AddOrSetValue(GName, True);
      end;
      { No need to recurse inside declProp: nested declProp is not valid
        Delphi, so we exit early to avoid false matches from the type ref. }
      Exit;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  Result:= nil;
  if AFile = '' then Exit;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src := PF.Src;
  Dict:= TDictionary<string, Boolean>.Create;
  Walk(PF.Tree.RootNode);
  Result:= Dict;
end;

{ v0.76 circular-uses (#11): report each strongly-connected component of the unit
  uses-graph (a set of units that transitively use each other). A pure interface-
  section cycle does not compile, so a real cycle in a building project runs through
  an implementation-section 'uses' -- still a coupling smell worth surfacing.
  Distinct from interface-reference-cycle (which is about interface-section symbol
  references). Uses Tarjan's SCC over file ids; one finding per component. }
{ WHY THE DETAIL EXISTS, and why it is not on the finding line (2026-09-13).

  The old report said a cycle existed, named its units, and advised "extract the
  shared code into a new unit" -- which is correct and useless, because the one
  thing the reader needs is WHICH code. The owner's words: "This report doesn't
  say anything except that there is a circular dependence and mentions units,
  but not ways to fix."

  So each cycle now also reports, per edge, the symbols the source unit actually
  uses from the target, and which edges are INTERFACE edges. That is the whole
  answer: an implementation-only edge cannot hold a cycle together, so the units
  to separate are the ones joined by an interface edge, and the symbols listed
  against it are the extraction candidates.

  It goes in the report's NARRATIVE SECTION rather than the finding message on
  purpose. A finding line is a single parsed record --
  `<path>:<line>:<col>  [sev] <rule>: <msg>` -- and the IDE plugin splits on the
  two spaces before '['. A multi-line message would corrupt every consumer of
  that contract. The report's own comment already draws this line: the section
  owns the narrative, the finding line owns the tooling contract. }
function CollectCircularUsesDetailed(const AStore: ISymbolStore): TArray<TCycleCoupling>;
var
  Findings  : TList<TCycleCoupling>        ;
  UnitName  : TDictionary<Int64, string>   ; { fid -> display unit name }
  FileOfUnit: TDictionary<string, Int64>   ; { lower full unit name -> fid }
  FileOfStem: TDictionary<string, Int64>   ; { lower last-segment stem -> fid }
  UnitLine  : TDictionary<Int64, Integer>  ; { fid -> unit decl line }
  Adj       : TDictionary<Int64, TList<Int64>>;
  { Per-edge section provenance, keyed 'fromFid|toFid'. An edge counts as
    implementation-only when it appears in an implementation uses and NOT in an
    interface one -- a unit listed in both still couples through its interface. }
  EdgeHasImpl: TDictionary<string, Boolean>;
  EdgeHasIntf: TDictionary<string, Boolean>;
  { Tarjan state }
  Index     : TDictionary<Int64, Integer>  ;
  LowLink   : TDictionary<Int64, Integer>  ;
  OnStack   : TDictionary<Int64, Boolean>  ;
  Stack     : TList<Int64>                 ;
  Counter   : Integer                      ;
  { fid -> (symbolId -> name) for units in a cycle. Cached because a 3-unit
    cycle asks several sources about the same target. }
  SymCache  : TDictionary<Int64, TDictionary<Int64, string>>;

  function UnitNameOr(AFid: Int64): string;
  begin
    if not UnitName.TryGetValue(AFid, Result) then Result:= '<unit ' + IntToStr(AFid) + '>';
  end;

  { H2 (2026-10-25): the line the cycle's finding anchors on -- AFid's first uses
    entry naming another unit of AComp (implementation section preferred), else its
    first uses entry at all, else 0 (the caller falls back to the unit header).
    The rule `lint <file>` (CLI CircularUsesForFile) always used; lint-all used the
    unit header, so a dl:ok could never review a cycle in both scopes. }
  function CycleUsesLine(AFid: Int64; const AComp: TList<Int64>): Integer;
  var
    ImplL, IntfL, AnyImpl, AnyIntf: Integer;
    HL : Integer;
    Tgt: Int64;
  begin
    ImplL  := 0;
    IntfL  := 0;
    AnyImpl:= 0;
    AnyIntf:= 0;
    for var U in AStore.GetUnitUsesForFile(AFid) do
    begin
      HL:= U.HostLine; { N-06: an include row anchors at its directive in THIS file }
      if HL <= 0 then Continue;
      if U.Section = uusImplementation then
      begin
        if (AnyImpl = 0) or (HL < AnyImpl) then AnyImpl:= HL;
      end
      else if (AnyIntf = 0) or (HL < AnyIntf) then AnyIntf:= HL;
      Tgt:= 0;
      if (not FileOfUnit.TryGetValue(LowerCase(U.UnitName), Tgt)) and (not U.UnitName.Contains('.')) then
        FileOfStem.TryGetValue(LowerCase(U.UnitName), Tgt);
      if (Tgt <= 0) or (Tgt = AFid) or not AComp.Contains(Tgt) then Continue;
      if U.Section = uusImplementation then
      begin
        if (ImplL = 0) or (HL < ImplL) then ImplL:= HL;
      end
      else if (IntfL = 0) or (HL < IntfL) then IntfL:= HL;
    end;
    Result:= ImplL;
    if Result <= 0 then Result:= IntfL;
    if Result <= 0 then Result:= AnyImpl;
    if Result <= 0 then Result:= AnyIntf;
  end;

  { The symbols another unit can SEE. Implementation-section declarations are
    excluded because they cannot be the reason a second unit uses this one --
    listing them as extraction candidates would send the reader to code that is
    already private. }
  function TargetSymbols(AFid: Int64): TDictionary<Int64, string>;
  var
    D: TDictionary<Int64, string>;
    S: TSymbol;
  begin
    if SymCache.TryGetValue(AFid, D) then Exit(D);
    D:= TDictionary<Int64, string>.Create;
    { Cached BEFORE the read so a raise cannot leak the dictionary -- the caller
      in DoLintAll wraps this whole pass and reports the failure, which is the
      honest outcome; swallowing it here would silently print a cycle whose
      symbol list is empty for a reason nobody could see. }
    SymCache.AddOrSetValue(AFid, D);
    for S in AStore.FindSymbolsByFile(AStore.GetFilePath(AFid)) do
      if (S.Name <> '') and not SameText(S.Section, 'implementation') then
        D.AddOrSetValue(S.Id, S.Name);
    Result:= D;
  end;

  { ONE LINE PER EDGE OF THE CYCLE: who depends on whom, through which section,
    and exactly which declarations cross. The interface edges are the ones that
    hold the cycle together, so they are the ones worth extracting from. }
  function CouplingLines(const AComp: TList<Int64>): TArray<string>;
  const
    MAX_NAMES = 12; { a coupling wider than this is a design answer, not a list }
  var
    Ai, Bi: Integer               ;
    A, B  : Int64                 ;
    K, Nm : string                ;
    Names : string                ;
    Lst   : TList<Int64>          ;
    Tgt   : TDictionary<Int64, string>;
    Seen  : TStringList           ;
    R     : TReference            ;
    Shown : Integer               ;
    AnyIntf: Boolean              ;
  begin
    Result := nil;
    AnyIntf:= False;
    for Ai:= 0 to AComp.Count - 1 do
    begin
      var ReadA: Boolean:= False;
      var RefsOfA: TArray<TReference>:= nil; { one read of the file for all its edges in the cycle }
      for Bi:= 0 to AComp.Count - 1 do
      begin
        if Ai = Bi then Continue;
        A:= AComp[Ai];
        B:= AComp[Bi];
        if not Adj.TryGetValue(A, Lst) then Continue;
        if Lst.IndexOf(B) < 0 then Continue; { not an edge of this cycle }

        K  := IntToStr(A) + '|' + IntToStr(B);
        Tgt:= TargetSymbols(B);
        Seen:= TStringList.Create;
        try
          Seen.CaseSensitive:= False;
          Seen.Duplicates   := dupIgnore;
          Seen.Sorted       := True;
          if not ReadA then RefsOfA:= AStore.GetReferencesFromFile(A);
          ReadA:= True;
          for R in RefsOfA do
            if Tgt.TryGetValue(R.SymbolId, Nm) then Seen.Add(Nm);

          Shown:= Seen.Count;
          if Shown > MAX_NAMES then Shown:= MAX_NAMES;
          Names:= '';
          for var Ni: Integer:= 0 to Shown - 1 do
          begin
            if Names <> '' then Names:= Names + ', ';  // dl:ok concat-in-loop@f891 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
            Names:= Names + Seen[Ni];  // dl:ok concat-in-loop@b730 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          end;
          if Seen.Count > Shown then
            Names:= Names + Format(', ... and %d more', [Seen.Count - Shown]);
          { SAY SO rather than printing an empty list: an edge with no resolved
            names is a real answer (a .dfm-only or unresolved coupling), and a
            blank would read as "nothing to move". }
          if Names = '' then
            Names:= '(no resolved symbol reference -- .dfm-only or an unresolved name)';

          if EdgeHasIntf.ContainsKey(K) then AnyIntf:= True;
          Result:= Result + [Format('      %s -> %s  [%s uses]%s  needs: %s',
            [UnitNameOr(A), UnitNameOr(B),
             (if EdgeHasIntf.ContainsKey(K) then 'interface' else 'implementation'),
             (if EdgeHasIntf.ContainsKey(K) then '  <-- BREAK HERE' else ''),
             Names])];
        finally
          Seen.Free;
        end;
      end;
    end;

    { THE ADVICE HAS TO MATCH THE EDGES JUST PRINTED. A first version of this
      closed every cycle with "remove one INTERFACE edge" and was immediately
      wrong on the real corpus: both ORM3 cycles turn out to be entirely
      implementation-section, so there was no interface edge to remove and the
      reader was being sent to look for one that does not exist. }
    if Length(Result) = 0 then Exit;
    if AnyIntf then
      Result:= Result + ['      => break it at an edge marked BREAK HERE: move those declarations into a',
                         '         new unit that both sides use. That is the only edge forcing the cycle.']
    else
      Result:= Result + ['      => every edge is implementation-section, so this COMPILES and is a coupling',
                         '         smell only. To decouple, move the declarations listed above into a shared',
                         '         unit; there is no interface edge here that must go.'];
  end;

  procedure StrongConnect(V: Int64);  // dl:ok deep-nesting@64d6, cognitive-complexity@f4b1 -- REVIEWED 2026-12-26 SELFLZ29: grown to cognitive-complexity 85, the reason stands; SLZ-S05: measured 79 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    W  : Int64;
    Lst: TList<Int64>;
    Idx: Integer;
  begin
    Index.AddOrSetValue(V, Counter);
    LowLink.AddOrSetValue(V, Counter);
    Inc(Counter);
    Stack.Add(V);
    OnStack.AddOrSetValue(V, True);
    if Adj.TryGetValue(V, Lst) then
      for W in Lst do
      begin
        if not Index.ContainsKey(W) then
        begin
          StrongConnect(W);
          if LowLink[W] < LowLink[V] then LowLink[V]:= LowLink[W];
        end
        else if (OnStack.ContainsKey(W) and OnStack[W]) and (Index[W] < LowLink[V]) then LowLink[V]:= Index[W];
      end;
    { Root of an SCC -> pop it off the stack. }
    if LowLink[V] = Index[V] then
    begin
      var Comp: TList<Int64>:= TList<Int64>.Create;
      try
        repeat
          W:= Stack.Last;
          Stack.Delete(Stack.Count - 1);
          OnStack[W]:= False;
          Comp.Add(W);
        until W = V;
        if Comp.Count >= 2 then
        begin
          { Deterministic output regardless of traversal order: sort member names
            alphabetically; anchor the finding at the alphabetically-first unit. }
          var Sorted: TStringList:= TStringList.Create;
          try
            Sorted.CaseSensitive:= False;
            Sorted.Duplicates:= dupIgnore;
            Sorted.Sorted:= True;
            for Idx:= 0 to Comp.Count - 1 do
            begin
              var Nm0: string;
              if UnitName.TryGetValue(Comp[Idx], Nm0) then Sorted.Add(Nm0);
            end;
            var Names: string:= '';
            for Idx:= 0 to Min(Sorted.Count, CCycleNameCap) - 1 do
            begin
              if Names <> '' then Names:= Names + ' -> ';  // dl:ok concat-in-loop@89cd -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
              Names:= Names + Sorted[Idx];  // dl:ok concat-in-loop@8a2a -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
            end;
            if Sorted.Count > CCycleNameCap then
              Names:= Names + Format(' -> ... and %d more', [Sorted.Count - CCycleNameCap]);
          { Anchor at the alphabetically-first unit's fid. }
          var Anchor: Int64:= Comp.Last;
          if Sorted.Count > 0 then
          begin
            var FirstName: string:= Sorted[0];
            var Af: Int64;
            if FileOfUnit.TryGetValue(LowerCase(FirstName), Af) then Anchor:= Af;
          end;
          var F: TLintFinding:= Default(TLintFinding);
          F.RuleId  := 'circular-uses';
          F.Severity:= 'warning';
          { THE ADVICE MUST MATCH WHAT THE CYCLE ACTUALLY IS.
            A pure interface-section cycle does not compile, so a cycle in a
            building project ALREADY routes through an implementation-section
            uses. Telling its author to "move a use to the implementation
            section" is telling them to do the thing they have already done --
            `DRagLint.Doc.Harvest` did exactly that, with a comment explaining
            why, and was then advised to do it again. Only the extraction remedy
            is left in that case.

            The other branch is kept rather than assumed unreachable: a cycle can
            be reported over a set of units that is not currently compiling, or
            where the implementation edge is outside the component. }
          var HasImplEdge: Boolean:= False;
          for var Ai: Integer:= 0 to Comp.Count - 1 do
            for var Bi: Integer:= 0 to Comp.Count - 1 do
              if Ai <> Bi then
              begin
                var K: string:= IntToStr(Comp[Ai]) + '|' + IntToStr(Comp[Bi]);
                if EdgeHasImpl.ContainsKey(K) then HasImplEdge:= True;
              end;
          if HasImplEdge then
            F.Message := Format('Circular unit dependency among %d units: %s -- it already routes through an implementation-section uses, so it compiles; this is a coupling smell, not a build error. Extract the shared code into a new unit (moving another use to the implementation section will NOT break this cycle)', [Comp.Count, Names])
              + CycleFixPointer('', LowerCase(ChangeFileExt(ExtractFileName(AStore.GetFilePath(Anchor)), '')))
          else
            F.Message := Format('Circular unit dependency among %d units: %s -- break the cycle (extract shared code or move a use to the implementation section)', [Comp.Count, Names])
              + CycleFixPointer('', LowerCase(ChangeFileExt(ExtractFileName(AStore.GetFilePath(Anchor)), '')));
          F.FilePath:= AStore.GetFilePath(Anchor);
          { H2: on the anchor unit's intra-cycle uses entry -- the SAME line `lint
            <anchor unit>` reports, so one dl:ok there reviews the cycle in both
            scopes. The unit header only when the unit has no line-bearing uses. }
          var Ln: Integer:= CycleUsesLine(Anchor, Comp);
          if Ln <= 0 then
            if not UnitLine.TryGetValue(Anchor, Ln) then
              Ln:= 1;
          F.StartLine:= Ln;
          F.StartCol:= 1;
          F.EndLine:= Ln;
          F.EndCol:= 1;
          var CC: TCycleCoupling;
          CC.Finding:= F;
          CC.Detail := CouplingLines(Comp);
          CC.MemberPaths:= nil;
          CC.MemberNames:= nil;
          CC.MemberLines:= nil;
          CC.HasIntfEdge:= False;
          for var Ci: Integer:= 0 to Comp.Count - 1 do
            for var Cj: Integer:= 0 to Comp.Count - 1 do
              if (Ci <> Cj) and EdgeHasIntf.ContainsKey(IntToStr(Comp[Ci]) + '|' + IntToStr(Comp[Cj])) then
                CC.HasIntfEdge:= True;
          for var LItem in Sorted do
          begin
            var Mf: Int64;
            if not FileOfUnit.TryGetValue(LowerCase(LItem), Mf) then Continue;
            var Ml: Integer;
            if not UnitLine.TryGetValue(Mf, Ml) then
              Ml:= 1;
            CC.MemberPaths:= CC.MemberPaths + [AStore.GetFilePath(Mf)];
            CC.MemberNames:= CC.MemberNames + [LItem];
            CC.MemberLines:= CC.MemberLines + [Ml];
          end;
          Findings.Add(CC);
          finally
            Sorted.Free;
          end;
        end;
      finally
        Comp.Free;
      end;
    end;
  end;

  { A3-b: FileOfStem maps each dotted unit's last segment to the unit a bare uses name of that
    spelling binds to under the project's unit scopes (BareUsesBinding); no entry = external. }
  procedure MapBareNames;
  begin
    var Units:= FileOfUnit;
    var IsUnit: TProjectUnitTest:=
      function(const pUnitLower: string): Boolean
      begin
        Result:= Units.ContainsKey(pUnitLower);
      end;
    var Scopes:= ProjectUnitScopes(AStore);
    for var Nm in FileOfUnit.Keys do
    begin
      var Last:= Copy(Nm, LastDelimiter('.', Nm) + 1, MaxInt);
      var Tgt: Int64;
      if (Last = Nm) or FileOfStem.ContainsKey(Last) then Continue;
      if FileOfUnit.TryGetValue(BareUsesBinding(Last, Scopes, IsUnit), Tgt) then FileOfStem.Add(Last, Tgt);
    end;
  end;

var
  Fid : Int64          ;
  Sym : TSymbol        ;
  U   : TUnitUse       ;
  Path: string         ;
begin
  Result:= nil;
  if AStore = nil then Exit;
  Findings  := TList<TCycleCoupling>.Create;
  SymCache  := TDictionary<Int64, TDictionary<Int64, string>>.Create;
  UnitName  := TDictionary<Int64, string>.Create;
  FileOfUnit:= TDictionary<string, Int64>.Create;
  FileOfStem:= TDictionary<string, Int64>.Create;
  UnitLine  := TDictionary<Int64, Integer>.Create;
  Adj       := TDictionary<Int64, TList<Int64>>.Create;
  EdgeHasImpl:= TDictionary<string, Boolean>.Create;
  EdgeHasIntf:= TDictionary<string, Boolean>.Create;
  Index     := TDictionary<Int64, Integer>.Create;
  LowLink   := TDictionary<Int64, Integer>.Create;
  OnStack   := TDictionary<Int64, Boolean>.Create;
  Stack     := TList<Int64>.Create;
  try
    { 1) map every indexed unit's fid <-> name (full + stem). }
    for Fid in AStore.GetAllFileIds do
    begin
      Path:= AStore.GetFilePath(Fid);
      for Sym in AStore.FindSymbolsByFile(Path) do
        if Sym.Kind = skUnit then
        begin
          var Nm: string:= Sym.QualifiedName;
          if Nm = '' then Nm:= Sym.Name;
          if Nm = '' then Break;
          UnitName.AddOrSetValue(Fid, Nm);
          UnitLine.AddOrSetValue(Fid, Sym.StartLine);
          FileOfUnit.AddOrSetValue(LowerCase(Nm), Fid);
          Break;
        end;
    end;
    { A3-b: a bare name binds as dcc binds it, as in the cycles graph (BareUsesBinding):
      `uses DockForm` reaches DragLint.Plugin.DockForm only through a unit scope. }
    MapBareNames;
    { 2) build the directed uses-graph among indexed units only. }
    for Fid in UnitName.Keys do
    begin
      var Lst: TList<Int64>:= TList<Int64>.Create;
      Adj.Add(Fid, Lst);
      for U in AStore.GetUnitUsesForFile(Fid) do
      begin
        var Tgt: Int64:= 0;
        if not FileOfUnit.TryGetValue(LowerCase(U.UnitName), Tgt) then
        begin
          { STEM FALLBACK ONLY FOR AN UNQUALIFIED NAME. The stem map exists so
            that `uses SQLite` resolves to `Proj.Storage.SQLite` through the
            project's unit-scope names. A DOTTED name that is not indexed is a
            fully-qualified LIBRARY unit and must resolve to nothing: until
            2026-09-15 `FireDAC.Phys.SQLite` fell through to stem `sqlite` and
            became an edge to `DRagLint.Storage.SQLite`, reporting a phantom
            2-unit cycle on every unit that opens a FireDAC connection.
            run_circular_uses_message.ps1 pins both halves. }
          if not U.UnitName.Contains('.') then
            FileOfStem.TryGetValue(LowerCase(U.UnitName), Tgt);
        end;
        if (Tgt > 0) and (Tgt <> Fid) and (not Lst.Contains(Tgt)) then Lst.Add(Tgt);
        { Remember WHICH SECTION each edge came from, so the finding can tell the
          reader something they can act on. An edge is recorded as
          implementation-only when the unit appears in the implementation uses and
          NOT in the interface uses -- a unit listed in both still couples through
          its interface, so it is not evidence that the cycle has already been
          relaxed. }
        if Tgt > 0 then
        begin
          var EKey: string:= IntToStr(Fid) + '|' + IntToStr(Tgt);
          if U.Section = uusImplementation then
          begin
            if not EdgeHasIntf.ContainsKey(EKey) then EdgeHasImpl.AddOrSetValue(EKey, True);
          end
          else if U.Section = uusInterface then
          begin
            EdgeHasIntf.AddOrSetValue(EKey, True);
            EdgeHasImpl.Remove(EKey);
          end;
        end;
      end;
    end;
    { 3) Tarjan SCC over all nodes. }
    Counter:= 0;
    for Fid in UnitName.Keys do
      if not Index.ContainsKey(Fid) then StrongConnect(Fid);
    Result:= Findings.ToArray;
  finally
    for var L in Adj.Values do L.Free;
    Adj.Free;
    EdgeHasImpl.Free;
    EdgeHasIntf.Free;
    Stack.Free;
    OnStack.Free;
    LowLink.Free;
    Index.Free;
    UnitLine.Free;
    FileOfStem.Free;
    FileOfUnit.Free;
    UnitName.Free;
    for var SD in SymCache.Values do SD.Free;
    SymCache.Free;
    Findings.Free;
  end;
end; // function

{ The finding-only view. A projection, never a second implementation: two SCC
  passes that could disagree is exactly the kind of divergence the report's
  "both surfaces reconcile by construction" comment exists to prevent. }
function CollectCircularUses(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  CC: TCycleCoupling;
begin
  Result:= nil;
  for CC in CollectCircularUsesDetailed(AStore) do Result:= Result + [CC.Finding];
end;

{ NR-C1 (BACKLOG-TRIAGE-2026-09-28): the PER-UNIT view of circular-uses. That
  rule reports ONE finding per cycle, anchored at its alphabetically-first unit,
  so `lint <any other member>` -- the view an editor shows for the file open --
  says nothing about the cycle the unit is in. This emits one info finding per
  MEMBER, on its `unit` line, naming the group and pointing at the playbook
  (`cycles --plan`, which a model has followed end to end: CYC-2/CYC-4).
  A projection of the same Tarjan pass, never a second one, so the two rules
  cannot disagree about which units cycle. OFF by default until its corpus
  count is audited. Guarded by tests\autotest\run_cycle_participant_unit.ps1. }
function CollectCycleParticipants(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  CC   : TCycleCoupling;
  I    : Integer;
  F    : TLintFinding;
  Names: string;
begin
  Result:= nil;
  for CC in CollectCircularUsesDetailed(AStore) do
  begin
    Names:= string.Join(', ', CC.MemberNames);
    for I:= 0 to High(CC.MemberPaths) do
    begin
      F:= Default(TLintFinding);
      F.RuleId   := 'cycle-participant-unit';
      F.Severity := 'info';
      F.FilePath := CC.MemberPaths[I];
      F.StartLine:= CC.MemberLines[I];
      F.StartCol := 1;
      F.EndLine  := CC.MemberLines[I];
      F.EndCol   := 1;
      F.Message  := Format('Unit %s is one of %d units in a circular unit dependency (%s), %s -- ' +
        '`drag-lint cycles --plan` prints the step-by-step refactoring',
        [CC.MemberNames[I], Length(CC.MemberPaths), Names,
         (if CC.HasIntfEdge then 'with INTERFACE coupling' else 'implementation-only (legal, lower impact)')]);
      Result:= Result + [F];
    end;
  end;
end;

{ cycle-edge-in-include (152c lane INCR): the circular-uses groups, projected onto the
  include-aware reader. The SAME Tarjan pass as circular-uses (CollectCircularUsesDetailed),
  never a second one, so the two rules cannot disagree about which units cycle. }
function CollectCycleEdgeInIncludeRule(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  CC    : TCycleCoupling;
  Groups: TArray<TIncludeCycleGroup>;
  G     : TIncludeCycleGroup;
begin
  Result:= nil;
  if (AStore = nil) or not AStore.HasFileFacts then Exit;
  Groups:= nil;
  for CC in CollectCircularUsesDetailed(AStore) do
  begin
    G.Paths:= CC.MemberPaths;
    G.Names:= CC.MemberNames;
    Groups := Groups + [G];
  end;
  Result:= CollectCycleEdgeInInclude(AStore, Groups);
end;

{ True for a unit that exists to pull others into the program: it names nothing and declares nothing itself (a list of all
  units of a library, or a unit whose code this build leaves out), or Lazarus wrote it for a package. Every unit it lists
  would read as unused. }
function OnlyCollectsUnits(const AStore: ISymbolStore; AFileId: Int64; const AUses: TArray<TUnitUse>): Boolean;
begin
  for var U: TUnitUse in AUses do
    if SameText(U.UnitName, 'LazarusPackageIntf') then Exit(True);
  if Length(AStore.GetReferencesFromFile(AFileId)) > 0 then Exit(False);
  for var S: TSymbol in AStore.FindSymbolsByFile(AStore.GetFilePath(AFileId)) do
    if S.Kind <> skUnit then Exit(False);
  Result:= True;
end;

{ duplicate-unit-on-search-path (clippy-parity L11). Two indexed .pas files that
  share a unit stem (case-insensitive) are both on the search path: the compiler
  takes the first it finds and silently ignores the other.

  Q6, MEASURED 2026-10-27: index membership does NOT evict the second file. The
  compile closure dedupes by full path only (TProjectClosure EnqueueFile), a
  directory index admits both, and FindUnitFile's first-file-wins only decides
  which file a `uses` clause resolves to. So the DB really holds both rows and
  this pass can see the collision by grouping file paths on their stem.
  2.13: when SAME_FOLDERS names or more lie in the same folders, those folders are copies of each other: one finding for all.
  One finding per name (2.11: it was one per file), at the first file, naming the others; dotted unit names
  keep their dots (Vcl.Forms is one stem). In the index of a folder, copies that each lie beside a program of their own
  (the Unit1 of every demo) are no conflict (2.11). Guarded by
  tests\autotest\run_duplicate_unit_on_search_path.ps1. }
function CollectDuplicateUnits(const AStore: ISymbolStore): TArray<TLintFinding>;
const
  SAME_FOLDERS = 3; { this many names in the same folders are one fact: a folder and its copy }

  { The folders of a list of files, as the key of the pair. Sorted by themselves: the letter case of a file name decides which path is
    the first (Source\Abc.pas is in front of Source\Old\Abc.pas, Source\abd.pas is behind it), and one pair of folders was two findings. }
  function FoldersOf(const APaths: TList<string>): string;
  begin
    var Folders: TArray<string>:= nil;
    for var P: string in APaths do Folders:= Folders + [LowerCase(ExtractFilePath(P))];
    TArray.Sort<string>(Folders);
    Result:= string.Join('|', Folders);
  end;

  { every folder of the list holds a program file: each copy is compiled by its own program }
  function EachIsOfItsOwnProgram(const APaths: TList<string>): Boolean;
  begin
    for var P: string in APaths do
    try
      if Length(TDirectory.GetFiles(ExtractFilePath(P), '*.dpr')) = 0 then Exit(False);
    except
      on EInOutError do Exit(False); { a folder that cannot be listed proves nothing }
    end;
    Result:= True;
  end;

var
  Groups: TObjectDictionary<string, TList<string>>;
  Paths : TList<string>;
  Pair  : TPair<string, TList<string>>;
  FileId: Int64;
  Path  : string;
  Stem  : string;
  Other : TList<string>;
  P     : string;
  F     : TLintFinding;
  Copies: TObjectDictionary<string, TStringList>; { folders -> the first files of the names that lie in just these folders }
  Same  : TStringList;
begin
  Result:= nil;
  Groups:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  Copies:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  var OfFolder: Boolean:= IndexRecordedProject(AStore.DbPath) = ''; { an index of a project holds what one program compiles }
  try
    for FileId in AStore.GetAllFileIds do
    begin
      Path:= AStore.GetFilePath(FileId);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      Stem:= LowerCase(ChangeFileExt(ExtractFileName(Path), ''));
      if not Groups.TryGetValue(Stem, Paths) then
      begin
        Paths:= TList<string>.Create;
        Groups.Add(Stem, Paths);
      end;
      if not Paths.Contains(Path) then Paths.Add(Path);
    end;
    for Pair in Groups do
    begin
      if (Pair.Value.Count < 2) or (OfFolder and EachIsOfItsOwnProgram(Pair.Value)) then Continue;
      Pair.Value.Sort;
      if not Copies.TryGetValue(FoldersOf(Pair.Value), Same) then
      begin
        Same:= TStringList.Create;
        Copies.Add(FoldersOf(Pair.Value), Same);
      end;
      Same.Add(Pair.Value[0]);
    end;
    for Pair in Groups do
    begin
      if (Pair.Value.Count < 2) or not Copies.TryGetValue(FoldersOf(Pair.Value), Same) then Continue;
      P:= Pair.Value[0];
      if Same.IndexOf(P) < 0 then Continue;
      if Same.Count >= SAME_FOLDERS then
      begin
        Same.Sort;
        if Same[0] <> P then Continue;
      end;
      begin
        Other:= TList<string>.Create;
        try
          for Path in Pair.Value do
            if Path <> P then Other.Add(Path);
          F:= Default(TLintFinding);
          F.RuleId   := 'duplicate-unit-on-search-path';
          F.Severity := 'warning';
          F.FilePath := P;
          F.StartLine:= 1;
          F.StartCol := 1;
          F.EndLine  := 1;
          F.EndCol   := 1;
          F.Message  := Format('Unit %s also exists as %s -- the files have the same unit name; the compiler uses the one it finds first on the search path',
            [ChangeFileExt(ExtractFileName(P), ''), FewNames(Other.ToArray)]);
          if Same.Count >= SAME_FOLDERS then
          begin
            var More: TArray<string>:= nil;
            for var I: Integer:= 1 to Same.Count - 1 do More:= More + [ChangeFileExt(ExtractFileName(Same[I]), '')];
            F.Message:= F.Message + Format('. The same holds for %d more units of these folders (%s): one folder looks like a copy of the other; '
              + 'keep one of them on the search path', [Length(More), FewNames(More)]);
          end;
          Result:= Result + [F];
        finally
          Other.Free;
        end;
      end;
    end;
  finally
    Copies.Free;
    Groups.Free;
  end;
end;


{ Shared by the two uses-edge rules below (global-only-uses-edge and
  uses-global-census). Hoisted out of the first one when the second arrived:
  two copies of "which uses line is this edge" would be two places to get the
  dotted-name fallback wrong, and the anchor is the whole point of both
  findings -- it is the line the reader deletes or acknowledges. }

{ The unit's own declared name ('uStyles'), falling back to the file stem when
  the unit symbol is missing -- a .dpr has no unit symbol and DOES appear as a
  reader (Micronite2027.dpr -> BASICS.PAS is one of the measured pairs). }
function ProjUnitNameOf(const AStore: ISymbolStore; const APath: string): string;
var
  S: TSymbol;
begin
  for S in AStore.FindSymbolsByFile(APath) do
    if S.Kind = skUnit then
    begin
      Result:= S.QualifiedName;
      if Result = '' then Result:= S.Name;
      if Result <> '' then Exit;
    end;
  Result:= TPath.GetFileNameWithoutExtension(APath);
end;

{ Anchor the finding at the `uses` entry that names the declaring unit, not at
  line 1 of the reader. The edge IS that line -- it is what the reader deletes
  when they act on the advice, and where the census acknowledgement goes -- so
  pointing anywhere else makes the finding harder to act on than the grep it
  replaces. Falls back to 1:1. }
procedure ProjAnchorAtUsesIn(const AUses: TArray<TUnitUse>; const ADeclUnit: string;
                             out ALine, ACol: Integer);
var
  U   : TUnitUse;
  Stem: string  ;
begin
  ALine:= 1;
  ACol:= 1;
  Stem:= LowerCase(ADeclUnit);
  if LastDelimiter('.', Stem) > 0 then
    Stem:= Copy(Stem, LastDelimiter('.', Stem) + 1, MaxInt);
  for U in AUses do
  begin
    var N: string:= LowerCase(U.UnitName);
    if LastDelimiter('.', N) > 0 then N:= Copy(N, LastDelimiter('.', N) + 1, MaxInt);
    if N = Stem then
    begin
      { N-06: include rows anchor at the directive }
      ALine:= U.HostLine;
      ACol := U.HostCol;
      Exit;
    end;
  end;
end;

{ The one-shot form. A caller that anchors MANY edges into the same reader
  should fetch the entries once and call ProjAnchorAtUsesIn instead -- the
  census does, because one query per edge measured 0.45 s of its own runtime on
  the 158-edge client index. }
procedure ProjAnchorAtUses(const AStore: ISymbolStore; const AReaderFid: Int64;
                           const ADeclUnit: string; var ALine, ACol: Integer);
begin
  ProjAnchorAtUsesIn(AStore.GetUnitUsesForFile(AReaderFid), ADeclUnit, ALine, ACol);
end;

{ SQLite's GROUP_CONCAT gives NO ordering guarantee, so the names arrive in
  whatever order the aggregate happened to visit. Rendering that straight into
  the message makes the same finding differ between runs, which turns a report
  diff into noise and a golden file into a coin flip. }
function ProjSortedNames(const ACsv: string): string;
var
  SL: TStringList;
begin
  SL:= TStringList.Create;
  try
    SL.CaseSensitive:= False;
    SL.Delimiter    := ',';
    SL.StrictDelimiter:= True;
    SL.DelimitedText:= ACsv;
    SL.Sort;
    Result:= '';
    for var I: Integer:= 0 to SL.Count - 1 do
    begin
      if Trim(SL[I]) = '' then Continue;
      if Result <> '' then Result:= Result + ', ';  // dl:ok concat-in-loop@788e -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
      Result:= Result + Trim(SL[I]);  // dl:ok concat-in-loop@76fc -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    end;
  finally
    SL.Free;
  end;
end;

type
  { How a datamodule member is classified for the global-only-uses-edge DFM
    demotion (owner ruling 2026-08-30). Decided by ANCESTRY, never by a list of
    member names -- the owner's words: "Objects like TFDQuery should be traced
    down to TDataSet or TDataSource, etc to verify what they are. Sometimes
    there might be non-obvious classes."

    mcUnresolved is treated exactly like mcBehavioural everywhere, and that is
    the whole point of keeping it a separate value: the demotion is a BLESSING
    ("this design-time link is legitimate"), and a blessing needs positive
    evidence. Softening advice on a type we could not even find would be
    manufacturing confidence out of absence. The two failure directions are not
    symmetric -- wrongly NOT demoting leaves a true finding whose note is merely
    missing, while wrongly demoting tells the reader a data coupling is fine. It
    also makes a degraded run safe: no library store, or a stale one, yields
    FEWER demotions rather than wrong ones. }
  TMemberClass = (mcResource, mcBehavioural, mcUnresolved);

  { Everything the demotion needs to know about ONE declaring unit's .dfm,
    computed once per declaring unit because the measured shape is many readers
    of one declarer (24 of 37 pairs, twelve of them uStyles). }
  TDeclDfm = record
    Root       : string ; // root object name  -- 'dmStyles'
    RootClass  : string ; // root class name   -- 'TdmStyles'
    RootClassId: Int64  ; // 0 when that class is not declared in the .pas
    ModuleOK   : Boolean; // the root class declares NO non-resource FIELD
    BadFields  : string ; // up to 5 offending 'name (Type)', for the message
  end;

/// <summary>Counts how many of a used unit's globals and consts the reading
/// unit actually draws, so a strongly coupled pair can be seen and
/// acknowledged.</summary>
/// <param name="AStore">An open, migrated symbol store; nil yields no findings.</param>
/// <returns>'uses-global-census' findings -- one per weighed uses edge, plus one
/// per STALE acknowledgement comment; empty if none.</returns>
/// <remarks>
/// Owner request 2026-08-30, verbatim: "Can we give an info message on each
/// mentioning: N variables and M consts from unit uAAA. This can be suppressed,
/// say in uses by a comment `//dl: uAAA: ignore-global-count`. Such a comment
/// would show that uAAA is strongly coupled with this unit and must go together
/// when separated for a test."
///
/// WHAT IS REPORTED (owner 2026-12-28): an edge over which a variable is drawn, always; an edge over which constants are drawn
/// only when the reader takes no type, routine or enumeration value of that unit.
///
/// SEPARATE FROM global-only-uses-edge ON PURPOSE. That rule asks whether an
/// edge can be DELETED and carries machinery this one must not inherit -- the
/// DFM demotion, the relocate-or-inject advice, the no-other-links claim. This
/// one asks how HEAVY the edge is, and is structurally safer for it: the
/// ambiguity mitigation that gives the sibling its false positives can only
/// UNDER-count here, because the census makes no only-link claim.
///
/// REFERENCED names, not everything the target exports. What a unit exports is
/// a property of that unit alone -- the same number on every edge into it -- so
/// it cannot rank edges or justify acknowledging one over another, which is the
/// owner's stated purpose. Every name in the message is one the reader can grep
/// for in their own file.
///
/// THE ACKNOWLEDGEMENT NAMES THE UNIT, and that is load-bearing rather than
/// decorative. A plain line-bound `dl:ok` on `uses uP1, uP2, uP3;` would
/// suppress all three edges with one marker; the unit name makes the record
/// specific, and it is also the owner's own sketch. Grammar:
///     // dl:census-ok &lt;unit&gt;[, &lt;unit&gt;...] [-- reason]
/// Placement: trailing on a uses-entry line naming that unit, or alone on the
/// line immediately above it. Nothing else suppresses -- a free-floating
/// comment elsewhere in the file can only be reported stale.
///
/// A STALE ACKNOWLEDGEMENT IS A FINDING OF ITS OWN, under this same rule id.
/// Naming a unit that is not in the uses clause, or one this file draws nothing
/// from, is exactly the documentation drift the docs-sync guard exists to
/// prevent, one level down -- and an acknowledgement nobody re-checks is worse
/// than none, because it reads as a decision that was made on purpose.
///
/// KNOWN LIMIT, stated rather than left to be discovered: stale comments are
/// found only in files that have at least one census edge. Scanning every file
/// in the project for a tag would cost a whole-corpus text pass for a rule that
/// is off by default, and a file with no census edge at all is the one place a
/// stale acknowledgement does no harm.
///
/// KNOWN UNDER-COUNT: docs\INBOX-refs-missing-inside-with-and-external.md
/// depresses both counts (`with A, B do` drops entities after the first, and
/// the `external &lt;libexpr&gt;` position is unwalked). Biased low, which for an
/// info census is tolerable; the extractor-side fix belongs to that note.
///
/// Measured 2026-08-30: 37 edges on ORM3 server, 158 on client, 24 on this
/// repo; heaviest is VARINSP -> BASICS at 7 vars + 39 consts, and 117 of the
/// 158 client edges carry only one or two names. Full refs scan (1.26 s on the
/// 144 MB index), so it is gated on OptedIn as well as WantRule.
/// Never raises. See ISymbolStore.FindUsesGlobalCensus.
/// </remarks>
function CollectUsesGlobalCensus(const AStore: ISymbolStore): TArray<TLintFinding>;  // dl:ok cyclomatic-complexity@cf2d -- SLZ-S05: measured 35 (max 30); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
const
  CTag      = 'dl:census-ok';
  { The owner's spelling, 2026-08-31: `// dl:unit <unit> accepted`, which reads
    better sitting in a uses clause and is what the message now advertises. BOTH
    are accepted and always will be -- an acknowledgement someone has already
    written must not stop working because the wording improved. }
  CTagUnit  = 'dl:unit';
  CNameCap  = 12; { the heaviest measured edge carries 46 -- a 46-name line is noise }
var
  Findings : TList<TLintFinding>;
  Edges    : TArray<TUsesCensusEdge>;
  AckOf    : TDictionary<string, Boolean>;  { '<fid>|<stem>' -> placed acknowledgement }
  CensusOf : TDictionary<string, Boolean>;  { '<fid>|<stem>' -> this reader draws from it }
  UnitOf   : TDictionary<string, string> ;  { path -> declared unit name }
  UsesOf   : TDictionary<Int64, TArray<TUnitUse>>;  { reader fid -> its uses entries }

  { Both passes want the same entries: the acknowledgement pass to decide
    placement, the emit pass to anchor. Fetched once per reader. }
  function UsesCached(const AFid: Int64): TArray<TUnitUse>;
  begin
    if UsesOf.TryGetValue(AFid, Result) then Exit;
    Result:= AStore.GetUnitUsesForFile(AFid);
    UsesOf.AddOrSetValue(AFid, Result);
  end;

  { ProjUnitNameOf runs a per-file symbol scan, and this rule asks it THREE
    times per edge (census key, declaring unit, reading unit). Unmemoized that
    measured 4.5 s on the 158-edge ORM3 client against a 1.26 s store query --
    the rule spending most of its time re-deriving names it had already
    derived. Paths repeat heavily by construction: the heavy edges are many
    readers of a few providers. }
  function UnitNameCached(const APath: string): string;
  begin
    if UnitOf.TryGetValue(APath, Result) then Exit;
    Result:= ProjUnitNameOf(AStore, APath);
    UnitOf.AddOrSetValue(APath, Result);
  end;

  { The last dotted segment, lowercased -- 'sysutils' for 'System.SysUtils'. Both
    sides of every unit-name comparison go through this, so an acknowledgement
    written short still matches an entry written long. }
  function Stem(const AName: string): string;
  begin
    Result:= LowerCase(Trim(AName));
    if LastDelimiter('.', Result) > 0 then
      Result:= Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
  end;

  function Key(const AFid: Int64; const AUnit: string): string;
  begin
    Result:= IntToStr(AFid) + '|' + Stem(AUnit);
  end;

  { Names, sorted and capped. Returns '' when the list is empty. }
  function Rendered(const ACsv: string; out ACount: Integer): string;
  var
    SL: TStringList;
  begin
    Result:= '';
    ACount:= 0;
    SL:= TStringList.Create;
    try
      SL.CaseSensitive:= False;
      SL.Delimiter:= ',';
      SL.StrictDelimiter:= True;
      SL.DelimitedText:= ACsv;
      SL.Sort;
      for var Item in SL do
        if Trim(Item) <> '' then Inc(ACount);
      var Shown: Integer:= 0;
      for var LItem in SL do
      begin
        if Trim(LItem) = '' then Continue;
        if Shown >= CNameCap then Break;
        if Result <> '' then Result:= Result + ', ';  // dl:ok concat-in-loop@788e -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        Result:= Result + Trim(LItem);  // dl:ok concat-in-loop@5627 -- SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        Inc(Shown);
      end;
      if ACount > Shown then
        Result:= Result + Format(' and %d more', [ACount - Shown]);
    finally
      SL.Free;
    end;
  end;

var
  E        : TUsesCensusEdge;
  Fid      : Int64          ;
  ReaderIds: TList<Int64>   ;
  F        : TLintFinding   ;

  { Does a .dfm root class descend from TDataModule?

    A NAME test cannot answer this, and that was measured rather than assumed:
    the root object's stored signature is its OWN class (TfrmAssignGroups,
    TdmStyles), and 0 of 61 DFM roots on ORM3 CLIENT contain the string
    'datamodule'. Nor can SQL answer it: type_ancestors holds the DECLARED
    heritage list, not a transitive closure -- TdmStyles has exactly one row,
    TDataModule -- so a form deriving from a project base form needs a climb.
    Depth-capped at 8 like the sibling rule's Climb, which also stops the
    self-referential case rather than trusting the data not to contain one. }
  function IsDataModuleClass(const AName: string; AFileId: Int64; ADepth: Integer): Boolean;
  begin
    Result:= False;
    if (ADepth > 8) or (Trim(AName) = '') then Exit;  // dl:ok magic-literal@90d1 -- REVIEWED 2026-11-21 SLZ-S05: literal 8; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if SameText(Trim(AName), 'TDataModule') then Exit(True);
    for var Sy: TSymbol in NamedInReach(AStore, AFileId, Trim(AName)) do
    begin
      if Sy.Kind <> skClass then Continue;
      for var A: TTypeAncestor in AStore.GetTransitiveAncestors(Sy.Id) do
      begin
        if A.MatchesName('TDataModule') then Exit(True);
        { An UNRESOLVED leaf is where the project index stops and the class was
          declared elsewhere; climbing it by name is the only way across. }
        if (not A.Resolved) and IsDataModuleClass(A.Name, Sy.FileId, ADepth + 1) then Exit(True);
      end;
    end;
  end;

begin
  Result:= nil;
  if AStore = nil then Exit;
  Edges:= AStore.FindUsesGlobalCensus;
  if Length(Edges) = 0 then Exit;

  Findings := TList<TLintFinding>.Create;
  AckOf    := TDictionary<string, Boolean>.Create;
  CensusOf := TDictionary<string, Boolean>.Create;
  UnitOf   := TDictionary<string, string> .Create;
  UsesOf   := TDictionary<Int64, TArray<TUnitUse>>.Create;
  ReaderIds:= TList<Int64>.Create;
  try
    for E in Edges do
    begin
      var DPath: string:= AStore.GetFilePath(E.DeclFileId);
      if DPath <> '' then
        CensusOf.AddOrSetValue(Key(E.ReaderFileId, UnitNameCached(DPath)), True);
      if not ReaderIds.Contains(E.ReaderFileId) then ReaderIds.Add(E.ReaderFileId);
    end;

    { --- the acknowledgement pass, once per READER, not once per finding ---
      Only files that carry at least one census edge are opened; see the KNOWN
      LIMIT in the remarks. }
    for Fid in ReaderIds do
    begin
      var RPath: string:= AStore.GetFilePath(Fid);
      if (RPath = '') or (not TFile.Exists(RPath)) then Continue;
      var SL: TStringList:= TStringList.Create;
      try
        try
          TSourceFile.LoadLines(SL, RPath);
        except  // dl:ok try-except-swallowed@69ff, bare-except@69ff -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
          Continue; { unreadable source acknowledges nothing and reports nothing }
        end;
        var Lines: TArray<string>:= SL.ToStringArray;
        { A REAL marker is always in a comment, so "ignore comments" is not the
          test -- the discriminator is WHICH comment. MarkerBearingLines answers
          that across the whole file, which a per-line test cannot: an unclosed
          brace from an earlier line is invisible from inside one line. Reused
          rather than re-derived, because it was written after this exact class
          of defect reported two findings on the unit defining the syntax. }
        var Bearing: TArray<Boolean>:=
          DRagLint.Lint.ReviewMarker.TReviewMarkers.MarkerBearingLines(Lines);
        var UsesOfReader: TArray<TUnitUse>:= UsesCached(Fid);

        for var I: Integer:= 0 to Length(Lines) - 1 do
        begin
          if (I >= Length(Bearing)) or (not Bearing[I]) then Continue;
          var Tag: string := CTag;
          var P  : Integer:= Pos(LowerCase(CTag), LowerCase(Lines[I]));
          if P = 0 then
          begin
            Tag:= CTagUnit;
            P  := Pos(LowerCase(CTagUnit), LowerCase(Lines[I]));
          end;
          if P = 0 then Continue;
          var L: Integer:= I + 1;                       { 1-based source line }
          var Rest: string:= Copy(Lines[I], P + Length(Tag), MaxInt);
          var D: Integer:= Pos('--', Rest);
          if D > 0 then Rest:= Copy(Rest, 1, D - 1);     { drop the free-text reason }
          var Alone: Boolean:= StartsText('//', Trim(Lines[I]));

          var Toks: TStringList:= TStringList.Create;
          try
            Toks.Delimiter:= ',';
            Toks.StrictDelimiter:= True;
            Toks.DelimitedText:= Rest;
            for var T: Integer:= 0 to Toks.Count - 1 do
            begin
              var Named: string:= Trim(Toks[T]);
              { The tag may be followed by ':' in the owner's sketch spelling. }
              while (Named <> '') and CharInSet(Named[1], [':', ';']) do
                Named:= Trim(Copy(Named, 2, MaxInt));
              { `dl:unit UUU accepted` -- drop the trailing keyword so the name
                compares equal to the unit. Harmless for the census-ok spelling,
                which never carries it. }
              var SpPos: Integer:= LastDelimiter(' ', Named);
              if (SpPos > 0) and SameText(Trim(Copy(Named, SpPos + 1, MaxInt)), 'accepted') then
                Named:= Trim(Copy(Named, 1, SpPos - 1));
              if Named = '' then Continue;

              var InUses: Boolean:= False;
              var Placed: Boolean:= False;
              for var U: TUnitUse in UsesOfReader do
                if Stem(U.UnitName) = Stem(Named) then
                begin
                  InUses:= True;
                  { Trailing on the entry's own line, or alone on the line
                    directly above it. Anything else records the intent but does
                    not suppress -- see the remarks. }
                  if (U.HostLine = L) or ((U.HostLine = L + 1) and Alone) then { N-06: host line }
                    Placed:= True;
                end;

              if Placed then AckOf.AddOrSetValue(Key(Fid, Named), True);

              if (not InUses) or (not CensusOf.ContainsKey(Key(Fid, Named))) then
              begin
                F:= Default(TLintFinding);
                F.RuleId   := 'uses-global-census';
                F.Severity := 'info';
                F.FilePath := RPath;
                F.StartLine:= L;
                F.StartCol:= P;
                F.EndLine  := L;
                F.EndCol  := P + Length(CTag);
                var Why: string;
                if not InUses then  // dl:ok ifthen-to-if-expression@3063 -- REVIEWED 2026-11-21 SLZ-S05: the autofix declined this shape (or its result would exceed dcc 1023-char line limit); branches are kept as statements, behaviour identical
                  Why:= 'it is not in this unit''s uses clause'
                else
                  Why:= 'this unit draws no globals or consts from it';
                F.Message:= Format(
                  '%s names %s, but %s -- remove or update the acknowledgement',
                  [CTag, Named, Why]);
                Findings.Add(F);
              end;
            end;
          finally
            Toks.Free;
          end;
        end;
      finally
        SL.Free;
      end;
    end;

    { --- the census itself --- }
    for E in Edges do
    begin
      var ReaderPath: string:= AStore.GetFilePath(E.ReaderFileId);
      var DeclPath  : string:= AStore.GetFilePath(E.DeclFileId  );
      if (ReaderPath = '') or (DeclPath = '') then Continue;
      { 2.4 FPFIX24-4 P2: the census is about PROJECT units. A platform-library unit
        (System.Classes pidWin32 / pidWin64, System.SysUtils fm* constants) that
        sits in the project index is a provider nobody can consolidate or inject. }
      if IsStudioLibraryPath(DeclPath) or IsStudioLibraryPath(ReaderPath) then Continue;
      var DeclUnit  : string:= UnitNameCached(DeclPath  );
      var ReaderUnit: string:= UnitNameCached(ReaderPath);
      if AckOf.ContainsKey(Key(E.ReaderFileId, DeclUnit)) then Continue;

      { OWNER RULING 2026-08-31: a used unit that HAS a .dfm is skipped unless
        its root object is a datamodule.

        The reasoning is the owner's and it is about what the reader can DO with
        the finding. A form opened from a button cannot be injected without
        fighting RAD -- the designer, the DFM and double-click-to-add-handler
        all assume the concrete class -- so telling someone their form depends
        on another form's unit is advice they cannot act on. A datamodule
        usually CAN be resolved through a container, so it stays reportable.

        Measured before shipping: 61 DFM roots on ORM3 CLIENT, exactly 2
        datamodules, and uStyles is one of them -- so the canonical case this
        whole design was built around (26 findings, the SkipRefresh story)
        survives the exclusion while ~43 plain-form edges go quiet. An
        exclusion that removed the best case would have been the wrong rule. }
      if (E.DeclDfmRootClass <> '') and (not IsDataModuleClass(E.DeclDfmRootClass, E.DeclFileId, 0)) then
        Continue;

      { Owner 2026-12-28: a variable always; constants only when they are all that is taken from the unit. A unit that is needed for its
        types or routines anyway stays in the uses clause wherever its constants stand: 213 of 262 findings in this repository. }
      if E.TakesMore and (E.VarCount = 0) then Continue;

      var NV, NC: Integer;
      var VNames: string:= Rendered(E.VarNames  , NV);
      var CNames: string:= Rendered(if E.TakesMore then '' else E.ConstNames, NC);
      var All   : string:= VNames;
      if (All <> '') and (CNames <> '') then All:= All + ', ';
      All:= All + CNames;

      var Ln, Cl: Integer;
      ProjAnchorAtUsesIn(UsesCached(E.ReaderFileId), DeclUnit, Ln, Cl);

      F:= Default(TLintFinding);
      F.RuleId   := 'uses-global-census';
      F.Severity := 'info';
      F.FilePath := ReaderPath;
      F.StartLine:= Ln;
      F.StartCol:= Cl;
      F.EndLine  := Ln;
      F.EndCol  := Cl + Length(DeclUnit);
      { WHAT IS DRAWN, AGAINST WHAT IS THERE. The counts above say how much of
        the used unit this reader touches; the two after "that %s declares" say
        how much there is. Neither alone answers the owner's question -- 7 of 9
        is a unit that travels with you, 7 of 143 is a unit you are dragging in
        for almost nothing -- and the decision to consolidate, inject, or leave
        it alone is the reader's to make from that ratio. }
      var DfmNote: string:= '';
      if E.DeclDfmObjects > 0 then
        DfmNote:= Format(' plus %d DFM object(s)', [E.DeclDfmObjects]);
      if E.TakesMore then
        F.Message:= Format('%s references %d variable(s) of the %d that %s declares%s: %s', [ReaderUnit, NV, E.DeclVarTotal, DeclUnit, DfmNote, All])
      else
        F.Message:= Format('%s references %d variable(s) and %d const(s) of the %d and %d that %s declares%s: %s, and nothing else of it',
          [ReaderUnit, NV, NC, E.DeclVarTotal, E.DeclConstTotal, DeclUnit, DfmNote, All]);
      F.Message:= F.Message + Format(' -- acknowledge a travels-together pair with // %s %s accepted', [CTagUnit, DeclUnit]);
      Findings.Add(F);
    end;
    Result:= Findings.ToArray;
  finally
    ReaderIds.Free;
    UsesOf   .Free;
    UnitOf   .Free;
    CensusOf .Free;
    AckOf    .Free;
    Findings .Free;
  end;
end; // function

/// <summary>Flags a NAME declared at interface unit level in two or more units
/// -- const, var, type, record, class, interface, enum or routine -- so which
/// declaration compiles depends on uses order.</summary>
/// <param name="AStore">An open, migrated symbol store; nil yields no findings.</param>
/// <returns>'duplicate-global-decl' findings, one per NAME (not per site),
/// anchored at the first declaring site in (path, line) order; empty if none.</returns>
/// <remarks>
/// Requested by the owner 2026-08-30, verbatim: "Const declared in 2 different
/// units is often my mistake. I don't know why it is not a syntax error." It is
/// not an error because Delphi resolves an unqualified name through the uses
/// clause in REVERSE order, current unit first -- so adding or merely
/// REORDERING a uses entry silently changes which declaration compiles, with no
/// diagnostic at all.
///
/// REPORTED ALWAYS, NOT ONLY WHEN THE VALUES DIFFER, and that is a measurement
/// rather than a preference: all 11 real findings on ORM3 are byte-identical
/// after normalization, so a differ-only rule would ship SILENT on the exact
/// corpus that motivated the request. Two identical copies are still a hazard --
/// a uses reorder swaps which one you get, and they are identical only UNTIL
/// someone edits one of them. Differing declarations are strictly worse, so
/// they escalate the MESSAGE and not the severity.
///
/// THE COMPARISON IS NORMALIZED (lowercased, whitespace runs collapsed), and
/// that too came from the corpus: raw string comparison calls ORM3's
/// tbltdistrcount a difference on 'integer' against 'Integer'. Reporting a case
/// difference as a semantic one would teach the reader to distrust the
/// escalation, which costs more than the finding is worth.
///
/// Measured 2026-08-30: 11 findings on ORM3 server, 11 on client, 0 on this
/// repo, at 0.02 / 0.05 / 0.01 s. Symbols-only -- no refs join -- so unlike the
/// sibling global-only-uses-edge it needs no OptedIn gate and ships enabled.
///
/// BODIES (1.69 EXT-FP). A record, class, interface or enum has no signature; its members (the index's
/// child rows) and its source text are compared instead (DRagLint.Lint.DeclBody): another member row is
/// THE DECLARATIONS DIFFER, the same text is the same body, anything else (a `packed`, a variant part, a
/// directive, an unreadable source) is "not proven identical". A routine's signature is its header only, so its
/// implementation text is compared too (1.69 LINT-FP2): the same text is identical unless it names something each
/// unit declares for itself; any other text, or no body at all, is "not proven identical".
///
/// REFERENCED TYPES, ONE LEVEL DEEP (v156 RF-1, owner Q28). When the declaration TEXT
/// matches but names other declarations (THold = array of TLeaf, a record with a TLeaf
/// field), each named declaration is looked up as every site sees it -- its own file first,
/// else the units it uses -- and the declarations are compared the same way. A named type
/// that differs escalates the message to THE DECLARATIONS DIFFER; all identical keeps the
/// "identical" message; one that cannot be compared, or whose own declaration names further
/// project declarations (v160 FP-ORM3), keeps the "not proven identical" message and is named
/// in it. A name no project unit declares is a library name, the same in every unit (v161 NITS).
/// The finding is reported in every case (owner ruling 2026-09-16: same name in two units is a
/// bug whether or not it differs); only the message changes. The named declarations' own
/// references are not followed.
///
/// KNOWN CAVEAT: the finding is anchored at ONE site, so if that file is
/// excluded by exclude_paths or ownership while its twin is owned, the finding
/// vanishes with it. Accepted for v1 -- per-site findings would report the same
/// name twice.
///
/// LIBRARY TIER (owner-designed 2026-09-16, docs\INBOX-2026-09-16-duplicate-global-decl-library-tier.md).
/// A project global whose NAME is also an interface-level global of a library
/// unit that the declaring file USES is reported -- one finding per name, same
/// 'warning' severity, NO autofix. In the owner's words: `do an indexed
/// Library search for AGlob; if it returns a list of units and one of those is
/// used in the linted unit, you have a masking declaration`. The `used in the
/// linted unit` clause IS the design: without it the rule asks whether the name
/// exists anywhere in the RTL, which floods; with it, it fires only where the
/// ambiguity can actually arise, which is also the only place it bites the
/// compiler. Severity is warning and not info because, per the owner, a project
/// re-declaring a library name is `probably not masking, but a naming error`,
/// and the 3-declaration case (2+ in the project AND 1+ in the library) is a
/// distinct, stronger signal that falls out free once the join exists. No
/// autofix, deliberately: the tool does not know which declaration is meant to
/// survive -- that is the whole content of the finding -- and a numeric suffix
/// can preserve the bug while making it look deliberate.
/// Never raises. See ISymbolStore.FindDuplicateGlobalDecls / FindGlobalDeclSites.
/// </remarks>
/// <param name="AStore">The project index.</param>
/// <param name="ALibStore">The platform library index, or nil -- with nil the
/// library tier is skipped and the rule behaves exactly as before.</param>
function CollectDuplicateGlobalDecls(const AStore: ISymbolStore; const ALibStore: ISymbolStore = nil): TArray<TLintFinding>;
const
  { How many declaration sites the message enumerates before it says "and N
    more". Six fits a report line and still shows enough to act on; the real
    duplicates measured on ORM3 carry two or three sites, so the cap only ever
    engages on the pathological cases it exists for. }
  CMaxDupSitesShown = 6;
var
  Findings: TList<TLintFinding>;
  Rows    : TArray<TDuplicateDeclSite>;
  DeclSites: TArray<TDuplicateDeclSite>;  { 1.68 LINTPERF3: FindGlobalDeclSites read once for every CompareReferencedTypes (nil = not read yet) }
  SitesOf : TDictionary<string, TArray<Integer>>;  { lower-cased name -> its indexes in DeclSites }
  UsedBy  : TObjectDictionary<Int64, TDictionary<string, Boolean>>;  { file -> the units it uses, lower-cased }
  Bodies  : TDeclBodyReader;
  procedure LoadDeclSites;
  begin
    if DeclSites <> nil then Exit;
    DeclSites:= AStore.FindGlobalDeclSites;  { same rows, same order: the index does not change during the run }
    for var Si: Integer:= 0 to High(DeclSites) do
    begin
      var At: TArray<Integer>;
      var Low: string:= LowerCase(DeclSites[Si].Name);
      if not SitesOf.TryGetValue(Low, At) then At:= nil;
      SitesOf.AddOrSetValue(Low, At + [Si]);
    end;
  end;

  // The project declaration sites of AName; nil for a library (or undeclared) name.
  function SitesNamed(const AName: string): TArray<Integer>;
  begin
    if not SitesOf.TryGetValue(LowerCase(AName), Result) then Result:= nil;
  end;

  // Whether AFileId's uses clauses name the unit of file AUnitFileId (a unit's file is named after it).
  function UsesUnitOf(AFileId, AUnitFileId: Int64): Boolean;
  var
    Names: TDictionary<string, Boolean>;
  begin
    if not UsedBy.TryGetValue(AFileId, Names) then
    begin
      Names:= TDictionary<string, Boolean>.Create;
      UsedBy.Add(AFileId, Names);
      for var U in AStore.GetUnitUsesForFile(AFileId) do Names.AddOrSetValue(LowerCase(Trim(U.UnitName)), True);
    end;
    Result:= Names.ContainsKey(LowerCase(TPath.GetFileNameWithoutExtension(AStore.GetFilePath(AUnitFileId))));
  end;

  // Two declarations by signature or, for the kinds that carry none, by body.
  function CompareSites(const A, B: TDuplicateDeclSite): TBodyCompare;
  begin
    if (A.FileId = B.FileId) and (A.StartLine = B.StartLine) then Exit(bcSame);
    if TDeclBodyReader.HasBody(A.Kind) and TDeclBodyReader.HasBody(B.Kind) then
      Exit(if SameText(A.Kind, B.Kind) then TDeclBodyReader.Compare(Bodies.BodyOf(A), Bodies.BodyOf(B)) else bcDiffer);
    if TDeclBodyReader.IsRoutine(A.Kind) and TDeclBodyReader.IsRoutine(B.Kind) then
      Exit(if NormSig(A.Signature) = NormSig(B.Signature) then TDeclBodyReader.Compare(Bodies.BodyOf(A), Bodies.BodyOf(B)) else bcDiffer);
    if (Trim(A.Signature) = '') and (Trim(B.Signature) = '') then Exit(bcUnproven);
    Result:= if NormSig(A.Signature) = NormSig(B.Signature) then bcSame else bcDiffer;
  end;

  // The names the declaration at a site references.
  function RefsOfSite(const ASite: TDuplicateDeclSite): TArray<string>;
  begin
    var Names: string:= if TDeclBodyReader.HasBody(ASite.Kind) then Bodies.BodyOf(ASite).Refs else ReferencedNames(ASite.Signature);
    Result:= Names.Split([', '], TStringSplitOptions.ExcludeEmpty);
  end;

  { The declaration of AName file AFileId sees, as an index in DeclSites: the one in the file itself, else the one
    of the units it uses when those are all the same. -1 when that cannot be told. }
  function SiteSeenFrom(const AName: string; AFileId: Int64): Integer;
  begin
    Result:= -1;
    for var Si: Integer in SitesNamed(AName) do
      if DeclSites[Si].FileId = AFileId then Result:= Si;
    if Result >= 0 then Exit;
    for var Si: Integer in SitesNamed(AName) do
    begin
      if not UsesUnitOf(AFileId, DeclSites[Si].FileId) then Continue;
      if Result < 0 then Result:= Si
      else if CompareSites(DeclSites[Result], DeclSites[Si]) <> bcSame then Exit(-1);
    end;
  end;

  // The name AName as every row AFrom..ATo-1 sees it.
  function CompareName(const AName: string; AFrom, ATo: Integer): TBodyCompare;
  begin
    Result:= bcSame;
    var First: Integer:= SiteSeenFrom(AName, Rows[AFrom].FileId);  // dl:ok index-possibly-out-of-range@e0c9 -- REVIEWED 2026-12-15 LINT-FP2: AFrom is the start of a group of equal names the caller walks in Rows, always a valid index
    if First < 0 then Exit(bcUnproven);
    var OneSite: Boolean:= True;
    for var K: Integer:= AFrom + 1 to ATo - 1 do
    begin
      var Seen: Integer:= SiteSeenFrom(AName, Rows[K].FileId);
      if Seen < 0 then Exit(bcUnproven);
      if Seen = First then Continue;
      OneSite:= False;
      var C: TBodyCompare:= CompareSites(DeclSites[First], DeclSites[Seen]);
      if C <> bcSame then Exit(C);
    end;
    if OneSite then Exit;  { one declaration: whatever it names is the same too }
    if TDeclBodyReader.IsRoutine(DeclSites[First].Kind)
      or (TDeclBodyReader.HasBody(DeclSites[First].Kind) and (Bodies.BodyOf(DeclSites[First]).Nested <> '')) then Result:= bcUnproven;
    for var N: string in RefsOfSite(DeclSites[First]) do
      if SitesNamed(N) <> nil then Result:= bcUnproven;
  end;

  { 1.69 LINT-FP2: the names the equal bodies of the routine rows AFrom..ATo-1 use that may mean something else per
    unit, ', '-separated: one a row's own unit declares in its implementation section, or an interface-level one that
    CompareName does not prove the same. A name no row's file can see (a local that shares it with a global of an
    unrelated unit) is none. Never bcDiffer: the index does not tell a local from the global it hides. }
  function DoubtfulBodyNames(AFrom, ATo: Integer): string;

    // The name as declared when the rows may not agree on it, else ''.
    function Doubt(const AWord: string): string;
    begin
      for var K: Integer:= AFrom to ATo - 1 do
      begin
        Result:= Bodies.PrivateName(AWord, Rows[K].FileId);
        if Result <> '' then Exit;
      end;
      for var Si: Integer in SitesNamed(AWord) do
        for var K: Integer:= AFrom to ATo - 1 do
          if (DeclSites[Si].FileId = Rows[K].FileId) or UsesUnitOf(Rows[K].FileId, DeclSites[Si].FileId) then
            Exit(if CompareName(AWord, AFrom, ATo) = bcSame then '' else DeclSites[Si].Name);
    end;

  begin
    LoadDeclSites;
    Result:= '';
    for var W: string in Bodies.BodyOf(Rows[AFrom]).Words do
    begin
      if SameText(W, Rows[AFrom].Name) then Continue;  { its own header, or a recursive call }
      var D: string:= Doubt(W);
      if D <> '' then Result:= if Result = '' then D else Result + ', ' + D;
    end;
  end;

  { 1.56 RF-1 (owner Q28), 1.69 EXT-FP: the names the equal declarations of rows AFrom..ATo-1 reference, compared ONE
    LEVEL DEEP as every row's file sees them. bcDiffer as soon as one name is declared differently (AWhich = that name);
    bcUnproven when a name cannot be compared, or its declaration is equal but names further PROJECT declarations, which
    are not followed (v160 FP-ORM3: TPZ141Table = ^TZ141Table; AWhich = those names); else bcSame. A name no project
    site declares is a library name, identical in every unit, and is skipped (v161 NITS). }
  function CompareReferencedTypes(AFrom, ATo: Integer; out AWhich: string): TBodyCompare;
  begin
    LoadDeclSites;
    Result:= bcSame;
    AWhich:= if TDeclBodyReader.HasBody(Rows[AFrom].Kind) then Bodies.BodyOf(Rows[AFrom]).Nested else '';
    if AWhich <> '' then Result:= bcUnproven;
    for var N: string in RefsOfSite(Rows[AFrom]) do
    begin
      if SitesNamed(N) = nil then Continue;
      case CompareName(N, AFrom, ATo) of
        bcDiffer:
          begin
            AWhich:= N;
            Exit(bcDiffer);
          end;
        bcUnproven:
          begin
            Result:= bcUnproven;
            AWhich:= if AWhich = '' then N else AWhich + ', ' + N;
          end;
      end;
    end;
  end;

  { v156 FP-2: True when row AK declares its name as a bare re-export of the SAME name in another
    site's unit of the group AFrom..ATo-1 (`TPrePlan = MSCTYPES.TPrePlan;`). That is one type seen
    under two unit names, not two declarations, so it is not the hazard this rule names. The unit
    is matched by file stem (a unit's file is named after it); a qualifier naming no site's unit
    proves nothing and stays a finding. }
  function IsReExportOfSite(AK, AFrom, ATo: Integer): Boolean;
  var
    Sig, Stem: string;
    Q: Integer;
  begin
    Result:= False;
    Sig:= LowerCase(Trim(Rows[AK].Signature));
    if not Sig.EndsWith('.' + LowerCase(Rows[AK].Name)) then Exit; { 2.11: else each of many equal names asked for the file of every other }
    for Q:= AFrom to ATo - 1 do
    begin
      if Q = AK then Continue;
      Stem:= LowerCase(ChangeFileExt(ExtractFileName(AStore.GetFilePath(Rows[Q].FileId)), ''));
      if (Stem <> '') and (Sig = Stem + '.' + LowerCase(Rows[AK].Name)) then Exit(True);
    end;
  end;
  { The library tier proper. Appends to AFindings; never raises.

    Which library units count as "used": every entry of the declaring file's
    uses clauses, interface AND implementation -- an unqualified name in the
    implementation resolves through both. A `uses SysUtils` matches library
    unit System.SysUtils by unit-scope suffix, and vice versa.

    Split into three routines (lookup / masking sites / one name) so no
    routine nests deeper than the house limit -- the first cut did the whole
    join in one loop and nesting-depth flagged it at 6. }
  procedure CollectLibraryMasking(const AFindings: TList<TLintFinding>);
  const
    CGlobalKinds = [skConstDecl, skVarDecl, skTypeAlias, skRecord, skClass,
                    skInterface, skEnum, skProcedure, skFunction];
  var
    Sites   : TArray<TDuplicateDeclSite>;
    UsesMemo: TDictionary<Int64, TArray<string>>;
    LibShown: TDictionary<string, string>; { lowercased -> as the library spells it }
    A, B    : Integer;

    function UsesOf(AFileId: Int64): TArray<string>;
    var
      U: TUnitUse;
    begin
      if UsesMemo.TryGetValue(AFileId, Result) then Exit;
      Result:= nil;
      for U in AStore.GetUnitUsesForFile(AFileId) do
        Result:= Result + [LowerCase(Trim(U.UnitName))];
      UsesMemo.Add(AFileId, Result);
    end;

    // Does a uses entry name this library unit? Exact, or by unit-scope suffix
    // either way round (`SysUtils` <-> `System.SysUtils`).
    function UsesNames(const AUse, ALibUnit: string): Boolean;
    begin
      Result:= (AUse = ALibUnit)
        or ((Length(ALibUnit) > Length(AUse)) and (Copy(ALibUnit, Length(ALibUnit) - Length(AUse), MaxInt) = '.' + AUse))
        or ((Length(AUse) > Length(ALibUnit)) and (Copy(AUse, Length(AUse) - Length(ALibUnit), MaxInt) = '.' + ALibUnit));
    end;

    // The first library unit in ALibUnitsLower that the file uses, or ''.
    function FirstUsedLibUnit(AFileId: Int64; const ALibUnitsLower: TArray<string>): string;
    var
      U, L: string;
    begin
      Result:= '';
      for U in UsesOf(AFileId) do
        for L in ALibUnitsLower do
          if UsesNames(U, L) then Exit(L);
    end;

    // Library side: the DISTINCT library units (lowercased) declaring AName at
    // interface level, unit-scoped. Filtered in Pascal because
    // FindSymbolsByExactName is the indexed primitive and a bespoke SQL
    // predicate would not be, on a 3.7 GB library.
    function LibUnitsDeclaring(const AName: string): TArray<string>;
    var
      Sy, Par: TSymbol;
      LibUnit: string;
    begin
      Result:= nil;
      for Sy in ALibStore.FindSymbolsByNameOfKinds(AName, CGlobalKinds, {AAnyCase=}False) do
      begin
        if not SameText(Sy.Section, 'interface') then Continue;
        LibUnit:= '';
        if Sy.ParentId <> 0 then
        begin
          Par:= ALibStore.GetSymbolById(Sy.ParentId);
          if (Par.Kind not in [skUnit, skProgram]) then Continue;
          LibUnit:= Par.Name;
        end;
        if LibUnit = '' then
          LibUnit:= TPath.GetFileNameWithoutExtension(ALibStore.GetFilePath(Sy.FileId));
        if LibUnit = '' then Continue;
        LibShown.AddOrSetValue(LowerCase(LibUnit), LibUnit);
        if IndexStr(LowerCase(LibUnit), Result) < 0 then
          Result:= Result + [LowerCase(LibUnit)];
      end;
    end;

    // N45/Q9: how the library unit ALibUnit declares AName against the project signature ASig: AFound = the unit
    // declares it at all; Result = ANY of its overloads has the same normalised signature.
    function LibSameSignature(const AName, ALibUnit, ASig: string; out AFound: Boolean): Boolean;
    var
      Sy, Par: TSymbol;
    begin
      Result:= False;
      AFound:= False;
      for Sy in ALibStore.FindSymbolsByNameOfKinds(AName, CGlobalKinds, {AAnyCase=}False) do
      begin
        if (not SameText(Sy.Section, 'interface')) or (Sy.ParentId = 0) then Continue;
        Par:= ALibStore.GetSymbolById(Sy.ParentId);
        if (Par.Kind not in [skUnit, skProgram]) or (not SameText(Par.Name, ALibUnit)) then Continue;
        AFound:= True;
        if NormSig(Sy.Signature) = NormSig(ASig) then Exit(True);
      end;
    end;
    // One NAME: Sites[AFrom..ATo-1] are its project declaring sites. Emits at
    // most one finding, anchored at the first masking site.
    procedure ReportName(AFrom, ATo: Integer; const ALibUnits: TArray<string>);
    var
      C        : Integer;
      Masking  : TArray<TDuplicateDeclSite>;
      MaskUnits: TArray<string>;
      ProjPaths: TDictionary<string, Boolean>;
      NProject : Integer;
      LibUnit  : string;
      SitePath : string;
      SiteList : TArray<string>;
      Shown    : Integer;
      F        : TLintFinding;
      LibSame  : Boolean;
      LibFound : Boolean;
      SigNote  : string;
    begin
      Masking  := nil;
      MaskUnits:= nil;
      ProjPaths:= TDictionary<string, Boolean>.Create;
      try
        { Project side: every declaring site whose file USES one of the library
          units is a masking site. NProject counts distinct project files
          declaring the name at all -- 2+ is the stronger 3-declaration case
          the ruling singles out. }
        for C:= AFrom to ATo - 1 do
        begin
          SitePath:= AStore.GetFilePath(Sites[C].FileId);
          if SitePath = '' then Continue;
          ProjPaths.AddOrSetValue(LowerCase(SitePath), True);
          LibUnit:= FirstUsedLibUnit(Sites[C].FileId, ALibUnits);
          if LibUnit = '' then Continue;
          Masking  := Masking + [Sites[C]];
          MaskUnits:= MaskUnits + [LibShown[LibUnit]];
        end;
        NProject:= ProjPaths.Count;
      finally
        ProjPaths.Free;
      end;
      if Length(Masking) = 0 then Exit;

      SiteList:= nil;
      Shown   := 0;
      for C:= 0 to High(Masking) do
      begin
        if Shown >= CMaxDupSitesShown then Break;
        SiteList:= SiteList + [Format('%s:%d uses %s',
          [AStore.GetFilePath(Masking[C].FileId), Masking[C].StartLine, MaskUnits[C]])];
        Inc(Shown);
      end;
      if Length(Masking) > Shown then
        SiteList:= SiteList + [Format('and %d more', [Length(Masking) - Shown])];

      F:= Default(TLintFinding);
      F.RuleId   := 'duplicate-global-decl';
      F.Severity := 'warning';
      F.FilePath := AStore.GetFilePath(Masking[0].FileId);
      F.StartLine:= Masking[0].StartLine;
      F.StartCol := Masking[0].StartCol;
      if F.StartCol <= 0 then F.StartCol:= 1;
      F.EndLine  := Masking[0].StartLine;
      F.EndCol   := F.StartCol + Length(Masking[0].Name);
      if NProject >= 2 then
        F.Message:= Format(
          '%s is declared at interface level in %d project units AND in library unit %s (%s) -- ' +
          'three or more declarations of one name; an unqualified %s resolves through the uses ' +
          'clause in reverse order, so which one compiles depends on uses order in every file that ' +
          'sees two of them. Almost certainly a naming error, not deliberate masking; decide which ' +
          'declaration is meant and rename or delete the others with a refactoring tool',
          [Masking[0].Name, NProject, MaskUnits[0], string.Join(', ', SiteList), Masking[0].Name])
      else
      begin
        { N45/Q9: same rule id, two readings -- the project declaration repeats the library signature (a
          deliberate redeclare, redundant) or has a different one (it HIDES the library routine). }
        LibSame:= LibSameSignature(Masking[0].Name, MaskUnits[0], Masking[0].Signature, LibFound);
        if not LibFound then SigNote:= ''
        else if LibSame then
          SigNote:= Format('same signature as %s.%s (a deliberate redeclare, redundant) -- ', [MaskUnits[0], Masking[0].Name])
        else
          SigNote:= Format('different signature, hides %s.%s -- ', [MaskUnits[0], Masking[0].Name]);
        F.Message:= Format(
          '%s is declared at interface level as %s in a unit that USES library unit %s, which also ' +
          'declares it (%s) -- %sthe project declaration masks the library one, and an unqualified %s ' +
          'now means a different thing here than in every other unit. Almost always a naming error ' +
          'rather than deliberate masking; rename the project declaration (a refactoring tool, not an ' +
          'autofix: only you know which one is meant) or qualify every use',
          [Masking[0].Name, Masking[0].Kind, MaskUnits[0], string.Join(', ', SiteList), SigNote, Masking[0].Name]);
      end;
      AFindings.Add(F);
    end;

  begin
    Sites:= AStore.FindGlobalDeclSites;
    if Length(Sites) = 0 then Exit;
    UsesMemo:= TDictionary<Int64, TArray<string>>.Create;
    LibShown:= TDictionary<string, string>.Create;
    try
      A:= 0;
      while A < Length(Sites) do
      begin
        B:= A;
        while (B < Length(Sites)) and SameText(Sites[B].Name, Sites[A].Name) do Inc(B);
        var LibUnits: TArray<string>:= LibUnitsDeclaring(Sites[A].Name);
        if Length(LibUnits) > 0 then ReportName(A, B, LibUnits);
        A:= B;
      end;
    finally
      LibShown.Free;
      UsesMemo.Free;
    end;
  end;

var
  RefCmp  : TBodyCompare              ;
  BodyCmp : TBodyCompare              ;  { the rows' own bodies; bcSame for rows whose signature is all there is }
  Which   : string                    ;  { the referenced names a verdict is about }
  BodyDiff: string                    ;
  ReExports: Integer                  ;
  I, J, K : Integer                   ;
  Paths   : TArray<string>            ;
  Sites   : string                    ;
  Kinds   : string                    ;
  Sigs    : string                    ;
  Differ  : Boolean                   ;
  NFiles  : Integer                   ;
  F       : TLintFinding              ;
  Seen    : TDictionary<string, Boolean>;
begin
  Result:= nil;
  if AStore = nil then Exit;
  Rows:= AStore.FindDuplicateGlobalDecls;
  { No early Exit on an empty Rows: the project may hold no duplicate at all and still mask a library declaration (N45B). }
  Findings:= TList<TLintFinding>.Create;
  Seen    := TDictionary<string, Boolean>.Create;
  SitesOf := TDictionary<string, TArray<Integer>>.Create;
  UsedBy  := TObjectDictionary<Int64, TDictionary<string, Boolean>>.Create([doOwnsValues]);
  Bodies  := TDeclBodyReader.Create(AStore);
  try
    I:= 0;
    while I < Length(Rows) do
    begin
      { Rows arrive ordered by lowercased name, so one group is one contiguous
        run -- no dictionary of groups, and no dependence on GROUP_CONCAT
        ordering, which SQLite does not guarantee. }
      J:= I;
      while (J < Length(Rows)) and SameText(Rows[J].Name, Rows[I].Name) do Inc(J);

      Paths := nil;
      Sites := '';
      Kinds := '';
      Sigs  := '';
      Differ:= False;
      BodyCmp := bcSame;
      BodyDiff:= '';
      ReExports:= 0;
      Seen.Clear;
      { THE ENUMERATION IS CAPPED, and the cap is not cosmetic. A finding is one
        line a human reads in a report; widening the rule to routines (2026-08-31)
        produced a single finding whose message listed 134 absolute paths, which
        is unreadable and is the same disease as a rule that floods -- it just
        arrives as one row instead of many. Differ is still computed over EVERY
        row, so capping the display cannot change the verdict, only its length. }
      var Shown : Integer:= 0;
      var Elided: Integer:= 0;
      for K:= I to J - 1 do
      begin
        var SitePath: string:= AStore.GetFilePath(Rows[K].FileId);
        if SitePath = '' then Continue;
        if not Seen.ContainsKey(LowerCase(SitePath)) then
        begin
          Seen.Add(LowerCase(SitePath), True);
          Paths:= Paths + [SitePath];
        end;
        if Shown < CMaxDupSitesShown then
        begin
          if Sites <> '' then Sites:= Sites + ', ';  // dl:ok concat-in-loop@2080 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          Sites:= Sites + Format('%s:%d', [SitePath, Rows[K].StartLine]);  // dl:ok concat-in-loop@b6fc -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          if Sigs <> '' then Sigs:= Sigs + ' vs ';  // dl:ok concat-in-loop@3326 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          Sigs:= Sigs + Trim(Rows[K].Signature);  // dl:ok concat-in-loop@8b8c -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          Inc(Shown);
        end
        else
          Inc(Elided);
        if not ContainsText(Kinds, Rows[K].Kind) then
        begin
          if Kinds <> '' then Kinds:= Kinds + '/';  // dl:ok concat-in-loop@277f -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          Kinds:= Kinds + Rows[K].Kind;  // dl:ok concat-in-loop@ca17 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        end;
        if IsReExportOfSite(K, I, J) then Inc(ReExports)
        else if NormSig(Rows[K].Signature) <> NormSig(Rows[I].Signature) then Differ:= True
        else if TDeclBodyReader.HasBody(Rows[K].Kind) or TDeclBodyReader.HasBody(Rows[I].Kind) or TDeclBodyReader.IsRoutine(Rows[K].Kind) then
          case CompareSites(Rows[I], Rows[K]) of
            bcDiffer:
              begin
                Differ:= True;
                if BodyDiff = '' then
                  BodyDiff:= if SameText(Rows[I].Kind, Rows[K].Kind) then TDeclBodyReader.FirstDifference(Bodies.BodyOf(Rows[I]), Bodies.BodyOf(Rows[K])) else Rows[I].Kind + ' vs ' + Rows[K].Kind;
              end;
            bcUnproven: BodyCmp:= bcUnproven;
          end;
      end;
      if Elided > 0 then
        Sites:= Sites + Format(', and %d more', [Elided]);
      NFiles:= Length(Paths);

      { Two sites in the SAME file are not the hazard this rule names -- the
        store already requires two distinct files, but a name declared twice in
        one unit would otherwise slip through the row loop above. }
      if (NFiles >= 2) and (ReExports < NFiles - 1) then
      begin
        F:= Default(TLintFinding);
        F.RuleId   := 'duplicate-global-decl';
        F.Severity := 'warning';
        F.FilePath := AStore.GetFilePath(Rows[I].FileId);
        F.StartLine:= Rows[I].StartLine;
        F.StartCol := Rows[I].StartCol;
        if F.StartCol <= 0 then F.StartCol:= 1;
        F.EndLine  := Rows[I].StartLine;
        F.EndCol   := F.StartCol + Length(Rows[I].Name);
        { SAME SEVERITY BOTH WAYS, DIFFERENT WORDS -- owner's ruling 2026-09-16:
          "Doesn't matter if they differ or same ... it means it is a bug and I
          converted something into 2 different locations". Both arms describe one
          fault, a name ported into two units; the difference is only how much
          damage it has already done, which is a message concern. Escalating the
          SEVERITY on `Differ` would also make the rule's severity depend on
          NormSig being perfect, and NormSig has now been wrong once. }
        RefCmp:= bcSame;
        Which := '';
        if (not Differ) and (BodyCmp = bcSame) then RefCmp:= CompareReferencedTypes(I, J, Which);
        var IsRtn: Boolean:= TDeclBodyReader.IsRoutine(Rows[I].Kind);
        if (not Differ) and (BodyCmp = bcSame) and (RefCmp = bcSame) and IsRtn then
        begin
          Which:= DoubtfulBodyNames(I, J);
          if Which <> '' then RefCmp:= bcUnproven;
        end;
        if (not Differ) and (RefCmp = bcDiffer) then
          F.Message:= Format(
            '%s is declared at interface level in %d units as %s (%s) -- the declaration text ' +
            'matches, but a type it names (%s) is declared differently in these units, so THE ' +
            'DECLARATIONS DIFFER one level down and which one compiles depends on uses order. ' +
            'Almost always the same name ported twice and then edited apart; decide which is ' +
            'correct and delete the other rather than renaming it',
            [Rows[I].Name, NFiles, Kinds, Sites, Which])
        else if Differ then
          F.Message:= Format(
            '%s is declared at interface level in %d units as %s (%s) -- and THE DECLARATIONS ' +
            'DIFFER (%s), so you are compiling one of two different things and which one ' +
            'depends on uses order. Almost always the same name ported twice and then edited ' +
            'apart; decide which is correct and delete the other rather than renaming it',
            [Rows[I].Name, NFiles, Kinds, Sites, if BodyDiff <> '' then BodyDiff else Sigs])
        else if (BodyCmp <> bcSame) and IsRtn then
          F.Message:= Format(
            '%s is declared at interface level in %d units as %s (%s) -- the headers match, but the bodies are ' +
            'not the same text (or one has no body that can be read), so these are not proven identical; this is almost ' +
            'always the same thing ported twice -- compare the bodies, then delete one and re-point the uses',
            [Rows[I].Name, NFiles, Kinds, Sites])
        else if BodyCmp <> bcSame then
          F.Message:= Format(
            '%s is declared at interface level in %d units as %s (%s) -- the members match, but the ' +
            'rest of the declaration (packed, a variant part, a directive, a visibility section, or a source ' +
            'that cannot be read) is not the same text and is NOT compared, so these are not proven identical; ' +
            'this is almost always the same thing ported twice -- compare the two, then delete one and re-point the uses',
            [Rows[I].Name, NFiles, Kinds, Sites])
        else if (RefCmp = bcUnproven) or ((Trim(Rows[I].Signature) = '') and not (IsRtn or TDeclBodyReader.HasBody(Rows[I].Kind))) then
          F.Message:= Format(
            '%s is declared at interface level in %d units as %s (%s) -- the declaration text ' +
            'matches, but it names other declarations (%s) that are NOT compared and may differ ' +
            'per unit, so these are not proven identical; this is almost always the same thing ' +
            'ported twice -- check the referenced declarations, then delete one and re-point the uses',
            [Rows[I].Name, NFiles, Kinds, Sites, if Which <> '' then Which else 'its body, which carries no signature'])
        else
          F.Message:= Format(
            '%s is declared at interface level in %d units as %s (%s) -- the declarations are ' +
            'identical, so this is almost always the same thing ported twice; delete one and ' +
            're-point the uses. They are interchangeable only UNTIL someone edits one of them',
            [Rows[I].Name, NFiles, Kinds, Sites]);
        Findings.Add(F);
      end;

      I:= J;
    end;

    { ---- LIBRARY TIER (2026-09-16) -------------------------------------------
      A project global that re-declares a library global, in a unit that USES
      the library unit. See the doc-comment for the design and the ruling.

      Cost shape: one FindGlobalDeclSites on the PROJECT store (thousands of
      rows on ORM3, symbols-only), then ONE indexed FindSymbolsByExactName on
      the library per DISTINCT project name. The library hits are filtered to
      interface-level unit-scoped declarations in Pascal, and the uses clause of
      each declaring project file is read once and memoised per file.
      Measured on this repo (DragLint-Cli, 198 files): see the commit. }
    if ALibStore <> nil then
      CollectLibraryMasking(Findings);

    Result:= Findings.ToArray;
  finally
    Bodies  .Free;
    UsedBy  .Free;
    SitesOf .Free;
    Seen    .Free;
    Findings.Free;
  end;
end; // function

/// <summary>Flags a unit pair whose ONLY dependency link is one or more
/// interface-section global variables -- RELOCATING them deletes the uses edge
/// (and INJECTING them, when every one is interface-typed).</summary>
/// <param name="AStore">An open, migrated symbol store; nil yields no findings.</param>
/// <returns>'global-only-uses-edge' findings, one per (reader, declarer) pair,
/// ordered by how few globals carry the edge (one is the strongest); empty if none.</returns>
/// <remarks>
/// The approved di-globals shape (owner ruling 2026-08-30). The rejected shape was
/// "flag global reads", refuted on measurement at 1,987 reads on ORM3 client and 745
/// on server -- a census, not a defect report. This asks the narrower decoupling
/// question and measures 8 pairs on ORM3 server, 29 on client, 0 on this repo, with
/// 24 of the 37 carried by a SINGLE global. Specification:
/// docs\probe-di-globals-uses-edges.py.
///
/// THE DEFAULT ADVICE IS "RELOCATE", AND ONLY A TYPE BUYS THE WORD "INJECT"
/// (owner ruling 2026-08-30, tightening the earlier unconditional "inject or
/// relocate"). The strongest measured case is uStyles.SkipRefresh: twelve units
/// depend on a 1,139-line unit for one Boolean. The cure is to MOVE the
/// variable to a small unit; telling that author to wire up a container is
/// worse advice than saying nothing, because a Boolean cannot be registered and
/// resolved. When every carrying global IS interface-typed, injection genuinely
/// is a cure and the message says so -- measured 2026-08-30 on ORM3 client, 5
/// of the 21 edges (MyStation/ImcSTATIONS, MyOperator/ImcOPTRLIST,
/// CSVHelper/IMicroniteCSVFolderOperation), 2 mixed, 14 neither.
///
/// The test is ALL and not ANY: on a mixed edge, injecting the interface half
/// leaves the remaining global carrying the edge, so the edge does not go away
/// and the sentence would be false. See TGlobalOnlyEdge.AllInterfaceTyped.
///
/// Severity stays 'info' even when nothing demotes it: this is a design opinion
/// about coupling, not a defect, and the reader may have reasons the index cannot
/// see. The DFM check below is one such reason made visible -- but only when the
/// referenced member is a RESOURCE. Owner ruling 2026-08-30: a form binding to a
/// datamodule's TcxStyle or TImageList at design time is legitimate and the edge
/// is blessed; a form binding to its TFDQuery or an event handler is the finding,
/// because that coupling forces construction order and blocks testing, and its
/// cure is an interface resolved through the container rather than a deleted
/// uses line. A MIXED datamodule -- one holding both -- is the worst case and is
/// never blessed, which is the ruling taken literally: the construction-order
/// argument is about the MODULE, not about whichever member this reader sampled.
/// Never raises. The heavy lifting is one SQL statement -- see
/// ISymbolStore.FindGlobalOnlyUsesEdges.
/// </remarks>
{ ---- gap-rules wave, lane G8: dfm-event-handler-missing / dfm-password-edit-unmasked /
  uses-movable-to-implementation / virtual-never-overridden ---- }

{ The one unique class/interface/record named AName in AStore: two indexed declarations mean the
  bare name identifies neither. }
function ProjUniqueClass(const AStore: ISymbolStore; AFileId: Int64; const AName: string; out ASym: TSymbol): Boolean;
var
  S   : TSymbol;
  Hits: Integer;
begin
  ASym:= Default(TSymbol);
  Hits:= 0;
  if AStore <> nil then
    for S in NamedInReach(AStore, AFileId, AName) do
      if S.Kind in [skClass, skInterface, skRecord, skTypeAlias] then
      begin
        Inc(Hits);
        ASym:= S;
      end;
  Result:= Hits = 1;
end;

{ Adds to AMembers the (lower-case) names declared by AClassName and its ancestors.
  False = the chain is UNKNOWN (class not found / ambiguous / an ancestor cannot be resolved in
  either store), and the caller must stay silent. The project index cannot resolve TForm or
  TObject, so an unresolved ancestor is CONTINUED in the library index (the same bridge
  UnresolvedAncestorNames exists for); a library chain must resolve completely. 2.8: such an ancestor
  is looked for in the library FIRST: a project class of its name is one its unit cannot see. AFileId:
  the unit beside the form file; of several classes AClassName, the one it declares. AFrom: the project
  files whose classes name AClassName as an ancestor; of several library classes (TForm of the VCL and
  of FireMonkey) the one such a file uses. }
function ProjChainMembers(const AStore, ALibStore: ISymbolStore; const AClassName: string;
  AMembers, ASeen: TStringList; ADepth: Integer; AFileId: Int64; const AFrom: TArray<Int64>): Boolean;
const
  MAX_BRIDGE_DEPTH = 8;
var
  Used  : ISymbolStore;
  Sym   : TSymbol     ;
  Anc   : TTypeAncestor;
  Ch    : TSymbol     ;
  Name  : string      ;
begin
  Result:= False;
  if (AClassName = '') or (ADepth > MAX_BRIDGE_DEPTH) then Exit;
  if ASeen.IndexOf(AClassName) >= 0 then Exit(True);   { a cycle adds nothing new }
  ASeen.Add(AClassName);
  Used:= if ADepth = 0 then AStore else ALibStore;
  Sym := Default(TSymbol);
  if AFileId > 0 then
    for var S: TSymbol in AStore.FindSymbolsByExactName(AClassName) do
      if (S.FileId = AFileId) and (S.Kind = skClass) then Sym:= S;
  if (Sym.Id = 0) and not ProjUniqueClass(Used, if Used = AStore then AFileId else 0, AClassName, Sym) then
  begin
    Sym:= Default(TSymbol);
    for var FromFile: Int64 in AFrom do
      if Sym.Id = 0 then Sym:= TClassChain.Make(AStore, ALibStore).InLibrary(AClassName, FromFile);
  end;
  if Sym.Id = 0 then
  begin
    Used:= if ADepth = 0 then ALibStore else AStore;
    if not ProjUniqueClass(Used, if Used = AStore then AFileId else 0, AClassName, Sym) then Exit;
  end;
  var Files: TArray<Int64>:= [Sym.FileId];
  for Ch in Used.FindAllChildSymbols(Sym.Id) do
    if Ch.Name <> '' then AMembers.Add(Ch.Name);
  for Anc in Used.GetTransitiveAncestors(Sym.Id) do
    if Anc.Resolved and (Anc.SymbolId > 0) then
    begin
      Files:= Files + [Used.GetSymbolById(Anc.SymbolId).FileId];
      for Ch in Used.FindAllChildSymbols(Anc.SymbolId) do
        if Ch.Name <> '' then AMembers.Add(Ch.Name);
    end;
  for Name in Used.UnresolvedAncestorNames(AClassName, Sym.FileId) do
  begin
    if Used = ALibStore then Exit;   { a library chain with a hole is unknown }
    if not ProjChainMembers(AStore, ALibStore, Name, AMembers, ASeen, ADepth + 1, 0, Files) then Exit;
  end;
  Result:= True;
end;

{ True for a plain Pascal identifier -- how an event handler name reads in a .dfm. }
function ProjIsIdentifier(const AText: string): Boolean;
var
  i: Integer;
begin
  Result:= AText <> '';
  if not Result then Exit;
  if not IsNameStart(AText[1]) then Exit(False);
  for i:= 2 to Length(AText) do
    if not IsNameChar(AText[i]) then Exit(False);
end;

{ dfm-event-handler-missing (G8). Every `OnX = Handler` row of a .dfm names a method of the
  FORM class (the root object's class), not of the component carrying the event. A handler the
  form class and its ancestors do not declare makes the form fail to load (EReadError "Method
  not found"). Silent whenever the chain is unknown (see ProjChainMembers) -- the same
  contract as dfm-property-not-declared gate (b). Collection-item events live inside one
  `Columns = <...>` value and never arrive as rows, so they are out of scope here. }
function CollectDfmEventHandlerMissing(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
const
  EVENT_PREFIX = 'On';
  COLOR_SUFFIX = 'Color';  { DigitalOptions.OnColor = clYellow }
  NO_HANDLER: array[0..2] of string = ('nil', 'True', 'False');
var
  Findings: TList<TLintFinding>;
  Memo    : TObjectDictionary<string, TStringList>;   { root class -> members; nil value = unknown }
  RootOf  : TDictionary<Int64, string>;               { object symbol id -> root class name }
  Units   : TDictionary<string, Int64>;               { lower-case path -> file id }

  function RootClassOf(ASymbolId: Int64): string;
  const
    MAX_CLIMB = 64;
  var
    S, Next: TSymbol;
    Guard  : Integer;
  begin
    if RootOf.TryGetValue(ASymbolId, Result) then Exit;
    Result:= '';
    S:= AStore.GetSymbolById(ASymbolId);
    Guard:= 0;
    while (S.Id > 0) and (S.ParentId > 0) and (Guard < MAX_CLIMB) do
    begin
      Inc(Guard);
      Next:= AStore.GetSymbolById(S.ParentId);
      if Next.Id <= 0 then Break;
      S:= Next;
    end;
    if S.Id > 0 then Result:= Trim(S.Signature);
    RootOf.Add(ASymbolId, Result);
  end;

  function MembersOf(const AClassName: string; AFileId: Int64): TStringList;
  var
    L, Seen: TStringList;
    Keep   : Boolean    ;
  begin
    var Key: string:= AFileId.ToString + '|' + LowerCase(AClassName);
    if Memo.TryGetValue(Key, Result) then Exit;
    L   := TStringList.Create;
    Seen:= TStringList.Create;
    Keep:= False;
    try
      L.CaseSensitive:= False;
      L.Sorted       := True;
      L.Duplicates   := dupIgnore;
      Seen.CaseSensitive:= False;
      Result:= nil;
      if ProjChainMembers(AStore, ALibStore, AClassName, L, Seen, 0, AFileId, nil) then
      begin
        Result:= L;
        Keep  := True;      { the memo owns it from here }
      end;
    finally
      Seen.Free;
      if not Keep then L.Free;
    end;
    Memo.Add(Key, Result);
  end;

var
  Fid    : Int64         ;
  Path   : string        ;
  Lit    : TStringLiteral;
  Prop   : string        ;
  Handler: string        ;
  Cls    : string        ;
  Members: TStringList   ;
  P      : Integer       ;
begin
  Findings:= TList<TLintFinding>.Create;
  Memo    := TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  RootOf  := TDictionary<Int64, string>.Create;
  Units   := TDictionary<string, Int64>.Create;
  try
    for Fid in AStore.GetAllFileIds do Units.AddOrSetValue(LowerCase(AStore.GetFilePath(Fid)), Fid);
    for Fid in AStore.GetAllFileIds do
    begin
      Path:= AStore.GetFilePath(Fid);
      if not SameText(ExtractFileExt(Path), '.dfm') then Continue;
      var UnitOf: Int64; { the unit beside the form }
      if not Units.TryGetValue(LowerCase(ChangeFileExt(Path, '.pas')), UnitOf) then Continue; { a form of C++Builder }
      for Lit in AStore.GetLiteralsByKind(Fid, 'dfm-prop') do
      begin
        Prop:= Lit.OwnerName;
        P   := LastDelimiter('.', Prop);
        if P > 0 then Prop:= Copy(Prop, P + 1, MaxInt);
        { OnX with an upper-case third letter: OnClick yes, Online no. }
        if (Length(Prop) <= Length(EVENT_PREFIX)) or not Prop.StartsWith(EVENT_PREFIX)
           or not CharInSet(Prop[Length(EVENT_PREFIX) + 1], ['A'..'Z']) or Prop.EndsWith(COLOR_SUFFIX) then Continue;
        Handler:= Trim(Lit.Text);
        if (not ProjIsIdentifier(Handler)) or MatchText(Handler, NO_HANDLER) then Continue;
        if Lit.SymbolId <= 0 then Continue;
        Cls:= RootClassOf(Lit.SymbolId);
        if Cls = '' then Continue;
        Members:= MembersOf(Cls, UnitOf);
        if Members = nil then Continue;                 { unknown chain: silent }
        if Members.IndexOf(Handler) >= 0 then Continue;
        { a value such as etmStayIn is of an enumeration: a lower-case prefix, and the name does not end with the event's }
        if CharInSet(Handler[1], ['a'..'z']) and not EndsText(Copy(Prop, Length(EVENT_PREFIX) + 1, MaxInt), Handler) then Continue;
        { declared under a define that this index does not set }
        if TRegEx.IsMatch(TSourceFile.ReadAllText(ChangeFileExt(Path, '.pas'), TSourcePage.Machine), '\bprocedure\s+' + Handler + '\b', [roIgnoreCase]) then Continue;

        var F: TLintFinding:= Default(TLintFinding);
        F.RuleId   := 'dfm-event-handler-missing';
        F.Severity := 'warning';
        F.FilePath := Path;
        F.StartLine:= Lit.StartLine;
        F.StartCol := Lit.StartCol;
        F.EndLine  := Lit.EndLine;
        F.EndCol   := Lit.EndCol;
        F.Message  := Format('.dfm binds %s to handler "%s", but neither %s nor any of its ' +
                             'ancestors declares a method of that name -- the form will ' +
                             'fail to load ("Method not found")', [Lit.OwnerName, Handler, Cls]);
        Findings.Add(F);
      end;
    end;
    Result:= Findings.ToArray;
  finally
    Units   .Free;
    RootOf  .Free;
    Memo    .Free;
    Findings.Free;
  end;
end;

{ dfm-password-edit-unmasked (G8, CWE-549). A text-edit object of the TEdit family whose NAME
  reads like a password field and which sets no PasswordChar / Properties.EchoMode /
  Properties.PasswordChar shows the typed secret on screen. A value that leaves the field
  readable (PasswordChar = #0, EchoMode = eemNormal) does not count as a mask. A damaged
  binary .dfm carries no rows; the index run names it. }
function CollectDfmPasswordEditUnmasked(const AStore: ISymbolStore): TArray<TLintFinding>;
const
  EDIT_CLASSES: array[0..5] of string = ('TEdit', 'TMaskEdit', 'TcxTextEdit', 'TcxMaskEdit', 'TButtonedEdit', 'TLabeledEdit');
  MASK_PROPS  : array[0..2] of string = ('PasswordChar', 'Properties.EchoMode', 'Properties.PasswordChar');
var
  Findings : TList<TLintFinding>;
  Cand     : TDictionary<Int64, TSymbol>;   { candidate object id -> symbol }
  Masked   : TDictionary<Int64, Boolean>;
  TypeLits : TDictionary<Integer, TStringLiteral>;   { header line -> dfm-type literal }

  function IsEditClass(const AClass: string): Boolean;
  var C: string;
  begin
    for C in EDIT_CLASSES do
      if SameText(C, AClass) then Exit(True);
    Result:= False;
  end;

  { 2.9: True when the form file writes the control with the word inherited: the ancestor form declares it and masks it. }
  function InheritedControl(const AForm: string; ALine: Integer): Boolean;
  begin
    var LLines: TArray<string>:= ReadSourceFileLines(AForm);
    Result:= InRange(ALine, 1, Length(LLines)) and StartsText('inherited ', TrimLeft(LLines[ALine - 1]));
  end;

  function NameLooksLikePassword(const AName: string): Boolean;
  begin
    { 2.12: neither tePassportNo nor edPassengers }
    Result:= TRegEx.IsMatch(AName, 'pass(?!port|enger|ed|es|ive|ing)|pwd', [roIgnoreCase]);
  end;

  function IsMaskProp(const AProp: string): Boolean;
  var M: string;
  begin
    for M in MASK_PROPS do
      if SameText(M, AProp) then Exit(True);
    Result:= False;
  end;

var
  Fid : Int64         ;
  Path: string        ;
  Sym : TSymbol       ;
  Lit : TStringLiteral;
  Pair: TPair<Int64, TSymbol>;
begin
  Findings:= TList<TLintFinding>.Create;
  Cand    := TDictionary<Int64, TSymbol>.Create;
  Masked  := TDictionary<Int64, Boolean>.Create;
  TypeLits:= TDictionary<Integer, TStringLiteral>.Create;
  try
    for Fid in AStore.GetAllFileIds do
    begin
      Path:= AStore.GetFilePath(Fid);
      if not SameText(ExtractFileExt(Path), '.dfm') then Continue;
      Cand.Clear;
      Masked.Clear;
      TypeLits.Clear;
      for Sym in AStore.FindSymbolsByFile(Path) do
        if (Sym.Kind in [skForm, skComponent]) and IsEditClass(Trim(Sym.Signature))
           and NameLooksLikePassword(Sym.Name) then
          Cand.AddOrSetValue(Sym.Id, Sym);
      if Cand.Count = 0 then Continue;
      for Lit in AStore.GetLiteralsByKind(Fid, 'dfm-prop') do
        if Cand.ContainsKey(Lit.SymbolId) and IsMaskProp(Lit.OwnerName)
           and (not SameText(Trim(Lit.Text), '#0')) and (not SameText(Trim(Lit.Text), 'eemNormal')) then
          Masked.AddOrSetValue(Lit.SymbolId, True);
      for Lit in AStore.GetLiteralsByKind(Fid, 'dfm-type') do
        TypeLits.AddOrSetValue(Lit.StartLine, Lit);
      for Pair in Cand do
      begin
        if Masked.ContainsKey(Pair.Key) or InheritedControl(Path, Pair.Value.StartLine) then Continue;
        var F: TLintFinding:= Default(TLintFinding);
        F.RuleId   := 'dfm-password-edit-unmasked';
        F.Severity := 'info';
        F.FilePath := Path;
        F.StartLine:= Pair.Value.StartLine;
        F.StartCol := Pair.Value.StartCol;
        F.EndLine  := Pair.Value.StartLine;
        F.EndCol   := Pair.Value.StartCol + 1;
        if TypeLits.TryGetValue(Pair.Value.StartLine, Lit) then
        begin
          F.StartCol:= Lit.StartCol;
          F.EndCol  := Lit.EndCol;
        end;
        F.Message  := Format('%s: %s is named like a password field but sets no PasswordChar ' +
                             '/ Properties.EchoMode -- the typed secret is shown in clear (CWE-549)',
                             [Pair.Value.Name, Trim(Pair.Value.Signature)]);
        Findings.Add(F);
      end;
    end;
    Result:= Findings.ToArray;
  finally
    TypeLits.Free;
    Masked  .Free;
    Cand    .Free;
    Findings.Free;
  end;
end;

{ uses-movable-to-implementation (G8): one finding per interface-uses entry the `uses-audit`
  verdict calls move-to-implementation. The verdict routine is TUsesAuditor (shared with the
  verb). AOnlyFileId > 0 audits that file only. Pure hint: the verdict is index-based, the fix
  hint names `uses-fix`, which compiler-verifies every candidate. }
function CollectUsesMovableToImplementation(const AStore: ISymbolStore; AOnlyFileId: Int64): TArray<TLintFinding>;
var
  Findings: TList<TLintFinding>;
  Auditor : TUsesAuditor;
  FileIds : TArray<Int64>;
  Fid     : Int64;
  Path    : string;
  Row     : TUsesAuditRow;
begin
  Findings:= TList<TLintFinding>.Create;
  Auditor := TUsesAuditor.Create(AStore);
  try
    FileIds:= AStore.GetAllFileIds;
    if AOnlyFileId > 0 then FileIds:= [AOnlyFileId];
    for Fid in FileIds do
    begin
      Path:= AStore.GetFilePath(Fid);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      for Row in Auditor.Audit(Fid, Path) do
      begin
        if Row.Verdict <> USES_VERDICT_MOVE then Continue;
        var F: TLintFinding:= Default(TLintFinding);
        F.RuleId   := 'uses-movable-to-implementation';
        F.Severity := 'hint';
        F.FilePath := Path;
        F.StartLine:= Row.StartLine;
        F.StartCol := Row.StartCol;
        F.EndLine  := Row.EndLine;
        F.EndCol   := Row.EndCol;
        F.Message  := Format('%s is in the interface uses but only the implementation section ' +
                             'needs it -- move it down to cut coupling and compile time ' +
                             '(drag-lint uses-fix verifies the move by compiling)%s', [Row.UnitName, Row.IncludeSuffix]);
        Findings.Add(F);
      end;
    end;
    Result:= Findings.ToArray;
  finally
    Auditor .Free;
    Findings.Free;
  end;
end;

{ virtual-never-overridden (G8, OFF; FixInsight O805). A `virtual` / `dynamic` method that is
  not abstract and that no class in the project overrides: the dispatch buys nothing. The
  override test (2.8): an `override` of that name in a class that descends from the owner, or whose
  line of ancestors has a gap; before, one of that name anywhere silenced the rule. Constructors and destructors
  are skipped -- a virtual constructor serves metaclass construction, which the index cannot
  see -- and so is any class the platform library also declares (a package class an outside
  project may override). }
function CollectVirtualNeverOverridden(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
type
  TCand = record
    Sym : TSymbol;
    Path: string ;
    Word: string ;
  end;
var
  Findings : TList<TLintFinding>;
  Overrides: TDictionary<string, TArray<Int64>>; { method name -> the classes that override it }
  Cands    : TList<TCand>;
  Fid      : Int64 ;
  Path     : string;
  Sym      : TSymbol;
  Words    : TArray<string>;
  C        : TCand ;
  Owner    : TSymbol;
  W        : string;
  Kw       : string;

  { True when AClassId may descend from AOwnerId: it does, or an ancestor is in neither index. }
  function MayDescend(AClassId, AOwnerId: Int64): Boolean;
  begin
    Result:= False;
    for var Anc: TTypeAncestor in AStore.GetTransitiveAncestors(AClassId) do
      if Anc.Resolved then
      begin
        if Anc.SymbolId = AOwnerId then Exit(True);
      end
      else if (ALibStore = nil) or (Length(ALibStore.FindSymbolsByExactName(Anc.Name)) = 0) then Exit(True);
  end;

  function IsOverridden(const ASym: TSymbol): Boolean;
  var
    Classes: TArray<Int64>;
  begin
    Result:= False;
    if not Overrides.TryGetValue(LowerCase(ASym.Name), Classes) then Exit;
    for var ClassId: Int64 in Classes do
      if MayDescend(ClassId, ASym.ParentId) then Exit(True);
  end;

begin
  Findings := TList<TLintFinding>.Create;
  Overrides:= TDictionary<string, TArray<Int64>>.Create;
  Cands    := TList<TCand>.Create;
  try
    for Fid in AStore.GetAllFileIds do
    begin
      Path:= AStore.GetFilePath(Fid);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      for Sym in AStore.FindSymbolsByFile(Path) do
      begin
        if (Sym.Directives = '') or (Sym.ParentId <= 0) then Continue;
        Words:= LowerCase(Sym.Directives).Split([' ']);
        Kw:= '';
        var IsAbstract: Boolean:= False;
        for W in Words do
          if W = 'override' then
          begin
            var Classes: TArray<Int64>;
            if not Overrides.TryGetValue(LowerCase(Sym.Name), Classes) then Classes:= nil;
            Overrides.AddOrSetValue(LowerCase(Sym.Name), Classes + [Sym.ParentId]);
          end
          else if W = 'abstract' then IsAbstract:= True
          else if (W = 'virtual') or (W = 'dynamic') then Kw:= W;
        if (Kw = '') or IsAbstract or (Sym.Kind in [skConstructor, skDestructor]) then Continue;
        if Sym.Kind in [skProcedure, skFunction, skMethod] then
        begin
          C.Sym := Sym;
          C.Path:= Path;
          C.Word:= Kw;
          Cands.Add(C);
        end;
      end;
    end;
    for C in Cands do
    begin
      if IsOverridden(C.Sym) then Continue;
      Owner:= AStore.GetSymbolById(C.Sym.ParentId);
      if (Owner.Id = C.Sym.ParentId) and (ALibStore <> nil)
         and (Length(ALibStore.FindSymbolsByQualifiedName(Owner.QualifiedName)) > 0) then Continue;
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId    := 'virtual-never-overridden';
      F.Severity  := 'hint';
      F.FilePath  := C.Path;
      F.StartLine := C.Sym.StartLine;
      F.StartCol  := C.Sym.StartCol;
      F.EndLine   := C.Sym.StartLine;
      F.EndCol    := C.Sym.StartCol + 1;
      F.SymbolName:= C.Sym.Name;
      F.Message   := Format('%s is declared %s but no class in the project overrides it -- the ' +
                            'virtual dispatch buys nothing (drop the directive, or keep it as ' +
                            'a deliberate extension point)', [C.Sym.QualifiedName, C.Word]);
      Findings.Add(F);
    end;
    Result:= Findings.ToArray;
  finally
    Cands    .Free;
    Overrides.Free;
    Findings .Free;
  end;
end;
{ dependent-project-not-recompiled (R2, PLAN-lint-tree section 4).

  A unit marked `dl:shared` is compiled by more than one project. Edit it, build
  the project you have open, and the OTHER projects still hold object code for
  the old text -- with no error anywhere, because nothing in either project's
  build knows the other exists. The symptom arrives later, as a binary that
  behaves like a version of the source nobody can find.

  TWO DELIBERATE DIVERGENCES FROM docs\INDEX-SCHEMA.md:174, BOTH TO BE KEPT.
  That line defines staleness as `last_compiled_unix < mtime_unix` -- the
  STORED mtime -- and treats a NULL stamp as stale. Neither is right here:

  (1) THE COMPARISON IS AGAINST THE CURRENT DISK MTIME, not the stored one. The
      stored mtime is only as fresh as the last index, so a unit edited and not
      yet re-indexed would compare as current and the rule would go quiet at
      exactly the moment it has something to say. The disk is the authority for
      "when was this last changed"; the index is not.

  (2) A NULL STAMP IS SILENT, not stale. NULL means the file has never been
      compiled through `refresh-findings` in that project -- which is the state
      of every file in a fresh checkout. Reporting them all would flood a new
      clone with findings about work nobody has done yet, and the rule would be
      switched off before it ever caught a real one.

  Both are stated in the catalog entry too, so the next reader does not "fix"
  the rule to match the schema doc.

  WHO WRITES THE STAMP, AND WHY THAT DECIDES THE GUARD'S SHAPE.
  `last_compiled_unix` is set ONLY by `refresh-findings`, and only on the
  NON-FAILURE path: a compile that errors deliberately records findings WITHOUT
  stamping. There is no read-only verb that can fake it, so the guard needs a
  real dcc run and must SKIP cleanly when dcc is absent. }
function CollectDependentProjectNotRecompiled(const AStore: ISymbolStore;
  const ASiblingStore: TSiblingStoreResolver): TArray<TLintFinding>;
var
  Findings: TList<TLintFinding>;
  Fid     : Int64              ;
  Path    : string             ;
  DiskUtc : Int64              ;
  ProjName: string             ;
  SibStore: ISymbolStore       ;
  SibFid  : Int64              ;
  Stamp   : Int64              ;

  { The CURRENT disk mtime, or 0 when the file is gone or unreadable. Zero is
    the silent answer: a unit we cannot date is one we cannot call stale. }
  function DiskMTimeOf(const AFile: string): Int64;
  begin
    Result:= 0;
    try
      if TFile.Exists(AFile) then
        Result:= FileMTimeUnix(AFile);
    except
      { A file we cannot date is a file we cannot call stale. Named rather than
        bare so a genuine failure is distinguishable from the absent-file case
        this exists for. }
      on E: Exception do Result:= 0;
    end;
  end;

  function WhenText(AUnix: Int64): string;
  begin
    if AUnix <= 0 then Exit('never');
    Result:= FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(AUnix, False));
  end;

begin
  Findings:= TList<TLintFinding>.Create;
  try
    { No resolver means no sibling indexes can be opened, so there is nothing
      this rule can say. Silence, not an empty all-clear. }
    if not Assigned(ASiblingStore) then Exit(nil);

    for Fid in AStore.GetAllFileIds do
    begin
      Path:= AStore.GetFilePath(Fid);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      { The marker is the whole gate on which units are considered. Reading it
        from SOURCE rather than deriving the project set is deliberate -- see
        DRagLint.Lint.SharedUnit's header. }
      if not TSharedUnit.IsShared(Path) then Continue;

      DiskUtc:= DiskMTimeOf(Path);
      if DiskUtc <= 0 then Continue;

      for ProjName in TSharedUnit.ProjectsOf(Path) do
      begin
        if Trim(ProjName) = '' then Continue;
        SibStore:= nil;
        try
          SibStore:= ASiblingStore(ProjName);
        except
          { A sibling index that will not open leaves that project UNKNOWN, not
            current -- so the loop below skips it rather than reporting on a
            stamp it never read. }
          on E: Exception do SibStore:= nil;
        end;
        { A project whose index is not configured or cannot be opened is
          UNKNOWN, not current. }
        if SibStore = nil then Continue;

        SibFid:= SibStore.FindFileIdByPath(Path);
        { The sibling's index does not carry this unit: either the marker names
          a project that no longer compiles it -- which `check-shared` reports,
          not this rule -- or that index is stale in a way this rule cannot
          speak to. }
        if SibFid <= 0 then Continue;

        Stamp:= SibStore.GetFileCompiledAt(SibFid);
        if Stamp <= 0 then Continue;          { divergence (2): NULL is SILENT }
        if Stamp >= DiskUtc then Continue;    { that project is current }

        var F: TLintFinding:= Default(TLintFinding);
        F.RuleId   := 'dependent-project-not-recompiled';
        F.Severity := 'warning';
        F.FilePath := Path;
        F.StartLine:= 1;
        F.StartCol := 1;
        F.EndLine  := 1;
        F.EndCol   := 1;
        F.Message  := Format('this unit is dl:shared with %s and was changed %s, ' +
                             'but %s last compiled it %s -- that project still ' +
                             'holds object code for the older text',
                             [ProjName, WhenText(DiskUtc), ProjName, WhenText(Stamp)]);
        Findings.Add(F);
      end;
    end;
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end;

function CollectGlobalOnlyUsesEdges(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
const
  { Ancestry does the work; this only names where the climb STOPS. Verified
    2026-08-30 by query against library-Win64.sqlite rather than assumed:
    TFDQuery reaches TDataSet in five hops (TFDCustomQuery -> TFDRdbmsDataSet ->
    TFDAdaptedDataSet -> TFDDataSet); TDataSource does NOT descend TDataSet and
    needs its own root; and TFDTransaction reaches NEITHER TDataSet nor
    TCustomConnection, so without TFDCustomTransaction here a
    `Transaction = dmMain.trX` binding would classify as a resource and be
    blessed. Known gap accepted for first ship: IBX's TIBTransaction descends
    only TComponent. ORM3 is FireDAC. }
  CBehaviouralRoots: array[0..3] of string =
    ('TDataSet', 'TDataSource', 'TCustomConnection', 'TFDCustomTransaction');
var
  Findings   : TList<TLintFinding>            ;
  TypeMemo   : TDictionary<string, TMemberClass>;
  RootCache  : TDictionary<string, TDeclDfm>  ;
  MemberCache: TObjectDictionary<string, TDictionary<string, TSymbol>>;

  function IsBehaviouralRoot(const AName: string): Boolean;
  begin
    for var R: string in CBehaviouralRoots do
      if SameText(R, AName) then Exit(True);
    Result:= False;
  end;

  { The ancestor-NAME closure of AName, across the project store and then the
    library store. Returns True when at least one CLASS declaration of AName was
    found anywhere -- which is how the caller tells "resolved and benign" from
    "never found" -- and sets ABehav when any name in the closure is one of the
    roots above.

    Matching on the NAME means an UNRESOLVED ancestor leaf still classifies, and
    that is deliberate: it keeps the guard fixtures library-independent (a bare
    `TFixQuery = class(TDataSet)` classifies behavioural with no library store
    attached) and it is also the cross-store hop that takes a project-declared
    `TMyQuery = class(TFDQuery)` down to TDataSet -- the project index cannot
    resolve TFDQuery, so the climb continues in the library index by name. }
  function Climb(const AName: string; AFileId: Int64; ADepth: Integer; var ABehav: Boolean): Boolean;
  var
    Idx: Integer     ;
    S  : ISymbolStore;
    Sy : TSymbol     ;
    A  : TTypeAncestor;
  begin
    Result:= False;
    if (ADepth > 8) or (Trim(AName) = '') then Exit;  // dl:ok magic-literal@90d1 -- REVIEWED 2026-11-21 SLZ-S05: literal 8; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if IsBehaviouralRoot(AName) then
    begin
      ABehav:= True;
      Exit(True);
    end;
    for Idx:= 0 to 1 do
    begin
      if Idx = 0 then S:= AStore else S:= ALibStore;  // dl:ok ifthen-to-if-expression@11b5 -- REVIEWED 2026-11-21 SLZ-S05: the autofix declined this shape (or its result would exceed dcc 1023-char line limit); branches are kept as statements, behaviour identical
      if S = nil then Continue;
      for Sy in NamedInReach(S, if Idx = 0 then AFileId else 0, AName) do
      begin
        if Sy.Kind <> skClass then Continue;
        Result:= True;
        for A in S.GetTransitiveAncestors(Sy.Id) do
        begin
          { Both names: a late-resolved TYPE ALIAS keeps the written alias in
            A.Name and its target class in A.ResolvedName. }
          if IsBehaviouralRoot(A.Name) or
             ((A.ResolvedName <> '') and IsBehaviouralRoot(A.ResolvedName)) then
          begin
            ABehav:= True;
            Exit(True);
          end;
          if ((not A.Resolved) and (ALibStore <> nil) and (Idx = 0)) and (Climb(A.Name, Sy.FileId, ADepth + 1, ABehav)) then begin
              Result:= True;
              if ABehav then Exit(True);
            end;
        end;
      end;
    end;
  end;

  { Run-level memo. A project has a handful of distinct member types and this is
    reached only for findings whose reader .dfm actually names the declaring
    root -- zero sites on ORM3 client today. }
  function ClassifyType(const ATypeName: string; AFileId: Int64): TMemberClass;
  var
    Key  : string ;
    Behav: Boolean;
  begin
    Key:= LowerCase(Trim(ATypeName));
    if Key = '' then Exit(mcUnresolved);
    Key:= AFileId.ToString + '|' + Key;
    if TypeMemo.TryGetValue(Key, Result) then Exit;
    Behav := False;
    if Climb(Trim(ATypeName), AFileId, 0, Behav) then
      if Behav then Result:= mcBehavioural else Result:= mcResource  // dl:ok ifthen-to-if-expression@c0ba -- REVIEWED 2026-11-21 SLZ-S05: the autofix declined this shape (or its result would exceed dcc 1023-char line limit); branches are kept as statements, behaviour identical
    else
      Result:= mcUnresolved;
    TypeMemo.AddOrSetValue(Key, Result);
  end;

  { The declaring unit's DFM ROOT OBJECT name ('dmStyles' for uStyles.dfm), or ''
    when the unit has no .dfm. Read from the FILE, not the index, and that is a
    deliberate choice rather than an oversight: measured 2026-08-30, DFM
    references in the index are event-bindings only -- 1,154 rows on ORM3 client,
    ZERO of which name dmStyles -- while the DFM TEXT carries the cross-form
    component links in 18 of that project's .dfm files. Asking the index here
    would return "no link" for every case this check exists to catch. }
  procedure DfmRootObject(const AUnitPath: string; out ARoot, ARootClass: string);
  var
    Dfm, Line: string;
    SL       : TStringList;
    C     : Integer;
  begin
    ARoot:= '';
    ARootClass:= '';
    Dfm:= ChangeFileExt(AUnitPath, '.dfm');
    if not TFile.Exists(Dfm) then Exit;
    SL:= TStringList.Create;
    try
      try
        SL.AddStrings(ReadSourceFileLines(Dfm));
      except  // dl:ok bare-except@9e0f, try-except-swallowed@9e0f -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
        { A .dfm that cannot be read demotes nothing. Silently: this runs on a
          handful of findings and a read error here is not the user's question. }
        Exit;
      end;
      for var LItem in SL do
      begin
        Line:= Trim(LItem);
        if not StartsText('object ', Line) then Continue;
        Line:= Trim(Copy(Line, 8, MaxInt));  // dl:ok magic-literal@ccc0 -- REVIEWED 2026-11-21 SLZ-S05: literal 8; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
        C:= Pos(':', Line);
        if C > 1 then
        begin
          { 'object dmStyles: TdmStyles' -- the CLASS is on the same line the
            root name is parsed from, so it costs nothing extra and is what
            lets the member lookup below resolve against a real declaration. }
          ARoot     := Trim(Copy(Line, 1, C - 1));
          ARootClass:= Trim(Copy(Line, C + 1, MaxInt));
        end;
        Exit; { the ROOT object is the first one; nested objects are components }
      end;
    finally
      SL.Free;
    end;
  end;

  { A .dfm line with every single-quoted run blanked out. Without this a CAPTION
    reading 'see dmStyles.Header for details' is indistinguishable from a real
    component binding -- a latent false demotion in the substring test this
    replaces, and one that only gets worse now that the member name is extracted
    and classified. A doubled quote toggles twice and is blanked either way. }
  function StripQuoted(const ALine: string): string;
  var
    InStr: Boolean;
    I    : Integer;
  begin
    Result:= ALine;
    InStr := False;
    for I:= 1 to Length(Result) do
      if Result[I] = '''' then
      begin
        InStr    := not InStr;
        Result[I]:= ' ';
      end
      else if InStr then
        Result[I]:= ' ';
  end;

  { The DISTINCT member names the reading unit's own .dfm binds on the declaring
    unit's root object -- 'styThing' for `StyleRef = dmFix.styThing`. Empty when
    there is no design-time link at all, which is the same answer the old
    substring test gave and produces no note either way.

    Still a TEXT scan of the .dfm, and still for the reason recorded above: the
    index carries DFM references as event-bindings only, so asking it here
    returns "no link" for every case this check exists to catch. What changed is
    that the answer is now the member NAMES rather than a yes/no, because the
    ruling turns on WHICH member is bound. }
  function DfmReferencedMembers(const AReaderPath, ARoot: string): TArray<string>;
  var
    SL, Names: TStringList;
    Dfm, Line: string     ;
    Lo       : string     ;
    P, Q, E: Integer   ;
  begin
    Result:= nil;
    if ARoot = '' then Exit;
    Dfm:= ChangeFileExt(AReaderPath, '.dfm');
    if not TFile.Exists(Dfm) then Exit;
    SL   := TStringList.Create;
    Names:= TStringList.Create;
    try
      try
        SL.AddStrings(ReadSourceFileLines(Dfm));
      except  // dl:ok bare-except@f022, try-except-swallowed@f022 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
        { A .dfm that cannot be read yields no
          members, exactly as it yielded no match before. }
        Exit;
      end;
      Names.CaseSensitive:= False;
      Names.Sorted       := True;
      Names.Duplicates   := dupIgnore;
      Lo:= LowerCase(ARoot) + '.';
      for var Item in SL do
      begin
        Line:= StripQuoted(Item);
        P   := 1;
        while True do
        begin
          Q:= PosEx(Lo, LowerCase(Line), P);
          if Q = 0 then Break;
          P:= Q + Length(Lo);
          { 'FdmFix.x' is not a reference to dmFix. }
          if (Q > 1) and IsNameChar(Line[Q - 1]) then
            Continue;
          E:= P;
          while (E <= Length(Line)) and
                IsNameChar(Line[E]) do Inc(E);
          if E > P then Names.Add(Copy(Line, P, E - P));
        end;
      end;
      for var LItem in Names do Result:= Result + [LItem];
    finally
      Names.Free;
      SL   .Free;
    end;
  end;

  { The declaring unit's root object, its class, and the MODULE-level verdict,
    computed once per declaring unit. ModuleOK is the owner's mixed-datamodule
    ruling taken literally: a module that also holds datasets forces the whole
    data machinery's construction order onto every form that binds to it, so it
    is never blessed however benign the member this reader happened to touch.

    FIELDS ONLY, and that is the answer to "does a method make a module
    behavioural". It does not: TdmStyles -- the canonical resource datamodule,
    the one the demotion exists for -- declares seven methods (DataModuleCreate,
    Timer1Timer, PrintScreenToPrinter, ...), so counting them would mean no real
    datamodule ever demotes and the whole arm would be dead code. A method
    REFERENCED from the reader's .dfm is behavioural; a method merely EXISTING
    on the module is not. }
  function DeclInfo(const ADeclPath: string): TDeclDfm;
  var
    S     : TSymbol ;
    Kids  : TDictionary<string, TSymbol>;
    Cls   : TMemberClass;
    NBad  : Integer ;
    TypeTx: string  ;
  begin
    if RootCache.TryGetValue(ADeclPath, Result) then Exit;
    Result:= Default(TDeclDfm);
    DfmRootObject(ADeclPath, Result.Root, Result.RootClass);
    Kids:= TDictionary<string, TSymbol>.Create;
    MemberCache.AddOrSetValue(ADeclPath, Kids);
    if Result.Root <> '' then
    begin
      { Prefer the class declared in the DECLARING unit itself; a same-named
        class elsewhere is not this .dfm's root. }
      for S in AStore.FindSymbolsByFile(ADeclPath) do
        if (S.Kind = skClass) and SameText(S.Name, Result.RootClass) then
        begin
          Result.RootClassId:= S.Id;
          Break;
        end;
      if Result.RootClassId <> 0 then
      begin
        NBad:= 0;
        Result.ModuleOK:= True;
        for S in AStore.FindSymbolsByFile(ADeclPath) do
        begin
          if S.ParentId <> Result.RootClassId then Continue;
          Kids.AddOrSetValue(LowerCase(S.Name), S);
          if S.Kind <> skField then Continue;
          Cls:= ClassifyType(S.Signature, S.FileId);
          if Cls = mcResource then Continue;
          Result.ModuleOK:= False;
          Inc(NBad);
          if NBad <= 5 then  // dl:ok magic-literal@c90e -- REVIEWED 2026-11-21 SLZ-S05: literal 5; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
          begin
            TypeTx:= Trim(S.Signature);
            if TypeTx = '' then TypeTx:= 'unknown type';
            if Result.BadFields <> '' then Result.BadFields:= Result.BadFields + ', ';
            Result.BadFields:= Result.BadFields + Format('%s (%s)', [S.Name, TypeTx]);
          end;
        end;
        if NBad > 5 then Result.BadFields:= Result.BadFields + Format(', +%d more', [NBad - 5]);  // dl:ok magic-literal@0e5a -- REVIEWED 2026-11-21 SLZ-S05: literal 5; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
      end;
    end;
    RootCache.Add(ADeclPath, Result);
  end;

  { One member of the declaring unit's root class. Not found on the class ->
    mcUnresolved: inherited members from visual datamodule inheritance are rare,
    and absence is not evidence in the safe direction. }
  function ClassifyMember(const ADeclPath: string; const AInfo: TDeclDfm;
                          const AMember: string; out ATypeText: string): TMemberClass;
  var
    Kids: TDictionary<string, TSymbol>;
    S   : TSymbol;
  begin
    ATypeText:= 'unknown';
    Result   := mcUnresolved;
    if AInfo.RootClassId = 0 then Exit;
    if not MemberCache.TryGetValue(ADeclPath, Kids) then Exit;
    if not Kids.TryGetValue(LowerCase(AMember), S) then Exit;
    case S.Kind of
      skMethod, skProcedure, skFunction, skConstructor, skDestructor:
        begin
          { A cross-form .dfm reference to a METHOD is an event binding
            (`OnGetText = dmX.HandleGetText`) -- behaviour by definition. }
          ATypeText:= 'method';
          Result   := mcBehavioural;
        end;
      skField, skProperty:
        begin
          ATypeText:= Trim(S.Signature);
          if ATypeText = '' then ATypeText:= 'unknown type';
          Result   := ClassifyType(S.Signature, S.FileId);
        end;
    end;
  end;

var
  E             : TGlobalOnlyEdge;
  ReaderPath    : string         ;
  DeclPath      : string         ;
  DeclUnit      : string         ;
  ReaderUnit    : string         ;
  Names         : string         ;
  Info          : TDeclDfm       ;
  Members       : TArray<string> ;
  Bad           : string         ;
  NBad          : Integer        ;
  MemTx         : string         ;
  MemCls        : TMemberClass   ;
  AllResource   : Boolean        ;
  Ln, Cl        : Integer        ;
  F             : TLintFinding   ;
begin
  Result:= nil;
  if AStore = nil then Exit;
  Findings := TList<TLintFinding>.Create;
  { One .dfm read and one classification per DECLARING unit, not per finding:
    the measured shape is many readers of one declarer (24 of 37 pairs, and
    twelve of them uStyles). }
  RootCache  := TDictionary<string, TDeclDfm>.Create;
  TypeMemo   := TDictionary<string, TMemberClass>.Create;
  MemberCache:= TObjectDictionary<string, TDictionary<string, TSymbol>>.Create([doOwnsValues]);
  try
    for E in AStore.FindGlobalOnlyUsesEdges do
    begin
      ReaderPath:= AStore.GetFilePath(E.ReaderFileId);
      DeclPath  := AStore.GetFilePath(E.DeclFileId  );
      if (ReaderPath = '') or (DeclPath = '') then Continue;
      ReaderUnit:= ProjUnitNameOf(AStore, ReaderPath);
      DeclUnit  := ProjUnitNameOf(AStore, DeclPath  );
      Names     := ProjSortedNames(E.GlobalNames);
      if Names = '' then Continue;

      Info:= DeclInfo(DeclPath);

      ProjAnchorAtUses(AStore, E.ReaderFileId, DeclUnit, Ln, Cl);

      F:= Default(TLintFinding);
      F.RuleId  := 'global-only-uses-edge';
      F.Severity:= 'info';
      F.FilePath:= ReaderPath;
      F.StartLine:= Ln;
      F.StartCol:= Cl;
      F.EndLine  := Ln;
      F.EndCol  := Cl + Length(DeclUnit);
      { THE CURE CLAUSE IS CHOSEN BY THE CARRYING GLOBAL'S TYPE, and only an
        interface earns the word "inject" -- see the remarks above. }
      if E.GlobalCount = 1 then
        if E.AllInterfaceTyped then
          F.Message:= Format(
            '%s depends on %s for nothing but the global variable %s -- it is ' +
            'interface-typed, so injecting or relocating it deletes this uses edge',
            [ReaderUnit, DeclUnit, Names])
        else
          F.Message:= Format(
            '%s depends on %s for nothing but the global variable %s -- relocating ' +
            'it deletes this uses edge',
            [ReaderUnit, DeclUnit, Names])
      else
        if E.AllInterfaceTyped then
          F.Message:= Format(
            '%s depends on %s for nothing but %d global variables (%s) -- they are ' +
            'interface-typed, so injecting or relocating them deletes this uses edge',
            [ReaderUnit, DeclUnit, E.GlobalCount, Names])
        else
          F.Message:= Format(
            '%s depends on %s for nothing but %d global variables (%s) -- relocating ' +
            'them deletes this uses edge',
            [ReaderUnit, DeclUnit, E.GlobalCount, Names]);
      { THE DEMOTION, NOW CONDITIONAL. Without any demotion the rule tells the
        reader to break a dependency their .dfm silently puts back at design
        time, and the advice is not merely useless -- following it produces a
        unit that no longer compiles once the form is opened in the IDE. But an
        UNCONDITIONAL demotion is the opposite error: it blesses a form wired to
        a datamodule's datasets, which is exactly the coupling this rule exists
        to name. Both gates must pass before the edge is blessed. }
      Members:= DfmReferencedMembers(ReaderPath, Info.Root);
      if Length(Members) > 0 then
      begin
        AllResource:= True;
        Bad := '';
        NBad:= 0;
        for var M: string in Members do
        begin
          MemCls:= ClassifyMember(DeclPath, Info, M, MemTx);
          if MemCls = mcResource then Continue;
          AllResource:= False;
          Inc(NBad);
          if NBad <= 5 then  // dl:ok magic-literal@c90e -- REVIEWED 2026-11-21 SLZ-S05: literal 5; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
          begin
            if Bad <> '' then Bad:= Bad + ', ';  // dl:ok concat-in-loop@54e7 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
            Bad:= Bad + Format('%s (%s)', [M, MemTx]);  // dl:ok concat-in-loop@7292 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          end;
        end;
        if NBad > 5 then Bad:= Bad + Format(', +%d more', [NBad - 5]);  // dl:ok magic-literal@9bb4 -- REVIEWED 2026-11-21 SLZ-S05: literal 5; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning

        if AllResource and Info.ModuleOK then
          { GATE 1 and GATE 2 both pass: every bound member is a resource and the
            module holds nothing else. This is the case the demotion was written
            for, and its wording is unchanged. }
          F.Message:= F.Message +
            Format(' (NOTE: %s references %s, so the DFM re-creates this dependency at ' +
                   'design time -- the uses edge cannot simply be deleted)',
                   [TPath.GetFileName(ChangeFileExt(ReaderPath, '.dfm')), Info.Root])
        else if not AllResource then
          { GATE 1 fails: the reader binds behaviour or something unidentifiable.
            The finding keeps full strength and says what to do instead, because
            plain silence here would hide that naively deleting the uses line
            still breaks the form in the IDE. }
          F.Message:= F.Message +
            Format(' (NOTE: %s binds %s of %s -- behavioural/data member(s); this coupling ' +
                   'forces construction order and blocks testing -- the cure is an interface ' +
                   'resolved through the container, not deleting the uses edge)',
                   [TPath.GetFileName(ChangeFileExt(ReaderPath, '.dfm')), Bad, Info.Root])
        else
          { GATE 2 fails: this reader only took a resource, but the module is
            MIXED. Worst case wins -- binding to it at all forces the whole
            module's construction order onto this form. }
          F.Message:= F.Message +
            Format(' (NOTE: %s binds %s, whose class %s also declares behavioural/data ' +
                   'field(s) (%s) -- the whole module''s construction order is forced onto ' +
                   'this form; the cure is an interface resolved through the container, not ' +
                   'deleting the uses edge)',
                   [TPath.GetFileName(ChangeFileExt(ReaderPath, '.dfm')), Info.Root,
                    Info.RootClass, Info.BadFields]);
      end;
      Findings.Add(F);
    end;
    Result:= Findings.ToArray;
  finally
    MemberCache.Free;
    TypeMemo   .Free;
    RootCache  .Free;
    Findings   .Free;
  end;
end; // function

/// <summary>Deliverable C (enum-helper-generator milestone): flags an enum `TX` whose
/// `record helper for TX` / `class helper for TX` (via the first-class type_helpers
/// edge, v15) is declared in a DIFFERENT unit than TX itself -- a co-location
/// advisory. Whole-DB pass: for every indexed `skEnum` symbol, queries
/// AStore.FindHelpersOfTypeSymbol(enum's own symbol id) and compares each edge's
/// helper-owning file to the enum's own file.</summary>
/// <param name="AStore">An open, migrated symbol store; nil yields no findings.</param>
/// <returns>'enum-helper-separate-units' findings, one per enum with a cross-unit
/// helper (same-unit helpers and enums with no helper produce nothing); empty if
/// none. Deterministic: enums are visited in (file path, start line) order.</returns>
/// <remarks>ON by default (explicit user decision, 2026-07-07) -- diverges from the
/// OFF-by-default convention for most advisory rules in this codebase. Never raises.
/// Task 9b (FP fix, 2026-07-07): matches by the enum's own SYMBOL ID
/// (FindHelpersOfTypeSymbol), not its bare name (FindHelpersOfType) -- two
/// unrelated same-named enums in different units (e.g. two distinct
/// `TSymbolKind` types) were previously cross-linked by any helper edge
/// sharing that name, producing false positives (5 of 6 findings on this
/// repo's own self-index). A helper edge only counts as targeting THIS enum
/// when type_helpers.target_symbol_id resolved to this exact symbol; an
/// unresolved edge (NULL target_symbol_id) never matches, since it cannot be
/// proven to target this enum rather than some other same-named one.</remarks>
function CollectEnumHelperSeparateUnits(const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Findings: TList<TLintFinding>;
  FileIds : TArray<Int64>      ;
  Fid     : Int64              ;
  Path    : string             ;
  Syms    : TArray<TSymbol>    ;
  Sym     : TSymbol            ;
  Edges   : TArray<THelperEdge>;
  Edge    : THelperEdge        ;
  HelperSym: TSymbol           ;
  F       : TLintFinding       ;
begin
  Result:= nil;
  if AStore = nil then Exit;
  Findings:= TList<TLintFinding>.Create;
  try
    FileIds:= AStore.GetAllFileIds;
    for Fid in FileIds do
    begin
      Path:= AStore.GetFilePath(Fid);
      Syms:= AStore.FindSymbolsByFile(Path);
      for Sym in Syms do
      begin
        if Sym.Kind <> skEnum then Continue;
        if Sym.Name = '' then Continue;
        Edges:= AStore.FindHelpersOfTypeSymbol(Sym.Id);
        for Edge in Edges do
        begin
          HelperSym:= AStore.GetSymbolById(Edge.HelperSymbolId);
          if HelperSym.FileId = Sym.FileId then Continue; { co-located -- no finding }
          F:= Default(TLintFinding);
          F.RuleId  := 'enum-helper-separate-units';
          F.Severity:= 'warning';
          F.Message := Format('helper %s (unit %s) is separate from enum %s (unit %s); consider co-locating.',
            [HelperSym.Name, AStore.GetFilePath(HelperSym.FileId), Sym.Name, Path]);
          F.FilePath:= Path;
          F.StartLine:= Sym.StartLine;
          F.StartCol := Sym.StartCol;
          F.EndLine  := Sym.StartLine;
          F.EndCol   := Sym.StartCol + Length(Sym.Name);
          Findings.Add(F);
        end;
      end;
    end;
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

type
  { One recorded 'case' occurrence whose selector text is shared across methods. }
  TSwitchSite = record
    MethodKey: string ;  { Path + ':' + row of the enclosing defProc -- method identity }
    FilePath : string ;
    Line     : Integer;  { 1-based case.StartPoint.Row }
    Col      : Integer;  { 1-based case.StartPoint.Column }
    Original : string ;  { original-cased selector text (for the message) }
    FileId   : Int64;
    Labels   : TArray<string>; { lower-case names in the arm labels, see TSwitchGroups }
  end;

/// <summary>v0.80 repeated-type-switch (#14 refactoring): flags the SAME case-selector
/// text appearing across three or more DISTINCT methods -- a 'Replace Conditional with
/// Polymorphism' candidate. Pure AST grouping over every indexed .pas: it walks each tree
/// carrying the enclosing method identity, extracts each case node's selector text (the
/// exhaustive-enum-case idiom), normalises it (trim + collapse whitespace + lowercase) as
/// the group key, and when a normalised selector spans &gt;= MIN_DISTINCT_METHODS distinct
/// methods emits one 'info' finding at every recorded occurrence site.</summary>
/// <param name="AStore">An open, migrated symbol store; nil yields no findings. Used only to
/// enumerate files/paths -- the match itself is AST-based, not store-ref-based.</param>
/// <returns>'repeated-type-switch' findings; empty if none. Deterministic: sites are emitted
/// in (file, line) order over selector keys visited in sorted order.</returns>
/// <remarks>2.9: selectors of one text that switch over different enumerations (a field named FKind in two
/// different hierarchies) are counted apart, see TSwitchGroups. Legitimately-repeated
/// dispatches (message-map 'case Msg.Msg of' handlers) are flagged. Ships OFF by default.
/// Never raises.</remarks>
function CollectRepeatedTypeSwitch(const AStore: ISymbolStore): TArray<TLintFinding>;
const
  MIN_DISTINCT_METHODS = 3;
var
  Findings : TList<TLintFinding>              ;
  Groups   : TDictionary<string, TList<TSwitchSite>>; { normalised selector key -> sites }
  KeyOrder : TStringList                      ; { sorted, dedup group keys for stable output }
  HelperTypes: TDictionary<string, Boolean>   ; { lowercased helper type names declared in the current file }
  Fid      : Int64                            ;
  Path     : string                           ;
  PF       : TParsedFile                      ;
  Src      : TBytes                           ;

  { Extract raw source bytes spanned by a node as a string. }
  function NodeStr(const N: TTSNode): string;
  var
    S, E, L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, S, L);
  end;

  { Trim, collapse internal whitespace runs to single spaces, lowercase. }
  function NormalizeSelector(const AText: string): string;
  var
    I  : Integer;
    C  : Char   ;
    Sb : TStringBuilder;
    Ws : Boolean;
  begin
    Sb:= TStringBuilder.Create;
    try
      Ws:= False;
      for I:= 1 to Length(AText) do
      begin
        C:= AText[I];
        if (C = ' ') or (C = #9) or (C = #10) or (C = #13) then
          Ws:= True
        else
        begin
          if Ws and (Sb.Length > 0) then Sb.Append(' ');
          Ws:= False;
          Sb.Append(C);
        end;
      end;
      Result:= LowerCase(Trim(Sb.ToString));
    finally
      Sb.Free;
    end;
  end;

  { True for a case over Char / plain ordinals: some arm's first label is a literal (`'a'`, `#9`, `7`, `$1F`), where a
    type-tag switch names enum members. Such a switch is no polymorphism candidate. }
  function IsLiteralLabelSwitch(const ACase: TTSNode): Boolean;
  begin
    Result:= False;
    for var I: Integer:= 0 to ACase.NamedChildCount - 1 do
    begin
      var Arm: TTSNode:= ACase.NamedChild(I);
      if Arm.IsNull or (Arm.NodeType <> 'caseCase') or (Arm.NamedChildCount = 0) then Continue;
      var Lbl: string:= TrimLeft(NodeStr(Arm.NamedChild(0)));
      if (Lbl <> '') and CharInSet(Lbl[1], ['''', '#', '$', '0'..'9']) then Exit(True);
    end;
  end;

  { Record one shared-selector case occurrence under its normalised key. }
  procedure RecordSite(const AKey, AOriginal: string; const ACaseNode: TTSNode;
    const AMethodKey: string);
  var
    Lst : TList<TSwitchSite>;
    Site: TSwitchSite       ;
    P   : TTSPoint          ;
  begin
    if not Groups.TryGetValue(AKey, Lst) then
    begin
      Lst:= TList<TSwitchSite>.Create;
      Groups.Add(AKey, Lst);
      KeyOrder.Add(AKey);
    end;
    P:= ACaseNode.StartPoint;
    Site.MethodKey:= AMethodKey;
    Site.FilePath := Path;
    Site.Line     := Integer(P.Row) + 1;
    Site.Col      := TAstParseCache.CharCol(Path, P); { 1.52 BK-COLS2: character column }
    Site.Original := AOriginal;
    Site.FileId   := Fid;
    Site.Labels   := nil;
    for var I: Integer:= 0 to ACaseNode.NamedChildCount - 1 do
      if ACaseNode.NamedChild(I).NodeType = 'caseCase' then
        Site.Labels:= Site.Labels + TSwitchGroups.LabelsOfArm(NodeStr(ACaseNode.NamedChild(I)));
    Lst.Add(Site);
  end;

  { Recursively walk N carrying the enclosing-method key. On entering a defProc/
    defFunc, the new current method = Path + ':' + row; nested procs replace it for
    their own subtree. At each 'case' node extract + record the selector text. }
  { 2.5 FPFIX25-4: True when the method header of ADef ("function TColorKHelper.Name: string") is
    qualified by a helper type this file declares. A helper is the one place an enum / record type's
    behaviour can live, so a `case Self of` there is no polymorphism candidate. }
  function IsHelperMethod(const ADef: TTSNode): Boolean;
  var
    Head: string;
    M   : TMatch;
  begin
    Head:= NodeStr(ADef);
    var Stop: Integer:= Head.IndexOfAny(['(', ':', ';']);
    if Stop > 0 then Head:= Head.Substring(0, Stop);
    M:= TRegEx.Match(Head, '^\s*(?:class\s+)?(?:function|procedure|constructor|destructor|operator)\s+([A-Za-z_]\w*)\s*\.', [roIgnoreCase]);
    Result:= M.Success and HelperTypes.ContainsKey(LowerCase(M.Groups[1].Value));
  end;

  procedure Walk(const N: TTSNode; const AMethodKey: string; AInHelper: Boolean);
  var
    I       : Integer;
    Cur     : string ;
    Selector: TTSNode;
    St      : string ;
    RawSel  : string ;
    Key     : string ;
    InHelper: Boolean;
  begin
    if N.IsNull then Exit;
    Cur:= AMethodKey;
    InHelper:= AInHelper;
    St := N.NodeType;
    if (St = 'defProc') or (St = 'defFunc') then
    begin
      Cur:= Path + ':' + IntToStr(Integer(N.StartPoint.Row));
      InHelper:= InHelper or ((HelperTypes.Count > 0) and IsHelperMethod(N));
    end;

    if (St = 'case') and not InHelper then
    begin
      { Selector = the 'selector' field when present, else the first named child that
        is not a caseCase arm / statement body and is not a keyword token (k...). }
      Selector:= N.ChildByField('selector');
      if Selector.IsNull then
        for I:= 0 to N.NamedChildCount - 1 do
        begin
          var Sc: TTSNode:= N.NamedChild(I);
          if Sc.IsNull then Continue;
          var Sct: string:= Sc.NodeType;
          if (Sct <> 'caseCase') and (Sct <> 'statement') and (Sct <> 'statements')
             and ((Sct = '') or (Sct[1] <> 'k')) then
          begin Selector:= Sc;
          Break; end;
        end;
      if (not Selector.IsNull) and (Cur <> '') and not IsLiteralLabelSwitch(N) then
      begin
        RawSel:= Trim(NodeStr(Selector));
        Key   := NormalizeSelector(RawSel);
        if Key <> '' then RecordSite(Key, RawSel, N, Cur);
      end;
    end;

    for I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), Cur, InHelper);
  end;

  function CountDistinctMethods(const ASites: TList<TSwitchSite>): Integer;
  var
    Seen: TDictionary<string, Boolean>;
    S   : TSwitchSite                 ;
  begin
    Seen:= TDictionary<string, Boolean>.Create;
    try
      for S in ASites do Seen.AddOrSetValue(S.MethodKey, True);
      Result:= Seen.Count;
    finally
      Seen.Free;
    end;
  end;

var
  Splitter: TSwitchGroups ;
  Sites : TList<TSwitchSite>;
  Sorted: TList<TSwitchSite>;
  S     : TSwitchSite      ;
  NDistinct: Integer       ;
  F     : TLintFinding     ;
begin
  Result:= nil;
  if AStore = nil then Exit;
  Findings:= TList<TLintFinding>.Create;
  Groups  := TDictionary<string, TList<TSwitchSite>>.Create;
  KeyOrder:= TStringList.Create;
  HelperTypes:= TDictionary<string, Boolean>.Create;
  Splitter:= TSwitchGroups.Create(AStore);
  try
    KeyOrder.CaseSensitive:= True;
    KeyOrder.Duplicates:= dupIgnore;
    KeyOrder.Sorted:= False; { we sort explicitly after collection }

    { 1) walk every indexed .pas, grouping case-selector text by normalised key. }
    for Fid in AStore.GetAllFileIds do
    begin
      Path:= AStore.GetFilePath(Fid);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      PF:= TAstParseCache.Get(Path);
      if PF.Tree = nil then Continue;
      Src:= PF.Src;
      HelperTypes.Clear;
      for var Hs: TSymbol in AStore.FindSymbolsByFile(Path) do
        if Hs.IsHelper then HelperTypes.AddOrSetValue(LowerCase(Hs.Name), True);
      Walk(PF.Tree.RootNode, '', False);
    end;

    { 2) deterministic order: sort the group keys, then within each qualifying group
         sort sites by (file, line). Emit one finding per site. }
    KeyOrder.Sort;
    for var Item in KeyOrder do
    begin
      if not Groups.TryGetValue(Item, Sites) then Continue;
      if CountDistinctMethods(Sites) < MIN_DISTINCT_METHODS then Continue;
      { 2.9: one selector text may stand for fields of different types: each type is counted for itself }
      var LabelsOfSites: TArray<TArray<string>>:= nil;
      var FilesOfSites: TArray<Int64>:= nil;
      for S in Sites do
      begin
        LabelsOfSites:= LabelsOfSites + [S.Labels];
        FilesOfSites := FilesOfSites + [S.FileId];
      end;
      var GroupNo: TArray<Integer>:= Splitter.Split(LabelsOfSites, FilesOfSites);
      for var First: Integer:= 0 to High(GroupNo) do
      begin
        if GroupNo[First] <> First then Continue;
        Sorted:= TList<TSwitchSite>.Create;
        try
          for var SiteNo: Integer:= 0 to High(GroupNo) do
            if GroupNo[SiteNo] = First then Sorted.Add(Sites[SiteNo]);
          NDistinct:= CountDistinctMethods(Sorted);
          if NDistinct < MIN_DISTINCT_METHODS then Continue;
          Sorted.Sort(TComparer<TSwitchSite>.Construct(
            function(const A, B: TSwitchSite): Integer
            begin
              Result:= CompareText(A.FilePath, B.FilePath);
              if Result = 0 then Result:= A.Line - B.Line;
            end));
          for S in Sorted do
          begin
            F:= Default(TLintFinding);
            F.RuleId  := 'repeated-type-switch';
            F.Severity:= 'info';
            F.Message := Format('Type-switch on ''%s'' is repeated across %d methods -- consider replacing the conditional with polymorphism.', [S.Original, NDistinct]);
            F.FilePath:= S.FilePath;
            F.StartLine:= S.Line;
            F.StartCol := S.Col;
            F.EndLine  := S.Line;
            F.EndCol   := S.Col + 4; { length of 'case' keyword }  // dl:ok magic-literal@656e -- REVIEWED 2026-11-21 SLZ-S05: literal 4; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
            Findings.Add(F);
          end;
        finally
          Sorted.Free;
        end;
      end;
    end;
    Result:= Findings.ToArray;
  finally
    for var L in Groups.Values do L.Free;
    Groups.Free;
    Splitter.Free;
    HelperTypes.Free;
    KeyOrder.Free;
    Findings.Free;
  end;
end; // function

{ ---------------------------------------------------------------------------
  Purity v2 lint rules (spec docs\superpowers\specs\2026-09-15-interprocedural-
  purity.md section 14). BOTH read the STORED verdict the `purity` resolve
  stage wrote -- symbol_facts.effect_free / effect_summary / effect_witness --
  and neither re-derives anything. That is the whole point of shipping them
  here rather than as per-file AST checks: `separate-query-from-modifier`
  already asks the AST-only question ("does this function write a field
  somewhere in its own body") and cannot tell a PROVEN effect from an
  UNPROVEN one. effect_free = 0 with summary '?' is a binding gap, and
  reporting a gap as a defect is how a linter teaches a reader to skim.

  Both are OFF by default and OptedIn-gated in TProjectLintRules.Run.
  --------------------------------------------------------------------------- }

/// <summary>Rule 14.1: every resolved call site of a PROVEN effect-free
/// (<c>effect_free = 1</c>) value-returning routine where the call is the WHOLE
/// statement -- <c>Name(args);</c> or <c>Rcv.Name(args);</c> alone on its line.
/// Such a call cannot do anything, so discarding its result is dead code.</summary>
/// <param name="AStore">The project index; must carry the purity columns.</param>
/// <param name="AOnlyFileId">0 = every file. Otherwise only call sites IN that file are
/// judged (`lint <file>`): the routine set is still the whole store's, so the
/// answer for that file is unchanged, and no other caller file is read.</param>
/// <returns>One finding per discarded call, anchored at the call line. Empty on
/// an index whose <c>purity</c> stage has not run (every verdict is -1).</returns>
/// <remarks>THE SUMMARY DECIDES, NEVER "is a function": a routine that returns a
/// value AND fills an out parameter has summary <c>p&lt;k&gt;</c>, is not
/// effect-free, and therefore never fires -- which is what keeps the ordinary
/// out-parameter idiom out of the report. Statement position comes from a
/// BALANCED scan of the source line, never from "the line ends in a semicolon"
/// (spec 14.1's named false positive), and the name must begin a dotted segment
/// so <c>OtherTwice(3);</c> cannot be read as a call to <c>Twice</c>. A call
/// bound to a virtual method runs whichever override the object has, so the
/// method AND all its overrides must be proven effect-free; an
/// <c>inherited Name;</c> call dispatches to nothing and is judged by the
/// method alone. Never raises; an unreadable file yields no finding for its
/// call sites.</remarks>
function CollectDiscardedEffectFreeResult(const AStore: ISymbolStore; AOnlyFileId: Int64): TArray<TLintFinding>;
const
  CInheritedKw = 'inherited ';
  { A receiver may only be a dotted chain of identifiers. }
  { A preceding CODE line ending in one of these opens a NEW statement on the
    line after it. Anything else -- an operator, a comma, an open parenthesis,
    a bare identifier -- is a CONTINUATION. }
  CBoundaryWords: array[0..8] of string =
    ('begin', 'then', 'else', 'do', 'repeat', 'try', 'finally', 'except', 'of');
  CEffectFreeProven = 1;
var
  Findings : TList<TLintFinding>;
  Facts    : TDictionary<Int64, TSymbolFacts>;
  LineCache: TDictionary<string, TArray<string>>;
  FileIdOf : TDictionary<string, Int64>;

  function LinesOf(const APath: string): TArray<string>;
  const
    MOST_KEPT_FILES = 500;
  begin
    if not LineCache.TryGetValue(APath, Result) then
    begin
      try
        Result:= ReadSourceFileLines(APath);
      except  // dl:ok bare-except@4381 -- deliberately bare: naming a class would have to enumerate every way TFile.ReadAllLines can fail, and the one it missed would abort the whole lint run over one unreadable file
        { A source file that vanished or cannot be read since indexing costs
          this rule its finding for that file and nothing else. There is no
          diagnostic to raise here -- the caller treats nil as "no line to
          judge" and stays silent, which is the conservative answer for a
          rule that reports dead code. The except is DELIBERATELY bare: naming
          a class would have to enumerate every way TFile.ReadAllLines can
          fail, and the one it missed would abort the whole lint run. }
        Result:= nil;
      end;
      if LineCache.Count >= MOST_KEPT_FILES then LineCache.Clear;
      LineCache.Add(APath, Result);
    end;
  end;

  { The code part of ALine: everything before the first comment opener that is
    not inside a string literal. A BRACE comment matters as much as a '//' one
    -- a trailing brace-comment note is the house style on exactly the kind of
    line this rule judges, and cutting only at '//' would silently under-report. }
  function StatementText(const ALine: string): string;
  var
    I: Integer;
  begin
    I:= 1;
    while I <= Length(ALine) do
    begin
      case ALine[I] of
        '''':
          begin
            Inc(I);
            while (I <= Length(ALine)) and (ALine[I] <> '''') do Inc(I);
          end;
        '{': Exit(Trim(Copy(ALine, 1, I - 1)));
        '/':
          if (I < Length(ALine)) and (ALine[I + 1] = '/') then
            Exit(Trim(Copy(ALine, 1, I - 1)));
        '(':
          if (I < Length(ALine)) and (ALine[I + 1] = '*') then
            Exit(Trim(Copy(ALine, 1, I - 1)));
      end;
      Inc(I);
    end;
    Result:= Trim(ALine);
  end;

  { True when a statement can BEGIN at ALineNo -- the nearest preceding
    non-blank CODE line ends at a statement boundary.

    THIS IS THE LINE-WRAP GATE, and without it the rule reports results that
    are USED:

        X := A +
          Twice(3);

    The second line ALONE trims to `Twice(3);` and passes every whole-statement
    test there is, including the balanced-tail scan -- that scan defeats a
    TRAILING operand (`Twice(3) + 1;`), never a LEADING continuation. Only the
    previous line can tell the two apart, and a proven effect-free routine is
    precisely what turns up inside a wrapped expression, so this is the common
    shape rather than an exotic one.

    Conservative by construction: no preceding code line, or an ending this
    cannot classify, answers False and the rule stays silent. Under-reporting a
    discarded call costs nothing; reporting a used result is the one thing that
    makes a reader stop trusting the whole report. }
  { 1.67 L5-LINTFIX (INBOX lint-ifexpr-else-eol-discarded-result): True when the `then` / `else` that ends
    code line ALineNo belongs to a Delphi 13 if-EXPRESSION, not an if-statement -- `Result := if C then A else`
    followed by the else-value on the next line. The text from ALineNo back to the previous `;`-terminated
    line (at most CIfExprLookBack code lines) is joined and searched for an `if` that follows `:=`, an open
    bracket, a comma or an operator: the positions where only an expression can stand. Without this the
    else-value read as a fresh statement and its USED result was reported discarded. }
  function EndsInIfExpression(const ALines: TArray<string>; ALineNo: Integer): Boolean;
  const
    CIfExprLookBack = 20;
    CIfExprRe = '(:=|[(\[,=<>+\-*/])\s*if\b';
  var
    Joined: string ;
    Seen  : Integer;
  begin
    Joined:= '';
    Seen:= 0;
    for var I:= ALineNo downto 1 do
    begin
      var S: string:= StatementText(ALines[I - 1]);
      if S = '' then Continue;
      if (I < ALineNo) and (S[Length(S)] = ';') then Break;
      Joined:= S + ' ' + Joined;
      Inc(Seen);
      if Seen >= CIfExprLookBack then Break;
    end;
    Result:= TRegEx.IsMatch(Joined, CIfExprRe, [roIgnoreCase]);
  end;

  function StartsNewStatement(const ALines: TArray<string>; ALineNo: Integer): Boolean;
  var
    I, W: Integer;
    S   : string ;
  begin
    for I:= ALineNo - 1 downto 1 do
    begin
      S:= StatementText(ALines[I - 1]);
      if S = '' then Continue;                 { blank, or comment-only }
      { ';' ends a statement; ':' ends a label or a case arm. }
      if CharInSet(S[Length(S)], [';', ':']) then Exit(True);
      { Otherwise only a boundary KEYWORD will do, and only when the line
        actually ends in an identifier. A `then` / `else` of an if-EXPRESSION
        continues the expression (EndsInIfExpression). }
      W:= Length(S);
      while (W > 0) and IsNameChar(S[W]) do Dec(W);
      if W < Length(S) then
        for var B in CBoundaryWords do
          if SameText(Copy(S, W + 1, MaxInt), B) then
            Exit(not (MatchText(B, ['then', 'else']) and EndsInIfExpression(ALines, I)));
      Exit(False);
    end;
    Result:= False;
  end;

  { The call's own tail, starting at AFrom -- the character just past the name.
    True when nothing follows (a bare `Name;`), or when a '(' opens there and
    its MATCHING ')' is the last character of S. The match is balanced and
    string-aware on purpose: `Twice(3) + 1;` closes early and is an expression,
    not a discarded call, and a naive "does it end in ')'" test would take it. }
  function CallTailEndsStatement(const S: string; AFrom: Integer): Boolean;
  var
    I, Depth: Integer;
  begin
    if AFrom > Length(S) then Exit(True);          { bare `Name;` }
    if S[AFrom] <> '(' then Exit(False);
    Depth:= 0;
    I:= AFrom;
    while I <= Length(S) do
    begin
      case S[I] of
        '(': Inc(Depth);
        ')':
          begin
            Dec(Depth);
            if Depth = 0 then Exit(I = Length(S));
          end;
        '''':
          begin
            Inc(I);
            while (I <= Length(S)) and (S[I] <> '''') do Inc(I);
          end;
      end;
      Inc(I);
    end;
    Result:= False;
  end;

  { True when ALine is exactly `[Rcv.]Name[(balanced)];` plus an optional
    trailing comment. }
  function IsWholeStatement(const ALine, AName: string): Boolean;
  var
    S   : string ;
    P, I: Integer;
  begin
    S:= StatementText(ALine);
    if (S = '') or (S[Length(S)] <> ';') then Exit(False);
    S:= Trim(Copy(S, 1, Length(S) - 1));
    if StartsText(CInheritedKw, S) then
      S:= Trim(Copy(S, Length(CInheritedKw) + 1, MaxInt));
    P:= Pos(LowerCase(AName), LowerCase(S));
    if P = 0 then Exit(False);
    { The name must START a dotted segment. Without this, `MyTwice(3);` matches
      `Twice` with a receiver of 'My' -- every character of which is a legal
      identifier character, so the loop below would wave it through. }
    if (P > 1) and (S[P - 1] <> '.') then Exit(False);
    for I:= 1 to P - 1 do
      if not (IsNameChar(S[I]) or (S[I] = '.')) then Exit(False);
    Result:= CallTailEndsStatement(S, P + Length(AName));
  end;

  { True when an override of ASymbolId, at any depth, is not proven effect-free. }
  function OverrideMayAct(ASymbolId: Int64; ASeen: TList<Int64>): Boolean;
  begin
    Result:= False;
    if ASeen.Contains(ASymbolId) then Exit;
    ASeen.Add(ASymbolId);
    for var Link: TDispatchLink in AStore.FindDispatchLinks(ASymbolId, False) do
    begin
      var OverFacts: TSymbolFacts;
      if not Facts.TryGetValue(Link.OtherId, OverFacts) or (OverFacts.EffectFree <> CEffectFreeProven) or
         OverrideMayAct(Link.OtherId, ASeen) then Exit(True);
    end;
  end;

  { 2.8: the proof of ASym does not hold for every caller: it calls a virtual method whose override may act or that has
    no body at all (an abstract one), directly or through calls of its own. }
  function DispatchesToAct(const ASym: TSymbol; ADepth: Integer): Boolean;
  const
    MAX_DEPTH = 4;
  begin
    Result:= False;
    if ADepth > MAX_DEPTH then Exit;
    for var Edge: TCallEdge in AStore.GetCallEdgesFromSymbol(ASym.Id) do
    begin
      if (Edge.TargetSymbolId = 0) or (Edge.TargetSymbolId = ASym.Id) then Continue;
      var Target: TSymbol:= AStore.GetSymbolById(Edge.TargetSymbolId);
      if Target.IsVirtual then
      begin
        if Target.ImplStartLine <= 0 then Exit(True);
        var Seen: TList<Int64>:= TList<Int64>.Create;
        try
          if OverrideMayAct(Target.Id, Seen) then Exit(True);
        finally
          Seen.Free;
        end;
      end;
      if DispatchesToAct(Target, ADepth + 1) then Exit(True);
    end;
  end;

  { 2.8: ASym may act in a way its facts do not show: a nested routine writes variables of its host, a pointer or
    untyped parameter is a door to foreign memory, and Inc or Delete is the System routine when a method of that name is
    not what the caller means. }
  { A virtual method that only answers a constant. }
  function IsEmptyHook(const ASym: TSymbol): Boolean;
  begin
    if not ASym.IsVirtual then Exit(False);
    var Lines: TArray<string>:= LinesOf(AStore.GetFilePath(ASym.FileId));
    if (ASym.ImplStartLine <= 0) or (ASym.ImplEndLine > Length(Lines)) then Exit(False);
    Result:= TRegEx.IsMatch(string.Join(sLineBreak, Copy(Lines, ASym.ImplStartLine - 1, ASym.ImplEndLine - ASym.ImplStartLine + 1)),
      '\bbegin\s*(?:Result\s*:=\s*(?:True|False|nil|-?\d+|'''')\s*;?\s*)?end\b', [roIgnoreCase]);
  end;

  { A pointer parameter is a door to foreign memory when a call gets it or what it points to: Move(X, P^, 4). Reading P[0] or
    P^.X is none; a write through it is in the facts already. }
  function HandsPointerOn(const ASym: TSymbol; const ABody: string): Boolean;
  begin
    Result:= False;
    for var Names: TMatch in TRegEx.Matches(ASym.Signature, '(\w+(?:\s*,\s*\w+)*)\s*:\s*(?:P[A-Z]\w*|Pointer|\^\w+)\s*[;)=]') do
      for var Name: string in Names.Groups[1].Value.Split([',']) do
        if TRegEx.IsMatch(ABody.Substring(Max(0, ABody.IndexOf('begin'))), '\w\s*\((?:[^;]*[(,])?\s*@?' + Trim(Name) + '\b\s*\^?\s*[,)]', [roIgnoreCase]) then Exit(True);
  end;

  { 2.9 W52: a part of ASym this build leaves out may act: it holds more than stores into Result or a parameter, of values made of
    numbers, texts, parameters and Result. Any other name may be a call. }
  function OtherBuildMayAct(const ASym: TSymbol): Boolean;

    function IsOwn(const AName: string): Boolean;
    begin
      Result:= MatchText(AName, ['Result', ASym.Name]) or
        TRegEx.IsMatch(ASym.Signature, '(?<!\bvar\s)(?<!\bout\s)\b' + AName + '\b[\w\s,]*:', [roIgnoreCase]);
    end;

    function OnlyOwn(const AValue: string): Boolean;
    begin
      for var Name: TMatch in TRegEx.Matches(AValue, '(?<![\w$])[A-Za-z_]\w*') do
        if not IsOwn(Name.Value) and not MatchText(Name.Value, ['True', 'False', 'nil', 'div', 'mod', 'and', 'or', 'not']) then Exit(False);
      Result:= True;
    end;

  begin
    var Code: string:= TAstParseCache.InactiveText(AStore.GetFilePath(ASym.FileId), ASym.ImplStartLine, ASym.ImplEndLine);
    Code:= TRegEx.Replace(Code, '//[^\r\n]*|\{[^}]*\}|\(\*[\s\S]*?\*\)|''[^''\r\n]*''', ' ');
    for var Store: TMatch in TRegEx.Matches(Code, '(?<![\w.])(\w+)\s*:=([^;]*);', [roIgnoreCase]) do
      if IsOwn(Store.Groups[1].Value) and OnlyOwn(Store.Groups[2].Value) then Code:= Code.Replace(Store.Value, ' ');
    Result:= not TRegEx.IsMatch(Code, '^\s*(?:inline\s*;\s*)*$', [roIgnoreCase]);
  end;

  { 2.8: what the text of the routine tells: it changes a container through a member call, the compiler chooses between two
    bodies (IFDEF), or it is the empty hook of a virtual method (Result := True), which an override calls by habit. No hook when every
    override the index knows is proven to do nothing. }
  function BodyTells(const ASym: TSymbol): Boolean;
  begin
    var Lines: TArray<string>:= LinesOf(AStore.GetFilePath(ASym.FileId));
    if (ASym.ImplStartLine <= 0) or (ASym.ImplEndLine > Length(Lines)) then Exit(False);
    var Body: string:= string.Join(sLineBreak, Copy(Lines, ASym.ImplStartLine - 1, ASym.ImplEndLine - ASym.ImplStartLine + 1));
    Body:= TRegEx.Replace(Body, '\{\$IFDEF[^}]*\}\s*inline\s*;\s*\{\$ENDIF[^}]*\}', '', [roIgnoreCase]); { a directive only, the body is the same }
    Result:= TRegEx.IsMatch(Body, '\.\s*(?:Insert|Add|AddObject|Delete|Remove|Clear)\s*(?:\(|;)', [roIgnoreCase])
      or (TRegEx.IsMatch(Body, '\{\$IF', [roIgnoreCase]) and OtherBuildMayAct(ASym))
      or HandsPointerOn(ASym, Body);
    if Result or not IsEmptyHook(ASym) then Exit;
    var Seen: TList<Int64>:= TList<Int64>.Create;
    try
      Result:= (AStore.FindDispatchLinks(ASym.Id, False) = nil) or OverrideMayAct(ASym.Id, Seen);
    finally
      Seen.Free;
    end;
  end;

  function MayActUnseen(const ASym: TSymbol): Boolean;
  const
    SYSTEM_NAMES: array[0..7] of string = ('Inc', 'Dec', 'Insert', 'Delete', 'Include', 'Exclude', 'New', 'Dispose');
  begin
    if MatchText(ASym.Name, SYSTEM_NAMES) or BodyTells(ASym) then Exit(True);
    if (ASym.ParentId > 0) and
      (AStore.GetSymbolById(ASym.ParentId).Kind in [skMethod, skProcedure, skFunction, skConstructor, skDestructor]) then Exit(True);
    { an overload that calls its sibling: the proof takes that call for a recursion }
    for var Sibling: TSymbol in AStore.FindSymbolsByExactName(ASym.Name) do
    begin
      var SiblingFacts: TSymbolFacts;
      if (Sibling.Id <> ASym.Id) and SameText(Sibling.QualifiedName, ASym.QualifiedName) and (Sibling.FileId = ASym.FileId) and
        not (Facts.TryGetValue(Sibling.Id, SiblingFacts) and (SiblingFacts.EffectFree = CEffectFreeProven)) then Exit(True);
    end;
    Result:= DispatchesToAct(ASym, 0);
  end;

begin
  Findings := TList<TLintFinding>.Create;
  Facts    := TDictionary<Int64, TSymbolFacts>.Create;
  LineCache:= TDictionary<string, TArray<string>>.Create;
  { FindResolvedCallers hands back a PATH, not a file id, and a finding that
    carries only a path makes every consumer re-resolve it. One pass over the
    file table fills the other half. }
  FileIdOf := TDictionary<string, Int64>.Create(TIStringComparer.Ordinal);
  try
    for var Fi in AStore.GetAllFileIds do
      FileIdOf.AddOrSetValue(AStore.GetFilePath(Fi), Fi);
    for var F in PurityAllFacts(AStore) do Facts.AddOrSetValue(F.SymbolId, F);
    for var Sym in PurityRoutines(AStore) do
    begin
      TAstParseCache.ClearAbove;
      var SF: TSymbolFacts;
      if not Facts.TryGetValue(Sym.Id, SF) or (SF.EffectFree <> CEffectFreeProven) then Continue;
      { Value-returning, from the STORED row: the kind the extractor assigned
        for a free routine, and the indexed signature's own shape for a method
        (a class function is indexed as skMethod, and a PARAMETERLESS function's
        signature is ': Integer' -- which is why a `'):'` substring test would
        silently skip every one of them). }
      if (Sym.Kind <> skFunction) and (not SignatureDeclaresReturn(Sym.Signature)) then Continue;
      var DispatchActs: Boolean:= False;
      if Sym.IsVirtual then
      begin
        var Seen: TList<Int64>:= TList<Int64>.Create;
        try
          DispatchActs:= OverrideMayAct(Sym.Id, Seen);
        finally
          Seen.Free;
        end;
      end;
      var Unseen: Integer:= -1; { unknown until a discarded call makes it worth the look }
      for var C in ResolvedCallsOnly(AStore.FindResolvedCallers(Sym.Id)) do
      begin
        if (C.FullPath = '') or (C.CallSiteLine <= 0) then Continue;
        var CFid: Int64;
        if not FileIdOf.TryGetValue(C.FullPath, CFid) then CFid:= 0;
        if (AOnlyFileId > 0) and (CFid <> AOnlyFileId) then Continue;
        var L: TArray<string>:= LinesOf(C.FullPath);
        if (L = nil) or (C.CallSiteLine > Length(L)) then Continue;
        if not StartsNewStatement(L, C.CallSiteLine) then Continue;
        if not IsWholeStatement(L[C.CallSiteLine - 1], Sym.Name) then Continue;
        if DispatchActs and not StartsText(CInheritedKw, StatementText(L[C.CallSiteLine - 1])) then Continue;
        if Unseen < 0 then Unseen:= Ord(MayActUnseen(Sym));
        if Unseen = 1 then Break;
        { 2.8: inherited Ready; calls the empty hook by habit }
        if StartsText(CInheritedKw, StatementText(L[C.CallSiteLine - 1])) and IsEmptyHook(Sym) then Continue;
        var Fd: TLintFinding:= Default(TLintFinding);
        Fd.RuleId    := 'discarded-effect-free-result';
        Fd.FilePath  := C.FullPath;
        Fd.FileId    := CFid;
        Fd.StartLine := C.CallSiteLine;
        Fd.EndLine   := C.CallSiteLine;
        Fd.StartCol  := 1;
        Fd.EndCol    := Fd.StartCol + Length(Sym.Name);
        Fd.Severity  := 'info';
        Fd.SymbolName:= Sym.Name;
        { The EVIDENCE travels with the finding, as it does for 14.2's witness:
          a reader must be able to see WHY the call is claimed to do nothing
          without re-running the resolve stage. An empty summary is the proof
          of purity, so it is printed rather than omitted. }
        Fd.Message   := Format(
          'Result of effect-free %s is discarded -- the call does nothing ' +
          '(effect_free=1, effect_summary ''%s'')',
          [Sym.QualifiedName, SF.EffectSummary]);
        Findings.Add(Fd);
      end;
    end;
    Result:= Findings.ToArray;
  finally
    FileIdOf.Free;
    LineCache.Free;
    Facts.Free;
    Findings.Free;
  end;
end; // function

/// <summary>Rule 14.2: a routine named <c>Get*</c>/<c>Is*</c>/<c>Has*</c>/
/// <c>Find*</c>/<c>Can*</c>/<c>Should*</c> whose STORED summary carries
/// <c>g</c>, <c>h</c> or <c>s</c> -- a PROVEN escaping effect. It asks a
/// question and also changes something.</summary>
/// <param name="AStore">The project index; must carry the purity columns.</param>
/// <param name="ALibraryStore">The library index, asked about the library calls of a memo; nil without one.</param>
/// <returns>One finding per routine, anchored at its declaration line.</returns>
/// <remarks>A summary that is only <c>?</c> (a binding gap) or only
/// <c>p&lt;k&gt;</c> (a written parameter, i.e. a declared out/var contract)
/// NEVER fires, and a routine the 7.3 local-table gate marked incomplete is
/// <c>?</c> and therefore never fires either. This is the axis on which it
/// differs from the AST-only <c>separate-query-from-modifier</c>, which ships
/// beside it unchanged by deliberate ruling. Three more cases never fire: a
/// routine with no return type (`GetDataFrom(Value)` copies in; it answers
/// nothing); a summary of <c>g</c> whose witness is a read (`reads SQL ...`, or
/// `touches ...` with no `transactions:`, since the purity stage scores any
/// touch as <c>g</c> and stores no direction); a witness that names a binding
/// gap (`(unbound`), because the finding could not show its evidence. The stored
/// witness is the FIRST one only, so a real effect behind such a witness is missed:
/// absence over a wrong finding. 2.3 CQSMEMO23: a routine whose every proven effect is a lazy MEMO of its own
/// state (RoutineAtWritesOnlyMemo: guarded write, not self-reading, read back by the answer) or a SQL read, with
/// no heap / parameter write, no touch or SQL write as its first witness and every resolved callee with a proven
/// effect passing the same test, never fires either (HasNocaseNameIndex: memo + SELECT). 2.4 CQSTAIL24: a keyed CACHE
/// memo counts as such a memo -- an insert into the routine's own cache field under a same-key probe of it, the answer
/// read back from it (RoutineAtWritesOnlyMemo) -- and the cache's own Add / AddOrSetValue / TryAdd / TryGetValue /
/// ContainsKey edges on that field are not followed (unless the member writes global state or frees storage); the
/// cache beside any other write still fires. 2.6 EFFRULE26-2: a routine side-effect-in-short-circuit accepts as a memo
/// (WritesOnlyOwnMemo: a batch fill behind one probe, a cycle of cached routines) never fires either. Never
/// raises.</remarks>
function CollectQueryNameWithEffect(const AStore, ALibraryStore: ISymbolStore): TArray<TLintFinding>;
const
  CEffectFreeNotProven = 0;
var
  Findings : TList<TLintFinding>;
  Facts    : TDictionary<Int64, TSymbolFacts>;
  RefRecv  : TDictionary<Int64, string>;  { ref id -> receiver text, files in RecvFiles only }
  RecvFiles: TDictionary<Int64, Boolean>;

  { A prefix counts only when the next character starts a NEW word, so `Canvas`,
    `Island` and `Finder` are not questions. }
  function QueryNamed(const AName: string): Boolean;
  const
    CPrefixes : array[0..5] of string = ('Get', 'Is', 'Has', 'Find', 'Can', 'Should');
    CWordStart: TSysCharSet = ['A'..'Z', '_'];
  begin
    for var P in CPrefixes do
      if StartsText(P, AName) and (Length(AName) > Length(P)) and
         CharInSet(AName[Length(P) + 1], CWordStart) then
        Exit(True);
    Result:= False;
  end;

  { `(A: T): R` has a return type, `(A: T)` and an empty signature do not. }
  function ReturnsValue(const ASignature: string): Boolean;
  begin
    var P: Integer:= LastDelimiter(':)', ASignature);
    Result:= (P > 0) and (ASignature[P] = ':');
  end;

  { Does the stored witness show a change? See the remarks above. }
  function WitnessShowsChange(const ASum: TEffectSummary; const AWitness: string): Boolean;
  const
    CGapMark  = '(unbound';
    CSqlRead  = 'reads SQL ';
    CTouches  = 'touches ';
    CTxnMark  = 'transactions:';
  begin
    if ContainsStr(AWitness, CGapMark) then Exit(False);
    if ASum.Flags * [efHeap, efSelfFields] <> [] then Exit(True);
    Result:= not (StartsStr(CSqlRead, AWitness) or
      (StartsStr(CTouches, AWitness) and not ContainsStr(AWitness, CTxnMark)));
  end;

  { 2.3 CQSMEMO23: is every PROVEN effect a lazy memo or a SQL read? No heap or parameter write; a first witness
    that is no touch and no SQL write (the purity stage adds touches, SQL writes, SQL reads and field writes in that
    order, so a `reads SQL` / `writes field` first witness means the routine itself touches nothing and writes no
    SQL); every own non-local write a memo (RoutineAtWritesOnlyMemo, which also refuses SQL-writing text); and every
    resolved callee with a proven effect passes the same test. A cycle or a chain past CMaxDepth answers False. }
  { 2.4 CQSTAIL24: is AEdge a cache's own insert / probe member (Add, AddOrSetValue, TryAdd, TryGetValue,
    ContainsKey) called on a cache root the AST memo test accepted (`FCache` / `Self.FCache` exactly), with no global
    or heap effect of its own? Its field write IS the proven memo write; its out-parameter write lands where the AST
    test already checked (Result or a local). }
  function IsCacheMemberEdge(const AEdge: TCallEdge; AFileId: Int64; const ACallee: TSymbol;
    const ACalleeSum: TEffectSummary; const ACacheRoots: TArray<string>): Boolean;
  const
    CCacheMembers: array[0..4] of string = ('Add', 'AddOrSetValue', 'TryAdd', 'TryGetValue', 'ContainsKey');
    CSelfDot = 'self.';
  begin
    if (Length(ACacheRoots) = 0) or (ACalleeSum.Flags * [efGlobal, efHeap] <> []) or
       not MatchText(ACallee.Name, CCacheMembers) then Exit(False);
    { GetCallEdgesFromSymbol carries no receiver text: read the refs of the file once }
    if not RecvFiles.ContainsKey(AFileId) then
    begin
      RecvFiles.Add(AFileId, True);
      for var R: TReference in AStore.GetReferencesFromFile(AFileId) do RefRecv.AddOrSetValue(R.Id, R.ReceiverText);
    end;
    var Recv: string;
    if not RefRecv.TryGetValue(AEdge.RefId, Recv) then Exit(False);
    Recv:= LowerCase(Trim(Recv));
    if StartsStr(CSelfDot, Recv) then Recv:= Copy(Recv, Length(CSelfDot) + 1, MaxInt);
    Result:= MatchStr(Recv, ACacheRoots);
  end;

  function OnlyMemoOrRead(const ASym: TSymbol; const ASum: TEffectSummary; const AWitness: string;
    ADepth: Integer): Boolean;
  const
    CMaxDepth = 8;
    CSqlRead  = 'reads SQL ';
    CSqlWrite = 'writes SQL ';
    CTouches  = 'touches ';
  begin
    if (efHeap in ASum.Flags) or (Length(ASum.Params) > 0) or (ADepth > CMaxDepth) then Exit(False);
    if StartsStr(CTouches, AWitness) or StartsStr(CSqlWrite, AWitness) then Exit(False);
    var CacheRoots: TArray<string>;
    if not RoutineAtWritesOnlyMemo(AStore.GetFilePath(ASym.FileId), ASym.ImplStartLine, CacheRoots) then Exit(False);
    for var E in AStore.GetCallEdgesFromSymbol(ASym.Id) do
    begin
      var CF: TSymbolFacts;
      if (E.TargetSymbolId = ASym.Id) or not Facts.TryGetValue(E.TargetSymbolId, CF) then Continue;
      var CSum: TEffectSummary:= TEffectSummary.Decode(CF.EffectSummary);
      if (CSum.Flags * [efGlobal, efHeap, efSelfFields] = []) and (Length(CSum.Params) = 0) then Continue;
      if (CSum.Flags * [efHeap, efSelfFields] = []) and (Length(CSum.Params) = 0) and
         StartsStr(CSqlRead, CF.EffectWitness) then Continue;
      var CSym: TSymbol:= AStore.GetSymbolById(E.TargetSymbolId);
      if CSym.Id <> E.TargetSymbolId then Exit(False);
      if IsCacheMemberEdge(E, ASym.FileId, CSym, CSum, CacheRoots) then Continue;
      if not OnlyMemoOrRead(CSym, CSum, CF.EffectWitness, ADepth + 1) then Exit(False);
    end;
    Result:= True;
  end;

begin
  Findings:= TList<TLintFinding>.Create;
  Facts   := TDictionary<Int64, TSymbolFacts>.Create;
  RefRecv  := TDictionary<Int64, string>.Create;
  RecvFiles:= TDictionary<Int64, Boolean>.Create;
  var Effects: TEffects:= TEffects.Create(AStore, ALibraryStore,
    function(const ARoutine: TSymbol): Boolean
    begin
      Result:= WritesOnlyOwnMemo(AStore, Facts, ARoutine, ALibraryStore);
    end);
  try
    for var F in PurityAllFacts(AStore) do Facts.AddOrSetValue(F.SymbolId, F);
    for var Sym in PurityRoutines(AStore) do
    begin
      TAstParseCache.ClearAbove;
      if (not QueryNamed(Sym.Name)) or (not ReturnsValue(Trim(Sym.Signature))) then Continue;
      var SF: TSymbolFacts;
      if not Facts.TryGetValue(Sym.Id, SF) or (SF.EffectFree <> CEffectFreeNotProven) then Continue;
      { 2.14: the stored fact has a gap where the routine calls a method of an object it holds that changes that object }
      var Found: TSymbolFacts;
      if not Effects.FactsForBody(Sym, SF, Found) then Continue;
      var IsThroughObject: Boolean:= Found.EffectWitness <> SF.EffectWitness;
      SF:= Found;
      var Sum: TEffectSummary:= TEffectSummary.Decode(SF.EffectSummary);
      if Sum.Flags * [efGlobal, efHeap, efSelfFields] = [] then Continue;
      if not WitnessShowsChange(Sum, SF.EffectWitness) then Continue;
      if not IsThroughObject and (OnlyMemoOrRead(Sym, Sum, SF.EffectWitness, 0) or WritesOnlyOwnMemo(AStore, Facts, Sym, ALibraryStore)) then Continue;
      var Fd: TLintFinding:= Default(TLintFinding);
      Fd.RuleId    := 'query-name-with-effect';
      Fd.FileId    := Sym.FileId;
      Fd.FilePath  := AStore.GetFilePath(Sym.FileId);
      Fd.StartLine := Sym.StartLine;
      Fd.EndLine   := Sym.StartLine;
      Fd.StartCol  := Sym.StartCol;
      Fd.EndCol    := Sym.StartCol + Length(Sym.Name);
      Fd.Severity  := 'info';
      Fd.SymbolName:= Sym.Name;
      Fd.Message   := Format('%s answers a question and also has an effect: %s',
                             [Sym.QualifiedName, SF.EffectWitness]);
      Findings.Add(Fd);
    end;
    Result:= Findings.ToArray;
  finally
    Effects.Free;
    RecvFiles.Free;
    RefRecv.Free;
    Facts.Free;
    Findings.Free;
  end;
end; // function

/// <summary>INBOX 2026-09-23 rule 4: a resolved call inside the arguments of
/// <c>Assert(Cond[, Msg])</c> to a routine with a PROVEN effect --
/// <c>effect_free = 0</c> and a stored summary carrying <c>g</c>, <c>h</c>,
/// <c>s</c> or <c>p&lt;k&gt;</c>. Release builds compile Assert out (the
/// <c>C-</c> switch), so that effect happens in Debug only.</summary>
/// <param name="AStore">The project index; must carry the purity columns.</param>
/// <returns>One finding per (call line, callee), anchored at the call line; the
/// message names the callee, its effect summary and its effect witness. Empty
/// on an index whose <c>purity</c> stage has not run.</returns>
/// <remarks>ABSENCE OVER A WRONG FINDING. A summary that is only <c>?</c> (a
/// binding gap), an unbound callee (no call_edges row), an <c>ambiguous</c> edge
/// and a bound-usage row (no call edge at all) never fire. Only the direct call
/// is judged; the stored summary is already interprocedural. A call edge carries
/// a LINE, not a column, so the line is scanned (comment- and string-aware,
/// balanced across a wrapped Assert of up to 20 lines above it) and the call
/// fires only when EVERY code occurrence of the callee's name on that line lies
/// inside an open <c>Assert(</c> -- a same-line call outside the Assert
/// silences it. A bare or <c>System.</c>-qualified <c>Assert</c> counts, a
/// <c>Rcv.Assert</c> does not, and a project that declares its own routine named
/// <c>Assert</c> gets no findings at all, because its bare call may bind there
/// and is not compiled out. Never raises; an unreadable file yields no finding
/// for its call sites.</remarks>
function CollectAssertWithSideEffect(const AStore, ALibraryStore: ISymbolStore): TArray<TLintFinding>;
const
  CConfidenceCertain   = 'certain';
  CAssertName          = 'Assert';
  CSystemName          = 'System';
  { How far above the call line an Assert( may open (a wrapped argument list). }
  CWindowLines         = 20;
var
  Findings : TList<TLintFinding>;
  Facts    : TDictionary<Int64, TSymbolFacts>;
  LineCache: TDictionary<string, TArray<string>>;
  FileIdOf : TDictionary<string, Int64>;
  Seen     : TDictionary<string, Boolean>;

  function LinesOf(const APath: string): TArray<string>;
  const
    MOST_KEPT_FILES = 500;
  begin
    if not LineCache.TryGetValue(APath, Result) then
    begin
      try
        Result:= ReadSourceFileLines(APath);
      except  // dl:ok bare-except@8ac3 -- deliberately bare, as in CollectDiscardedEffectFreeResult: one unreadable file must cost its own findings, never abort the lint run
        Result:= nil;
      end;
      if LineCache.Count >= MOST_KEPT_FILES then LineCache.Clear;
      LineCache.Add(APath, Result);
    end;
  end;

  { True when AName occurs as a whole identifier in the CODE of line ALineNo at
    least once, and every such occurrence sits inside an open Assert( argument
    list. The scan starts CWindowLines above so a wrapped Assert is seen open;
    brace and (* *) comments carry across lines, '//' and strings do not. }
  function OnlyInsideAssert(const ALines: TArray<string>; ALineNo: Integer;
    const AName: string): Boolean;
  var
    Frames      : TList<Boolean>;
    AssertOpen  : Integer;
    InBrace     : Boolean;
    InStar      : Boolean;
    NextIsAssert: Boolean;
    LastWord    : string;
    LastSig     : Char;
    Inside      : Integer;
    Outside     : Integer;

    { Consumes comment text at S[I]: the rest of an open brace or (* *)
      comment, or a new opener. True when I was advanced past non-code. }
    function SkipComment(const S: string; var I: Integer): Boolean;
    begin
      Result:= True;
      if InBrace then
        InBrace:= S[I] <> '}'
      else if InStar then
      begin
        if (S[I] = '*') and (I < Length(S)) and (S[I + 1] = ')') then
        begin
          InStar:= False;
          Inc(I);
        end;
      end
      else if S[I] = '{' then
        InBrace:= True
      else if (I < Length(S)) and (S[I] = '/') and (S[I + 1] = '/') then
        I:= Length(S)
      else if (I < Length(S)) and (S[I] = '(') and (S[I + 1] = '*') then
      begin
        InStar:= True;
        Inc(I);
      end
      else
        Exit(False);
      Inc(I);
    end;

    { Reads the identifier at S[I], leaving I just past it. A qualified Assert
      is System.Assert or somebody else's method. }
    procedure TakeWord(const S: string; var I: Integer; AOnCallLine: Boolean);
    begin
      var W: Integer:= I;
      while (I <= Length(S)) and IsNameChar(S[I]) do Inc(I);
      var Word: string:= Copy(S, W, I - W);
      NextIsAssert:= SameText(Word, CAssertName) and
        ((LastSig <> '.') or SameText(LastWord, CSystemName));
      if AOnCallLine and SameText(Word, AName) then
        if AssertOpen > 0 then Inc(Inside) else Inc(Outside);
      LastWord:= Word;
      LastSig := 'a';
    end;

    procedure TakeParen(ACh: Char);
    begin
      if ACh = '(' then
      begin
        Frames.Add(NextIsAssert);
        if NextIsAssert then Inc(AssertOpen);
      end
      else if Frames.Count > 0 then
      begin
        if Frames.Last then Dec(AssertOpen);
        Frames.Delete(Frames.Count - 1);
      end;
      NextIsAssert:= False;
      LastSig:= ACh;
    end;

  begin
    Frames:= TList<Boolean>.Create;
    try
      AssertOpen  := 0;
      InBrace     := False;
      InStar      := False;
      NextIsAssert:= False;
      LastWord    := '';
      LastSig     := ' ';
      Inside      := 0;
      Outside     := 0;
      for var Ln:= (if ALineNo > CWindowLines then ALineNo - CWindowLines else 1) to ALineNo do
      begin
        var S: string:= ALines[Ln - 1];
        var I: Integer:= 1;
        while I <= Length(S) do
        begin
          if SkipComment(S, I) then Continue;
          var Ch: Char:= S[I];
          if IsNameStart(Ch) then
          begin
            TakeWord(S, I, Ln = ALineNo);
            Continue;
          end;
          if Ch = '''' then
          begin
            Inc(I);
            while (I <= Length(S)) and (S[I] <> '''') do Inc(I);
          end;
          if CharInSet(Ch, ['(', ')']) then
            TakeParen(Ch)
          else if not CharInSet(Ch, [' ', #9]) then
          begin
            NextIsAssert:= False;
            LastSig:= Ch;
          end;
          Inc(I);
        end;
      end;
      Result:= (Inside > 0) and (Outside = 0);
    finally
      Frames.Free;
    end;
  end;

begin
  Findings := TList<TLintFinding>.Create;
  Facts    := TDictionary<Int64, TSymbolFacts>.Create;
  LineCache:= TDictionary<string, TArray<string>>.Create;
  FileIdOf := TDictionary<string, Int64>.Create(TIStringComparer.Ordinal);
  Seen     := TDictionary<string, Boolean>.Create;
  var Effects: TEffects:= TEffects.Create(AStore, ALibraryStore,
    function(const ARoutine: TSymbol): Boolean
    begin
      Result:= WritesOnlyOwnMemo(AStore, Facts, ARoutine, ALibraryStore);
    end);
  try
    for var Fi in AStore.GetAllFileIds do
      FileIdOf.AddOrSetValue(AStore.GetFilePath(Fi), Fi);
    for var F in PurityAllFacts(AStore) do Facts.AddOrSetValue(F.SymbolId, F);
    var Routines: TArray<TSymbol>:= PurityRoutines(AStore);
    { A project routine of its own named Assert (it has a body, so it has facts)
      may be what a bare Assert( binds to, and it is not compiled out -- in a unit that can see it (2.8). }
    var OwnAsserts: TArray<TSymbol>:= nil;
    for var R in Routines do
      if SameText(R.Name, CAssertName) then OwnAsserts:= OwnAsserts + [R];
    for var Sym in Routines + Effects.CalledWithoutBody do
    begin
      var Stored: TSymbolFacts;
      if not Facts.TryGetValue(Sym.Id, Stored) then Stored:= Default(TSymbolFacts);
      if Stored.Present and (Stored.EffectFree = 1) then Continue; { proved free }
      var SF: TSymbolFacts;
      var IsJudged: Boolean:= False;
      for var C in ResolvedCallsOnly(AStore.FindResolvedCallers(Sym.Id)) do
      begin
        { Resolved CALL edges only: Mode is '' for a call_edges row and
          'read'/'write' for a member or bound-usage row. }
        if (C.Mode <> '') or (C.Confidence <> CConfidenceCertain) then Continue;
        if (C.FullPath = '') or (C.CallSiteLine <= 0) then Continue;
        var L: TArray<string>:= LinesOf(C.FullPath);
        if (L = nil) or (C.CallSiteLine > Length(L)) then Continue;
        var Key: string:= Format('%s|%d|%d', [C.FullPath, C.CallSiteLine, Sym.Id]);
        if Seen.ContainsKey(Key) then Continue;
        Seen.Add(Key, True);
        if not OnlyInsideAssert(L, C.CallSiteLine, Sym.Name) then Continue;
        if not IsJudged then
        begin
          { 2.14: with what it changes through an object it holds, and in each known implementation of a virtual or interface method.
            Judged here: few routines are called in an Assert }
          if not Effects.FactsForCall(Sym, Stored, SF) then Break;
          var Sum: TEffectSummary:= TEffectSummary.Decode(SF.EffectSummary);
          { A PROVEN effect: '?' alone is a gap in the proof, not an effect. }
          if (Sum.Flags * [efGlobal, efHeap, efSelfFields] = []) and (Length(Sum.Params) = 0) then Break;
          IsJudged:= True;
        end;
        var CallFile: Int64;
        if (OwnAsserts <> nil) and (not FileIdOf.TryGetValue(C.FullPath, CallFile) or (InReach(AStore, CallFile, OwnAsserts) <> nil)) then Continue;
        var Fd: TLintFinding:= Default(TLintFinding);
        Fd.RuleId    := 'assert-with-side-effect';
        Fd.FilePath  := C.FullPath;
        if not FileIdOf.TryGetValue(C.FullPath, Fd.FileId) then Fd.FileId:= 0;
        Fd.StartLine := C.CallSiteLine;
        Fd.EndLine   := C.CallSiteLine;
        Fd.StartCol  := 1;
        Fd.EndCol    := Fd.StartCol + Length(Sym.Name);
        Fd.Severity  := 'warning';
        Fd.SymbolName:= Sym.Name;
        Fd.Message   := Format(
          '%s is called inside Assert and has an effect (effect_summary ''%s'': %s) ' +
          '-- release builds compile Assert out, so the effect happens in Debug only',
          [Sym.QualifiedName, SF.EffectSummary, SF.EffectWitness]);
        Findings.Add(Fd);
      end;
    end;
    Result:= Findings.ToArray;
  finally
    Effects.Free;
    Seen.Free;
    FileIdOf.Free;
    LineCache.Free;
    Facts.Free;
    Findings.Free;
  end;
end; // function

{ v156 FP-PR: WHICH CALLEE FACTS PROVE "THIS UNIT IS NEEDED FOR INLINE EXPANSION" (H2443).

  dcc expands an `inline` routine at the call site, so the CALLING unit must list every unit
  the routine's own text reaches, or it reports H2443 "Inline function 'TFDParams.GetItem' has
  not been expanded because unit 'System.Classes' is not specified in USES list". Such a unit
  is named by nothing in the caller, so unused-unit-in-uses called it a dead import (measured
  on the ORM3 server: System.Classes through TFDParams.GetItem, Data.SqlTimSt through
  TFDParam.SetAsSQLTimeStamp, Data.FmtBcd through TFDParam.SetAsFMTBCD).

  A candidate unit C in the uses list of file F is kept when some unit X, also in F's uses
  list, declares in its interface an inline routine R with BOTH:

    CALLER FACT (F may expand R) -- one of
      * F has a ref whose name is R's name;
      * R is accessor-shaped (Get<P> / Set<P>, a method of a class or record) and F has a ref
        named <P>: the property access is what expands it. The index does not store which
        accessor a property names, hence the name shape;
      * R is accessor-shaped, its class has an `indexed default` property, and F has an
        index-access ref (`Coll[I]` names no member at all).
      Matched by NAME, not by resolved id, because the usual X is a library unit: its symbols
      live in the library store and the project's refs to them stay unresolved.

    CALLEE FACT (R's text reaches C) -- one of
      * a RESOLVED ref whose enclosing symbol is R (its implementation header and body: the
        parameter and result types, every call / read / member access) lands on a symbol
        declared in C;
      * an ancestor of R's class is declared in C. `Result:= TFDParam(inherited Items[I])`
        reaches TCollection, and the library index records no ref for an `inherited` member
        access, so the heritage chain stands in for it.

  Deliberately one-sided: a same-named member elsewhere, or an inline method that never
  touches its ancestor, also keeps C. That loses a true finding; the opposite error tells the
  user to delete a unit the build needs. A NON-inline routine proves nothing (dcc needs no
  unit for its body), and X must be in F's uses list (dcc reports X itself first otherwise).

  Cost: the routine list of X is one child scan, memoised per unit; X's refs are read (one
  GetReferencesFromFile, memoised) only when a file actually triggers one of its routines,
  and nothing here runs until a unit is otherwise about to be reported. }
const
  CInlineIndexTrigger      = '#index';       { no identifier can collide with it }
  DFM_MODULE_KEY           = '#dfm:';        { + the lower-cased name before the dot of a .dfm value }
  CInlineAccessorPrefixLen = 3;              { 'Get' / 'Set' }
  CRefKindIndexAccess      = 'index-access';
  CAttributeSuffix         = 'attribute';
  CStemSep                 = ';';

type
  { One unit's inline routines. FTriggers / FOwnerOf are filled by the scan; FNeedsOf by Load. }
  TInlineUnitFacts = class
  private
    FStore   : ISymbolStore;                        { the store that holds the unit; nil = not indexed }
    FFileId  : Int64;
    FTriggers: TDictionary<string, TArray<Int64>>;  { lowercase caller-side name -> inline routine ids }
    FOwnerOf : TDictionary<Int64, Int64>;           { inline routine id -> its class / record id, 0 = unit level }
    FNeedsOf : TDictionary<Int64, string>;          { inline routine id -> ';stem;stem;' of the units its text reaches }
    FLoaded  : Boolean;
  public
    constructor Create;
    destructor Destroy; override;
  end;

  { The answer to "does an inline routine F may expand need this unit?", memoised per run.
    Not thread-safe; owned by one TProjectLintRules.Run. }
  TInlineNeeds = class
  private
    FStore   : ISymbolStore;
    FLibStore: ISymbolStore;
    FFacts   : TObjectDictionary<string, TInlineUnitFacts>;
    function FactsFor(const pUnitName: string): TInlineUnitFacts;
    class procedure Scan(const pFrom: ISymbolStore; const pUnitName: string; pFacts: TInlineUnitFacts); static;
    class procedure Load(pFacts: TInlineUnitFacts); static;
  public
    constructor Create(const pStore, pLibStore: ISymbolStore);
    destructor Destroy; override;
    { True when pCandidate is reached by an inline routine of another unit in pUses that
      pRefNames (the file's lowercase ref names, CInlineIndexTrigger for an index access) triggers. }
    function Proves(const pUses: TArray<TUnitUse>; pRefNames: TDictionary<string, Boolean>; const pCandidate: string): Boolean;
  end;

function HasDirective(const pDirectives, pWord: string): Boolean;
begin
  Result:= (' ' + LowerCase(pDirectives) + ' ').Contains(' ' + pWord + ' ');
end;

constructor TInlineUnitFacts.Create;
begin
  inherited Create;
  FTriggers:= TDictionary<string, TArray<Int64>>.Create;
  FOwnerOf := TDictionary<Int64, Int64>.Create;
  FNeedsOf := TDictionary<Int64, string>.Create;
end;

destructor TInlineUnitFacts.Destroy;
begin
  FTriggers.Free;
  FOwnerOf.Free;
  FNeedsOf.Free;
  inherited;
end;

constructor TInlineNeeds.Create(const pStore, pLibStore: ISymbolStore);
begin
  inherited Create;
  FStore   := pStore;
  FLibStore:= pLibStore;
  FFacts   := TObjectDictionary<string, TInlineUnitFacts>.Create([doOwnsValues]);
end;

destructor TInlineNeeds.Destroy;
begin
  FFacts.Free;
  inherited;
end;

function TInlineNeeds.FactsFor(const pUnitName: string): TInlineUnitFacts;
var
  Key: string;
begin
  Key:= LowerCase(pUnitName);
  if FFacts.TryGetValue(Key, Result) then Exit;
  Result:= TInlineUnitFacts.Create;
  FFacts.Add(Key, Result);
  Scan(FStore, pUnitName, Result);
  if Result.FStore = nil then Scan(FLibStore, pUnitName, Result);
end;

class procedure TInlineNeeds.Scan(const pFrom: ISymbolStore; const pUnitName: string; pFacts: TInlineUnitFacts);

  procedure AddTrigger(const pName: string; pId: Int64);
  var
    Ids: TArray<Int64>;
  begin
    if pName = '' then Exit;
    if not pFacts.FTriggers.TryGetValue(pName, Ids) then Ids:= nil;
    pFacts.FTriggers.AddOrSetValue(pName, Ids + [pId]);
  end;

  function IsInlineRoutine(const pSym: TSymbol): Boolean;
  begin
    Result:= (pSym.Kind in [skProcedure, skFunction, skMethod]) and HasDirective(pSym.Directives, 'inline');
  end;

  procedure AddMembers(const pOwner: TSymbol);
  var
    Members   : TArray<TSymbol>;
    M         : TSymbol;
    HasDefault: Boolean;
    Prefix    : string;
  begin
    Members:= pFrom.FindAllChildSymbols(pOwner.Id);
    HasDefault:= False;
    for M in Members do
      if (M.Kind = skProperty) and HasDirective(M.Directives, 'default') and HasDirective(M.Directives, 'indexed') then
        HasDefault:= True;
    for M in Members do
    begin
      if not IsInlineRoutine(M) then Continue;
      pFacts.FOwnerOf.AddOrSetValue(M.Id, pOwner.Id);
      AddTrigger(LowerCase(M.Name), M.Id);
      Prefix:= Copy(M.Name, 1, CInlineAccessorPrefixLen);
      if (Length(M.Name) <= CInlineAccessorPrefixLen) or not (SameText(Prefix, 'Get') or SameText(Prefix, 'Set')) then Continue;
      AddTrigger(LowerCase(Copy(M.Name, CInlineAccessorPrefixLen + 1, MaxInt)), M.Id);
      if HasDefault then AddTrigger(CInlineIndexTrigger, M.Id);
    end;
  end;

var
  U : TSymbol;
  Ch: TSymbol;
begin
  if pFrom = nil then Exit;
  for U in pFrom.FindSymbolsByExactName(pUnitName) do
  begin
    if U.Kind <> skUnit then Continue;
    pFacts.FStore := pFrom;
    pFacts.FFileId:= U.FileId;
    for Ch in pFrom.FindAllChildSymbols(U.Id) do
    begin
      if not SameText(Ch.Section, 'interface') then Continue;
      if Ch.Kind in [skClass, skRecord] then
        AddMembers(Ch)
      else if IsInlineRoutine(Ch) then
      begin
        pFacts.FOwnerOf.AddOrSetValue(Ch.Id, 0);
        AddTrigger(LowerCase(Ch.Name), Ch.Id);
      end;
    end;
    Break;
  end;
end;

class procedure TInlineNeeds.Load(pFacts: TInlineUnitFacts);
var
  StemOfFile : TDictionary<Int64, string>;
  FileOfSym  : TDictionary<Int64, Int64>;
  StemsOfType: TDictionary<Int64, string>;

  { '' for the unit itself and for an unknown file: neither is a unit the caller must add. }
  function StemOf(pFileId: Int64): string;
  begin
    if (pFileId <= 0) or (pFileId = pFacts.FFileId) then Exit('');
    if StemOfFile.TryGetValue(pFileId, Result) then Exit;
    Result:= LowerCase(ChangeFileExt(ExtractFileName(pFacts.FStore.GetFilePath(pFileId)), ''));
    StemOfFile.Add(pFileId, Result);
  end;

  procedure Need(pRoutine: Int64; const pStem: string);
  var
    Cur: string;
  begin
    if pStem = '' then Exit;
    if not pFacts.FNeedsOf.TryGetValue(pRoutine, Cur) then Cur:= CStemSep;
    if not Cur.Contains(CStemSep + pStem + CStemSep) then pFacts.FNeedsOf.AddOrSetValue(pRoutine, Cur + pStem + CStemSep);
  end;

  { ';stem;stem;' of the units that declare the type's resolved ancestors. }
  function AncestorStems(pTypeId: Int64): string;
  var
    Anc : TTypeAncestor;
    Stem: string;
  begin
    if StemsOfType.TryGetValue(pTypeId, Result) then Exit;
    Result:= CStemSep;
    for Anc in pFacts.FStore.GetTransitiveAncestors(pTypeId) do
    begin
      Stem:= StemOf(Anc.FileId);
      if (Stem <> '') and not Result.Contains(CStemSep + Stem + CStemSep) then Result:= Result + Stem + CStemSep;
    end;
    StemsOfType.Add(pTypeId, Result);
  end;

var
  Ref   : TReference;
  Target: Int64;
  Pair  : TPair<Int64, Int64>;
  Stem  : string;
begin
  pFacts.FLoaded:= True;
  StemOfFile := TDictionary<Int64, string>.Create;
  FileOfSym  := TDictionary<Int64, Int64>.Create;
  StemsOfType:= TDictionary<Int64, string>.Create;
  try
    for Ref in pFacts.FStore.GetReferencesFromFile(pFacts.FFileId) do
    begin
      if (Ref.SymbolId <= 0) or not pFacts.FOwnerOf.ContainsKey(Ref.EnclosingSymbolId) then Continue;
      if not FileOfSym.TryGetValue(Ref.SymbolId, Target) then
      begin
        Target:= pFacts.FStore.GetSymbolById(Ref.SymbolId).FileId;
        FileOfSym.Add(Ref.SymbolId, Target);
      end;
      Need(Ref.EnclosingSymbolId, StemOf(Target));
    end;
    for Pair in pFacts.FOwnerOf do
    begin
      if Pair.Value <= 0 then Continue;
      for Stem in AncestorStems(Pair.Value).Split([CStemSep], TStringSplitOptions.ExcludeEmpty) do
        Need(Pair.Key, Stem);
    end;
  finally
    StemOfFile.Free;
    FileOfSym.Free;
    StemsOfType.Free;
  end;
end;

function TInlineNeeds.Proves(const pUses: TArray<TUnitUse>; pRefNames: TDictionary<string, Boolean>; const pCandidate: string): Boolean;
var
  Key  : string;
  U    : TUnitUse;
  Facts: TInlineUnitFacts;
  Pair : TPair<string, TArray<Int64>>;
  Id   : Int64;
  Needs: string;
begin
  Result:= False;
  Key:= CStemSep + LowerCase(pCandidate) + CStemSep;
  for U in pUses do
  begin
    if SameText(U.UnitName, pCandidate) then Continue;
    Facts:= FactsFor(U.UnitName);
    for Pair in Facts.FTriggers do
    begin
      if not pRefNames.ContainsKey(Pair.Key) then Continue;
      if not Facts.FLoaded then Load(Facts);
      for Id in Pair.Value do
        if Facts.FNeedsOf.TryGetValue(Id, Needs) and Needs.Contains(Key) then Exit(True);
    end;
  end;
end;

const
  { 2.4 RAWBYTESAV24 (owner ruling Q2): the isolation test seam. Not a catalogue rule: absent from rules --json,
    the rule counts and every --enable sweep; it runs only while the environment variable is set. }
  INTERNAL_TEST_CRASH_RULE = 'internal-test-crash';
  TEST_FAULT_ENV = 'DRAGLINT_TEST_FAULT';
  { The values that turn it on; any other value names a rule for TRuleGuard.TestFault. }
  TEST_CRASH_VALUES: array[0..1] of string = ('1', INTERNAL_TEST_CRASH_RULE);
  { What Run computes unit by unit. }
  SYMBOL_WALK_RULES: array[0..2] of string = ('god-class', 'unused-public-symbol', 'unused-private-member');
  PER_FILE_RULES: array[0..3] of string = ('unused-unit-in-uses', 'god-class', 'unused-public-symbol', 'unused-private-member');

{ 2.4 RAWBYTESAV24: the internal-test-crash rule body -- a real access violation (a write through nil), the
  fault class side-effect-in-short-circuit raised in 2.3.0. Reached only while DRAGLINT_TEST_FAULT is set. }
procedure InternalTestCrash;
var
  P: PInteger;
begin
  P:= nil;
  P^:= 1; { the deliberate fault of the test seam }
end;

class function TProjectLintRules.Run(const AStore: ISymbolStore; const ARuleId: string;  // dl:ok too-many-parameters@e319, too-many-locals@f93e, method-too-long@6c49, cyclomatic-complexity@29ee, cognitive-complexity@0b1e, routine-nesting-depth@8163, deep-nesting@deb7 -- SELFLZ29: grown to too-many-locals 118, method-too-long 797, deep-nesting 9, cyclomatic-complexity 177, cognitive-complexity 398, the reason stands; the gates of the rule guard, one per rule call (782 lines, 59 locals) TESTREFS23 re-stamp: 10 params (ACounterpartStore), 736 lines TAILS168E (re-stamp: TraceRules local) SLZ-S05: 661 lines (v156 FP-PR re-stamp: 677 lines, 54 locals; REVFIX-162A re-stamp: 9 params (AIdeRequiredUnits), 709 lines); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain); Run is the project-rule dispatcher, its size is the dispatch table (20 nested helpers)
  const ASiblingStore: TSiblingStoreResolver; const ALibraryStore: ISymbolStore;
  const AOptInRules: TArray<string>; const AOnlyFileId: Int64;
  const AWholeGraph: TFunc<string, TArray<TLintFinding>>; const ASiblingNames: TSiblingProjectLister;
  const AIdeRequiredUnits: TArray<string>; const ACounterpartStore: ISymbolStore): TArray<TLintFinding>;
var
  Packaged      : TPackagedUnits           ; { 2.11: units a .dpk of the index publishes }
  Shared        : TSharedScope             ; { SHARED-UNIT-SCOPE: lazy, opens nothing until a shared candidate }
  Findings      : TList<TLintFinding>         ;
  FileIds       : TArray<Int64>               ;
  Fid           : Int64                       ;
  Path          : string                      ;
  Syms          : TArray<TSymbol>             ;
  Sym           : TSymbol                     ;
  Children      : TArray<TSymbol>             ;
  Ch            : TSymbol                     ;
  NMethods      : Integer                     ;
  NFields       : Integer                     ;
  Parent        : TSymbol                     ;
  RefdUnitStems : TDictionary<string, Boolean>;
  Refs          : TArray<TReference>          ;
  Ref           : TReference                  ;
  UsesList      : TArray<TUnitUse>            ;
  U             : TUnitUse                    ;
  UF            : TLintFinding                ;
  PrivModifiers : string                      ;
  IsPrivate     : Boolean                     ;
  PropAccessors : TDictionary<string, Boolean>;
  InjIds        : TDictionary<Int64, Boolean>;  { v156 FP-INJ: symbol ids carrying a DI-injection attribute, per file }
  { Run-level memos for unused-unit-in-uses. See StemsFor. }
  StemsOfName   : TDictionary<string, TArray<string>>;
  PathOfFile    : TDictionary<Int64, string>        ;
  UnitIndexed   : TDictionary<string, Boolean>      ;
  { unused-unit-in-uses: unit name -> lowercase set of the names it EXPORTS
    (its interface-section children). Owns its values. }
  ExportsOfUnit : TObjectDictionary<string, TDictionary<string, Boolean>>;
  { unused-unit-in-uses severity split: unit name -> does it have an
    initialization section? See the finding site for the measurement. }
  UnitHasInit   : TDictionary<string, Integer>      ;
  { unused-unit-in-uses (145 lane lf): unit name -> what InitSectionInfo said about its initialization section. }
  UnitInitInfo  : TDictionary<string, string>       ;
  { unused-unit-in-uses (1.52.1 INITDEP): lowercase unit name -> InitDepVerdict's answer
    ('0' none, '1' needed, '2' + target list = dead); written name -> canonical lowercase unit
    name; canonical name -> canonical names it uses; the project files' (own name, uses) pairs. }
  InitDepOf     : TDictionary<string, string>       ;
  Seen          : THiddenNames                      ; { of the file SeenOf }
  SeenOf        : Int64                             ;
  CanonOfName   : TDictionary<string, string>       ;
  UsesOfCanon   : TDictionary<string, TArray<string>>;
  ProjRoots     : TList<TPair<string, TArray<string>>>;
  { unused-unit-in-uses (1.40, UNUSEDUNIT-INLINE): resolved call target id ->
    lowercase unit stem when that routine is `inline`, '' otherwise. }
  InlineUnitOfSym: TDictionary<Int64, string>      ;
  { unused-unit-in-uses (v156 FP-PR): the units an inline routine the file may expand reaches (H2443). }
  InlineNeeds   : TInlineNeeds                      ;
  Certainty     : TUsesCertainty                    ; { 2.4 UNUSEDUNIT24: certain / possible of the two uses rules }
  { Per-rule cost attribution, printed only under DRAGLINT_PROFILE. `lint-all`'s
    phase profiler can say "project-rules cost N seconds" but not WHICH of the
    seven rules in this pass spent it, and the answer decided the fix: on YADF,
    unused-unit-in-uses was 32.2 s of a 37.4 s pass while every other rule came
    in under 1.3 s. Attributing it by running `lint-project --rule <id>` once per
    rule works but costs a full pass each time; these counters get the same
    answer from ONE run. Two QueryPerformanceCounter reads per rule per symbol,
    against SQL queries that cost orders of magnitude more. }
  Prof          : Boolean;
  TraceRules    : Boolean; { DRAGLINT_DEBUG: one [project-rule] line per rule block that runs (test observable) }
  TCirc, TEnum, TRts, TUuiu, TGod, TUpub, TUpriv, TAccess, TOuter: Int64;
  TGlob: Int64;
  TDupD: Int64;
  TCens: Int64;
  { purity v2 (spec 14): the two summary-driven rules, timed together --
    they share the one symbol_facts scan. }
  TPurity: Int64;
  { PF2 (150): one lap per rule that had no counter (147 PF: ~31 s of the
    project-rules growth sat in work this breakdown did not list), plus the
    whole Run, so the untimed remainder is printed instead of guessed. }
  TLap, TRun0   : Int64;
  LapNames      : TArray<string>;
  LapTicks      : TArray<Int64>;
  { "Referenced at all?" as two sets, built with one scan each instead of two
    queries per symbol. See IsReferenced. }
  RefdIds       : TDictionary<Int64 , Boolean>;
  RefdNames     : TDictionary<string, Boolean>;
  RefSetsKnown  : Boolean                    ; { False when building them raised: "nothing refers to it" would then be a guess }
  Guard         : TRuleGuard                 ; { 2.7: a rule that raises costs only its own findings }

  function WantRule(const AId: string): Boolean;
  begin
    Result:= (ARuleId = '') or (ARuleId = AId) or (ARuleId.Contains(',') and MatchText(AId, ARuleId.Split([',']))); { TAILS168E: a comma list narrows too }
    if Result and TraceRules then Writeln(ErrOutput, '[project-rule] ' + AId);
  end;

  { Opt-in gate for a rule that is BOTH DefaultEnabled=False and expensive.
    WantRule answers "did --rule ask for it"; this answers "did the config turn
    it on". They are different questions and only the pair is safe. Without the
    second one, EVERY default lint-all runs the rule and the config filter
    downstream throws the findings away -- 0.92 s of full refs scan on ORM3
    client, permanently invisible because the printed output stays correct.
    An explicit `--rule <id>` counts as opting in: asking for a rule by name and
    getting silence would be the worse failure. }
  function OptedIn(const AId: string): Boolean;
  begin
    if (ARuleId = AId) or (ARuleId.Contains(',') and MatchText(AId, ARuleId.Split([',']))) then Exit(True);
    for var S: string in AOptInRules do
      if SameText(S, AId) then Exit(True);
    Result:= False;
  end;

  { WantRule as a gate of Guard: False for a rule that raised in this pass, and for all before it. }
  function Due(const AId: string): Boolean;
  begin
    Result:= Guard.Open([AId], WantRule(AId));
  end;

  { The same for a rule that also needs its opt-in. }
  function DueOpt(const AId: string): Boolean;
  begin
    Result:= Guard.Open([AId], WantRule(AId) and OptedIn(AId));
  end;

  { Not inlined: a nested routine that reads an outer-scope variable cannot be
    (E2449), and Prof is exactly that. The call overhead is irrelevant next to
    the SQL queries being measured. }
  function Tick: Int64;
  begin
    if Prof then Result:= TStopwatch.GetTimeStamp else Result:= 0;  // dl:ok ifthen-to-if-expression@f71e -- REVIEWED 2026-11-21 SLZ-S05: the autofix declined this shape (or its result would exceed dcc 1023-char line limit); branches are kept as statements, behaviour identical
  end;

  procedure ProfLine(const AName: string; ATicks: Int64);
  begin
    Writeln(ErrOutput, Format('    %-28s %10.2f s', [AName, ATicks / TStopwatch.Frequency]));
  end;

  { Charges the time since the previous lap to AName and starts the next lap. }
  procedure Lap(const AName: string);
  begin
    TAstParseCache.ClearAbove; { between two rules nobody holds a tree }
    if not Prof then Exit;
    var N: Int64:= TStopwatch.GetTimeStamp;
    LapNames:= LapNames + [AName];
    LapTicks:= LapTicks + [N - TLap];
    TLap    := N;
  end;

  { Exactly the test the two dead-code rules used to make -- "no reference to
    this symbol id AND no reference to this name" -- but as two hash lookups
    against sets built once per run.

    It replaces
      (Length(AStore.FindReferencesTo(ASym.Id)) = 0) and
      (Length(AStore.FindCallersByName(ASym.Name)) = 0)
    which cost two row-materialising queries PER SYMBOL, the second of them a
    scan of refs by name (idx_refs_name_nocase serves it). Measured on
    ORM3-Micronite2027: 447.8 s in unused-private-member and 59.0 s in
    unused-public-symbol.

    The name set is lowercased, matching the COLLATE NOCASE the query used;
    both that collation and Delphi's LowerCase fold ASCII only, so the two
    accept the same rows. }
  function IsReferenced(const ASym: TSymbol): Boolean;
  begin
    Result:= RefdIds.ContainsKey(ASym.Id) or RefdNames.ContainsKey(LowerCase(ASym.Name));
  end;

  { unused-public-symbol, own-unit-only tier (clippy visibility-could-be-reduced,
    merged here L11): an exported routine that IS referenced, but only from the
    file that declares it, could leave the interface section. NAME-keyed like
    IsReferenced, so it is conservative the same way: any same-named reference in
    another file (a homonym included) keeps the routine "used elsewhere" and
    silent. One idx_refs_name_nocase lookup per queried symbol (FindCallersByName
    is COLLATE NOCASE, kind-blind); it replaced a map of ALL refs of the index
    (712k rows, 8-11 s on a one-file lint). }
  function IsOwnUnitOnly(const ASym: TSymbol): Boolean;
  var
    R: TReference;
  begin
    Result:= False;
    for R in AStore.FindCallersByName(ASym.Name) do
      if R.FileId <> ASym.FileId then Exit(False)
      else Result:= True;
  end;

  { The unit stems of every symbol named AName, memoised for the whole run.

    This was one FindSymbolsByExactName query per REFERENCE OCCURRENCE, plus a
    GetFilePath query per matching symbol -- so the cost was O(all refs in the
    index) queries, repeated in full for every file, and identifiers recur
    constantly (every Create, Result, Free, TStringList). MEASURED via
    `lint-project --rule`: unused-unit-in-uses was 32.2 s of the 37.4 s
    project-rules phase on YADF, a project of EIGHT FILES, while every other
    project rule came in under 1.3 s. On ORM3-Micronite2027 the same phase was
    still running after 8,705 CPU-seconds
    (docs\INBOX-lint-all-project-wide-phase-dominates-runtime.md).

    Keying on the raw NameText -- not a lowercased or normalised form -- keeps
    this exactly equivalent to calling the store: TDictionary's default string
    comparer is ordinal, so a memo hit answers the same question the query would
    have. The stems are de-duplicated because the caller only ever tests set
    membership, which also bounds the memo's size by distinct names, not refs. }
  function StemsFor(const AName: string): TArray<string>;
  var
    Cached: TArray<string>              ;
    Seen  : TDictionary<string, Boolean>;
    S     : TSymbol                     ;
    FPath : string                      ;  // dl:ok local-field-prefix@ce6b -- REVIEWED 2026-11-21 SLZ-S05: TLCOM is a metrics local named after the LCOM acronym, not a field; a rename would hide the acronym (fixer renames F-prefixed names unsafely, see RULE-FP.tsv)
    Stem  : string                      ;
  begin
    if StemsOfName.TryGetValue(AName, Cached) then Exit(Cached);
    Result:= nil;
    Seen:= TDictionary<string, Boolean>.Create;
    try
      for S in AStore.FindSymbolsByExactName(AName) do
      begin
        if S.FileId <= 0 then Continue;
        if not PathOfFile.TryGetValue(S.FileId, FPath) then
        begin
          FPath:= AStore.GetFilePath(S.FileId);
          PathOfFile.Add(S.FileId, FPath);
        end;
        Stem:= LowerCase(ChangeFileExt(ExtractFileName(FPath), ''));
        if (Stem <> '') and not Seen.ContainsKey(Stem) then
        begin
          Seen.Add(Stem, True);
          Result:= Result + [Stem];
        end;
      end;
    finally
      Seen.Free;
    end;
    StemsOfName.Add(AName, Result);
  end;

  { "Is AUnitName in the index as a unit?" -- memoised for the same reason:
    every file in the project uses the same handful of units, so this ran the
    identical query once per (file x used unit). }
  function UnitIsIndexed(const AUnitName: string): Boolean;
  var
    S: TSymbol;
  begin
    if UnitIndexed.TryGetValue(AUnitName, Result) then Exit;
    Result:= False;
    for S in AStore.FindSymbolsByExactName(AUnitName) do
      if S.Kind = skUnit then begin Result:= True;
      Break; end;
    UnitIndexed.Add(AUnitName, Result);
  end;

  { The EXPORT SURFACE of AUnitName: the lowercase names of its interface-section
    children, from whichever store holds the unit -- project first, then library.

    This replaces a name-stem match that asked "does this file reference ANY
    symbol declared in a file whose stem matches the unit?". That question
    admits implementation-section locals, so a loop counter named I inside
    System.IniFiles made every file that uses a variable I "reference" it. Only
    what a unit EXPORTS can be imported, so only that can keep an import alive.

    parent_id is never NULL in this schema -- every symbol roots at its unit --
    so "top level" means the parent IS the unit symbol, which is what
    FindAllChildSymbols(U.Id) answers.

    An EMPTY result means "not found in either store", and the caller treats
    that as DO NOT REPORT. Silence about a unit nothing can see beats guessing. }
  function ExportNamesFor(const AUnitName: string): TDictionary<string, Boolean>;
    procedure CollectFrom(const AFrom: ISymbolStore; ATo: TDictionary<string, Boolean>);
    const
      ACCESSOR_PREFIX_LEN = 3; { 'Get' / 'Set' }
    var
      U : TSymbol;
      Ch: TSymbol;

      { The export names of one interface symbol: its name, the name without type parameters (a generic is
        stored as `TComparer<T>`, a use site names `TComparer`), and, for an enum, every value (BLIND SPOT 3).
        Shared by the unit's own children and (152c INCR M3) the top-level symbols of its interface includes. }
      procedure AddExport(const S: TSymbol);
      begin
        ATo.AddOrSetValue(LowerCase(S.Name), True);
        var LtPos: Integer:= Pos('<', S.Name);
        if LtPos > 1 then ATo.AddOrSetValue(LowerCase(Copy(S.Name, 1, LtPos - 1)), True);
        if S.Kind = skEnum then
          for var V: TSymbol in AFrom.FindAllChildSymbols(S.Id) do
            if V.Kind = skEnumValue then ATo.AddOrSetValue(LowerCase(V.Name), True);
      end;

    begin
      if AFrom = nil then Exit;
      for U in AFrom.FindSymbolsByExactName(AUnitName) do
      begin
        if U.Kind <> skUnit then Continue;
        for Ch in AFrom.FindAllChildSymbols(U.Id) do
          if SameText(Ch.Section, 'interface') and (Ch.Name <> '') then
          begin
            { BOTH SIDES must be stripped of type parameters. A generic export is
              stored under its DECLARED name, `TComparer<T>`, while a use site
              references `TComparer` (or `TComparer<TRuleInfo>`), so a literal
              match fires on neither. Stripping only the reference side -- which
              is what I did first -- changes nothing, and the measurement said so:
              91 findings before and 91 after. }
            AddExport(Ch);  { the name, its generic-stripped stem and (BLIND SPOT 3 below) an enum's values }
            { BLIND SPOT 3 (1.28.2, converter report): AN ENUM'S VALUES ARE
              EXPORTS TOO. They are children of the ENUM, one level below the
              unit, so the loop above never saw them -- and `Panel.Align:=
              alTop;` names no Vcl.Controls symbol but alTop. The extractor
              already records those refs (kind read); only this set lacked
              the names. Removing such an import fails with E2003. }
            { UNUSEDUNIT-INLINE-PROP (RF 2026-11-08, 145 int, H2443): A PROPERTY WHOSE
              ACCESSOR IS inline NEEDS ITS UNIT TOO. `P.ParamByName('A').AsInteger:= 5`
              names no symbol of FireDAC.Stan.Param (the receiver type arrives through a
              call result, so the member-access ref stays unresolved) yet dcc expands the
              inline TFDParam.SetAsInteger from that unit. The accessor's directives carry
              `inline` (library-Win64: SetAsInteger / GetAsInteger), so the property name
              joins the exports: a ref of that name keeps the unit. Conservative on
              purpose -- a same-named property elsewhere also keeps it (fewer findings,
              never a wrong removal). }
            if Ch.Kind in [skClass, skRecord] then
              for var M: TSymbol in AFrom.FindAllChildSymbols(Ch.Id) do
                if (M.Kind in [skMethod, skProcedure, skFunction]) and (Length(M.Name) > ACCESSOR_PREFIX_LEN)
                   and (' ' + LowerCase(M.Directives) + ' ').Contains(' inline ')
                   and (SameText(Copy(M.Name, 1, ACCESSOR_PREFIX_LEN), 'Get') or SameText(Copy(M.Name, 1, ACCESSOR_PREFIX_LEN), 'Set')) then
                  ATo.AddOrSetValue(LowerCase(Copy(M.Name, ACCESSOR_PREFIX_LEN + 1, MaxInt)), True);
          end;
        { 152c INCR (M3): A DECLARATION IN AN INCLUDE OF THE UNIT IS ITS EXPORT TOO. An include of Types.inc in
          the interface brings `TRec` in: its symbol carries the .inc's file_id and no parent, so the child
          scan above never saw it and a user of TRec read as "no symbols from it are referenced"
          (deleting the import fails with E2003). The unit's file_includes rows name the includes; their
          top-level symbols (and enum values) join the export set. An include in the implementation
          section is private and stays out; a uses-list include declares nothing. }
        for var Site: TFileIncludeRow in AFrom.GetIncludeSites(U.FileId) do
        begin
          if Site.InUses or SameText(Site.Section, 'implementation') then Continue;
          for var Inc: TSymbol in AFrom.FindSymbolsByFile(Site.IncPath) do
          begin
            if (Inc.ParentId > 0) or (Inc.Name = '') then Continue;
            AddExport(Inc);
          end;
        end;
        { BLIND SPOT 1 (T4/U1): TYPE HELPER MEMBERS ARE PART OF THE SURFACE.

          The loop above adds names, not members, and that is right for ordinary
          types: a method name is not addressable without its receiver's type,
          and folding members in would keep alive any unit that happens to export
          something called `Add`. A HELPER member is the exception, and it is the
          whole reason this rule was downgraded to `info` --

              TPath.GetFileName(X).ToUpper.Contains(Y)

          names nothing from System.SysUtils, yet ToUpper and Contains are
          TStringHelper members declared there, and removing the import fails
          with E2671. DataCopy MEASURED that: of 23 findings they compiled, 1
          broke the build and 2 broke at runtime.

          type_helpers has carried the data since c09715c (schema v15) --
          library-Win64 holds 236 rows, System.SysUtils alone 20 helpers and 484
          members -- so this is a read the rule was simply not doing. No
          extractor change and no reindex. }
        for var HName: string in AFrom.FindHelperMemberNamesInUnit(U.Id) do
          ATo.AddOrSetValue(HName, True);   { already lowercased by the store }
        { 2.13: no Break here. An index of a folder can hold several units of one name (an old copy beside the source, the
          Main of each program); which one the compiler takes is not known, so the names of all of them keep the import.
          Not the one in the folder of the importing file alone: it may hold the name in a branch the index does not see. }
      end;
    end;
  const
    { the unit scope names of a new project, and FMX }
    UNIT_SCOPES: array[0..17] of string = ('System', 'System.Win', 'Winapi', 'Vcl', 'Vcl.Imaging', 'Vcl.Touch', 'Vcl.Samples', 'Vcl.Shell',
      'Data', 'Data.Win', 'Datasnap', 'Web', 'Web.Win', 'Soap', 'Xml', 'Xml.Win', 'Bde', 'FMX');
  var
    Cached: TDictionary<string, Boolean>;
  begin
    if ExportsOfUnit.TryGetValue(AUnitName, Cached) then Exit(Cached);
    Result:= TDictionary<string, Boolean>.Create;
    CollectFrom(AStore, Result);
    if Result.Count = 0 then
    begin
      CollectFrom(ALibraryStore, Result);
      { 2.18: `uses IOUtils` is System.IOUtils for a project with unit scope names, also when some library holds an IOUtils.pas
        of its own. Which one the compiler takes is not known here, so the names of both keep the import. }
      if (Result.Count > 0) and not AUnitName.Contains('.') then
        for var Scope: string in UNIT_SCOPES do
          for var ExportName: string in ExportNamesFor(Scope + '.' + AUnitName).Keys do Result.AddOrSetValue(ExportName, True);
    end;
    ExportsOfUnit.Add(AUnitName, Result);
  end;

  { SLZ-RULE1 2026-11-19: units that exist to REGISTER something (database drivers, DB
    UI wait cursors) are linked for their initialization section, never for a symbol, so
    "no symbol referenced" proves nothing. Self-LoopZero on drag-lint: all 13 FireDAC
    findings were false. A fixed allow-list of unit-name prefixes, matched
    case-insensitively on the dotted name (FireDAC.Stan.* / Phys.* driver links /
    UI.* / VCLUI.* / DApt.*). It is the FALLBACK until the index carries the
    initialization-section facts (lane INITDEP). An ordinary unit with an
    initialization section is NOT on it and is still reported (INFO). }
  function IsRegistrationUnit(const AUnitName: string): Boolean;
  const
    CPrefixes: array[0..7] of string = (
      'FireDAC.Stan.', 'FireDAC.Phys.', 'FireDAC.UI.', 'FireDAC.VCLUI.', 'FireDAC.FMXUI.',
      'FireDAC.DApt', 'FireDAC.Comp.UI', 'FireDAC.ConsoleUI.');
  begin
    Result:= False;
    for var P in CPrefixes do
      if StartsText(P, AUnitName) then Exit(True);
  end;
  { Does the named unit have an `initialization` or `finalization` section, or a
    `class constructor` / `class destructor`? All three link the unit for a side
    effect, so a missing symbol reference proves nothing.

    The indexer emits one skInitialization child marker per unit that has one
    (v0.41), and a skFinalization child per unit with a finalization section, so
    those are a child scan, not a re-parse; the class ctor/dtor case reads the file's
    symbols for kind constructor / destructor + is_class_method (UnitDeclaresClassCtorDtor).
    Cached because
    unused-unit-in-uses is already the most expensive rule in the pass. }
  function UnitHasSideEffectSection(const AUnitName: string; out AInitSection: Boolean): Boolean;
  const
    CFlagInit = 1;
    CFlagOther = 2;
    function LookIn(const AFrom: ISymbolStore; out AFlags: Integer): Boolean;
    var
      U, Ch: TSymbol;
    begin
      Result:= False;
      AFlags:= 0;
      if AFrom = nil then Exit;
      for U in AFrom.FindSymbolsByExactName(AUnitName) do
      begin
        if U.Kind <> skUnit then Continue;
        Result:= True;   { the unit is in THIS store, so its answer is usable }
        for Ch in AFrom.FindAllChildSymbols(U.Id) do
        begin
          if Ch.Kind = skInitialization then AFlags:= AFlags or CFlagInit;
          if Ch.Kind = skFinalization then AFlags:= AFlags or CFlagOther;
        end;
        if (AFlags = 0) and UnitDeclaresClassCtorDtor(AFrom, U) then AFlags:= CFlagOther;
        Break;
      end;
    end;
  var
    Flags: Integer;
  begin
    if UnitHasInit.TryGetValue(AUnitName, Flags) then
    begin
      AInitSection:= (Flags and CFlagInit) <> 0;
      Exit(Flags <> 0);
    end;
    { "Seen in this store" and "has an initialization section" are different
      answers, and collapsing them would make every library unit look
      initialization-free to a project-only run. Ask the library store when the
      project store does not carry the unit at all. }
    if not LookIn(AStore, Flags) then LookIn(ALibraryStore, Flags);
    UnitHasInit.Add(AUnitName, Flags);
    AInitSection:= (Flags and CFlagInit) <> 0;
    Result:= Flags <> 0;
  end;

  { What does the used unit's `initialization` section DO? (145 lane lf, F2 section refs.)

    Returns '#' = the section is IDLE: every ref enclosed by it names a variable, constant or enum
    value the unit declares itself (`GFlag := False`, `GCount := 0`), so it registers nothing and
    removing the unit cannot change behaviour. Returns a comma list = the names it references (what
    the INFO message should name). Returns '' = UNKNOWN, and the caller keeps today's plain INFO.

    UNKNOWN is the default for every doubt: the store that holds the unit was resolved by a resolver
    older than CMinSectionResolver (its section refs are not backfilled, so an empty section would
    be indistinguishable from a real one), the unit also has a finalization section or a class
    constructor/destructor, or the unit is in no store. An unbound ref other than True/False/nil
    counts as activity; it never counts as idle. }
  function InitSectionInfo(const AUnitName: string): string;
  const
    CMinSectionResolver = '1.20.0-alpha'; { ResolveSectionEnclosing (1.44 facts) is stamped by this resolver }
    CResolverKey        = 'resolver_fingerprint';
    CResolverLimb       = 'r=';
    function InfoIn(const AFrom: ISymbolStore; out AFound: Boolean): string;
    var
      U, Ch, Tgt: TSymbol;
      SecId     : Int64;
      Fp, Ver   : string;
      R         : TReference;
      Names     : string;
      Active    : Boolean;
      HasOther  : Boolean;
    begin
      Result:= '';
      AFound:= False;
      if AFrom = nil then Exit;
      for U in AFrom.FindSymbolsByExactName(AUnitName) do
      begin
        if U.Kind <> skUnit then Continue;
        AFound:= True;
        Fp:= AFrom.GetMetaValue(CResolverKey);
        if not Fp.StartsWith(CResolverLimb) then Exit;
        Ver:= Copy(Fp, Length(CResolverLimb) + 1, MaxInt);
        if Ver.Contains(';') then Ver:= Copy(Ver, 1, Pos(';', Ver) - 1);
        if (Ver = '') or (CompareDottedVersions(Ver, CMinSectionResolver) < 0) then Exit;
        SecId   := 0;
        HasOther:= False;
        for Ch in AFrom.FindAllChildSymbols(U.Id) do
        begin
          if Ch.Kind = skInitialization then SecId:= Ch.Id;
          if Ch.Kind = skFinalization then HasOther:= True;
        end;
        if (SecId = 0) or HasOther or UnitDeclaresClassCtorDtor(AFrom, U) then Exit;
        Names := '';
        Active:= False;
        for R in AFrom.GetReferencesFromFile(U.FileId) do
        begin
          if R.EnclosingSymbolId <> SecId then Continue;
          if R.SymbolId > 0 then
          begin
            Tgt:= AFrom.GetSymbolById(R.SymbolId);
            if (Tgt.FileId = U.FileId) and (Tgt.Kind in [skVarDecl, skConstDecl, skEnumValue]) then Continue;
          end
          else if MatchText(R.NameText, ['True', 'False', 'nil']) then Continue;
          Active:= True;
          if not (',' + LowerCase(Names) + ',').Contains(',' + LowerCase(R.NameText) + ',') then
            Names:= if Names = '' then R.NameText else Names + ',' + R.NameText;
        end;
        Result:= if Active then Names else '#';
        Break;
      end;
    end;
  var
    Found: Boolean;
  begin
    if UnitInitInfo.TryGetValue(AUnitName, Result) then Exit;
    Result:= InfoIn(AStore, Found);
    if not Found then Result:= InfoIn(ALibraryStore, Found);
    UnitInitInfo.Add(AUnitName, Result);
  end;

  { INITDEP (1.52.1): the canonical lowercase name of a unit as written in a uses clause -- the
    indexed unit's own name (project store first, then the library), trying the common unit scope
    prefixes for a bare name ('Classes' -> 'system.classes'). A unit in neither store keeps its
    written name, lowercased. Cached. }
  function CanonUnit(const AName: string): string;
    function FindIn(const AN: string): string;
    begin
      Result:= '';
      for var St: ISymbolStore in TArray<ISymbolStore>.Create(AStore, ALibraryStore) do
        if St <> nil then
          for var S: TSymbol in St.FindSymbolsByExactName(AN) do
            if S.Kind = skUnit then Exit(LowerCase(S.Name));
    end;
  var
    Low: string;
  begin
    Low:= LowerCase(AName);
    if CanonOfName.TryGetValue(Low, Result) then Exit;
    Result:= FindIn(AName);
    if (Result = '') and not AName.Contains('.') then
      for var Pfx: string in KUnitScopePrefixes do
      begin
        Result:= FindIn(Pfx + AName);
        if Result <> '' then Break;
      end;
    if Result = '' then Result:= Low;
    CanonOfName.Add(Low, Result);
  end;

  { INITDEP: the canonical names a unit (canonical name) uses, both sections, read from the store
    that indexes it (project first). A unit in no store has none. Cached. }
  function UsesOfUnit(const ACanon: string): TArray<string>;
  begin
    if UsesOfCanon.TryGetValue(ACanon, Result) then Exit;
    Result:= nil;
    for var St: ISymbolStore in TArray<ISymbolStore>.Create(AStore, ALibraryStore) do
    begin
      if St = nil then Continue;
      var Fid: Int64:= 0;
      for var S: TSymbol in St.FindSymbolsByExactName(ACanon) do
        if S.Kind = skUnit then
        begin
          Fid:= S.FileId;
          Break;
        end;
      if Fid = 0 then Continue;
      for var UU: TUnitUse in St.GetUnitUsesForFile(Fid) do Result:= Result + [CanonUnit(UU.UnitName)];
      Break;
    end;
    UsesOfCanon.Add(ACanon, Result);
  end;

  { INITDEP: the canonical units the project reaches WITHOUT passing through AExcludeCanon -- BFS over
    the uses graph from every project file (.dpr included). The caller frees the result; the excluded
    unit is in it as a never-expanded sentinel. }
  function ReachWithout(const AExcludeCanon: string): TDictionary<string, Boolean>;
  var
    Queue: TQueue<string>;
    N    : string;
  begin
    if ProjRoots = nil then
    begin
      ProjRoots:= TList<TPair<string, TArray<string>>>.Create;
      for var RFid: Int64 in AStore.GetAllFileIds do
      begin
        var RUses: TArray<string>:= nil;
        for var UU: TUnitUse in AStore.GetUnitUsesForFile(RFid) do RUses:= RUses + [CanonUnit(UU.UnitName)];
        ProjRoots.Add(TPair<string, TArray<string>>.Create(
          LowerCase(ChangeFileExt(ExtractFileName(AStore.GetFilePath(RFid)), '')), RUses));
      end;
    end;
    Result:= TDictionary<string, Boolean>.Create;
    Queue := TQueue<string>.Create;
    try
      Result.Add(AExcludeCanon, False);
      for var Root: TPair<string, TArray<string>> in ProjRoots do
      begin
        if Root.Key = AExcludeCanon then Continue;
        Result.AddOrSetValue(Root.Key, True);
        for N in Root.Value do
          if not Result.ContainsKey(N) then
          begin
            Result.Add(N, True);
            Queue.Enqueue(N);
          end;
      end;
      while Queue.Count > 0 do
        for N in UsesOfUnit(Queue.Dequeue) do
          if not Result.ContainsKey(N) then
          begin
            Result.Add(N, True);
            Queue.Enqueue(N);
          end;
    finally
      Queue.Free;
    end;
  end;

  { INITDEP (1.52.1, spec 2026-11-19-init-dependency-facts-design): what the index's init-dependency
    facts say about an otherwise unused import.
      CInitDepNeeded -- a unit its initialization section reaches is System/SysInit, or is reachable
                        from the project without this unit: the registration lands somewhere live.
      CInitDepDead   -- the facts are complete and nothing they name is reachable; ATargets lists them.
      CInitDepNone   -- no verdict (no stamped facts, no section, an empty target set -- the idle proof
                        of InitSectionInfo decides that one --, a class constructor/destructor, or
                        incomplete facts with nothing reachable): the caller falls back. }
  function InitDepVerdict(const AUnitName: string; out ATargets: string): Integer;
  var
    Cached : string;
    Canon  : string;
    Targets: TArray<string>;
    Known  : Boolean;
  begin
    ATargets:= '';
    Canon   := CanonUnit(AUnitName);
    if InitDepOf.TryGetValue(Canon, Cached) then
    begin
      ATargets:= Copy(Cached, 2, MaxInt);
      Exit(StrToInt(Cached[1]));
    end;
    Result:= CInitDepNone;
    Known := False;
    var Found: Boolean:= False;
    for var St: ISymbolStore in TArray<ISymbolStore>.Create(AStore, ALibraryStore) do
    begin
      if St = nil then Continue;
      for var S: TSymbol in St.FindSymbolsByExactName(Canon) do
        if S.Kind = skUnit then
        begin
          Found:= True; { the store that indexes the unit answers for it, stamped or not }
          Known:= St.GetInitDeps(S.Id, Targets) and (Length(Targets) > 0) and not UnitDeclaresClassCtorDtor(St, S);
          Break;
        end;
      if Found then Break;
    end;
    if Known then
    begin
      var Incomplete: Boolean:= False;
      var Real: TArray<string>:= nil;
      for var T: string in Targets do
        if T = '?' then Incomplete:= True
        else Real:= Real + [T];
      if MatchText('System', Real) or MatchText('SysInit', Real) then Result:= CInitDepNeeded
      else
      begin
        var Reach: TDictionary<string, Boolean>:= ReachWithout(Canon);
        try
          for var T: string in Real do
            if Reach.ContainsKey(LowerCase(T)) and Reach[LowerCase(T)] then Result:= CInitDepNeeded;
        finally
          Reach.Free;
        end;
        if (Result <> CInitDepNeeded) and not Incomplete then
        begin
          Result  := CInitDepDead;
          ATargets:= string.Join(', ', Real);
        end;
      end;
    end;
    InitDepOf.Add(Canon, IntToStr(Result) + ATargets);
  end;

  { A referenced name, plus its GENERIC BASE.

    A reference to TComparer<TRuleInfo>.Construct arrives with the type
    arguments attached -- 'TComparer<TRuleInfo>' -- and the unit exports plain
    'TComparer', so a literal match never fires. Measured on drag-lint's own
    source: 15 of 91 unused-unit-in-uses findings were System.Generics.Defaults
    in files that demonstrably call TComparer<T>.Construct. Every one was a
    FALSE POSITIVE of exactly this shape.

    Both forms are recorded: the base for the export match, the full text
    because a non-generic name is its own base. }
  procedure AddRefName(ASet: TDictionary<string, Boolean>; const AName: string);
  var
    Lt: Integer;
  begin
    if AName = '' then Exit;
    ASet.AddOrSetValue(LowerCase(AName), True);
    Lt:= Pos('<', AName);
    if Lt > 1 then ASet.AddOrSetValue(LowerCase(Copy(AName, 1, Lt - 1)), True);
  end;

  { PREC28-B: the names a text .dfm reads a member of, 'DataSet = OrderModule.Orders'. }
  procedure AddDfmModules(const APath: string; ASet: TDictionary<string, Boolean>);
  begin
    for var M: TMatch in TRegEx.Matches(TSourceFile.ReadAllText(APath, TSourcePage.Machine), '^\s*[\w.]+ = ([A-Za-z_]\w*)\.[A-Za-z_]', [roMultiLine]) do
      ASet.AddOrSetValue(DFM_MODULE_KEY + LowerCase(M.Groups[1].Value), True);
  end;

  { 2.8 PREC28-B: an interface of the class of AMethod declares a method of that name, so the class must hold it although
    no code of the project calls it by name (IOleClientSite.SaveObject). An interface that no index holds may ask for it too;
    what IInterface asks for is known without an index (2.9 GUARDS28). }
  function RequiredByInterface(const AMethod: TSymbol): Boolean;

    function Declares(const AStoreOfType: ISymbolStore; ATypeId: Int64): Boolean;
    begin
      Result:= False;
      for var M: TSymbol in AStoreOfType.FindAllChildSymbols(ATypeId) do
        if SameText(M.Name, AMethod.Name) then Exit(True);
    end;

    function InLibrary(const AName: string): Boolean;
    begin
      Result:= False;
      var Known: Boolean:= False;
      if ALibraryStore <> nil then
        for var T: TSymbol in ALibraryStore.FindSymbolsByNameAnyCase(AName) do
          if T.Kind = skInterface then
          begin
            Known:= True;
            if Declares(ALibraryStore, T.Id) then Exit(True);
            for var Up: TTypeAncestor in ALibraryStore.GetTransitiveAncestors(T.Id) do
              if Up.Resolved and Declares(ALibraryStore, Up.SymbolId) then Exit(True);
          end;
      if not Known then
        Result:= if MatchText(AName, ['IInterface', 'IUnknown']) then MatchText(AMethod.Name, ['QueryInterface', '_AddRef', '_Release'])
          else TRegEx.IsMatch(AName, '^I[A-Z]');
    end;

  begin
    Result:= False;
    if (AMethod.ParentId <= 0) or (AMethod.Kind not in [skMethod, skFunction, skProcedure]) then Exit;
    for var A: TTypeAncestor in AStore.GetTransitiveAncestors(AMethod.ParentId) do
      if A.Resolved then
      begin
        if (AStore.GetSymbolById(A.SymbolId).Kind = skInterface) and Declares(AStore, A.SymbolId) then Exit(True);
      end
      else if InLibrary(A.Name) then Exit(True);
  end;

  { The whole-graph sites ask AWholeGraph when the caller supplied one (the
    `lint <file>` rule cache); otherwise they compute here, exactly as before. }
  function WholeGraph(const AId: string): TArray<TLintFinding>;
  begin
    if Assigned(AWholeGraph) then Result:= AWholeGraph(AId)  // dl:ok ifthen-to-if-expression@d7e4 -- REVIEWED 2026-11-21 SLZ-S05: the autofix declined this shape (or its result would exceed dcc 1023-char line limit); branches are kept as statements, behaviour identical
    else Result:= CollectWholeGraphRule(AId, AStore, ALibraryStore);
  end;

  { 2.11: does an IF directive or an include file of the unit name it? No reference is stored for these. }
  function NamedOutOfSight(AFileId: Int64; const AName: string): Boolean;
  begin
    if SeenOf <> AFileId then
    begin
      SeenOf:= AFileId;
      Seen  := THiddenNames.OfIndexed(AStore, AFileId);
    end;
    Result:= Seen.Has(AName, 1, MaxInt);
  end;

  procedure Add(const AId, ASeverity, AMsg: string; const ASym: TSymbol);
  var
    F: TLintFinding;
  begin
    F:= Default(TLintFinding);
    F.RuleId  := AId;
    F.Severity:= ASeverity;
    F.Message := AMsg;
    F.FilePath:= Path;
    F.StartLine:= ASym.StartLine;
    F.StartCol := ASym.StartCol;
    F.EndLine:= ASym.StartLine;
    F.EndCol := ASym.StartCol + Length(ASym.Name);
    Findings.Add(F);
  end;

begin
  Result:= nil;
  if AStore = nil then Exit;
  Findings   := TList<TLintFinding>.Create;
  StemsOfName:= TDictionary<string, TArray<string>>.Create;
  PathOfFile := TDictionary<Int64, string>        .Create;
  UnitIndexed:= TDictionary<string, Boolean>      .Create;
  ExportsOfUnit:= TObjectDictionary<string, TDictionary<string, Boolean>>.Create([doOwnsValues]);
  UnitHasInit  := TDictionary<string, Integer>      .Create;
  UnitInitInfo := TDictionary<string, string>       .Create;
  InitDepOf    := TDictionary<string, string>       .Create;
  SeenOf       := 0;
  CanonOfName  := TDictionary<string, string>       .Create;
  UsesOfCanon  := TDictionary<string, TArray<string>>.Create;
  ProjRoots    := nil; { built on the first InitDepVerdict that needs a reach set }
  InlineUnitOfSym:= TDictionary<Int64, string>     .Create;
  InlineNeeds:= TInlineNeeds.Create(AStore, ALibraryStore);
  RefdIds    := TDictionary<Int64 , Boolean>      .Create;
  RefdNames  := TDictionary<string, Boolean>      .Create;
  Packaged   := TPackagedUnits.Create(AStore);
  Shared     := TSharedScope.Create(AStore, ASiblingStore, ASiblingNames);
  Certainty  := TUsesCertainty.Create(AStore, ALibraryStore, Shared); { 2.5 UNUSEDXPROJ25: judges shared hosts per project }
  Prof:= GetEnvironmentVariable('DRAGLINT_PROFILE') <> '';
  TraceRules:= GetEnvironmentVariable('DRAGLINT_DEBUG') <> '';
  TCirc:= 0;
  TEnum:= 0;
  TRts:= 0;
  TUuiu:= 0;
  TGod:= 0;
  TUpub:= 0;
  TUpriv:= 0;
  TAccess:= 0;
  TOuter:= 0;
  TGlob:= 0;
  TDupD:= 0;
  TCens:= 0;
  TPurity:= 0;
  LapNames:= nil;
  LapTicks:= nil;
  TRun0   := Tick;
  TLap    := TRun0;
  try
    RefSetsKnown:= False;
    Guard:= TRuleGuard.Start('');
    while Guard.NextPass do
    try
    { Built only for the rules that need them -- on a large index these are two
      scans of the whole refs table, which is pure waste for a --rule run that
      asks neither dead-code question. }
    if Guard.Open(['unused-public-symbol', 'unused-private-member'], WantRule('unused-public-symbol') or WantRule('unused-private-member')) then
    begin
      for var RId: Int64  in AStore.GetReferencedSymbolIds  do RefdIds  .AddOrSetValue(RId, True);
      for var RNm: string in AStore.GetReferencedNamesLower do RefdNames.AddOrSetValue(RNm, True);
      RefSetsKnown:= True;
    end;
    Lap('(referenced-id/name sets)');

    { circular-uses: whole-graph SCC pass (not per-file). }
    var T0: Int64:= Tick;
    if Due('circular-uses') then
      for var Cf in WholeGraph('circular-uses') do Findings.Add(Cf);
    { NR-C1: the per-unit view of the same cycles. OFF by default (OptedIn)
      until its corpus count is audited -- see CollectCycleParticipants. }
    if DueOpt('cycle-participant-unit') then
      for var Cp in CollectCycleParticipants(AStore) do Findings.Add(Cp);
    Inc(TCirc, Tick - T0);
    T0:= Tick;

    { global-only-uses-edge: whole-refs-graph pass (not per-file), and the ONE
      rule here that is gated on OptedIn as well as WantRule -- see the gate's
      own comment for why both are needed. }
    if DueOpt('global-only-uses-edge') then
      for var Gf in CollectGlobalOnlyUsesEdges(AStore, ALibraryStore) do Findings.Add(Gf);
    Inc(TGlob, Tick - T0);
    T0:= Tick;
    TLap:= T0;

    { duplicate-unit-on-search-path: one pass over the file list, grouped by unit stem. }
    if Due('duplicate-unit-on-search-path') then
      for var Df in CollectDuplicateUnits(AStore) do Findings.Add(Df);
    Lap('duplicate-unit-on-search-path');

    { dfm-property-not-declared (R1): whole-DFM pass. OFF by default AND gated
      on OptedIn, for the reason that gate exists -- an ungated run would walk
      every .dfm and every class chain on every lint-all and then have its
      findings discarded downstream, paying the cost invisibly. R3 measures the
      volume before the default moves. }
    if DueOpt('dfm-property-not-declared') then
      for var Pf in CollectDfmPropertyNotDeclared(AStore, ALibraryStore) do Findings.Add(Pf);
    Lap('dfm-property-not-declared');
    if DueOpt(DFM_INVALID_PROPERTY_VALUE_RULE) then
      for var Vf in CollectDfmInvalidPropertyValue(AStore, ALibraryStore) do Findings.Add(Vf);
    Lap(DFM_INVALID_PROPERTY_VALUE_RULE);
    if DueOpt(DFM_CLASS_NOT_COMPONENT_RULE) then
      for var Kf in CollectDfmClassNotComponent(AStore, ALibraryStore) do Findings.Add(Kf);
    Lap(DFM_CLASS_NOT_COMPONENT_RULE);

    { dependent-project-not-recompiled (R2): opens SIBLING indexes, so it is
      gated the same way and for the same reason. }
    if DueOpt('dependent-project-not-recompiled') then
      for var Rf2 in CollectDependentProjectNotRecompiled(AStore, ASiblingStore) do Findings.Add(Rf2);
    Lap('dependent-project-not-recomp');
    T0:= Tick; { PF2: these three were charged to TGlob ('global-only-uses-edge') until 150 }

    { duplicate-global-decl: whole-symbols pass (not per-file). ON by default
      and NOT OptedIn-gated -- 0.05 s on the 144 MB client index, symbols only,
      no refs join, so running it and discarding it is not the defect the
      sibling's gate exists to prevent. }
    if Due('duplicate-global-decl') then
      for var Df in WholeGraph('duplicate-global-decl') do
        Findings.Add(Df);
    Inc(TDupD, Tick - T0);
    T0:= Tick;

    { uses-global-census: whole-refs-graph pass, OFF by default and gated on
      OptedIn for the same reason as global-only-uses-edge -- 1.26 s on the
      144 MB client index, which a post-hoc config filter would have hidden
      perfectly while still charging for it. }
    if DueOpt('uses-global-census') then
      for var Cf in CollectUsesGlobalCensus(AStore) do Findings.Add(Cf);
    Inc(TCens, Tick - T0);
    T0:= Tick;

    { purity v2 rules (spec section 14): OFF by default and OptedIn-gated for
      the same reason as uses-global-census -- a full symbol_facts scan, plus a
      resolved-callers query per proven routine for 14.1, which a post-hoc
      config filter would hide perfectly while still charging for it. }
    { 2.1 N26: the seven read symbol_facts and the routines with facts ONCE between them (PurityAllFacts /
      PurityRoutines); nothing writes the store during the block. }
    { 2.4 RAWBYTESAV24, 2.7 for every rule of this routine: a rule that raises is named on stderr and left out
      (TRuleGuard). A collector returns its array whole, so a failed rule adds no partial findings.
      internal-test-crash is the test seam (owner ruling Q2): no catalogue entry, inert unless DRAGLINT_TEST_FAULT asks for it. }
    BeginPurityFactsScope(AStore);
    try
      if Guard.Open([INTERNAL_TEST_CRASH_RULE], MatchText(GetEnvironmentVariable(TEST_FAULT_ENV), TEST_CRASH_VALUES)) then InternalTestCrash;
      if DueOpt('discarded-effect-free-result') then Findings.AddRange(CollectDiscardedEffectFreeResult(AStore, AOnlyFileId));
      if DueOpt('query-name-with-effect') then Findings.AddRange(CollectQueryNameWithEffect(AStore, ALibraryStore));
      { assert-with-side-effect (INBOX 2026-09-23 rule 4): same gate, same reason. }
      if DueOpt('assert-with-side-effect') then Findings.AddRange(CollectAssertWithSideEffect(AStore, ALibraryStore));
      { lane B-EFFECT (DRagLint.Lint.EffectRules): same gate, same reason. }
      if DueOpt('side-effect-in-short-circuit') then Findings.AddRange(CollectSideEffectInShortCircuit(AStore, AOnlyFileId, ALibraryStore));
      if DueOpt('property-getter-with-effect') then Findings.AddRange(CollectPropertyGetterWithEffect(AStore, AOnlyFileId, ALibraryStore));
      if DueOpt('ui-access-in-thread-transitive') then Findings.AddRange(CollectUiAccessInThreadTransitive(AStore, AOnlyFileId));
      { 1.42: same gate, same reason. }
      if DueOpt('effect-free-in-loop-invariant') then Findings.AddRange(CollectEffectFreeInLoopInvariant(AStore, AOnlyFileId));
    finally
      TAstParseCache.ClearAbove;
      EndPurityFactsScope;
    end;
    Inc(TPurity, Tick - T0);
    T0:= Tick;

    { enum-helper-separate-units (Task 7, enum-helper-generator milestone):
      whole-DB helper-edge pass (not per-file). ON by default -- do NOT add
      this id to DoLintAll's inline disabled array or DoLintProject's
      DefDisabled build-up (CLI.pas); this is the sole gate that keeps it
      genuinely ON at runtime in both lint paths. }
    if Due('enum-helper-separate-units') then
      for var Ef in WholeGraph('enum-helper-separate-units') do
        Findings.Add(Ef);
    Inc(TEnum, Tick - T0);
    T0:= Tick;

    { repeated-type-switch (v0.80 #14): cross-file case-selector grouping pass. }
    if Due('repeated-type-switch') then
      for var Rf in WholeGraph('repeated-type-switch') do Findings.Add(Rf);
    Inc(TRts, Tick - T0);
    TLap:= Tick;

    { enum-ordinal-persisted (lane X6): ON by default, NOT OptedIn-gated -- one
      refs read per file that names a sink, symbols by kind, no per-row query. }
    if Due('enum-ordinal-persisted') then
      for var Eo in WholeGraph('enum-ordinal-persisted') do Findings.Add(Eo);
    Lap('enum-ordinal-persisted');
    { unused-enum-value (lane B-ENUM; ON since ENUMRULES 2026-10-28, the caller opts it in) and OptedIn-gated --
      a refs read per file, which a post-hoc config filter would hide while still charging for it. }
    if DueOpt(UNUSED_ENUM_VALUE_RULE) then
      for var Uv in CollectUnusedEnumValue(AStore) do Findings.Add(Uv);
    Lap('unused-enum-value');
    { unused-global (1.40 lane unusedg): unit-level const / var / type nothing names; one refs read per file. }
    if DueOpt(UNUSED_GLOBAL_RULE) then
      for var Ug in CollectUnusedGlobal(AStore, Shared, OptedIn(UNUSED_GLOBAL_ALL_SECTIONS)) do Findings.Add(Ug);
    Lap('unused-global');
    { lookup-source-filtered (1.62 lane LOOKUP-LINT, spec 4.1): OFF by default, OptedIn-gated -- it opens the field repository and resolves every lookup field. }
    if DueOpt(LOOKUP_SOURCE_FILTERED_RULE) then
      for var Ls in CollectLookupSourceFiltered(AStore) do Findings.Add(Ls);
    Lap('lookup-source-filtered');
    { read-never-assigned (owner request #5b, 1.40 lane flow): OptedIn-gated like unused-enum-value --
      a refs read per file plus source text, whole-project by nature (one unit cannot prove "never"). }
    if DueOpt(READ_NEVER_ASSIGNED_RULE) then
      for var Rn in CollectReadNeverAssigned(AStore, ALibraryStore, Shared) do Findings.Add(Rn);
    Lap('read-never-assigned');
    { 2.7 NEWRULE27-A: three rules of src\lint\v270; one SQL prefilter each, then the source text of the suspects only. }
    if DueOpt(FIELD_WRITTEN_NEVER_READ_RULE) then
      Findings.AddRange(CollectFieldWrittenNeverRead(AStore, ALibraryStore));
    Lap(FIELD_WRITTEN_NEVER_READ_RULE);
    if DueOpt(RESET_MISSES_FIELD_RULE) then
      Findings.AddRange(CollectResetMissesField(AStore, ALibraryStore));
    Lap(RESET_MISSES_FIELD_RULE);
    if DueOpt(OVERRIDE_CHANGES_DEFAULT_RULE) then
      Findings.AddRange(CollectOverrideChangesDefault(AStore, ALibraryStore));
    Lap(OVERRIDE_CHANGES_DEFAULT_RULE);
    { global-formatsettings-modified, index arm (v163 FP-TAIL163): Inc / var-argument writes the .scm query cannot see;
      needs a 1.63 index (refs.access_mode), silent on an older one. }
    if Due(FORMATSETTINGS_MODIFIED_RULE) then
      for var Fs in CollectFormatSettingsNonAssignWrites(AStore) do Findings.Add(Fs);
    Lap(FORMATSETTINGS_MODIFIED_RULE);
    { datamodule-form-global (1.42 lane ruleset; ON since 1.52 DEFAULTS): whole-project by nature (both ends live in the index). }
    { 1.68 LINTPERF3: the four InitSections collectors below share one index graph (BeginInitGraphShare). }
    BeginInitGraphShare;
    try
    if DueOpt(INIT_ORDER_HAZARD_RULE) then
      for var Is_ in CollectInitOrderHazard(AStore) do Findings.Add(Is_);
    Lap('init-order-hazard');
    { cycle-edge-in-include (152c lane INCR): ON, project-wide; the same groups as circular-uses. }
    if DueOpt(CYCLE_EDGE_IN_INCLUDE_RULE) then
      for var Ci in CollectCycleEdgeInIncludeRule(AStore) do Findings.Add(Ci);
    Lap('cycle-edge-in-include');
    if DueOpt(FINALIZATION_AFTER_DEPENDENCY_RULE) then
      for var Is_ in CollectFinalizationAfterDependency(AStore) do Findings.Add(Is_);
    Lap('finalization-after-dependency');
    if DueOpt(HEAVY_INITIALIZATION_RULE) then
      for var Is_ in CollectHeavyInitialization(AStore, ALibraryStore) do Findings.Add(Is_);
    Lap('heavy-initialization');
    if DueOpt(GLOBAL_NEVER_FREED_RULE) then
      for var Is_ in CollectGlobalNeverFreed(AStore, ALibraryStore) do Findings.Add(Is_);
    Lap('global-set-in-init-never-freed');
    finally
      EndInitGraphShare;
    end;
    if DueOpt(DATAMODULE_FORM_GLOBAL_RULE) then
      for var Dm in CollectDataModuleFormGlobal(AStore, ALibraryStore) do Findings.Add(Dm);
    Lap('datamodule-form-global');
    { parameter-type-too-wide (1.46 lane t4; ON since 1.52 lane PTW): the narrow-param plan's fixes -- a routine scan plus a file read per routine, which a post-hoc filter would hide while still charging for it. }
    if DueOpt(PARAM_TOO_WIDE_RULE) then
      for var Pw in CollectParamTooWide(AStore, ALibraryStore, AOnlyFileId) do Findings.Add(Pw);
    Lap('parameter-type-too-wide');
    { The rules on index fact F1 (1.44 lane rulesf1): OptedIn-gated -- one refs read and one parse per file.
      An index older than 1.44 answers nothing (see the unit). }
    var RefTypeWanted: TArray<string>:= nil;
    if WantRule(IS_ALWAYS_TRUE_RULE) and OptedIn('is-always-true') then RefTypeWanted:= RefTypeWanted + [IS_ALWAYS_TRUE_RULE];
    if WantRule(IS_NEVER_TRUE_RULE) and OptedIn('is-never-true') then RefTypeWanted:= RefTypeWanted + [IS_NEVER_TRUE_RULE];
    if WantRule(UPCAST_THEN_DOWNCAST_RULE) and OptedIn('upcast-then-downcast') then RefTypeWanted:= RefTypeWanted + [UPCAST_THEN_DOWNCAST_RULE];
    if WantRule(WITH_ON_TEMPORARY_RULE) and OptedIn('with-on-temporary') then RefTypeWanted:= RefTypeWanted + [WITH_ON_TEMPORARY_RULE];
    if WantRule(INTERFACE_HOLDER_RULE) and OptedIn('interface-holder-of-non-refcounted') then RefTypeWanted:= RefTypeWanted + [INTERFACE_HOLDER_RULE];
    if WantRule(ARGUMENT_NARROWS_RULE) and OptedIn('argument-narrows') then RefTypeWanted:= RefTypeWanted + [ARGUMENT_NARROWS_RULE];
    if WantRule(REDUNDANT_CAST_RULE) and OptedIn('redundant-cast') then RefTypeWanted:= RefTypeWanted + [REDUNDANT_CAST_RULE];
    if WantRule(UNSAFE_TYPECAST_RULE) and OptedIn('unsafe-typecast-without-is') then RefTypeWanted:= RefTypeWanted + [UNSAFE_TYPECAST_RULE];
    if WantRule(UI_ACCESS_IN_THREAD_TYPED_RULE) and OptedIn('ui-access-in-thread-typed') then RefTypeWanted:= RefTypeWanted + [UI_ACCESS_IN_THREAD_TYPED_RULE];
    if WantRule(QUIT_FROM_THREAD_RULE) and OptedIn('quit-from-thread') then RefTypeWanted:= RefTypeWanted + [QUIT_FROM_THREAD_RULE];
    if Guard.Open(RefTypeWanted, RefTypeWanted <> nil) then
      for var Rt in CollectRefTypeRules(AStore, ALibraryStore, RefTypeWanted, AOnlyFileId) do Findings.Add(Rt);
    Lap('ref-type rules (F1)');
    { gap-rules wave, lane G8. The two DFM rules and uses-movable-to-implementation are ON by
      default and walk one table each (uses-movable back ON in lane IMOV after REFTYPE: 0 FP on
      engine 114 / ORM3 243, and the engine dogfood --fix --apply builds); virtual-never-overridden
      scans every file's symbols, so it is OFF by default and OptedIn-gated. }
    if Due('dfm-event-handler-missing') then
      for var Hf in WholeGraph('dfm-event-handler-missing') do Findings.Add(Hf);
    Lap('dfm-event-handler-missing');
    { ancestor-not-in-project (1.42 lane enum, owner ruling 2026-11-03): ERROR, ON by
      default. One class scan plus a file-head read per form unit; needs the library index
      (silent without it -- see the unit). }
    if Due('ancestor-not-in-project') then
      for var An in CollectAncestorNotInProject(AStore, ALibraryStore) do Findings.Add(An);
    Lap('ancestor-not-in-project');
    { opaque-to-analysis (1.42 lane opaque): OFF, OptedIn-gated -- two refs reads per routine plus
      the library oracle; needs the library index (silent without it -- see the unit). }
    if DueOpt(OPAQUE_TO_ANALYSIS_RULE) then
      for var Oa in CollectOpaqueToAnalysis(AStore, ALibraryStore, AOnlyFileId) do Findings.Add(Oa);
    Lap('opaque-to-analysis');
    { rtti-unavailable (wave 152b lane RTTI): OFF, OptedIn-gated -- reads every source file from disk. }
    if DueOpt(RTTI_UNAVAILABLE_RULE) then
      for var Ru in CollectRttiUnavailable(AStore, ALibraryStore, AOnlyFileId) do Findings.Add(Ru);
    Lap('rtti-unavailable');
    { data-clump / speculative-generality (v162 Q2RULES, G-58 / G-59): OFF, OptedIn-gated -- each reads the metrics sections of the index file. }
    if DueOpt(DATA_CLUMP_RULE) then
      for var Dc in CollectDataClump(AStore) do Findings.Add(Dc);
    Lap('data-clump');
    if DueOpt(SPECULATIVE_GENERALITY_RULE) then
      for var Sg in CollectSpeculativeGenerality(AStore) do Findings.Add(Sg);
    Lap('speculative-generality');
    if Due('dfm-password-edit-unmasked') then
      for var Pw in CollectDfmPasswordEditUnmasked(AStore) do Findings.Add(Pw);
    Lap('dfm-password-edit-unmasked');
    if Due('uses-movable-to-implementation') then
      for var Um in CollectUsesMovableToImplementation(AStore, AOnlyFileId) do
        Findings.Add(Certainty.ClassifyMovable(Um, ExportNamesFor(Copy(Um.Message, 1, Pos(' ', Um.Message + ' ') - 1))));
    Lap('uses-movable-to-implementation');
    if DueOpt('virtual-never-overridden') then
      for var Vn in CollectVirtualNeverOverridden(AStore, ALibraryStore) do Findings.Add(Vn);
    Lap('virtual-never-overridden');

    except
      on E: Exception do Guard.Failed(E);
    end;

    { ONE FILE when the caller names one (`lint <file>`): every finding this loop
      emits is stamped with the loop's own Path, and the memos it fills are caches
      keyed by unit, so visiting only AOnlyFileId cannot change that file's answer
      -- it only skips computing everyone else's. The relational half (RefdIds /
      RefdNames above) is still built from the whole store.
      DLTester DLT.T4ds3.LintFileScopedLoopParity pins it. }
    if AOnlyFileId > 0 then
      FileIds:= [AOnlyFileId]
    else
      FileIds:= AStore.GetAllFileIds;
    for Fid in FileIds do
    begin
      var TF: Int64:= Tick;
      Path := AStore.GetFilePath(Fid);
      Syms := nil;
      Guard:= TRuleGuard.Start(Path);
      while Guard.NextPass do
      try
      if Guard.Open(PER_FILE_RULES, True, {ASelfGuarded=}True) then Syms:= AStore.FindSymbolsByFile(Path);
      Inc(TOuter, Tick - TF);

      { unused-unit-in-uses: build the set of file IDs referenced from this file.
        Skip files with no uses entries to avoid the O(refs) cost for every file. }
      { A program/package uses clause is the project's unit-INCLUSION list, not an
        import list: a .dpr legitimately names every unit it links even when its
        main block references no symbol from any of them. Only a .pas import can
        be a dead import, so never run this rule on .dpr/.dpk. }
      var TU: Int64:= Tick;
      if Due('unused-unit-in-uses') and
         not (SameText(ExtractFileExt(Path), '.dpr') or SameText(ExtractFileExt(Path), '.dpk')) then
      begin
        UsesList:= AStore.GetUnitUsesForFile(Fid);
        if (Length(UsesList) > 0) and not OnlyCollectsUnits(AStore, Fid, UsesList) then
        begin
          { Build the set of unit stems referenced from this file.
            Mirror the uses-audit approach: map each ref's NameText via
            FindSymbolsByExactName to the stem of the file defining it.
            This correctly handles refs where SymbolId is 0 (unresolved). }
          RefdUnitStems:= TDictionary<string, Boolean>.Create;
          try
            { NAMES referenced by this file, lowercased -- not unit stems.
              The receiver is included because `IniFile.ReadString` references
              TIniFile through the receiver's type, not through NameText. }
            Refs:= AStore.GetReferencesFromFile(Fid);
            for Ref in Refs do
            begin
              AddRefName(RefdUnitStems, Ref.NameText    );
              AddRefName(RefdUnitStems, Ref.ReceiverText);
              { v156 FP-PR: `Coll[I]` names no member; it is what expands an inline default-property accessor. }
              if SameText(Ref.Kind, CRefKindIndexAccess) then RefdUnitStems.AddOrSetValue(CInlineIndexTrigger, True);
            end;
            { v156 FP-PR: AN ATTRIBUTE IS A USE OF <Name>Attribute. `[Inject]` names InjectAttribute by its
              short form and `[Spring.Container.Common.Inject]` emits no ref at all, so the unit that
              declares the attribute class read as a dead import (removing it: W1025 unsupported
              language feature 'custom attribute', and the injection silently stops). The attributes
              table carries both spellings; the last dotted segment joins the names, with and without
              the suffix. }
            if AStore.HasAttributes then
              for var Attr: TAttributeRow in AStore.GetAttributes(Fid) do
              begin
                var AttrName: string:= Copy(Attr.Name, LastDelimiter('.', Attr.Name) + 1, MaxInt);
                AddRefName(RefdUnitStems, AttrName);
                AddRefName(RefdUnitStems, AttrName + CAttributeSuffix);
              end;
            { UNUSEDUNIT-INLINE (1.40): A CALL TO AN `inline` ROUTINE NEEDS ITS
              UNIT. `I.Gray.At(1)` names nothing GridU exports -- the type arrives
              through another unit's record field -- yet dcc needs GridU in uses to
              expand the inline TByteGrid.At (H2443 otherwise). The call ref is
              already resolved and symbols.directives has carried `inline` since
              v22, so this is a read, not an extractor change. Recorded under a
              '#inline:' key, which no identifier can collide with. A NON-inline
              member call keeps nothing alive: dcc needs no unit for it. }
            for Ref in Refs do
              if (Ref.SymbolId > 0) and (SameText(Ref.Kind, 'call') or SameText(Ref.Kind, 'member-access')) then { v156 FP-PR: `Coll.Touch` without parentheses is a member-access ref }
              begin
                var InlUnit: string;
                if not InlineUnitOfSym.TryGetValue(Ref.SymbolId, InlUnit) then
                begin
                  var Callee: TSymbol:= AStore.GetSymbolById(Ref.SymbolId);
                  InlUnit:= '';
                  if (Callee.Id > 0) and (' ' + LowerCase(Callee.Directives) + ' ').Contains(' inline ') then
                    InlUnit:= LowerCase(ChangeFileExt(ExtractFileName(AStore.GetFilePath(Callee.FileId)), ''));
                  InlineUnitOfSym.Add(Ref.SymbolId, InlUnit);
                end;
                if InlUnit <> '' then RefdUnitStems.AddOrSetValue('#inline:' + InlUnit, True);
              end;
            { B6: A CLASS THE SIBLING .DFM INSTANTIATES IS A USE OF ITS UNIT.
              The .dfm is a separate `files` row with its own id and emits ZERO
              refs of its own, so Fid -- the .PAS id -- could never see it. A
              component dropped on a form therefore contributed nothing here and
              the unit declaring it read as a dead import: ~23 of DataCopy's 66
              findings. The rule's message has been carrying the confession
              ("classes instantiated only by the sibling .dfm ... are invisible
              to this check") in place of the behaviour.

              Lint-side only. The type name is ALREADY in the index, on the DFM
              symbol's `signature` (kind=component, signature='TMyWidget'), so
              this needs no extractor change and no reindex -- which is what
              kept it out of the banked extractor work.

              ONLY THE INSTANTIATED TYPE. The component's own NAME (`Widget1`)
              references nothing, and unioning it in would keep alive any unit
              that happened to export a symbol of that name.

              Gated on the file existing rather than asked unconditionally:
              unused-unit-in-uses is 32.2 s of a 37.4 s pass, the one place in
              this rule set where a careless extra query per file is measurable.
              Most units have no DFM, and a stat is far cheaper than the read. }
            var DfmPath: string:= ChangeFileExt(Path, '.dfm');
            { v161 FP-SCOPE: the sibling .dfm instantiates a DevExpress (Tcx / Tdx) component -> the IDE re-adds
              cx* / dx* units to uses whatever the .pas names (see IsIdeRequiredUnit). }
            var DfmHasDx: Boolean:= False;
            var DfmTextRead: Boolean:= False;
            if FileExists(DfmPath) then
              for var DfmSym in AStore.FindSymbolsByFile(DfmPath) do
                if DfmSym.Kind in [skForm, skComponent] then
                begin
                  AddRefName(RefdUnitStems, DfmSym.Signature);
                  if DfmSym.Signature.StartsWith('Tcx', True) or DfmSym.Signature.StartsWith('Tdx', True) then
                    DfmHasDx:= True;
                end;

            { Check each used unit: flag if its stem is absent from the ref set. }
            for U in UsesList do
            begin
              { Skip self-reference. }
              if SameText(LowerCase(U.UnitName), LowerCase(ChangeFileExt(ExtractFileName(Path), ''))) then Continue;
              { Skip implicit/side-effect units. }
              { 1.52.1 INITDEP: the init-dependency facts win over this allow-list -- an allow-listed
                unit whose facts prove its registration lands nowhere live is still checked below. }
              var DepTargets: string;
              if IsSideEffectUnit(U.UnitName) and (InitDepVerdict(U.UnitName, DepTargets) <> CInitDepDead) then Continue;
              if DfmHasDx and IsIdeRequiredUnit(U.UnitName, AIdeRequiredUnits) then Continue; { v161 FP-SCOPE: IDE-required DevExpress unit of a DFM unit }
              { Skip known built-ins never in the index. }
              if SameText(U.UnitName, 'System') or SameText(U.UnitName, 'SysInit') then Continue;
              { WHAT THE UNIT EXPORTS is the only thing an import can keep alive.
                Conservative in the same way as before -- an empty export set
                means the unit is in NEITHER the project nor the library index,
                and an unseen unit is never reported. That gate is load-bearing:
                removing it yields 208 findings on DataCopy, nearly all wrong. }
              var UnitExports: TDictionary<string, Boolean>:= ExportNamesFor(U.UnitName);
              if UnitExports.Count = 0 then Continue;
              var UsesAnyExport: Boolean:= False;
              for var ExportName: string in UnitExports.Keys do
                if RefdUnitStems.ContainsKey(ExportName) then
                begin
                  UsesAnyExport:= True;
                  Break;
                end;
              if (not UsesAnyExport) and RefdUnitStems.ContainsKey('#inline:' + LowerCase(U.UnitName)) then UsesAnyExport:= True; { UNUSEDUNIT-INLINE }
              if (not UsesAnyExport) and InlineNeeds.Proves(UsesList, RefdUnitStems, U.UnitName) then UsesAnyExport:= True; { v156 FP-PR: needed for inline expansion (H2443) }
              { PREC28-B: 'DataSet = OrderModule.Orders' in the sibling .dfm is a use of the unit of OrderModule. The text is
                read once, and only when a finding would follow. }
              if (not UsesAnyExport) and (not DfmTextRead) and FileExists(DfmPath) then
              begin
                DfmTextRead:= True;
                AddDfmModules(DfmPath, RefdUnitStems);
              end;
              if (not UsesAnyExport) and DfmTextRead then
                for var ExportName: string in UnitExports.Keys do
                  if RefdUnitStems.ContainsKey(DFM_MODULE_KEY + ExportName) then UsesAnyExport:= True;
              { 2.11: the unit is needed for a name in an IF directive or in an include file. The compiler is silent when such a
                name goes, so the finding would lose the program a branch. }
              if not UsesAnyExport then UsesAnyExport:= NamedOutOfSight(Fid, U.UnitName);
              if not UsesAnyExport then
                for var One: THiddenName in Seen.Names do
                  if UnitExports.ContainsKey(LowerCase(One.Name)) then UsesAnyExport:= True;
              if not UsesAnyExport then
              begin
                UF:= Default(TLintFinding);
                UF.RuleId  := 'unused-unit-in-uses';
                { INFO, NOT WARNING, AND THIS IS AN INTERIM -- see the two named
                  fixes below. Downgraded 2026-08-31 on a MEASURED report from
                  DataCopy, who did not guess: they commented out each candidate,
                  compiled, and kept only what survived.

                    66 findings, 23 tested -> 20 genuinely safe,
                    1 broke the COMPILE, 2 built clean and were unsafe at RUNTIME.

                  So the rule does find real dead imports -- it simply cannot yet
                  tell them from the load-bearing ones, and it is wrong ~13% of
                  the time in the direction of breaking the product.

                  TWO SYSTEMATIC BLIND SPOTS, both already known:
                    * TYPE HELPER methods are not counted as references.
                      `TPath.GetFileName(X).ToUpper.Contains(Y)` names no symbol
                      from System.SysUtils, but ToUpper/Contains are TStringHelper
                      and live there. Removing it fails with E2671. This is the
                      same helper-ref resolution gap already in
                      stats\draglint-gaps.log.
                    * A unit whose only contribution is `initialization`, or whose
                      classes are instantiated by the sibling .DFM rather than by
                      the .pas. The compiler cannot catch either: the EurekaLog
                      call-stack provider silently stops registering, and a
                      DFM-registered DevExpress class raises EClassNotFound at
                      form-streaming time after a perfectly clean build. Those are
                      also the units the IDE itself wrote into the uses clause when
                      the components were dropped -- the rule is telling the user
                      to undo the designer.

                  WHY DOWNGRADE RATHER THAN SUPPRESS: the 20 true positives are
                  real and worth surfacing. Why not leave it at warning: a warning
                  that breaks the build 1 time in 23 trains people to ignore
                  warnings, which is this repo's own standing rule about a rule
                  that is on but permanently ignored.

                  BOTH NAMED BLIND SPOTS ARE NOW CLOSED. (b), the sibling-DFM
                  one, shipped earlier -- see the B6 block above, which reads the
                  DFM component's `signature` and was already removing ~23 of
                  DataCopy's 66 findings. (a), the type-helper one, is closed by
                  the FindHelperMemberNamesInUnit read in ExportNamesFor above.

                  What remains is the THIRD hazard in DataCopy's list, and it is
                  the one nothing in the index can settle: a unit whose only
                  contribution is its `initialization` section. The compiler
                  cannot catch it either -- EurekaLog's call-stack provider just
                  silently stops registering.

                  So the severity is PER FINDING rather than blanket, because a
                  blanket answer in either direction is wrong: 1,899 of
                  library-Win64's 5,671 units have an initialization section, so
                  roughly a third of all imports carry the unverifiable risk and
                  two thirds do not.

                    no initialization section -> WARNING. Nothing invisible is
                      left; the two blind spots that produced DataCopy's three
                      bad calls are both read now.
                    HAS an initialization section -> INFO, and the message says
                      so by name. Removing it can break at RUNTIME after a
                      perfectly clean build, which is precisely the finding that
                      must not read as routine. }
                { 1.52.1 INITDEP: the init-dependency facts decide first (spec
                  2026-11-19-init-dependency-facts-design): a registration that lands in a unit the
                  project reaches without this import keeps it; a complete fact set that lands
                  nowhere live makes it a WARNING below; no verdict falls through to the allow-list /
                  idle-proof handling. Guard: tests\autotest\run_init_dependency_facts.ps1. }
                var DepVerdict: Integer:= InitDepVerdict(U.UnitName, DepTargets);
                { 2.4 UNUSEDUNIT24: CInitDepNeeded no longer hides the finding -- TUsesCertainty makes it certain when
                  the unit stays linked through another edge (this entry is dead), else possible (init-effect). }
                var HasInit: Boolean;
                { A finalization section or class constructor/destructor links the unit
                  as surely as an initialization one, but unlike it the finding is not
                  even informational: the unit is excluded outright (D3). }
                if (DepVerdict <> CInitDepDead) and IsRegistrationUnit(U.UnitName) then Continue; { registration unit: linked for its init section (SLZ-RULE1); a complete init-dependency verdict (Dead) wins over the allow-list }
                UnitHasSideEffectSection(U.UnitName, HasInit); { 2.4 UNUSEDUNIT24: a finalization / class-ctor-only unit is reported now; TUsesCertainty decides certain or possible }
                var InitInfo: string:= if HasInit then InitSectionInfo(U.UnitName) else '';
                { 2.3 TESTREFS23: a DUnitX fixture unit is linked for its registration (an area manifest's uses). }
                if (',' + LowerCase(InitInfo) + ',').Contains(',registertestfixture,') then Continue;
                UF.Severity:= if HasInit and (InitInfo <> '#') then 'info' else 'warning';
                if InitInfo = '#' then
                  UF.Message:= Format('Unit ''%s'' is listed in the uses clause but no symbols from it are referenced -- dead import. Its initialization section only assigns the unit''s own variables and constants (no registration, no call), so removing it changes nothing.', [U.UnitName])
                else
                  UF.Message:= if HasInit then Format('Unit ''%s'' is listed in the uses clause but no symbols from it are referenced -- possible dead import. It HAS an initialization section, so it may still be doing its work through that: removing it can build cleanly and fail at runtime. VERIFY BEFORE REMOVING.', [U.UnitName])
                    else Format('Unit ''%s'' is listed in the uses clause but no symbols from it are referenced -- dead import. Type-helper members and classes instantiated by the sibling .dfm ARE counted, and this unit has no initialization section.', [U.UnitName]);
                if (InitInfo <> '') and (InitInfo <> '#') then UF.Message:= UF.Message + ' Its initialization section references: ' + InitInfo + '.';
                if DepVerdict = CInitDepDead then
                begin
                  UF.Severity:= 'warning';
                  UF.Message := Format('Unit ''%s'' is listed in the uses clause but no symbols from it are referenced -- dead import. Its initialization section registers only into %s, which nothing else in the project uses (init-dependency facts), so removing it changes nothing.', [U.UnitName, DepTargets]);
                end;
                UF.Message  := UF.Message + U.IncludeSuffix; { N-06 }
                UF.FilePath := Path;
                UF.StartLine:= U.HostLine;
                UF.StartCol := U.HostCol;
                UF.EndLine  := U.HostLine;
                UF.EndCol   := U.HostCol + Length(U.UnitName);
                Certainty.AddUnused(UF, Fid, U.UnitName, U.IncludeSuffix, UnitExports, DepVerdict = CInitDepDead);
                Findings.Add(UF);
              end;
            end; // for U
          finally
            RefdUnitStems.Free;
          end;
        end; // if Length(UsesList) > 0
      end; // if WantRule
      Inc(TUuiu, Tick - TU);

      { one walk over the file's symbols answers all three, so they are left out together }
      if Guard.Open(SYMBOL_WALK_RULES, WantRule('god-class') or WantRule('unused-public-symbol') or WantRule('unused-private-member')) then
      begin
      { Build the property-accessor guard set for unused-private-member.
        ParseCache.Get re-uses an already-parsed tree when available; cost
        is near-zero on subsequent calls for the same file within a run.
        Must be freed at end of per-file scope (see finally below). }
      PropAccessors:= nil;
      var TA: Int64:= Tick;
      if WantRule('unused-private-member') then
        PropAccessors:= BuildPropertyAccessorSet(Path);
      Inc(TAccess, Tick - TA);
      { v156 FP-INJ: a private field/method decorated with a DI attribute (Spring4D [Inject]) is
        written/called by the container through RTTI, so zero references is its normal state. }
      InjIds:= nil;
      if WantRule('unused-private-member') and AStore.HasAttributes then
      begin
        InjIds:= TDictionary<Int64, Boolean>.Create;
        for var Atr: TAttributeRow in AStore.GetAttributes(Fid) do
          if (Atr.SymbolId > 0) and IsDiInjectAttribute(Atr.Name) then InjIds.AddOrSetValue(Atr.SymbolId, True);
      end;
      try

        for Sym in Syms do
        begin
          var TS: Int64:= Tick;
          { god-class: a class with both many methods and many fields. }
          if WantRule('god-class') and (Sym.Kind = skClass) then
          begin
            Children:= AStore.FindAllChildSymbols(Sym.Id);
            NMethods:= 0;
            NFields := 0;
            for Ch in Children do
              case Ch.Kind of
                skMethod, skFunction, skProcedure, skConstructor, skDestructor: Inc(NMethods);
                skField: Inc(NFields);
              end;
            { NOISEFIX-167: a designer-owned form (the root class of the .dfm beside
              its unit) carries its components as fields by construction -- ORM3
              noise audit, 4 of 9 FPs. }
            if IsDesignerFormClass(Path, Sym.Name) then NFields:= 0;
            if (NMethods > 20) and (NFields > 15) then  // dl:ok magic-literal@ddfd -- REVIEWED 2026-11-21 SLZ-S05: literal 20,15; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
              Add('god-class', 'info', Format('God class: %s has %d methods and %d fields -- consider splitting responsibilities', [Sym.Name, NMethods, NFields]), Sym);
          end;
          Inc(TGod, Tick - TS);
          TS:= Tick;

          { unused-public-symbol: an exported (interface-section) free routine that
            nothing in the index references or calls -- likely dead public API.
            Restricted to unit-level routines (not class methods) so DFM-wired
            event handlers and virtual/override methods are not false positives. }
          if RefSetsKnown and WantRule('unused-public-symbol') and not Packaged.Contains(AStore.GetFilePath(Sym.FileId)) and (Sym.Section = 'interface') and (Sym.Kind in [skFunction, skProcedure]) and (Sym.ParentId > 0) and  // dl:ok boolean-expression-complexity@97d0 -- REVIEWED 2026-12-28 OPEN311: one operator more, the units of a package are left out; REVIEWED 2026-12-25: one operator more, the unit is judged only when the reference sets are known; REVIEWED 2026-11-21 SLZ-S05: 5 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
            (not LowerCase(Sym.Modifiers).Contains('override')) and not SameText(Sym.Name, 'Register') then
          begin
            Parent:= AStore.GetSymbolById(Sym.ParentId);
            { 2.3 TESTREFS23: a routine the --counterpart-db index (the test project) references is used. }
            if (Parent.Id = Sym.ParentId) and (Parent.Kind = skUnit) and
               ((ACounterpartStore = nil) or (Length(ACounterpartStore.FindCallersByName(Sym.Name)) = 0)) then
              if not IsReferenced(Sym) then
              begin
                { A SHARED UNIT MAKES THIS RULE'S CONCLUSION UNPROVABLE, so say
                  what is actually known instead of asserting dead API.

                  IsReferenced asks ONE project's index. YADF, YADFOT and
                  YADFSetup are three projects over one source folder, so a
                  routine defined in a shared unit and called only from a sibling
                  is unreferenced HERE and very much alive. Measured 2026-08-16:
                  5 of 6 YADF findings were false this way -- SaveOptionsToIni
                  alone has 10 caller refs in sibling DBs.

                  NOT SUPPRESSED, deliberately. The one genuine finding in that
                  set (OptionsHelpText, 0 refs anywhere) lives in YADF.Options.pas,
                  which is itself shared -- skipping shared units would have
                  traded a false positive for a false negative in the same file.
                  So the finding stands and the MESSAGE carries the caveat, with
                  the sibling projects named from the unit's own dl:shared header
                  so the reader knows exactly where to look before deleting.
                  Severity drops to hint because a question this index cannot
                  answer should not block a true-zero run.
                  See docs\INBOX-unused-public-symbol-lies-on-shared-units.md. }
                { SHARED-UNIT-SCOPE (1.41, owner ruling: UNION). The listing projects are
                  the header's names PLUS every manifest project whose index holds this
                  unit (DRagLint.Lint.SharedScope); "used" in a sibling is the caller-ref
                  predicate validated on YADF above. A listing index that is missing or
                  stale proves nothing, so that case is silent now (it used to report
                  with "check there"). }
                var UPath: string:= AStore.GetFilePath(Sym.FileId);
                var UName: string:= Sym.Name;
                var UProjs: string;
                case Shared.Judge(UPath,
                       function(const S: ISymbolStore): Boolean
                       begin
                         Result:= Length(S.FindCallersByName(UName)) > 0;
                       end, UProjs) of
                  svNotShared:
                    Add('unused-public-symbol', 'info',
                      Format('Exported routine %s has no references in the index -- possible dead public API', [Sym.Name]), Sym);
                  svUnusedEverywhere:
                    Add('unused-public-symbol', 'hint',
                      Format('Exported routine %s is not referenced in this project, nor in the project(s) its unit is shared with (%s).',
                             [Sym.Name, UProjs]), Sym);
                  svUndecided:
                    NoteUndecidedSite(UPath, Sym.StartLine, 'unused-public-symbol', Shared.Blocker);
                end;              end
              else if IsOwnUnitOnly(Sym) then
              begin
                { Own-unit tier. A SHARED unit (dl:shared) is skipped: a sibling
                  project may call the routine, and this index cannot see it. }
                var OPath: string:= AStore.GetFilePath(Sym.FileId);
                if (OPath = '') or (Length(DRagLint.Lint.SharedUnit.TSharedUnit.ProjectsOf(OPath)) <= 1) then
                  Add('unused-public-symbol', 'hint',
                    Format('Exported routine %s is only referenced within its own unit -- its visibility could be reduced (move it to the implementation section)', [Sym.Name]), Sym);
              end;
          end;
          Inc(TUpub, Tick - TS);
          TS:= Tick;

          { unused-private-member: a private or strict private member (method,
            field, const, nested type) that has zero references in the index.
            Guards:
              - skip virtual/override (may be called via dispatch table);
              - skip if any reference exists (conservative);
              - skip property accessors: getter/setter methods and backing fields
                that appear in a property's 'read'/'write' clause have zero
                FindReferencesTo + FindCallersByName because the index does NOT
                record a reference from the property declaration to its accessor.
                PropAccessors (built above from the file's AST declProp nodes via
                the 'getter' and 'setter' grammar fields) covers this case exactly.
            Published members are never private so DFM-streamed components are
            not affected. }
          if RefSetsKnown and WantRule('unused-private-member') then
          begin
            PrivModifiers:= LowerCase(Sym.Modifiers);
            IsPrivate:= (PrivModifiers.Contains('private'));
            if IsPrivate and
              (Sym.Kind in [skMethod, skFunction, skProcedure, skConstructor, skDestructor,
                            skField, skConstDecl, skTypeAlias, skClass, skInterface, skRecord, skEnum]) and
              (not PrivModifiers.Contains('override')) and
              { A message handler -- `procedure WMSize(var M: TWMSize); message WM_SIZE;`
                -- is dispatched by the VCL through the message table and is NEVER
                called by name, so "no references" is its normal, correct state,
                not dead code. Same dispatch argument as the virtual/override
                guard beside it. }
              (not PrivModifiers.Contains('message')) and
              (not Sym.IsVirtual) then
            begin
              { Skip members whose name appears as a property accessor or backing
                storage in this file (exact AST match; case-insensitive). }
              if (PropAccessors <> nil) and PropAccessors.ContainsKey(LowerCase(Sym.Name)) then
                { property accessor or backing field -- not dead code, skip }
              else
              if (InjIds <> nil) and InjIds.ContainsKey(Sym.Id) then
                { v156 FP-INJ: DI-injected by RTTI -- not dead code, skip }
              else
              { 2.8 PREC28-B: `function IFoo.GetId = GetFooId;` is a method resolution clause, no member that could be called }
              if (not Sym.Name.Contains('.')) and (not IsReferenced(Sym)) and (not UsedWithTypeArguments(Path, Sym.Name, Sym.StartLine))  // dl:ok boolean-expression-complexity@50a1 -- INT28: one shape test; its terms are the cases the comment above names
                 and (not RequiredByInterface(Sym)) and (not KeepsForeignLayout(AStore, Path, Sym))
                 and not NamedOutOfSight(Fid, Sym.Name)
                 { a field that only keeps the layout of a record or a class }
                 and not ((Sym.Kind = skField) and TRegEx.IsMatch(Sym.Name, '^F?_?(dummy|reserved|padding|filler|unused)\w*$', [roIgnoreCase])) then  // dl:ok regex-created-in-loop@318e -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
                Add('unused-private-member', 'warning',
                  Format('Private member ''%s'' has no references in the index -- possible dead code', [Sym.Name]), Sym);
            end;
          end;
          Inc(TUpriv, Tick - TS);

        end; // for Sym

      finally
        InjIds.Free;
        PropAccessors.Free;
        PropAccessors:= nil;
      end;

      end;
      except
        on E: Exception do Guard.Failed(E);
      end;
    end; // for Fid
    if Prof then
    begin
      Writeln(ErrOutput, '  PROJECT-RULES BREAKDOWN');
      ProfLine('circular-uses'             , TCirc  );
      ProfLine('global-only-uses-edge'     , TGlob  );
      ProfLine('duplicate-global-decl'     , TDupD  );
      ProfLine('uses-global-census'        , TCens  );
      ProfLine('purity-v2 rules'           , TPurity);
      ProfLine('enum-helper-separate-units', TEnum  );
      ProfLine('repeated-type-switch'      , TRts   );
      ProfLine('unused-unit-in-uses'       , TUuiu  );
      ProfLine('god-class'                 , TGod   );
      ProfLine('unused-public-symbol'      , TUpub  );
      ProfLine('unused-private-member'     , TUpriv );
      ProfLine('  (accessor-set parse)'    , TAccess);
      ProfLine('  (per-file store reads)'  , TOuter );
      var Listed: Int64:= TCirc + TGlob + TDupD + TCens + TPurity + TEnum + TRts + TUuiu + TGod + TUpub + TUpriv + TAccess + TOuter;
      for var Li:= 0 to High(LapNames) do
      begin
        ProfLine(LapNames[Li], LapTicks[Li]);
        Inc(Listed, LapTicks[Li]);
      end;
      ProfLine('(untimed remainder)', Tick - TRun0 - Listed);
      Writeln(ErrOutput, Format('    %-28s %10d file(s)', ['per-file loop', Length(FileIds)]));
      Flush(ErrOutput);
    end;
    Guard:= TRuleGuard.Start('');
    while Guard.NextPass do
    try
      if Guard.Open(['unused-unit-in-uses'], True, {ASelfGuarded=}True) then Certainty.ClassifyUnused(Findings); { 2.4 UNUSEDUNIT24: after every candidate edge is known (the anchor gate) }
    except
      on E: Exception do Guard.Failed(E);
    end;
    Result:= Findings.ToArray;
  finally
    Shared     .Free;
    Packaged   .Free;
    RefdNames  .Free;
    RefdIds    .Free;
    UnitIndexed.Free;
    ExportsOfUnit.Free;
    UnitHasInit.Free;
    UnitInitInfo.Free;
    InitDepOf.Free;
    CanonOfName.Free;
    UsesOfCanon.Free;
    ProjRoots.Free;
    InlineUnitOfSym.Free;
    InlineNeeds.Free;
    Certainty  .Free;
    PathOfFile .Free;
    StemsOfName.Free;
    Findings   .Free;
  end;
end; // function

class function TProjectLintRules.CollectWholeGraphRule(const ARuleId: string; const AStore: ISymbolStore;
  const ALibraryStore: ISymbolStore): TArray<TLintFinding>;
begin
  Result:= nil;
  if AStore = nil then Exit;
  if      SameText(ARuleId, 'circular-uses'             ) then Result:= CollectCircularUses(AStore)
  else if SameText(ARuleId, 'duplicate-global-decl'     ) then Result:= CollectDuplicateGlobalDecls(AStore, ALibraryStore)
  else if SameText(ARuleId, 'enum-helper-separate-units') then Result:= CollectEnumHelperSeparateUnits(AStore)
  else if SameText(ARuleId, 'repeated-type-switch'      ) then Result:= CollectRepeatedTypeSwitch(AStore)
  else if SameText(ARuleId, 'enum-ordinal-persisted'    ) then Result:= CollectEnumOrdinalPersisted(AStore)
  else if SameText(ARuleId, 'dfm-event-handler-missing' ) then Result:= CollectDfmEventHandlerMissing(AStore, ALibraryStore);
end;

class function TProjectLintRules.CheckLayering(const AStore: ISymbolStore; const AConfigPath: string): TArray<TLintFinding>;
var
  Findings  : TList<TLintFinding>             ;
  Obj       : TJSONObject                     ;
  LayerNames: TStringList                     ;
  LayerPats : TDictionary<string, TStringList>;
  Allow     : TDictionary<string, TStringList>;
  FileIds   : TArray<Int64>                   ;
  Fid       : Int64                          ;
  Path      : string                         ;
  Syms      : TArray<TSymbol>                 ;
  Sym       : TSymbol                        ;
  UsingUnit : string                         ;
  UsingLayer: string                         ;
  UsesList  : TArray<TUnitUse>                ;
  U         : TUnitUse                       ;
  TgtLayer  : string                         ;
  AllowSet  : TStringList                     ;
  F         : TLintFinding                    ;

  function LayerOf(const AUnit: string): string;
  var
    Pats: TStringList;
  begin
    Result:= '';
    for var LItem in LayerNames do
      if LayerPats.TryGetValue(LItem, Pats) and TGlob.MatchesAny(AUnit, Pats.ToStringArray) then Exit(LItem);
  end;

begin
  Result:= nil;
  if AStore = nil then Exit;
  Obj:= ReadLayersFile(AConfigPath);

  Findings  := TList<TLintFinding>.Create;
  LayerNames:= TStringList.Create;
  LayerPats := TDictionary<string, TStringList>.Create;
  Allow     := TDictionary<string, TStringList>.Create;
  try
    var LayersArr:= Obj.GetValue('layers');
    if LayersArr is TJSONArray then
      for var I:= 0 to TJSONArray(LayersArr).Count - 1 do
      begin
        var Le:= TJSONArray(LayersArr).Items[I];
        if (Le is not TJSONObject) then Continue;
        var Nm:= TJSONObject(Le).GetValue('name');
        if (Nm is not TJSONString) then Continue;
        var LName:= TJSONString(Nm).Value;
        var Pats:= TStringList.Create;
        var Mt:= TJSONObject(Le).GetValue('match');
        if Mt is TJSONArray then
          for var J:= 0 to TJSONArray(Mt).Count - 1 do
            if TJSONArray(Mt).Items[J] is TJSONString then Pats.Add(TJSONString(TJSONArray(Mt).Items[J]).Value);
        LayerNames.Add(LName);
        LayerPats.AddOrSetValue(LName, Pats);
      end;

    var AllowArr:= Obj.GetValue('allow');
    if AllowArr is TJSONArray then
      for var I:= 0 to TJSONArray(AllowArr).Count - 1 do
      begin
        var Ae:= TJSONArray(AllowArr).Items[I];
        if (Ae is not TJSONObject) then Continue;
        var Fr:= TJSONObject(Ae).GetValue('from');
        if (Fr is not TJSONString) then Continue;
        var FrLow:= LowerCase(TJSONString(Fr).Value);
        var Lst: TStringList;
        if not Allow.TryGetValue(FrLow, Lst) then begin Lst:= TStringList.Create;
        Allow.Add(FrLow, Lst); end;
        var ToV:= TJSONObject(Ae).GetValue('to');
        if ToV is TJSONArray then
          for var J:= 0 to TJSONArray(ToV).Count - 1 do
            if TJSONArray(ToV).Items[J] is TJSONString then Lst.Add(LowerCase(TJSONString(TJSONArray(ToV).Items[J]).Value));
      end;

    FileIds:= AStore.GetAllFileIds;
    for Fid in FileIds do
    begin
      Path:= AStore.GetFilePath(Fid);
      UsingUnit:= '';
      Syms:= AStore.FindSymbolsByFile(Path);
      for Sym in Syms do
        if Sym.Kind = skUnit then
        begin
          UsingUnit:= Sym.QualifiedName;
          if UsingUnit = '' then UsingUnit:= Sym.Name;
          Break;
        end;
      if UsingUnit = '' then Continue;
      UsingLayer:= LayerOf(UsingUnit);
      if UsingLayer = '' then Continue;
      UsesList:= AStore.GetUnitUsesForFile(Fid);
      for U in UsesList do
      begin
        TgtLayer:= LayerOf(U.UnitName);
        if (TgtLayer = '') or SameText(TgtLayer, UsingLayer) then Continue;
        var Ok:= False;
        if Allow.TryGetValue(LowerCase(UsingLayer), AllowSet) then Ok:= AllowSet.IndexOf(LowerCase(TgtLayer)) >= 0;
        if not Ok then
        begin
          F:= Default(TLintFinding);
          F.RuleId  := 'layering-violation';
          F.Severity:= 'warning';
          F.Message := Format('Layering violation: %s (layer %s) must not use %s (layer %s)', [UsingUnit, UsingLayer, U.UnitName, TgtLayer]) + U.IncludeSuffix; { N-06 }
          F.FilePath:= Path;
          F.StartLine:= U.HostLine;
          F.StartCol := U.HostCol;
          F.EndLine:= U.HostLine;
          F.EndCol := U.HostCol + Length(U.UnitName);
          Findings.Add(F);
          if Findings.Count >= 500 then Break;  // dl:ok large-magic-number@80f2, magic-literal@80f2 -- REVIEWED 2026-11-21 SLZ-S05: literal 500,80,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
        end;
      end;
    end;
    Result:= Findings.ToArray;
  finally
    for var Pats in LayerPats.Values do Pats.Free;
    for var Lst in Allow.Values do Lst.Free;
    LayerPats.Free;
    Allow.Free;
    LayerNames.Free;
    Findings.Free;
    Obj.Free;
  end;
end; // function

end.
