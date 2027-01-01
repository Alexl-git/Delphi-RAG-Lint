unit DRagLint.LSP.Completion;

interface

uses
  System.JSON
  , System.IOUtils
  , System.Generics.Collections
  , System.Types
  , DRagLint.Core       .Model
  , DRagLint.Core       .Interfaces
  , DRagLint.Lint       .Linter
  , DRagLint.Lint       .TargetCompiler  { TTargetRuleGate: the target-compiler gate of BuildDiagnostics (1.38) }
  ;

const
  /// <summary>How the title of the action begins that writes a review marker; the rule id follows. It hides a finding and
  /// repairs nothing: the server lists it behind the repairs, and the VS Code extension never applies it as a fix.</summary>
  REVIEW_ACTION_TITLE = 'Mark as reviewed: ';

type
  // v0.20: LSP response builders for completion, signatureHelp, diagnostics.
  /// <summary><!-- drag-lint:auto sum -->v0.20: LSP response builders for completion,
  /// signatureHelp, diagnostics.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.BuildScopedDiagnostics (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.ComputeCompletion (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.FullRulesLoop (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Proxy.Merge.WithFullCheckMissing (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.LSP.Proxy.Merge, DRagLint.LSP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspCompletion = class
    public
      /// <param name="AKind"><!-- drag-lint:auto type -->TSymbolKind</param>
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: 7; 22; 8; 13; 20; 2; 4; 10;
      /// 5; 9; 21; 6; 1.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.MakeCompletionItem (DRagLint.LSP.Completion.pas)</para>
      /// <para>Complexity: 13 (cyclomatic, outer body), 17 lines (full implementation)</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildFixActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesActions"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function MapSymbolKindToLspKind(AKind: TSymbolKind): Integer;
      // ASevText is the string severity stored in TLintFinding.Severity
      // ('error', 'warning', 'info', 'hint').
      /// <param name="ASevText"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: 1; 2; 3; 4.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto -->ASevText is the string severity stored in TLintFinding.Severity
      /// ('error', 'warning', 'info', 'hint').
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.DiagnosticsFromLintJson (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: System.SysUtils.SameText/2</para>
      /// <para>Pure</para>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildFixActions"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function MapLintSeverityToLspSeverity(const ASevText: string): Integer;
      // v0.26: map compiler finding severity ('Error'|'Warning'|'Hint'|
      // 'Information') to LSP DiagnosticSeverity (1=Error, 2=Warning,
      // 3=Information, 4=Hint).
      /// <summary><!-- drag-lint:auto sum -->v0.26: map compiler finding severity
      /// ('Error'|'Warning'|'Hint'| 'Information') to LSP DiagnosticSeverity (1=Error,
      /// 2=Warning, 3=Information, 4=Hint).</summary>
      /// <param name="ASev"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: 1; 2; 3; 4.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: System.SysUtils.SameText/2</para>
      /// <para>Pure</para>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildFixActions"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function MapCompilerSeverityToLspSeverity(const ASev: string)                                       : Integer    ;
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
      /// <returns><!-- drag-lint:auto -->TJSONArray -- Observed:
      /// BuildCompletionItems(TArray&lt;ISymbolStore&gt;.Create(AStore), AFile, ALine,
      /// ACol).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas), DRagLint.LSP.Server.TLSPServer.HandleCompletion (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Recursive</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildFixActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesActions"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildCompletionItems(const AStore: ISymbolStore; const AFile: string; ALine, ACol: Integer): TJSONArray ; overload;

      /// <summary>Completion items at a position, resolved against EVERY open index.</summary>
      /// <param name="AStores">All open databases, the file's own project index
      /// first. Single-store completion silently returned nothing whenever the
      /// declaring type lived in another database -- a project-local variable of
      /// an RTL/VCL/third-party class, which is most variables in practice.</param>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
      /// <returns><!-- drag-lint:auto -->TJSONArray -- Observed: TJSONArray.Create.</returns>
      /// <remarks>
      /// Prefer this overload. The single-store one delegates here.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.ComputeCompletion (DRagLint.LSP.Proxy.Merge.pas)</para>
      /// <para>Calls: Copy, DRagLint.Core.Encoding.IsNameChar, DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByPrefix, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.LiveDocs.TLiveDocuments.Readable, DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.LSP.Completion.EnclosingTypeDescendsFrom, DRagLint.LSP.Completion.TLspCompletion.MakeCompletionItem, DRagLint.Query.CopyShadow.KeepSymbols (+10 more)</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Complexity: 31 (cyclomatic, outer body), 157 lines (full implementation)</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Core.Encoding.IsNameChar"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByPrefix"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Readable"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildCompletionItems(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer): TJSONArray ; overload;
      /// <summary>The completion items for a position, and whether there are more.</summary>
      /// <param name="AStores">Every index that answers for the file.</param>
      /// <param name="AFile">Path of the file; the editor's text counts when it was sent.</param>
      /// <param name="ALine">1-based line.</param>
      /// <param name="ACol">1-based character column of the caret.</param>
      /// <param name="AIncomplete">True when names were cut: the reply must say isIncomplete, or the client filters the
      /// first letter's list for the rest of the word and never sees them.</param>
      /// <returns>A new array; the caller owns it. After a dot the members of the type; else the names of
      /// DRagLint.LSP.BareNames, whose sortText begins with the scope.</returns>
      class function BuildCompletionItems(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer; out AIncomplete: Boolean): TJSONArray ; overload;
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: nil; EmptySigHelp;
      /// TJSONObject.Create.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleSignatureHelp (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Copy, DRagLint.Core.Encoding.IsNameChar, DRagLint.Core.LiveDocs.TLiveDocuments.Readable, DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.Doc.Regions.TDocRegions.StripForDisplay, DRagLint.LSP.Completion.TLspCompletion.EmptySigHelp, DRagLint.LSP.Completion.TLspCompletion.StripParamModifier, DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4, Pos, System.Classes.TStringList.Add (+12 more)</para>
      /// <para>Complexity: 37 (cyclomatic, outer body), 193 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.Encoding.IsNameChar"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Readable"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines"/>
      /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.StripForDisplay"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.EmptySigHelp"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildSignatureHelp(const AStore: ISymbolStore; const AFile: string; ALine, ACol: Integer)  : TJSONObject;
      // v0.26: AStore is optional; when supplied, compiler_findings for this file
      // are merged into the result alongside lint findings.
      /// <summary><!-- drag-lint:auto sum -->v0.26: AStore is optional; when supplied,
      /// compiler_findings for this file are merged into the result alongside lint
      /// findings.</summary>
      /// <param name="ALinter"><!-- drag-lint:auto type -->const TLinter</param>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore = nil</param>
      /// <returns><!-- drag-lint:auto -->TJSONArray -- Observed:
      /// BuildDiagnostics(ALinter, AFile, AStore, Default(TTargetRuleGate)).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.BuildScopedDiagnostics (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildFixActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesActions"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildDiagnostics(const ALinter: TLinter; const AFile: string; const AStore: ISymbolStore = nil): TJSONArray; overload;
      /// <summary>BuildDiagnostics under a target-compiler gate (1.38): a lint
      /// finding the gate drops is not published, and a default-off compat rule
      /// the gate forces on is published.</summary>
      /// <param name="ALinter">The linter; nil = no lint findings.</param>
      /// <param name="AFile">The file to diagnose.</param>
      /// <param name="AStore">Store for compiler findings and type-aware checks, or nil.</param>
      /// <param name="AGate">The gate of the file's target compiler (BuildTargetGate).
      /// Default(TTargetRuleGate) drops nothing and forces nothing on.</param>
      /// <returns>A new array; the caller owns it.</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// The 3-argument overload is this one with an inactive gate, so a
      /// run at the default target (37) publishes exactly what it did before.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/3 (DRagLint.LSP.Completion.pas), DRagLint.LSP.Server.TLSPServer.OwnFindings (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindCompilerFindingsForFile, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware, DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat, DRagLint.Diagnostics.CloneChecks.TCloneChecker.Check, DRagLint.Lint.Config.TLintConfig.ApplySeverity, DRagLint.Lint.HouseStyle.THouseStyleFilter.Active (+48 more)</para>
      /// <para>Returns: TJSONArray.Create</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Complexity: 42 (cyclomatic, outer body), 349 lines (full implementation)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCompilerFindingsForFile"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildDiagnostics(const ALinter: TLinter; const AFile: string; const AStore: ISymbolStore;
        const AGate: TTargetRuleGate): TJSONArray; overload;
      /// <summary>The target_compiler of the lint config that governs AFile (the
      /// up-tree drag-lint-lint.json / drag-lint.json BuildDiagnostics loads).</summary>
      /// <param name="AFile">A source file.</param>
      /// <returns>The config's target_compiler token, or '' when no config names one.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.TargetGateFor (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Lint.Config.TLintConfig.Load, DRagLint.LSP.Completion.DiscoverLintConfig</para>
      /// <para>Returns: TLintConfig.Load(DiscoverLintConfig(AFile), '').TargetCompiler</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Load"/>
      /// <seealso cref="DRagLint.LSP.Completion.DiscoverLintConfig"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LintConfigTargetCompiler(const AFile: string): string; static;
      /// <summary>What is wrong with the profile name the editor's config of AFile asks for.</summary>
      /// <param name="AFile">A source file.</param>
      /// <returns>TLintConfig.ProfileProblem of the config BuildDiagnostics lints with; '' when the name exists, none is given or the config cannot be read.</returns>
      class function ProfileProblem(const AFile: string): string; static;
      /// <summary>Builds the rule gate of target compiler pTarget from the rule catalog.</summary>
      /// <param name="pTarget">A CompilerVersion.</param>
      /// <returns>The gate; at DEFAULT_TARGET_COMPILER an inactive gate with Target
      /// set and no catalog read.</returns>
      /// <exception cref="EArgumentException"><!-- drag-lint:auto exc -->via DRagLint.Lint.TargetCompiler.TTargetRuleGate.Build: TTargetRuleGate.Build: the id / needs / compat_since arrays differ in length</exception>
      /// <remarks>
      /// Reads the rules folder; callers cache the result per target.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.TargetGateFor (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog, DRagLint.Lint.TargetCompiler.TTargetRuleGate.Build</para>
      /// <para>Returns: Default(TTargetRuleGate); TTargetRuleGate.Build(pTarget, Ids, Needs, Since)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog"/>
      /// <seealso cref="DRagLint.Lint.TargetCompiler.TTargetRuleGate.Build"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildTargetGate(pTarget: Integer): TTargetRuleGate; static;
      /// <summary>Maps the bare ARRAY that lint <file> --json prints to LSP diagnostics
      /// (C1, lsp --full-rules). Same severity map as BuildDiagnostics, source is
      /// 'drag-lint', code is the rule id.</summary>
      /// <param name="AJson">The raw stdout of lint <file> --json: a JSON array of objects with
      /// rule (or rule_id), severity, start_line, start_col, end_line, end_col, message (1-based).</param>
      /// <returns>A new array (caller owns), empty for []; nil when AJson is not a JSON array,
      /// so the caller can fall back to BuildDiagnostics.</returns>
      /// <remarks>
      /// Pure. Findings without a rule id are skipped, and so are those of a form file (FormFindings has them).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.FullCheckMissing (DRagLint.LSP.Completion.pas), DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.FullRulesLoop (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.PublishDiagnostics (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.Report, DRagLint.Lint.RuleCatalog.IsRoutineMetricRule, DRagLint.LSP.Completion.TLspCompletion.DiagnosticsFromLintJson.IntField, DRagLint.LSP.Completion.TLspCompletion.MapLintSeverityToLspSeverity, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONArray.TEnumerator.GetCurrent, System.JSON.TJSONArray.TEnumerator.MoveNext, System.JSON.TJSONNumber.Create/1 (+9 more)</para>
      /// <para>Returns: nil; TJSONArray.Create</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 68 lines (full implementation)</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.Report"/>
      /// <seealso cref="DRagLint.Lint.RuleCatalog.IsRoutineMetricRule"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.DiagnosticsFromLintJson.IntField"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.MapLintSeverityToLspSeverity"/>
      /// <seealso cref="System.JSON.TJSONArray.AddElement"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function DiagnosticsFromLintJson(const AJson: string): TJSONArray;
      /// <summary>The findings a unit's check has for its form file (2.16), as a publishDiagnostics notification for that file:
      /// their lines are lines of the .dfm / .fmx.</summary>
      /// <param name="AUnit">The unit that was checked, full path.</param>
      /// <param name="AJson">The raw stdout of lint <file> --json; '[]' takes the findings away.</param>
      /// <param name="ACount">The number of findings in it.</param>
      /// <returns>A new object, the caller owns it; nil when the unit has no form file or AJson is no JSON array.</returns>
      class function FormFindings(const AUnit, AJson: string; out ACount: Integer): TJSONObject; static;
      /// <summary>The diagnostic at the top of a file whose full check did not answer (2.10).</summary>
      /// <returns>A new object; the caller owns it. Its code is DRagLint.Core.Notices.NOTICE_FULL_CHECK_MISSING.</returns>
      class function FullCheckMissing: TJSONObject; static;
      /// <summary>Code actions for diagnostics on AFile in the given range. Returns
      /// a JSON array of CodeAction objects with edits to insert reviewed-markers.</summary>
      /// <param name="AFile">Path to the source file.</param>
      /// <param name="AStartLine">1-based start line of the range.</param>
      /// <param name="AStartCol">1-based start column of the range.</param>
      /// <param name="AEndLine">1-based end line of the range.</param>
      /// <param name="AEndCol">1-based end column of the range.</param>
      /// <param name="ADiagnostics">JSON array of diagnostic objects in LSP format (0-based lines).</param>
      /// <returns>JSON array of CodeAction objects; empty when no actions apply.</returns>
      /// <remarks>
      /// Pure function. Insertion must use TReviewMarkers.InsertInto().
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/2, DRagLint.Lint.MarkerHash.ExpectedHash, DRagLint.Lint.MarkerHash.FormFileRefusal, DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow, DRagLint.Lint.ReviewMarker.TReviewMarkers.InsertInto, DRagLint.Lint.ReviewMarker.TReviewMarkers.Parse, DRagLint.Lint.RuleCatalog.DocCommentMarkerLine, DRagLint.Lint.RuleCatalog.IsRoutineMetricRule, DRagLint.LSP.Completion.PathToFileUri, System.Classes.TStringList.Create/0 (+18 more)</para>
      /// <para>Returns: TJSONArray.Create</para>
      /// <para>Complexity: 23 (cyclomatic, outer body), 162 lines (full implementation)</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
      /// <seealso cref="DRagLint.Lint.MarkerHash.ExpectedHash"/>
      /// <seealso cref="DRagLint.Lint.MarkerHash.FormFileRefusal"/>
      /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.HashWindow"/>
      /// <seealso cref="DRagLint.Lint.ReviewMarker.TReviewMarkers.InsertInto"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildCodeActions(const AFile: string; AStartLine, AStartCol, AEndLine, AEndCol: Integer;
        const ADiagnostics: TJSONArray): TJSONArray;
      /// <summary>The unit-missing-from-uses diagnostics of AFile, each carrying
      /// its uses edits in data.fixes for the codeAction that follows.</summary>
      /// <param name="AFile">Path to the source file.</param>
      /// <param name="AStores">The file's context stores (its project index and
      /// the platform library); the first that indexes AFile is the file store.</param>
      /// <returns>A new array (caller owns); empty when no store indexes the file,
      /// the rule is disabled by the lint config, or nothing is missing.</returns>
      /// <remarks>
      /// Honours the drag-lint-lint.json config and dl:ok markers like
      /// BuildDiagnostics. data = {"unit", "section", "fixes": [{"title",
      /// "line", "character" (0-based), "newText", "isPreferred"}]}.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.PublishDiagnostics (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.Core.UsesInsert.TUsesText.SectionWord, DRagLint.Lint.Config.TLintConfig.ApplySeverity, DRagLint.Lint.Config.TLintConfig.Load, DRagLint.Lint.Config.TLintConfig.ShouldKeep, DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze, DRagLint.LSP.Completion.DiscoverLintConfig, DRagLint.LSP.Completion.MarkerReviews, DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesDiagnostics.Pos0 (+7 more)</para>
      /// <para>Returns: TJSONArray.Create</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines"/>
      /// <seealso cref="DRagLint.Core.UsesInsert.TUsesText.SectionWord"/>
      /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplySeverity"/>
      /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Load"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildMissingUsesDiagnostics(const AFile: string; const AStores: TArray<ISymbolStore>): TJSONArray;
      /// <summary>Quick-fix code actions (kind quickfix) for the
      /// unit-missing-from-uses diagnostics on lines AStartLine..AEndLine.</summary>
      /// <param name="AFile">Path to the source file.</param>
      /// <param name="AStartLine">1-based first line of the requested range.</param>
      /// <param name="AEndLine">1-based last line of the requested range.</param>
      /// <param name="ADiagnostics">Diagnostics as BuildMissingUsesDiagnostics makes them.</param>
      /// <returns>A new array (caller owns): one action per offered edit, the
      /// recommended one first and marked isPreferred.</returns>
      /// <remarks>
      /// Pure. Each action inserts text at one position (a zero-width
      /// TextEdit), so the editor keeps the rest of the buffer untouched.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.LSP.Completion.PathToFileUri, DRagLint.LSP.UsesOnSave.TUsesOnSave.AddMissingImportAction, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONArray.GetCount, System.JSON.TJSONArray.GetValue, System.JSON.TJSONBool.Create, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Clone, System.JSON.TJSONObject.Create/0, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.GetValue/2, System.SysUtils.SameText/2</para>
      /// <para>Returns: TJSONArray.Create</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 50 lines (full implementation)</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <seealso cref="DRagLint.LSP.Completion.PathToFileUri"/>
      /// <seealso cref="DRagLint.LSP.UsesOnSave.TUsesOnSave.AddMissingImportAction"/>
      /// <seealso cref="System.JSON.TJSONArray.AddElement"/>
      /// <seealso cref="System.JSON.TJSONArray.Create"/>
      /// <seealso cref="System.JSON.TJSONArray.GetCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildMissingUsesActions(const AFile: string; AStartLine, AEndLine: Integer;
        const ADiagnostics: TJSONArray): TJSONArray;
      /// <summary>"Fix: &lt;rule&gt;" quickfixes for the drag-lint findings on the lines
      /// asked about, from the existing autofixers of a short list of rules
      /// (mixed-case-hex, length-zero-compare, deprecated-rtl-function).</summary>
      /// <param name="AFile">Local path of the document.</param>
      /// <param name="AStartLine">First line asked about, 1-based.</param>
      /// <param name="AEndLine">Last line asked about, 1-based.</param>
      /// <param name="ADiagnostics">The client's diagnostics; stays the caller's. nil answers [].</param>
      /// <returns>A NEW array of CodeAction objects the caller owns, one per fix, each
      /// with one WorkspaceEdit on AFile.</returns>
      /// <remarks>
      /// Reads the live buffer, not the disk. A diagnostic older than the
      /// buffer gets no action: every edit must replace text the buffer really holds.
      /// A fix that is risky, needs a newer compiler than the target, or is not on the
      /// list is never offered; "Fix it" in the IDE and `lint --fix` remain for those.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines, DRagLint.Lint.Autofix.BuildBufferFixEdits, DRagLint.Lint.FixTier.RuleFixTier, DRagLint.LSP.Completion.EditsHoldOn, DRagLint.LSP.Completion.FixableFindingOf, DRagLint.LSP.Completion.PathToFileUri, DRagLint.LSP.Completion.TLspCompletion.BuildFixActions.Pos0, System.Classes.TStringList.Create/0, System.Classes.TStrings.AddStrings/1, System.JSON.TJSONArray.AddElement (+7 more)</para>
      /// <para>Returns: TJSONArray.Create</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines"/>
      /// <seealso cref="DRagLint.Lint.Autofix.BuildBufferFixEdits"/>
      /// <seealso cref="DRagLint.Lint.FixTier.RuleFixTier"/>
      /// <seealso cref="DRagLint.LSP.Completion.EditsHoldOn"/>
      /// <seealso cref="DRagLint.LSP.Completion.FixableFindingOf"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildFixActions(const AFile: string; AStartLine, AEndLine: Integer;
        const ADiagnostics: TJSONArray): TJSONArray;
    private
      /// <param name="ASym"><!-- drag-lint:auto type -->const TSymbol</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: TJSONObject.Create.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetSymbolDoc, DRagLint.Doc.Regions.TDocRegions.StripForDisplay, DRagLint.LSP.Completion.TLspCompletion.MapSymbolKindToLspKind, DRagLint.Symbol.Describe.DescribeTypeKind, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.SysUtils.LowerCase/1, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1</para>
      /// <para>Complexity: 15 (cyclomatic, outer body), 101 lines (full implementation)</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolDoc"/>
      /// <seealso cref="DRagLint.Doc.Regions.TDocRegions.StripForDisplay"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.MapSymbolKindToLspKind"/>
      /// <seealso cref="DRagLint.Symbol.Describe.DescribeTypeKind"/>
      /// <seealso cref="System.JSON.TJSONNumber.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function MakeCompletionItem(const ASym: TSymbol; const AStore: ISymbolStore): TJSONObject;
      /// <summary><!-- drag-lint:auto sum -->TLspCompletion</summary>
      /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: TJSONObject.Create.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildSignatureHelp (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <para>Pure</para>
      /// <seealso cref="System.JSON.TJSONArray.Create"/>
      /// <seealso cref="System.JSON.TJSONNumber.Create"/>
      /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
      /// <seealso cref="System.JSON.TJSONObject.Create"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function EmptySigHelp                                                       : TJSONObject;
      /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildSignatureHelp (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: Copy, System.StrUtils.StartsText, System.SysUtils.Trim</para>
      /// <para>Pure</para>
      /// <seealso cref="System.StrUtils.StartsText"/>
      /// <seealso cref="System.SysUtils.Trim"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems"/>
      /// <seealso cref="DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function StripParamModifier(const AName: string)                            : string     ;
  end;

/// <summary>Records the drive-letter form of a file:/// URI the client sent, so every URI the
/// server builds afterwards (PathToFileUri, TLSPServer.FileToUri) is in that same form.</summary>
/// <param name="AUri">Any URI from the client. Only a file:/// URI whose path starts with a drive
/// letter changes the recorded form: `C:` / `c:` (IDE plugin) or `c%3A` (VS Code).</param>
/// <remarks>
/// Process-wide state: one LSP server per process talks to one client. Written and read
/// on the request thread only; not guarded for concurrent writers.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Server.TLSPServer.FileFromUri (DRagLint.LSP.Server.pas)</para>
/// <para>Calls: Copy, DRagLint.LSP.Completion.IsDriveLetter, System.StrUtils.StartsText, System.SysUtils.CharInSet/2, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.LSP.Completion.IsDriveLetter"/>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure NoteClientFileUri(const AUri: string);

/// <summary>Maps a local path to the percent-encoded file:/// URI the client holds for it.</summary>
/// <param name="APath">A local path; backslashes become slashes.</param>
/// <returns>file:/// + the path with space, '#' and other unsafe characters %-encoded; once the
/// client sent a drive-letter URI (NoteClientFileUri) the drive letter's case and its colon
/// (`:` or `%3A`) follow the client's form, so the result equals the client's URI for the same
/// document. Before that, the drive is written as the path has it, with a plain colon.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildCodeActions (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildFixActions (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildMissingUsesActions (DRagLint.LSP.Completion.pas), DRagLint.LSP.Server.TLSPServer.FileToUri (DRagLint.LSP.Server.pas)</para>
/// <para>Calls: Copy, DRagLint.LSP.Completion.IsDriveLetter, System.SysUtils.LowerCase/1, System.SysUtils.StringReplace, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.UpperCase/1</para>
/// <para>Returns: FILE_URI_PREFIX + Encoded</para>
/// <seealso cref="DRagLint.LSP.Completion.IsDriveLetter"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <seealso cref="System.SysUtils.UpperCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PathToFileUri(const APath: string): string;

implementation

uses
  DRagLint.Lint.ReviewMarker,
  DRagLint.Symbol.Describe, { one shared type describer -- hover uses it too }
  DRagLint.Lint.Config,
  DRagLint.Diagnostics.CloneChecks,
  DRagLint.Diagnostics.AstChecks,
  DRagLint.Resolver.TypeAt,
  System.StrUtils,
  System.Classes,
  System.SysUtils,
  DRagLint.V280.CompilerNeeds,
  DRagLint.Doc.Regions
  , DRagLint.Core.DirWalk { ParentDirOrEmpty: the config walk stops at the drive / UNC root }
  , DRagLint.Lint.InReach { InReachBeginRun / InReachEndRun }
  , DRagLint.Lint.QueryRules { TQueryTypeOracleScope -- the .scm rules' type oracle (O2) }
  , DRagLint.Lint.HouseStyle { THouseStyleFilter: house-style params on the IDE path (2.4 HOUSEPROFB24) }
  , DRagLint.Core.Encoding  { TSourceFile.Report }
  , DRagLint.Core.Notices   { NOTICE_UNREADABLE_FILES }  // dl:ok uses-global-census@9a74 -- REVIEWED 2026-12-25 LOCK27: the ids of that unit are its interface
  , DRagLint.Core.LiveDocs  { v(live-buffer): unsaved editor text, consulted before disk }
  , DRagLint.Lint.IndexRule { 2.9 QRULE29 }
  , DRagLint.Lint.IndexRuleFile
  , DRagLint.Lint.RuleCatalog  { BUILTIN_RULES_OFF_BY_DEFAULT -- the CLI's default-off set }
  , DRagLint.Lint.RuleGuard    { 2.7: a rule that raises costs only its own findings }
  , DRagLint.Lint.FormMarker
  , DRagLint.Lint.MarkerHash   { MarkerVerdict: legacy + versioned metric markers (v1511 Y4) }
  , DRagLint.Lint.EffectFilter
  , DRagLint.Lint.Supersede    { 2.4 MARKSUP24: DropSupersededTwins, as the CLI }
  , System.Math                { Max: the H2 doc-comment marker span }
  , DRagLint.Core.UsesInsert   { TUsesSection / SectionWord: unit-missing-from-uses data }
  , DRagLint.Lint.MissingUses  { unit-missing-from-uses: findings + their uses edits } // dl:unit DRagLint.Lint.MissingUses accepted -- MISSING_USES_RULE is the rule id the checker reports under, so the id travels with TMissingUsesChecker
  , DRagLint.LSP.BareNames     { names without a dot, nearest scope first }
  , DRagLint.LSP.UsesOnSave    { TUsesOnSave: the source.addMissingImports twin of the quickfix }
  , DRagLint.Lint.Autofix      { BuildBufferFixEdits: the "Fix: <rule>" quickfixes }
  , DRagLint.Lint.FixTier      { RuleFixTier: a possible fix says so in its title }
  , DRagLint.Refactor.TextEdit { TTextEdit: what a fixer returns }
  , System.NetEncoding         { TNetEncoding.URL.EncodePath: the file:/// URI builder }
  ;

const
  INDEX_RULES_LSP_MS = 1500; { all rules on the index together, for one answer in the editor }
  FILE_URI_PREFIX   = 'file:///';
  URI_DRIVE_COLON   = ':';
  URI_ENCODED_COLON = '%3A';
  URI_DRIVE_LEN     = 2; { 'C:' -- the drive letter and its colon }

var
  GClientFormKnown   : Boolean = False; { a client drive-letter file URI was seen }
  GClientColonEncoded: Boolean = False; { ... its drive colon was %3A (VS Code) }
  GClientDriveLower  : Boolean = False; { ... its drive letter was lower case }

function IsDriveLetter(const AChar: Char): Boolean;
begin
  Result:= CharInSet(AChar, ['A'..'Z', 'a'..'z']);
end;

procedure NoteClientFileUri(const AUri: string);
begin
  if not StartsText(FILE_URI_PREFIX, AUri) then Exit;
  var Rest: string:= Copy(AUri, Length(FILE_URI_PREFIX) + 1, MaxInt);
  if (Length(Rest) < 2) or not IsDriveLetter(Rest[1]) then Exit;
  var Encoded: Boolean:= SameText(Copy(Rest, 2, Length(URI_ENCODED_COLON)), URI_ENCODED_COLON);
  if not Encoded and (Rest[2] <> URI_DRIVE_COLON) then Exit;
  GClientFormKnown   := True;
  GClientColonEncoded:= Encoded;
  GClientDriveLower  := CharInSet(Rest[1], ['a'..'z']);
end;

function PathToFileUri(const APath: string): string;
var
  Encoded: string;
begin
  Encoded:= TNetEncoding.URL.EncodePath(StringReplace(APath, '\', '/', [rfReplaceAll]));
  if Encoded.StartsWith('/') then Encoded:= Copy(Encoded, 2, MaxInt);
  if GClientFormKnown and (Length(Encoded) >= URI_DRIVE_LEN) and IsDriveLetter(Encoded[1]) and (Encoded[2] = URI_DRIVE_COLON) then
  begin
    var Drive: string:= if GClientDriveLower then LowerCase(Encoded[1]) else UpperCase(Encoded[1]);
    Encoded:= Drive + (if GClientColonEncoded then URI_ENCODED_COLON else URI_DRIVE_COLON) + Copy(Encoded, URI_DRIVE_LEN + 1, MaxInt);
  end;
  Result:= FILE_URI_PREFIX + Encoded;
end;

{ TLspCompletion }

class function TLspCompletion.EmptySigHelp: TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('signatures', TJSONArray.Create);
  Result.AddPair('activeSignature', TJSONNumber.Create(0));
  Result.AddPair('activeParameter', TJSONNumber.Create(0));
end;

class function TLspCompletion.StripParamModifier(const AName: string): string;
const
  Modifiers: array[0..3] of string = ('const ', 'var ', 'out ', 'constref ');
begin
  Result:= AName;
  for var Item in Modifiers do
    if StartsText(Item, Result) then
    begin
      Result:= Trim(Copy(Result, Length(Item) + 1, MaxInt));
      Break;
    end;
end;

class function TLspCompletion.MapSymbolKindToLspKind( AKind: TSymbolKind): Integer;
begin
  case AKind of
    skClass     : Result:= 7;  // Class
    skRecord    : Result:= 22; // Struct
    skInterface : Result:= 8;  // Interface
    skEnum      : Result:= 13; // Enum
    skEnumValue : Result:= 20; // EnumMember
    skMethod, skFunction, skProcedure: Result:= 2 ; // Method
    skConstructor, skDestructor      : Result:= 4 ; // Constructor
    skProperty : Result:= 10; // Property
    skField    : Result:= 5;  // Field
    skUnit, skProgram, skPackage     : Result:= 9 ; // Module
    skConstDecl : Result:= 21; // Constant
    skVarDecl   : Result:= 6;  // Variable
    else Result:= 1; // Text (default for skForm, skComponent, skTypeAlias, etc.)
  end; // case
end; // function

class function TLspCompletion.MapLintSeverityToLspSeverity( const ASevText: string): Integer;
begin
  if SameText(ASevText, 'error') then Result:= 1
  else if SameText(ASevText, 'warning') then Result:= 2
  else if SameText(ASevText, 'info'   ) then Result:= 3
  else if SameText(ASevText, 'hint'   ) then Result:= 4
  else Result:= 3; // Information as default
end;

// v0.26: compiler finding severity uses title-case strings from
// TCompileChecker.NormalizeSeverity: 'Error', 'Warning', 'Hint', 'Information'.
class function TLspCompletion.MapCompilerSeverityToLspSeverity( const ASev: string): Integer;
begin
  if SameText(ASev, 'Error') then Result:= 1
  else if SameText(ASev, 'Warning'    ) then Result:= 2
  else if SameText(ASev, 'Information') then Result:= 3
  else if SameText(ASev, 'Hint'       ) then Result:= 4
  else Result:= 3; // default Information
end;

class function TLspCompletion.MakeCompletionItem(const ASym: TSymbol; const AStore: ISymbolStore): TJSONObject;
var
  Doc      : TParsedDoc;
  DetailStr: string    ;
  DocStr   : string    ;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('label', ASym.Name);
  Result.AddPair('kind', TJSONNumber.Create(MapSymbolKindToLspKind(ASym.Kind)));
  { `detail` is the TYPE slot. The IDE popup splits it into parameters and a
    return type and draws the return type green after a colon, so a symbol with
    no signature must contribute NOTHING here -- not its own qualified name,
    which used to be the fallback and rendered as `DoIt: uDetail.TThing.DoIt`.

    The plugin has been scrubbing that client-side with a
    `Pos('.' + label, detail) > 0` heuristic, which hid the symptom and would
    also blank a GENUINE signature containing '.' + the member's name (a
    parameter typed `TRec.Value` on a member called `Value`). Deciding it here,
    where the fact is known, removes both. }
  DetailStr:= ASym.Signature;

  { v(2026-08-19): a TYPE had nothing in this slot either -- a class, record,
    interface or enum reached the popup as a bare name. Same owner ask as the
    const work ("show the type of the result"), but NOT the same kind of change,
    and the difference is worth stating because it decided where the code went:

      a const's type/value existed NOWHERE in the store, so the parser had to
      emit it and DRAGLINT_EXTRACTOR_VERSION had to move -- hours of re-parse;

      a type's ancestors have been in `heritage` since v11, and an enum's
      members are already child symbols. Both are already inside the TSymbol
      this function is handed. Filling `signature` for them in the extractor
      would have duplicated indexed data and charged a SECOND full re-parse to
      say something the index already knew.

    So this is a rendering decision made where the facts arrive, exactly as the
    visibility and property-access markers below are. Nothing is INVENTED: a
    bare `TBase = class` declares no ancestor and stays blank rather than
    claiming TObject, because the popup draws this slot after a colon and an
    invented value would be indistinguishable from an indexed one. }
  { ONE describer, shared with the hover assembly -- see
    DRagLint.Symbol.Describe for why this must not be inlined here again. }
  if DetailStr = '' then DetailStr:= DescribeTypeKind(ASym, AStore);

  { Lead with the qualifiers that decide whether the symbol can be used HERE,
    and only those. Asked for after a protected field was offered, selected, and
    then rejected by the compiler with E2362: the popup described the symbol
    fully EXCEPT for the one property that determined whether it was usable.

    Two independent axes, both already in the store, so neither needs an
    extractor change or a DRAGLINT_EXTRACTOR_VERSION bump:
      visibility     -- Modifiers ('private' / 'protected'); public and
                        published carry nothing, since they constrain nothing.
      property access -- PropAccess ('ro' / 'wo'); 'rw' and '' say nothing
                        useful and are deliberately silent, per the request.
    A marker appears precisely when it is the thing worth knowing, so an
    ordinary public read/write property stays as clean as it was before. }
  var Quals: string:= '';

  if ASym.Modifiers <> '' then
  begin
    var VisWord: string:= LowerCase(Trim(ASym.Modifiers));
    if (VisWord.Contains('private')) or (VisWord.Contains('protected')) then Quals:= VisWord;
  end;

  if ASym.Kind = skProperty then
  begin
    var Acc: string:= LowerCase(Trim(ASym.PropAccess));
    var AccWord: string:= '';
    if      Acc = 'ro' then AccWord:= 'read-only'
    else if Acc = 'wo' then AccWord:= 'write-only';
    { 'rw' and '' fall through silently. '' is a bare redeclaration
      (`property Color;`) whose accessors are inherited -- reporting it as
      anything would be a guess. }
    if AccWord <> '' then
      Quals:= if Quals = '' then AccWord else Quals + ', ' + AccWord;
  end;

  if Quals <> '' then DetailStr:= '[' + Quals + '] ' + DetailStr;
  Result.AddPair('detail', DetailStr);
  Result.AddPair('insertText', ASym.Name);
  Result.AddPair('sortText', '0_' + ASym.Name);
  if Assigned(AStore) then
  begin
    Doc:= AStore.GetSymbolDoc(ASym.Id);
    // v(ADP3 T1) review fix (finding 1): strip the ownership marker before it
    // reaches the IDE completion popup -- see TDocRegions.StripForDisplay's
    // own comment; Doc.Summary/Doc.ReturnsText themselves must keep carrying
    // it for the read path (MergeComment/drift). Test the CLEANED summary for
    // emptiness (not the raw one), else a managed summary that is ONLY the
    // marker would still pass the old raw `<> ''` gate and add a
    // 'documentation' entry containing just the (now-stripped) marker.
    var CleanSummary: string:= TDocRegions.StripForDisplay(Doc.Summary);
    if Doc.HasContent and (CleanSummary <> '') then
    begin
      DocStr:= CleanSummary;
      var CleanReturns: string:= TDocRegions.StripForDisplay(Doc.ReturnsText);
      if CleanReturns <> '' then DocStr:= DocStr + #10 + 'Returns: ' + CleanReturns;
      Result.AddPair('documentation', DocStr);
    end;
  end;
end; // function

function EnclosingTypeDescendsFrom(const AStores: TArray<ISymbolStore>; const AFile: string;
  ALine: Integer; const ATypeName: string): Boolean;
{ True when the cursor sits inside a type that IS, or descends from, ATypeName.

  This is what makes `protected` legal at the completion site. Delphi's actual
  rule has three tiers: everything is reachable from code in the SAME UNIT as
  the declaring type; protected is additionally reachable from a DESCENDANT;
  otherwise only public/published. Offering protected everywhere put
  TEurekaExceptionInfo's protected FInfo/FLogBuilder into a completion list
  inside a plain procedure in an unrelated unit, where selecting it produces
  code that does not compile.

  Ancestry is matched BY NAME, not by symbol id, on purpose: ids are per
  database, and the interesting case is precisely the cross-database one -- the
  edited class lives in the project index while its ancestor lives in the
  platform library index, so an id comparison could never succeed. }
const
  MAX_OWNER_WALK = 16; // nesting depth of enclosing symbols climbed before giving up
var
  St    : ISymbolStore       ;
  FileId: Int64              ;
  Sym   : TSymbol            ;
  Owner : TSymbol            ;
  Anc   : TArray<TTypeAncestor>;
  Guard : Integer            ;
begin
  Result:= False;
  if ATypeName = '' then Exit;
  for St in AStores do
  begin
    if St = nil then Continue;
    FileId:= St.FindFileIdByPath(AFile);
    if FileId <= 0 then Continue;          // not the store that owns this file

    Sym:= St.FindEnclosingRoutineByImpl(FileId, ALine);
    if Sym.Id <= 0 then Sym:= St.FindContainingSymbol(FileId, ALine);
    if Sym.Id <= 0 then Exit;

    { Walk up to the owning type. A free procedure never reaches one, which is
      the case that started this: the completion site was a standalone
      procedure, so nothing protected is legal there. }
    Owner:= Sym;
    Guard:= 0;
    while (Owner.Id > 0) and (Owner.Kind not in [skClass, skRecord, skInterface]) and (Guard < MAX_OWNER_WALK) do
    begin
      if Owner.ParentId <= 0 then Break;
      Owner:= St.GetSymbolById(Owner.ParentId);
      Inc(Guard);
    end;
    if (Owner.Id <= 0) or (Owner.Kind not in [skClass, skRecord, skInterface]) then Exit;

    if SameText(Owner.Name, ATypeName) then Exit(True);
    Anc:= St.GetTransitiveAncestors(Owner.Id);
    for var Item in Anc do
      if Item.MatchesName(ATypeName) then Exit(True); { alias AND its target }
    Exit;   // the owning store answered; no other store can improve on it
  end;
end;

class function TLspCompletion.BuildCompletionItems(const AStore: ISymbolStore; const AFile: string; ALine, ACol: Integer): TJSONArray;
begin
  { Legacy single-store entry point. Kept so existing callers compile, but it is
    the SHAPE that caused the cross-database miss -- new callers should pass
    every open store. }
  Result:= BuildCompletionItems(TArray<ISymbolStore>.Create(AStore), AFile, ALine, ACol);
end; // function

class function TLspCompletion.BuildCompletionItems(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer): TJSONArray;
begin
  var Incomplete: Boolean;
  Result:= BuildCompletionItems(AStores, AFile, ALine, ACol, Incomplete);
end;

class function TLspCompletion.BuildCompletionItems(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer; out AIncomplete: Boolean): TJSONArray;
var
  Lines     : TArray<string> ;
  LineText  : string         ;
  SubLine   : string         ;
  I         : Integer        ;
  IsDot     : Boolean        ;
  LhsEnd    : Integer        ;
  LhsStr    : string         ;
  PrefixStr : string         ;
  Children  : TArray<TSymbol>;
  Sym       : TSymbol        ;
  ScopeSym  : TSymbol        ;
  ScopeStore: ISymbolStore   ;
  SameUnit  : Boolean        ;
  AllowProt : Boolean        ;
  Vis       : string         ;
begin
  AIncomplete:= False;
  Result:= TJSONArray.Create;
  if Length(AStores) = 0 then Exit;
  { v(live-buffer): the caret describes the client's BUFFER. Reading disk here
    made completion blind to anything typed since the last save -- including the
    dot that triggered the request. }
  if not TLiveDocuments.Readable(AFile) then Exit;
  Lines:= TLiveDocuments.ReadLines(AFile);
  if (ALine < 1) or (ALine > Length(Lines)) then Exit;
  LineText:= Lines[ALine - 1];

  { SubLine is the text STRICTLY BEFORE the caret.

    ACol is 1-based and derived from the LSP 0-based `character`, which is the
    offset the caret sits AT -- so the character at ACol is the one to the RIGHT
    of the caret and must not be included. Copying through ACol included it, and
    every test written for this passed anyway because each fixture put the dot
    at END OF LINE, where there is no character to the right and the off-by-one
    cannot show. Real code has something after the caret: for
    `var S:= AExceptionInfo.;` the extra character is the ';', the dot test saw
    a semicolon, and completion returned an empty list in 22 ms -- fast, silent,
    and wrong. }
  if ACol < 2 then Exit
  else if ACol - 1 >= Length(LineText) then SubLine:= LineText
  else SubLine:= Copy(LineText, 1, ACol - 1);

  { Take the identifier being typed FIRST, then look at what precedes it.

    THE BUG THIS SHAPE FIXES. The old code checked only whether the character
    immediately left of the caret was a dot. That is true for `Foo.` and false
    the moment a single letter is typed, so `Foo.FI` fell through to the
    identifier branch -- a GLOBAL prefix search across every store, with no type
    scoping and no visibility filter at all. The member list therefore appeared
    correct on '.' and was silently replaced by unrelated same-prefix symbols on
    the next keystroke: that is how a protected FInfo, and a FBackupIgnored
    belonging to a different class entirely, were still offered and selected
    after the visibility work.

    Measuring the prefix first makes both cases the same case: PrefixStr is ''
    for `Foo.` and 'FI' for `Foo.FI`, and in both the character before it is the
    dot that makes this member completion. }
  I:= Length(SubLine);
  while (I >= 1) and IsNameChar(SubLine[I]) do Dec(I);
  PrefixStr:= Copy(SubLine, I + 1, Length(SubLine) - I);

  // Skip whitespace to the left of the typed prefix.
  while (I >= 1) and CharInSet(SubLine[I], [' ', #9]) do Dec(I);

  IsDot:= (I >= 1) and (SubLine[I] = '.');

  if IsDot then
  begin
    // Member completion: walk further left to extract LHS identifier chain.
    LhsEnd:= I - 1;
    while (LhsEnd >= 1) and CharInSet(SubLine[LhsEnd], [' ', #9]) do Dec(LhsEnd);
    // LhsEnd is now at the last char of the LHS expression.
    // Walk left while identifier chars or dot (Foo.Bar etc.).
    I:= LhsEnd;
    while (I >= 1) and (IsNameChar(SubLine[I]) or (SubLine[I] = '.')) do Dec(I);
    LhsStr:= Copy(SubLine, I + 1, LhsEnd - I);

    if LhsStr = '' then Exit;

    { Resolve the LHS to the TYPE whose members belong here.

      This used to call Resolve and then test Resolved.Kind for a class kind.
      Resolved is the symbol AT THE CURSOR, so for `SomeVar.` it is the VARIABLE
      (skLocalVar/skParam/skField) and that test was false every time -- member
      completion returned an empty list for anything but a literal type name.
      ResolveMemberScope performs the follow-the-declared-type cascade instead,
      and searches every open store, because the class is very often indexed in
      a different database than the variable that has one. }
    ScopeSym:= TTypeAtResolver.ResolveMemberScope(AStores, AFile, ALine, LhsEnd, ScopeStore);
    if (ScopeSym.Id > 0) and (ScopeStore <> nil) then
    begin
      { CollectMembers, not FindAllChildSymbols: inherited members are members
        too, and offering only the leaf class's own declarations is a subtler
        version of the same emptiness. }
      Children:= TTypeAtResolver.CollectMembers(ScopeStore, ScopeSym.Id);

      { Offer only what the caller could legally touch, following Delphi's three
        tiers rather than approximating them:
          same unit as the declaring type -> everything, including private
          inside a descendant type        -> public/published + protected
          anywhere else                   -> public/published only
        The store records visibility in Modifiers (NOT the virtual/abstract
        directive -- that is TSymbol.IsVirtual), so this needs no extractor
        change and no DRAGLINT_EXTRACTOR_VERSION bump.
        An earlier cut filtered private but kept protected unconditionally, on
        the theory that protected is reachable from a descendant. It is -- but
        only IN one. In a standalone procedure in an unrelated unit that put
        protected backing fields in the list, and picking one produced code that
        does not compile. }
      SameUnit:= SameText(ScopeStore.GetFilePath(ScopeSym.FileId), AFile);
      AllowProt:= SameUnit or EnclosingTypeDescendsFrom(AStores, AFile, ALine, ScopeSym.Name);
      for Sym in Children do
      begin
        { Narrow by what has been typed since the dot. Filtering here rather
          than leaving it to the client keeps the contract honest: what the
          server offers is what is actually legal AND actually matches. }
        if (PrefixStr <> '') and not StartsText(PrefixStr, Sym.Name) then Continue;
        Vis:= LowerCase(Sym.Modifiers);
        if not SameUnit then
        begin
          if Vis.Contains('private') then Continue;
          if (Vis.Contains('protected')) and not AllowProt then Continue;
        end;
        Result.AddElement(MakeCompletionItem(Sym, ScopeStore));
      end;
    end;
  end // if
  else
  begin
    { Bare identifier completion -- no dot anywhere to the left, so this really
      is an unqualified name and a global search is the right answer.
      PrefixStr was already measured above; recomputing it here is what let the
      two branches drift apart in the first place. }
    if PrefixStr = '' then Exit;

    { Every index, nearest scope first (2.13 LSP313). A client sorts by sortText, so the scope leads it: with the name alone a
      platform library filled the head of the list and the field of the own class was behind it. }
    for var Item: TBareName in BareNamesAt(AStores, AFile, ALine, ACol, PrefixStr, AIncomplete) do
    begin
      var Offer: TJSONObject:= MakeCompletionItem(Item.Sym, Item.Store);
      Offer.RemovePair('sortText').Free;
      Offer.AddPair('sortText', Format('%d_%s', [Ord(Item.Tier), Item.Sym.Name]));
      Result.AddElement(Offer);
    end;
  end;
end; // function

class function TLspCompletion.BuildSignatureHelp(const AStore: ISymbolStore; const AFile: string; ALine, ACol: Integer): TJSONObject;
var
  Lines        : TArray<string> ;
  LineText     : string         ;
  I            : Integer        ;
  C            : Char           ;
  Depth        : Integer        ;
  OpenParenCol : Integer        ;
  CalleeEnd    : Integer        ;
  TypeResult   : TTypeAtResult  ;
  SigStr       : string         ;
  ActiveParam  : Integer        ;
  Params       : TStringList    ;
  SigInfoObj   : TJSONObject    ;
  SigsArr      : TJSONArray     ;
  ParamsArr    : TJSONArray     ;
  ParamObj     : TJSONObject    ;
  DocStr       : string         ;
  InSigParenStr: string         ;
  SigParenStart: Integer        ;
  Groups       : TStringDynArray;
  Grp          : string         ;
  ColonPos     : Integer        ;
  NamesStr     : string         ;
  Names        : TStringDynArray;
  NName        : string         ;
begin
  Result:= nil;
  if not TLiveDocuments.Readable(AFile) then
  begin
    Result:= EmptySigHelp;
    Exit;
  end;
  Lines:= TLiveDocuments.ReadLines(AFile);
  if (ALine < 1) or (ALine > Length(Lines)) then
  begin
    Result:= EmptySigHelp;
    Exit;
  end;
  LineText:= Lines[ALine - 1];

  // Walk left from ACol to find unmatched '(' (top-level open paren).
  OpenParenCol:= 0;
  Depth       := 0;
  I           := ACol;
  if I > Length(LineText) then I:= Length(LineText);
  while I >= 1 do
  begin
    C:= LineText[I];
    if C      = ')' then Inc(Depth)
    else if C = '(' then
    begin
      if Depth = 0 then
      begin
        OpenParenCol:= I;
        Break;
      end;
      Dec(Depth);
    end;
    Dec(I);
  end;

  if OpenParenCol = 0 then
  begin
    Result:= EmptySigHelp;
    Exit;
  end;

  // Extract callee identifier from just before the '('.
  CalleeEnd:= OpenParenCol - 1;
  while (CalleeEnd >= 1) and CharInSet(LineText[CalleeEnd], [' ', #9]) do Dec(CalleeEnd);
  I:= CalleeEnd;
  while (I >= 1) and (IsNameChar(LineText[I]) or (LineText[I] = '.')) do Dec(I);

  if CalleeEnd < 1 then
  begin
    Result:= EmptySigHelp;
    Exit;
  end;

  // Resolve callee symbol.
  TypeResult:= TTypeAtResolver.Resolve(AStore, AFile, ALine, CalleeEnd);
  if not TypeResult.HasResolved then
  begin
    Result:= EmptySigHelp;
    Exit;
  end;

  SigStr:= TypeResult.Resolved.Signature;
  if SigStr = '' then
  begin
    Result:= EmptySigHelp;
    Exit;
  end;

  // Count active parameter: top-level commas between OpenParenCol and ACol.
  ActiveParam:= 0;
  Depth      := 0;
  for I:= OpenParenCol + 1 to ACol do
  begin
    if I > Length(LineText) then Break;
    C:= LineText[I];
    if C      = '(' then Inc(Depth)
    else if C = ')' then
    begin
      if Depth > 0 then Dec(Depth);
    end
    else if (C = ',') and (Depth = 0) then Inc(ActiveParam);
  end;

  // Parse parameters from the signature string.
  // SigStr format: "function Name(a: T; b, c: U): RetType" etc.
  Params:= TStringList.Create;
  try
    SigParenStart:= Pos('(', SigStr);
    if SigParenStart > 0 then
    begin
      // Extract content inside outermost parentheses.
      Depth        := 0;
      InSigParenStr:= '';
      for I:= SigParenStart to Length(SigStr) do
      begin
        C:= SigStr[I];
        if C = '(' then
        begin
          Inc(Depth);
          if Depth > 1 then InSigParenStr:= InSigParenStr + C;
        end
        else if C = ')' then
        begin
          Dec(Depth);
          if Depth = 0 then Break;
          InSigParenStr:= InSigParenStr + C;
        end
        else InSigParenStr:= InSigParenStr + C;
      end; // for

      // Split on ';' (Delphi param groups: a, b: Integer; c: string).
      Groups:= SplitString(InSigParenStr, ';');
      for var Elem in Groups do
      begin
        Grp:= Trim(Elem);
        if Grp = '' then Continue;
        // Get names before the colon.
        ColonPos:= Pos(':', Grp);
        NamesStr:= if ColonPos > 0 then Copy(Grp, 1, ColonPos - 1) else Grp;
        // Split on ',' to get individual names.
        Names:= SplitString(NamesStr, ',');
        for var Item in Names do
        begin
          NName:= Trim(Item);
          NName:= StripParamModifier(NName);
          if NName <> '' then Params.Add(NName);
        end;
      end; // for
    end; // if

    // Build the SignatureHelp JSON response.
    SigsArr   := TJSONArray .Create;
    SigInfoObj:= TJSONObject.Create;
    SigInfoObj.AddPair('label', SigStr);

    // v(ADP3 T1) review fix (finding 1): strip the ownership marker before it
    // reaches the IDE signature-help popup -- see the sibling MakeCompletionItem
    // fix above and TDocRegions.StripForDisplay's own comment; the read path
    // (TypeResult.Doc.* itself) must keep carrying it. Test the CLEANED
    // summary for emptiness, not the raw one.
    var CleanSigSummary: string:= TDocRegions.StripForDisplay(TypeResult.Doc.Summary);
    if TypeResult.HasDoc and (CleanSigSummary <> '') then
    begin
      DocStr:= CleanSigSummary;
      var CleanSigReturns: string:= TDocRegions.StripForDisplay(TypeResult.Doc.ReturnsText);
      if CleanSigReturns <> '' then DocStr:= DocStr + #10 + 'Returns: ' + CleanSigReturns;
      SigInfoObj.AddPair('documentation', DocStr);
    end;

    ParamsArr:= TJSONArray.Create;
    for var LItem in Params do
    begin
      ParamObj:= TJSONObject.Create;
      ParamObj.AddPair('label', LItem);
      ParamsArr.AddElement(ParamObj);
    end;
    SigInfoObj.AddPair('parameters', ParamsArr);
    SigsArr.AddElement(SigInfoObj);

    Result:= TJSONObject.Create;
    Result.AddPair('signatures', SigsArr);
    Result.AddPair('activeSignature', TJSONNumber.Create(0          ));
    Result.AddPair('activeParameter', TJSONNumber.Create(ActiveParam));
  finally
    Params.Free;
  end; // try
end; // function

{ v0.77: discover a lint config by walking up from AFile's directory. The plugin
  writes 'drag-lint-lint.json' next to the project; a plain 'drag-lint.json' is
  also honored. Returns '' when none is found (Load then yields a no-op default
  that keeps everything). This lets the IDE (LSP) honor rule enable/disable +
  severity overrides the same way the CLI does -- previously the LSP ignored all
  config, so noisy rules could not be silenced in the editor. }
function DiscoverLintConfig(const AFile: string): string;
const
  CANDIDATES: array[0..1] of string = ('drag-lint-lint.json', 'drag-lint.json');
var
  Dir: string;
  Cand: string;
begin
  Result:= '';
  Dir:= ExtractFilePath(AFile);
  while Dir <> '' do
  begin
    for Cand in CANDIDATES do
      if TFile.Exists(Dir + Cand) then Exit(Dir + Cand);
    { 2.4 LINTCFGCWD24: from 'C:\' the step gave 'C:', and 'C:' + name is drive-relative (the CWD) -- stop at the root }
    Dir:= ParentDirOrEmpty(Dir);
  end;
end;

{ The hash TReviewMarkers.Suppresses must be handed for finding F on AMarkLines[..AHi]
  so it decides as DRagLint.CLI.ApplyLineMarkers does (v1511 Y4): the first marker for
  the rule on a line whose MarkerVerdict is not mvStale (a legacy 1.51.0 marker, a
  current v2 one, or a re-measured one) is answered with its OWN hash, so Suppresses'
  equality holds; otherwise the expected hash, which matches no stale marker. }
function VerifiedMarkerHash(const F: TLintFinding; const AMarkLines: TArray<string>; AHi: Integer): string;
begin
  Result:= MarkerExpectedHash(AMarkLines, F.RuleId, F.StartLine, F.Metric);
  if (F.StartLine < 1) or (F.StartLine > Length(AMarkLines)) then Exit;
  var Hi: Integer:= if (AHi > F.StartLine) and (AHi <= Length(AMarkLines)) then AHi else F.StartLine;
  for var ML: Integer:= F.StartLine to Hi do
  begin
    var M: TReviewMarker; { one mark of a line decides, as in Suppresses }
    if FindMark(AMarkLines[ML - 1], F.RuleId, M) and (M.Hash <> '') and
       (MarkerVerdict(AMarkLines, F.RuleId, M.Hash, F.StartLine, F.Metric) <> mvStale) then Exit(M.Hash);
  end;
end;

{ True when a marker reviews finding F of AFile (AMarkLines, its buffer): the C2
  predicate TReviewMarkers.Suppresses on the finding's own span (H2: a /// block
  is reviewed on its declaration), or -- ENUMRULES 2026-10-28 -- a dl:ok on the
  TYPE the finding is about (F.ScopeFile:ScopeLine, an enum's declaration,
  perhaps in another unit), decided as DRagLint.CLI.ApplyLineMarkers does: the
  first marker for the rule on that line, with no hash or the type line's
  window hash. }
function MarkerReviews(const F: TLintFinding; const AFile: string; const AMarkLines: TArray<string>): Boolean;
begin
  var Hi: Integer:= Max(F.EndLine, DocCommentMarkerLine(AMarkLines, F.StartLine));
  if MarkSuppresses(AMarkLines, F.RuleId, F.StartLine, Hi,
       VerifiedMarkerHash(F, AMarkLines, Hi)) then Exit(True);
  Result:= False;
  var ScopeFile: string:= F.ScopeFile;
  var ScopeLine: Integer:= F.ScopeLine;
  if (ScopeLine <= 0) and TFormMarkerSites.IsForm(F.FilePath) then { 2.10: the declaration of the control in the form's unit }
  begin
    var Sites: TFormMarkerSites:= TFormMarkerSites.Create;
    try
      Sites.Find(F.FilePath, F.StartLine, ScopeFile, ScopeLine);
    finally
      Sites.Free;
    end;
  end;
  if (ScopeLine <= 0) or (ScopeFile = '') then Exit;
  var SLines: TArray<string>:= if SameText(ScopeFile, AFile) then AMarkLines else TLiveDocuments.ReadLines(ScopeFile);
  if ScopeLine > Length(SLines) then Exit;
  var SM: TReviewMarker;
  if FindMark(SLines[ScopeLine - 1], F.RuleId, SM) then
    Result:= (SM.Hash = '') or SameText(SM.Hash, TReviewMarkers.HashWindow(SLines, ScopeLine - 1));
end;

class function TLspCompletion.BuildDiagnostics(const ALinter: TLinter; const AFile: string; const AStore: ISymbolStore = nil): TJSONArray;
begin
  Result:= BuildDiagnostics(ALinter, AFile, AStore, Default(TTargetRuleGate));
end;

{ The config BuildDiagnostics lints AFile with. }
function EditorConfig(const AFile: string): TLintConfig;
begin
  Result:= TLintConfig.LoadForIde(DiscoverLintConfig(AFile), TPath.Combine(ExtractFilePath(ParamStr(0)), 'rules'), AFile);
end;

class function TLspCompletion.ProfileProblem(const AFile: string): string;
begin
  try
    Result:= EditorConfig(AFile).ProfileProblem;
  except
    on E: ELintConfigError do Result:= ''; { the lint of the file reports a malformed config itself }
  end;
end;

class function TLspCompletion.LintConfigTargetCompiler(const AFile: string): string;
begin
  Result:= TLintConfig.Load(DiscoverLintConfig(AFile), '').TargetCompiler;
end;

class function TLspCompletion.BuildTargetGate(pTarget: Integer): TTargetRuleGate;
var
  Cat  : TArray<TRuleInfo>;
  Ids  : TArray<string>;
  Needs: TArray<Integer>;
  Since: TArray<Integer>;
  I    : Integer;
begin
  Result:= Default(TTargetRuleGate);
  Result.Target:= pTarget;
  if pTarget = DEFAULT_TARGET_COMPILER then Exit;
  { The same catalog walk as the CLI's ApplyRunTargetCompiler. }
  Cat:= TRuleCatalog.BuildCatalog('', '', False);
  SetLength(Ids  , Length(Cat));
  SetLength(Needs, Length(Cat));
  SetLength(Since, Length(Cat));
  for I:= 0 to High(Cat) do
  begin
    Ids[I]  := Cat[I].Id;
    Needs[I]:= Cat[I].NeedsCompiler;
    Since[I]:= Cat[I].CompatSince;
  end;
  Result:= TTargetRuleGate.Build(pTarget, Ids, Needs, Since);
end;

class function TLspCompletion.BuildDiagnostics(const ALinter: TLinter; const AFile: string; const AStore: ISymbolStore;
  const AGate: TTargetRuleGate): TJSONArray;
var
  Findings: TArray<TLintFinding>;
  F       : TLintFinding        ;
  Cfg     : TLintConfig         ;
  Sev     : string              ;
  DiagObj : TJSONObject         ;
  RangeObj: TJSONObject         ;
  StartObj: TJSONObject         ;
  EndObj  : TJSONObject         ;
  // v0.26 compiler findings
  FileId   : Int64                   ;
  CFindings: TArray<TCompilerFinding>;
  CF       : TCompilerFinding        ;
  CStart   : TJSONObject             ;
  CEnd     : TJSONObject             ;
  CRange   : TJSONObject             ;
  { FP3c: the default-disabled set this surface must honour, exactly as
    FinalizeAndOutput does for the CLI. }
  DefOff   : TArray<string>          ;
  { C2: the file's lines for marker suppression, read once on first use. }
  MarkLines: TArray<string>          ;
  { I1: partner-site lines and verdict for a duplicate-code finding. }
  RLines   : TArray<string>          ;
  PartnerOk: Boolean                 ;
  RM       : TReviewMarker           ;
  DataObj  : TJSONObject             ;

  { True when ARuleId ships OFF by default, so ShouldKeep may only publish it
    when the project's drag-lint-lint.json opts back in via "enabled".

    THE DEFECT THIS CLOSES: both ShouldKeep calls below passed a literal False
    -- "no rule is default-disabled" -- so the LSP published every rule the CLI
    hides. The IDE gutter reads THESE diagnostics (the live runner's 8 s budget
    is missed on a repo this size), so the surface a human actually looks at was
    the one surface with no default-off filter at all: 461
    string-equality-comparison + 888 nil-comparison spurious marks on this repo. }
  function IsDefaultDisabled(const ARuleId: string): Boolean;
  var
    DId: string;
  begin
    { 1.38: a compat rule ships OFF and is ON when the target predates its construct. }
    if AGate.ForcesOn(ARuleId) then Exit(False);
    for DId in DefOff do
      if SameText(DId, ARuleId) then Exit(True);
    Result:= False;
  end;

  { True when a finding of ARuleId is published: not gated by the target
    compiler (1.38), and kept by the config / default-off filter. }
  function KeepRule(const ARuleId: string): Boolean;
  begin
    Result:= not AGate.Drops(ARuleId) and Cfg.ShouldKeep(ARuleId, IsDefaultDisabled(ARuleId));
  end;

begin
  Result:= TJSONArray.Create;
  if not TFile.Exists(AFile) then Exit;
  ForgetRuleSkips; { 2.7: a rule that raises costs only its own findings; the skips are published at the end }

  { The two halves of the set, same as the CLI verbs: the .scm rules whose own
    JSON says "enabled": false, plus the built-in ids the catalog marks off.
    PROJECT_RULES_OFF_BY_DEFAULT is deliberately NOT here -- those rules are
    emitted by the project verbs only and cannot reach this per-file path. }
  { 2.9 QRULE29: the rules on the index are read again for each answer, so a changed rule file counts at once }
  if AStore <> nil then
    TIndexRuleSet.UseFolders(TIndexRuleSet.ProjectFolder(AStore.DbPath, '', ''), TPath.Combine(ExtractFilePath(ParamStr(0)), 'rules'));
  DefOff:= BUILTIN_RULES_OFF_BY_DEFAULT;
  if Assigned(ALinter) then DefOff:= DefOff + ALinter.DefaultDisabledRuleIds;

  { v0.77: honor an up-tree lint config so the IDE can disable noisy rules /
    override severities, matching the CLI. Empty path -> no-op default (keep all). }
  { 2.4 HOUSEPROFB24: the project setting lint.profile (a config or a built-in house-style profile) applies on the IDE path as --profile does in the CLI }
  Cfg:= EditorConfig(AFile);
  var SyntaxRows: TArray<TLintFinding>:= nil; { published further down; read here so that a parser-error on the same line goes (2.12) }
  if SameText(ExtractFileExt(AFile), '.pas') or SameText(ExtractFileExt(AFile), '.inc') then
    if KeepRule('syntax-error') then { 2.12: the settings count here too }
      SyntaxRows:= TRuleGuard.Call(['syntax-error'], AFile, function: TArray<TLintFinding> begin Result:= TAstChecker.CheckSyntaxErrors(AFile); end);

  // --- Lint findings ---
  if Assigned(ALinter) then
  begin
    { O2 (1.45): the .scm predicates may ask the index for a static type or an ancestry. }
    var QueryOracle: ITypeOracle:= nil;
    if AStore <> nil then QueryOracle:= CreateStoreTypeOracle(AStore, AStore.FindFileIdByPath(AFile));
    var QueryScope:= TQueryTypeOracleScope.Create(QueryOracle);
    try
      InReachBeginRun; { 2.9: the uses clauses once for this check; dropped with it }
      ALinter.CompoundBodiesOnly:= SameText(Cfg.RuleParam(RULE_MISSING_BEGIN_END, PARAM_BODIES, ''), BODIES_COMPOUND);
      Findings:= ALinter.LintFile(AFile);
    finally
      InReachEndRun;
      QueryScope.Free;
    end;
    { When a store is present, the precise type-aware built-in supersedes the
      type-BLIND .scm 'string-equality-comparison' rule for the SAME concern.
      The .scm regex fires on any non-literal '=' -- including `Key = VK_F10`
      (Word vs an integer const) and `X.BoxType = kFlex` (enum vs enum const) --
      because it cannot resolve a named-constant/enum/Word operand. Drop those
      .scm findings and replace them with ONLY the string-equality findings from
      CheckTypeAware, which flags a '=' solely when BOTH operands resolve to a
      string type. ResolveTypeCategory classifies intrinsics (Word -> integer,
      string -> tcString) DB-free, so no library DB is required for the common
      case. We take ONLY the string-equality-comparison finding from
      CheckTypeAware (not its full suite) so the LSP diagnostic set is otherwise
      unchanged -- this is a targeted FP fix, not a new-rule rollout. Without a
      store we keep the .scm finding (best effort). }
    if AStore <> nil then
    begin
      var Rebuilt: TArray<TLintFinding>;
      for var LF in Findings do
        if not SameText(LF.RuleId, 'string-equality-comparison') then Rebuilt:= Rebuilt + [LF];
      { 2.10: seconds on a large unit, and a rule that is not kept is dropped below in any case }
      if KeepRule('string-equality-comparison') then
        for var TF in TRuleGuard.Call(['string-equality-comparison'], AFile, function: TArray<TLintFinding>
          begin Result:= TAstChecker.CheckTypeAware(AFile, AStore, AStore.FindFileIdByPath(AFile)); end) do
          if SameText(TF.RuleId, 'string-equality-comparison') then Rebuilt:= Rebuilt + [TF];
      { R11: the same concat-in-loop filter lint and lint-all apply -- one routine,
        so the gutter cannot disagree with the CLI about a non-string target. }
      Findings:= DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat(AFile, AStore, AStore.FindFileIdByPath(AFile), Rebuilt);
      var IndexIds: TArray<string>:= nil; { a nested function cannot be used in the method below }
      for var IndexRule: TIndexRule in TIndexRuleSet.All do
        if KeepRule(IndexRule.Id) then IndexIds:= IndexIds + [IndexRule.Id];
      if Length(IndexIds) > 0 then Findings:= Findings + TRuleGuard.Call(['index rules'], AFile, function: TArray<TLintFinding>
        begin
          var IndexRun: TIndexRuleRun:= TIndexRuleRun.Create(AStore.DbPath, INDEX_RULES_LSP_MS, {pWallTime=}True);
          try
            Result:= IndexRun.Findings(function(ARuleId: string): Boolean begin Result:= MatchText(ARuleId, IndexIds); end, ExpandFileName(AFile));
          finally
            IndexRun.Free;
          end;
        end);
    end;
    { Exact duplicates are ONE finding, as in the CLI's FinalizeAndOutput (step
      0a, same key). The rule loader walks <exe-dir>\rules recursively, so a
      nested copy of the folder runs every .scm rule twice; lint printed each
      finding once and the gutter showed it twice. First occurrence wins. }
    var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      var Uniq: TArray<TLintFinding>:= nil;
      for F in Findings do
      begin
        var Key: string:= LowerCase(F.FilePath) + '|' + IntToStr(F.StartLine) + '|' + IntToStr(F.StartCol)
                          + '|' + LowerCase(F.RuleId) + '|' + F.Message;
        if Seen.ContainsKey(Key) then Continue;
        Seen.Add(Key, True);
        if not KeepRule(F.RuleId) then Continue; { 2.4 MARKSUP24: only a kept rule's finding may drop a twin }
        Uniq:= Uniq + [F];
      end;
      { 2.4 MARKSUP24: a superseded rule's twin row goes before the markers, as in the CLI }
      Findings:= nil;
      for F in JudgeRepeatedReads(DropSupersededTwins(Uniq + SyntaxRows, nil), AStore, nil) do
        if not SameText(F.RuleId, 'syntax-error') then Findings:= Findings + [F];
    finally
      Seen.Free;
    end;
    var HouseFilter: THouseStyleFilter:= THouseStyleFilter.Create(Cfg);
    try
      for F in Findings do
      begin
        if not KeepRule(F.RuleId) then Continue; { target-gated, config-disabled or off by default }
        if HouseFilter.Active and HouseFilter.Drops(F) then Continue; { house-style params, as FinalizeAndOutput }
        { C2: a `dl:ok` / `drag-lint:ignore` marker suppresses here exactly as in
          `lint` -- one predicate, so the gutter cannot keep a squiggle the CLI
          dropped (or the "Mark as reviewed" action would change nothing). }
        if Length(MarkLines) = 0 then MarkLines:= TLiveDocuments.ReadLines(AFile);
        if MarkerReviews(F, AFile, MarkLines) then Continue;
        Sev:= Cfg.ApplySeverity(F.RuleId, F.Severity);

        DiagObj:= TJSONObject.Create;

        StartObj:= TJSONObject.Create;
        StartObj.AddPair('line'     , TJSONNumber.Create(F.StartLine - 1));
        StartObj.AddPair('character', TJSONNumber.Create(F.StartCol  - 1));

        EndObj:= TJSONObject.Create;
        EndObj.AddPair('line'     , TJSONNumber.Create(F.EndLine - 1));
        EndObj.AddPair('character', TJSONNumber.Create(F.EndCol  - 1));

        RangeObj:= TJSONObject.Create;
        RangeObj.AddPair('start', StartObj);
        RangeObj.AddPair('end'  , EndObj  );

        DiagObj.AddPair('range', RangeObj);
        DiagObj.AddPair('severity', TJSONNumber.Create(MapLintSeverityToLspSeverity(Sev)));
        DiagObj.AddPair('source', 'drag-lint');
        DiagObj.AddPair('code'   , F.RuleId );
        DiagObj.AddPair('message', TCompilerNeeds.MessageFor(F.RuleId, F.Message));
        { I2: a routine-metric marker is hashed against the MEASURED value, so the
          codeAction needs it back -- publish it as data.metric. }
        if DRagLint.Lint.RuleCatalog.IsRoutineMetricRule(F.RuleId) then
        begin
          DataObj:= TJSONObject.Create;
          DataObj.AddPair('metric', TJSONNumber.Create(F.Metric));
          DiagObj.AddPair('data', DataObj);
        end;

        Result.AddElement(DiagObj);
      end; // for
    finally
      HouseFilter.Free;
    end;
  end; // if

  // --- v8: AST syntax errors, for PARITY with the CLI `lint` / live-runner path
  //     (added in dadf9b9). The LSP publishDiagnostics that runs on didOpen/
  //     didSave used to omit these, so it carried the lint warnings above but
  //     NEVER the typed syntax error -- and that save-time publish overwrites the
  //     live runner's richer set, leaving the diagnostics pane showing
  //     "warnings only". (Supersedes the v0.42 suppression note: the CLI path
  //     already ships these and the report is a MISSING error, not false ones; if
  //     a grammar false-positive recurs, fix tree-sitter-delphi13 rather than
  //     hide real errors.) ---
  for F in SyntaxRows do
  begin
    if Length(MarkLines) = 0 then MarkLines:= TLiveDocuments.ReadLines(AFile);
    if MarkerReviews(F, AFile, MarkLines) then Continue; { 2.12: a mark and the severity of the settings, as for every other rule }
    Sev:= Cfg.ApplySeverity(F.RuleId, F.Severity);
    DiagObj := TJSONObject.Create;
    StartObj:= TJSONObject.Create;
    StartObj.AddPair('line'     , TJSONNumber.Create(F.StartLine - 1));
    StartObj.AddPair('character', TJSONNumber.Create(F.StartCol  - 1));
    EndObj:= TJSONObject.Create;
    EndObj.AddPair('line'     , TJSONNumber.Create(F.EndLine - 1));
    EndObj.AddPair('character', TJSONNumber.Create(F.EndCol  - 1));
    RangeObj:= TJSONObject.Create;
    RangeObj.AddPair('start', StartObj);
    RangeObj.AddPair('end'  , EndObj  );
    DiagObj .AddPair('range', RangeObj);
    DiagObj.AddPair('severity', TJSONNumber.Create(MapLintSeverityToLspSeverity(Sev)));
    DiagObj.AddPair('source', 'drag-lint');
    DiagObj.AddPair('code'   , F.RuleId );
    DiagObj.AddPair('message', F.Message);
    Result.AddElement(DiagObj);
  end; // for

  // --- v0.77: duplicate-code (clone) findings, for PARITY with the CLI `lint`
  //     path. BuildDiagnostics runs the TLinter set + syntax errors + compiler
  //     findings, but NOT the extra checks DoLint layers on top -- clone
  //     detection among them -- so the IDE (which reads these LSP diagnostics)
  //     never surfaced duplicated code. Run the within-file clone pass here so it
  //     appears inline. The CLI path already runs it via DoLint/DoLintAll, so this
  //     LSP-only addition does not double-report. Gated to source files. ---
  if SameText(ExtractFileExt(AFile), '.pas') or SameText(ExtractFileExt(AFile), '.inc') then
    for F in TRuleGuard.Call(['duplicate-code'], AFile, function: TArray<TLintFinding> begin Result:= TCloneChecker.Check(AFile); end) do
    begin
      if not KeepRule(F.RuleId) then Continue; { target-gated, config-disabled or off by default }
      { I1 (C2): the same marker predicate as the lint loop above and as the CLI --
        a dl:ok duplicate-code on the anchor suppresses, and so does one on the
        PARTNER site (RelatedLine), verified against the partner's own window. }
      if Length(MarkLines) = 0 then MarkLines:= TLiveDocuments.ReadLines(AFile);
      var DiagMarkHi: Integer:= Max(F.EndLine, DocCommentMarkerLine(MarkLines, F.StartLine)); { H2: /// -> its declaration }
      if MarkSuppresses(MarkLines, F.RuleId, F.StartLine, DiagMarkHi,
           VerifiedMarkerHash(F, MarkLines, DiagMarkHi)) then Continue; { v1511 Y4: verdict, not equality }
      if (F.RelatedLine > 0) and (F.RelatedFile <> '') then
      begin
        RLines:= if SameText(F.RelatedFile, AFile) then MarkLines else TLiveDocuments.ReadLines(F.RelatedFile);
        PartnerOk:= False;
        if F.RelatedLine <= Length(RLines) then
          for RM in TReviewMarkers.Parse(RLines[F.RelatedLine - 1]) do
            if SameText(RM.RuleId, F.RuleId) then
            begin
              PartnerOk:= (RM.Hash = '') or SameText(RM.Hash, TReviewMarkers.HashWindow(RLines, F.RelatedLine - 1));
              Break;
            end;
        if PartnerOk then Continue;
      end;
      Sev:= Cfg.ApplySeverity(F.RuleId, F.Severity);
      DiagObj := TJSONObject.Create;
      StartObj:= TJSONObject.Create;
      StartObj.AddPair('line'     , TJSONNumber.Create(F.StartLine - 1));
      StartObj.AddPair('character', TJSONNumber.Create(F.StartCol  - 1));
      EndObj:= TJSONObject.Create;
      EndObj.AddPair('line'     , TJSONNumber.Create(F.EndLine - 1));
      EndObj.AddPair('character', TJSONNumber.Create(F.EndCol  - 1));
      RangeObj:= TJSONObject.Create;
      RangeObj.AddPair('start', StartObj);
      RangeObj.AddPair('end'  , EndObj  );
      DiagObj .AddPair('range', RangeObj);
      DiagObj.AddPair('severity', TJSONNumber.Create(MapLintSeverityToLspSeverity(Sev)));
      DiagObj.AddPair('source', 'drag-lint');
      DiagObj.AddPair('code'   , F.RuleId );
      DiagObj.AddPair('message', F.Message);
      Result.AddElement(DiagObj);
    end; // for

  { 2.7: what is missing from this answer, at the top of the file }
  for F in RuleSkipFindings do
  begin
    DiagObj := TJSONObject.Create;
    StartObj:= TJSONObject.Create;
    StartObj.AddPair('line'     , TJSONNumber.Create(F.StartLine - 1));
    StartObj.AddPair('character', TJSONNumber.Create(F.StartCol  - 1));
    EndObj:= TJSONObject.Create;
    EndObj.AddPair('line'     , TJSONNumber.Create(F.EndLine - 1));
    EndObj.AddPair('character', TJSONNumber.Create(F.EndCol));
    RangeObj:= TJSONObject.Create;
    RangeObj.AddPair('start', StartObj);
    RangeObj.AddPair('end'  , EndObj  );
    DiagObj.AddPair('range', RangeObj);
    DiagObj.AddPair('severity', TJSONNumber.Create(MapLintSeverityToLspSeverity(F.Severity)));
    DiagObj.AddPair('source', 'drag-lint');
    DiagObj.AddPair('code'   , F.RuleId );
    DiagObj.AddPair('message', F.Message);
    Result.AddElement(DiagObj);
  end;

  // --- v0.26: Compiler findings from the DB ---
  if Assigned(AStore) then
  begin
    FileId:= AStore.FindFileIdByPath(AFile);
    if FileId > 0 then
    begin
      CFindings:= AStore.FindCompilerFindingsForFile(FileId);
      for CF in CFindings do
      begin
        DiagObj:= TJSONObject.Create;

        // LineNo/ColNo are 1-based; LSP range is 0-based. BUT compiler HINTS
        // (e.g. "Hint warning H2219") arrive with ColNo = 0 (no column), so a
        // naive ColNo-1 yields character = -1 -- an INVALID LSP position that
        // the IDE silently drops (the diagnostic is published but no gutter
        // glyph renders). Clamp: when ColNo <= 0, span the whole line start
        // (0..1) so the finding is always visible; otherwise use the 0-based
        // column with a non-empty end.
        CStart:= TJSONObject.Create;
        CStart.AddPair('line'     , TJSONNumber.Create(CF.LineNo - 1));
        if CF.ColNo <= 0 then CStart.AddPair('character', TJSONNumber.Create(0))
        else CStart.AddPair('character', TJSONNumber.Create(CF.ColNo - 1));

        CEnd:= TJSONObject.Create;
        CEnd.AddPair('line', TJSONNumber.Create(CF.LineNo - 1));
        if CF.ColNo <= 0 then CEnd.AddPair('character', TJSONNumber.Create(1))
        else CEnd.AddPair('character', TJSONNumber.Create(CF.ColNo));

        CRange:= TJSONObject.Create;
        CRange.AddPair('start', CStart);
        CRange.AddPair('end'  , CEnd  );

        DiagObj.AddPair('range', CRange);
        DiagObj.AddPair('severity', TJSONNumber.Create( MapCompilerSeverityToLspSeverity(CF.Severity)));
        DiagObj.AddPair('source', 'dcc');
        DiagObj.AddPair('code'   , CF.Code   );
        DiagObj.AddPair('message', CF.Message);

        Result.AddElement(DiagObj);
      end; // for
    end; // if
  end; // if
end; // function

class function TLspCompletion.FullCheckMissing: TJSONObject;
begin
  var Rows: TJSONArray:= DiagnosticsFromLintJson('[{"rule":"' + NOTICE_FULL_CHECK_MISSING + '","severity":"info","message":' +
    '"Incomplete: the full check of this file did not answer, so only the findings of the quick check are shown. Save again, or run drag-lint lint on the file."}]');
  try
    Result:= Rows.Remove(0) as TJSONObject;
  finally
    Rows.Free;
  end;
end;
const
  FORM_EXTS: array[0..1] of string = ('.dfm', '.fmx');

{ The rows of AJson that belong to the unit, or those that belong to its form file. }
function FindingsOf(const AJson: string; AOfForm: Boolean): TJSONArray;
var
  Root    : TJSONValue;
  Item    : TJSONValue;
  Obj     : TJSONObject;
  Rule    : string;
  Sev     : string;
  DiagObj : TJSONObject;
  RangeObj: TJSONObject;
  StartObj: TJSONObject;
  EndObj  : TJSONObject;
  DataObj : TJSONObject;
  MetricVal: Integer;

  function IntField(const AName: string; ADefault: Integer): Integer;
  begin
    if not Obj.TryGetValue<Integer>(AName, Result) then Result:= ADefault;
  end;

begin
  Result:= nil;
  Root:= TJSONObject.ParseJSONValue(AJson);
  if Root = nil then Exit;
  try
    if Root is not TJSONArray then Exit;
    Result:= TJSONArray.Create;
    for Item in TJSONArray(Root) do
    begin
      if Item is not TJSONObject then Continue;
      Obj:= TJSONObject(Item);
      if MatchText(ExtractFileExt(Obj.GetValue<string>('file_path', '')), FORM_EXTS) <> AOfForm then Continue;
      if (not Obj.TryGetValue<string>('rule', Rule)) and (not Obj.TryGetValue<string>('rule_id', Rule)) then Continue;
      if SameText(Rule, NOTICE_UNREADABLE_FILES) then { 2.7 LOCK27: a message to the client, never a finding }
      begin
        TSourceFile.Report(Obj.GetValue<string>('file_path', ''), 'cannot read it');
        Continue;
      end;
      if not Obj.TryGetValue<string>('severity', Sev) then Sev:= 'info';

      { a notice row (2.7) has no position: 0, shown at the first line }
      StartObj:= TJSONObject.Create;
      StartObj.AddPair('line'     , TJSONNumber.Create(Max(IntField('start_line', 1), 1) - 1));
      StartObj.AddPair('character', TJSONNumber.Create(Max(IntField('start_col' , 1), 1) - 1));
      EndObj:= TJSONObject.Create;
      EndObj.AddPair('line'     , TJSONNumber.Create(Max(IntField('end_line', IntField('start_line', 1)), 1) - 1));
      EndObj.AddPair('character', TJSONNumber.Create(Max(IntField('end_col' , IntField('start_col' , 1)), 1) - 1));
      RangeObj:= TJSONObject.Create;
      RangeObj.AddPair('start', StartObj);
      RangeObj.AddPair('end'  , EndObj  );

      DiagObj:= TJSONObject.Create;
      DiagObj.AddPair('range'   , RangeObj);
      DiagObj.AddPair('severity', TJSONNumber.Create(TLspCompletion.MapLintSeverityToLspSeverity(Sev)));
      DiagObj.AddPair('source'  , 'drag-lint');
      DiagObj.AddPair('code'    , Rule);
      DiagObj.AddPair('message' , Obj.GetValue<string>('message', ''));
      { I2: the full-rules path is where routine-metric findings reach the gutter;
        carry the measured value as data.metric so "Mark as reviewed" can hash it. }
      if DRagLint.Lint.RuleCatalog.IsRoutineMetricRule(Rule) and Obj.TryGetValue<Integer>('metric', MetricVal) then
      begin
        DataObj:= TJSONObject.Create;
        DataObj.AddPair('metric', TJSONNumber.Create(MetricVal));
        DiagObj.AddPair('data', DataObj);
      end;
      Result.AddElement(DiagObj);
    end; // for
  finally
    Root.Free;
  end;
end; // function

class function TLspCompletion.DiagnosticsFromLintJson(const AJson: string): TJSONArray;
begin
  Result:= FindingsOf(AJson, False);
end;

class function TLspCompletion.FormFindings(const AUnit, AJson: string; out ACount: Integer): TJSONObject;
begin
  Result:= nil;
  ACount:= 0;
  for var Ext in FORM_EXTS do
  begin
    var Form: string:= ChangeFileExt(AUnit, Ext);
    if not TFile.Exists(Form) then Continue;
    var Rows: TJSONArray:= FindingsOf(AJson, True);
    if Rows = nil then Exit;
    ACount:= Rows.Count;
    Result:= TJSONObject.Create;
    Result.AddPair('jsonrpc', '2.0');
    Result.AddPair('method', 'textDocument/publishDiagnostics');
    Result.AddPair('params', TJSONObject.Create.AddPair('uri', PathToFileUri(Form)).AddPair('diagnostics', Rows));
    Exit;
  end;
end;

class function TLspCompletion.BuildCodeActions(const AFile: string; AStartLine, AStartCol, AEndLine, AEndCol: Integer;  // dl:ok unused-parameter@56a2, data-clump@56a2 -- v167 LOOPZERO-DL: LSP Range contract (line+column); code actions match diagnostics by line today, the columns are kept for the protocol shape; REVIEWED 2026-12-06 INTFIX-167 ITEM2: BuildCodeActions mirrors the LSP codeAction request (file, start/end line and column, diagnostics) and its callers pass the fields as they arrive; a range record is a public-signature refactor, out of scope for a lint pass
  const ADiagnostics: TJSONArray): TJSONArray;
var
  Lines: TStringList;
  Diag: TJSONObject;
  DiagLine: Integer;
  DiagCode: string;
  DiagMsg: string;
  LineText: string;
  NewLineText: string;
  Action: TJSONObject;
  Edit: TJSONObject;
  TextEdit: TJSONObject;
  RangeObj: TJSONObject;
  StartObj: TJSONObject;
  EndObj: TJSONObject;
  FileUri: string;
  EditsArray: TJSONArray;
  ChangesMap: TJSONObject;
  MarkHash: string;
begin
  Result:= TJSONArray.Create;
  if (ADiagnostics = nil) or not TFile.Exists(AFile) then Exit;

  { Load the file to get the actual line text for marker insertion. }
  Lines:= TStringList.Create;
  try
    TSourceFile.LoadLines(Lines, AFile); { in the page of the file: a column of the answer counts its letters }

    { Process each diagnostic in the range to create code actions. }
    for var Item in ADiagnostics do
    begin
      Diag:= Item as TJSONObject;
      if Diag = nil then Continue;

      { Extract diagnostic properties. }
      DiagCode:= '';
      DiagMsg:= '';
      DiagLine:= -1;

      var DRange := Diag.GetValue('range') as TJSONObject;
      if DRange <> nil then
      begin
        var StartPos := DRange.GetValue('start') as TJSONObject;
        if StartPos <> nil then
          DiagLine:= StrToIntDef(StartPos.GetValue('line').Value, -1) + 1; { convert to 1-based }
      end;

      var DCode := Diag.GetValue('code');
      if DCode <> nil then DiagCode:= DCode.Value;

      var DMsg := Diag.GetValue('message');
      if DMsg <> nil then DiagMsg:= DMsg.Value;

      { Only create actions for drag-lint findings in the requested range. }
      if (DiagLine < 0) or (DiagCode = '') then Continue;
      if (DiagLine < AStartLine) or (DiagLine > AEndLine) then Continue;

      var DSource := Diag.GetValue('source');
      { 'drag-lint (unowned)' = the same findings on a file no store owns (HandleDidOpenOrSave, 9df8eab3):
        still drag-lint's, so they still get the dl:ok action. }
      if (DSource = nil) or ((DSource.Value <> 'drag-lint') and (DSource.Value <> 'drag-lint (unowned)')) then Continue;

      { 1.52 DISRULE H1 (PLAN 5 D1): "Disable rule" in this unit / project; the client asks the reason
        and runs `rules disable`. Offered before the line-marker checks, so it also appears on a line
        that is already reviewed. }
      for var DScope: string in ['unit', 'project'] do
      begin
        var DA: TJSONObject:= TJSONObject.Create;
        DA.AddPair('title', Format('drag-lint: disable %s in this %s...', [DiagCode, DScope]));
        DA.AddPair('kind', 'quickfix');
        var DC: TJSONObject:= TJSONObject.Create;
        DC.AddPair('title', 'Disable rule');
        DC.AddPair('command', 'drag-lint.disableRule');
        var DArgs: TJSONArray:= TJSONArray.Create;
        DArgs.Add(DiagCode);
        DArgs.Add(DScope);
        DArgs.Add(AFile);
        DArgs.Add(DiagLine);
        DC.AddPair('arguments', DArgs);
        DA.AddPair('command', DC);
        Result.AddElement(DA);
      end;

      if DRagLint.Lint.MarkerHash.FormFileRefusal(AFile, DiagCode) <> '' then Continue; { no comment belongs into a form file }
      { Get the line text and create the marker. }
      if (DiagLine - 1) >= Lines.Count then Continue;
      { H2: a finding on a `///` line is marked on the declaration the block documents
        (the line `allow` writes and the suppression span reaches); writing ON the
        `///` line would turn the marker into doc text. }
      DiagLine:= DocCommentMarkerLine(Lines.ToStringArray, DiagLine);
      LineText:= Lines[DiagLine - 1];

      { Skip if the rule already has a marker on this line (idempotency check). }
      var ExistingMarkers := TReviewMarkers.Parse(LineText);
      var AlreadyMarked := False;
      for var M in ExistingMarkers do
        if SameText(M.RuleId, DiagCode) then
        begin
          AlreadyMarked:= True;
          Break;
        end;
      if AlreadyMarked then Continue;

      { Generate the new line with the marker inserted. The message is used as the
        auto-generated reason (comment explaining why this finding was accepted). }
      { I2: hash exactly as verification does (CLI DoAllow): HashWindow over the
        anchor line, bound to the published metric for a routine-metric rule. A
        metric rule without its metric gets NO action -- the marker could never
        verify (the same refusal as the allow verb). }
      MarkHash:= TReviewMarkers.HashWindow(Lines.ToStringArray, DiagLine - 1);
      if DRagLint.Lint.RuleCatalog.IsRoutineMetricRule(DiagCode) then
      begin
        var DData := Diag.GetValue('data') as TJSONObject;
        var DMetric := if DData <> nil then DData.GetValue('metric') else nil;
        if DMetric = nil then Continue;
        MarkHash:= DRagLint.Lint.MarkerHash.ExpectedHash(Lines.ToStringArray, DiagCode, DiagLine, StrToIntDef(DMetric.Value, 0)); { v1511 Y4: stamp a v2 marker }
      end;
      NewLineText:= TReviewMarkers.InsertInto(LineText, DiagCode, DiagMsg, MarkHash);
      if NewLineText = LineText then Continue; { no change }

      { Build the code action with text edit. LSP WorkspaceEdit.changes is a map from
        document URI to array of TextEdits. We create one action per finding. }
      Action:= TJSONObject.Create;
      Action.AddPair('title', REVIEW_ACTION_TITLE + DiagCode);
      Action.AddPair('kind', 'quickfix');

      { Create the text edit to replace the line. Range spans the entire line from column 0
        to the end of the original text (before the marker is inserted). }
      TextEdit:= TJSONObject.Create;

      RangeObj:= TJSONObject.Create;
      StartObj:= TJSONObject.Create;
      StartObj.AddPair('line'     , TJSONNumber.Create(DiagLine - 1));
      StartObj.AddPair('character', TJSONNumber.Create(0));
      EndObj:= TJSONObject.Create;
      EndObj.AddPair('line'     , TJSONNumber.Create(DiagLine - 1));
      EndObj.AddPair('character', TJSONNumber.Create(Length(LineText)));
      RangeObj.AddPair('start', StartObj);
      RangeObj.AddPair('end'  , EndObj  );

      TextEdit.AddPair('range'  , RangeObj);
      TextEdit.AddPair('newText', NewLineText);

      { Build the WorkspaceEdit: a map from file URI to array of TextEdits. }
      FileUri:= PathToFileUri(AFile);
      EditsArray:= TJSONArray.Create;
      EditsArray.AddElement(TextEdit);

      ChangesMap:= TJSONObject.Create;
      ChangesMap.AddPair(FileUri, EditsArray);

      Edit:= TJSONObject.Create;
      Edit.AddPair('changes', ChangesMap);

      Action.AddPair('edit', Edit);
      Result.AddElement(Action);
    end; // for
  finally
    Lines.Free;
  end; // try
end; // function

{ The fixes a light bulb offers (L-PROBLEMS-AUTOFIX). All three are registered,
  not risky, respell one span in place under an ExpectText guard, and read nothing
  but the finding and the lines they are handed, so they work on an unsaved buffer. }
function IsBufferSafeFixRule(const ARuleId: string): Boolean;
begin
  Result:= SameText(ARuleId, 'mixed-case-hex') or SameText(ARuleId, 'length-zero-compare') or
           SameText(ARuleId, 'deprecated-rtl-function');
end;

{ The finding a published diagnostic stands for; False for one that is not a
  drag-lint finding on the listed rules, or has no whole range. LSP is 0-based. }
function FixableFindingOf(const AFile: string; const ADiag: TJSONValue; out AFinding: TLintFinding): Boolean;
var
  SL, SC, EL, EC: Integer;
begin
  Result:= False;
  AFinding:= Default(TLintFinding);
  if ADiag is not TJSONObject then Exit;
  if not (ADiag.TryGetValue<string>('code', AFinding.RuleId) and IsBufferSafeFixRule(AFinding.RuleId)) then Exit;
  if not ADiag.TryGetValue<string>('source', AFinding.Severity) or not StartsText('drag-lint', AFinding.Severity) then Exit;
  if not (ADiag.TryGetValue<Integer>('range.start.line', SL) and ADiag.TryGetValue<Integer>('range.start.character', SC) and
          ADiag.TryGetValue<Integer>('range.end.line', EL) and ADiag.TryGetValue<Integer>('range.end.character', EC)) then Exit;
  AFinding.Severity := '';
  AFinding.FilePath := AFile;
  AFinding.StartLine:= SL + 1;
  AFinding.StartCol := SC + 1;
  AFinding.EndLine  := EL + 1;
  AFinding.EndCol   := EC + 1;
  if not ADiag.TryGetValue<string>('message', AFinding.Message) then AFinding.Message:= '';
  Result:= True;
end;

{ True when every edit replaces text the buffer really holds, on one line. The
  fixers set ExpectText; a client's diagnostic may be older than its buffer. }
function EditsHoldOn(const AEdits: TArray<TTextEdit>; ALines: TStringList): Boolean;
begin
  Result:= Length(AEdits) > 0;
  for var E: TTextEdit in AEdits do
    if (E.Kind <> tekReplaceInLine) or (E.ExpectText = '') or (E.Line < 1) or (E.Line > ALines.Count) or
       (Copy(ALines[E.Line - 1], E.Col, E.EndCol - E.Col) <> E.ExpectText) then Exit(False);
end;

class function TLspCompletion.BuildFixActions(const AFile: string; AStartLine, AEndLine: Integer;
  const ADiagnostics: TJSONArray): TJSONArray;

  function Pos0(ALine, ACol: Integer): TJSONObject;
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('line'     , TJSONNumber.Create(ALine - 1));
    Result.AddPair('character', TJSONNumber.Create(ACol  - 1));
  end;

begin
  Result:= TJSONArray.Create;
  if ADiagnostics = nil then Exit;
  var Lines: TStringList:= nil;
  try
    for var Diag: TJSONValue in ADiagnostics do
    begin
      var F: TLintFinding;
      if not FixableFindingOf(AFile, Diag, F) or (F.StartLine < AStartLine) or (F.StartLine > AEndLine) then Continue;
      if Lines = nil then
      begin
        Lines:= TStringList.Create;
        Lines.AddStrings(TLiveDocuments.ReadLines(AFile));
      end;
      var Edits: TArray<TTextEdit>:= BuildBufferFixEdits(F, Lines);
      if not EditsHoldOn(Edits, Lines) then Continue;
      var LspEdits: TJSONArray:= TJSONArray.Create;
      for var E: TTextEdit in Edits do
      begin
        var Range: TJSONObject:= TJSONObject.Create;
        Range.AddPair('start', Pos0(E.Line, E.Col));
        Range.AddPair('end'  , Pos0(E.Line, E.EndCol));
        var TE: TJSONObject:= TJSONObject.Create;
        TE.AddPair('range'  , Range);
        TE.AddPair('newText', E.Text);
        LspEdits.AddElement(TE);
      end;
      var Changes: TJSONObject:= TJSONObject.Create;
      Changes.AddPair(PathToFileUri(AFile), LspEdits);
      var WEdit: TJSONObject:= TJSONObject.Create;
      WEdit.AddPair('changes', Changes);
      var Action: TJSONObject:= TJSONObject.Create;
      { the tier of the RULE: a proof of the place reads the file on disk, and the buffer may differ from it }
      Action.AddPair('title', 'Fix: ' + F.RuleId + (if SameText(RuleFixTier(F.RuleId, True), RULE_TIER_AUTO) then '' else POSSIBLE_FIX_NOTE));
      Action.AddPair('kind' , 'quickfix');
      Action.AddPair('edit' , WEdit);
      Result.AddElement(Action);
    end;
  finally
    Lines.Free;
  end;
end;

class function TLspCompletion.BuildMissingUsesDiagnostics(const AFile: string; const AStores: TArray<ISymbolStore>): TJSONArray;

  function Pos0(ALine, ACol: Integer): TJSONObject;
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('line'     , TJSONNumber.Create(ALine - 1));
    Result.AddPair('character', TJSONNumber.Create(ACol  - 1));
  end;

begin
  Result:= TJSONArray.Create;
  var FileStore: ISymbolStore:= nil;
  var FileId: Int64:= 0;
  for var St: ISymbolStore in AStores do
    if St <> nil then
    begin
      FileId:= St.FindFileIdByPath(AFile);
      if FileId > 0 then
      begin
        FileStore:= St;
        Break;
      end;
    end;
  if FileStore = nil then Exit;
  var Cfg: TLintConfig:= TLintConfig.Load(DiscoverLintConfig(AFile), '');
  if not Cfg.ShouldKeep(MISSING_USES_RULE, False) then Exit;
  var MarkLines: TArray<string>:= nil;
  for var MF: TMissingUsesFinding in TMissingUsesChecker.Analyze(AFile, FileStore, FileId, AStores) do
  begin
    if Length(MarkLines) = 0 then MarkLines:= TLiveDocuments.ReadLines(AFile);
    if MarkerReviews(MF.Finding, AFile, MarkLines) then Continue;
    var Diag: TJSONObject:= TJSONObject.Create;
    var Range: TJSONObject:= TJSONObject.Create;
    Range.AddPair('start', Pos0(MF.Finding.StartLine, MF.Finding.StartCol));
    Range.AddPair('end'  , Pos0(MF.Finding.EndLine  , MF.Finding.EndCol  ));
    Diag.AddPair('range'   , Range);
    Diag.AddPair('severity', TJSONNumber.Create(MapLintSeverityToLspSeverity(Cfg.ApplySeverity(MF.Finding.RuleId, MF.Finding.Severity))));
    Diag.AddPair('source'  , 'drag-lint');
    Diag.AddPair('code'    , MF.Finding.RuleId);
    Diag.AddPair('message' , MF.Finding.Message);
    var Data: TJSONObject:= TJSONObject.Create;
    Data.AddPair('unit'   , MF.UnitName);
    Data.AddPair('section', TUsesText.SectionWord(MF.Section));
    var Fixes: TJSONArray:= TJSONArray.Create;
    for var Fx: TMissingUsesFix in MF.Fixes do
    begin
      var FO: TJSONObject:= TJSONObject.Create;
      FO.AddPair('title'      , Fx.Title);
      FO.AddPair('line'       , TJSONNumber.Create(Fx.Insertion.Line - 1));
      FO.AddPair('character'  , TJSONNumber.Create(Fx.Insertion.Col  - 1));
      FO.AddPair('newText'    , Fx.Insertion.Text);
      FO.AddPair('isPreferred', TJSONBool.Create(Fx.Preferred));
      Fixes.AddElement(FO);
    end;
    Data.AddPair('fixes', Fixes);
    Diag.AddPair('data', Data);
    Result.AddElement(Diag);
  end;
end;

class function TLspCompletion.BuildMissingUsesActions(const AFile: string; AStartLine, AEndLine: Integer;
  const ADiagnostics: TJSONArray): TJSONArray;
begin
  Result:= TJSONArray.Create;
  if ADiagnostics = nil then Exit;
  var FileUri: string:= PathToFileUri(AFile);
  for var I: Integer:= 0 to ADiagnostics.Count - 1 do
  begin
    if ADiagnostics[I] is not TJSONObject then Continue;
    var Diag: TJSONObject:= ADiagnostics[I] as TJSONObject;
    if not SameText(Diag.GetValue<string>('code', ''), MISSING_USES_RULE) then Continue;
    var DLine: Integer:= Diag.GetValue<Integer>('range.start.line', -1) + 1;
    if (DLine < AStartLine) or (DLine > AEndLine) then Continue;
    var Data: TJSONObject:= Diag.GetValue('data') as TJSONObject;
    if (Data = nil) or (Data.GetValue('fixes') is not TJSONArray) then Continue;
    var Fixes: TJSONArray:= Data.GetValue('fixes') as TJSONArray;
    for var J: Integer:= 0 to Fixes.Count - 1 do
    begin
      if Fixes[J] is not TJSONObject then Continue;
      var Fx: TJSONObject:= Fixes[J] as TJSONObject;
      var At: TJSONObject:= TJSONObject.Create;
      At.AddPair('line'     , TJSONNumber.Create(Fx.GetValue<Integer>('line', 0)));
      At.AddPair('character', TJSONNumber.Create(Fx.GetValue<Integer>('character', 0)));
      var Range: TJSONObject:= TJSONObject.Create;
      Range.AddPair('start', At);
      Range.AddPair('end'  , At.Clone as TJSONObject);
      var TE: TJSONObject:= TJSONObject.Create;
      TE.AddPair('range'  , Range);
      TE.AddPair('newText', Fx.GetValue<string>('newText', ''));
      var Edits: TJSONArray:= TJSONArray.Create;
      Edits.AddElement(TE);
      var Changes: TJSONObject:= TJSONObject.Create;
      Changes.AddPair(FileUri, Edits);
      var WEdit: TJSONObject:= TJSONObject.Create;
      WEdit.AddPair('changes', Changes);
      var DiagList: TJSONArray:= TJSONArray.Create;
      DiagList.AddElement(Diag.Clone as TJSONObject);
      var Action: TJSONObject:= TJSONObject.Create;
      Action.AddPair('title'      , Fx.GetValue<string>('title', 'Add unit to uses') + POSSIBLE_FIX_NOTE);
      Action.AddPair('kind'       , 'quickfix');
      Action.AddPair('isPreferred', TJSONBool.Create(Fx.GetValue<Boolean>('isPreferred', False)));
      Action.AddPair('diagnostics', DiagList);
      Action.AddPair('edit'       , WEdit);
      Result.AddElement(Action);
      { Auto uses on save (D1): the same edit under source.addMissingImports, only
        for a single unambiguous fix -- the client applies it without asking. }
      var SrcAct: TJSONObject:= TUsesOnSave.AddMissingImportAction(Diag, Fixes, WEdit);
      if SrcAct <> nil then Result.AddElement(SrcAct);
    end;
  end;
end;

end.
