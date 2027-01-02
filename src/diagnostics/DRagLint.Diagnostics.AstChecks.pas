unit DRagLint.Diagnostics.AstChecks;  // dl:ok unit-too-large@99a9 -- REVIEWED 2026-11-21 SLZ-S04: 10361 lines; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Generics.Collections
  , System.RegularExpressions
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Refactor.TextEdit
  ;

const
  /// <summary>Rule id: inside `with` a name means a member the record has since Delphi XE2, and code from before meant the outer name.</summary>
  WITH_NEWER_MEMBER_RULE = 'with-takes-newer-member';

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.LintRun.BeginLintMemory (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.EndLintMemory (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestUnusedLocals (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.Support.RoutineMetricFindings (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze (DRagLint.Doc.SymbolFacts.pas), [drag-lint]DRagLint.Fix.Stmt.FixWriteOnlyLocals (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.LoopVarDeclEdits (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Lint.Autofix.BuildAutofixEdits (DRagLint.Lint.Autofix.pas),
  /// [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), [drag-lint]DRagLint.V151.EXC.Support.TExcRun.CheckMissingLife (DRagLint.V151.EXC.Support.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.Doc.SymbolFacts, [drag-lint]DRagLint.Fix.Stmt, [drag-lint]DRagLint.Lint.Autofix, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.V151.EXC.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TAstChecker = class  // dl:ok high-response@1e2a, low-cohesion@1e2a -- REVIEWED 2026-11-21 SLZ-S04: LCOM4 34; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    strict private
      /// <returns><!-- drag-lint:auto -->TDictionary&lt;string, Boolean&gt; -- Observed:
      /// D.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUndeclared (DRagLint.Diagnostics.AstChecks.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllLines/2, DRagLint.Core.RuleFiles.RuleDataFile, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/1, System.SysUtils.TEncoding.GetASCII, System.SysUtils.Trim</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllLines"/>
      /// <seealso cref="DRagLint.Core.RuleFiles.RuleDataFile"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LoadBuiltinAllowlist          : TDictionary<string, Boolean>;
      /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
      /// GKeywordSet.ContainsKey(System.SysUtils.LowerCase(AName)).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUndeclared (DRagLint.Diagnostics.AstChecks.pas)</para>
      /// <para>Calls: DRagLint.Diagnostics.AstChecks.BuildKeywordSet, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.LowerCase/1</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.BuildKeywordSet"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function IsKeyword(const AName: string): Boolean                     ;
    public
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed:
      /// All.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnbalancedBeginEnd, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUndeclared, DRagLint.Lint.RuleGuard.TRuleGuard.Failed, DRagLint.Lint.RuleGuard.TRuleGuard.NextPass, DRagLint.Lint.RuleGuard.TRuleGuard.Open, DRagLint.Lint.RuleGuard.TRuleGuard.Start</para>
      /// <para>Pure</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnbalancedBeginEnd"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUndeclared"/>
      /// <seealso cref="DRagLint.Lint.RuleGuard.TRuleGuard.Failed"/>
      /// <seealso cref="DRagLint.Lint.RuleGuard.TRuleGuard.NextPass"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Check(const AStore: ISymbolStore; const AFile: string)          : TArray<TLintFinding>;
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed:
      /// Findings.ToArray.</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.Check (DRagLint.Diagnostics.AstChecks.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.DelphiName.TNameRegEx.Matches/3, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.TextBlocks.HideTextBlocks, DRagLint.Diagnostics.AstChecks.MaskCommentsAndStrings, DRagLint.Diagnostics.AstChecks.TAstChecker.IsKeyword, DRagLint.Diagnostics.AstChecks.TAstChecker.LoadBuiltinAllowlist, DRagLint.Diagnostics.AstChecks.UnitNameWords, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.InReach.NamedInReach (+8 more)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Matches"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.TextBlocks.HideTextBlocks"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.MaskCommentsAndStrings"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.IsKeyword"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckUndeclared(const AStore: ISymbolStore; const AFile: string): TArray<TLintFinding>;
      /// <summary>Reports a "begin", "case", "try" or "asm" block without its "end", at the outermost block left open.</summary>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed: nil;
      /// [Finding].</returns>
      /// <remarks>Only for a file whose tree has an error. One finding per file. In a unit, the "end." closes nothing except
      /// the old "begin" initialization; so a last routine without its "end" is silent when another "end;" stands right
      /// before its "begin" (a nested routine), because it then looks like that initialization.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.Check (DRagLint.Diagnostics.AstChecks.pas)</para>
      /// <para>Calls: Copy, Default, Delete, DRagLint.Core.Encoding.IsNameChar, DRagLint.Core.Encoding.IsNameStart, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, System.StrUtils.MatchText, System.SysUtils.CharInSet/2, System.SysUtils.Format/2, System.SysUtils.SameText/2, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8, TreeSitter.TTSNodeHelper.HasError, TreeSitter.TTSTree.RootNode</para>
      /// <para>Complexity: 51 (cyclomatic, outer body), 186 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.Encoding.IsNameChar"/>
      /// <seealso cref="DRagLint.Core.Encoding.IsNameStart"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.StrUtils.MatchText"/>
      /// <seealso cref="System.SysUtils.CharInSet"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckUnbalancedBeginEnd( const AFile: string)                   : TArray<TLintFinding>;
      { Tree-sitter ERROR / MISSING nodes -> located 'syntax-error' findings.
      Live syntax diagnostics (Error-Insight-style) without a compiler. }
      /// <summary><!-- drag-lint:auto sum -->Tree-sitter ERROR / MISSING nodes -&gt;
      /// located 'syntax-error' findings. Live syntax diagnostics (Error-Insight-style)
      /// without a compiler.</summary>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed: nil;
      /// Findings.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.Check (DRagLint.Diagnostics.AstChecks.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: Copy, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.BuildConditionalRanges, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, InRange, Integer, IsInConditionalRegion, StraddlesConditionalRegion, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.AnsiUpperCase, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8, TreeSitter.TTSTree.RootNode</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.BuildConditionalRanges"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckSyntaxErrors(const AFile: string): TArray<TLintFinding>;
      { v0.46: unused local variables (the compiler's H2164). For each defProc,
      a local declared in its var section that occurs exactly once in the whole
      routine subtree (i.e. only its declaration) is flagged. Counting over the
      subtree is intentionally false-positive-SAFE: a name used anywhere (incl.
      a nested routine = closure, or via with/property) raises the count and
      suppresses the finding. No compiler / no DB needed. }
      /// <summary><!-- drag-lint:auto sum -->v0.46: unused local variables (the
      /// compiler's H2164). For each defProc, a local declared in its var section that
      /// occurs exactly once in the whole routine subtree (i.e. only its declaration) is
      /// flagged. Counting over the subtree is intentionally false-positive-SAFE: a name
      /// used anywhere (incl. a nested routine = closure, or via with/property) raises
      /// the count and suppresses the finding. No compiler / no DB needed.</summary>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed: nil;
      /// Findings.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoSelfTestUnusedLocals (DRagLint.CLI.OtherVerbs.pas)</para>
      /// <para>Calls: CheckProc, CountIdents, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals.VisitProcs, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Format, InOtherBranch, Integer, LowerCase, NodeStr, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSTree.RootNode, UsedOutOfSight</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals.VisitProcs"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckUnusedLocals(const AFile: string): TArray<TLintFinding>;
      /// <summary>Builds the text edits that REMOVE the unused locals reported by
      /// CheckUnusedLocals for AFile. Driven off the same declVars/declVar AST nodes
      /// the check itself walks, so the edit always matches the real declaration
      /// shape rather than guessing from line text.</summary>
      /// <param name="AFile">The .pas/.inc file the edits apply to; findings for any
      /// other path are ignored.</param>
      /// <param name="AFindings">Findings to act on; non-'unused-local' rules are skipped.</param>
      /// <param name="AFixedCount">Receives the number of findings that produced an edit.</param>
      /// <returns>Edits for AFile, or nil when nothing can be safely removed.</returns>
      /// <remarks>
      /// Three shapes, and the distinction is load-bearing: when EVERY name in a
      /// declVar is unused the whole declaration is deleted; when only SOME are, the name
      /// list is spliced so the surviving names keep their declaration -- deleting the line
      /// would silently remove variables that are still used. A declVars left with no
      /// surviving declVar also loses its now-orphaned 'var' keyword line, because a bare
      /// 'var' before 'begin' does not compile. If that orphaned keyword cannot be located,
      /// the section's deletions are DISCARDED rather than emitted, since a partial edit
      /// there produces code that will not build. Multi-line name lists are skipped.
      /// Edits never overlap: at most one edit per declVar, one per declVars.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Fix.Stmt.FixWriteOnlyLocals (DRagLint.Fix.Stmt.pas), DRagLint.Fix.Stmt.LoopVarDeclEdits (DRagLint.Fix.Stmt.pas), DRagLint.Lint.Autofix.BuildAutofixEdits (DRagLint.Lint.Autofix.pas)</para>
      /// <para>Calls: AddDeleteKeepingDlComment, CharInSet, Copy, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.PosKey, DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.VisitProcs, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, HandleProc, HidesDeclaration, Integer (+16 more)</para>
      /// <para>Returns: nil; Edits.ToArray</para>
      /// <para>Mutates: AFixedCount (out)</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.PosKey"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.VisitProcs"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildUnusedLocalFixEdits(const AFile: string;
        const AFindings: TArray<TLintFinding>; out AFixedCount: Integer): TArray<TTextEdit>;
      /// <summary>Flags a 'raise' statement located inside a 'finally' block.</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <returns>One finding per raise found within a finally body (capped at 100); nil/empty if none.</returns>
      /// <remarks>
      /// A raise in a finally masks the exception currently propagating out of the protected
      /// section. The walk does not descend into nested try blocks, so each try's finally is attributed
      /// to that try. Pure tree-sitter AST; no DB or compiler required. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRaiseInFinally.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Integer, SearchForRaise, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSTree.RootNode</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRaiseInFinally.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckRaiseInFinally(const AFile: string): TArray<TLintFinding>;
      /// <summary>Flags the first statement that follows an unconditional Exit / raise / Break /
      /// Continue / Halt within the same statement list (unreachable code).</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <returns>One 'code-after-exit' finding per statement list with dead code (capped); empty if none.</returns>
      /// <remarks>
      /// Only direct siblings are considered, so a terminator nested inside an if/case does not
      /// mark code after the if/case as dead. Pure tree-sitter AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: CheckList, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Integer, IsTerminator, LowerCase, NodeStr, OnlyClosesARaise, SrcText, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSTree.RootNode</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckCodeAfterExit(const AFile: string): TArray<TLintFinding>;
      /// <summary>Flags a constructor or destructor whose body never calls 'inherited', and (v151) an
      /// AfterConstruction / BeforeDestruction implementation that never calls it (reported under the
      /// ctor / dtor id respectively).</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <returns>Findings tagged 'missing-inherited-ctor' / 'missing-inherited-dtor'; empty if none.</returns>
      /// <remarks>
      /// A missing inherited Create skips ancestor initialization; a missing inherited Destroy
      /// skips ancestor cleanup (resource leak). Class constructors/destructors and asm-bodied routines
      /// are skipped, and so (INT-164 FIX-B) is a constructor of a record or record helper declared in
      /// the same file -- a record has no ancestor and no inherited constructor. (2.5 FPFIX25-1) A constructor or
      /// destructor of a class declared in the same file whose direct ancestor is TObject or TInterfacedObject (or
      /// none) is skipped too: the inherited Create / Destroy is empty. AfterConstruction / BeforeDestruction stay
      /// in the answer. These are candidates: whether an ancestor declares the routine at all takes the index, so
      /// DRagLint.V151.EXC decides and reports. The search ignores 'inherited' inside nested routines. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckMissingLife (DRagLint.V151.EXC.Support.pas)</para>
      /// <para>Calls: BareTypeName, CheckProc, ContainsText, Copy, Default, DelegatesToOwnCtor, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMissingInherited.CollectRecordTypes, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMissingInherited.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Format (+14 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMissingInherited.CollectRecordTypes"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMissingInherited.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckMissingInherited(const AFile: string): TArray<TLintFinding>;
      /// <summary>Flags Exit / Break / Continue / Halt inside a finally block.</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <returns>One 'control-flow-in-finally' finding per offending statement (capped); empty if none.</returns>
      /// <remarks>
      /// An Exit/Break/Continue/Halt in a finally silently discards any exception currently
      /// propagating out of the protected section. Walks each finally body, not descending into nested
      /// try blocks. (2.5 FPFIX25-1) A Break / Continue inside a loop that itself lies inside the finally body
      /// leaves only that loop and is not reported; Exit / Halt there still are. Companion to CheckRaiseInFinally.
      /// Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Integer, IsCtrlFlow, LowerCase, NodeStr, SearchFinally, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSTree.RootNode</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckControlFlowInFinally(const AFile: string): TArray<TLintFinding>;
      /// <summary>Routine size/complexity metrics: too many parameters, too many locals,
      /// method too long, and excessive nesting depth.</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <param name="AMaxParams">Parameter count above which 'too-many-parameters' fires.</param>
      /// <param name="AMaxLocals">Local-variable count above which 'too-many-locals' fires.</param>
      /// <param name="AMaxLines">Body line span above which 'method-too-long' fires.</param>
      /// <param name="AMaxNesting">Control-structure nesting depth above which 'deep-nesting' fires.</param>
      /// <returns>Findings tagged with the four metric rule ids; empty if all within limits.</returns>
      /// <remarks>
      /// One AST walk per routine. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Support.RoutineMetricFindings (DRagLint.CLI.Support.pas)</para>
      /// <para>Calls: CheckProc, CollectInlineNames, CountInlineNames, CountNames, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRoutineMetrics.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Emit, Format, Integer (+7 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRoutineMetrics.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckRoutineMetrics(const AFile: string; AMaxParams, AMaxLocals, AMaxLines, AMaxNesting: Integer): TArray<TLintFinding>;
      /// <summary>Type-aware checks using a lightweight per-file name-to-type map:
      /// floating-point equality comparison, and FreeAndNil on an interface-typed variable.</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <returns>Findings 'float-equality-comparison' / 'freeandnil-on-interface'; empty if none.</returns>
      /// <remarks>The type map is flat (declared types of vars/params/fields, no scope resolution),
      /// so rare same-name shadowing may mis-type; the rules are heuristic. Interface detection uses the
      /// Delphi I-prefix convention. (2.5 FPFIX25-1) float-equality-comparison stays silent where exactness is the
      /// point: `Result:= A = B` on two parameters (the routine is the equality primitive), a compare of two
      /// operands whose difference the same routine divides by (degenerate-range guard), and a file time
      /// stamp compared with a stored one. Pure AST; no DB. Never raises.</remarks>
      // v11 (M1): AStore (+ AFileId, the file's id in that store) make the
      // operand-type decisions exact via ResolveTypeCategory; when AStore is nil
      // (the bare `lint <file>` path) it falls back to the name heuristics.
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore = nil</param>
      /// <param name="AFileId"><!-- drag-lint:auto type -->Int64 = 0</param>
      /// <param name="ALibStore"><!-- drag-lint:auto type -->const ISymbolStore = nil</param>
      /// <param name="AKeep">2.5 PROFILECERT26: the run's keep predicate (rule id -> its findings survive the report
      /// filter), or nil for every rule. Only the dual-handle pass (interface-object-mixing) is skipped when its id is
      /// dropped; the expression walk computes all its rules. The kept findings are those of a nil run: each rule of the
      /// walk stops at 200 findings of its OWN in a file (2.6 TYPEAWARECAP26), whatever the other rules find.</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed: nil;
      /// Findings.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: AddCapped, AKeep, AssignsX, AtomicIncrement, BothCaseNormalised, BothCaseSensitiveStrings, BranchLeaves, CalculatesName, CastsNoAddress, CategoryInReach (+109 more)</para>
      /// <para>Pure</para>
      /// <para>Complexity: 15 (cyclomatic, outer body), 1754 lines (full implementation)</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.CollectDeclTypes"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.CheckExpr"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.CollectEnums"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.CollectFileTypes"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.CollectGuards"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckTypeAware(const AFile: string; const AStore: ISymbolStore = nil; AFileId: Int64 = 0; const ALibStore: ISymbolStore = nil; // dl:ok default-parameter@df36 -- REVIEWED 2026-12-23 PROFILECERT26: the LSP / check-ast callers rely on these defaults; an overload would duplicate the whole signature
        const AKeep: TFunc<string, Boolean> = nil): TArray<TLintFinding>; // dl:ok default-parameter@df67 -- REVIEWED 2026-12-23 PROFILECERT26: the LSP / check-ast callers rely on these defaults; an overload would duplicate the whole signature
      /// <summary>2.5 PROFILECERT26: the number of CheckTypeAware calls (files) that entered the work of rule ARuleId
      /// since the last ResetTypeAwareCounters; 0 for an id CheckTypeAware does not emit.</summary>
      /// <param name="ARuleId">A type-aware rule id, e.g. 'win64-pointer-cast'.</param>
      /// <returns>Files on which the rule's work ran.</returns>
      /// <remarks>Counted with an interlocked increment; safe across the lint-all file workers.</remarks>
      class function TypeAwareRuleEnteredFiles(const ARuleId: string): Integer; static;
      /// <summary>2.5 PROFILECERT26: zeroes every TypeAwareRuleEnteredFiles counter (once per lint-all run).</summary>
      class procedure ResetTypeAwareCounters; static;
      /// <summary>Removes each <c>concat-in-loop</c> finding whose assignment target is
      /// PROVEN not to be a string: a numeric, boolean, enum or pointer type by the
      /// store's category, or a dynamic array / set by its declared type text.</summary>
      /// <param name="AFile">The unit the findings were produced for; parsed through
      /// TAstParseCache.</param>
      /// <param name="AStore">The index that resolves a declared type's category; when
      /// nil, AFindings is returned unchanged (the .scm rule stays type-blind there).</param>
      /// <param name="AFileId">AFile's id in AStore, passed to ResolveTypeCategory.</param>
      /// <param name="AFindings">Findings from any rules; only <c>concat-in-loop</c>
      /// entries are examined, every other entry passes through.</param>
      /// <returns>AFindings in their original order, minus the <c>concat-in-loop</c>
      /// findings whose target is proven non-string.</returns>
      /// <remarks>
      /// The target is the assignment's left identifier: a var, param, field or
      /// inline <c>var X: T</c> (flat per-file type map, AMBIGUOUS_DECL_TYPE when two declarations disagree),
      /// or <c>Result</c>, typed by the innermost enclosing function's return type. An
      /// UNKNOWN or AMBIGUOUS type KEEPS the finding: recall on real string
      /// accumulation is not traded for precision. A record, class or interface target
      /// is kept too, since an overloaded Add can concatenate. The one filter that
      /// lint, lint-all and the LSP all call, so the three surfaces cannot disagree.
      /// Never raises; a file that does not parse returns AFindings unchanged.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: AddsArray, AliasContainerTarget, CategoryInReach, DRagLint.Diagnostics.AstChecks.CollectDeclTypes, DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat.Walk, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.RefTypeRules.TExprTypeReader.Create, Integer, IsContainerType, LookupType (+13 more)</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.CollectDeclTypes"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat.Walk"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Create"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function DropNonStringConcat(const AFile: string; const AStore: ISymbolStore; AFileId: Int64; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;
      /// <summary>FireDAC misuse: 'Open' on a data-modifying statement, or 'ExecSQL' on a SELECT.</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <returns>'firedac-open-execsql-mismatch' findings; empty if none.</returns>
      /// <remarks>
      /// Per routine, correlates a literal 'X.SQL.Text := ''...''' (classified SELECT vs
      /// INSERT/UPDATE/DELETE/MERGE) with a later 'X.Open' / 'X.ExecSQL' on the same variable, in
      /// program order. Only fires when the SQL is a recognizable literal, so false positives are rare.
      /// Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: Copy, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFireDacSqlMismatch.VisitProcs, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Integer, LowerCase, MatchCall, MatchSqlTextAssign, NodeStr, SameText (+6 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFireDacSqlMismatch.VisitProcs"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckFireDacSqlMismatch(const AFile: string): TArray<TLintFinding>;
      /// <summary>A locally-created object that is freed without try-finally protection (leaks if
      /// code between creation and Free raises).</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <returns>'unprotected-object-free' findings; empty if none.</returns>
      /// <remarks>
      /// Per routine, in program order: records 'X := ...Create...' constructions, then flags a
      /// later 'X.Free' / 'FreeAndNil(X)' on the same variable that is NOT lexically inside a finally
      /// block. Requiring same-routine construction filters destructor field-frees. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: CollectHanded, CollectLocals, Default, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree.SrcSpan, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree.VisitProcs, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Format, FreedInFinally, Integer (+18 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree.SrcSpan"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree.VisitProcs"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckUnprotectedFree(const AFile: string): TArray<TLintFinding>;
      /// <summary>Detects interface reference cycles across the given files: class A holds an
      /// interface implemented by class B, and so on back to A -- a mutual pair or a longer ring.</summary>
      /// <param name="AFiles">Source files to parse (project-wide); typically the indexed file set.</param>
      /// <returns>'interface-reference-cycle' findings, one per cycle, at its class with the lowest name; empty if none.</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
      /// <remarks>
      /// Under ARC these mutual strong interface references leak; fix by marking one side
      /// [weak] or [unsafe]. Interface detection uses the I-prefix convention. Every mutual pair is reported, then
      /// the shortest cycle through each reference that no reported cycle holds yet (not every ring of a dense graph).
      /// (2.6 IFACECYCLEQNAME26) Classes are told apart by unit and outer class; an interface name is looked up in
      /// the class's own unit, then in its used units, last one first.
      /// (2.12) A field of type uApi.IFoo, array of IFoo or TList&lt;IFoo&gt; (any container, HeldInterfacesOf) holds IFoo, unless the class
      /// implements IFoo itself: a node of a tree holds its parts. A form or another component is not kept alive by a reference.
      /// A field declared [weak] / [unsafe] adds no edge. A same-interface wrapper field still
      /// does (indistinguishable from a real cycle by type alone; mark it with dl:ok). Pure AST across all files; no DB.
      /// Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: AddClass, AddIntf, ChangeFileExt, CollectFields, ContainsText, Copy, CycShortestPath, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles.BuildEdges, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles.ExtractFile (+34 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles.BuildEdges"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles.ExtractFile"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles.ReportCycles"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckInterfaceCycles(const AFiles: TArray<string>): TArray<TLintFinding>;
      /// <summary>Use of an object after 'X.Free' (dangling reference) within the same block.</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <param name="AStore">Optional project index: lets a call's callee signature be read, so a freed local passed to a var / out parameter counts as refilled. Nil = same-unit signatures only.</param>
      /// <param name="ALibStore">Optional platform library index, consulted where AStore is silent.</param>
      /// <returns>'use-after-free' findings; empty if none.</returns>
      /// <remarks>
      /// 2.7 RULEFIX27: the check lives in DRagLint.Diagnostics.FreedUse.CheckFreedUses, which follows a free out of a
      /// try..finally, a begin..end and both branches of an if (it saw one statement list before). 2.5 USEAFTERFREE25: a
      /// statement that passes X WHOLE to a var / out parameter re-points X like an assignment.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: DRagLint.Diagnostics.FreedUse.CheckFreedUses</para>
      /// <para>Returns: CheckFreedUses(AFile, AStore, ALibStore)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.FreedUse.CheckFreedUses"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.Check"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckUseAfterFree(const AFile: string; const AStore: ISymbolStore = nil;  // dl:ok default-parameter@7f97 -- REVIEWED 2026-12-23 USEAFTERFREE25: the same optional-store shape as CheckTypeAware / TFlowChecker.Check; nil = the store-free path, two callers
        const ALibStore: ISymbolStore = nil): TArray<TLintFinding>;  // dl:ok default-parameter@ee71 -- REVIEWED 2026-12-23 USEAFTERFREE25: as AStore
      /// <summary>UI (VCL/FMX) access in thread code the file itself proves, not on the main thread.</summary>
      /// <param name="AFile">Path to the .pas/.inc source file to scan; must exist.</param>
      /// <returns>'ui-access-in-thread' findings; empty if none.</returns>
      /// <remarks>
      /// Heuristic, tuned for low false positives. Thread code: a method named 'Execute' whose class
      /// reaches, through base types declared in the same file, a name containing 'Thread'; and a lambda
      /// passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future or TParallel.For, as written.
      /// Only strong UI members: assignment to '.Caption'; '.SetFocus', '.Repaint', '.BringToFront',
      /// '.SendToBack', '.ProcessMessages'; (v151) '.ShowModal', '.Invalidate' and the bare dialog calls
      /// ShowMessage / ShowMessageFmt / MessageDlg / MessageDlgPos. The arguments of Synchronize/Queue/ForceQueue and any other
      /// nested anonymous method are skipped. Pure AST; no DB. Never raises. With an index,
      /// ui-access-in-thread-typed answers the same question on the receiver's static type.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: CalleeLast, Copy, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread.CollectClasses, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread.VisitProcs, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Flag, Format, Integer, IsThreadClass (+11 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread.CollectClasses"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread.VisitProcs"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckUiThread(const AFile: string): TArray<TLintFinding>;
      /// <summary>Warns when a form unit declares a unit-level global variable whose type
      /// matches a class declared in the same file. Such globals leak the first form instance
      /// if the form is ever shown more than once.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per offending variable declaration.</returns>
      /// <remarks>
      /// Skipped entirely when no sibling .dfm file exists beside AFile. Pure AST;
      /// no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: Copy, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars.CheckGlobalVarDecls, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars.CollectClassNames, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars.ReadDfmRoot, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Format, Integer, LowerCase, Move (+11 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Catches: EFOpenError (swallowed); EInOutError (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars.CheckGlobalVarDecls"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars.CollectClassNames"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars.ReadDfmRoot"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckGlobalFormVars(const AFile: string): TArray<TLintFinding>;
      /// <summary>Flags every unit-level writable 'var' declaration (Fowler "Global Data"
      /// refactoring smell): shared mutable state is hard to reason about and test.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per declared identifier name in a unit-scope declVars block.</returns>
      /// <remarks>
      /// Unit-scope only: recursion exits on defProc/defFunc so local vars and
      /// parameters are excluded. 'const' sections are a distinct declConst node, so named
      /// and typed constants are naturally excluded (no special-casing needed). Runs on every
      /// .pas file (no .dfm gate, no type filter) -- broader than CheckGlobalFormVars, which
      /// this method does not modify. Pure AST; no DB. Never raises.
      /// </remarks>
      /// <summary>Flags a bare identifier inside a `with` body that binds to a
      /// member of the with-target while an OUTER scope declares the same name --
      /// the silent misbinding the compiler never warns about. The same walk
      /// also flags a bare read inside a `with` body that the INDEX binds to an
      /// enum value while a with-target declares a member of that name
      /// ('enum-read-inside-with').</summary>
      /// <param name="AFile">Source file to parse; must exist.</param>
      /// <param name="AStore">Project symbol store; nil yields no findings (the
      /// rule cannot prove either side without it).</param>
      /// <param name="ALibStore">Platform library store, or nil. Without it the
      /// VCL half of an ancestry walk is invisible, so the rule reports FEWER
      /// findings -- never wrong ones.</param>
      /// <param name="AFileId">The file's id in AStore; 0 is tolerated, and
      /// silences 'enum-read-inside-with' (its evidence is this file's refs).</param>
      /// <returns>'with-hides-outer-symbol' and 'enum-read-inside-with'
      /// findings, each at most one per identifier per with-body, at the first
      /// use site; empty when nothing is provable.</returns>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <remarks>
      /// Never raises. Silence is the answer to every doubt -- see the
      /// implementation's own header for the four things that buy silence.
      /// 'enum-read-inside-with' needs BOTH halves: a same-named member on a
      /// with-target (classes with ancestry, and records by their own members)
      /// AND a ref at the exact identifier position whose symbol is an
      /// enum_value, or an open read with one visible enum value of the name. An enum read with no shadowing member is never reported,
      /// and a stale ref that no longer sits on that name is ignored.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas)</para>
      /// <para>Calls: AddMembersFrom, BareTypeName, CameWithXE2, CheckProc, ClassInReach, CollectDecls, Consider, ConsiderEnumRead, ContainsText, CopiesFreshValue (+47 more)</para>
      /// <para>Returns: nil; L; False; True; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Analysis.UnitNames.TUnitNames.Create"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.SurfaceOf"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.VisitProcs"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Classes.TStringList.Add"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckWithHiding(const AFile: string; const AStore: ISymbolStore;
        const ALibStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>;
      /// <summary>Rule 'enum-bare-read-scoped' (X4, retargeted 2026-10-26 after
      /// E14): a BARE read (ref kind 'read', no receiver) whose name is the name
      /// of a value of an enum declared under SCOPEDENUMS ON that is VISIBLE
      /// from the site -- declared in this file or in a unit this file names in
      /// a uses clause. The compiler admits only TEnum.Value there.</summary>
      /// <param name="AFile">Path reported on each finding; not read.</param>
      /// <param name="AStore">Project symbol store; nil yields no findings.</param>
      /// <param name="AFileId">The file's id in AStore; 0 or less yields no
      /// findings (the evidence is this file's refs).</param>
      /// <returns>Per such ref, anchored at the ref: a 'warning' when the index
      /// bound the name to ANOTHER symbol (const, var, field or property of the
      /// class or an ancestor, local) AND the types say the enum may have been
      /// meant: that symbol is OF the enum type, or the site's target is (the
      /// LHS of :=, the other operand of =, &lt;&gt; or in). The message names the
      /// symbol and the TEnum.Value that may have been meant. A 'hint' when the ref is unbound (or, on an index parsed
      /// before E14, bound to the scoped value itself): the bare spelling is
      /// E2003, write TEnum.Value -- only when no other symbol in AStore carries
      /// the name. Empty when there is none.</returns>
      /// <remarks>
      /// Not a finding: a qualified read ('member-access' ref), a
      /// value of a non-scoped enum, a scoped enum in a unit the file does not
      /// use, a const declared as an alias of the scoped value (`X = TEnum.X`,
      /// the Vcl.Dialogs idiom), a site in an inactive branch (no ref), a bound
      /// name whose types do not match the enum, a bound name whose site target
      /// the index cannot type (an argument, an expression operand, a statement
      /// split over lines -- no guessing), an unbound ref whose name another
      /// symbol carries (the resolver declined for its own reason, e.g. an
      /// untypable with target). Reads AFile's text for the site's operator.
      /// Measured 2026-10-26 on a 12-unit VCL/FMX library slice: 0 findings;
      /// of 613 bound sites 571 untypable, 42 typed as something else.
      /// Reads the extractor fact symbols.directives = 'scopedenums' on the
      /// enum type, so an index built before that fact is silent. Looks only
      /// in AStore: a scoped enum known only to the library index is not seen.
      /// Does not catch store errors.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: BareInReach, ContainsText, Copy, Default, DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Core.Model.TSymbolKindHelper.ToText, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.AtTypeUse, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.AtUnitHead (+30 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Complexity: 25 (cyclomatic, outer body), 298 lines (full implementation)</para>
      /// <para>Catches: EEncodingError (swallowed); EInOutError (swallowed)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
      /// <seealso cref="DRagLint.Core.Model.TSymbolKindHelper.ToText"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.AtTypeUse"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckEnumBareReadScoped(const AFile: string; const AStore: ISymbolStore;
        AFileId: Int64): TArray<TLintFinding>;
      /// <summary>Opens a run memo for CheckEnumBareReadScoped's store reads (the symbols that carry a
      /// name, and the enum type of a value), so a lint-all asks the store once per name instead of
      /// once per name per file.</summary>
      /// <remarks>
      /// v170b LINTPERF: those reads were 44 s of the drag-lint self lint-all. The memo binds to
      /// the first store CheckEnumBareReadScoped sees after this call; a call with any other store reads
      /// that store directly. Open it only while the index cannot change (one lint-all run) and close it
      /// with EndRunMemo. A second call clears the memo. Not thread-safe.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.BeginLintMemory (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: DRagLint.Diagnostics.AstChecks.TAstChecker.EndRunMemo, System.Generics.Collections.TDictionary.Create/0</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.EndRunMemo"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.Check"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure BeginRunMemo;
      /// <summary>Closes and frees the memo BeginRunMemo opened; CheckEnumBareReadScoped reads the store
      /// directly again. Safe to call when no memo is open.</summary>
      /// <remarks>
      /// Not thread-safe.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.EndLintMemory (DRagLint.CLI.LintRun.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.BeginRunMemo (DRagLint.Diagnostics.AstChecks.pas)</para>
      /// <para>Calls: System.SysUtils.FreeAndNil</para>
      /// <seealso cref="System.SysUtils.FreeAndNil"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.Check"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure EndRunMemo;
      /// <summary>mutable-global-variable: one finding per name declared in an interface-section `var`
      /// block or a public / protected `class var` block. Not reported: locals, the implementation section
      /// and a program / library file (unit-private), `threadvar` blocks, class-body `var` blocks (fields),
      /// private class vars, the IDE form variable of a form unit, and a variable whose every indexed
      /// write sits in the initialization section. A variable whose every indexed write (outside the
      /// initialization / finalization sections) sits in ONE routine -- the lazy-singleton accessor -- is
      /// reported as a hint naming that routine (1.68, owner ruling OQ10 on FP151-3).</summary>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore = nil</param>
      /// <param name="AFileId"><!-- drag-lint:auto type -->Int64 = 0</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed: nil;
      /// Findings.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: ChangeFileExt, Copy, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.CheckGlobalVarDecls, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, EnclosingIsSection, FileExists, Format, Integer, IsDfmFormVariable (+15 more)</para>
      /// <para>Pure</para>
      /// <para>Catches: EInOutError (swallowed)</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.CheckGlobalVarDecls"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckMutableGlobalVars(const AFile: string; const AStore: ISymbolStore = nil; AFileId: Int64 = 0): TArray<TLintFinding>;
      /// <summary>Flags a value-returning FUNCTION that also mutates observable state
      /// (a Command-Query Separation violation, Fowler): a query that is also a command.
      /// The conservative mutation predicate is a write to a class FIELD -- either an
      /// explicit 'Self.X := ...' or a bare 'FXxx := ...' whose target is an F-prefixed
      /// identifier NOT declared as a local/parameter of that function (the project's
      /// FMyField convention). Only functions with a return type are considered, which
      /// naturally excludes constructors, destructors and setter procedures.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per offending function, at its header.</returns>
      /// <remarks>
      /// OFF by default (inherently noisy -- getters that lazily cache, fluent
      /// mutators). Fires at most once per function. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: BodyMutatesField, CharInSet, CollectRoutineLocals, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSeparateQueryFromModifier.VisitProcs, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Integer, IsBooleanVerbCommand, IsFirstUseWrite, IsFunction (+15 more)</para>
      /// <para>Returns: Hit; nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSeparateQueryFromModifier.VisitProcs"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckSeparateQueryFromModifier(const AFile: string): TArray<TLintFinding>;
      /// <summary>Flags WinExec/ShellExecute/CreateProcess called with a non-literal
      /// command/executable argument -- a runtime-built command path is a command-injection
      /// risk (CWE-78).</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per launcher call whose command argument is not a string literal.</returns>
      /// <remarks>
      /// Severity error. Per-callee command-arg index: WinExec=0, ShellExecute=2,
      /// CreateProcess=1. (2.5 FPFIX25-1) A nil ShellExecute verb counts as the plain default verb, like a literal
      /// 'open'; runtime lpParameters or an interpreter lpFile still report. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: ArgIsFixedSchemeUri, CharInSet, CmdArgIndex, CollectAssignments, Copy, DeclaresLocal, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckShellExec.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, ExtractFileName (+24 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckShellExec.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckShellExec(const AFile: string): TArray<TLintFinding>;
      /// <summary>Flags a file API (AssignFile/FileOpen/CreateFile/TFile.Open) whose path
      /// argument is a string concatenation -- a user-controlled segment can escape the
      /// intended directory (path traversal, CWE-22).</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per call whose path argument is a binary '+' expression.</returns>
      /// <remarks>
      /// Severity warning. Path-arg index: AssignFile=1, FileOpen/CreateFile=0,
      /// TFile.Open=0. (2.5 FPFIX25-1) A concatenation whose leftmost operand is a string literal starting with
      /// an SQL verb (SELECT / WITH / INSERT / UPDATE / DELETE / MERGE / EXEC[UTE]) is SQL text handed to a
      /// dataset Open, not a path, and is not reported. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: CanLeaveFolder, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckPathTraversal.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Integer, IsSqlText, NodeStr, PathArgIndex, SameText, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSTree.RootNode</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckPathTraversal.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckPathTraversal(const AFile: string): TArray<TLintFinding>;
      /// <summary>Flags a hardcoded path PORTION -- partial or complete -- that reaches a
      /// filesystem, stream, ini-file or dataset-location sink. The bare file name and
      /// extension may be constants; the path to them may not.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore = nil</param>
      /// <returns>One finding per string literal that carries a path portion AND is shown,
      /// by a bounded backward walk, to reach a sink operand. Empty when the file does not
      /// parse.</returns>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <exception cref="">None -- a parse failure returns nil rather than raising.</exception>
      /// <remarks>
      /// Severity info; rule id <c>hardcoded-absolute-path</c>. Stage 1 of
      /// docs\INBOX-b7-path-literal-reverse-taint-plan.md: sink-anchored reverse taint,
      /// intra-routine, pure AST, no DB. From each sink's path operand the walk goes back at
      /// most 4 steps through single-assignment locals, '+' concatenations, PChar casts and
      /// path combinators (TPath.Combine, IncludeTrailingPathDelimiter, ExpandFileName,
      /// ExtractFilePath, Format).
      /// SILENCE IS THE SAFE FAILURE DIRECTION and is INVERTED from CheckShellExec: a name
      /// assigned zero or more than once, an unmodelled call, or an exceeded depth yields NO
      /// finding, because this rule over-reports rather than under-reports. Interprocedural
      /// follow-through is Stage 2 and is not implemented.
      /// Supersedes the retired rules\hardcoded-absolute-path.scm outright -- the built-in
      /// owns the id unconditionally, so there is no dual implementation to drift.
      /// (2.5 FPFIX25-1) In a test unit (DUnitX fixture attribute or a DUnitX / DUnit framework uses entry) the
      /// no-sink review tier is skipped: those literals are fixture values; the sink tier still reports.
      /// Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: AsksByExtension, BareInReach, BodyTaints, BuildMap, CalleeBody, CalleeRhsTaints, CalleeTaints, CharInSet, Classify, CollectAssignments (+39 more)</para>
      /// <para>Returns: if not Found.IsNull then Found; FoundAny; nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.ReportOrphanLiterals"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckHardcodedPath(const AFile: string; const AStore: ISymbolStore = nil): TArray<TLintFinding>;
      /// <summary>Flags a for/while/repeat loop whose body's first statement is an
      /// unconditional Exit, Break, or raise -- the loop can never reach a second
      /// iteration.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per loop whose first body statement is Exit/Break/raise.</returns>
      /// <remarks>
      /// Severity warning. Only the direct first statement is inspected, so an
      /// Exit nested in an if is not flagged. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckLoopAtMostOnce.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, FirstStmtInner, HasContinue, Integer, IsAtMostOnceExit, LastLeavingStmt, NodeStr, SameText, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSTree.RootNode</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckLoopAtMostOnce.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckLoopAtMostOnce(const AFile: string): TArray<TLintFinding>;
      /// <summary>Checks a Format('literal', [literals]) call for two faults: the conversion
      /// specifier count not matching the argument count (format-argument-count), and a literal
      /// argument whose type is incompatible with its specifier family (format-specifier-type-mismatch).</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <param name="AStore">The index that knows the types of names; nil checks the literal and the plain declarations only.</param>
      /// <returns>Findings tagged 'format-argument-count' and/or 'format-specifier-type-mismatch'.</returns>
      /// <remarks>
      /// Severity error. Requires a literalString format + exprBrackets argument array;
      /// skips silently otherwise. A name is type-checked when the language server gave its type, or when it is a parameter
      /// or local variable declared with a plain number or string type; a field or a function result needs the language server.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: BadSpec, CharInSet, CheckSpecValid, Copy, DeclaredHere, DeclaredTypeAt, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall.Visit, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall.WalkSpec, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (+14 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall.WalkSpec"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckFormatCall(const AFile: string; const AStore: ISymbolStore = nil): TArray<TLintFinding>;
      /// <summary>Flags a try..except whose handler neither re-raises nor logs nor calls
      /// Application.HandleException/ShowException nor assigns Result/a var/out parameter --
      /// the exception is silently swallowed.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per swallowing except clause, pinned to the 'except' keyword.</returns>
      /// <remarks>
      /// Severity warning. A handler counts as handling if it contains a raise, an
      /// identifier/call whose text contains handleexception/showexception/log/report, a CALL
      /// whose text carries the exception's own .Message or .ClassName (a sink may be named
      /// anything, but an exception cannot be reported without being touched), OR an
      /// assignment to the enclosing routine's Result (function only) or one of its var/out
      /// parameters (Task 9c) -- the standard Delphi TryXxx idiom that converts a caught
      /// exception into a status the caller must inspect. A plain local counts only when the
      /// SAME routine reads it after the try ends (1.20.6 owner ruling: the routine then acts on
      /// the capture); a read only before the try, only inside another try's except part, or
      /// only in a nested routine or anonymous method does not count. "Local" means declared by
      /// that routine itself (var section, inline var, or a value parameter); a field, a global
      /// or anything reached through Self never counts. "After the try" is TEXTUAL: a read
      /// earlier in a loop that contains the try does not count. A local that is never read
      /// afterwards still communicates nothing and stays flagged (see
      /// tests/lint/try-except-swallowed.pas's LocalOnly and CaptureThenCheck cases) -- which is
      /// why the .Message/.ClassName test is restricted to a call and not an assignment.
      /// try-finally is ignored. Pure AST; no DB. Never raises.
      /// 1.68 (ORM3S-16): a captured local read inside an anonymous method after the try counts as acted on
      /// (unless the lambda declares its own variable of that name); an EMPTY handler around nothing but
      /// best-effort teardown (Close / Free / FreeAndNil / := nil / := False) is reported as a hint, not a warning.
      /// 2.1 N10: `FreeAndNil(Result)` or `FreeAndNil(<var/out parameter>)` counts as the Result/parameter
      /// assignment above (the caller receives nil); an `on [E:] X do;` clause with no statement runs no
      /// code, so with an explanatory comment it is the documented deliberate swallow and is not reported.
      /// 2.11: a call of a routine of the program whose name ends in Error or Dlg, the text of GetExceptMessage, and
      /// Check / Fail of a unit test count as reporting.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: AddDeclaredNames, AddValueArgs, CollectAssignedNames, CollectAssignLhsTexts, CollectHandlingAssignTargets, CollectOwnLocals, Copy, Default, Delete, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3 (+37 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckSwallowedExcept(const AFile: string): TArray<TLintFinding>;
      /// <summary>Flags a dataset opened (X.Open or X.Active := True) in a routine with no
      /// matching X.Close / X.Active := False in a finally block -- leaks a server cursor
      /// on an exception path.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <param name="AStore">Optional project index. With a ref_types table (index fact F1) an `X.Open` whose receiver has a known static type with no TDataSet in its whole ancestry is not reported; nil, no table, no row or an unfollowable ancestry keep the finding.</param>
      /// <param name="AFileId">The unit's id in AStore; 0 skips the fact.</param>
      /// <param name="ALibStore"><!-- drag-lint:auto type -->const ISymbolStore = nil</param>
      /// <returns>One finding per opened-but-not-finally-closed dataset variable.</returns>
      /// <remarks>
      /// Severity warning. Per-routine flow analysis (mirrors CheckUnprotectedFree).
      /// (2.5 FPFIX25-1) Not reported: a function's own Result opened (the caller owns the open dataset), and a
      /// receiver whose type declared in the file ends in Connection / Database / Session (no cursor).
      /// Pure AST, plus the optional F1 receiver type. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: ClosesOnBothWays, CollectInlineLocals, CollectLocalTypes, ContainsStr, ContainsText, Copy, DeclaredNoDataset, DeclNames, Default, DotMethod (+39 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.CollectMemberTypes"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.CollectPlainActiveTypes"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.VisitProcs"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckDatasetOpen(const AFile: string; const AStore: ISymbolStore = nil; AFileId: Int64 = 0; const ALibStore: ISymbolStore = nil): TArray<TLintFinding>;
      /// <summary>Flags a critical section acquired (X.Enter or X.Acquire) in a routine with
      /// no matching X.Leave / X.Release in a finally block -- a lock leaked on an exception
      /// path deadlocks.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <param name="AStore">Optional symbol store; nil = no type facts.</param>
      /// <param name="AFileId">File id within AStore (ignored when AStore is nil).</param>
      /// <param name="ALibStore">Optional platform-library store for the ancestry walk.</param>
      /// <returns>One finding per acquired-but-not-finally-released lock variable.</returns>
      /// <remarks>
      /// Severity error. Per-routine flow analysis (mirrors CheckDatasetOpen).
      /// An Enter/Acquire counts only on a lock: by the receiver's static type when the store has one (a known lock class, a descendant or an alias of one), else by the
      /// type the routine or the unit declares for it, which must be a known lock. A receiver nothing is known about is not reported. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: AddDeclaredTypes, Copy, Default, DotMethod, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection.VisitProcs, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.RefTypeRules.TExprTypeReader.Create, Format, InReach, Integer (+19 more)</para>
      /// <para>Returns: Search(PF.Tree.RootNode); nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection.VisitProcs"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="DRagLint.Lint.RefTypeRules.TExprTypeReader.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckCriticalSection(const AFile: string; const AStore: ISymbolStore = nil; AFileId: Int64 = 0; const ALibStore: ISymbolStore = nil): TArray<TLintFinding>;
      /// <summary>Flags a routine with more than 5 Exit statements -- hard to reason about
      /// control flow; consolidate exits or use guard clauses consistently.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per routine exceeding the Exit-count threshold, at its header.</returns>
      /// <remarks>
      /// Severity info. Threshold = 5 (const). Pure AST; no DB. Never raises.
      /// </remarks>
      /// <summary>Flags a destructive act gated on a file-existence check.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per gated destructive call.</returns>
      /// <remarks>
      /// FileExists/TFile.Exists answer False for ANY failure to stat, so
      /// gating a truncate or a delete on one turns a transient fault into silent data
      /// loss that still returns success. See INBOX-stat-gated-destructive-acts.
      /// (2.5 FPFIX25-1) Not reported: `if Exists then Append(T) else Rewrite(T)` on the same file variable (the
      /// log create-when-missing idiom), and a gated DeleteFile / TFile.Delete in a test unit (scratch cleanup).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: ArgsText, CalleeText, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckStatGatedDestructive.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Emit, FindCall, Format, HasAppendOf, Integer (+12 more)</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckStatGatedDestructive.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckStatGatedDestructive(const AFile: string): TArray<TLintFinding>;
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed:
      /// CheckTooManyExitPoints(AFile, 5).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints/2</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.Check"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckTooManyExitPoints(const AFile: string): TArray<TLintFinding>; overload;
      /// <summary>Flags routines exceeding AMaxExits Exit statements (configurable threshold).</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <param name="AMaxExits">Maximum allowed Exit statements before flagging (inclusive).</param>
      /// <returns>One finding per routine exceeding the threshold, at its header.</returns>
      /// <remarks>
      /// Severity info. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Support.RoutineMetricFindings (DRagLint.CLI.Support.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints/1 (DRagLint.Diagnostics.AstChecks.pas)</para>
      /// <para>Calls: CountExits, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Format, Integer, NodeStr, SameText, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSTree.RootNode</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckTooManyExitPoints(const AFile: string; AMaxExits: Integer): TArray<TLintFinding>; overload;
      /// <summary>Flags a routine whose cyclomatic complexity exceeds 15. Decision points:
      /// if/ifElse/while/for/repeat, each case branch, and each and/or operator; base 1.</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One finding per routine over the complexity threshold, at its header.</returns>
      /// <remarks>
      /// Severity info. Threshold = 15 (const). Node kinds: kAnd/kOr/caseCase verified
      /// against the grammar. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity/2</para>
      /// <para>Returns: CheckCyclomaticComplexity(AFile, 15)</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.Check"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckCyclomaticComplexity(const AFile: string): TArray<TLintFinding>; overload;
      /// <summary>Flags routines exceeding AMaxComplexity cyclomatic complexity (configurable threshold).</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <param name="AMaxComplexity">Maximum allowed complexity before flagging (inclusive).</param>
      /// <returns>One finding per routine over the threshold, at its header.</returns>
      /// <remarks>
      /// 2.18: the one-statement arms of one case, or of one if / else if chain, are a group: against the threshold it is one
      /// decision, not one per arm. One statement is at most one call, assignment or jump without a decision of its own. The first number of the
      /// message and CyclomaticOf still count every arm; the message names the other number when it differs.
      /// Severity info. Pure AST; no DB. Never raises.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Support.RoutineMetricFindings (DRagLint.CLI.Support.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity/1 (DRagLint.Diagnostics.AstChecks.pas)</para>
      /// <para>Calls: CyclomaticOf, CyclomaticGroupedArms, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Format, Integer, NodeStr, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSTree.RootNode</para>
      /// <para>Returns: nil; Findings.ToArray</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckCyclomaticComplexity(const AFile: string; AMaxComplexity: Integer): TArray<TLintFinding>; overload;
      /// <summary>v(ADP2 T3): the McCabe cyclomatic complexity of one routine body --
      /// 1 + the count of decision-point nodes (if/ifElse/while/for/foreach/repeat/kAnd/kOr/
      /// caseCase) anywhere under ABody, not recursing into a nested defProc (a
      /// local routine is counted separately, on its own). Extracted from
      /// CheckCyclomaticComplexity so the cyclomatic-complexity LINT RULE and the
      /// Auto-Document 'Complexity:' fact (DRagLint.Doc.SymbolFacts) share the exact
      /// same formula and can never diverge on what one routine's complexity is.</summary>
      /// <param name="ABody">A routine's body node (defProc.ChildByField('body')).
      /// A null node (no body) yields 1 (base complexity, zero decisions).</param>
      /// <returns>The routine's cyclomatic complexity, always &gt;= 1.</returns>
      /// <remarks>
      /// Pure AST; no DB; never raises. Node kinds verified against the
      /// grammar by CheckCyclomaticComplexity's own tests (tests\lint\cyclomatic-
      /// complexity.pas/.expected).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity.Visit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze (DRagLint.Doc.SymbolFacts.pas)</para>
      /// <para>Calls: DRagLint.Diagnostics.AstChecks.CyclomaticCountDecisions</para>
      /// <para>Returns: 1 + CyclomaticCountDecisions(ABody)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.CyclomaticCountDecisions"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.Check"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CyclomaticOf(const ABody: TTSNode): Integer;
      /// <summary>v0.75 (#6): flags routines whose SonarSource-style cognitive complexity exceeds
      /// the threshold -- each control-flow structure adds 1 + its nesting depth, each and/or/xor
      /// adds 1. Rewards flat code, penalises deep nesting (unlike flat cyclomatic count).</summary>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed:
      /// CheckCognitiveComplexity(AFile, 25).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity/2</para>
      /// <para>Overload 1 of 2</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BeginRunMemo"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.Check"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckCognitiveComplexity(const AFile: string): TArray<TLintFinding>; overload;
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AMaxScore"><!-- drag-lint:auto type -->Integer</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed: nil;
      /// Findings.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Support.RoutineMetricFindings (DRagLint.CLI.Support.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity/1 (DRagLint.Diagnostics.AstChecks.pas)</para>
      /// <para>Calls: Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity.Visit, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Format, Integer, MatchStr, Score, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSTree.RootNode</para>
      /// <para>Overload 2 of 2</para>
      /// <para>Pure</para>
      /// <para>Directives: overload</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity.Visit"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckCognitiveComplexity(const AFile: string; AMaxScore: Integer): TArray<TLintFinding>; overload;
      /// <summary>Flags a constructor that calls a virtual/dynamic/override method declared in
      /// its OWN class -- the VMT is live before the body runs, so the call dispatches to a
      /// descendant override whose fields are not yet initialised (AV or corrupt state).</summary>
      /// <param name="AFile">Path to the .pas source file to analyse.</param>
      /// <returns>One 'virtual-method-in-constructor' finding per offending call site.</returns>
      /// <remarks>Severity warning. Same-file, same-class only: the virtual-method set is gathered
      /// from each class's own declaration in this file (procAttribute kVirtual/kDynamic/kOverride);
      /// inherited (static ancestor) calls and methods inherited unchanged from a base class are not
      /// flagged. Cross-unit ancestry needs a type resolver (future). Pure AST; no DB. Never raises.</remarks>
      // v12 (M1): when AStore is present, the virtual-method set is augmented with
      // inherited virtuals from cross-unit ancestors (GetVirtualMethodsIncludingAncestors);
      // nil keeps the same-file/same-class behavior.
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore = nil</param>
      /// <param name="AFileId"><!-- drag-lint:auto type -->Int64 = 0</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed: nil;
      /// Findings.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas)</para>
      /// <para>Calls: AddFromStore, AddNamedFromStore, CollectClassMethods, CollectNames, DeclaredTypeText, Default, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.CheckCtors, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.CollectClasses, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DropOwnNames (+21 more)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.CheckCtors"/>
      /// <seealso cref="DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.CollectClasses"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CheckVirtualInConstructor(const AFile: string; const AStore: ISymbolStore = nil; AFileId: Int64 = 0): TArray<TLintFinding>;
  end;

/// <summary>2.3 CQSMEMO23: does a routine change only its own lazy MEMO state? True when every assignment whose
/// target is not a local, a parameter, Result or the routine's own name is a memo write, and the routine's answer
/// (a Result / own-name assignment or an Exit value) reads at least one of the written roots. A memo write sits
/// under a guard that names its root -- an enclosing if / if-else condition, or an earlier top-of-body
/// <c>if C then Exit..</c> whose condition or exit value names it -- and its right-hand side does not read that
/// root (a guarded counter is no memo). True as well for a body with no such assignment at all.</summary>
/// <param name="ADefProc">The routine's defProc node; a null node answers False.</param>
/// <param name="ASrc">The UTF-8 source the tree was parsed from.</param>
/// <returns>False on any other write: an unguarded or self-reading one, an in-place writer built-in (Inc, Dec,
/// Include, Exclude, FillChar, Move, SetLength, FreeAndNil, Delete, Insert, Str) on a non-local, a <c>with</c>
/// statement (its targets cannot be rooted), or a string literal holding SQL that writes (INSERT, UPDATE, DELETE,
/// MERGE, REPLACE, UPSERT, CREATE, DROP, ALTER, EXECUTE, TRUNCATE, GRANT).</returns>
/// <remarks>Syntax only; callees are the caller's business. Nested routines are their own scope and skipped.
/// 2.4 CQSTAIL24: a keyed CACHE insert is a memo write as well -- <c>F.Add / F.AddOrSetValue / F.TryAdd(Key, ..)</c>
/// on a bare non-local root F (<c>F</c> or <c>Self.F</c>), whose arguments do not read F, under a probe of F for the
/// SAME key text with the insert on the key-absent side: an earlier top-of-body <c>if F.TryGetValue(Key, ..) then
/// Exit..</c> / <c>if F.ContainsKey(Key) then Exit..</c>, or an enclosing if / if-else whose whole condition is the
/// probe or <c>not</c> the probe -- or a build-once fill: the insert follows an <c>F:= ..Create..</c> under the same
/// guard naming F (<c>if F = nil then begin F:= T.Create; F.Add(..)</c>, or both after a top-of-body
/// <c>if F &lt;&gt; nil then Exit</c>). A probe <c>F.TryGetValue(Key, Result)</c> counts as the answer reading F. False on
/// an insert that misses any of that, on one into a deeper member (<c>F.G.Add</c>), and on a TryGetValue on a
/// non-local whose out argument is a non-local (it writes that field). False as well on a container mutator member
/// (Clear, Remove, Delete, Extract, Insert, Sort, Free, Push, Pop, AddRange, Assign, ...) called on a non-local: its
/// callee may store no effect (a library routine in a DB without the library). Never raises.</remarks>
function RoutineWritesOnlyMemo(const ADefProc: TTSNode; const ASrc: TBytes): Boolean;

/// <summary>2.3 CQSMEMO23: <see cref="RoutineWritesOnlyMemo"/> for the routine whose implementation header starts
/// on AImplLine of AFile, through the shared parse cache.</summary>
/// <param name="AFile">The unit's path.</param>
/// <param name="AImplLine">1-based line of the implementation header (TSymbol.ImplStartLine).</param>
/// <returns>False when the file does not parse or no routine starts on that line.</returns>
/// <remarks>Never raises.</remarks>
function RoutineAtWritesOnlyMemo(const AFile: string; AImplLine: Integer): Boolean; overload;

/// <summary>2.4 CQSTAIL24: <see cref="RoutineAtWritesOnlyMemo"/> that also names the routine's accepted keyed CACHE
/// roots, so a caller following call edges can leave the cache's own Add / AddOrSetValue / TryAdd / TryGetValue /
/// ContainsKey out: their effect on that field IS the memo write just proven.</summary>
/// <param name="AFile">The unit's path.</param>
/// <param name="AImplLine">1-based line of the implementation header (TSymbol.ImplStartLine).</param>
/// <param name="ACacheRoots">Out: the lowercased bare roots (`fcache`) of every accepted cache insert; empty when
/// the answer is False or the routine inserts into no cache.</param>
/// <returns>As the two-argument overload.</returns>
/// <remarks>Never raises.</remarks>
function RoutineAtWritesOnlyMemo(const AFile: string; AImplLine: Integer;
  out ACacheRoots: TArray<string>): Boolean; overload;

implementation

uses
  DRagLint.Analysis.Cfg,
  System.StrUtils, { ContainsText -- visibility test in CheckWithHiding }
  DRagLint.Core.NameRegEx,
  System.Types, { TPoint }
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.RuleFiles, { RuleDataFile }
  DRagLint.Lint.QueryRules, { DeclaredTypeAt }  // dl:ok circular-uses@74fa -- REVIEWED 2026-12-25: existing unit cycle through TypedRules2, broken by implementation-only coupling
  DRagLint.V220.TypedRules2, { 2.2 LSPS5: DelphiLSP types for operands, Format arguments and Free receivers the index cannot type }
  DRagLint.V220.TypeOnlyFacts, { 2.2 LSPS4: DelphiLSP types for with-targets the index cannot type }
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Core.TextBlocks,
  DRagLint.Core.CodeTokens, { SpellingIn }
  DRagLint.Diagnostics.TextOrigin, { FPFIX26-6: string comparisons that are exact by construction }
  DRagLint.Diagnostics.FreedUse, { 2.7 RULEFIX27: use-after-free }
  DRagLint.Diagnostics.ClassTests,
  DRagLint.Diagnostics.LeakProof, { TKnownClasses }
  DRagLint.Analysis.UnitNames, { 2.7 RULEFIX27: with-hides-outer-symbol }
  System.Math,
  System.Generics.Defaults,
  DRagLint.Lint.DirectiveNames,
  DRagLint.Lint.InReach,
  DRagLint.V312.HeldInterfaces, { 2.12: what a field of a type holds, for interface-reference-cycle }
  DRagLint.Lint.OutArgument,
  DRagLint.Lint.QueryShapes, { HidesNoError }
  DRagLint.Lint.RuleGuard,
  DRagLint.Lint.RefTypeRules; { RefStaticTypeAt: index fact F1 for redundant-cast and unsafe-typecast-without-is }

const
  { Recorded in the per-file TypeMap when a name is declared with two DIFFERENT
    types in the same file -- two routines each declaring `W`, say. The map is
    flat and file-scoped (the class comment on CheckTypeAware admits as much:
    "no scope resolution, so rare same-name shadowing may mis-type"), so without
    this the LAST declaration visited silently decided the type for every use in
    the file, including uses inside the other routine.

    Measured: YADF.Layout.pas declares `W: string` (:1076) and
    `W: TArray<string>` (:2357). length-zero-compare typed the array one as a
    string and advised `W = ''` for a dynamic array -- wrong advice, and it fired
    in all three YADF projects because the unit is shared.

    The value is chosen so no CatOf / IsStringType / IsFloatType /
    IsInterfaceType / IsPointerType predicate can match it, so EVERY type-aware
    rule declines at once rather than each needing its own guard. Two
    declarations of the same type are not a conflict. Absence over wrong. }
  AMBIGUOUS_DECL_TYPE = '<ambiguous-decl>';

{ The UTF-8 source text a node spans; '' for a null node or an out-of-range span. }
function SrcText(const N: TTSNode; const ASrc: TBytes): string;
var
  S, E, L: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  L:= E - S;
  if (L <= 0) or (S < 0) or (E > Length(ASrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASrc, S, L);
end;

{ Collect declared name (lowercased) -> type text for vars, params and fields
  into ATypeMap: a FLAT, file-scoped map. Shared by CheckTypeAware and
  DropNonStringConcat so both read a type the same way.

  TWO ROUTINES MAY EACH DECLARE THE SAME NAME. A plain AddOrSetValue would let
  whichever declaration is visited last decide the type for every use in the
  file -- including uses inside the OTHER routine. Measured: YADF.Layout.pas
  declares `W: string` at :1076 and `W: TArray<string>` at :2357;
  length-zero-compare resolved the array one to `string` and told the author to
  write `W = ''` for a dynamic array. So a name whose declarations DISAGREE is
  recorded as AMBIGUOUS_DECL_TYPE, which no type predicate matches, and every
  type-aware rule fails safe on it. Two declarations of the SAME type are not a
  conflict. Absence over wrong.

  AIncludeInline adds the inline forms `var X: T;` (varDef) and
  `var X: T := v;` (varAssignDef), which share declVar's layout (name
  identifiers, then a type: field).

  INLINE VARIABLES ARE DECLARATIONS TOO (Gitea drag-lint#5). Without them an
  inline JP in one routine silently took the type of a JP declared in ANOTHER
  routine of the file: DRagLint.CLI.pas got four "Redundant cast: JP is already
  of type TJSONObject" on `for var JP in ...` / `var JP := ...`, and
  `--fix --apply` would have deleted casts the compiler needs. An inline variable
  with NO written type (`for var X in`, `var X := e`) records the ambiguity
  sentinel: its type is not known here, so every rule reading the map fails safe
  on that name -- the rule the conflicting-declaration case already follows.
  BOTH callers pass True (the merge with upstream, 2026-10-15, widened
  CheckTypeAware too: its rules are the ones that mis-typed JP). }
procedure CollectDeclTypes(const N: TTSNode; const ASrc: TBytes; ATypeMap: TDictionary<string, string>; AIncludeInline: Boolean);
var
  I, J     : Integer;
  TypeNode : TTSNode;
  NameId   : TTSNode;
  TypeStart: Integer;
  TTxt     : string ;
  LowName  : string ;
  Prior    : string ;
  IsSection: Boolean;
  IsInline : Boolean;
begin
  if N.IsNull then Exit;
  IsSection:= (N.NodeType = 'declVar') or (N.NodeType = 'declArg') or (N.NodeType = 'declField');
  IsInline := AIncludeInline and ((N.NodeType = 'varDef') or (N.NodeType = 'varAssignDef'));
  if IsSection or IsInline then
  begin
    TypeNode:= N.ChildByField('type');
    if TypeNode.IsNull and IsInline then
      for J:= 0 to N.NamedChildCount - 1 do
        if N.NamedChild(J).NodeType = 'type' then
        begin
          TypeNode:= N.NamedChild(J);
          Break;
        end;
    if TypeNode.IsNull and IsInline then
    begin
      { `for var X in` / `var X := e`: declared, type not written -- unknown. }
      for J:= 0 to N.NamedChildCount - 1 do
        if N.NamedChild(J).NodeType = 'identifier' then
        begin
          LowName:= LowerCase(SrcText(N.NamedChild(J), ASrc));
          ATypeMap.AddOrSetValue(LowName, AMBIGUOUS_DECL_TYPE);
          Break;
        end;
    end
    else if TypeNode.IsNull and (N.NodeType = 'declArg') then
    begin
      { 1.46 E-CAST: an untyped `var X` has no type; left out, X would inherit the file-wide type of a namesake. }
      for J:= 0 to N.NamedChildCount - 1 do
        if N.NamedChild(J).NodeType = 'identifier' then
          ATypeMap.AddOrSetValue(LowerCase(SrcText(N.NamedChild(J), ASrc)), AMBIGUOUS_DECL_TYPE);
    end
    else if not TypeNode.IsNull then
    begin
      TTxt:= Trim(SrcText(TypeNode, ASrc));
      TypeStart:= Integer(TypeNode.StartByte);
      for J:= 0 to N.NamedChildCount - 1 do
      begin
        NameId:= N.NamedChild(J);
        if (NameId.NodeType = 'identifier') and (Integer(NameId.StartByte) < TypeStart) then
        begin
          LowName:= LowerCase(SrcText(NameId, ASrc));
          if ATypeMap.TryGetValue(LowName, Prior) and (not SameText(Prior, TTxt)) then
            ATypeMap.AddOrSetValue(LowName, AMBIGUOUS_DECL_TYPE)
          else
            ATypeMap.AddOrSetValue(LowName, TTxt);
        end;
      end;
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do CollectDeclTypes(N.NamedChild(I), ASrc, ATypeMap, AIncludeInline);
end;

var
  GKeywordSet: TDictionary<string, Boolean> = nil;

procedure BuildKeywordSet;
var
  KW: TStringList;
begin
  GKeywordSet:= TDictionary<string, Boolean>.Create(256);
  KW:= TStringList.Create;
  try
    KW.CommaText:= 'and,array,as,asm,begin,case,class,const,' + 'constructor,destructor,dispinterface,div,do,downto,' + 'else,end,except,exports,file,finalization,finally,' +
    'for,function,goto,if,implementation,in,inherited,' + 'initialization,inline,interface,is,label,library,' + 'mod,nil,not,object,of,on,operator,or,out,' +
    'packed,procedure,program,property,protected,public,' + 'published,raise,record,reintroduce,repeat,resourcestring,' + 'set,shl,shr,string,then,threadvar,to,try,type,' +
    'unit,until,uses,var,while,with,xor,' + 'absolute,abstract,assembler,automated,cdecl,contains,' + 'default,deprecated,dynamic,experimental,export,external,' +
    'far,final,forward,helper,implements,index,message,' + 'name,near,nodefault,overload,override,package,pascal,' + 'platform,private,read,readonly,register,' +
    'requires,resident,result,safecall,sealed,self,static,' + 'stdcall,strict,stored,true,false,virtual,winapi,' + 'write,writeonly,integer,boolean,char,byte,' +
    'word,cardinal,int64,double,single,real';
    for var LItem in KW do GKeywordSet.AddOrSetValue(LItem, True);
  finally
    KW.Free;
  end; // try
end; // procedure

class function TAstChecker.IsKeyword(const AName: string): Boolean;
begin
  if GKeywordSet = nil then BuildKeywordSet;
  Result:= GKeywordSet.ContainsKey(System.SysUtils.LowerCase(AName));
end;

class function TAstChecker.LoadBuiltinAllowlist: TDictionary<string, Boolean>;
var
  AllowPath: string                      ;
  Lines    : TArray<string>              ;
  Line     : string                      ;
  D        : TDictionary<string, Boolean>;
begin
  D:= TDictionary<string, Boolean>.Create(256);
  AllowPath:= RuleDataFile('builtin-symbols.txt');
  if TFile.Exists(AllowPath) then
  begin
    Lines:= TSourceFile.ReadAllLines(AllowPath, TEncoding.ASCII);
    for Line in Lines do
    begin
      var Trimmed:= Trim(Line);
      if Trimmed <> '' then D.AddOrSetValue(Trimmed, True);
    end;
  end;
  Result:= D;
end;

{ Returns ASource with every character that sits inside a comment or a string
  literal replaced by a SPACE, keeping length and all line breaks -- so byte
  offsets and the line/column arithmetic downstream stay valid.

  CheckUndeclared regex-scans the raw file text for capitalised words. It lives in
  AstChecks and is wired in under `check-ast`, but it is not AST-based, and
  nothing stripped comments before the regex ran. So any capitalised 3+-character
  word in a comment that is not already an indexed symbol was reported as an
  undeclared identifier: `Fixture`, `This`, `MUST`, `FIELD`, `CallDefs`, and the
  three segments of `YADF.LineScan.ComputeBlockCommentLock` -- eight spurious
  findings from four comment blocks in one fixture. It specifically punishes
  well-commented code: the more explanatory prose, the more false findings.

  FOURTH instance in this tree of "a text scan cannot tell code from comment",
  after the dl:shared reader (which ships the original state machine and argues
  the point at length in DRagLint.Lint.SharedUnit's header), the dl:ok
  unused-marker walk, and the Calls:/raises body scans in DRagLint.Doc.Facts.
  String literals are masked too -- the note that reported this suspected they
  were affected but had not verified it; masking both costs nothing extra. }
function MaskCommentsAndStrings(const ASource: string): string;
var
  I, N       : Integer;
  InBrace    : Integer;
  InStarParen: Boolean;
  InLineCmt  : Boolean;
  InStr      : Boolean;

  procedure Blank(ACount: Integer);
  var K: Integer;
  begin
    for K := 0 to ACount - 1 do
      if (I + K <= N) and (Result[I + K] <> #10) and (Result[I + K] <> #13) then
        Result[I + K] := ' ';
  end;

begin
  Result     := ASource;
  N          := Length(Result);
  InBrace    := 0;
  InStarParen:= False;
  InLineCmt  := False;
  InStr      := False;
  I          := 1;
  while I <= N do
  begin
    if InLineCmt then
    begin
      if (Result[I] = #10) or (Result[I] = #13) then InLineCmt := False
      else Result[I] := ' ';
      Inc(I);
      Continue;
    end;
    if InBrace > 0 then
    begin
      { Brace comments in Object Pascal do NOT nest: the FIRST closing brace ends
        the comment, whatever appeared inside it. An earlier draft of this
        function incremented the depth on an inner opening brace, which would
        have kept the mask open past the real end and blanked live code -- and a
        comment that documents a compiler directive contains one routinely.
        Blanking live code here is a FALSE NEGATIVE: it hides genuine undeclared
        identifiers, which is the quiet direction and the harder one to notice. }
      if Result[I] = '}' then Dec(InBrace);
      Blank(1);
      Inc(I);
      Continue;
    end;
    if InStarParen then
    begin
      if (Result[I] = '*') and (I < N) and (Result[I + 1] = ')') then
      begin
        InStarParen := False;
        Blank(2);
        Inc(I, 2);
        Continue;
      end;
      Blank(1);
      Inc(I);
      Continue;
    end;
    if InStr then
    begin
      if Result[I] = '''' then InStr := False;
      Blank(1);
      Inc(I);
      Continue;
    end;
    { code }
    if Result[I] = '''' then begin InStr := True;
    Blank(1);
    Inc(I);
    Continue; end;
    if Result[I] = '{'  then begin Inc(InBrace);
    Blank(1);
    Inc(I);
    Continue; end;
    if (Result[I] = '(') and (I < N) and (Result[I + 1] = '*') then
    begin
      InStarParen := True;
      Blank(2);
      Inc(I, 2);
      Continue;
    end;
    if (Result[I] = '/') and (I < N) and (Result[I + 1] = '/') then
    begin
      InLineCmt := True;
      Blank(2);
      Inc(I, 2);
      Continue;
    end;
    Inc(I);
  end;
end;

{ The words that are parts of a dotted UNIT name: the segments of the `unit` / `program` / `library` / `package` name and of
  every name in a `uses` / `contains` / `requires` clause. `DRagLint` in `unit DRagLint.CLI.Common;` is a namespace, not an
  identifier, and no symbol is named by it alone, so the identifier scan below must not look it up. ASource is the text with
  comments and strings already masked. A plain identifier never joins this set: only dotted-name positions feed it. }
function UnitNameWords(const ASource: string): TDictionary<string, Boolean>;
const
  HEADER_PATTERN = '\b(?:unit|program|library|package)\s+([A-Za-z_][A-Za-z0-9_.]*)';
  CLAUSE_PATTERN = '\b(?:uses|contains|requires)\b([^;]*);';
  NAME_PATTERN = '[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)+';
begin
  Result:= TDictionary<string, Boolean>.Create;
  for var LHeader: TMatch in TRegEx.Matches(ASource, HEADER_PATTERN, [roIgnoreCase]) do
  begin
    for var LWord: string in LHeader.Groups[1].Value.Split(['.']) do
      Result.AddOrSetValue(LWord, True);
  end;
  var LNames: TRegEx:= TRegEx.Create(NAME_PATTERN);
  for var LClause: TMatch in TRegEx.Matches(ASource, CLAUSE_PATTERN, [roIgnoreCase]) do
  begin
    for var LName: TMatch in LNames.Matches(LClause.Groups[1].Value) do
    begin
      for var LWord: string in LName.Value.Split(['.']) do
        Result.AddOrSetValue(LWord, True);
    end;
  end;
end;

class function TAstChecker.CheckUndeclared(const AStore: ISymbolStore; const AFile: string): TArray<TLintFinding>;
var
  Source   : string                      ;
  Findings : TList<TLintFinding>         ;
  Seen     : TDictionary<string, Boolean>;
  Allowlist: TDictionary<string, Boolean>;
  UnitWords: TDictionary<string, Boolean>;
  Matches  : TMatchCollection            ;
  M        : TMatch                      ;
  Name     : string                      ;
  Syms     : TArray<TSymbol>             ;
  Finding  : TLintFinding                ;
  LineStart: Integer                     ;
  SrcBytes : TBytes                      ;
  PF       : TParsedFile                 ;
  I        : Integer                     ;
  LineNum  : Integer                     ;
  ColNum   : Integer                     ;
begin
  if AStore = nil then Exit(nil);
  var FileId: Int64:= AStore.FindFileIdByPath(AFile);
  PF:= TAstParseCache.Get(AFile);
  SrcBytes:= PF.Src;
  { Comments and string literals blanked to spaces -- same length, same line
    breaks, so the line/column arithmetic below is unaffected. Without this the
    regex reads prose as code; see MaskCommentsAndStrings. }
  Source:= MaskCommentsAndStrings(HideTextBlocks(TEncoding.UTF8.GetString(SrcBytes))); { 1.52 BK-COLS2: Src is UTF-8 -- decoding it as ANSI counted bytes }

  Findings:= TList<TLintFinding>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  Allowlist:= LoadBuiltinAllowlist;
  UnitWords:= UnitNameWords(Source);  { 2.4 CLIBUGS24-C: a dotted unit-name segment is a namespace, not an identifier }
  try
    Matches:= TRegEx.Matches(Source, '\b([A-Z][A-Za-z0-9_]{2,})\b');
    for M in Matches do
    begin
      Name:= M.Groups[1].Value;
      if Seen.ContainsKey(Name) then Continue;
      Seen.Add(Name, True);

      if IsKeyword(Name) then Continue;
      if Allowlist.ContainsKey(Name) then Continue;
      if UnitWords.ContainsKey(Name) then Continue;

      Syms:= NamedInReach(AStore, FileId, Name);
      if Length(Syms) > 0 then Continue;

      LineNum  := 1;
      ColNum   := 1;  // dl:ok overwrite-before-read@d477 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
      LineStart:= 1;
      for I:= 1 to M.Index - 1 do
      begin
        if Source[I] = #10 then
        begin
          Inc(LineNum);
          LineStart:= I + 1;
        end;
      end;
      ColNum:= M.Index - LineStart + 1;

      Finding:= Default(TLintFinding);
      Finding.RuleId  := 'undeclared-identifier';
      Finding.Severity:= 'warning';
      Finding.Message:= 'Identifier "' + Name + '" not found in symbol index (may be undeclared or from an unindexed unit)';
      Finding.FilePath := AFile;
      Finding.StartLine:= LineNum;
      Finding.StartCol := ColNum;
      Finding.EndLine  := LineNum;
      Finding.EndCol:= ColNum + Length(Name);
      Findings.Add(Finding);
    end; // for
    Result:= Findings.ToArray;
  finally
    UnitWords.Free;
    Allowlist.Free;
    Seen.Free;
    Findings.Free;
  end; // try
end; // function

class function TAstChecker.CheckUnbalancedBeginEnd( const AFile: string): TArray<TLintFinding>;  // dl:ok cyclomatic-complexity@1d01 -- INT29: now cyclomatic-complexity 50, more branches of the same kind, the reason stands SLZ-S04: measured 33 (max 30); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
var
  Source           : string      ;
  SrcBytes         : TBytes      ;
  PF               : TParsedFile ;
  I                : Integer     ;
  Len              : Integer     ;
  C                : Char        ;
  Opened           : TArray<TPoint>;  { the open blocks, outermost first: X = column, Y = line }
  InAsm            : Boolean     ;    { the innermost open block is an asm block: only its "end" counts }
  IsUnit           : Boolean     ;
  InitBlock        : Boolean     ;    { the outermost open "begin" can be the initialization of a unit }
  FirstWord        : string      ;
  LastWord         : string      ;
  InStr            : Boolean     ;
  InLineComment    : Boolean     ;
  InBraceCmt       : Boolean     ;
  InParenStarCmt   : Boolean     ;
  WordStart        : Integer     ;
  Word             : string      ;
  LineNum          : Integer     ;
  LineStart        : Integer     ;
  Finding          : TLintFinding;
begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  { 2.8 EXAMPLES28: a tree without an error has all its ends; the count below is only asked where the parser stumbled. }
  if (PF.Tree = nil) or not PF.Tree.RootNode.HasError then Exit;
  SrcBytes:= PF.Src;
  Source:= TEncoding.UTF8.GetString(SrcBytes); { 1.52 BK-COLS2: Src is UTF-8 -- decoding it as ANSI counted bytes }
  Len:= Length(Source);

  Opened           := nil;
  InAsm            := False;
  IsUnit           := False;
  InitBlock        := False;
  FirstWord        := '';
  LastWord         := '';
  InStr            := False;
  InLineComment    := False;
  InBraceCmt       := False;
  InParenStarCmt   := False;
  LineNum          := 1;
  LineStart        := 1;
  I                := 1;

  while I <= Len do
  begin
    C:= Source[I];

    if C = #10 then
    begin
      Inc(LineNum);
      LineStart:= I + 1;
      InLineComment:= False;
      Inc(I);
      Continue;
    end;
    if C = #13 then
    begin
      Inc(I);
      Continue;
    end;

    if InLineComment then
    begin
      Inc(I);
      Continue;
    end;

    if InBraceCmt then
    begin
      if C = '}' then InBraceCmt:= False;
      Inc(I);
      Continue;
    end;

    if InParenStarCmt then
    begin
      if (C = '*') and (I < Len) and (Source[I + 1] = ')') then
      begin
        InParenStarCmt:= False;
        Inc(I, 2);
      end
      else Inc(I);
      Continue;
    end;

    if InStr then
    begin
      if C = '''' then
      begin
        if (I < Len) and (Source[I + 1] = '''') then Inc(I, 2)
        else
        begin
          InStr:= False;
          Inc(I);
        end;
      end
      else Inc(I);
      Continue;
    end;

    if C = '''' then
    begin
      InStr:= True;
      Inc(I);
      Continue;
    end;

    if C = '{' then
    begin
      InBraceCmt:= True;
      Inc(I);
      Continue;
    end;

    if (C = '(') and (I < Len) and (Source[I + 1] = '*') then
    begin
      InParenStarCmt:= True;
      Inc(I, 2);
      Continue;
    end;

    if (C = '/') and (I < Len) and (Source[I + 1] = '/') then
    begin
      InLineComment:= True;
      Inc(I, 2);
      Continue;
    end;

    if IsNameStart(C) then
    begin
      WordStart:= I;
      while (I <= Len) and IsNameChar(Source[I]) do Inc(I);
      Word:= Copy(Source, WordStart, I - WordStart);

      if (I <= Len) and not CharInSet(Source[I], [#0..#32, '(', ')', ',', ';', '.', '[', ']', ':', '=', '+', '-', '*', '/', '@', '^', '{', '}', #39]) then
        Continue;

      if FirstWord = '' then
      begin
        FirstWord:= Word;
        IsUnit:= SameText(Word, 'unit');
      end;
      { &End, Foo.End and the asm label @end are names }
      var IsName: Boolean:= (WordStart > 1) and CharInSet(Source[WordStart - 1], ['&', '.', '@']);
      if (not IsName) and SameText(Word, 'end') then
      begin
        if (I <= Len) and (Source[I] = '.') and ((I = Len) or not (IsNameStart(Source[I + 1]) or CharInSet(Source[I + 1], ['.', '&']))) then
        begin
          { the end of the file: it closes the main block of a program, and in a unit only the old "begin" initialization }
          if (Opened <> nil) and ((not IsUnit) or (InitBlock and (Length(Opened) = 1))) then Delete(Opened, High(Opened), 1);
          Break;
        end;
        { an "end" outside a block closes a class or a record }
        if Opened <> nil then Delete(Opened, High(Opened), 1);
        InAsm:= False;
      end
      else if (not IsName) and (not InAsm) and (MatchText(Word, ['begin', 'asm']) or ((Opened <> nil) and MatchText(Word, ['case', 'try']))) then
      begin
        if Opened = nil then InitBlock:= MatchText(LastWord, ['end', 'implementation']);
        Opened:= Opened + [TPoint.Create(WordStart - LineStart + 1, LineNum)];
        InAsm:= SameText(Word, 'asm');
      end;
      LastWord:= Word;
      Continue;
    end; // if

    Inc(I);
  end; // while

  if Opened <> nil then
  begin
    Finding:= Default(TLintFinding);
    Finding.RuleId  := 'unbalanced-begin-end';
    Finding.Severity:= 'warning';
    Finding.Message:= Format('Unbalanced begin/end: %d "end" missing at the end of the file. The block that opens in line %d is not closed.',
      [Length(Opened), Opened[0].Y]);
    Finding.FilePath := AFile;
    Finding.StartLine:= Opened[0].Y;
    Finding.StartCol := Opened[0].X;
    Finding.EndLine  := Finding.StartLine;
    Finding.EndCol   := Finding.StartCol + Length('begin');
    Result:= [Finding];
  end;
end; // function

class function TAstChecker.CheckSyntaxErrors( const AFile: string): TArray<TLintFinding>;
type
  TLineRange = record
    StartLine, EndLine: Integer;
  end;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;
  ConditionalRanges: TArray<TLineRange>;
  HasCond   : Boolean          ; // hoisted: true iff file has any conditional directives
  TotalLines: Integer          ; // hoisted: total line count, used by M4 line-1 guard
  SrcUp     : string           ; // hoisted upper-case source, decoded once

  // Returns True when ALine falls inside any conditional compilation region.
  function IsInConditionalRegion(ALine: Integer): Boolean;
  begin
    Result:= False;
    for var Elem in ConditionalRanges do
      if InRange(ALine, Elem.StartLine, Elem.EndLine) then
        Exit(True);
  end;

  // True when an error node [AStart..AEnd] fully engulfs ANY single conditional
  // region. Tested per-range (not against the outer hull) so a file with several
  // separate {$IF}..{$IFEND} blocks still suppresses a node straddling a middle
  // one, not only one spanning the entire first..last span.
  function StraddlesConditionalRegion(AStart, AEnd: Integer): Boolean;
  begin
    Result:= False;
    for var Item in ConditionalRanges do
      if (AStart < Item.StartLine) and (AEnd > Item.EndLine) then
        Exit(True);
  end;

  procedure BuildConditionalRanges;
  var
    I, Depth, Pos2, LineNum, StartLine: Integer;
    LineUp: string;
    R: TLineRange;
  begin
    // Reuse the hoisted SrcUp (decoded + upper-cased once) rather than decoding
    // Src again and AnsiUpperCase-ing every line -- the slices are already upper.
    Depth:= 0;
    StartLine:= -1;
    LineNum:= 1;
    I:= 1;
    while I <= Length(SrcUp) do
    begin
      Pos2:= I;
      while (Pos2 <= Length(SrcUp)) and (SrcUp[Pos2] <> #10) do Inc(Pos2);
      LineUp:= Copy(SrcUp, I, Pos2 - I);
      if (Pos2 <= Length(SrcUp)) and (SrcUp[Pos2] = #10) then
        Inc(Pos2);

      // Check closing directives FIRST: a line with IFEND must not also match
      // the opening IF prefix and spuriously increment Depth on the same line.
      if (System.Pos('{$IFEND', LineUp) > 0) or (System.Pos('{$ENDIF', LineUp) > 0) then
      begin
        if Depth > 0 then Dec(Depth);
        if (Depth = 0) and (StartLine >= 0) then
        begin
          R.StartLine:= StartLine;
          R.EndLine:= LineNum;
          SetLength(ConditionalRanges, Length(ConditionalRanges) + 1);  // dl:ok setlength-in-loop@1a4c -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          ConditionalRanges[Length(ConditionalRanges) - 1]:= R;
          StartLine:= -1;
        end;
      end
      // Opening directive -- only reached when the line has NO closing directive.
      // Matches IF/IFDEF/IFNDEF/IFOPT but NOT IFEND/ENDIF (handled above).
      else if System.Pos('{$IF', LineUp) > 0 then
      begin
        if Depth = 0 then StartLine:= LineNum;
        Inc(Depth);
      end;

      I:= Pos2;
      Inc(LineNum);
    end;
    TotalLines:= LineNum - 1;
  end;

  procedure Visit(const N: TTSNode);
  var
    I: Integer     ;
    F: TLintFinding;
    P, EndP: TTSPoint;
    ErrorLine, EndLine: Integer;
    SkipDueToConditional: Boolean;
  begin
    if N.IsNull or (Findings.Count >= 100) then Exit;
    if N.IsError or N.IsMissing then
    begin
      P:= N.StartPoint;
      EndP:= N.EndPoint;
      ErrorLine:= Integer(P.Row) + 1;
      EndLine:= Integer(EndP.Row) + 1;

      SkipDueToConditional:= False;

      if HasCond then
      begin
        if Length(ConditionalRanges) > 0 then  // dl:ok ifthen-to-if-expression@8592 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          // Skip when the error starts or ends inside a region, or engulfs any
          // single region (per-range straddle handles multiple separate blocks).
          SkipDueToConditional:= IsInConditionalRegion(ErrorLine)
            or IsInConditionalRegion(EndLine)
            or StraddlesConditionalRegion(ErrorLine, EndLine)
        else
          SkipDueToConditional:= False; // no ranges produced -- only M4 guard below

        // M4 narrow line-1 guard: a root ERROR node at line 1 that spans nearly
        // the whole file is a grammar-confusion artefact of conditional directives,
        // not a genuine error. Suppress only when end row >= 75 % of file length.
        // A small genuine line-1 error (EndLine near line 1) always fires.
        if (not SkipDueToConditional) and (ErrorLine = 1)
           and (TotalLines > 1)
           and ((EndLine - ErrorLine) >= (TotalLines * 3) div 4) then
          SkipDueToConditional:= True;
      end;

      if not SkipDueToConditional then
      begin
        F:= Default(TLintFinding);
        F.RuleId  := 'syntax-error';
        F.Severity:= 'error';
        F.Message:= if N.IsMissing then 'Syntax error: missing token' else 'Syntax error near here';
        F.FilePath:= AFile;
        F.StartLine:= ErrorLine;
        F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
        F.EndLine:= F.StartLine;
        F.EndCol:= F.StartCol + 1;
        Findings.Add(F);
        Exit; // reported -- children of this error node are part of the same error; stop here
      end;
      // Skipped due to conditional region or M4 guard: still descend into children
      // so genuine errors nested inside the suppressed node are not lost.
      for I:= 0 to N.ChildCount - 1 do Visit(N.Child(I));
      Exit;
    end; // if
    if not N.HasError then Exit;
    var AfterLent: Boolean:= False; { the later statements of an else part that the grammar gave to an if: arms without a `:` }
    for I:= 0 to N.ChildCount - 1 do
    begin
      if (N.NodeType <> 'case') or not AfterLent then Visit(N.Child(I));
      AfterLent:= AfterLent or (N.Child(I).NodeType = 'caseCase') and not IfWithElseOfCase(N.Child(I).ChildByField('body')).IsNull;
    end;
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  { RawSrc, NOT Src -- this is the one check that reads DIRECTIVE TEXT out of
    the source, and since the lint walk started preprocessing, Src has had the
    directives themselves blanked to spaces. Reading Src here would make HasCond
    false for every file and BuildConditionalRanges would find no regions at
    all, silently disabling the conditional-aware half of the syntax check.
    Offsets are identical between the two buffers, so the ranges it builds still
    line up with the tree's error nodes. }
  Src:= PF.RawSrc;
  // Hoist the directive scan: decode once, reuse HasCond in both Visit and
  // BuildConditionalRanges (was re-decoded per error node = O(N)).
  SrcUp:= AnsiUpperCase(TEncoding.UTF8.GetString(Src));
  HasCond:= (System.Pos('{$IF', SrcUp) > 0) or (System.Pos('{$IFEND', SrcUp) > 0)
            or (System.Pos('{$ENDIF', SrcUp) > 0);
  TotalLines:= 1;
  if HasCond then
    BuildConditionalRanges;
  Findings:= TList<TLintFinding>.Create;
  try
    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end;

class function TAstChecker.CheckUnusedLocals( const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;
  Hidden  : THiddenNames       ;   { read when the first finding would follow }
  HasRead : Boolean            ;

  { 2.11: is the name asked for in an IF directive of the routine, or in a file the routine takes in? An include that
    cannot be found can use it too. }
  function UsedOutOfSight(const AProc: TTSNode; const AName: string): Boolean;
  begin
    if not HasRead then
    begin
      HasRead:= True;
      Hidden := THiddenNames.OfFile(AFile);
    end;
    var First: Integer:= Integer(AProc.StartPoint.Row) + 1;
    var Last : Integer:= Integer(AProc.EndPoint.Row) + 1;
    Result:= Hidden.Has(AName, First, Last) or (Hidden.UnreadIn(First, Last) <> '');
  end;

  function NodeStr(const N: TTSNode): string;
  var
    S: Integer;
    E: Integer;
    L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, S, L);
  end;

{ Count every identifier occurrence (lowercased) in the subtree. A declared
    local's own declaration counts as one; any use raises it above one.
    2.11: the words of an asm block are no identifier nodes, but FSTCW ControlWord uses the variable. }
  procedure CountIdents(const N: TTSNode; AMap: TDictionary<string, Integer>);
  var
    I: Integer;
    C: Integer;
    T: string ;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'identifier' then
    begin
      T:= LowerCase(NodeStr(N));
      if T <> '' then
        if AMap.TryGetValue(T, C) then AMap[T]:= C + 1 else AMap.Add(T, 1);
    end;
    if N.NodeType = 'asm' then
    begin
      for var Word: TMatch in TRegEx.Matches(LowerCase(NodeStr(N)), '[a-z_]\w*') do
        if AMap.TryGetValue(Word.Value, C) then AMap[Word.Value]:= C + 1 else AMap.Add(Word.Value, 1);
      Exit;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CountIdents(N.NamedChild(I), AMap);
  end;

  { 2.11: a branch of an IFDEF that this build leaves out names the variable: without it the other build breaks. The source as it
    stands names it more often than the text that was parsed. }
  function InOtherBranch(const ARoutine: TTSNode; const AName: string): Boolean;
  begin
    var First: Integer:= Integer(ARoutine.StartByte);
    var Count: Integer:= Integer(ARoutine.EndByte) - First;
    if (Count <= 0) or (First + Count > Length(PF.RawSrc)) then Exit(False);
    var Name: TRegEx:= TRegEx.Create('(?<![\w.])' + TRegEx.Escape(AName) + '\b', [roIgnoreCase]);
    Result:= Name.Matches(TEncoding.UTF8.GetString(PF.RawSrc, First, Count)).Count > Name.Matches(NodeStr(ARoutine)).Count;
  end;

  procedure CheckProc(const ADefProc: TTSNode);
  var
    Counts     : TDictionary<string, Integer>;
    I          : Integer                     ;
    J          : Integer                     ;
    K          : Integer                     ;
    Cnt        : Integer                     ;
    TypeStart  : Integer                     ;
    Child      : TTSNode                     ;
    DV         : TTSNode                     ;
    TypeNode   : TTSNode                     ;
    NameId     : TTSNode                     ;
    Hdr        : TTSNode                     ;
    Nm         : TTSNode                     ;
    Body       : TTSNode                     ;
    RoutineName: string                      ;
    DisplayName: string                      ;
    LowerName  : string                      ;
    P          : TTSPoint                    ;
    F          : TLintFinding                ;
  begin
    { skip asm routines -- identifiers in an asm block are not 'identifier'
      nodes, so a local used only in asm would be a false positive. }
    Body:= ADefProc.ChildByField('body');
    if (not Body.IsNull) and (Body.NodeType = 'asm') then Exit;

    Counts:= TDictionary<string, Integer>.Create;
    try
      CountIdents(ADefProc, Counts);

      RoutineName:= '';
      Hdr:= ADefProc.ChildByField('header');
      if not Hdr.IsNull then
      begin
        Nm:= Hdr.ChildByField('name');
        if not Nm.IsNull then RoutineName:= NodeStr(Nm);
      end;

      { direct declVars children = THIS routine's local var sections (a nested
        routine's declVars are grandchildren, handled when we recurse to it). }
      for I:= 0 to ADefProc.NamedChildCount - 1 do
      begin
        Child:= ADefProc.NamedChild(I);
        if Child.NodeType <> 'declVars' then Continue;
        for J:= 0 to Child.NamedChildCount - 1 do
        begin
          DV:= Child.NamedChild(J);
          if DV.NodeType <> 'declVar' then Continue;
          TypeNode:= DV.ChildByField('type');
          TypeStart:= if TypeNode.IsNull then MaxInt else Integer(TypeNode.StartByte);
          { name identifiers come before the type field (A, B: T) }
          for K:= 0 to DV.NamedChildCount - 1 do
          begin
            NameId:= DV.NamedChild(K);
            if NameId.NodeType <> 'identifier' then Continue;
            if Integer(NameId.StartByte) >= TypeStart then Continue;
            DisplayName:= NodeStr  (NameId     );
            LowerName  := LowerCase(DisplayName);
            if LowerName = '' then Continue;
            Cnt:= 0;
            Counts.TryGetValue(LowerName, Cnt);
            if (Cnt <= 1) and not InOtherBranch(ADefProc, DisplayName) and not UsedOutOfSight(ADefProc, DisplayName) then { only the declaration occurrence -> unused }
            begin
              P:= NameId.StartPoint;
              F:= Default(TLintFinding);
              F.RuleId  := 'unused-local';
              F.Severity:= 'hint';
              F.Message:= if RoutineName <> '' then Format( 'H2164 Variable ''%s'' is declared but never used in ''%s''', [DisplayName, RoutineName]) else Format( 'H2164 Variable ''%s'' is declared but never used', [DisplayName]);
              F.FilePath:= AFile;
              F.StartLine:= Integer(P.Row   ) + 1;
              F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
              F.EndLine:= F.StartLine;
              F.EndCol:= F.StartCol + Length(DisplayName);
              Findings.Add(F);
            end; // if
          end; // for
        end; // for
      end; // for
    finally
      Counts.Free;
    end; // try
  end; // procedure

  procedure VisitProcs(const N: TTSNode);
  var
    I: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then CheckProc(N);
    for I:= 0 to N.NamedChildCount - 1 do VisitProcs(N.NamedChild(I));
  end;

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  HasRead:= False;
  Findings:= TList<TLintFinding>.Create;
  try

    VisitProcs(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // begin

class function TAstChecker.BuildUnusedLocalFixEdits(const AFile: string;
  const AFindings: TArray<TLintFinding>; out AFixedCount: Integer): TArray<TTextEdit>;
type
  { how a dead declaration shares its rows, see SharedRowCut }
  TSharedRow = (srcAlone, srcShared, srcMultiRow);
var
  Src     : TBytes                        ;
  PF      : TParsedFile                   ;
  Edits   : TList<TTextEdit>              ;
  Flagged : TDictionary<string, Boolean>  ;
  F       : TLintFinding                  ;
  Fixed   : Integer                       ;

  function NStr(const N: TTSNode): string;
  var
    S: Integer;
    E: Integer;
    L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, S, L);
  end;

  { The finding's StartLine/StartCol are the name identifier's own start point
    (+1 on each axis), so a node keys back to its finding exactly. }
  function PosKey(ALine, ACol: Integer): string;
  begin
    Result:= IntToStr(ALine) + ':' + IntToStr(ACol);
  end;

  function NodeKey(const N: TTSNode): string;
  begin
    Result:= PosKey(Integer(N.StartPoint.Row) + 1, TAstParseCache.CharCol(AFile, N.StartPoint)); { the finding counts characters }
  end;

  { Source row ARow (1-based) as text, without its line break: as it is on disk, so a conditional directive and the
    branch this build leaves out count as other code of the row. }
  function SrcRow(ARow: Integer): string;
  const
    LF_BYTE = 10;
  var
    Src: TBytes ;
    S  : Integer;
    E  : Integer;
    R  : Integer;
  begin
    Src:= PF.RawSrc;
    S:= 0;
    for R:= 2 to ARow do
    begin
      while (S < Length(Src)) and (Src[S] <> LF_BYTE) do Inc(S);
      Inc(S);
    end;
    E:= S;
    while (E < Length(Src)) and (Src[E] <> LF_BYTE) do Inc(E);
    if E <= S then Exit('');
    Result:= TEncoding.UTF8.GetString(Src, S, E - S).TrimRight([#13]);
  end;

  { Adds the edit(s) that remove the dead code spanning source rows ARow1..ARow2
    (1-based) and ending at 0-based column AEndCol of ARow2. A trailing `// dl:`
    comment (line, brace or paren-star form) after the code (a dl:bk<N> bookmark or a dl:ok review -- owner ruling
    2026-09-22, DECISION-2026-10-28-comment-anchors) is NOT deleted with it: the
    code is cut out and the comment stays as an own-line comment at the same
    indentation. A plain non-dl comment is deleted with the line. }
  procedure AddDeleteKeepingDlComment(ASection: TList<TTextEdit>; ARow1, ARow2, AEndCol: Integer);
  const
    DL_PREFIX = 'dl:';
  var
    First : string     ;
    Last  : string     ;
    CmtAt : Integer    ;
    CmtLen: Integer    ;
    Indent: Integer    ;
    E2    : TTextEdit  ;
    { first position of Marker after the dead code, or 0 }
    procedure Probe(const AMarker: string);
    var
      P: Integer;
    begin
      P:= Pos(AMarker, Last, AEndCol + 1);
      if (P > 0) and ((CmtAt = 0) or (P < CmtAt)) then
      begin
        CmtAt:= P;
        CmtLen:= Length(AMarker);
      end;
    end;
  begin
    First:= SrcRow(ARow1);
    Last := SrcRow(ARow2);
    CmtAt:= 0;
    CmtLen:= 0;
    Probe('//');
    Probe('{');
    Probe('(*');
    Indent:= 0;
    while (Indent < Length(First)) and CharInSet(First[Indent + 1], [' ', #9]) do Inc(Indent);
    E2:= Default(TTextEdit);
    E2.FilePath:= AFile;
    if (CmtAt > 0) and Trim(Copy(Last, CmtAt + CmtLen, MaxInt)).StartsWith(DL_PREFIX) then
    begin
      if ARow2 > ARow1 then
      begin
        E2.Kind   := tekDeleteLines;
        E2.Line   := ARow1;
        E2.EndLine:= ARow2 - 1;
        ASection.Add(E2);
        E2:= Default(TTextEdit);
        E2.FilePath:= AFile;
      end;
      E2.Kind  := tekReplaceInLine;
      E2.Line  := ARow2;
      E2.Col   := 1;
      E2.EndCol:= CmtAt;
      E2.Text  := Copy(First, 1, Indent);
      ASection.Add(E2);
      Exit;
    end;
    E2.Kind   := tekDeleteLines;
    E2.Line   := ARow1;
    E2.EndLine:= ARow2;
    ASection.Add(E2);
  end;
  { The text after node N on its last row, past an optional ';' and blanks:
    that is free when it is empty or a comment (deleting the row loses no code). Code after a brace comment
    (`U: Integer; (* c *) K: Integer;`) and a comment that runs on to the next row are not free. }
  function TailIsFree(const N: TTSNode): Boolean;
  var
    After: string ;
    P    : Integer;
  begin
    After:= SrcRow(Integer(N.EndPoint.Row) + 1);
    P:= TAstParseCache.CharCol(AFile, N.EndPoint);
    while (P <= Length(After)) and CharInSet(After[P], [' ', #9]) do Inc(P);
    if (P <= Length(After)) and (After[P] = ';') then Inc(P);
    After:= Trim(Copy(After, P, MaxInt));
    while After.StartsWith('{') or After.StartsWith('(*') do
    begin
      var Closer: string:= if After.StartsWith('{') then '}' else '*)';
      P:= Pos(Closer, After);
      if (P = 0) or After.StartsWith('{$') or After.StartsWith('(*$') then Exit(False);
      After:= Trim(Copy(After, P + Length(Closer), MaxInt));
    end;
    Result:= (After = '') or After.StartsWith('//');
  end;

  { How a dead declaration ADV sits on its rows: alone (delete the rows),
    sharing a single row with other code (AEdit cuts the declaration, its ';'
    and the blanks after it out of the row), or sharing rows it spans (no
    safe edit). }
  function SharedRowCut(const ADV: TTSNode; out AEdit: TTextEdit): TSharedRow;
  var
    Line1: string ;
    After: string ;
    SC   : Integer;
    EC   : Integer;
    P    : Integer;
  begin
    AEdit:= Default(TTextEdit);
    Line1:= SrcRow(Integer(ADV.StartPoint.Row) + 1);
    SC   := TAstParseCache.CharCol(AFile, ADV.StartPoint);
    if (Trim(Copy(Line1, 1, SC - 1)) = '') and TailIsFree(ADV) then Exit(srcAlone);
    if ADV.StartPoint.Row <> ADV.EndPoint.Row then Exit(srcMultiRow);
    EC   := TAstParseCache.CharCol(AFile, ADV.EndPoint);
    After:= Line1;
    P    := EC;
    while (P <= Length(After)) and CharInSet(After[P], [' ', #9]) do Inc(P);
    if (P <= Length(After)) and (After[P] = ';') then Inc(P)
    else if (ADV.NodeType = 'declVar') and not TrimRight(Copy(After, 1, EC - 1)).EndsWith(';') then Exit(srcMultiRow);   { its semicolon stands behind a comment or a directive }
    while (P <= Length(After)) and CharInSet(After[P], [' ', #9]) do Inc(P);
    if P > Length(After) then
      while (SC > 1) and CharInSet(After[SC - 1], [' ', #9]) do Dec(SC);   { it ended the row: no blanks stay behind }
    AEdit.FilePath:= AFile;
    AEdit.Kind    := tekReplaceInLine;
    AEdit.Line    := Integer(ADV.StartPoint.Row) + 1;
    AEdit.Col     := SC;
    AEdit.EndCol  := P;
    AEdit.Text    := '';
    Result:= srcShared;
  end;

  { Has the var section at child AIndex of ADefProc code in a conditional branch this build leaves out? The branch may
    follow the last declaration, so the rows up to the next part of the routine count. }
  function HidesDeclaration(const ADefProc: TTSNode; AIndex: Integer): Boolean;
  var
    First, Last: Integer;
  begin
    First:= Integer(ADefProc.NamedChild(AIndex).StartPoint.Row) + 1;
    Last := if AIndex + 1 < ADefProc.NamedChildCount then Integer(ADefProc.NamedChild(AIndex + 1).StartPoint.Row) + 1
      else Integer(ADefProc.NamedChild(AIndex).EndPoint.Row) + 1;
    Result:= TAstParseCache.InactiveText(AFile, First, Last) <> '';
  end;

  { One routine's own var sections. Mirrors CheckUnusedLocals: only declVars
    that are DIRECT children of the defProc, so a nested routine's sections are
    handled when the walk reaches that routine. }
  procedure HandleProc(const ADefProc: TTSNode);  // dl:ok cognitive-complexity@e1e3, cyclomatic-complexity@e573 -- SELFLZ25: measured 79 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    I         : Integer          ;
    J         : Integer          ;
    K         : Integer          ;
    DeclVars  : TTSNode          ;
    DV        : TTSNode          ;
    KwVar     : TTSNode          ;
    TypeNode  : TTSNode          ;
    NameId    : TTSNode          ;
    TypeStart : Integer          ;
    Names     : TArray<TTSNode>  ;
    FlagCount : Integer          ;
    AnyKept   : Boolean          ;
    AnyDeleted: Boolean          ;
    Section   : TList<TTextEdit> ;
    SectFixed : Integer          ;
    E         : TTextEdit        ;
    Keep      : string           ;
    KwLine    : Integer          ;
    Covered   : Boolean          ;
    InLineCut : Boolean          ;
  begin
    for I:= 0 to ADefProc.NamedChildCount - 1 do
    begin
      DeclVars:= ADefProc.NamedChild(I);
      if DeclVars.NodeType <> 'declVars' then Continue;

      Section   := TList<TTextEdit>.Create;
      SectFixed := 0;
      try
        KwVar     := Default(TTSNode);
        AnyKept   := False;
        AnyDeleted:= False;
        InLineCut := False;

        for J:= 0 to DeclVars.NamedChildCount - 1 do
        begin
          DV:= DeclVars.NamedChild(J);
          if DV.NodeType = 'kVar' then begin KwVar:= DV;
          Continue; end;
          if DV.NodeType <> 'declVar' then Continue;

          { name identifiers precede the type field -- the rule CheckUnusedLocals uses }
          TypeNode:= DV.ChildByField('type');
          TypeStart:= if TypeNode.IsNull then MaxInt else Integer(TypeNode.StartByte);
          Names:= nil;
          for K:= 0 to DV.NamedChildCount - 1 do
          begin
            NameId:= DV.NamedChild(K);
            if NameId.NodeType <> 'identifier' then Continue;
            if Integer(NameId.StartByte) >= TypeStart then Continue;
            Names:= Names + [NameId];
          end;
          if Length(Names) = 0 then begin AnyKept:= True;
          Continue; end;

          FlagCount:= 0;
          for K:= 0 to High(Names) do
            if Flagged.ContainsKey(NodeKey(Names[K])) then Inc(FlagCount);

          if FlagCount = 0 then
          begin
            AnyKept:= True;
            Continue;
          end;

          if FlagCount = Length(Names) then
          begin
            { every name here is dead -> the whole declaration goes. A row it
              shares with other code (`var I: Integer; N: Integer;`, or the
              `var` keyword) loses only the declaration (v210 N30, F4) }
            case SharedRowCut(DV, E) of
              srcShared:
                begin
                  Section.Add(E);
                  InLineCut:= True;
                end;
              srcMultiRow:
                begin
                  AnyKept:= True;
                  Continue;
                end;
            else
              AddDeleteKeepingDlComment(Section, Integer(DV.StartPoint.Row) + 1,
                Integer(DV.EndPoint.Row) + 1, TAstParseCache.CharCol(AFile, DV.EndPoint) - 1);
            end;
            Inc(SectFixed, FlagCount);
            AnyDeleted:= True;
            Continue;
          end;

          { Only SOME names are dead. Splice the name list and keep the
            declaration -- deleting the line here would take live variables
            with it. Requires the whole list on one line so a single
            replace-in-line span covers it exactly. }
          if Integer(Names[0].StartPoint.Row) <> Integer(Names[High(Names)].EndPoint.Row) then
          begin
            AnyKept:= True;
            Continue;
          end;
          Keep:= '';
          for var Item in Names do
            if not Flagged.ContainsKey(NodeKey(Item)) then
            begin
              if Keep <> '' then Keep:= Keep + ', ';  // dl:ok concat-in-loop@5070 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
              Keep:= Keep + NStr(Item);  // dl:ok concat-in-loop@23c7 -- SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
            end;
          if Trim(Keep) = '' then begin AnyKept:= True;
          Continue; end;
          E:= Default(TTextEdit);
          E.FilePath:= AFile;
          E.Kind    := tekReplaceInLine;
          E.Line    := Integer(Names[0].StartPoint.Row      ) + 1;
          E.Col     := TAstParseCache.CharCol(AFile, Names[0].StartPoint); { 1.52 BK-COLS2: edits count characters }
          E.EndCol  := TAstParseCache.CharCol(AFile, Names[High(Names)].EndPoint);
          E.Text    := Keep;
          Section.Add(E);
          Inc(SectFixed, FlagCount);
          AnyKept:= True;
        end; // for J

        { A declVars with nothing left must lose its 'var' keyword too -- a bare
          'var' before 'begin' is a compile error. If the keyword cannot be
          found, DROP this section's deletions: emitting them would be exactly
          the breakage this guard exists to prevent. }
        if AnyDeleted and (not AnyKept) and HidesDeclaration(ADefProc, I) then
        begin
          { the section holds a declaration of another build: it needs the keyword, this build must lose it }
          Section.Clear;
          SectFixed:= 0;
        end
        else if AnyDeleted and (not AnyKept) and InLineCut then
        begin
          { the section is dead, but a row of it was cut, not deleted: drop the
            cuts and delete the rows from the keyword to the last declaration
            in one go -- only when nothing else shares those rows }
          Section.Clear;
          if KwVar.IsNull or (Trim(Copy(SrcRow(Integer(KwVar.StartPoint.Row) + 1), 1,
            TAstParseCache.CharCol(AFile, KwVar.StartPoint) - 1)) <> '') or (not TailIsFree(DeclVars)) then
            SectFixed:= 0
          else
            AddDeleteKeepingDlComment(Section, Integer(KwVar.StartPoint.Row) + 1, Integer(DeclVars.EndPoint.Row) + 1,
              TAstParseCache.CharCol(AFile, DeclVars.EndPoint) - 1);
        end
        else if AnyDeleted and (not AnyKept) then
        begin
          if KwVar.IsNull then
          begin
            { cannot locate the keyword -> cannot prove the collapse is safe.
              Discard this section only; other sections still stand. }
            Section.Clear;
            SectFixed:= 0;
          end
          else
          begin
            KwLine := Integer(KwVar.StartPoint.Row) + 1;
            Covered:= False;
            for J:= 0 to DeclVars.NamedChildCount - 1 do
            begin
              DV:= DeclVars.NamedChild(J);
              if (DV.NodeType = 'declVar') and (Integer(DV.StartPoint.Row) + 1 = KwLine) then
              begin Covered:= True;
              Break; end;
            end;
            { `procedure B; var` on one row: only the keyword goes }
            if not Covered and (SharedRowCut(KwVar, E) = srcShared) then
              Section.Add(E)
            else if not Covered then
              AddDeleteKeepingDlComment(Section, KwLine, KwLine, TAstParseCache.CharCol(AFile, KwVar.EndPoint) - 1);
          end;
        end;

        Edits.AddRange(Section.ToArray);
        Inc(Fixed, SectFixed);
      finally
        Section.Free;
      end;
    end; // for I
  end; // procedure

  procedure VisitProcs(const N: TTSNode);
  var
    I: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then HandleProc(N);
    for I:= 0 to N.NamedChildCount - 1 do VisitProcs(N.NamedChild(I));
  end;

begin
  Result     := nil;
  AFixedCount:= 0;
  Fixed      := 0;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;

  Edits  := TList<TTextEdit>.Create;
  Flagged:= TDictionary<string, Boolean>.Create;
  try
    for F in AFindings do
      if SameText(F.RuleId, 'unused-local') and SameText(F.FilePath, AFile) then
        Flagged.AddOrSetValue(PosKey(F.StartLine, F.StartCol), True);
    if Flagged.Count = 0 then Exit;

    VisitProcs(PF.Tree.RootNode);
    Result     := Edits.ToArray;
    AFixedCount:= Fixed;
  finally
    Flagged.Free;
    Edits.Free;
  end;
end;

class function TAstChecker.CheckRaiseInFinally(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;  // dl:ok write-only-local@6180 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

  { Search a finally body subtree for raise statements. Does NOT descend into a
    nested 'try' -- a raise inside an inner try is attributed to that try when
    the main walk reaches it. }
  procedure SearchForRaise(const N: TTSNode);
  var
    I: Integer     ;
    P: TTSPoint    ;
    F: TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 100) then Exit;
    if N.NodeType = 'try' then Exit;
    if N.NodeType = 'raise' then
    begin
      P:= N.StartPoint;
      F:= Default(TLintFinding);
      F.RuleId  := 'raise-in-finally';
      F.Severity:= 'warning';
      F.Message := 'raise inside a finally block masks the exception currently propagating -- move it out of the finally';
      F.FilePath:= AFile;
      F.StartLine:= Integer(P.Row   ) + 1;
      F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
      F.EndLine:= F.StartLine;
      F.EndCol := F.StartCol + 5;
      Findings.Add(F);
      Exit; { do not descend into the raise expression }
    end;
    for I:= 0 to N.ChildCount - 1 do SearchForRaise(N.Child(I));
  end; // procedure

  { Walk the whole tree; for each 'try', scan its finally body (the 'statements'
    child that follows the kFinally keyword). }
  procedure Visit(const N: TTSNode);
  var
    I        : Integer;
    InFinally: Boolean;
    C        : TTSNode;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'try' then
    begin
      InFinally:= False;
      for I:= 0 to N.ChildCount - 1 do
      begin
        C:= N.Child(I);
        if C.NodeType = 'kFinally' then InFinally:= True
        else if InFinally and (C.NodeType = 'statements') then SearchForRaise(C);
      end;
    end;
    for I:= 0 to N.ChildCount - 1 do Visit(N.Child(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckCodeAfterExit(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

  function NodeStr(const N: TTSNode): string;
  begin
    Result:= SrcText(N, Src);
  end;

  { Is this statement an unconditional flow-terminator (Exit/raise/Break/Continue/Halt)? }
  function IsTerminator(const Stmt: TTSNode): Boolean;  // dl:ok param-name-prefix@4d15 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    Inner : TTSNode;
    Entity: TTSNode;
    Nm    : string ;
  begin
    Result:= False;
    if Stmt.IsNull then Exit;
    if Stmt.NodeType = 'raise' then Exit(True);
    { 2.7 RULEFIX27: a statement that holds statements leaves when what always runs in it leaves -- a begin..end, a
      try..finally, an if with both branches. Only the bare Exit was known, so `begin Exit; end; Next;` was silent. }
    if (Stmt.NodeType = 'block') or (Stmt.NodeType = 'statements') then
    begin
      for var I: Integer:= 0 to Stmt.NamedChildCount - 1 do
      begin
        if Stmt.NamedChild(I).NodeType = 'label' then Exit(False);
        Result:= Result or IsTerminator(Stmt.NamedChild(I));
      end;
      Exit;
    end;
    if Stmt.NodeType = 'ifElse' then Exit(IsTerminator(Stmt.ChildByField('then')) and IsTerminator(OwnElse(Stmt)));
    if Stmt.NodeType = 'try' then
    begin
      for var I: Integer:= 0 to Stmt.NamedChildCount - 1 do
        if Stmt.NamedChild(I).NodeType = 'kFinally' then Exit(IsTerminator(Stmt.ChildByField('try')));
      Exit;
    end;
    if Stmt.NodeType <> 'statement' then Exit;
    if Stmt.NamedChildCount = 0 then Exit;
    Inner:= Stmt.NamedChild(0);
    if Inner.NodeType = 'identifier' then
    begin
      Nm:= LowerCase(NodeStr(Inner));
      Result:= (Nm = 'exit') or (Nm = 'break') or (Nm = 'continue') or (Nm = 'halt');
    end
    else if Inner.NodeType = 'exprCall' then
    begin
      Entity:= Inner.ChildByField('entity');
      if (not Entity.IsNull) and (Entity.NodeType = 'identifier') then
      begin
        Nm:= LowerCase(NodeStr(Entity));
        Result:= (Nm = 'exit') or (Nm = 'halt');
      end;
    end;
  end; // function

  { raise with nothing after it but Exit, inherited and Result := ..: the lines are there for the compiler or
    the reader, and nothing that was meant to run is lost. }
  function OnlyClosesARaise(const pKids: TList<TTSNode>; const pRaiseAt: Integer): Boolean;
  const
    CLOSING_TEXT = '^(exit|inherited|result\s*:=[^;]*)\s*;?$';
  begin
    if pKids[pRaiseAt].NodeType <> 'raise' then Exit(False);
    var ClosingLine: TRegEx:= TRegEx.Create(CLOSING_TEXT, [roIgnoreCase]);
    for var I: Integer:= pRaiseAt + 1 to pKids.Count - 1 do
      if not ClosingLine.IsMatch(NodeStr(pKids[I])) then Exit(False);
    Result:= True;
  end;

  { In a block/statements node, flag the first real statement that directly
    follows a terminator. Keyword children (kBegin/kEnd/kUntil...) are skipped. }
  procedure CheckList(const Parent: TTSNode);  // dl:ok param-name-prefix@086d -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    I   : Integer         ;
    C   : TTSNode         ;
    Kids: TList<TTSNode>  ;
    P   : TTSPoint        ;
    F   : TLintFinding    ;
  begin
    Kids:= TList<TTSNode>.Create;
    try
      for I:= 0 to Parent.NamedChildCount - 1 do
      begin
        C:= Parent.NamedChild(I);
        if C.IsNull then Continue;
        if C.NodeType.StartsWith('k') then Continue; { keyword token, not a statement }
        if C.NodeType = 'comment' then Continue; { a trailing/standalone comment is not executable code (FP-5/FP-6) }
        Kids.Add(C);
      end;
      for I:= 0 to Kids.Count - 2 do
        if IsTerminator(Kids[I]) and (Kids[I + 1].NodeType <> 'label') then
        begin
          if OnlyClosesARaise(Kids, I) then Break;
          C:= Kids[I + 1];
          P:= C.StartPoint;
          F:= Default(TLintFinding);
          F.RuleId  := 'code-after-exit';
          F.Severity:= 'warning';
          F.Message := 'Unreachable code: this statement follows an unconditional Exit/raise/Break/Continue/Halt';
          F.FilePath:= AFile;
          F.StartLine:= Integer(P.Row   ) + 1;
          F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
          F.EndLine:= F.StartLine;
          F.EndCol := F.StartCol + 1;
          Findings.Add(F);
          Break; { one finding per statement list }
        end;
    finally
      Kids.Free;
    end;
  end; // procedure

  procedure Visit(const N: TTSNode);
  var
    I: Integer;
  begin
    if N.IsNull or (Findings.Count >= 100) then Exit;
    if (N.NodeType = 'block') or (N.NodeType = 'statements') then CheckList(N);
    for I:= 0 to N.ChildCount - 1 do Visit(N.Child(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckMissingInherited(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;
  RecordTypes: TDictionary<string, Boolean>; { INT-164 FIX-B: record / record-helper names declared in the file }
  ClassTypes : TDictionary<string, Boolean>; { class / object names: a name in both stays reported }
  PlainClasses: TDictionary<string, Boolean>; { 2.5 FPFIX25-1: class name -> every declaration in the file has no parent, TObject or TInterfacedObject }

  { Does the subtree call 'inherited' anywhere, not counting nested routines? }
  function HasInherited(const N: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = 'inherited' then Exit(True);
    if N.NodeType = 'defProc' then Exit(False); { nested routine -> its inherited is its own }
    for I:= 0 to N.ChildCount - 1 do
      if HasInherited(N.Child(I)) then Exit(True);
  end; // function

  { F1: does the body call a constructor of its own class by name (bare Create*(...) or Self.Create*(...))?
    A qualified TOther.Create builds another object and does not count. }
  function DelegatesToOwnCtor(const ABody: TTSNode): Boolean;
  begin
    Result:= TRegEx.IsMatch(SrcText(ABody, Src), '(?<![\w.])(Self\s*\.\s*)?Create\w*\s*[(;]|\bSelf\s*\.\s*Create\w*', [roIgnoreCase]);
  end; // function

  { INT-164 FIX-B: the bare type name, lower-case, without generic arguments
    ('TBox<T>' -> 'tbox', 'TOuter.TInner' -> 'tinner'). }
  function BareTypeName(const AText: string): string;
  var
    Cut: Integer;
  begin
    Result:= Trim(AText);
    Cut:= Pos('<', Result);
    if Cut > 0 then Result:= Copy(Result, 1, Cut - 1);
    Cut:= LastDelimiter('.', Result);
    if Cut > 0 then Result:= Copy(Result, Cut + 1, MaxInt);
    Result:= LowerCase(Trim(Result));
  end; // function

  { INT-164 FIX-B: every record (and record helper) type declared in the file,
    nested ones included, by bare name. A record has no ancestor, so its
    constructor has no inherited one to call; `object` and class types are not
    collected. A name declared both as a record and as a class in one file is
    dropped (ambiguous -> keep reporting). }
  { 2.5 FPFIX25-1: notes whether one class declaration's direct ancestor is TObject or TInterfacedObject
    (or absent, i.e. TObject): their constructor Create and destructor Destroy have empty bodies, so a
    ctor / dtor that skips inherited skips nothing. A name declared more than once (forward declaration
    + full one) is plain only if EVERY declaration says so. An `object` type is never plain. }
  procedure NotePlainAncestor(const ANm: string; const AShape: TTSNode);
  begin
    var IsClassKw: Boolean:= False;
    var Par: TTSNode:= Default(TTSNode);  { the FIRST typeref child: the ancestor (later ones are interfaces) }
    for var Ci: Integer:= 0 to AShape.ChildCount - 1 do
      if AShape.Child(Ci).NodeType = 'kClass' then IsClassKw:= True
      else if (AShape.Child(Ci).NodeType = 'typeref') and Par.IsNull then Par:= AShape.Child(Ci);
    var Anc: string:= if Par.IsNull then 'tobject' else BareTypeName(SrcText(Par, Src));
    var Plain: Boolean:= IsClassKw and ((Anc = 'tobject') or (Anc = 'tinterfacedobject'));
    var Prev: Boolean;
    if PlainClasses.TryGetValue(ANm, Prev) then Plain:= Plain and Prev;
    PlainClasses.AddOrSetValue(ANm, Plain);
  end; // procedure

  procedure CollectRecordTypes(const N: TTSNode; const ARecords, AClasses: TDictionary<string, Boolean>);
  var
    I     : Integer;
    TypeN : TTSNode;
    Shape : TTSNode;
    HasRec: Boolean;
    HasCls: Boolean;
    Nm    : string;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declType' then
    begin
      TypeN:= N.ChildByField('type');
      Shape:= TypeN;
      if (not Shape.IsNull) and (Shape.NodeType <> 'declClass') and (Shape.NodeType <> 'declHelper') then
      begin
        Shape:= Default(TTSNode);
        for I:= 0 to TypeN.ChildCount - 1 do
          if (TypeN.Child(I).NodeType = 'declClass') or (TypeN.Child(I).NodeType = 'declHelper') then
          begin
            Shape:= TypeN.Child(I);
            Break;
          end;
      end;
      if not Shape.IsNull then
      begin
        HasRec:= False;
        HasCls:= False;
        for I:= 0 to Shape.ChildCount - 1 do
          if Shape.Child(I).NodeType = 'kRecord' then HasRec:= True
          else if (Shape.Child(I).NodeType = 'kClass') or (Shape.Child(I).NodeType = 'kObject') then HasCls:= True;
        Nm:= BareTypeName(SrcText(N.ChildByField('name'), Src));
        if Nm <> '' then
          if HasRec and not HasCls then ARecords.AddOrSetValue(Nm, True)
          else AClasses.AddOrSetValue(Nm, True);
        if (Nm <> '') and HasCls and (Shape.NodeType = 'declClass') then
          NotePlainAncestor(Nm, Shape);
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectRecordTypes(N.NamedChild(I), ARecords, AClasses);
  end; // procedure

  { 2.5 FPFIX25-1: the routine header `TOwner.Name` names a class of this file whose every declaration has a plain
    ancestor (see NotePlainAncestor). Called for a constructor / destructor keyword only. }
  function OwnerHasPlainAncestor(const AHdr: TTSNode): Boolean;
  var
    IsPlain: Boolean;
  begin
    var OwnN: TTSNode:= AHdr.ChildByField('name');
    Result:= (not OwnN.IsNull) and (OwnN.NodeType = 'genericDot')
      and PlainClasses.TryGetValue(BareTypeName(SrcText(OwnN.ChildByField('lhs'), Src)), IsPlain) and IsPlain;
  end; // function

  procedure CheckProc(const ADefProc: TTSNode);  // dl:ok too-many-exit-points@3471, cyclomatic-complexity@c79d -- REVIEWED 2026-12-23 FPFIX25-1: 9 Exit statements and cyclomatic 32 (was 30) after the plain-ancestor (TObject / TInterfacedObject) guard; same deferral. INT-164 FIX-B: 8 Exit statements (one more guard clause: record ctor); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    Hdr  : TTSNode     ;
    Body : TTSNode     ;
    I    : Integer     ;
    Kind : string      ;
    IsCtor: Boolean    ;
    IsDtor: Boolean    ;
    P    : TTSPoint    ;
    F    : TLintFinding;
  begin
    Hdr:= ADefProc.ChildByField('header');
    if Hdr.IsNull then Exit;
    IsCtor:= False;
    IsDtor:= False;
    for I:= 0 to Hdr.ChildCount - 1 do
    begin
      Kind:= Hdr.Child(I).NodeType;
      if Kind = 'kConstructor' then IsCtor:= True
      else if Kind = 'kDestructor' then IsDtor:= True
      else if Kind = 'kClass' then Exit; { class constructor/destructor -> no inherited }
    end;
    { v151: AfterConstruction / BeforeDestruction are the construction and
      destruction hooks of TObject; an override that skips inherited skips the
      ancestor's part (a form's OnCreate / OnDestroy, a component's loading
      state). Reported under the ctor / dtor ids; the fixers decline them (they
      only act on a constructor / destructor keyword). }
    var HookName: string:= '';
    if not (IsCtor or IsDtor) then
    begin
      var NmN: TTSNode:= Hdr.ChildByField('name');
      if (not NmN.IsNull) and (NmN.NodeType = 'genericDot') then
        HookName:= SrcText(NmN.ChildByField('rhs'), Src);
      { BeforeDestruction leaves IsCtor False: the dtor id below }
      if SameText(HookName, 'AfterConstruction') then IsCtor:= True
      else if not SameText(HookName, 'BeforeDestruction') then Exit;
    end;
    { INT-164 FIX-B: a record constructor has no inherited one -- records have no ancestor }
    if IsCtor and (HookName = '') then
    begin
      var QualN: TTSNode:= Hdr.ChildByField('name');
      if (not QualN.IsNull) and (QualN.NodeType = 'genericDot') then
      begin
        var Owner: string:= BareTypeName(SrcText(QualN.ChildByField('lhs'), Src));
        if RecordTypes.ContainsKey(Owner) and not ClassTypes.ContainsKey(Owner) then Exit;
      end;
    end;
    { 2.5 FPFIX25-1: a constructor / destructor of a class whose direct ancestor (declared in this file) is
      TObject or TInterfacedObject: the inherited Create / Destroy is empty. Hooks (AfterConstruction /
      BeforeDestruction) stay reported: TInterfacedObject's hooks run the reference count. }
    if (HookName = '') and OwnerHasPlainAncestor(Hdr) then Exit;
    Body:= ADefProc.ChildByField('body');
    if Body.IsNull then Exit;
    if Body.NodeType = 'asm' then Exit;
    { F1: a delegating constructor leaves ancestor init to its target }
    if HasInherited(Body) or (IsCtor and (HookName = '') and DelegatesToOwnCtor(Body)) then Exit;
    { a hook that runs its own reference count (the TInterfacedObject idiom, copied
      into a class with another ancestor) replaces TObject's empty hook on purpose }
    if (HookName <> '') and ContainsText(SrcText(Body, Src), 'RefCount') then Exit;
    P:= Hdr.StartPoint;
    F:= Default(TLintFinding);
    F.Severity:= 'warning';
    if HookName <> '' then
    begin
      F.RuleId := if IsCtor then 'missing-inherited-ctor' else 'missing-inherited-dtor';
      F.Message:= Format('%s override does not call inherited -- the ancestor''s part of the object''s '
        + '%s is skipped', [HookName, if IsCtor then 'construction' else 'destruction']);
    end
    else if IsCtor then
    begin
      F.RuleId := 'missing-inherited-ctor';
      F.Message:= 'Constructor does not call inherited -- ancestor initialization may be skipped';
    end
    else
    begin
      F.RuleId := 'missing-inherited-dtor';
      F.Message:= 'Destructor does not call inherited -- ancestor cleanup may be skipped (resource leak)';
    end;
    F.FilePath:= AFile;
    F.StartLine:= Integer(P.Row   ) + 1;
    F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
    F.EndLine:= F.StartLine;
    F.EndCol := F.StartCol + 5;
    Findings.Add(F);
  end; // procedure

  procedure Visit(const N: TTSNode);
  var
    I: Integer;
  begin
    if N.IsNull or (Findings.Count >= 100) then Exit;
    if N.NodeType = 'defProc' then CheckProc(N);
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  RecordTypes:= TDictionary<string, Boolean>.Create;
  ClassTypes:= TDictionary<string, Boolean>.Create;
  PlainClasses:= TDictionary<string, Boolean>.Create;
  try
    CollectRecordTypes(PF.Tree.RootNode, RecordTypes, ClassTypes);
    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    PlainClasses.Free;
    ClassTypes.Free;
    RecordTypes.Free;
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckControlFlowInFinally(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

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

  { Is this statement an Exit/Break/Continue/Halt? (raise is handled by the
    separate raise-in-finally rule.) }
  function IsCtrlFlow(const Stmt: TTSNode; AInLoop: Boolean): Boolean;  // dl:ok param-name-prefix@e59d -- REVIEWED 2026-11-21 SLZ-S04 (re-hashed 2026-12-23 FPFIX25-1: AInLoop added, Stmt unchanged): design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    Inner : TTSNode;
    Entity: TTSNode;
    Nm    : string ;
  begin
    Result:= False;
    if (Stmt.IsNull) or (Stmt.NodeType <> 'statement') or (Stmt.NamedChildCount = 0) then Exit;
    Inner:= Stmt.NamedChild(0);
    if Inner.NodeType = 'identifier' then
    begin
      Nm:= LowerCase(NodeStr(Inner));
      { 2.5 FPFIX25-1: Break / Continue of a loop inside the finally body never leaves the finally }
      Result:= (Nm = 'exit') or (Nm = 'halt') or (not AInLoop and ((Nm = 'break') or (Nm = 'continue')));
    end
    else if Inner.NodeType = 'exprCall' then
    begin
      Entity:= Inner.ChildByField('entity');
      if (not Entity.IsNull) and (Entity.NodeType = 'identifier') then
      begin
        Nm:= LowerCase(NodeStr(Entity));
        Result:= (Nm = 'exit') or (Nm = 'halt');
      end;
    end;
  end; // function

  procedure SearchFinally(const N: TTSNode; AInLoop: Boolean);
  var
    I: Integer     ;
    P: TTSPoint    ;
    F: TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 100) then Exit;
    if N.NodeType = 'try' then Exit; { nested try handled on its own }
    if IsCtrlFlow(N, AInLoop) then
    begin
      P:= N.StartPoint;
      F:= Default(TLintFinding);
      F.RuleId  := 'control-flow-in-finally';
      F.Severity:= 'warning';
      F.Message := 'Exit/Break/Continue/Halt in a finally block silently discards any exception currently propagating -- move it out of the finally';
      F.FilePath:= AFile;
      F.StartLine:= Integer(P.Row   ) + 1;
      F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
      F.EndLine:= F.StartLine;
      F.EndCol := F.StartCol + 1;
      Findings.Add(F);
      Exit;
    end;
    var InLoop: Boolean:= AInLoop or (N.NodeType = 'for') or (N.NodeType = 'foreach') or (N.NodeType = 'while')
      or (N.NodeType = 'repeat');
    for I:= 0 to N.ChildCount - 1 do SearchFinally(N.Child(I), InLoop);
  end; // procedure

  procedure Visit(const N: TTSNode);
  var
    I        : Integer;
    InFinally: Boolean;
    C        : TTSNode;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'try' then
    begin
      InFinally:= False;
      for I:= 0 to N.ChildCount - 1 do
      begin
        C:= N.Child(I);
        if C.NodeType = 'kFinally' then InFinally:= True
        else if InFinally and (C.NodeType = 'statements') then SearchFinally(C, False);
      end;
    end;
    for I:= 0 to N.ChildCount - 1 do Visit(N.Child(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckRoutineMetrics(const AFile: string; AMaxParams, AMaxLocals, AMaxLines, AMaxNesting: Integer): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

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

  { 2.9: the different names of the inline variables (`var X:= ..`, `var X: T`, `for var X ..`) below N, without the
    routines and anonymous methods in it. Two blocks that both declare I count as one name. }
  procedure CollectInlineNames(const N: TTSNode; ANames: TDictionary<string, Boolean>);
  var
    I, First: Integer;
  begin
    if N.IsNull or (N.NodeType = 'defProc') or (N.NodeType = 'lambda') then Exit;
    if (N.NodeType = 'varDef') or (N.NodeType = 'varAssignDef') then
    begin
      First:= if N.ChildByField('type').IsNull then MaxInt else Integer(N.ChildByField('type').StartByte);
      for I:= 0 to N.NamedChildCount - 1 do
        if (N.NamedChild(I).NodeType = 'identifier') and (Integer(N.NamedChild(I).StartByte) < First) then
          ANames.AddOrSetValue(LowerCase(NodeStr(N.NamedChild(I))), True);
      Exit;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectInlineNames(N.NamedChild(I), ANames);
  end;

  function CountInlineNames(const N: TTSNode): Integer;
  var
    Names: TDictionary<string, Boolean>;
  begin
    Names:= TDictionary<string, Boolean>.Create;
    try
      CollectInlineNames(N, Names);
      Result:= Names.Count;
    finally
      Names.Free;
    end;
  end;

  { Counts the declared names in a declArgs/declVars container (handles 'A, B: T'
    multi-name items by counting identifiers that precede the item's 'type' field). }
  function CountNames(const ADecls: TTSNode; const AItemKind: string): Integer;
  var
    I, J     : Integer;
    Item     : TTSNode;
    TypeNode : TTSNode;
    NameId   : TTSNode;
    TypeStart: Integer;
  begin
    Result:= 0;
    if ADecls.IsNull then Exit;
    for I:= 0 to ADecls.NamedChildCount - 1 do
    begin
      Item:= ADecls.NamedChild(I);
      if Item.NodeType <> AItemKind then Continue;
      TypeNode:= Item.ChildByField('type');
      TypeStart:= if TypeNode.IsNull then MaxInt else Integer(TypeNode.StartByte);
      for J:= 0 to Item.NamedChildCount - 1 do
      begin
        NameId:= Item.NamedChild(J);
        if (NameId.NodeType = 'identifier') and (Integer(NameId.StartByte) < TypeStart) then Inc(Result);
      end;
    end;
  end;

  { Deepest nesting of control structures within N. }
  { AN ELSE-IF CHAIN IS ONE LEVEL, NOT ONE LEVEL PER BRANCH.

    Delphi has no `elif`, so `if A then .. else if B then .. else if C then ..`
    can only be spelled as an if nested in the else of the previous if, and the
    grammar represents exactly that: ifElse(A, .., ifElse(B, .., ifElse(C, ..))).
    Counting one level per if-node therefore measures the SPELLING, not the
    shape of the code -- a flat dispatch table reads as a staircase.

    Measured before this change (drag-lint on its own source): ParseArgs "nests
    control structures 141 deep", Run 84. Those two routines are argument
    dispatchers -- every branch is at the same logical level and none is inside
    another. A generated chain scaled exactly 1:1: 6 branches -> 6, 8 -> 8,
    12 -> 12, 20 -> 20. At the default threshold of 5 that makes the rule fire on
    any dispatcher with six arms, which is most of them, and the advice it gives
    ("flatten with early exits") cannot be followed because there is nothing
    nested to flatten.

    So: descending into the ELSE branch does not deepen when that branch is
    itself an if -- it is the next arm of the same chain. Every other descent,
    including into the THEN branch, still deepens, which is what keeps genuine
    nesting (six ifs down the then side) firing at 6.

    Identity by StartPoint rather than node equality: two children of one parent
    cannot begin at the same row and column, and TTSNode exposes no equality
    operator. The same chain-walking shape is already used by
    DeadCodeChecks' repeated-else-if-condition check. }
  function MaxNest(const N: TTSNode; ADepth: Integer; AInExpr: Boolean): Integer;
  var
    I, D, M    : Integer;
    Inc1       : Integer;
    C   : TTSNode;
    ChildDepth : Integer;
  begin
    Result:= ADepth;
    if N.IsNull then Exit;
    { 'exprIf', NOT 'ifElse'. An if WITH an else parses as `exprIf` in this
      grammar; there is no `ifElse` node at all, so the old list counted the
      plain `if` form and scored the else form ZERO. One trailing else on the
      innermost statement therefore cost a whole level: a routine nested 6 deep
      measured 5 and, against the default max of 5, said nothing. Measured
      2026-08-16 with three routines side by side -- six plain ifs fired "6
      deep", seven fired "7 deep", and six whose innermost was
      `if A6 then Go1 else Go2` was SILENT.
      The dead `ifElse` branch is removed rather than kept alongside: a
      condition keyed on a node type the grammar never produces reads as
      coverage that does not exist. (Same family as the kAt/kVar/exprIf
      "keywords are NAMED nodes" bugs already fixed in this tree.)
      See docs\INBOX-deep-nesting-silent-on-trailing-else-call.md.
      GRAMMAR v1.4.4 (PR #2, wave 147): a STATEMENT if-with-else now parses as
      ifElse (prec.dynamic), exprIf is left to the if-EXPRESSION. Both count,
      so trees from either grammar measure the same; run_deep_nesting_else_forms
      went RED on the v1.4.4 DLL with exprIf alone.
      1.51.1 (Y2, docs\INBOX-yadf-fp-hunt-151.md FP-2): CONTROL STATEMENTS only. An
      exprIf inside an expression (`X:= if A then 1 else 2`, an argument) is the
      Delphi 13 conditional expression -- it has no statement body and is not a
      level. AInExpr is set once the walk descends through an assignment or any
      expr* node that is not itself a statement-level exprIf, so a statement
      exprIf of a pre-v1.4.4 tree still counts.
      1.51.1 (Y3, FP-3): try..finally is resource protection (the house standard
      requires it for every resource) and is not a level; try..except still is,
      as in Sonar's cognitive complexity (catch counts, finally does not). }
    Inc1:= 0;
    if MatchStr(N.NodeType, ['if', 'ifElse', 'while', 'for', 'foreach', 'repeat', 'case', 'with']) then { 2.8: foreach = for..in }
      Inc1:= 1
    else if (N.NodeType = 'exprIf') and not AInExpr then
      Inc1:= 1
    else if N.NodeType = 'try' then
      for I:= 0 to N.ChildCount - 1 do
        if N.Child(I).NodeType = 'kExcept' then
        begin
          Inc1:= 1;
          Break;
        end;
    { A block / statement list resets the flag: an anonymous method's body sits
      inside an expression but its statements are real control flow. }
    var KidsInExpr: Boolean:= AInExpr or (N.NodeType = 'assignment') or
      ((Inc1 = 0) and N.NodeType.StartsWith('expr'));
    if (N.NodeType = 'block') or (N.NodeType = 'statements') or (N.NodeType = 'statement') then
      KidsInExpr:= False;

    { The else BRANCH is the child immediately after the kElse keyword --
      exprIf's children are positional (kIf, cond, kThen, then, kElse, else) and
      expose no 'else' field, so ChildByField('else') returned null and the
      chain guard never fired even when the node type matched. Locate it by
      index instead. }
    var ElseIdx: Integer:= -1;
    if Inc1 = 1 then
      for I:= 0 to N.ChildCount - 1 do
        if N.Child(I).NodeType = 'kElse' then begin ElseIdx:= I + 1;
        Break; end;

    M:= ADepth;
    for I:= 0 to N.ChildCount - 1 do
    begin
      C:= N.Child(I);
      ChildDepth:= ADepth + Inc1;
      { `else if ...` is a CHAIN, not deeper nesting -- flattening it is not what
        the rule is asking for, and counting it would make any long dispatch
        chain look pathological. }
      if (I = ElseIdx) and (not C.IsNull) and
         ((C.NodeType = 'if') or (C.NodeType = 'exprIf') or (C.NodeType = 'ifElse')) then
        ChildDepth:= ADepth;   { chain continuation -- same logical level }
      D:= MaxNest(C, ChildDepth, KidsInExpr);
      if D > M then M:= D;
    end;
    Result:= M;
  end;

  procedure CheckProc(const ADefProc: TTSNode);
  var
    Hdr  : TTSNode     ;
    Args : TTSNode     ;
    Loc  : TTSNode     ;
    Body : TTSNode     ;
    Nm   : TTSNode     ;
    Name : string      ;
    NP   : Integer     ;
    NL   : Integer     ;
    Lines: Integer     ;
    Nest : Integer     ;
    HP   : TTSPoint    ;

    { AMetric is the MEASURED VALUE the message quotes -- the parameter count,
      the local count, the body line span, the nesting depth. It rides on the
      finding so a `dl:ok` review of this routine can be bound to the number it
      was granted for; see TLintFinding.Metric. }
    procedure Emit(const AId, AMsg: string; AMetric: Integer);
    begin
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId  := AId;
      F.Severity:= 'info';
      F.Message := AMsg;
      F.Metric  := AMetric;
      F.FilePath:= AFile;
      F.StartLine:= Integer(HP.Row   ) + 1;
      F.StartCol := TAstParseCache.CharCol(AFile, HP); { 1.52 BK-COLS2: character column }
      F.EndLine:= F.StartLine;
      F.EndCol := F.StartCol + 1;
      Findings.Add(F);
    end;

  begin
    Hdr:= ADefProc.ChildByField('header');
    if Hdr.IsNull then Exit;
    HP:= Hdr.StartPoint;
    Name:= '';
    Nm:= Hdr.ChildByField('name');
    if not Nm.IsNull then Name:= NodeStr(Nm);

    Args:= Hdr.ChildByField('args');
    NP:= CountNames(Args, 'declArg');
    if (AMaxParams > 0) and (NP > AMaxParams) then
      Emit('too-many-parameters', Format('Routine %s has %d parameters (max %d) -- consider grouping into a record', [Name, NP, AMaxParams]), NP);

    Loc:= ADefProc.ChildByField('local');
    NL:= CountNames(Loc, 'declVar');
    if AMaxLocals > 0 then Inc(NL, CountInlineNames(ADefProc.ChildByField('body')));
    if (AMaxLocals > 0) and (NL > AMaxLocals) then
      Emit('too-many-locals', Format('Routine %s declares %d local variables (max %d) -- consider extracting sub-routines', [Name, NL, AMaxLocals]), NL);

    Body:= ADefProc.ChildByField('body');
    if not Body.IsNull then
    begin
      Lines:= Integer(Body.EndPoint.Row) - Integer(Body.StartPoint.Row) + 1;
      if (AMaxLines > 0) and (Lines > AMaxLines) then
        Emit('method-too-long', Format('Routine %s body is %d lines (max %d) -- consider breaking it up', [Name, Lines, AMaxLines]), Lines);
      Nest:= MaxNest(Body, 0, False);
      if (AMaxNesting > 0) and (Nest > AMaxNesting) then
        Emit('deep-nesting', Format('Routine %s nests control structures %d deep (max %d) -- flatten with early exits or sub-routines', [Name, Nest, AMaxNesting]), Nest);
    end;
  end; // procedure

  procedure Visit(const N: TTSNode);
  var
    I: Integer;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.NodeType = 'defProc' then CheckProc(N);
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

type
  { 2.5 PROFILECERT26: the rules CheckTypeAware emits (TA_RULE_IDS spells them); only the last one is gated, see AKeep. }
  TTaRule = (taExhaustiveEnumCase, taFloatEquality, taStringEquality, taLengthZeroCompare, taFreeAndNilOnInterface,
    taWin64PointerCast, taNativeIntTruncation, taRedundantCast, taUnsafeTypecast, taLossyCast, taAbstractInstantiation,
    taInterfaceObjectMixing);

const
  TA_RULE_IDS: array[TTaRule] of string = (
    'exhaustive-enum-case', 'float-equality-comparison', 'string-equality-comparison',
    'length-zero-compare', 'freeandnil-on-interface', 'win64-pointer-cast',
    'nativeint-truncation', 'redundant-cast', 'unsafe-typecast-without-is', 'lossy-cast',
    'abstract-method-instantiation', 'interface-object-mixing');
  TA_MAX_PER_RULE = 200; { findings one rule of the CheckTypeAware walk reports per file }

var
  { 2.5 PROFILECERT26: CheckTypeAware calls that entered each rule's work; interlocked. }
  GTaEntered: array[TTaRule] of Integer;

class function TAstChecker.TypeAwareRuleEnteredFiles(const ARuleId: string): Integer;
begin
  Result:= 0;
  for var R: TTaRule:= Low(TTaRule) to High(TTaRule) do
    if SameText(TA_RULE_IDS[R], ARuleId) then Exit(GTaEntered[R]);
end;

class procedure TAstChecker.ResetTypeAwareCounters;
begin
  FillChar(GTaEntered, SizeOf(GTaEntered), 0);
end;

{ 2.9: Integer(P2) - Integer(P1), the distance of two addresses: the low halves give it right for less than 2 GB.
  Integer(P) - SizeOf(T) is an address. }
function IsCastDifference(const ACast: TTSNode; const ASrc: TBytes): Boolean;
const
  INT_TYPES: array[0..9] of string = ('Integer', 'Cardinal', 'LongInt', 'LongWord', 'DWORD', 'UINT', 'NativeInt', 'NativeUInt', 'Int64', 'UInt64');

  function IsIntegerCast(const ACall: TTSNode): Boolean;
  begin
    var Ent: TTSNode:= ACall.ChildByField('entity');
    Result:= (ACall.NodeType = 'exprCall') and (Ent.NodeType = 'identifier')
      and MatchText(TSourcePage.ByteText(ASrc, Ent.StartByte, Ent.EndByte - Ent.StartByte), INT_TYPES);
  end;

begin
  var Up: TTSNode:= ACast.Parent;
  Result:= (not Up.IsNull) and (Up.NodeType = 'exprBinary') and (Up.ChildByField('operator').NodeType = 'kSub')
    and IsIntegerCast(Up.ChildByField('lhs')) and IsIntegerCast(Up.ChildByField('rhs'));
end;

{ 2.8 PREC28-B: Cardinal(P) mod 16 asks for the alignment: the low half answers it on every platform. }
function OnlyLowBitsUsed(const ACast: TTSNode): Boolean;
begin
  var Up: TTSNode:= ACast.Parent;
  Result:= (not Up.IsNull) and (Up.NodeType = 'exprBinary') and (Up.ChildByField('operator').NodeType = 'kMod')
    and (Up.ChildByField('lhs') = ACast);
end;

{ 2.8 PREC28-B: 'if not Assigned(P) then Exit(Integer(P))' casts nil, 'if IS_INTRESOURCE(P) then Id := Integer(P)' a
  number: the cast loses nothing. ACond is the condition of an if around the cast, AArg the value that is cast. }
function CastsNoAddress(const ACond, AArg: string): Boolean;
begin
  var Value: string:= TRegEx.Escape(Trim(AArg));
  Result:= TRegEx.IsMatch(ACond, '^\s*(not\s+Assigned\s*\(\s*' + Value + '\s*\)|' + Value + '\s*=\s*nil|\w*Is_?IntResource\s*\(\s*' + Value + '\s*\))\s*$',
    [roIgnoreCase]);
end;

{ PREC28-B: True when the byte offset stands in a conditional branch that only a 32-bit compiler builds: the part under
  a CPU32 / CPUX86 / WIN32 test, or the ELSE part of a CPU64 / CPUX64 / WIN64 test. A pointer fits an Integer there. }
function InNarrowBranch(const ASrc: TBytes; AOffset: Cardinal): Boolean;
const
  { comments and strings come first: a directive that is only mentioned there switches nothing }
  DIRECTIVE  = '//[^\r\n]*|\(\*.*?\*\)|\{(?!\$)[^}]*\}|''[^''\r\n]*''|\{\$(IFDEF|IFNDEF|IFOPT|IFEND|IF|ELSEIF|ELSE|ENDIF)\b([^}]*)\}';
  WIDE_NAME  = '^\s*(DEFINED\s*\(\s*)?(CPUX64|CPU64BITS|CPU64|WIN64)\s*\)?\s*$';
  NARROW_NAME= '^\s*(DEFINED\s*\(\s*)?(CPUX86|CPU32BITS|CPU32|CPU386|WIN32)\s*\)?\s*$';
type
  TWidth = (twAny, twNarrow, twWide);
begin
  Result:= False;
  if AOffset > Cardinal(Length(ASrc)) then Exit;
  var Open: TStack<TWidth>:= TStack<TWidth>.Create;
  try
    for var M: TMatch in TRegEx.Matches(TSourcePage.ByteText(ASrc, 0, Integer(AOffset)), DIRECTIVE, [roIgnoreCase, roSingleLine]) do
    begin
      if not M.Value.StartsWith('{$') then Continue;
      var Word: string:= UpperCase(M.Groups[1].Value);
      if MatchStr(Word, ['ENDIF', 'IFEND']) then
      begin
        if Open.Count > 0 then Open.Pop;
        Continue;
      end;
      if MatchStr(Word, ['ELSE', 'ELSEIF']) then
      begin
        if Open.Count = 0 then Continue;
        var Before: TWidth:= Open.Pop;
        Open.Push(if Before = twWide then twNarrow else if Before = twNarrow then twWide else twAny);
        Continue;
      end;
      var Width: TWidth:= if TRegEx.IsMatch(M.Groups[2].Value, WIDE_NAME, [roIgnoreCase]) then twWide  // dl:ok regex-created-in-loop@aa31 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
        else if TRegEx.IsMatch(M.Groups[2].Value, NARROW_NAME, [roIgnoreCase]) then twNarrow else twAny;  // dl:ok regex-created-in-loop@15b9 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
      if (Word = 'IFNDEF') and (Width <> twAny) then Width:= if Width = twWide then twNarrow else twWide;
      Open.Push(Width);
    end;
    for var W: TWidth in Open do
      if W = twNarrow then Exit(True);
  finally
    Open.Free;
  end;
end;

{ Which class descends from which: by the classes one file declares (each with its ancestor, lower case), and above them by the indexes. }
function DescendsIn(const AClasses: TDictionary<string, string>; const AStore, ALibStore: ISymbolStore; AFileId: Int64): TClassIsKindOf;
begin
  Result:=
    function(const AClass, AAncestor: string): Boolean
    begin
      var Name: string:= AClass;
      for var Step: Integer:= 1 to AClasses.Count + 1 do { a circle of names ends here }
      begin
        if Name = AAncestor then Exit(True);
        if not AClasses.ContainsKey(Name) then Break;
        Name:= AClasses[Name];
      end;
      Result:= ((AStore <> nil) and AStore.IsDescendantOf(Name, AAncestor, AFileId)) or ((ALibStore <> nil) and ALibStore.IsDescendantOf(Name, AAncestor, 0));
    end;
end;

class function TAstChecker.CheckTypeAware(const AFile: string; const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore; // dl:ok routine-nesting-depth@eba5 -- REVIEWED 2026-12-23 PROFILECERT26: the 31 nested routines predate this lane (it only added the AKeep parameter); hoisting them is a separate refactor
  const AKeep: TFunc<string, Boolean>): TArray<TLintFinding>;
var
  { 2.5 PROFILECERT26: the dual-handle pass runs (AKeep keeps interface-object-mixing); the walk's rules always run }
  KeepDual: Boolean;
  Src     : TBytes                    ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>       ;
  Reported: array[TTaRule] of Integer ; { 2.6 TYPEAWARECAP26: findings of the walk's rules so far, see AddCapped }
  TypeMap : TDictionary<string,string>;
  Tests   : TClassTests; { which 'x is TFoo' speaks for a cast }
  FileClasses: TDictionary<string,string>; { the classes this file declares -> first ancestor, lower case }
  FileUses: TArray<string>;
  FileTypes: TDictionary<string,Integer>; { 2.5 LOOKSLIKECLASS25: lower-cased names of the types this file declares }
  EnumMems: TDictionary<string,TStringList>; { v0.74: same-file enum type (lower) -> member names }
  Scopes  : TObjectList<TDictionary<string,string>>; { INLINEVAR-SCOPE: routine / block decl maps, innermost last }
  ScopeEnd: TObjectList<TDictionary<string,Int64>>;  { parallel: an inline var's statement end byte; empty for a routine }
  Reader  : TExprTypeReader;  { 1.45 la: F1 types of dotted / call operands; nil without a store (OperandType) }
  Origin  : TTextOrigin;      { FPFIX26-6: where the sides of a string comparison come from }
  Unseen  : TDictionary<string, TTypeCategory>; { 2.8: lower-cased type text -> its category in this file }

  { v11 (M1): the store's resolved category for a declared type text, or
    tcUnknown when there is no store / it can't resolve (caller then falls back
    to the name heuristic). }
  function CatOf(const T: string): TTypeCategory;
  begin
    if AStore = nil then Exit(tcUnknown);
    if Unseen.TryGetValue(LowerCase(T), Result) then Exit;
    Result:= CategoryInReach(AStore, T, AFileId); { 2.8: a type of the project that this file cannot see says nothing about T }
    Unseen.Add(LowerCase(T), Result);
  end;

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

  function IsFloatType(const T: string): Boolean;
  var
    L: string;
  begin
    L:= LowerCase(Trim(T));
    Result:= (L = 'single') or (L = 'double') or (L = 'extended') or (L = 'real') or (L = 'real48') or (L = 'tdatetime') or (L = 'tdate') or (L = 'ttime');
  end;

  function IsInterfaceType(const T: string): Boolean;
  var
    S: string;
  begin
    S:= Trim(T);
    Result:= (Length(S) >= 2) and (S[1] = 'I') and CharInSet(S[2], ['A'..'Z']);
  end;

  { Pointer-sized types whose value is truncated by a 32-bit cast on Win64.
    Conservative: 'Pointer' and P-prefix pointer types only (T-prefix is ambiguous --
    could be an int-sized enum/record -- so it is excluded to keep false positives low). }
  function IsPointerType(const T: string): Boolean;
  var
    S: string;
  begin
    S:= Trim(T);
    Result:= SameText(S, 'Pointer') or ((Length(S) >= 2) and (S[1] = 'P') and CharInSet(S[2], ['A'..'Z']));
  end;

  { v11 (M1): store category authoritative when known, name heuristic otherwise.
    This both catches non-conventional types (a non-I interface, an aliased float)
    and suppresses the heuristic's false positives (an I-prefixed class). }
  function TypeTextIsFloat(const T: string): Boolean;
  var C: TTypeCategory;
  begin
    C:= CatOf(T);
    Result:= if C <> tcUnknown then (C = tcFloat) else IsFloatType(T);
  end;

  function TypeTextIsInterface(const T: string): Boolean;
  var C: TTypeCategory;
  begin
    C:= CatOf(T);
    Result:= if C <> tcUnknown then (C = tcInterface) else IsInterfaceType(T);
  end;

  function TypeTextIsPointer(const T: string): Boolean;
  var C: TTypeCategory;
  begin
    C:= CatOf(T);
    Result:= if C <> tcUnknown then (C = tcPointer) else IsPointerType(T);
  end;

  { 2.7: an operand that is an address by its form alone: `@X`, or a value cast to a pointer type, `PChar(S)`. }
  function IsAddressOperand(const N: TTSNode): Boolean;
  begin
    if N.NodeType = 'exprUnary' then Exit(N.ChildByField('operator').NodeType = 'kAt');
    Result:= (N.NodeType = 'exprCall') and MatchText(NodeStr(N.ChildByField('entity')), ['Pointer', 'PChar', 'PWideChar', 'PAnsiChar', 'PByte']);
  end;

  { 2.9: AType is declared inside a class, and AUse stands in no method of that class or of a class that inherits or is
    nested there: the bare name does not reach it. }
  function IsNestedElsewhere(const AType: TSymbol; const AUse: TTSNode): Boolean;
  begin
    if AType.ParentId <= 0 then Exit(False);
    var Outer: TSymbol:= AStore.GetSymbolById(AType.ParentId);
    if Outer.Kind not in [skClass, skRecord, skInterface] then Exit(False);
    Result:= True;
    var Path: string:= '';
    var Up: TTSNode:= AUse.Parent;
    while not Up.IsNull do
    begin
      if Up.NodeType = 'defProc' then Path:= NodeStr(Up.ChildByField('header').ChildByField('name'));
      Up:= Up.Parent;
    end;
    var Owners: TArray<string>:= TRegEx.Replace(Path, '<[^.]*>|\s', '').Split(['.']);
    for var I: Integer:= 0 to High(Owners) - 1 do
    begin
      if SameText(Owners[I], TRegEx.Replace(Outer.Name, '<.*', '')) then Exit(False);  // dl:ok regex-created-in-loop@72d6 -- one or two names of a routine header
      for var Anc: TTypeAncestor in AStore.GetTransitiveAncestors(ClassInReach(AStore, Owners[I], AFileId).Id) do
        if Anc.SymbolId = Outer.Id then Exit(False);
    end;
  end;

  { 2.8 PREC28-B: ACast stands in the then branch of an if whose condition says that AArg holds no address. }
  function UnderGuard(const ACast: TTSNode; const AArg: string): Boolean;
  var
    Up, Below: TTSNode;
  begin
    Result:= False;
    Below:= ACast;
    Up:= ACast.Parent;
    while (not Up.IsNull) and (Up.NodeType <> 'defProc') do
    begin
      if MatchStr(Up.NodeType, ['if', 'ifElse', 'exprIf']) and (Up.ChildByField('then') = Below)
        and CastsNoAddress(NodeStr(Up.ChildByField('condition')), AArg) then Exit(True);
      Below:= Up;
      Up:= Up.Parent;
    end;
  end;

  { Intrinsic string types by name (no store needed). ShortString[n] handled via
    the 'string[' prefix. }
  function IsStringType(const T: string): Boolean;
  var
    L: string;
  begin
    L:= LowerCase(Trim(T));
    Result:= (L = 'string') or (L = 'ansistring') or (L = 'widestring')
          or (L = 'unicodestring') or (L = 'shortstring') or (L = 'utf8string')
          or (L = 'rawbytestring') or (Copy(L, 1, 7) = 'string[');
  end;

  { v0.67: operand resolves to a string -- store category authoritative when
    known, the intrinsic-string name heuristic otherwise. Backs the type-aware
    length-zero-compare: the X = '' / X <> '' suggestion is valid ONLY for strings;
    for dynamic arrays Length(X) = 0 is the idiomatic check with no clearer form. }
  function TypeTextIsString(const T: string): Boolean;
  var C: TTypeCategory;
  begin
    C:= CatOf(T);
    Result:= if C <> tcUnknown then (C = tcString) else IsStringType(T);
  end;

  { v0.71: a T-prefixed name that is plausibly a CLASS (reference) type -- excludes
    the well-known value/record/alias T-types where 'is'/'as' do not apply (a hard
    'value cast' like TDateTime(d) is not a downcast). Name-only heuristic for the
    no-store file-harness path; backs unsafe-typecast-without-is. When a store is
    present it is authoritative (tcClass). }
  function LooksLikeClassType(const T: string; pMayBeRoutine: Boolean = False): Boolean;
  var
    S, L: string;
    C   : TTypeCategory;

    { RF 2026-11-08 (146 t3): the component-library prefixes are lower-case after the T
      (TcxGrid, TdxBarManager, TfrmMain, TdlgFoo), so `S[2] in A..Z` never saw them. A short
      lower-case run (1..4) followed by an upper-case letter is the same shape; plain
      lower-case words (Trim, Trunc, Time) and the Try* routines have no such capital. }
    function LowerPrefixedClass: Boolean;
    const
      FIRST_PREFIX_CHAR = 2; { after the T }
      LAST_CAPITAL_AT   = 6; { 1..4 lower-case letters, then the capital }
      TRY_PREFIX        = 'Try';
    var
      I: Integer;
    begin
      I:= FIRST_PREFIX_CHAR;
      while (I <= Length(S)) and CharInSet(S[I], ['a'..'z']) do Inc(I);
      Result:= (I > FIRST_PREFIX_CHAR) and (I <= LAST_CAPITAL_AT) and (I <= Length(S)) and CharInSet(S[I], ['A'..'Z'])
               and not SameText(Copy(S, 1, Length(TRY_PREFIX)), TRY_PREFIX);
    end;
  begin
    S:= Trim(T);
    Result:= (Length(S) >= 2) and (S[1] = 'T') and (CharInSet(S[2], ['A'..'Z']) or LowerPrefixedClass);
    if not Result then Exit;
    C:= CatOf(S);
    { 2.5 LOOKSLIKECLASS25: the lower-case-prefix shape (TfrmMain, TcxGrid) is also the shape of an ordinary
      routine name (ThenAlwaysLeaves(G)), so where the name can be a call (pMayBeRoutine) the shape alone proves
      nothing: the index must know the name as a class, or this file must declare it as a type. A name read from a
      declaration is a type already. }
    if pMayBeRoutine and (not CharInSet(S[2], ['A'..'Z'])) and (C <> tcClass) and (not FileTypes.ContainsKey(LowerCase(S))) then
    begin
      Result:= False;
      Exit;
    end;
    if C <> tcUnknown then begin Result:= (C = tcClass);
    Exit; end;
    L:= LowerCase(S);
    if (L = 'tdatetime') or (L = 'tdate') or (L = 'ttime') or (L = 'tcolor')
    or (L = 'talphacolor') or (L = 'tpoint') or (L = 'tsize') or (L = 'trect')
    or (L = 'tsmallpoint') or (L = 'tguid') or (L = 'tbytes') or (L = 'tvalue')
    or (L = 'tpair') or (L = 'tdatetimefield')
    or (Copy(L, 1, 6) = 'tarray') or (Copy(L, 1, 5) = 'tproc') or (Copy(L, 1, 5) = 'tfunc') then
      Result:= False;
  end;

  { 1.44 lane rulesf1: the static type index fact F1 records for a name, which beats the
    flat TypeMap: the map cannot tell a local from the global of the same name another
    routine reads. False with no store, no table or no row: the map's answer stands. }
  function FactTypeOf(const AId: TTSNode; out ATypeLeaf: string): Boolean;
  begin
    Result:= RefStaticTypeAt(AStore, AFileId, Integer(AId.StartPoint.Row) + 1, TAstParseCache.CharCol(AFile, AId.StartPoint), NodeStr(AId), ATypeLeaf);
  end;


  { 2.5 LOOKSLIKECLASS25: collect the names of the types the file declares (declType nodes). }
  procedure CollectFileTypes(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declType' then
    begin
      var NameN: TTSNode:= N.ChildByField('name');
      if not NameN.IsNull then FileTypes.AddOrSetValue(LowerCase(Trim(NodeStr(NameN))), 1);
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do CollectFileTypes(N.NamedChild(I));
  end;

  { 2.18: the classes this file declares, lower case, each with its first ancestor, and the units it uses. }
  procedure CollectFileClasses(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'moduleName' then FileUses:= FileUses + [Trim(NodeStr(N))]
    else if N.NodeType = 'declType' then
    begin
      var Body: TTSNode:= N.ChildByField('type');
      if not Body.IsNull and (Body.NodeType <> 'declClass') and (Body.NamedChildCount > 0) then Body:= Body.NamedChild(0);
      if Body.IsNull or (Body.NodeType <> 'declClass') or not StartsText('class', Trim(NodeStr(Body))) then Exit;
      var Name: string:= LowerCase(Trim(NodeStr(N.ChildByField('name')))).Split(['<'])[0];
      var Ancestor: string:= 'tobject';
      for var I: Integer:= Integer(Body.NamedChildCount) - 1 downto 0 do
        if Body.NamedChild(I).NodeType = 'typeref' then Ancestor:= LowerCase(Trim(NodeStr(Body.NamedChild(I)))).Split(['<'])[0];
      { a forward declaration has no ancestor }
      if not FileClasses.ContainsKey(Name) or (Ancestor <> 'tobject') then FileClasses.AddOrSetValue(Name, Ancestor.Substring(Ancestor.LastIndexOf('.') + 1).Trim);
      Exit;
    end;
    for var I: Integer:= 0 to Integer(N.NamedChildCount) - 1 do CollectFileClasses(N.NamedChild(I));
  end;

  { One of the classes every Delphi has, whose unit this file uses. }
  function KnownClass(const AName: string): string;
  begin
    Result:= TKnownClasses.Find(FileUses, AName, 0);
  end;

  function IsClassName(const AName: string): Boolean;
  begin
    Result:= FileClasses.ContainsKey(LowerCase(AName)) or (KnownClass(AName) <> '') or (CatOf(AName) = tcClass);
  end;

  { 2.18: can a cast of an AFrom to ATo find another object? Told from the classes this file declares, from the index and from the
    classes every Delphi has; the shape of a name proves nothing. A class of this file is above no class of another unit, so a cast
    to it fails unless AFrom descends from it here. AIsReceiver: `TFoo(X).Bar`, which no value type allows for an object. }
  function CastCanFail(const AFrom, ATo: string; AIsReceiver: Boolean): Boolean;
  begin
    var Source: string:= LowerCase(Trim(AFrom));
    if Source = 'tobject' then Exit(AIsReceiver or IsClassName(ATo));
    if not IsClassName(ATo) or not IsClassName(Source) then Exit(False);
    var Steps: Integer:= FileClasses.Count;
    while FileClasses.ContainsKey(Source) and not SameText(Source, ATo) and (Steps >= 0) do
    begin
      Source:= FileClasses[Source];
      Dec(Steps);
    end;
    if SameText(Source, ATo) then Exit(False);
    if FileClasses.ContainsKey(LowerCase(ATo)) or (Source = 'tobject') then Exit(True);
    { both end in other units }
    if (KnownClass(Source) <> '') and (KnownClass(ATo) <> '') then Exit(not TKnownClasses.IsBase(ATo));
    Result:= ((AStore <> nil) and AStore.IsDescendantOf(ATo, Source, AFileId)) or ((ALibStore <> nil) and ALibStore.IsDescendantOf(ATo, Source, 0));
  end;

  { v0.74: collect same-file enum types -> member-name lists. A declType whose
    'type' child wraps a declEnum: name = declType.name, members = each
    declEnumValue's 'name'. Backs exhaustive-enum-case on the no-store path (the
    file harness); the store supplies cross-unit enums. }
  { recursively fill AOut with declEnumValue names if M's subtree contains a
    declEnum (the declEnum may be the 'type' field directly or nested in it). }
  function FindEnumMembers(const M: TTSNode; const AOut: TStringList): Boolean;
  var
    K     : Integer;
    ValN  : TTSNode;
    VNameN: TTSNode;
    VN    : string ;
  begin
    Result:= False;
    if M.IsNull then Exit;
    if M.NodeType = 'declEnum' then
    begin
      for K:= 0 to M.NamedChildCount - 1 do
      begin
        ValN:= M.NamedChild(K);
        if ValN.NodeType = 'declEnumValue' then
        begin
          VNameN:= ValN.ChildByField('name');
          if VNameN.IsNull and (ValN.NamedChildCount >= 1) then VNameN:= ValN.NamedChild(0);
          if not VNameN.IsNull then
          begin
            VN:= Trim(NodeStr(VNameN));
            if VN <> '' then AOut.Add(VN);
          end;
        end;
      end;
      Exit(True);
    end;
    for K:= 0 to M.ChildCount - 1 do
      if FindEnumMembers(M.Child(K), AOut) then Exit(True);
  end;

  procedure CollectEnums(const N: TTSNode);
  var
    I       : Integer ;
    NameN, TypeN: TTSNode;
    Members : TStringList;
    En      : string  ;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declType' then
    begin
      NameN:= N.ChildByField('name');
      TypeN:= N.ChildByField('type');
      if (not NameN.IsNull) and (not TypeN.IsNull) then
      begin
        En:= LowerCase(Trim(NodeStr(NameN)));
        if (En <> '') and (not EnumMems.ContainsKey(En)) then
        begin
          Members:= TStringList.Create;
          Members.CaseSensitive:= False;
          if FindEnumMembers(TypeN, Members) and (Members.Count > 0) then
            EnumMems.Add(En, Members)
          else
            Members.Free;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectEnums(N.NamedChild(I));
  end;

  { v0.74: enum member names for a declared type text -- the same-file map first,
    then the store (skEnum symbol -> its skEnumValue children). Returns nil when
    the type is not a known enum. The caller OWNS + frees the returned list. }
  function ResolveEnumMembers(const ATypeText: string): TStringList;
  var
    L   : string      ;
    Own : TStringList ;
  begin
    Result:= nil;
    L:= LowerCase(Trim(ATypeText));
    if L = '' then Exit;
    if EnumMems.TryGetValue(L, Own) then
    begin
      Result:= TStringList.Create;
      Result.CaseSensitive:= False;
      Result.AddStrings(Own);
      Exit;
    end;
    if AStore <> nil then
      for var S in NamedInReach(AStore, AFileId, Trim(ATypeText)) do
        if S.Kind = skEnum then
        begin
          Result:= TStringList.Create;
          Result.CaseSensitive:= False;
          for var K in AStore.FindAllChildSymbols(S.Id) do
            if K.Kind = skEnumValue then Result.Add(K.Name);
          Break;
        end;
  end;

  { INLINEVAR-SCOPE (1.41): the declared type of identifier AId as seen from
    where it stands. The innermost enclosing block's inline vars (declared
    above the use) and routine's params + var-section locals answer first;
    only a name no enclosing scope declares falls back to the flat file map.
    Before this, two same-name declarations of different types ANYWHERE in the
    file made the name AMBIGUOUS_DECL_TYPE for every use, silencing the type
    rules file-wide. }
  function LookupType(const AId: TTSNode; out AType: string): Boolean;
  var
    K   : Integer;
    Name: string ;
    Ends: Int64  ;
  begin
    Name:= LowerCase(NodeStr(AId));
    for K:= Scopes.Count - 1 downto 0 do
      if Scopes[K].TryGetValue(Name, AType) and ((not ScopeEnd[K].TryGetValue(Name, Ends)) or (Ends <= Int64(AId.StartByte))) then Exit(True);
    Result:= TypeMap.TryGetValue(Name, AType);
  end;

  { Pushes the declaration scope N opens, if any: a routine's params + var
    sections, or a block's inline vars (`var X: T;` and the `var X: T := v`
    lhs of an assignment). Returns True when it pushed. }
  function PushScope(const N: TTSNode): Boolean;
  var
    Decls: TDictionary<string,string>;
    Ends : TDictionary<string,Int64> ;
    J    : Integer;
    Kid  : TTSNode;
    One  : TDictionary<string,string>;
  begin
    Result:= False;
    if N.NodeType = 'defProc' then
    begin
      Decls:= TDictionary<string,string>.Create;
      CollectDeclTypes(N, Src, Decls, False);
      Scopes.Add(Decls);
      ScopeEnd.Add(TDictionary<string,Int64>.Create);
      Exit(True);
    end;
    if N.NodeType <> 'block' then Exit;
    { owned by the scope lists from creation; an empty block's pair is popped below }
    Decls:= TDictionary<string,string>.Create;
    Scopes.Add(Decls);
    Ends:= TDictionary<string,Int64>.Create;
    ScopeEnd.Add(Ends);
    for J:= 0 to N.NamedChildCount - 1 do
    begin
      Kid:= N.NamedChild(J);
      var EndAt: Int64:= Kid.EndByte;
      if Kid.NodeType = 'assignment' then Kid:= Kid.ChildByField('lhs');
      if Kid.IsNull or ((Kid.NodeType <> 'varDef') and (Kid.NodeType <> 'varAssignDef')) then Continue;
      One:= TDictionary<string,string>.Create;
      try
        CollectDeclTypes(Kid, Src, One, True);
        for var Pair in One do
        begin
          { a block that redeclares a name with another type is ambiguous only inside that block }
          var Prior: string;
          if Decls.TryGetValue(Pair.Key, Prior) and (not SameText(Prior, Pair.Value)) then
            Decls.AddOrSetValue(Pair.Key, AMBIGUOUS_DECL_TYPE)
          else Decls.AddOrSetValue(Pair.Key, Pair.Value);
          if not Ends.ContainsKey(Pair.Key) then Ends.Add(Pair.Key, EndAt);
        end;
      finally
        One.Free;
      end;
    end;
    if Decls.Count = 0 then
    begin
      Scopes.Delete(Scopes.Count - 1);
      ScopeEnd.Delete(ScopeEnd.Count - 1);
      Exit;
    end;
    Result:= True;
  end;

  { 2.8 PREC28-B: `with Message do F(TScrollCode(ScrollCode))`: the name may be a member of the with-expression, the file's
    type map knows only the parameter of that name elsewhere in this unit. }
  function InsideWithBody(const N: TTSNode): Boolean;
  begin
    var Up: TTSNode:= N;
    Result:= False;
    while not Up.IsNull and (Up.NodeType <> 'defProc') and not Result do
    begin
      Up:= Up.Parent;
      Result:= not Up.IsNull and (Up.NodeType = 'with')
        and (Up.ChildByField('body').IsNull or (N.StartByte >= Up.ChildByField('body').StartByte));
    end;
  end;

  { The statement N belongs to; N itself outside one. }
  function StatementOf(const N: TTSNode): TTSNode;
  begin
    Result:= N;
    var Up: TTSNode:= N.Parent;
    while not Up.IsNull do
    begin
      if MatchStr(Up.NodeType, ['block', 'defProc', 'lambda', 'try', 'case', 'for', 'foreach', 'repeat']) then Break;
      Result:= Up;
      if MatchStr(Up.NodeType, ['statement', 'assignment', 'if', 'ifElse', 'while']) then Break;
      Up:= Up.Parent;
    end;
  end;

  { 1.45 lane la (rows 1, 18-20): the type of an operand. The declared type of a plain
    identifier (LookupType) answers first, exactly as before; an identifier that map cannot
    type (no declaration, or AMBIGUOUS) and every dotted chain or call (`Rec.Total`,
    `Self.FItems`, `GetKind()`) ask the static-type fact F1 instead. No store, no ref_types
    table or no row: False, and the caller keeps what it did without a type. }
  function OperandType(const N: TTSNode; out AType: string): Boolean;
  begin
    AType:= '';
    Result:= False;
    if N.IsNull then Exit;
    if (N.NodeType = 'identifier') and LookupType(N, AType) and (AType <> AMBIGUOUS_DECL_TYPE) then Exit(True);
    AType:= '';
    Result:= (Reader <> nil) and ((N.NodeType = 'identifier') or (N.NodeType = 'exprDot') or (N.NodeType = 'exprCall'))
             and Reader.TypeLeafOf(N, AType);
  end;

  { 2.18: Stream.Read(Buffer, Count) and Stream.Write(..) return at most Count: a Count of 32 bits makes a result that fits in 32 bits,
    also where the compiler takes the overload that returns NativeInt. }
  function ReturnsAtMost32Bits(const N: TTSNode): Boolean;  // dl:ok too-many-exit-points@53ad -- one guard per syntax shape, each a one-line answer
  begin
    Result:= False;
    if (Reader = nil) or (N.NodeType <> 'exprCall') then Exit;
    var Args: TTSNode:= N.ChildByField('args');
    var Name: TTSNode:= N.ChildByField('entity');
    if Args.IsNull or Name.IsNull or (Args.NamedChildCount < 2) then Exit;
    var Cls: string:= '';
    if Name.NodeType = 'exprDot' then
    begin
      if not OperandType(Name.ChildByField('lhs'), Cls) then Exit;
      Name:= Name.ChildByField('rhs');
    end
    else
    begin
      var Proc: TTSNode:= N.Parent;
      while not Proc.IsNull and (Proc.NodeType <> 'defProc') do Proc:= Proc.Parent;
      if Proc.IsNull then Exit;
      Cls:= Trim(NodeStr(Proc.ChildByField('header').ChildByField('name')));
      Cls:= Copy(Cls, 1, LastDelimiter('.', Cls) - 1);
    end;
    if not MatchText(Trim(NodeStr(Name)), ['Read', 'Write']) or (Cls = '') then Exit;
    if not SameText(Cls, 'TStream') and (Reader.Descends(Cls, 'TStream') <> tdYes) then Exit;
    var Count: TTSNode:= Args.NamedChild(Args.NamedChildCount - 1);
    var CountType: string;
    if Count.NodeType = 'literalNumber' then Exit(True);
    Result:= OperandType(Count, CountType)
      and MatchText(Trim(CountType), ['Integer', 'Cardinal', 'Longint', 'LongWord', 'Word', 'SmallInt', 'Byte', 'FixedInt', 'FixedUInt', 'UInt32', 'Int32']);
  end;

  function OperandIsFloat(const N: TTSNode): Boolean;
  var
    T  : string;
    Txt: string;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = 'literalNumber' then
    begin
      Txt:= NodeStr(N);
      Result:= (Txt.Contains('.')) and (not Txt.Contains('$'));
    end
    else if OperandType(N, T) then Result:= TypeTextIsFloat(T)
    else if (AStore <> nil) and ((N.NodeType = 'exprDot') or (N.NodeType = 'exprCall')) and TypedTypeOfExpr(AStore, AFile, N, T) then
      Result:= TypeTextIsFloat(T); { 2.2 LSPS5 (R12): a DelphiLSP type for a member path or call the index cannot type }
  end;

  { A quoted string/char literal ('...' or #NN) can never be a float, so it forces
    string/char context. Guards float-equality against the flat (no-scope) type map
    mis-resolving a same-named variable to a float -- e.g. SS = '+' where another
    routine declares SS: Double (the documented heuristic limitation). }
  function OperandIsStringLiteral(const N: TTSNode): Boolean;
  var
    Txt: string;
  begin
    Result:= False;
    if N.IsNull then Exit;
    Txt:= Trim(NodeStr(N));
    Result:= (Txt <> '') and ((Txt[1] = '''') or (Txt[1] = '#'));
  end;

  { NOISEFIX-167: a numeric literal whose value is zero (0, 0.0, 00.00). Zero is exact
    in IEEE 754, so `X = 0` is the zero-means-unset sentinel idiom, not a rounding bug
    (ORM3 noise audit: 14 of 15 float-equality findings). Non-zero literals still count. }
  function OperandIsZeroLiteral(const N: TTSNode): Boolean;
  var
    Txt: string;
  begin
    Result:= False;
    if N.IsNull or (N.NodeType <> 'literalNumber') then Exit;
    Txt:= Trim(NodeStr(N));
    if Txt = '' then Exit;
    for var C in Txt do
      if not CharInSet(C, ['0', '.']) then Exit;
    Result:= True;
  end;

  { 2.9: the routine part N works AName out itself (Total:= A + 0.1), so a rounding error can stand in it. }
  function CalculatesName(const N: TTSNode; const AName: string): Boolean;
  begin
    if N.NodeType = 'assignment' then
    begin
      var Value: TTSNode:= N.ChildByField('rhs');
      while Value.NodeType = 'exprParens' do Value:= Value.NamedChild(0);
      if (Value.NodeType = 'exprBinary') and SameText(Trim(NodeStr(N.ChildByField('lhs'))), AName) then Exit(True);
    end;
    Result:= False;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if CalculatesName(N.NamedChild(I), AName) then Exit(True);
  end;

  { 2.8: a value that says 'none' (NullDate, NoValue, InvalidNumber): it is stored and compared, never computed. -1 is one
    where the routine declares AOther as a date or gives it that value itself; Slope = -1 compares a computed number. }
  function OperandIsMarkValue(const N, AOther: TTSNode): Boolean;
  begin
    if N.IsNull or AOther.IsNull then Exit(False);
    var Txt: string:= Trim(NodeStr(N));
    if Txt = '-1' then
    begin
      var Proc: TTSNode:= N;
      while (not Proc.IsNull) and (Proc.NodeType <> 'defProc') do Proc:= Proc.Parent;
      if Proc.IsNull then Exit(False);
      var Name: string:= Trim(NodeStr(AOther));
      var Dated: string:= if SameText(Name, 'Result') then '\)\s*' else '\b' + TRegEx.Escape(Name) + '\b[\w\s,]*';
      Exit(TRegEx.IsMatch(NodeStr(Proc), Dated + ':\s*(?:TDateTime|TDate|TTime)\b', [roIgnoreCase])
        or (TRegEx.IsMatch(NodeStr(Proc), '\b' + TRegEx.Escape(Name) + '\s*:=\s*-1\b', [roIgnoreCase]) and not CalculatesName(Proc, Name)));
    end;
    Result:= TRegEx.IsMatch(Txt, '^(?:\w+\.)?(?:Null|No|None|Empty|Invalid|Undefined|Unassigned)(?:Date|Time|DateTime|(?:Single|Double)?Value|Number|Double|Float|Real|Currency)?$')
      { 2.11: so do infinity, the ends of the range and UNDEFINED_DATETIME: no rounding leads to them. NaN is not among them:
        X = NaN is always False }
      or TRegEx.IsMatch(Txt, '^-?\s*(?:[\w.]+\.)?(?:(?:Positive|Negative|Neg)?Infinity|(?:Max|Min)(?:Double|Single|Extended|DateTime))$', [roIgnoreCase])
      or TRegEx.IsMatch(Txt, '^(?:\w+\.)?(?:NULL|NO|EMPTY|INVALID|UNDEFINED|UNASSIGNED)_(?:DATE|TIME|DATETIME|VALUE|NUMBER|DOUBLE|FLOAT)$');
  end;

  { 2.5 FPFIX25-1: a float = / <> whose exactness is the point, three shapes:
    (a) the routine IS the equality primitive: `Result:= A = B` where A and B are both parameters of the
        enclosing routine (AP_FP_Eq, C_Equal) -- its callers are where tolerance belongs. 2.6 FPFIX26-2: the old
        `FuncName:= A = B` counts too, and a routine NAMED as an equality test may compare members of its parameters
        and join the comparisons (`C_Equal:= (Z1.X = Z2.X) and (Z1.Y = Z2.Y)`); a limit test joined that way
        (`AtLimit:= (V = Lsl) or (V = Usl)`) stays reported;
    (b) the degenerate-range guard: the routine divides by the difference of the same two operands (`if Hi = Lo
        then Exit; ... / (Hi - Lo)`), so the compare exists to keep that divisor from being exactly zero;
    (c) a file time stamp compared with the stamp stored for it (TFile.GetLastWriteTime[Utc], FileAge):
        an identity test on a value that was copied, never computed. }
  function FloatEqIsExactByDesign(const ABin, L, R: TTSNode): Boolean;
  var
    OwnName: string; { the routine that compares, without its class }
    function EnclosingProc(const N: TTSNode): TTSNode;
    begin
      Result:= N.Parent;
      while (not Result.IsNull) and (Result.NodeType <> 'defProc') do Result:= Result.Parent;
    end;
    function IsStampCall(const N: TTSNode): Boolean;
    begin
      Result:= (not N.IsNull) and (N.NodeType = 'exprCall')
        and TRegEx.IsMatch(Trim(NodeStr(N.ChildByField('entity'))),
          '(?i)(^|\.)(GetLastWriteTime|GetCreationTime|GetLastAccessTime)(Utc)?$|^(FileAge|FileGetDate)$');
    end;
    function IsParamOf(const AProc, AId: TTSNode): Boolean;
    begin
      Result:= False;
      if AId.IsNull or (AId.NodeType <> 'identifier') then Exit;
      var Hdr: string:= NodeStr(AProc.ChildByField('header'));
      var Lp: Integer:= Pos('(', Hdr);
      var Rp: Integer:= LastDelimiter(')', Hdr);
      if (Lp = 0) or (Rp <= Lp) then Exit;
      Result:= TRegEx.IsMatch(Copy(Hdr, Lp + 1, Rp - Lp - 1), '(?i)(^|[^\w])' + TRegEx.Escape(Trim(NodeStr(AId))) + '([^\w]|$)');
    end;
    { a parameter, or a member path that starts at one: Z1.X }
    function IsParamPath(const AProc, AExpr: TTSNode): Boolean;
    begin
      var Root: TTSNode:= AExpr;
      while (not Root.IsNull) and (Root.NodeType = 'exprDot') do Root:= Root.ChildByField('lhs');
      Result:= IsParamOf(AProc, Root);
    end;
    { the comparison (with AJoined: an and / or of comparisons) is the whole value assigned to Result or to AOwnName }
    function IsResultOf(const AComparison: TTSNode; const AOwnName: string; AJoined: Boolean): Boolean;
    begin
      var Up: TTSNode:= AComparison.Parent;
      while (not Up.IsNull) and ((Up.NodeType = 'exprParens') or (AJoined and (Up.NodeType = 'exprBinary')
        and MatchStr(Up.ChildByField('operator').NodeType, ['kAnd', 'kOr']))) do Up:= Up.Parent;
      Result:= (not Up.IsNull) and (Up.NodeType = 'assignment') and MatchText(Trim(NodeStr(Up.ChildByField('lhs'))), ['Result', AOwnName]);
    end;
    { 2.9: one of the two values is worked out in this routine, so it is no plain copy }
    function IsCalculated(const AProc: TTSNode): Boolean;
    begin
      var Body: TTSNode:= AProc.ChildByField('body');
      Result:= (L.NodeType = 'exprBinary') or (R.NodeType = 'exprBinary')
        or CalculatesName(Body, Trim(NodeStr(L))) or CalculatesName(Body, Trim(NodeStr(R)));
    end;
    { 2.9: AKept is only ever stored, and one store takes AFrom: LPrevValue:= Value; .. if Value = LPrevValue asks "did it
      change since?", however Value was worked out in between. A number that is stored is no such state. }
    function IsKeptState(const AProc, AKept, AFrom: TTSNode): Boolean;
    begin
      var Body: TTSNode:= AProc.ChildByField('body');
      Result:= MatchStr(AKept.NodeType, ['identifier', 'exprDot']) and MatchStr(AFrom.NodeType, ['identifier', 'exprDot'])
        and not CalculatesName(Body, Trim(NodeStr(AKept)))
        and TRegEx.IsMatch(NodeStr(Body), '(?<![\w.])' + TRegEx.Escape(Trim(NodeStr(AKept))) + '\s*:=\s*' + TRegEx.Escape(Trim(NodeStr(AFrom))) + '\s*(;|\bend\b|\belse\b)', [roIgnoreCase]);
    end;
    { 2.9: ScaleBy:= New / Old, or 1 without an Old; if ScaleBy <> 1 then Scale. A factor of 1 changes nothing, so a near
      miss does no harm. As the end of a loop it does }
    function IsNeutralNumber: Boolean;
    begin
      var Up: TTSNode:= ABin.Parent;
      while MatchStr(Up.NodeType, ['exprBinary', 'exprParens', 'exprUnary']) do Up:= Up.Parent;
      Result:= (TRegEx.IsMatch(NodeStr(L), '^\s*1(\.0+)?\s*$') or TRegEx.IsMatch(NodeStr(R), '^\s*1(\.0+)?\s*$'))
        and not MatchStr(Up.NodeType, ['while', 'repeat']);
    end;
    { 2.9: the comparison is the condition of an if that makes the copy ACopy itself, or leaves before it }
    function IsChangeTest(const ACopy: string): Boolean;
    begin
      var Up: TTSNode:= ABin.Parent;
      while not MatchStr(Up.NodeType, ['if', 'ifElse', 'while', 'repeat', 'assignment', 'statement', 'defProc']) do Up:= Up.Parent;
      Result:= MatchStr(Up.NodeType, ['if', 'ifElse']) and (TRegEx.IsMatch(NodeStr(Up), ACopy, [roIgnoreCase])
        or TRegEx.IsMatch(NodeStr(Up.ChildByField('then')), '^\s*(begin\s+)?exit\b', [roIgnoreCase]));
    end;
    { 2.11: the last name of a path: LineSpacing of ASource.Info.LineSpacing, FScaleX and pScaleX as ScaleX }
    function MemberName(const AExpr: TTSNode; AOwnField: Boolean): string;
    begin
      if not MatchStr(AExpr.NodeType, ['identifier', 'exprDot']) then Exit('');
      Result:= Trim(NodeStr(AExpr));
      Result:= Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
      if AOwnField then Result:= TRegEx.Replace(Result, '^F_?(?=[A-Z])', '');
    end;
    { 2.11: one property of two objects (Target.LineSpacing = Source.LineSpacing, FScaleX = AInfo.ScaleX): "is it the same setting?"
      asks about two stored copies. Places in a drawing (P1.X = P2.X, A.Radius = B.Radius) and totals are worked out, unless one is the new
      value of a setter. A number that the routine also computes with (A.Net * A.Vat) is no setting either }
    function IsOnePropertyOfTwo(const AProc: TTSNode): Boolean;
    begin
      var OneOfThem: string:= '(?<![\w.])(?:' + TRegEx.Escape(Trim(NodeStr(L))) + '|' + TRegEx.Escape(Trim(NodeStr(R))) + ')(?![\w.])';
      if TRegEx.IsMatch(NodeStr(AProc.ChildByField('body')), OneOfThem + '\s*[-+*/]|[-+*/]\s*' + OneOfThem, [roIgnoreCase]) then Exit(False);
      var OfL: string:= MemberName(L, L.NodeType = 'identifier');
      { FieldByName('A').AsFloat = FieldByName('B').AsFloat: the name says how the value is read, not which value it is }
      if TRegEx.IsMatch(OfL, '^As(?:Float|Double|Single|Extended|Currency|DateTime|BCD|FMTBCD)$', [roIgnoreCase]) then Exit(False);
      if TRegEx.IsMatch(OfL, '^(?:[XYZ]|Center|Radius|Left|Top|Right|Bottom|Width|Height)$|Total|Sum|Average|Mean|Area|Length|Distance|Angle', [roIgnoreCase])
        and not (StartsText('Value.', Trim(NodeStr(L))) or StartsText('Value.', Trim(NodeStr(R)))) then Exit(False);
      Result:= (OfL <> '') and SameText(OfL, MemberName(R, R.NodeType = 'identifier')) and ((L.NodeType = 'exprDot') or (R.NodeType = 'exprDot'));
    end;
    { 2.11: both ends of one range: USL and LSL, AMax and AMin, HighLimit and LowLimit. They are the same number when the range was
      entered with one value, and that range is what the routine leaves out }
    function AreEndsOfOneRange: Boolean;
    const
      UPPER_ENDS: array[0..3] of string = ('max', 'upper', 'high', 'usl');
      LOWER_ENDS: array[0..3] of string = ('min', 'lower', 'low', 'lsl');
    begin
      var OfL: string:= LowerCase(MemberName(L, False));
      var OfR: string:= LowerCase(MemberName(R, False));
      Result:= False;
      if (OfL <> '') and (OfR <> '') then
        for var K: Integer:= Low(UPPER_ENDS) to High(UPPER_ENDS) do
          if (OfL.Contains(UPPER_ENDS[K]) and (OfL.Replace(UPPER_ENDS[K], LOWER_ENDS[K]) = OfR))
            or (OfR.Contains(UPPER_ENDS[K]) and (OfR.Replace(UPPER_ENDS[K], LOWER_ENDS[K]) = OfL)) then Exit(True);
    end;
    { 2.11: CMax:= Max(R, Max(G, B)); .. if R = CMax asks which of the values it is: Max and Min hand one of them back unchanged }
    function IsPickedFrom(const AProc, APicked, AFrom: TTSNode): Boolean;
    begin
      Result:= (APicked.NodeType = 'identifier') and MatchStr(AFrom.NodeType, ['identifier', 'exprDot'])
        and TRegEx.IsMatch(NodeStr(AProc.ChildByField('body')), '(?<![\w.])' + TRegEx.Escape(Trim(NodeStr(APicked)))
          + '\s*:=\s*(?:\w+\.)*(?:Max|Min)\s*\([^;]*(?<![\w.])' + TRegEx.Escape(Trim(NodeStr(AFrom))) + '(?![\w.])', [roIgnoreCase]);
    end;
    { 2.11: the change test of a setter that stores the value by another way: if LineSpacing = Value then Exit; .. and the one that
      hands the new value to a routine: if A <> B then ChangeSpacing(B) }
    function IsHandedOn(const AProc: TTSNode): Boolean;
    begin
      var Up: TTSNode:= ABin.Parent;
      while MatchStr(Up.NodeType, ['exprBinary', 'exprParens']) do Up:= Up.Parent;
      if not MatchStr(Up.NodeType, ['if', 'ifElse']) then Exit(False);
      var Act: string:= NodeStr(Up.ChildByField('then'));
      var ValueName: TRegEx:= TRegEx.Create('^[AP]?(?:New)?Value$', [roIgnoreCase]);
      var IsNew: Boolean:= (IsParamOf(AProc, L) and ValueName.IsMatch(Trim(NodeStr(L)))) or (IsParamOf(AProc, R) and ValueName.IsMatch(Trim(NodeStr(R))));
      if (ABin.ChildByField('operator').NodeType = 'kEq') then
        Exit(IsNew and OwnName.StartsWith('Set', True) and TRegEx.IsMatch(Act, '^\s*(begin\s+)?exit\b(?!\s*\()', [roIgnoreCase]));
      Result:= TRegEx.IsMatch(Act, '^\s*(?:begin\s+)?[\w.]*(?:Change|Set|Assign)\w*\s*\(\s*(?:' + TRegEx.Escape(Trim(NodeStr(L))) + '|'
        + TRegEx.Escape(Trim(NodeStr(R))) + ')\s*\)', [roIgnoreCase]);
    end;
  begin
    if IsStampCall(L) or IsStampCall(R) then Exit(True);
    var Proc: TTSNode:= EnclosingProc(ABin);
    if Proc.IsNull then Exit(False);
    { (a) Result:= A = B, parentheses allowed }
    OwnName:= Trim(NodeStr(Proc.ChildByField('header').ChildByField('name')));
    OwnName:= Copy(OwnName, LastDelimiter('.', OwnName) + 1, MaxInt);
    if IsResultOf(ABin, OwnName, False) and IsParamOf(Proc, L) and IsParamOf(Proc, R) then Exit(True);
    if TRegEx.IsMatch(OwnName, '(?i)equal|same|(^|_)n?eq($|_)') and IsResultOf(ABin, OwnName, True)
       and IsParamPath(Proc, L) and IsParamPath(Proc, R) then Exit(True);
    { (a2) 2.8: a Compare function tells its two parameters apart; an epsilon would break the order it defines.
      2.9 W52: one that answers True or False defines no order }
    if TRegEx.IsMatch(OwnName, '(?i)compare') and not SameText(Trim(NodeStr(Proc.ChildByField('header').ChildByField('type'))), 'Boolean') and IsParamPath(Proc, L) and IsParamPath(Proc, R) then Exit(True);
    { (a3) 2.8: "is it the default?" -- a stored value compared with the constant it was copied from }
    if TRegEx.IsMatch(Trim(NodeStr(L)) + ' ' + Trim(NodeStr(R)), '(?i)\bA?p?(Default(Value)?)\b') and not IsCalculated(Proc) then Exit(True);
    { (b) the routine DIVIDES by the difference of the same two operands: `/ (Hi - Lo)` or `/ (Lo - Hi)`. A plain
      subtraction elsewhere is not enough -- `if (V = LSL) or (V = USL)` beside `T:= V - LSL` is a value-at-limit
      test, which stays reported. }
    var Lt: string:= TRegEx.Escape(Trim(NodeStr(L)));
    var Rt: string:= TRegEx.Escape(Trim(NodeStr(R)));
    if (Lt = '') or (Rt = '') then Exit(False);
    { (e) 2.11: two stored copies of one number, the ends of one range, or one of the values that Max was given }
    if IsPickedFrom(Proc, L, R) or IsPickedFrom(Proc, R, L) then Exit(True);
    if not IsCalculated(Proc) and (IsOnePropertyOfTwo(Proc) or AreEndsOfOneRange or IsHandedOn(Proc)) then Exit(True);
    { (d) 2.8: the change test of a setter -- `if FDate <> Value then FDate:= Value`: a copy compared with its source.
      2.9: `while X <> 1.0 do X:= X + 0.1; X:= 1.0` is no such test }
    var Copied: string:= '(?<![\w.])(' + Lt + '\s*:=\s*' + Rt + '|' + Rt + '\s*:=\s*' + Lt + ')\s*(;|\bend\b|\belse\b|$)';
    if TRegEx.IsMatch(NodeStr(Proc.ChildByField('body')), Copied, [roIgnoreCase]) and (IsChangeTest(Copied) or not IsCalculated(Proc)  // dl:ok boolean-expression-complexity@0ff4 -- one question per shape of a change test, each with its own name
      or IsKeptState(Proc, L, R) or IsKeptState(Proc, R, L) or IsNeutralNumber) then Exit(True);
    Result:= TRegEx.IsMatch(NodeStr(Proc.ChildByField('body')),
      '[/]\s*\(\s*(' + Lt + '\s*-\s*' + Rt + '|' + Rt + '\s*-\s*' + Lt + ')\s*\)', [roIgnoreCase]);
  end;

  { v12 (M1): operand resolves to a string -- a string-typed identifier (via the
    store) or a quoted literal with alphabetic content. Backs the precise
    store-path string-equality built-in. (A non-alpha literal like '+' is not a
    case-sensitivity concern, matching the .scm rule's guard.) }
  function OperandIsString(const N: TTSNode): Boolean;
  var
    T, Txt: string ;
    i     : Integer;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = 'literalString' then
    begin
      Txt:= NodeStr(N);
      for i:= 1 to Length(Txt) do
        if CharInSet(Txt[i], ['A'..'Z', 'a'..'z']) then Exit(True);
    end
    else if OperandType(N, T) then Result:= (CatOf(T) = tcString);
  end;

  { 2.3 FPFIX23B: an operand whose case is not a question. `Node.NodeType` is a grammar tag (case-exact by
    definition: SameText would be slower and wrong) and the empty literal has no case at all. }
  function OperandIsCaseExact(const N: TTSNode): Boolean;
  begin
    Result:= False;
    if N.IsNull then Exit;
    var Txt: string:= Trim(NodeStr(N));
    Result:= (Txt = '''''') or SameText(Txt, 'NodeType') or EndsText('.NodeType', Txt);
  end;
  { 2.4 STREQFP24: an identifier that holds a grammar tag: a name ending in NodeType, or a local the enclosing routine assigns
    from `<expr>.NodeType` (K:= N.NodeType, var Ty: string:= N.NodeType). Its value is a case-exact tag by definition, so
    `K = 'statement'` is not user text. Narrow on purpose: the name alone is not enough (Kind / Name stay user strings); the
    assignment from .NodeType must be visible in the same routine. }
  function OperandIsNodeTypeVar(const N: TTSNode): Boolean;
  begin
    Result:= False;
    if N.IsNull or (N.NodeType <> 'identifier') then Exit;
    var Nm: string:= Trim(NodeStr(N));
    if Nm = '' then Exit;
    if EndsText('NodeType', Nm) then Exit(True);
    var Up: TTSNode:= N.Parent;
    while (not Up.IsNull) and (Up.NodeType <> 'defProc') and (Up.NodeType <> 'defFunc') do
      Up:= Up.Parent;
    if Up.IsNull then Exit;
    var Body: string:= NodeStr(Up);
    var P: Integer:= PosEx(Nm, Body, 1);
    while P > 0 do
    begin
      var After: Integer:= P + Length(Nm);
      if ((P = 1) or not (IsNameChar(Body[P - 1]) or (Body[P - 1] = '.')))
         and ((After > Length(Body)) or not IsNameChar(Body[After])) then
      begin
        var Asg: Integer:= PosEx(':=', Body, After);
        var Semi: Integer:= PosEx(';', Body, After);
        var Gap: string:= '';  // text between the name and := : empty, or `: string` of an inline var
        if Asg > 0 then
          Gap:= Trim(Copy(Body, After, Asg - After));
        if (Asg > 0) and ((Semi = 0) or (Asg < Semi)) and ((Gap = '') or (Gap[1] = ':')) then
        begin
          if Semi = 0 then
            Semi:= Length(Body) + 1;
          if EndsText('.NodeType', Trim(Copy(Body, Asg + 2, Semi - Asg - 2))) then Exit(True);
        end;
      end;
      P:= PosEx(Nm, Body, P + 1);
    end;
  end;
  { 2.3 STREQ23: an operand already case-normalised: a call of UpperCase / LowerCase / AnsiUpperCase / AnsiLowerCase or a
    `.ToUpper` / `.ToLower` (+Invariant) member. Both sides normalised = the comparison is deliberately case-blind. }
  function OperandIsCaseNormalised(const N: TTSNode): Boolean;
  begin
    Result:= False;
    if N.IsNull then Exit;
    var Txt: string:= Trim(NodeStr(N));
    var Cut: Integer:= Pos('(', Txt);
    var Head: string:= Txt;
    if Cut > 0 then Head:= Trim(Copy(Txt, 1, Cut - 1));
    Result:= MatchText(Head, ['UpperCase', 'LowerCase', 'AnsiUpperCase', 'AnsiLowerCase', 'WideUpperCase', 'WideLowerCase'])
             or EndsText('.ToUpper', Head) or EndsText('.ToLower', Head)
             or EndsText('.ToUpperInvariant', Head) or EndsText('.ToLowerInvariant', Head);
  end;
  { 2.3 STREQ23: an identifier written as a named tag constant (RESOLVED_BY_CALL, N_IDENT): at least 4 characters or an underscore, only
    A-Z / 0-9 / underscore, starting with a letter. A constant's value is exact by design, so SameText is not wanted. }
  function OperandIsNamedConst(const N: TTSNode): Boolean;
  begin
    Result:= False;
    if N.IsNull or (N.NodeType <> 'identifier') then Exit;
    var Txt: string:= Trim(NodeStr(N));
    if (Length(Txt) < 4) and (not Txt.Contains('_')) then Exit;  // S1 / S2 are variables, not tag constants
    if not CharInSet(Txt[1], ['A'..'Z']) then Exit;
    for var C in Txt do
      if not CharInSet(C, ['A'..'Z', '0'..'9', '_']) then Exit;
    Result:= True;
  end;
  { 2.3 STREQ23: the comparison sits inside the arguments of an Assert.* call (a test states exact expectations). }
  function InsideAssertCall(const N: TTSNode): Boolean;
  begin
    Result:= False;
    var Up: TTSNode:= N.Parent;
    while not Up.IsNull do
    begin
      if Up.NodeType = 'exprCall' then
      begin
        var Txt: string:= TrimLeft(NodeStr(Up));
        if StartsText('Assert.', Txt) then Exit(True);
      end;
      if (Up.NodeType = 'statement') or (Up.NodeType = 'defProc') or (Up.NodeType = 'defFunc') then Exit;
      Up:= Up.Parent;
    end;
  end;
  { 2.4 STREQFP24: either operand is a case-exact tag: the empty literal / .NodeType, a named tag constant or a node-type variable. }
  function OperandIsExactTag(const N: TTSNode): Boolean;
  begin
    Result:= OperandIsCaseExact(N) or OperandIsNamedConst(N) or OperandIsNodeTypeVar(N);
  end;
  function EitherIsExactTag(const L, R: TTSNode): Boolean;
  begin
    Result:= OperandIsExactTag(L) or OperandIsExactTag(R);
  end;
  { 2.5 STREQTOK25: a lexer token variable (a name that is, or ends in, Tok / Token: Tok, Token, PrevTok, CurToken) compared with a
    quoted literal. A token is matched exactly (PDF operators 'BI' / 'b' / 'usecmap' differ by case on purpose), so SameText
    would change the meaning. Narrow on purpose: the literal side is required (Tok = S1 still fires) and the name must say
    "token" -- a single-character literal alone (S = 'R') is not enough, it is user text as often as a token. }
  function IsTokenVsLiteral(const L, R: TTSNode): Boolean;
    function NameSaysToken(const N: TTSNode): Boolean;
    begin
      Result:= (not N.IsNull) and (N.NodeType = 'identifier');
      if Result then
      begin
        var Nm: string:= Trim(NodeStr(N));
        Result:= SameText(Nm, 'Tok') or SameText(Nm, 'Token') or EndsText('Tok', Nm) or EndsText('Token', Nm);
      end;
    end;
  begin
    Result:= (NameSaysToken(L) and (R.NodeType = 'literalString')) or (NameSaysToken(R) and (L.NodeType = 'literalString'));
  end;
  function BothCaseNormalised(const L, R: TTSNode): Boolean;  begin
    Result:= OperandIsCaseNormalised(L) and OperandIsCaseNormalised(R);
  end;
  { 2.5 FPFIX25-1: a string literal spelled as a CODE TOKEN, not as text: lowerCamel ('exprParens', 'kAnd',
    'declClass' -- grammar node kinds and operator tokens), or lower-case words joined by '-' / '_' with an
    optional '-' / '--' prefix ('extract-method', 'find_symbol', '--no-reindex' -- verbs, flags, protocol
    names). Such a token is matched exactly by design; SameText would accept a spelling the producer never
    emits. A plain word ('yes', 'for'), a capitalised word ('Alex') or anything with a space stays text. }
  function OperandIsCodeTokenLiteral(const N: TTSNode): Boolean;
  begin
    Result:= (not N.IsNull) and (N.NodeType = 'literalString')
      and TRegEx.IsMatch(Trim(NodeStr(N)), '^''-{0,2}[a-z][a-z0-9]*([A-Z][A-Za-z0-9]*|([-_][a-z0-9]+)+)''$');
  end;
  { 2.3 FPFIX23B + STREQ23: both operands are strings and neither is case-exact, a named constant or (as a pair)
    case-normalised, and the compare is not inside Assert.*: the string-equality-comparison condition. }
  function BothCaseSensitiveStrings(const L, R: TTSNode): Boolean;
  begin
    Result:= OperandIsString(L) and OperandIsString(R) and not EitherIsExactTag(L, R)
             and not BothCaseNormalised(L, R) and not IsTokenVsLiteral(L, R)
             and not InsideAssertCall(L)
             and not (OperandIsCodeTokenLiteral(L) or OperandIsCodeTokenLiteral(R));
    { 2.6 FPFIX26-6: one letter case on both sides, a command-line switch or a closed list of codes }
    if Result then Result:= not Origin.IsExactByDesign(L, R);
  end;

  { 2.6 TYPEAWARECAP26: one rule's finding, up to TA_MAX_PER_RULE of that rule per file. The count is per rule, so what
    one rule finds never decides what another rule reports. }
  procedure AddCapped(ARule: TTaRule; const AFinding: TLintFinding);
  begin
    if Reported[ARule] >= TA_MAX_PER_RULE then Exit;
    Inc(Reported[ARule]);
    Findings.Add(AFinding);
  end;

  procedure CheckExpr(const N: TTSNode);  // dl:ok method-too-long@05a5, deep-nesting@751a, cyclomatic-complexity@02fb, cognitive-complexity@842b -- W51, CLAIMS27-A+B: win64-pointer-cast also takes a class instance, an address and a PChar; deferral stands; SLZ-S04: measured 350 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain) v169 INT-ROLL7: +1 zero-literal exemption in one condition; deferral stands DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds SELFLZ26: SLZ-S04: measured 350 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    I     : Integer    ;
    Op    : TTSNode    ;
    L      : TTSNode    ;
    R      : TTSNode    ;
    Entity: TTSNode    ;
    Args  : TTSNode    ;
    A0    : TTSNode    ;
    T     : string     ;
    P     : TTSPoint   ;
    F     : TLintFinding;
    Call    : TTSNode  ; // v0.67: the Length() call side of a length-zero compare
    HaveCall: Boolean  ;
  begin
    if N.IsNull then Exit;
    var Pushed:= PushScope(N);
    try
    { v0.74: exhaustive-enum-case -- a 'case' on an enum-typed selector that omits
      some members AND has no 'else' silently ignores them (and any future member
      added to the enum). Selector = NamedChild(0) when it is a plain identifier;
      resolve its declared type to an enum (same-file map or store); flag the
      missing members. Bail on a range label (can't expand without ordinals). }
    if N.NodeType = 'case' then
    begin
      if not CaseHasElse(N) then
      begin
        { the selector is the first named child that is an expression -- skip the
          keyword tokens (kCase/kOf/...), the caseCase arms, and any else body. }
        var Selector: TTSNode:= N.ChildByField('selector');
        if Selector.IsNull then
          for var Si:= 0 to N.NamedChildCount - 1 do
          begin
            var Sc: TTSNode:= N.NamedChild(Si);
            var St: string:= Sc.NodeType;
            if (St <> 'caseCase') and (St <> 'statement') and (St <> 'statements')
               and ((St = '') or (St[1] <> 'k')) then
            begin Selector:= Sc;
            Break; end;
          end;
        if (not Selector.IsNull) and OperandType(Selector, T) then
        begin
          var Members: TStringList:= ResolveEnumMembers(T);
          if Members <> nil then
          try
            var Covered: TStringList:= TStringList.Create;
            Covered.CaseSensitive:= False;
            var HasRange: Boolean:= False;
            try
              for var Ci:= 0 to N.NamedChildCount - 1 do
              begin
                var Arm: TTSNode:= N.NamedChild(Ci);
                if Arm.NodeType <> 'caseCase' then Continue;
                var Lbl: TTSNode:= Arm.ChildByField('label');
                if Lbl.IsNull then Continue;
                for var Li:= 0 to Lbl.ChildCount - 1 do
                begin
                  var Lc: TTSNode:= Lbl.Child(Li);
                  if Lc.NodeType = 'identifier' then Covered.Add(Trim(NodeStr(Lc)))
                  else if Trim(NodeStr(Lc)) = '..' then HasRange:= True;
                end;
              end;
              if not HasRange then
              begin
                var Missing: string:= '';
                for var LItem in Members do
                  if Covered.IndexOf(LItem) < 0 then
                  begin
                    if Missing <> '' then Missing:= Missing + ', ';  // dl:ok concat-in-loop@6939 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
                    Missing:= Missing + LItem;  // dl:ok concat-in-loop@a84f -- SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
                  end;
                if Missing <> '' then
                begin
                  P:= N.StartPoint;
                  F:= Default(TLintFinding);
                  F.RuleId  := 'exhaustive-enum-case';
                  F.Severity:= 'warning';
                  F.Message := Format('case on enum %s does not handle %s and has no else -- handle the missing value(s) or add an else', [Trim(T), Missing]);
                  F.FilePath:= AFile;
                  F.StartLine:= Integer(P.Row   ) + 1;
                  F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
                  F.EndLine := F.StartLine;
                  F.EndCol  := F.StartCol + 4;
                  AddCapped(taExhaustiveEnumCase, F);
                end;
              end;
            finally
              Covered.Free;
            end;
          finally
            Members.Free;
          end;
        end;
      end;
    end;
    if N.NodeType = 'exprBinary' then
    begin
      Op:= N.ChildByField('operator');
      if (not Op.IsNull) and ((Op.NodeType = 'kEq') or (Op.NodeType = 'kNeq')) then
      begin
        L:= N.ChildByField('lhs');
        R:= N.ChildByField('rhs');
        if (OperandIsFloat(L) or OperandIsFloat(R))
           and not (OperandIsStringLiteral(L) or OperandIsStringLiteral(R))
           and not (OperandIsZeroLiteral(L) or OperandIsZeroLiteral(R))
           and not (OperandIsMarkValue(L, R) or OperandIsMarkValue(R, L))
           and not FloatEqIsExactByDesign(N, L, R) then
        begin
          P:= N.StartPoint;
          F:= Default(TLintFinding);
          F.RuleId  := 'float-equality-comparison';
          F.Severity:= 'warning';
          F.Message := 'Floating-point values compared with = / <> -- rounding makes exact equality unreliable; use SameValue or an epsilon';
          F.FilePath:= AFile;
          F.StartLine:= Integer(P.Row   ) + 1;
          F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
          F.EndLine:= F.StartLine;
          F.EndCol := F.StartCol + 1;
          AddCapped(taFloatEquality, F);
        end;
        { v12 (M1): precise string-equality (store path only, '=' as in the .scm).
          Fires only when BOTH operands resolve to a string type -- replaces the
          broad .scm rule on store-bearing paths (lint-all drops the .scm finding
          when a store is present; check-ast never runs the .scm). }
        if Assigned(AStore) and (Reported[taStringEquality] < TA_MAX_PER_RULE) and (Op.NodeType = 'kEq') and BothCaseSensitiveStrings(L, R) then { a full rule pays for no more store lookups }
        begin
          P:= N.StartPoint;
          F:= Default(TLintFinding);
          F.RuleId  := 'string-equality-comparison';
          F.Severity:= 'info';
          F.Message := '''='' compares strings case-sensitively. Use SameText for case-insensitive comparison.';
          F.FilePath:= AFile;
          F.StartLine:= Integer(P.Row   ) + 1;
          F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
          F.EndLine:= F.StartLine;
          F.EndCol := F.StartCol + 1;
          AddCapped(taStringEquality, F);
        end;
      end;
      { v0.67: type-aware length-zero-compare. Length(X) compared to 0 with
        = <> > or < -- the X = empty-string suggestion is correct ONLY when X is a
        string; for a dynamic array it is wrong advice. Fire only when the Length
        argument is a simple identifier whose declared type resolves to a string
        (store-exact, or the intrinsic-string name heuristic on the no-store path). }
      if (not Op.IsNull) and ((Op.NodeType = 'kEq') or (Op.NodeType = 'kNeq') or (Op.NodeType = 'kGt') or (Op.NodeType = 'kLt')) then
      begin
        L:= N.ChildByField('lhs');
        R:= N.ChildByField('rhs');
        HaveCall:= False;
        if (not R.IsNull) and (R.NodeType = 'literalNumber') and (Trim(NodeStr(R)) = '0') and (not L.IsNull) and (L.NodeType = 'exprCall') then
        begin Call:= L;
        HaveCall:= True; end
        else if (not L.IsNull) and (L.NodeType = 'literalNumber') and (Trim(NodeStr(L)) = '0') and (not R.IsNull) and (R.NodeType = 'exprCall') then
        begin Call:= R;
        HaveCall:= True; end;
        if HaveCall then
        begin
          Entity:= Call.ChildByField('entity');
          if (not Entity.IsNull) and (Entity.NodeType = 'identifier') and SameText(NodeStr(Entity), 'Length') then
          begin
            Args:= Call.ChildByField('args');
            if (not Args.IsNull) and (Args.NamedChildCount >= 1) then
            begin
              A0:= Args.NamedChild(0);
              if (not A0.IsNull) and OperandType(A0, T)
                 and TypeTextIsString(T) then
              begin
                P:= N.StartPoint;
                F:= Default(TLintFinding);
                F.RuleId  := 'length-zero-compare';
                F.Severity:= 'info';
                F.Message := '''Length(X) = 0'' / ''> 0'' -- for strings prefer X = '''' / X <> '''' (clearer).';
                F.FilePath:= AFile;
                F.StartLine:= Integer(P.Row   ) + 1;
                F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
                F.EndLine:= F.StartLine;
                F.EndCol := F.StartCol + 1;
                AddCapped(taLengthZeroCompare, F);
              end;
            end;
          end;
        end;
      end;
    end;
    if N.NodeType = 'exprCall' then
    begin
      Entity:= N.ChildByField('entity');
      if (not Entity.IsNull) and (Entity.NodeType = 'identifier') and SameText(NodeStr(Entity), 'FreeAndNil') then
      begin
        Args:= N.ChildByField('args');
        if (not Args.IsNull) and (Args.NamedChildCount >= 1) then
        begin
          A0:= Args.NamedChild(0);
          if OperandType(A0, T) and TypeTextIsInterface(T) then
          begin
            P:= Entity.StartPoint;
            F:= Default(TLintFinding);
            F.RuleId  := 'freeandnil-on-interface';
            F.Severity:= 'warning';
            F.Message := Format('FreeAndNil on interface-typed %s -- interfaces are reference-counted; assign nil instead of freeing', [NodeStr(A0)]);
            F.FilePath:= AFile;
            F.StartLine:= Integer(P.Row   ) + 1;
            F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
            F.EndLine:= F.StartLine;
            F.EndCol := F.StartCol + 1;
            AddCapped(taFreeAndNilOnInterface, F);
          end;
        end;
      end;
      { v0.52: a 32-bit cast (Integer/Cardinal/LongInt/LongWord) of a pointer-typed
        value truncates on Win64 -- use NativeInt/NativeUInt. }
      if (not Entity.IsNull) and (Entity.NodeType = 'identifier') then
      begin
        var Cn: string:= LowerCase(NodeStr(Entity));
        if (Cn = 'integer') or (Cn = 'cardinal') or (Cn = 'longint') or (Cn = 'longword') then
        begin
          Args:= N.ChildByField('args');
          if (not Args.IsNull) and (Args.NamedChildCount >= 1) then
          begin
            A0:= Args.NamedChild(0);
            if (IsAddressOperand(A0) or (OperandType(A0, T) and (TypeTextIsPointer(T) or (CatOf(T) = tcClass) or SameText(Trim(T), 'TObject'))))  // dl:ok boolean-expression-complexity@24a7 -- REVIEWED 2026-12-25 INT28: one shape test; its terms are the cases the comment above names
               and not InNarrowBranch(PF.RawSrc, N.StartByte) and not OnlyLowBitsUsed(N) and not UnderGuard(N, NodeStr(A0))
               and not IsCastDifference(N, PF.RawSrc) then
            begin
              P:= Entity.StartPoint;
              F:= Default(TLintFinding);
              F.RuleId  := 'win64-pointer-cast';
              F.Severity:= 'warning';
              F.Message := Format('32-bit cast (%s) of %s %s -- truncates on Win64; use NativeInt/NativeUInt',
                [NodeStr(Entity), if IsAddressOperand(A0) then 'address' else if TypeTextIsPointer(T) then 'pointer-typed' else 'object reference', NodeStr(A0)]);
              F.FilePath:= AFile;
              F.StartLine:= Integer(P.Row   ) + 1;
              F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
              F.EndLine:= F.StartLine;
              F.EndCol := F.StartCol + 1;
              AddCapped(taWin64PointerCast, F);
            end;
          end;
        end;
      end;
      { v0.76 nativeint-truncation (#9): a 32-bit cast (Integer/Cardinal/LongInt/
        LongWord) of a NativeInt/NativeUInt/pointer-sized-integer value. NativeInt is
        64-bit on Win64, so the cast silently drops the high 32 bits -- use NativeInt/
        NativeUInt (or Int64) for the result. Distinct from win64-pointer-cast (which
        fires on true pointer types); this covers the integer pointer-sized family. }
      if (not Entity.IsNull) and (Entity.NodeType = 'identifier') then
      begin
        var Cn: string:= LowerCase(NodeStr(Entity));
        if (Cn = 'integer') or (Cn = 'cardinal') or (Cn = 'longint') or (Cn = 'longword') then
        begin
          Args:= N.ChildByField('args');
          if (not Args.IsNull) and (Args.NamedChildCount >= 1) then
          begin
            A0:= Args.NamedChild(0);
            if OperandType(A0, T) then
            begin
              var Tl: string:= LowerCase(Trim(T));
              if MatchStr(Tl, ['nativeint', 'nativeuint', 'intptr', 'uintptr', 'ptrint', 'ptruint']) and not InNarrowBranch(PF.RawSrc, N.StartByte) and not ReturnsAtMost32Bits(A0)
                { 2.10: Integer(P) xor Integer(P shr 32): the statement takes the high half too }
                and not TRegEx.IsMatch(NodeStr(StatementOf(N)), '(?i)\b' + TRegEx.Escape(NodeStr(A0)) + '\s+shr\s+32\b') then
              begin
                P:= Entity.StartPoint;
                F:= Default(TLintFinding);
                F.RuleId  := 'nativeint-truncation';
                F.Severity:= 'warning';
                F.Message := Format('32-bit cast (%s) of NativeInt-sized %s -- truncates the high 32 bits on Win64; use NativeInt/NativeUInt or Int64.', [NodeStr(Entity), NodeStr(A0)]);
                F.FilePath:= AFile;
                F.StartLine:= Integer(P.Row   ) + 1;
                F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
                F.EndLine := F.StartLine;
                F.EndCol  := F.StartCol + Length(NodeStr(Entity));
                AddCapped(taNativeIntTruncation, F);
              end;
            end;
          end;
        end;
      end;
      { v0.71: redundant-cast -- 'TFoo(x)' where x is declared EXACTLY TFoo (per
        the per-file TypeMap) is a no-op cast. T-prefixed class-like entity only
        (avoids scalar-cast noise), single identifier argument only. Pure-AST via
        the type map -> near-zero FP (an exact declared-type match to the cast
        target is not a protected-member hack, which needs a base-typed operand).
        1.46 E-CAST: the second letter may be lower case (TcxEdit, TdlgFoo): the
        match on the operand's declared type already rules out a routine like Trim. }
      if (not Entity.IsNull) and (Entity.NodeType = 'identifier') then
      begin
        var En: string:= NodeStr(Entity);
        var FactLeaf: string;
        if (Length(En) >= 2) and (En[1] = 'T') and CharInSet(En[2], ['A'..'Z', 'a'..'z']) then
        begin
          Args:= N.ChildByField('args');
          if (not Args.IsNull) and (Args.NamedChildCount = 1) then
          begin
            A0:= Args.NamedChild(0);
            if (A0.NodeType = 'identifier')
               and LookupType(A0, T)
               and SameText(Trim(T), En)
               and not InsideWithBody(N)
               and not (FactTypeOf(A0, FactLeaf) and not SameText(FactLeaf, En)) then
            begin
              P:= Entity.StartPoint;
              F:= Default(TLintFinding);
              F.RuleId  := 'redundant-cast';
              F.Severity:= 'hint';
              F.Message := Format('Redundant cast: %s is already of type %s', [NodeStr(A0), En]);
              F.FilePath:= AFile;
              F.StartLine:= Integer(P.Row   ) + 1;
              F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
              F.EndLine := F.StartLine;
              F.EndCol  := F.StartCol + Length(En);
              AddCapped(taRedundantCast, F);
            end;
          end;
        end;
      end;
      { v0.71: unsafe-typecast-without-is (OFF by default) -- a hard cast TFoo(x) of
        an object reference to a DIFFERENT class, with no guarding 'x is TFoo'. If x
        is not really a TFoo at run time the cast crashes/corrupts. Pure-AST cannot
        prove the run-time type, so this is a heuristic: fire only when both target
        and operand are plausible class types (x declared TObject or a *different*
        T-class -> a genuine down/cross-cast), never for value/record casts, the
        redundant exact-type case, or a TObject upcast. Still FP-prone (many
        unguarded casts are provably safe to the author) -> ships OFF; opt in via
        drag-lint-lint.json "enabled" or --rule unsafe-typecast-without-is. }
      if (not Entity.IsNull) and (Entity.NodeType = 'identifier') then
      begin
        var Un: string:= NodeStr(Entity);
        var FactLeafU: string;
        { a cast whose result is used as an object, TfrmMain(Sender).Caption, is not a call of a Boolean / statement routine }
        var IsReceiver: Boolean:= (not N.Parent.IsNull) and (N.Parent.NodeType = 'exprDot');
        if LooksLikeClassType(Un, not IsReceiver) and not SameText(Un, 'TObject') then
        begin
          Args:= N.ChildByField('args');
          if (not Args.IsNull) and (Args.NamedChildCount = 1) then
          begin
            A0:= Args.NamedChild(0);
            if (A0.NodeType = 'identifier') and LookupType(A0, T) then
            begin
              var Xn: string:= NodeStr(A0);
              if CastCanFail(T, Un, IsReceiver)
                 and not Tests.Protects(N, Xn, Un, DescendsIn(FileClasses, AStore, ALibStore, AFileId))
                 and not IsOutArgument(N, Src, AStore, ALibStore, AFileId)
                 and not FactTypeOf(A0, FactLeafU) then { the index knows its type: DRagLint.Lint.RefTypeRules answers, with the library's ancestry }
              begin
                P:= Entity.StartPoint;
                F:= Default(TLintFinding);
                F.RuleId  := 'unsafe-typecast-without-is';
                F.Severity:= 'warning';
                F.Message := Format('Unchecked hard cast %s(%s) -- no ''%s is %s'' guard; a wrong run-time type crashes or corrupts. Guard with ''is'' or use the ''as'' operator.', [Un, Xn, Xn, Un]);
                F.FilePath:= AFile;
                F.StartLine:= Integer(P.Row   ) + 1;
                F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
                F.EndLine := F.StartLine;
                F.EndCol  := F.StartCol + Length(Un);
                AddCapped(taUnsafeTypecast, F);
              end;
            end;
          end;
        end;
      end;
      { v0.75 lossy-cast (#4): an Ansi-narrowing cast of a Unicode-string operand
        drops characters outside the active code page (compiler W1057). Fires on an
        Ansi-family cast (AnsiString/AnsiChar/ShortString/RawByteString) of a single
        identifier whose declared type is a Unicode string. }
      if (not Entity.IsNull) and (Entity.NodeType = 'identifier') then
      begin
        var Cn: string:= LowerCase(NodeStr(Entity));
        if (Cn = 'ansistring') or (Cn = 'ansichar') or (Cn = 'shortstring') or (Cn = 'rawbytestring') then
        begin
          Args:= N.ChildByField('args');
          if (not Args.IsNull) and (Args.NamedChildCount = 1) then
          begin
            A0:= Args.NamedChild(0);
            if OperandType(A0, T) then
            begin
              var Tl: string:= LowerCase(Trim(T));
              if (Tl = 'string') or (Tl = 'unicodestring') or (Tl = 'widestring') or (Tl = 'widechar') then
              begin
                P:= Entity.StartPoint;
                F:= Default(TLintFinding);
                F.RuleId  := 'lossy-cast';
                F.Severity:= 'info';
                F.Message := Format('%s(%s) narrows a Unicode string to Ansi -- characters outside the active code page are lost (W1057).', [NodeStr(Entity), NodeStr(A0)]);
                F.FilePath:= AFile;
                F.StartLine:= Integer(P.Row   ) + 1;
                F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
                F.EndLine := F.StartLine;
                F.EndCol  := F.StartCol + Length(NodeStr(Entity));
                AddCapped(taLossyCast, F);
              end;
            end;
          end;
        end;
      end;
    end;
    { v0.76 abstract-method-instantiation (#5, store-backed): a constructor call
      'TFoo.Create' (with or without parens -- both surface the exprDot 'TFoo.Create')
      where TFoo or a class ancestor declares an abstract method that has NO concrete
      override anywhere in the hierarchy. Instantiating such a class and calling that
      method raises EAbstractError (compiler W1020). Needs the store to see methods +
      ancestors across units. }
    if (AStore <> nil) and (N.NodeType = 'exprDot') then
    begin
      var Rhs: TTSNode:= N.ChildByField('rhs');
      var Lhs: TTSNode:= N.ChildByField('lhs');
      if (not Rhs.IsNull) and (not Lhs.IsNull) and (Lhs.NodeType = 'identifier')
         and SameText(Trim(NodeStr(Rhs)), 'Create') then
      begin
        var ClsName: string:= Trim(NodeStr(Lhs));
        var ClsSym : TSymbol; var Found: Boolean:= False;
        { 2.8: the name must settle the class. Two types of one name (TEnumerator nested in many classes, IUnknown as interface
          and as a class of Winapi.Ole2) are no proof, nor is a class nested in a class of another file. A type this file cannot
          see does not count. 2.9: nor does a type nested in a class whose methods do not hold this call. }
        var Named: Integer:= 0;
        var OutOfScope: Boolean:= False;
        for var Sy in InReach(AStore, AFileId, AStore.FindSymbolsByExactName(ClsName)) do
          if (Sy.Kind in [skClass, skInterface, skRecord]) and IsNestedElsewhere(Sy, N) then OutOfScope:= True
          else if Sy.Kind in [skClass, skInterface, skRecord] then
          begin
            Inc(Named);
            if Sy.Kind <> skClass then Continue;
            ClsSym:= Sy;
            Found := (Sy.FileId = AFileId) or (AStore.GetSymbolById(Sy.ParentId).Kind not in [skClass, skRecord, skInterface]);
          end;
        { between nested types of one name the index may still have taken the methods of the wrong one }
        Found:= Found and (Named = 1) and not (OutOfScope and (AStore.GetSymbolById(ClsSym.ParentId).Kind in [skClass, skRecord, skInterface]));
        if Found then
        begin
          var AbstractNames: TStringList:= TStringList.Create;
          var ConcreteNames: TStringList:= TStringList.Create;
          var ClassIds     : TList<Int64>:= TList<Int64>.Create;
          try
            AbstractNames.CaseSensitive:= False;
            AbstractNames.Sorted:= False;
            ConcreteNames.CaseSensitive:= False;
            ClassIds.Add(ClsSym.Id);
            for var Anc in AStore.GetTransitiveAncestors(ClsSym.Id) do
              if (Anc.SymbolId > 0) and SameText(Anc.Kind, 'class') then ClassIds.Add(Anc.SymbolId);
            for var Cid in ClassIds do
              for var M in AStore.FindAllChildSymbols(Cid) do
                if (M.Kind = skMethod) or (M.Kind = skProcedure) or (M.Kind = skFunction) then
                begin
                  { The store records visibility ('public') in Modifiers, not the
                    virtual/abstract directive -- so detect an abstract method by its
                    shape instead: a VIRTUAL method with NO implementation body
                    (ImplStartLine = 0). A concrete method (any body) overrides it. }
                  if M.IsVirtual and (M.ImplStartLine = 0) then
                  begin if AbstractNames.IndexOf(M.Name) < 0 then AbstractNames.Add(M.Name); end
                  else if (M.ImplStartLine > 0) and (ConcreteNames.IndexOf(M.Name) < 0) then ConcreteNames.Add(M.Name);
                end;
            var Unimpl: string:= '';
            for var AName in AbstractNames do
              if ConcreteNames.IndexOf(AName) < 0 then
              begin
                if Unimpl <> '' then Unimpl:= Unimpl + ', ';  // dl:ok concat-in-loop@5f09 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
                Unimpl:= Unimpl + AName;  // dl:ok concat-in-loop@03dc -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
              end;
            if Unimpl <> '' then
            begin
              P:= Lhs.StartPoint;
              F:= Default(TLintFinding);
              F.RuleId  := 'abstract-method-instantiation';
              F.Severity:= 'warning';
              F.Message := Format('%s.Create instantiates a class with unimplemented abstract method(s): %s -- calling one raises EAbstractError.', [ClsName, Unimpl]);
              F.FilePath:= AFile;
              F.StartLine:= Integer(P.Row   ) + 1;
              F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
              F.EndLine := F.StartLine;
              F.EndCol  := F.StartCol + Length(ClsName);
              AddCapped(taAbstractInstantiation, F);
            end;
          finally
            ClassIds.Free;
            AbstractNames.Free;
            ConcreteNames.Free;
          end;
        end;
      end;
    end;
    for I:= 0 to N.ChildCount - 1 do CheckExpr(N.Child(I));
    finally
      if Pushed then
      begin
        Scopes.Delete(Scopes.Count - 1);
        ScopeEnd.Delete(ScopeEnd.Count - 1);
      end;
    end;
  end;

  { v0.82 (#4 first cut): interface-object-mixing (OFF) -- the ARC/manual
    dual-handle double-free, restricted to a NARROW, low-FP SAME-ROUTINE slice.
    Within ONE routine body detect the co-occurrence of BOTH:
      (a) an object local X (class-typed) aliased into an interface-typed var
          I in the same routine -- 'I := X' or 'I := X as ISomething'; AND
      (b) that same X manually freed in that routine -- 'X.Free' / 'FreeAndNil(X)'.
    When X has both an interface alias (refcount lifetime) and a manual free,
    the object is double-freed once the last interface reference drops. Fire at
    the manual-free site, 'info'. If only (a) OR only (b) is present we do NOT
    fire (a plain object create+free, or a lone interface assignment, is fine) --
    that single-handle exclusion is the whole point of the narrow slice. Pure-AST,
    same-routine, reusing TypeMap/TypeTextIsInterface/LooksLikeClassType; accepts
    the flat-TypeMap type approximation (same limitation freeandnil-on-interface
    tolerates). }
  procedure VisitDualHandle(const ADefProc: TTSNode);
  var
    Aliased : TDictionary<string, string>;  { X (lower) -> X's original-case source text, aliased into an interface var }
    FreedAt : TDictionary<string, TTSNode>; { X (lower) -> the manual-free node (fire site) }

    { 1.45 la (row 20): True only when index fact F1 types X and the ancestry says it is a TComponent,
      a TNoRefCountObject or a TSingletonImplementation: such an object ignores _AddRef/_Release, so an
      interface alias of it plus a manual Free is no dual handle. No store, no table, no row or an
      ancestry that does not name one of them: False, the finding stands. }
    function IsNonRefCounted(const AX: TTSNode): Boolean;
    var
      Leaf: string;

      { tdYes when the leaf descends from one of the three; tdNo only when all three answer tdNo; else tdUnknown. }
      function Verdict(const ALeaf: string): TDescent;
      const
        NON_REF_ROOTS: array[0..2] of string = ('TComponent', 'TNoRefCountObject', 'TSingletonImplementation');
      begin
        Result:= tdNo;
        for var Root in NON_REF_ROOTS do
          case Reader.Descends(ALeaf, Root) of
            tdYes: Exit(tdYes);
            tdUnknown: Result:= tdUnknown;
          end;
      end;
    begin
      Result:= False;
      if Reader = nil then Exit;
      var Known: TDescent:= tdUnknown;
      if Reader.TypeLeafOf(AX, Leaf) then Known:= Verdict(Leaf);
      if Known <> tdUnknown then Exit(Known = tdYes);
      { 2.2 LSPS5 (R13) + LSPS6: the index could not place the type (no row, or an unresolved name such as a unit nobody indexed): a fresh DelphiLSP type may }
      if TypedTypeOfExpr(AStore, AFile, AX, Leaf) and (Leaf <> '') then Result:= Verdict(Leaf) = tdYes;
    end;

    { 'I := X' / 'I := X as ISomething' where I is interface-typed and X is a
      simple class-typed identifier -> record X (lower key, original-case
      value) in Aliased. }
    procedure ScanAlias(const N: TTSNode);  // dl:ok cyclomatic-complexity@e82f -- REVIEWED 2026-11-21 SLZ-S04: measured 33 (max 30); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    var
      Lhs, Rhs, Src2: TTSNode;
      TI, TX, Xn    : string ;
      I             : Integer;
    begin
      if N.IsNull then Exit;
      if N.NodeType = 'defProc' then Exit; { nested routine handled separately }
      if N.NodeType = 'assignment' then
      begin
        Lhs:= N.ChildByField('lhs');
        Rhs:= N.ChildByField('rhs');
        if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') and (not Rhs.IsNull)
           and TypeMap.TryGetValue(LowerCase(NodeStr(Lhs)), TI) and TypeTextIsInterface(TI) then
        begin
          { RHS is either a bare identifier X, or 'X as ISomething' (exprBinary,
            operator text 'as', lhs = identifier X). }
          Src2:= Default(TTSNode);
          if Rhs.NodeType = 'identifier' then Src2:= Rhs
          else if Rhs.NodeType = 'exprBinary' then
          begin
            var OpN: TTSNode:= Rhs.ChildByField('operator');
            if (not OpN.IsNull) and SameText(Trim(NodeStr(OpN)), 'as') then
            begin
              var Ln: TTSNode:= Rhs.ChildByField('lhs');
              if (not Ln.IsNull) and (Ln.NodeType = 'identifier') then Src2:= Ln;
            end;
          end;
          if (not Src2.IsNull) and (Src2.NodeType = 'identifier') then
          begin
            Xn:= LowerCase(NodeStr(Src2));
            { X must be a declared CLASS-typed local (an object handle), not itself
              an interface -- that is what makes it a genuine dual handle. }
            if TypeMap.TryGetValue(Xn, TX) and LooksLikeClassType(TX) and (not TypeTextIsInterface(TX))
               and not IsNonRefCounted(Src2) then
              Aliased.AddOrSetValue(Xn, NodeStr(Src2));
          end;
        end;
      end
      else if N.NodeType = 'exprCall' then
      begin
        { v151: Supports(X, IFoo, I) hands out a counted interface reference to the
          object X just like `I := X as IFoo` does. Three arguments only: the
          two-argument form only asks and keeps no reference. }
        var SupEnt: TTSNode:= N.ChildByField('entity');
        var SupArgs: TTSNode:= N.ChildByField('args');
        const SUPPORTS_OUT_FORM_ARGS = 3; { Supports(Instance, IID, out Intf) }
        if (not SupEnt.IsNull) and (SupEnt.NodeType = 'identifier') and SameText(NodeStr(SupEnt), 'Supports')
           and (not SupArgs.IsNull) and (SupArgs.NamedChildCount = SUPPORTS_OUT_FORM_ARGS) then
        begin
          Src2:= SupArgs.NamedChild(0);
          if Src2.NodeType = 'identifier' then
          begin
            Xn:= LowerCase(NodeStr(Src2));
            if TypeMap.TryGetValue(Xn, TX) and LooksLikeClassType(TX) and (not TypeTextIsInterface(TX))
               and not IsNonRefCounted(Src2) then
              Aliased.AddOrSetValue(Xn, NodeStr(Src2));
          end;
        end;
      end;
      for I:= 0 to N.ChildCount - 1 do ScanAlias(N.Child(I));
    end;

    { 'X.Free' (exprDot) or 'FreeAndNil(X)' (exprCall) -> record X (lower) -> node. }
    procedure ScanFree(const N: TTSNode);
    var
      Lhs, Rhs, Ent, Args, A0: TTSNode;
      I                      : Integer;
    begin
      if N.IsNull then Exit;
      if N.NodeType = 'defProc' then Exit; { nested routine handled separately }
      if N.NodeType = 'exprDot' then
      begin
        Lhs:= N.ChildByField('lhs');
        Rhs:= N.ChildByField('rhs');
        if ((not Lhs.IsNull) and (not Rhs.IsNull) and (Lhs.NodeType = 'identifier')  // dl:ok boolean-expression-complexity@1c37 -- REVIEWED 2026-11-21 SLZ-S04: 6 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
           and (Rhs.NodeType = 'identifier')
           and (SameText(NodeStr(Rhs), 'Free') or SameText(NodeStr(Rhs), 'DisposeOf'))) and (not FreedAt.ContainsKey(LowerCase(NodeStr(Lhs)))) then FreedAt.Add(LowerCase(NodeStr(Lhs)), N);
      end
      else if N.NodeType = 'exprCall' then
      begin
        Ent:= N.ChildByField('entity');
        if (not Ent.IsNull) and (Ent.NodeType = 'identifier') and SameText(NodeStr(Ent), 'FreeAndNil') then
        begin
          Args:= N.ChildByField('args');
          if (not Args.IsNull) and (Args.NamedChildCount >= 1) then
          begin
            A0:= Args.NamedChild(0);
            if (A0.NodeType = 'identifier') and not FreedAt.ContainsKey(LowerCase(NodeStr(A0))) then
              FreedAt.Add(LowerCase(NodeStr(A0)), N);
          end;
        end;
      end;
      for I:= 0 to N.ChildCount - 1 do ScanFree(N.Child(I));
    end;

  var
    Body    : TTSNode     ;
    Pair    : TPair<string, TTSNode>;
    P       : TTSPoint    ;
    F       : TLintFinding;
    OrigName: string      ;
  begin
    Body:= ADefProc.ChildByField('body');
    if Body.IsNull then Exit;
    Aliased:= TDictionary<string, string>.Create;
    FreedAt:= TDictionary<string, TTSNode>.Create;
    try
      ScanAlias(Body);
      ScanFree (Body);
      for Pair in FreedAt do
        if Aliased.TryGetValue(Pair.Key, OrigName) then
        begin
          P:= Pair.Value.StartPoint;
          F:= Default(TLintFinding);
          F.RuleId  := 'interface-object-mixing';
          F.Severity:= 'info';
          F.Message := Format('%s is both aliased into an interface (reference-counted lifetime) and manually freed in the same routine -- a dual handle risks a double free when the last interface reference drops. Keep it purely an object OR purely an interface.', [OrigName]);
          F.FilePath:= AFile;
          F.StartLine:= Integer(P.Row   ) + 1;
          F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
          F.EndLine := F.StartLine;
          F.EndCol  := F.StartCol + 1;
          Findings.Add(F);
        end;
    finally
      FreedAt.Free;
      Aliased.Free;
    end;
  end;

  procedure VisitProcsDualHandle(const N: TTSNode);
  var
    I: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then VisitDualHandle(N);
    for I:= 0 to N.NamedChildCount - 1 do VisitProcsDualHandle(N.NamedChild(I));
  end;

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  KeepDual:= (not Assigned(AKeep)) or AKeep(TA_RULE_IDS[taInterfaceObjectMixing]);
  for var R: TTaRule:= Low(TTaRule) to High(TTaRule) do { 2.5 PROFILECERT26: count the rules whose work runs on this file }
  begin
    if (R <> taInterfaceObjectMixing) or (not Assigned(AKeep)) or AKeep(TA_RULE_IDS[R]) then { the expression walk: every rule, see AKeep }
      AtomicIncrement(GTaEntered[R]);
  end;
  Src:= PF.Src;
  Reader:= nil;
  Origin:= nil;
  Unseen:= TDictionary<string, TTypeCategory>.Create;
  FillChar(Reported, SizeOf(Reported), 0);
  if Assigned(AKeep) then { 2.9 LINTSPEED29: a rule the run does not report counts as full, so its branch pays for nothing more }
    for var R: TTaRule:= Low(TTaRule) to High(TTaRule) do
      if not AKeep(TA_RULE_IDS[R]) then Reported[R]:= TA_MAX_PER_RULE;
  Findings:= TList<TLintFinding>.Create;
  TypeMap := TDictionary<string,string>.Create;
  Tests   := nil;
  FileClasses:= TDictionary<string,string>.Create;
  FileUses:= nil;
  FileTypes:= TDictionary<string,Integer>.Create;
  EnumMems:= TDictionary<string,TStringList>.Create;
  Scopes  := TObjectList<TDictionary<string,string>>.Create(True);
  ScopeEnd:= TObjectList<TDictionary<string,Int64>>.Create(True);
  try
    if (AStore <> nil) and (AFileId > 0) then Reader:= TExprTypeReader.Create(AStore, ALibStore, AFileId, Src);
    var TypeLeaf: TTypeLeafFunc:= nil;
    if Assigned(Reader) then TypeLeaf:= Reader.TypeLeafOf;
    Origin:= TTextOrigin.Create(PF.Tree.RootNode, Src, TypeLeaf);
    if PF.Tree <> nil then
    begin
      CollectDeclTypes(PF.Tree.RootNode, Src, TypeMap, True); { inline `var X: T` too (Gitea #5) }
      CollectFileTypes(PF.Tree.RootNode);
      CollectFileClasses(PF.Tree.RootNode);
      Tests:= TClassTests.Create(PF.Tree.RootNode, Src);
      CollectEnums (PF.Tree.RootNode);
      CheckExpr    (PF.Tree.RootNode);
      if KeepDual then VisitProcsDualHandle(PF.Tree.RootNode); { v0.82 #4 first cut (OFF): interface-object-mixing }
    end;
    Result:= Findings.ToArray;
  finally
    for var Ml in EnumMems.Values do Ml.Free;
    EnumMems.Free;
    Origin.Free;
    Unseen.Free;
    Reader.Free;
    ScopeEnd.Free;
    Scopes.Free;
    FileClasses.Free;
    Tests.Free;
    FileTypes.Free;
    TypeMap.Free;
    Findings.Free;
  end;
end; // function

class function TAstChecker.DropNonStringConcat(const AFile: string; const AStore: ISymbolStore; AFileId: Int64; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;
const
  RULE_ID = 'concat-in-loop';
  { Store categories that can never hold a string. Record, class and interface
    are deliberately absent: an overloaded Add operator can concatenate. }
  NON_STRING_CATEGORIES: set of TTypeCategory = [tcFloat, tcOrdinal, tcBoolean, tcEnum, tcPointer];
var
  PF       : TParsedFile;
  TypeMap  : TDictionary<string, string>;
  NonString: TDictionary<string, Boolean>; { 'line:col' of a proven non-string target }
  Scopes   : TObjectList<TDictionary<string, string>>; { per-routine decl maps, innermost last }
  HasConcat: Boolean;
  Reader   : TExprTypeReader; { 1.45 la: F1 type of a target the declared-type maps cannot type; nil without a store }

  { True when ATypeText names a container that is never a string. }
  function IsContainerType(const ATypeText: string): Boolean;
  var
    L: string;
  begin
    L:= LowerCase(Trim(ATypeText));
    { a type fact names the bare leaf: TArray; T...DynArray are the RTL names of System.Types }
    if MatchStr(L, ['tarray', 'tbytes']) then Exit(True);
    if L.StartsWith('t') and L.EndsWith('dynarray') then Exit(True);
    Result:= L.StartsWith('tarray<') or L.StartsWith('array of') or L.StartsWith('set of');
  end;

  { The target text of the type alias ATypeName (`type TRows = TArray<TRow>;`),
    or '' when ATypeName is not an alias the store knows. The store's own alias
    chase ends at an intrinsic, so a generic-container alias stays tcUnknown;
    this walks the alias chain (capped, cycle-safe) to the container text. }
  function AliasContainerTarget(const ATypeName: string): string;
  const
    MAX_ALIAS_HOPS = 8;
  var
    Cur: string;
    Hop: Integer;
    S  : TSymbol;
    Hit: Boolean;
  begin
    Result:= '';
    Cur:= Trim(ATypeName);
    var Home: Int64:= AFileId; { the file that writes Cur: each alias is read in its own unit }
    for Hop:= 1 to MAX_ALIAS_HOPS do
    begin
      if IsContainerType(Cur) then Exit(Cur);
      Hit:= False;
      for S in NamedInReach(AStore, Home, Cur) do
        if S.Kind = skTypeAlias then
        begin
          Cur:= Trim(S.Signature);
          Home:= S.FileId;
          Hit:= True;
          Break;
        end;
      if not Hit then Exit;
    end;
  end;

  { True only when ATypeText is known and cannot be a string. }
  function ProvenNonString(const ATypeText: string): Boolean;
  var
    C: TTypeCategory;
  begin
    Result:= False;
    if (ATypeText = '') or (ATypeText = AMBIGUOUS_DECL_TYPE) then Exit;
    { v156 FP-S: a Variant / OleVariant target is arithmetic, not a string build; variant-in-loop reports it (G-30). }
    if MatchText(Trim(ATypeText), ['Variant', 'OleVariant', 'System.Variant', 'System.OleVariant']) then Exit(True);
    { TAILS161 (1.62): a container text is decided BEFORE the store, which strips the generic arguments and resolves
      `TArray<string>` to the RTL class TArray (tcClass, "may overload +"), so an array append was reported as a string
      build whenever a library was indexed. A dynamic array or a set is never a string. }
    if IsContainerType(ATypeText) or (AliasContainerTarget(ATypeText) <> '') then Exit(True); { also an alias: `TRows = TArray<TRow>` }
    C:= CategoryInReach(AStore, ATypeText, AFileId);
    Result:= (C <> tcUnknown) and (C in NON_STRING_CATEGORIES);
  end;

  { Innermost enclosing routine's declaration first, then the file-wide map. }
  function LookupType(const AName: string; out ATypeText: string): Boolean;
  var
    K: Integer;
  begin
    for K:= Scopes.Count - 1 downto 0 do
      if Scopes[K].TryGetValue(AName, ATypeText) then Exit(True);
    Result:= TypeMap.TryGetValue(AName, ATypeText);
  end;

  { True when an operand after the first of `X + A + B` is an array: X is one too. }
  function AddsArray(ASum: TTSNode): Boolean;
  begin
    Result:= False;
    while (Reader <> nil) and (not ASum.IsNull) and (ASum.NodeType = 'exprBinary') do
    begin
      var Leaf: string;
      if Reader.TypeLeafOf(ASum.ChildByField('rhs'), Leaf) and (IsContainerType(Leaf) or (AliasContainerTarget(Leaf) <> '')) then Exit(True);
      ASum:= ASum.ChildByField('lhs');
    end;
  end;

  { Records every `X := X + Y` whose X is proven non-string. AReturnType is the
    innermost enclosing function's return type text ('' outside one), which is
    what types `Result`. }
  procedure Walk(const N: TTSNode; const AReturnType: string);
  var
    I       : Integer;
    Ret     : string;
    Hdr, Lhs: TTSNode;
    Target  : string;
    TypeText: string;
    P       : TTSPoint;
    Pushed  : Boolean;
    Scope   : TDictionary<string, string>;
  begin
    if N.IsNull then Exit;
    Ret:= AReturnType;
    Pushed:= False;
    if N.NodeType = 'defProc' then
    begin
      Hdr:= N.ChildByField('header');
      Ret:= (if Hdr.IsNull then '' else Trim(SrcText(Hdr.ChildByField('type'), PF.Src)));
      { This routine's own params + locals: the same name declared with another type in a different routine must not make it ambiguous here. }
      Scope:= TDictionary<string, string>.Create;
      CollectDeclTypes(N, PF.Src, Scope, True);
      Scopes.Add(Scope);
      Pushed:= True;
    end
    else if N.NodeType = 'assignment' then
    begin
      Lhs:= N.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') then
      begin
        Target:= LowerCase(Trim(SrcText(Lhs, PF.Src)));
        if Target = 'result' then TypeText:= Ret
        else if not LookupType(Target, TypeText) then TypeText:= '';
        { an inline var with no written type, a field of an ancestor in another unit: the fact types what the maps cannot }
        var FactLeaf: string;
        if ((TypeText = '') or (TypeText = AMBIGUOUS_DECL_TYPE)) and (Reader <> nil) and Reader.TypeLeafOf(Lhs, FactLeaf) then
          TypeText:= FactLeaf;
        if ProvenNonString(TypeText) or ((TypeText = '') and AddsArray(N.ChildByField('rhs'))) then
        begin
          P:= N.StartPoint;
          NonString.AddOrSetValue(Format('%d:%d', [Integer(P.Row) + 1, TAstParseCache.CharCol(AFile, P)]), True); { the findings' character column }
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), Ret);
    if Pushed then Scopes.Delete(Scopes.Count - 1);
  end;

begin
  Result:= AFindings;
  if AStore = nil then Exit;
  HasConcat:= False;
  for var F in AFindings do
    if SameText(F.RuleId, RULE_ID) then
    begin
      HasConcat:= True;
      Break;
    end;
  if not HasConcat then Exit;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  TypeMap  := TDictionary<string, string>.Create;
  NonString:= TDictionary<string, Boolean>.Create;
  Scopes   := TObjectList<TDictionary<string, string>>.Create(True);
  Reader   := nil;
  try
    if AFileId > 0 then Reader:= TExprTypeReader.Create(AStore, nil, AFileId, PF.Src);
    CollectDeclTypes(PF.Tree.RootNode, PF.Src, TypeMap, True); { inline `var X: T` too }
    Walk(PF.Tree.RootNode, '');
    if NonString.Count = 0 then Exit;
    Result:= nil;
    for var F in AFindings do
      if not (SameText(F.RuleId, RULE_ID) and NonString.ContainsKey(Format('%d:%d', [F.StartLine, F.StartCol]))) then
        Result:= Result + [F];
  finally
    Reader.Free;
    Scopes.Free;
    NonString.Free;
    TypeMap.Free;
  end;
end; // function

class function TAstChecker.CheckFireDacSqlMismatch(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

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

  { Recognize 'X.SQL.Text := ''<sql>''' and return X (lowercased) + 'select'/'dml'. }
  function MatchSqlTextAssign(const ANode: TTSNode; out AVar, AKind: string): Boolean;  // dl:ok too-many-exit-points@b73e -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    Lhs, Inner, V, Rhs: TTSNode;
    Lit, Up           : string ;
  begin
    Result:= False;
    if ANode.NodeType <> 'assignment' then Exit;
    Lhs:= ANode.ChildByField('lhs');
    if Lhs.IsNull or (Lhs.NodeType <> 'exprDot') then Exit;
    if not SameText(NodeStr(Lhs.ChildByField('rhs')), 'Text') then Exit;
    Inner:= Lhs.ChildByField('lhs');
    if Inner.IsNull or (Inner.NodeType <> 'exprDot') then Exit;
    if not SameText(NodeStr(Inner.ChildByField('rhs')), 'SQL') then Exit;
    V:= Inner.ChildByField('lhs');
    if V.IsNull or (V.NodeType <> 'identifier') then Exit;
    Rhs:= ANode.ChildByField('rhs');
    if Rhs.IsNull or (Rhs.NodeType <> 'literalString') then Exit;
    Lit:= NodeStr(Rhs);
    if (Length(Lit) >= 2) and (Lit[1] = '''') and (Lit[Length(Lit)] = '''') then Lit:= Copy(Lit, 2, Length(Lit) - 2);
    Up:= UpperCase(TrimLeft(Lit));
    if Up.StartsWith('SELECT') or Up.StartsWith('WITH ') then AKind:= 'select'
    else if Up.StartsWith('INSERT') or Up.StartsWith('UPDATE') or Up.StartsWith('DELETE') or Up.StartsWith('MERGE') then AKind:= 'dml'
    else Exit;
    AVar:= LowerCase(NodeStr(V));
    Result:= True;
  end;

  { Recognize 'X.Open' / 'X.ExecSQL' (the exprDot form). }
  function MatchCall(const ANode: TTSNode; out AVar, AMethod: string): Boolean;
  var
    V, M: TTSNode;
    Mn  : string ;
  begin
    Result:= False;
    if ANode.NodeType <> 'exprDot' then Exit;
    V:= ANode.ChildByField('lhs');
    M:= ANode.ChildByField('rhs');
    if V.IsNull or M.IsNull or (V.NodeType <> 'identifier') or (M.NodeType <> 'identifier') then Exit;
    Mn:= NodeStr(M);
    if SameText(Mn, 'Open') or SameText(Mn, 'ExecSQL') then
    begin
      AVar   := LowerCase(NodeStr(V));
      AMethod:= LowerCase(Mn);
      Result := True;
    end;
  end;

  procedure WalkBody(const N: TTSNode; AMap: TDictionary<string, string>);
  var
    I        : Integer    ;
    V, K, M  : string     ;
    Kind     : string     ;
    P        : TTSPoint   ;
    F        : TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.NodeType = 'defProc' then Exit; { nested routine handled separately }
    if (N.NodeType = 'assignment') and MatchSqlTextAssign(N, V, K) then AMap.AddOrSetValue(V, K)
    else if (N.NodeType = 'exprDot') and MatchCall(N, V, M) then
    begin
      if (AMap.TryGetValue(V, Kind)) and (((M = 'open') and (Kind = 'dml')) or ((M = 'execsql') and (Kind = 'select'))) then begin
          P:= N.StartPoint;
          F:= Default(TLintFinding);
          F.RuleId  := 'firedac-open-execsql-mismatch';
          F.Severity:= 'warning';
          F.Message:= if M = 'open' then 'Open on a data-modifying statement (INSERT/UPDATE/DELETE) -- use ExecSQL; Open expects a result set' else 'ExecSQL on a SELECT -- use Open to fetch the result set; ExecSQL discards it';
          F.FilePath:= AFile;
          F.StartLine:= Integer(P.Row   ) + 1;
          F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
          F.EndLine:= F.StartLine;
          F.EndCol := F.StartCol + 1;
          Findings.Add(F);
        end;
    end;
    for I:= 0 to N.ChildCount - 1 do WalkBody(N.Child(I), AMap);
  end; // procedure

  procedure VisitProcs(const N: TTSNode);
  var
    I   : Integer                     ;
    Body: TTSNode                     ;
    Map : TDictionary<string, string> ;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then
    begin
      Body:= N.ChildByField('body');
      if not Body.IsNull then
      begin
        Map:= TDictionary<string, string>.Create;
        try
          WalkBody(Body, Map);
        finally
          Map.Free;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do VisitProcs(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try

    VisitProcs(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckUnprotectedFree(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;
  Locals  : TDictionary<string, Boolean>; { the current routine's declared local var names }
  Handed  : TDictionary<string, Boolean>; { locals the routine hands off: a call argument or an assignment source }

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

  { Src[AFrom..ATo-1] as text; '' when the range is outside the buffer. }
  function SrcSpan(AFrom, ATo: Integer): string;
  begin
    Result:= '';
    if (AFrom < 0) or (ATo > Length(Src)) or (AFrom >= ATo) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, AFrom, ATo - AFrom);
  end;

  { SLZ-RULE1: True when only whitespace and ';' lie between AFrom and ATo -- the
    Free is the very next statement after the Create, so nothing between can raise. }
  function OnlySeparators(AFrom, ATo: Integer): Boolean;
  begin
    Result:= (AFrom < ATo) and (Trim(SrcSpan(AFrom, ATo).Replace(';', '')) = '');
  end;

  { SLZ-RULE1: True when the statement after byte AFrom is 'AVar := nil'. }
  function NilAssignFollows(AFrom: Integer; const AVar: string): Boolean;
  const
    NIL_TAIL_BYTES = 256; { an 'X := nil' statement fits easily }
  begin
    Result:= TRegEx.IsMatch(SrcSpan(AFrom, if AFrom + NIL_TAIL_BYTES < Length(Src) then AFrom + NIL_TAIL_BYTES else Length(Src)),
      '\A[\s;]*' + TRegEx.Escape(AVar) + '\s*:=\s*nil\b', [roIgnoreCase]);
  end;

  { A constructed local the rule tracks (never Result). }
  function Tracked(const AVar: string; AConstructed: TDictionary<string, Integer>): Boolean;
  begin
    Result:= (AVar <> 'result') and Locals.ContainsKey(AVar) and AConstructed.ContainsKey(AVar);
  end;

  { SLZ-RULE1: the three ownership shapes that are not an unprotected Free. }
  function OwnershipExempt(const AFree: TTSNode; const AVar: string; AInTry, AInBranch: Boolean; AConstructedEnd: Integer): Boolean;
  begin
    Result:= AInTry and NilAssignFollows(Integer(AFree.EndByte), AVar);
    Result:= Result or (AInBranch and Handed.ContainsKey(AVar));
    Result:= Result or OnlySeparators(AConstructedEnd, Integer(AFree.StartByte));
    { 2.9: only a test that the object is there, which raises when it is not }
    Result:= Result or TRegEx.IsMatch(SrcSpan(AConstructedEnd, Integer(AFree.StartByte)),
      '^[\s;]*if\s+(?:not\s+Assigned\s*\(\s*(\w+)\s*\)|(\w+)\s*=\s*nil)\s+then\s+raise\b[^;]*;\s*$', [roIgnoreCase]);
  end;

  { SLZ-RULE1: every local the routine passes as a call argument (FreeAndNil /
    Assigned excepted) or assigns to something else -- a possible ownership
    hand-off (EnumMems.Add(En, Members), Result := L). }
  procedure CollectHanded(const N: TTSNode);
  var
    I      : Integer;
    Ent, Ar: TTSNode;
    Rhs    : TTSNode;
  begin
    if N.IsNull or (N.NodeType = 'defProc') then Exit;
    if N.NodeType = 'exprCall' then
    begin
      Ent:= N.ChildByField('entity');
      Ar := N.ChildByField('args');
      if (not Ar.IsNull) and not ((not Ent.IsNull) and (Ent.NodeType = 'identifier') and (SameText(NodeStr(Ent), 'FreeAndNil') or SameText(NodeStr(Ent), 'Assigned'))) then
        for I:= 0 to Ar.NamedChildCount - 1 do
          if Ar.NamedChild(I).NodeType = 'identifier' then Handed.AddOrSetValue(LowerCase(NodeStr(Ar.NamedChild(I))), True);
    end
    else if N.NodeType = 'assignment' then
    begin
      Rhs:= N.ChildByField('rhs');
      if (not Rhs.IsNull) and (Rhs.NodeType = 'identifier') then Handed.AddOrSetValue(LowerCase(NodeStr(Rhs)), True);
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectHanded(N.NamedChild(I));
  end;

  { 'X := <something>.Create[...]' (paren or no-paren) -> returns lowercased X. }
  function IsConstruction(const ANode: TTSNode; out AVar: string): Boolean;
  var
    Lhs, Rhs, Ent, Mth: TTSNode;
    HasMth            : Boolean;
  begin
    Result:= False;
    if ANode.NodeType <> 'assignment' then Exit;
    Lhs:= ANode.ChildByField('lhs');
    if Lhs.IsNull or (Lhs.NodeType <> 'identifier') then Exit;
    Rhs:= ANode.ChildByField('rhs');
    if Rhs.IsNull then Exit;
    HasMth:= False;
    if Rhs.NodeType = 'exprDot' then
    begin
      Mth:= Rhs.ChildByField('rhs');
      HasMth:= True;
    end
    else if Rhs.NodeType = 'exprCall' then
    begin
      Ent:= Rhs.ChildByField('entity');
      if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then
      begin
        Mth:= Ent.ChildByField('rhs');
        HasMth:= True;
      end;
    end;
    if (not HasMth) or Mth.IsNull or (Mth.NodeType <> 'identifier') then Exit;
    if not UpperCase(NodeStr(Mth)).StartsWith('CREATE') then Exit;
    AVar:= LowerCase(NodeStr(Lhs));
    Result:= True;
  end;

  { 'X.Free' (exprDot) or 'FreeAndNil(X)' (exprCall) -> returns lowercased X. }
  function IsFree(const ANode: TTSNode; out AVar: string): Boolean;
  var
    Lhs, Rhs, Ent, Args, A0: TTSNode;
  begin
    Result:= False;
    if ANode.NodeType = 'exprDot' then
    begin
      Lhs:= ANode.ChildByField('lhs');
      Rhs:= ANode.ChildByField('rhs');
      if (not Lhs.IsNull) and (not Rhs.IsNull) and (Lhs.NodeType = 'identifier') and (Rhs.NodeType = 'identifier') and SameText(NodeStr(Rhs), 'Free') then
      begin
        AVar:= LowerCase(NodeStr(Lhs));
        Result:= True;
      end;
    end
    else if ANode.NodeType = 'exprCall' then
    begin
      Ent:= ANode.ChildByField('entity');
      if (not Ent.IsNull) and (Ent.NodeType = 'identifier') and SameText(NodeStr(Ent), 'FreeAndNil') then
      begin
        Args:= ANode.ChildByField('args');
        if (not Args.IsNull) and (Args.NamedChildCount >= 1) then
        begin
          A0:= Args.NamedChild(0);
          if A0.NodeType = 'identifier' then
          begin
            AVar:= LowerCase(NodeStr(A0));
            Result:= True;
          end;
        end;
      end;
    end;
  end;

  { Populate ASet with the routine's declared local var names (the 'local' declVars
    block). Used to restrict the rule to LOCALS -- class fields, Result, and params
    are not in here, so created-and-freed fields/Result are not flagged (FP-7). }
  procedure CollectLocals(const ADefProc: TTSNode; ASet: TDictionary<string, Boolean>);
  var
    Loc, Item, NameId, TypeNode: TTSNode;
    I, J, TypeStart            : Integer;
  begin
    Loc:= ADefProc.ChildByField('local');
    if Loc.IsNull then Exit;
    for I:= 0 to Loc.NamedChildCount - 1 do
    begin
      Item:= Loc.NamedChild(I);
      if Item.NodeType <> 'declVar' then Continue;
      TypeNode:= Item.ChildByField('type');
      TypeStart:= if TypeNode.IsNull then MaxInt else Integer(TypeNode.StartByte);
      for J:= 0 to Item.NamedChildCount - 1 do
      begin
        NameId:= Item.NamedChild(J);
        if (NameId.NodeType = 'identifier') and (Integer(NameId.StartByte) < TypeStart) then
          ASet.AddOrSetValue(LowerCase(NodeStr(NameId)), True);
      end;
    end;
  end;

  { AConstructed maps a constructed local to the END byte of its construction
    statement. SLZ-RULE1 2026-11-19 exempts three ownership shapes (self-LoopZero,
    5 of 7 findings false): Free + 'X := nil' inside a try (the enclosing try owns
    X, FormsMap:960); a Free on an if/case branch of a routine that elsewhere hands
    X off (AstChecks:3122/5591); and Create; Free with nothing between (MigrateDbs:85). }
  { The locals the finally part of ATry frees: that try protects them, so a second Free inside it is no leak. }
  function FreedInFinally(const ATry: TTSNode): TArray<string>;
  var
    Freed: TArray<string>;

    procedure Note(const N: TTSNode);
    var
      V: string;
    begin
      if N.IsNull or (N.NodeType = 'defProc') then Exit;
      if IsFree(N, V) then Freed:= Freed + [V];
      for var K: Integer:= 0 to N.NamedChildCount - 1 do Note(N.NamedChild(K));
    end;

  begin
    Freed:= nil;
    var InPart: Boolean:= False;
    for var K: Integer:= 0 to ATry.ChildCount - 1 do
      if ATry.Child(K).NodeType = 'kFinally' then InPart:= True
      else if InPart then Note(ATry.Child(K));
    Result:= Freed;
  end;

  procedure WalkBody(const N: TTSNode; AInFinally, AInTry, AInBranch: Boolean; AConstructed: TDictionary<string, Integer>;
    const AGuarded: TArray<string>);
  var
    I  : Integer    ;
    V  : string     ;
    Lf : Boolean    ;
    Br : Boolean    ;
    Own: TArray<string>;
    C  : TTSNode    ;
    P  : TTSPoint   ;
    F  : TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.NodeType = 'defProc' then Exit; { nested routine handled separately }
    if (N.NodeType = 'assignment') and IsConstruction(N, V) then AConstructed.AddOrSetValue(V, Integer(N.EndByte))
    else if (not AInFinally) and IsFree(N, V) and Tracked(V, AConstructed) and not MatchStr(V, AGuarded)
      and not OwnershipExempt(N, V, AInTry, AInBranch, AConstructed[V]) then
    begin
      P:= N.StartPoint;
      F:= Default(TLintFinding);
      F.RuleId  := 'unprotected-object-free';
      F.Severity:= 'warning';
      F.Message := Format('Object %s is created and freed without try-finally -- it leaks if code in between raises; wrap creation and use in try..finally', [SpellingIn(NodeStr(N), V)]);
      F.FilePath:= AFile;
      F.StartLine:= Integer(P.Row   ) + 1;
      F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
      F.EndLine:= F.StartLine;
      F.EndCol := F.StartCol + 1;
      Findings.Add(F);
    end;
    if N.NodeType = 'try' then
    begin
      Lf:= False;
      Own:= FreedInFinally(N);
      for I:= 0 to N.ChildCount - 1 do
      begin
        C:= N.Child(I);
        { both finally AND except are protected/cleanup regions -- a Free there is
          not an unprotected leak (FP-7: free-in-except then re-raise is the idiom). }
        if (C.NodeType = 'kFinally') or (C.NodeType = 'kExcept') then Lf:= True;
        WalkBody(C, AInFinally or Lf, True, AInBranch, AConstructed, AGuarded + Own);
      end;
      { a Free after the try is a second one; a new Create puts the local back }
      for V in Own do AConstructed.Remove(V);
    end
    else
    begin
      Br:= AInBranch or (N.NodeType = 'if') or (N.NodeType = 'ifElse') or (N.NodeType = 'case') or (N.NodeType = 'caseCase');
      for I:= 0 to N.ChildCount - 1 do WalkBody(N.Child(I), AInFinally, AInTry, Br, AConstructed, AGuarded);
    end;
  end; // procedure

  procedure VisitProcs(const N: TTSNode);
  var
    I   : Integer                    ;
    Body: TTSNode                    ;
    Con : TDictionary<string, Integer>;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then
    begin
      Body:= N.ChildByField('body');
      if not Body.IsNull then
      begin
        Con   := TDictionary<string, Integer>.Create;
        Locals:= TDictionary<string, Boolean>.Create;
        Handed:= TDictionary<string, Boolean>.Create;
        try
          CollectLocals(N, Locals);
          CollectHanded(Body);
          WalkBody(Body, False, False, False, Con, nil);
        finally
          Con.Free;
          Locals.Free;
          Handed.Free;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do VisitProcs(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  { 2.9: a test that raises has failed and its process ends soon: what it did not free costs nothing }
  if TRegEx.IsMatch(SrcSpan(0, Length(Src)), '\buses\b[^;]*\b(?:DUnitX\.)?TestFramework\b', [roIgnoreCase]) then Exit;
  Findings:= TList<TLintFinding>.Create;
  try

    VisitProcs(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

type
  /// <summary>One class of the interface-reference-cycle graph.</summary>
  TCycNode = record
    Key      : string        ; { lowercased unit.outer.class: two units may declare the same class name }
    NameLow  : string        ; { lowercased bare class name: the first sort key, so a cycle is reported at its lowest name }
    Disp     : string        ; { display class name }
    UnitKey  : string        ; { lowercased unit name; + '@path' for a second file of the same unit name }
    UnitDisp : string        ;
    Path     : string        ;
    Line     : Integer       ;
    Col      : Integer       ;
    Holds    : TArray<string>; { lowercased interface names held via strong fields }
    Fields   : TArray<string>; { field=interface of every strong field, both lowercased }
    Written  : TArray<string>; { fields that a property writes }
    Fixed    : TArray<string>; { those of Holds whose every field is set in the constructor only, to a parameter: the object behind it is older }
    Elements : TArray<string>; { those of Holds that are elements of a list or an array }
    Parent   : string        ; { the first name of the ancestor list }
    Counts   : Boolean       ; { the class declares its own _AddRef }
    Impls    : TArray<string>; { lowercased interface names in the ancestor list }
    UsesUnits: TArray<string>; { lowercased unit names of the uses clauses above the class, in source order }
  end;

/// <summary>The shortest path from AFrom to ATo (both included); nil when ATo is not reachable.</summary>
/// <remarks>Breadth-first over sorted neighbour lists, so equal-length paths always resolve the same way.</remarks>
function CycShortestPath(const AAdj: TArray<TArray<Integer>>; AFrom, ATo: Integer): TArray<Integer>;
var
  Prev : TArray<Integer>; { node -> predecessor + 1; 0 = not visited }
  Queue: TList<Integer>  ;
  Head : Integer         ;
  Cur  : Integer         ;
  Nxt  : Integer         ;
begin
  Result:= nil;
  SetLength(Prev, Length(AAdj));
  Queue:= TList<Integer>.Create;
  try
    Queue.Add(AFrom);
    Prev[AFrom]:= AFrom + 1;  // dl:ok index-possibly-out-of-range@fbea -- REVIEWED 2026-12-23 IFACECYCLEQNAME26: graph node index: every value comes from the 0..Length(AAdj)-1 loop that built the neighbour lists (BuildEdges), and Prev has Length(AAdj) elements
    Head:= 0;
    while (Head < Queue.Count) and (Prev[ATo] = 0) do  // dl:ok index-possibly-out-of-range@6119 -- REVIEWED 2026-12-23 IFACECYCLEQNAME26: graph node index: every value comes from the 0..Length(AAdj)-1 loop that built the neighbour lists (BuildEdges), and Prev has Length(AAdj) elements
    begin
      Cur:= Queue[Head];  // dl:ok index-possibly-out-of-range@f0b8 -- REVIEWED 2026-12-23 IFACECYCLEQNAME26: graph node index: every value comes from the 0..Length(AAdj)-1 loop that built the neighbour lists (BuildEdges), and Prev has Length(AAdj) elements
      Inc(Head);
      for Nxt in AAdj[Cur] do  // dl:ok index-possibly-out-of-range@e566 -- REVIEWED 2026-12-23 IFACECYCLEQNAME26: graph node index: every value comes from the 0..Length(AAdj)-1 loop that built the neighbour lists (BuildEdges), and Prev has Length(AAdj) elements
        if Prev[Nxt] = 0 then
        begin
          Prev[Nxt]:= Cur + 1;
          Queue.Add(Nxt);
        end;
    end;
    if Prev[ATo] = 0 then Exit;
    Cur:= ATo;
    while Cur <> AFrom do
    begin
      Insert(Cur, Result, 0);
      Cur:= Prev[Cur] - 1;  // dl:ok index-possibly-out-of-range@f0fd -- REVIEWED 2026-12-23 IFACECYCLEQNAME26: graph node index: every value comes from the 0..Length(AAdj)-1 loop that built the neighbour lists (BuildEdges), and Prev has Length(AAdj) elements
    end;
    Insert(AFrom, Result, 0);
  finally
    Queue.Free;
  end;
end;

class function TAstChecker.CheckInterfaceCycles(const AFiles: TArray<string>): TArray<TLintFinding>;
const
  CWEAK_LOOKBACK = 80; { bytes before a field searched for its [weak] / [unsafe] attribute list }
  OWN_FIELD      = '=own';
var
  Findings : TList<TLintFinding>                    ;
  Nodes    : TList<TCycNode>                        ;
  NodeIx   : TDictionary<string, Integer>           ; { TCycNode.Key -> index in Nodes (extraction only: Nodes is sorted later) }
  UnitPath : TDictionary<string, string>            ; { unitLower -> the first file that declares it }
  IntfUnits: TObjectDictionary<string, TStringList> ; { intfLower -> unit keys that declare it }
  FieldOwners: TDictionary<string, Boolean>         ; { class.field of the interface fields of the unit being read }
  Later    : TDictionary<Int64, Boolean>            ; { edges that can be set when both objects exist: every real ring has one }
  Covered  : TDictionary<Int64, Boolean>            ; { edges that are part of a reported cycle }
  Adj      : TArray<TArray<Integer>>                ; { class -> classes that implement an interface it holds, ascending }
  Path     : string                                 ;

  function LeadIdent(const S: string): string;
  var
    T: string ;
    I: Integer;
  begin
    T:= Trim(S);
    I:= 1;
    while (I <= Length(T)) and IsNameChar(T[I]) do Inc(I);
    Result:= Copy(T, 1, I - 1);
  end;

  procedure ExtractFile(const APath: string);
  var
    Src      : TBytes        ;
    PF       : TParsedFile   ;
    UnitDisp : string        ;
    UnitKey  : string        ;
    UsesUnits: TArray<string>; { filled in source order, so a class sees exactly the clauses above it }

    function NodeStr(const N: TTSNode): string;
    var
      S, E, Ln: Integer;
    begin
      Result:= '';
      if N.IsNull then Exit;
      S:= Integer(N.StartByte);
      E:= Integer(N.EndByte);
      Ln:= E - S;
      if (Ln <= 0) or (S < 0) or (E > Length(Src)) then Exit;
      Result:= TEncoding.UTF8.GetString(Src, S, Ln);
    end;

    { IFACECYCLE25: True when the field is declared [weak] / [unsafe] -- the attribute list sits before the
      field name, in the node or just before it (back to the previous ';'). Such a reference is not counted. }
    function IsWeakField(const N: TTSNode): Boolean;
    var
      Pre, Txt: string;
      S, B, K : Integer;
    begin
      Txt:= NodeStr(N);
      K:= Pos(':', Txt);
      if K > 0 then Txt:= Copy(Txt, 1, K - 1);
      S:= Integer(N.StartByte);
      B:= Max(0, S - CWEAK_LOOKBACK);
      Pre:= if S <= Length(Src) then TEncoding.UTF8.GetString(Src, B, S - B) else '';
      K:= LastDelimiter(';', Pre);
      if K > 0 then Pre:= Copy(Pre, K + 1, MaxInt);
      Txt:= LowerCase(Pre + ' ' + Txt);
      Result:= Txt.Contains('[weak') or Txt.Contains('[unsafe');
    end;

    { IFACECYCLE25: [weak]/[unsafe] fields hold no strong reference and add no edge. A same-interface wrapper
      field is NOT skipped: static analysis cannot tell a decorator chain from a real cycle (folder/file nodes). }
    { a private field without an attribute: only this unit sets it, and no container does }
    function IsOwnField(const N: TTSNode): Boolean;
    begin
      var Before: Integer:= Integer(N.StartByte);
      while (Before > 0) and (Src[Before - 1] <= Ord(' ')) do Dec(Before);
      if NodeStr(N).StartsWith('[') or ((Before > 0) and (Src[Before - 1] = Ord(']'))) then Exit(False);
      Result:= False;
      for var I: Integer:= 0 to N.Parent.NamedChildCount - 1 do Result:= Result or (N.Parent.NamedChild(I).NodeType = 'kPrivate');
    end;

    { AFields: name=interface, name=interface=own for the fields of IsOwnField }
    procedure CollectFields(const N: TTSNode; AHolds: TList<string>; var AElements, AFields: TArray<string>);  // dl:ok deep-nesting@7158 -- REVIEWED 2027-01-01: FALSE318C: one more step in a walk over fields and interfaces; a split would only carry the same variables along
    var
      I  : Integer;
      Tn : TTSNode;
    begin
      if N.IsNull then Exit;
      if N.NodeType = 'declField' then
      begin
        Tn:= N.ChildByField('type');
        if not Tn.IsNull then
        begin
          { 2.12: also uApi.IFoo, array of IFoo and TList<IFoo> }
          var Elements: TArray<string>;
          var Held: TArray<string>:= HeldInterfacesOf(NodeStr(Tn), Elements);
          if (Length(Held) > 0) and not IsWeakField(N) then
          begin
            AHolds.AddRange(Held);
            AElements:= AElements + Elements;
            var Own: string:= if IsOwnField(N) then OWN_FIELD else '';
            for var K: Integer:= 0 to N.NamedChildCount - 1 do
              if N.NamedChild(K).NodeType = 'identifier' then
                for var Name: string in Held do AFields:= AFields + [LowerCase(NodeStr(N.NamedChild(K))) + '=' + Name + Own];
          end;
        end;
      end;
      for I:= 0 to N.NamedChildCount - 1 do CollectFields(N.NamedChild(I), AHolds, AElements, AFields);
    end;

    { the node of kind AKind that a type declaration's right side is, or holds directly }
    function FindShape(const ATypeN: TTSNode; const AKind: string; out AShape: TTSNode): Boolean;
    begin
      AShape:= ATypeN;
      if ATypeN.NodeType = AKind then Exit(True);
      for var I: Integer:= 0 to ATypeN.ChildCount - 1 do
      begin
        AShape:= ATypeN.Child(I);
        if AShape.NodeType = AKind then Exit(True);
      end;
      Result:= False;
    end;

    procedure AddIntf(const AName: string);
    var
      Lst: TStringList;
    begin
      if not IntfUnits.TryGetValue(AName, Lst) then
      begin
        Lst:= TStringList.Create;
        IntfUnits.Add(AName, Lst);
      end;
      if Lst.IndexOf(UnitKey) < 0 then Lst.Add(UnitKey);
    end;

    procedure AddClass(const ANameN, ACls: TTSNode; const AOuter: string);
    var
      Ch     : TTSNode      ;
      I      : Integer      ;
      Old    : Integer      ;
      P      : string       ;
      Holds  : TList<string>;
      Nd     : TCycNode     ;
      Pt     : TTSPoint     ;
    begin
      Nd:= Default(TCycNode);
      Nd.Disp   := NodeStr(ANameN);
      Nd.NameLow:= LowerCase(Nd.Disp);
      Nd.Key    := UnitKey + '.' + AOuter + Nd.NameLow;
      { implemented interfaces = direct typeref children with an I-prefix name }
      for I:= 0 to ACls.ChildCount - 1 do
      begin
        Ch:= ACls.Child(I);
        if Ch.NodeType = 'typeref' then
        begin
          P:= QualifiedNameOf(NodeStr(Ch));
          if Nd.Parent = '' then Nd.Parent:= P;
          if HasInterfaceName(P) then Nd.Impls:= Nd.Impls + [LowerCase(P)];
        end;
      end;
      Holds:= TList<string>.Create;
      try
        CollectFields(ACls, Holds, Nd.Elements, Nd.Fields);
        Nd.Holds:= Holds.ToArray;
      finally
        Holds.Free;
      end;
      var Declared: string:= NodeStr(ACls);
      Nd.Counts:= ContainsText(Declared, '_AddRef');
      for var Writer: TMatch in TRegEx.Matches(Declared, '\bwrite\s+(\w+)', [roIgnoreCase]) do Nd.Written:= Nd.Written + [LowerCase(Writer.Groups[1].Value)];
      for var Field: string in Nd.Fields do FieldOwners.AddOrSetValue(Nd.NameLow.Split(['<'])[0] + '.' + Field.Split(['='])[0], True);
      Pt:= ANameN.StartPoint;
      Nd.UnitKey  := UnitKey;
      Nd.UnitDisp := UnitDisp;
      Nd.UsesUnits:= UsesUnits;
      Nd.Path     := APath;
      Nd.Line     := Integer(Pt.Row) + 1;
      Nd.Col      := TAstParseCache.CharCol(APath, Pt);
      if NodeIx.TryGetValue(Nd.Key, Old) then
      begin
        { a forward declaration or another $IFDEF arm: the last one stands, the ancestor lists add up }
        Nd.Impls:= Nodes[Old].Impls + Nd.Impls;
        Nodes[Old]:= Nd;
      end
      else NodeIx.Add(Nd.Key, Nodes.Add(Nd));
    end;

    procedure Walk(const N: TTSNode; const AOuter: string);
    var
      I    : Integer;
      NameN: TTSNode;
      TypeN: TTSNode;
      Shp  : TTSNode;
      Outer: string ;
    begin
      if N.IsNull then Exit;
      Outer:= AOuter;
      if N.NodeType = 'declUsesUnit' then
      begin
        for I:= 0 to N.NamedChildCount - 1 do
          if N.NamedChild(I).NodeType = 'moduleName' then UsesUnits:= UsesUnits + [LowerCase(Trim(NodeStr(N.NamedChild(I))))];
        Exit;
      end;
      if N.NodeType = 'declType' then
      begin
        NameN:= N.ChildByField('name');
        TypeN:= N.ChildByField('type');
        if not NameN.IsNull and not TypeN.IsNull and (NodeStr(NameN) <> '') then
          if FindShape(TypeN, 'declClass', Shp) then
          begin
            AddClass(NameN, Shp, AOuter);
            Outer:= AOuter + LowerCase(NodeStr(NameN)) + '.';
          end
          else if FindShape(TypeN, 'declIntf', Shp) then AddIntf(LowerCase(LeadIdent(NodeStr(NameN))));
      end;
      for I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), Outer);
    end;

    { 2.18: the interfaces whose fields a class sets in its constructor only, and to a parameter of it. Such an object is older than
      its holder, so a ring of such fields alone cannot close. AFirst: the first class of this file in Nodes. }
    procedure FindFixedFields(AFirst: Integer);
    const
      BY_PARAMETER = '|param';
      TO_NIL       = '|nil';
    var
      Writes: TArray<string>; { class|field|how; no class when the object is named }
      Handed: TStringList   ;
      Named : TStringList   ; { the names in the code of the routines }

      function ClassOfMethod(const AProc: TTSNode): string;  // dl:ok routine-nesting-depth@dd38 -- REVIEWED 2027-01-01: FALSE318C: a helper of FindFixedFields alone, which reads the tree of the unit CheckInterfaceCycles has open
      begin
        Result:= '';
        if AProc.IsNull then Exit;
        var Name: string:= LowerCase(TRegEx.Replace(NodeStr(AProc.ChildByField('header').ChildByField('name')), '<[^<>]*>|\s', ''));
        Name:= TRegEx.Replace(Name, '<[^<>]*>', '');
        var Dot: Integer:= Name.LastIndexOf('.');
        if Dot < 0 then Exit;
        Name:= Name.Substring(0, Dot);
        Result:= Name.Substring(Name.LastIndexOf('.') + 1);
      end;

      function IsParameterOfConstructor(const AProc, AValue: TTSNode): Boolean;  // dl:ok routine-nesting-depth@f0ff -- REVIEWED 2027-01-01: FALSE318C: a helper of FindFixedFields alone, which reads the tree of the unit CheckInterfaceCycles has open
      begin
        if AProc.IsNull or (AValue.NodeType <> 'identifier') then Exit(False);
        var Header: string:= NodeStr(AProc.ChildByField('header'));
        Result:= StartsText('constructor', Header.Trim)
          and TRegEx.IsMatch(Header, '[(;,]\s*((const|\[\w+\])\s+)*([\w\s,]*,\s*)?' + TRegEx.Escape(NodeStr(AValue)) + '\s*[,:;)]', [roIgnoreCase]);
      end;

      procedure Scan(const N, AProc: TTSNode);  // dl:ok routine-nesting-depth@6a75 -- REVIEWED 2027-01-01: FALSE318C: a helper of FindFixedFields alone, which reads the tree of the unit CheckInterfaceCycles has open
      begin
        if N.IsNull then Exit;
        if (N.NodeType = 'identifier') and not AProc.IsNull then Named.Add(LowerCase(NodeStr(N)));
        if N.NodeType = 'assignment' then
        begin
          var Target: TTSNode:= N.ChildByField('lhs');
          var Value: TTSNode:= N.ChildByField('rhs');
          var Name: string:= LowerCase(NodeStr(Target));
          var Owner: string:= '';
          if Name.StartsWith('self.') then Name:= Name.Substring(Length('self.'));
          if not Name.Contains('.') then Owner:= ClassOfMethod(AProc);
          Name:= Name.Substring(Name.LastIndexOf('.') + 1);
          var How: string:= '|other';
          if SameText(NodeStr(Value), 'nil') then How:= TO_NIL
          else if (Owner <> '') and IsParameterOfConstructor(AProc, Value) then How:= BY_PARAMETER;
          Writes:= Writes + [Owner + '|' + Name + How];
        end
        else if N.NodeType = 'exprCall' then
        begin
          { Supports(X, IFoo, FFoo): a call may set what it is given, but a constructor only reads it }
          var Arguments: TTSNode:= N.ChildByField('args');
          if not Arguments.IsNull and not EndsText('.Create', NodeStr(N.ChildByField('entity'))) then
            for var I: Integer:= 0 to Arguments.NamedChildCount - 1 do
              if Arguments.NamedChild(I).NodeType = 'identifier' then Handed.Add(LowerCase(NodeStr(Arguments.NamedChild(I))));
        end;
        for var I: Integer:= 0 to N.NamedChildCount - 1 do Scan(N.NamedChild(I), if N.NodeType = 'defProc' then N else AProc);
      end;

      { AIsOwn: nothing outside this unit sets the field, so one that the code reads and never sets holds nothing }
      function IsFixed(const ANode: TCycNode; const AField: string; AIsOwn: Boolean): Boolean;  // dl:ok routine-nesting-depth@d8ed -- REVIEWED 2027-01-01: FALSE318C: a helper of FindFixedFields alone, which reads the tree of the unit CheckInterfaceCycles has open
      begin
        Result:= False;
        if Handed.IndexOf(AField) >= 0 then Exit;
        Result:= AIsOwn and (Named.IndexOf(AField) >= 0);
        var Name: string:= ANode.NameLow.Split(['<'])[0];
        for var Write: string in Writes do
        begin
          var Part: TArray<string>:= Write.Split(['|']);
          if (Part[1] <> AField) or Write.EndsWith(TO_NIL) then Continue;
          { a method of another class of the unit that has the same field name sets its own }
          if (Part[0] <> Name) and (Part[0] <> '') and FieldOwners.ContainsKey(Part[0] + '.' + AField) then Continue;
          if (Part[0] <> Name) or not Write.EndsWith(BY_PARAMETER) then Exit(False);
          Result:= True;
        end;
      end;

    begin
      if FieldOwners.Count = 0 then Exit;
      Writes:= nil;
      Handed:= TStringList.Create;
      Named:= TStringList.Create;
      try
        Handed.Sorted:= True;
        Handed.Duplicates:= dupIgnore;
        Named.Sorted:= True;
        Named.Duplicates:= dupIgnore;
        Scan(PF.Tree.RootNode, Default(TTSNode));
        for var I: Integer:= AFirst to Nodes.Count - 1 do
        begin
          var Nd: TCycNode:= Nodes[I];
          var Open: TArray<string>:= nil;
          for var Pair: string in Nd.Fields do
            if not IsFixed(Nd, Pair.Split(['='])[0], Pair.EndsWith(OWN_FIELD)) or MatchStr(Pair.Split(['='])[0], Nd.Written) then Open:= Open + [Pair.Split(['='])[1]];
          for var Name: string in Nd.Holds do
            if not MatchStr(Name, Open) then Nd.Fixed:= Nd.Fixed + [Name];
          Nodes[I]:= Nd;
        end;
      finally
        Handed.Free;
        Named.Free;
      end;
    end;

    { the unit's own name (the file name for a program or an include file) }
    procedure ReadUnitName;
    var
      Root : TTSNode;
      Top  : TTSNode;
      First: string ;
    begin
      UnitDisp:= ChangeFileExt(ExtractFileName(APath), '');
      Root:= PF.Tree.RootNode;
      for var I: Integer:= 0 to Root.NamedChildCount - 1 do
      begin
        Top:= Root.NamedChild(I);
        if Top.NodeType <> 'unit' then Continue;
        for var J: Integer:= 0 to Top.NamedChildCount - 1 do
          if Top.NamedChild(J).NodeType = 'moduleName' then
          begin
            UnitDisp:= Trim(NodeStr(Top.NamedChild(J)));
            Break;
          end;
        Break;
      end;
      UnitKey:= LowerCase(UnitDisp);
      if not UnitPath.TryGetValue(UnitKey, First) then UnitPath.Add(UnitKey, APath)
      else if not SameText(First, APath) then UnitKey:= UnitKey + '@' + LowerCase(APath);
    end;

  begin
    if not TFile.Exists(APath) then Exit;
    PF:= TAstParseCache.Get(APath);
    if PF.Tree = nil then Exit;
    Src:= PF.Src;
    ReadUnitName;
    FieldOwners.Clear;
    var First: Integer:= Nodes.Count;
    Walk(PF.Tree.RootNode, '');
    FindFixedFields(First);
  end; // ExtractFile

  { the interface AName means inside class ANode, as 'unit|name': its own unit, else the last used unit that declares it,
    else the only declaration there is. The bare name when no indexed unit declares it or the choice is open. A qualifier that names a
    unit decides; one that does not is an outer class. }
  function ResolveIntf(const ANode: TCycNode; const AWritten: string): string;
  var
    Units: TStringList;
  begin
    var Dot: Integer:= LastDelimiter('.', AWritten);
    var AName: string:= Copy(AWritten, Dot + 1, MaxInt);
    if not IntfUnits.TryGetValue(AName, Units) then Exit(AName);
    if Dot > 0 then
    begin
      var Qualifier: string:= Copy(AWritten, 1, Dot - 1);
      for var U: string in Units do
        if (U = Qualifier) or U.EndsWith('.' + Qualifier) then Exit(U + '|' + AName);
      if MatchStr(Qualifier, ANode.UsesUnits) then Exit(AWritten); { a unit without a declaration in the index }
    end;
    if Units.IndexOf(ANode.UnitKey) >= 0 then Exit(ANode.UnitKey + '|' + AName);
    for var I: Integer:= High(ANode.UsesUnits) downto 0 do
      for var U: string in Units do
        if (U = ANode.UsesUnits[I]) or U.EndsWith('.' + ANode.UsesUnits[I]) then Exit(U + '|' + AName); { second form: a unit scope name left out }
    Result:= if Units.Count = 1 then Units[0] + '|' + AName else AName;
  end;

  { 2.12: a reference to a form or another component does not keep it alive (TComponent._AddRef counts nothing),
    unless the class or an ancestor declares an _AddRef of its own }
  function IsUncounted(const ANode: TCycNode): Boolean;
  begin
    if ANode.Counts then Exit(False);
    var Parent: string:= ANode.Parent;
    for var Step: Integer:= 1 to 16 do  { a circle of names ends here }
    begin
      if IsUncountedParent(Parent) then Exit(True);
      var Next: string:= '';
      for var Nd: TCycNode in Nodes do
        if SameText(Nd.NameLow, Parent) then
        begin
          if Nd.Counts then Exit(False);
          Next:= Nd.Parent;
        end;
      if Next = '' then Exit(False);
      Parent:= Next;
    end;
    Result:= False;
  end;

  { 2.12: a class that implements IFoo and keeps a list of IFoo is a node of a tree (a filter made of filters): its elements are the
    parts below it }
  function IsTreePart(const ANode: TCycNode; const AHeld: string): Boolean;
  begin
    Result:= False;
    if not MatchStr(AHeld, ANode.Elements) then Exit;
    var Id: string:= ResolveIntf(ANode, AHeld);
    for var Own: string in ANode.Impls do
      if ResolveIntf(ANode, Own) = Id then Exit(True);
  end;

  function EdgeId(AFrom, ATo: Integer): Int64;
  begin
    Result:= Int64(AFrom) * Nodes.Count + ATo;
  end;

  { 2.18: IEnumerable, INotifyPropertyChanged: behind a field of an interface that many classes implement can be any of them, and
    naming each pair of them as a ring is a guess. }
  function HasManyClasses(const AImplementors: TList<Integer>): Boolean;
  const
    MANY = 3; { a class, one for the tests and one more still name the partner }
  begin
    if AImplementors.Count <= MANY then Exit(False);
    var Names: TArray<string>:= nil;
    for var I: Integer in AImplementors do
      if not MatchStr(Nodes[I].NameLow, Names) then Names:= Names + [Nodes[I].NameLow];
    Result:= Length(Names) > MANY;
  end;

  procedure BuildEdges;  // dl:ok deep-nesting@4837 -- REVIEWED 2027-01-01: FALSE318C: one more step in a walk over fields and interfaces; a split would only carry the same variables along
  var
    ImplBy : TObjectDictionary<string, TList<Integer>>; { resolved interface -> implementing classes }
    Targets: TList<Integer>                           ;
    Lst    : TList<Integer>                           ;
    Nm     : string                                   ;
    Id     : string                                   ;
    At     : NativeInt                                ;
  begin
    SetLength(Adj, Nodes.Count);
    ImplBy:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
    Targets:= TList<Integer>.Create;
    try
      for var I: Integer:= 0 to Nodes.Count - 1 do
      begin
        if (Length(Nodes[I].Impls) = 0) or IsUncounted(Nodes[I]) then Continue;
        for Nm in Nodes[I].Impls do
        begin
          Id:= ResolveIntf(Nodes[I], Nm);
          if not ImplBy.TryGetValue(Id, Lst) then
          begin
            Lst:= TList<Integer>.Create;
            ImplBy.Add(Id, Lst);
          end;
          Lst.Add(I);
        end;
      end;
      for var I: Integer:= 0 to Nodes.Count - 1 do
      begin
        Targets.Clear;
        for Nm in Nodes[I].Holds do
          { 2.8: a field of a root interface says nothing about the class behind it }
          if (not MatchStr(Copy(Nm, LastDelimiter('.', Nm) + 1, MaxInt), ['iinterface', 'iunknown', 'idispatch'])) and not IsTreePart(Nodes[I], Nm) and ImplBy.TryGetValue(ResolveIntf(Nodes[I], Nm), Lst)
            and not HasManyClasses(Lst) then
            for var B: Integer in Lst do
              { a self-reference is not a cycle; 2.11: nor is one to the same class in another copy of the unit (a version folder) }
              if (B <> I) and not (SameText(Nodes[B].Disp, Nodes[I].Disp) and SameText(Nodes[B].UnitDisp, Nodes[I].UnitDisp))
              then
              begin
                if not Targets.BinarySearch(B, At) then Targets.Insert(At, B);
                if not MatchStr(Nm, Nodes[I].Fixed) then Later.AddOrSetValue(EdgeId(I, B), True);
              end;
        Adj[I]:= Targets.ToArray;
      end;
    finally
      Targets.Free;
      ImplBy.Free;
    end;
  end;

  { ACycle: the classes in holding order, starting at the lowest one }
  procedure Report(const ACycle: TArray<Integer>);
  var
    F    : TLintFinding  ;
    Names: TArray<string>;
    Head : TCycNode      ;
    Nd   : TCycNode      ;
    Twin : Boolean       ;
  begin
    for var I: Integer:= 0 to High(ACycle) do
    begin
      Covered.AddOrSetValue(EdgeId(ACycle[I], ACycle[(I + 1) mod Length(ACycle)]), True);
      Nd:= Nodes[ACycle[I]];
      Twin:= False;
      for var J: Integer in ACycle do Twin:= Twin or ((J <> ACycle[I]) and SameText(Nodes[J].NameLow, Nd.NameLow));
      Names:= Names + [if Twin then Nd.UnitDisp + '.' + Nd.Disp else Nd.Disp];
    end;
    Head:= Nodes[ACycle[0]];
    F:= Default(TLintFinding);
    F.RuleId   := 'interface-reference-cycle';
    F.Severity := 'warning';
    F.Message  := if Length(ACycle) = 2
      then Format('Interface reference cycle: %s and %s each hold an interface the other implements -- under ARC this leaks; mark one side''s field [weak] or [unsafe]', [Names[0], Names[1]])
      else Format('Interface reference cycle: %s -> %s: each class holds an interface the next one implements -- under ARC this leaks; mark one of these fields [weak] or [unsafe]', [string.Join(' -> ', Names), Names[0]]);
    F.FilePath := Head.Path;
    F.StartLine:= Head.Line;
    F.StartCol := Head.Col;
    F.EndLine  := Head.Line;
    F.EndCol   := Head.Col + Length(Head.Disp);
    Findings.Add(F);
  end;

  { every pair first; then, for each edge no reported cycle covers, the shortest cycle through it }
  procedure ReportCycles;
  var
    Cyc : TArray<Integer>;
    At  : NativeInt      ;
    Lead: Integer        ;
  begin
    for var A: Integer:= 0 to High(Adj) do
      for var B: Integer in Adj[A] do
        if (B > A) and TArray.BinarySearch<Integer>(Adj[B], A, At) and (Later.ContainsKey(EdgeId(A, B)) or Later.ContainsKey(EdgeId(B, A))) then Report([A, B]);
    for var A: Integer:= 0 to High(Adj) do
      for var B: Integer in Adj[A] do
      begin
        if Covered.ContainsKey(EdgeId(A, B)) or not Later.ContainsKey(EdgeId(A, B)) then Continue;
        Cyc:= CycShortestPath(Adj, B, A);
        if Length(Cyc) = 0 then Continue;
        Lead:= 0;
        for var I: Integer:= 1 to High(Cyc) do
          if Cyc[I] < Cyc[Lead] then Lead:= I;
        Report(Copy(Cyc, Lead, Length(Cyc)) + Copy(Cyc, 0, Lead));
      end;
  end;

begin
  Result:= nil;
  Findings := TList<TLintFinding>.Create;
  Nodes    := TList<TCycNode>.Create;
  NodeIx   := TDictionary<string, Integer>.Create;
  UnitPath := TDictionary<string, string>.Create;
  IntfUnits:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  FieldOwners:= TDictionary<string, Boolean>.Create;
  Later    := TDictionary<Int64, Boolean>.Create;
  Covered  := TDictionary<Int64, Boolean>.Create;
  try
    for Path in AFiles do
      if (SameText(ExtractFileExt(Path), '.pas')) or (SameText(ExtractFileExt(Path), '.inc')) then ExtractFile(Path);
    { IFACECYCLEORDER25: index order = lowest class name first, whatever the file / declaration order }
    Nodes.Sort(TComparer<TCycNode>.Construct(
      function(const L, R: TCycNode): Integer
      begin
        Result:= CompareStr(L.NameLow, R.NameLow);
        if Result = 0 then Result:= CompareStr(L.Key, R.Key);
      end));
    BuildEdges;
    ReportCycles;
    Result:= Findings.ToArray;
  finally
    Covered.Free;
    Later.Free;
    FieldOwners.Free;
    IntfUnits.Free;
    UnitPath.Free;
    NodeIx.Free;
    Nodes.Free;
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckUseAfterFree(const AFile: string; const AStore: ISymbolStore;
  const ALibStore: ISymbolStore): TArray<TLintFinding>;
begin
  Result:= CheckFreedUses(AFile, AStore, ALibStore);
end;

class function TAstChecker.CheckUiThread(const AFile: string): TArray<TLintFinding>;
var
  Src      : TBytes                    ;
  PF      : TParsedFile        ;
  Findings : TList<TLintFinding>       ;
  ClassBase: TDictionary<string,string>; { classLower -> base type name (as written) }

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

  { Record className -> base type name for every class declaration. }
  procedure CollectClasses(const N: TTSNode);
  var
    I, J     : Integer;
    NameN    : TTSNode;
    TypeN    : TTSNode;
    Cls      : TTSNode;
    FoundCls : Boolean;
    Ch       : TTSNode;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declType' then
    begin
      NameN:= N.ChildByField('name');
      TypeN:= N.ChildByField('type');
      if (not NameN.IsNull) and (not TypeN.IsNull) then
      begin
        FoundCls:= False;
        if TypeN.NodeType = 'declClass' then begin Cls:= TypeN;
        FoundCls:= True; end
        else
          for J:= 0 to TypeN.ChildCount - 1 do
            if TypeN.Child(J).NodeType = 'declClass' then begin Cls:= TypeN.Child(J);
            FoundCls:= True;
            Break; end;
        if FoundCls then
          for J:= 0 to Cls.ChildCount - 1 do
          begin
            Ch:= Cls.Child(J);
            if Ch.NodeType = 'typeref' then
            begin
              ClassBase.AddOrSetValue(LowerCase(NodeStr(NameN)), NodeStr(Ch));
              Break; { first parent typeref = base class }
            end;
          end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectClasses(N.NamedChild(I));
  end;

  { True when the class's chain of bases, as far as this file declares it, reaches a name
    containing 'thread'. A base declared elsewhere ends the chain: no index here to follow it. }
  function IsThreadClass(const AClass: string): Boolean;
  const
    MAX_CHAIN = 16;
  var
    Name: string;
    Base: string;
    Hop : Integer;
  begin
    Result:= False;
    Name:= LowerCase(AClass);
    for Hop:= 1 to MAX_CHAIN do
    begin
      if not ClassBase.TryGetValue(Name, Base) then Exit;
      Name:= LowerCase(Base);
      if Name.Contains('thread') then Exit(True);
    end;
  end;

  function CalleeLast(const ACall: TTSNode): string;
  var
    Ent: TTSNode;
  begin
    Result:= '';
    Ent:= ACall.ChildByField('entity');
    if Ent.IsNull then Exit;
    if Ent.NodeType = 'identifier' then Result:= NodeStr(Ent)
    else if Ent.NodeType = 'exprDot' then Result:= NodeStr(Ent.ChildByField('rhs'));
  end;

  { TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For, as written. }
  function IsThreadStart(const ACall: TTSNode): Boolean;
  const
    STARTS: array[0..4] of string = ('tthread.createanonymousthread', 'ttask.run', 'ttask.create', 'ttask.future', 'tparallel.for');
  var
    Ent  : TTSNode;
    Name : string ;
    Lt   : Integer;
    Start: string ;
  begin
    Result:= False;
    Ent:= ACall.ChildByField('entity');
    if Ent.IsNull or (Ent.NodeType = 'identifier') then Exit;
    Name:= LowerCase(StringReplace(StringReplace(NodeStr(Ent), '&', '', [rfReplaceAll]), ' ', '', [rfReplaceAll]));
    Lt:= Pos('<', Name);
    if Lt > 0 then Name:= Copy(Name, 1, Lt - 1);
    for Start in STARTS do
      if (Name = Start) or Name.EndsWith('.' + Start) then Exit(True);
  end;

  procedure Flag(const ANode: TTSNode; const AMember: string);
  var
    P: TTSPoint    ;
    F: TLintFinding;
  begin
    P:= ANode.StartPoint;
    F:= Default(TLintFinding);
    F.RuleId  := 'ui-access-in-thread';
    F.Severity:= 'warning';
    F.Message := Format('UI access (.%s) in thread code -- VCL/FMX is not thread-safe; wrap it in Synchronize/Queue', [AMember]);
    F.FilePath:= AFile;
    F.StartLine:= Integer(P.Row   ) + 1;
    F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
    F.EndLine:= F.StartLine;
    F.EndCol := F.StartCol + 1;
    Findings.Add(F);
  end;

  procedure WalkExec(const N: TTSNode);  // dl:ok cyclomatic-complexity@9fd4 -- REVIEWED 2026-11-21 SLZ-S04: measured 33 (max 30); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    I    : Integer;
    Lhs  : TTSNode;
    Rhs  : TTSNode;
    Mname: string ;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if (N.NodeType = 'lambda') or (N.NodeType = 'defProc') then Exit; { likely Synchronize/Queue body, or nested routine }
    { Synchronize(Form1.Repaint) names the method on the main thread's behalf. }
    if (N.NodeType = 'exprCall') and (SameText(CalleeLast(N), 'Synchronize') or SameText(CalleeLast(N), 'Queue')
      or SameText(CalleeLast(N), 'ForceQueue')) then Exit;
    if N.NodeType = 'assignment' then
    begin
      Lhs:= N.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'exprDot') then
      begin
        Rhs:= Lhs.ChildByField('rhs');
        if (not Rhs.IsNull) and (Rhs.NodeType = 'identifier') and SameText(NodeStr(Rhs), 'Caption') then Flag(Lhs, 'Caption');
      end;
    end
    else if N.NodeType = 'exprDot' then
    begin
      Rhs:= N.ChildByField('rhs');
      if (not Rhs.IsNull) and (Rhs.NodeType = 'identifier') then
      begin
        Mname:= NodeStr(Rhs);
        if SameText(Mname, 'SetFocus') or SameText(Mname, 'Repaint') or SameText(Mname, 'BringToFront')
          or SameText(Mname, 'SendToBack') or SameText(Mname, 'ProcessMessages')
          { v151: a modal form and a window invalidation are UI work as well }
          or SameText(Mname, 'ShowModal') or SameText(Mname, 'Invalidate') then Flag(N, Mname);
      end;
    end
    else if N.NodeType = 'exprCall' then
    begin
      { v151: the Dialogs helpers open a modal window on the calling thread.
        Bare calls only -- a qualified X.ShowMessage is somebody else's method. }
      Lhs:= N.ChildByField('entity');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') then
      begin
        Mname:= NodeStr(Lhs);
        if SameText(Mname, 'ShowMessage') or SameText(Mname, 'ShowMessageFmt')
          or SameText(Mname, 'MessageDlg') or SameText(Mname, 'MessageDlgPos') then Flag(N, Mname);
      end;
    end;
    for I:= 0 to N.ChildCount - 1 do WalkExec(N.Child(I));
  end;

  procedure VisitProcs(const N: TTSNode);
  var
    I    : Integer;
    Hdr  : TTSNode;
    Nm   : TTSNode;
    Lhs  : TTSNode;
    Rhs  : TTSNode;
    Body : TTSNode;
    Args : TTSNode;
    Arg  : TTSNode;
    A, B : Integer;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'exprCall') and IsThreadStart(N) then
    begin
      Args:= N.ChildByField('args');
      if not Args.IsNull then
        for A:= 0 to Args.NamedChildCount - 1 do
        begin
          Arg:= Args.NamedChild(A);
          if Arg.NodeType = 'lambda' then
            for B:= 0 to Arg.NamedChildCount - 1 do WalkExec(Arg.NamedChild(B));
        end;
    end;
    if N.NodeType = 'defProc' then
    begin
      Hdr:= N.ChildByField('header');
      if not Hdr.IsNull then
      begin
        Nm:= Hdr.ChildByField('name');
        if (not Nm.IsNull) and (Nm.NodeType = 'genericDot') then
        begin
          Lhs:= Nm.ChildByField('lhs');
          Rhs:= Nm.ChildByField('rhs');
          if ((not Lhs.IsNull) and (not Rhs.IsNull) and (Lhs.NodeType = 'identifier') and SameText(NodeStr(Rhs), 'Execute')) and (IsThreadClass(NodeStr(Lhs))) then begin
              Body:= N.ChildByField('body');
              if not Body.IsNull then WalkExec(Body);
            end;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do VisitProcs(N.NamedChild(I));
  end;

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings := TList<TLintFinding>.Create;
  ClassBase:= TDictionary<string,string>.Create;
  try

    if PF.Tree <> nil then
    begin
      CollectClasses(PF.Tree.RootNode);
      VisitProcs(PF.Tree.RootNode);
    end;
    Result:= Findings.ToArray;
  finally
    ClassBase.Free;
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckGlobalFormVars(const AFile: string): TArray<TLintFinding>;
var
  Src           : TBytes;
  PF      : TParsedFile        ;
  Findings      : TList<TLintFinding>;
  FormClassNames: TDictionary<string, Boolean>;
  RootName      : string; // NOISEFIX-167: name of the .dfm root object ('' when unknown)
  RootClass     : string; // NOISEFIX-167: lower-cased class of the .dfm root ('' when unknown)

  function NodeStr(const ANode: TTSNode): string;
  var B: TBytes;
  begin
    if ANode.IsNull or (ANode.StartByte >= ANode.EndByte) then Exit('');
    SetLength(B, Integer(ANode.EndByte) - Integer(ANode.StartByte));
    Move(Src[ANode.StartByte], B[0], Length(B));
    Result:= TEncoding.UTF8.GetString(B);
  end;

  { NOISEFIX-167: the root line of a TEXT .dfm (`object|inherited|inline Name: TClass`).
    A binary or unreadable form leaves RootName / RootClass empty, and the rule then
    behaves as before (every unit class counts, no variable is exempt). }
  procedure ReadDfmRoot(const ADfm: string);
  var
    Lines: TArray<string>;
    Line : string;
    P    : Integer;
  begin
    RootName:= '';
    RootClass:= '';
    try
      Lines:= ReadSourceFileLines(ADfm);
    except  // FAIL OPEN -- an unreadable .dfm leaves the root unknown and the rule behaves as before
      on E: EInOutError do Exit;
      on E: EFOpenError do Exit;
    end;
    for Line in Lines do
    begin
      var S: string:= Trim(Line);
      if S = '' then Continue;
      if not (StartsText('object ', S) or StartsText('inherited ', S) or StartsText('inline ', S)) then Exit;
      P:= Pos(':', S);
      if P = 0 then Exit;
      RootName:= Trim(Copy(S, Pos(' ', S) + 1, P - Pos(' ', S) - 1));
      S:= Trim(Copy(S, P + 1, MaxInt));
      P:= Pos(' ', S);
      if P > 0 then S:= Copy(S, 1, P - 1);
      P:= Pos('[', S);
      if P > 0 then S:= Copy(S, 1, P - 1);
      RootClass:= LowerCase(Trim(S));
      if RootClass = '' then RootName:= '';
      Exit;
    end;
  end;

  { Pass 1: collect unit-level class type names.
    Mirrors CheckUiThread.CollectClasses: uses ChildByField('name'/'type') to detect
    declType nodes that have a declClass body. Skips defProc/defFunc subtrees. }
  procedure CollectClassNames(const N: TTSNode);
  var
    I     : Integer;
    NmN   : TTSNode;
    TypeN : TTSNode;
    IsClass: Boolean;
    ClsName: string;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'defProc') or (N.NodeType = 'defFunc') then Exit;
    if N.NodeType = 'declType' then
    begin
      NmN  := N.ChildByField('name');
      TypeN := N.ChildByField('type');
      IsClass:= False;
      if not TypeN.IsNull then
      begin
        if TypeN.NodeType = 'declClass' then IsClass:= True
        else
          for I:= 0 to TypeN.ChildCount - 1 do
            if TypeN.Child(I).NodeType = 'declClass' then begin IsClass:= True;
            Break; end;
      end;
      if IsClass and (not NmN.IsNull) then
      begin
        ClsName:= LowerCase(NodeStr(NmN));
        if ClsName <> '' then FormClassNames.AddOrSetValue(ClsName, True);
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do
      CollectClassNames(N.NamedChild(I));
  end;

  { Pass 2: find global declVars entries whose declared type is a form class. }
  procedure CheckGlobalVarDecls(const N: TTSNode);
  var
    I, J, K           : Integer;
    DV, DVType, NameId: TTSNode;
    VarTypeName, VarName: string;
    TypeStart         : Integer;
    P                 : TTSPoint;
    F                 : TLintFinding;
  begin
    if N.IsNull then Exit;
    { skip all procedure/function bodies -- vars inside are local }
    if (N.NodeType = 'defProc') or (N.NodeType = 'defFunc') then Exit;
    if N.NodeType = 'declVars' then
    begin
      for J:= 0 to N.NamedChildCount - 1 do
      begin
        DV:= N.NamedChild(J);
        if DV.NodeType <> 'declVar' then Continue;
        DVType:= DV.ChildByField('type');
        if DVType.IsNull then Continue;
        VarTypeName:= LowerCase(NodeStr(DVType));
        if not FormClassNames.ContainsKey(VarTypeName) then Continue;
        { NOISEFIX-167: only the .dfm's own root class is a form (a helper class such
          as ORM3 uStyles TTimerExit is not). }
        if (RootClass <> '') and (VarTypeName <> RootClass) then Continue;
        TypeStart:= Integer(DVType.StartByte);
        for K:= 0 to DV.NamedChildCount - 1 do
        begin
          NameId:= DV.NamedChild(K);
          if NameId.NodeType <> 'identifier' then Continue;
          if Integer(NameId.StartByte) >= TypeStart then Continue;
          VarName:= NodeStr(NameId);
          if VarName = '' then Continue;
          { NOISEFIX-167: the variable the IDE generated for the form -- the name and
            class of the .dfm root line -- is the designer's auto-create idiom, not a
            leak (ORM3 noise audit: 14 of 15 findings). A second global of the form
            type still fires. }
          if (RootClass <> '') and SameText(VarName, RootName) then Continue;
          { 2.7 LOCK27: the .dfm is there but could not be read, so nobody knows whether this is that variable }
          if (RootClass = '') and TSourceFile.WasUnreadable(ChangeFileExt(AFile, '.dfm')) then Continue;
          P:= NameId.StartPoint;
          F:= Default(TLintFinding);
          F.RuleId  := 'global-form-variable';
          F.Severity:= 'warning';
          F.Message := Format(
            'Global form variable ''%s: %s'' may leak if the form is created more than ' +
            'once. Consider removing the global and creating/freeing the form locally.',
            [VarName, NodeStr(DVType)]);
          F.FilePath := AFile;
          F.StartLine:= Integer(P.Row   ) + 1;
          F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
          F.EndLine  := F.StartLine;
          F.EndCol   := F.StartCol + Length(VarName);
          Findings.Add(F);
        end;
      end;
      Exit; { handled; do not recurse into the var block itself }
    end;
    for I:= 0 to N.NamedChildCount - 1 do
      CheckGlobalVarDecls(N.NamedChild(I));
  end;

begin
  Result:= nil;
  { Only analyse form units -- a sibling .dfm is the authoritative signal. }
  if not TFile.Exists(ChangeFileExt(AFile, '.dfm')) then Exit;
  ReadDfmRoot(ChangeFileExt(AFile, '.dfm'));
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  FormClassNames:= TDictionary<string, Boolean>.Create;
  try
    CollectClassNames(PF.Tree.RootNode);
    if FormClassNames.Count > 0 then
      CheckGlobalVarDecls(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    FormClassNames.Free;
    Findings.Free;
  end;
end; // function

type
  { One layer of an active `with` stack, for CheckWithHiding below. Declared at
    unit level rather than inside the routine because TList<T> instantiated on a
    routine-LOCAL type is exactly the shape that trips E2506. }
  TWithLayer = record
    EntityText: string     ; // the entity as written -- 'FPanel', 'X as TFoo'
    TypeName  : string     ; // its resolved type, '' when it did not resolve
    Surface   : TStringList; // member names of that type; nil when unresolved
    { A RECORD target's own member names, set only when Surface is nil. Kept
      apart so with-hides-outer-symbol sees exactly the class-only surfaces it
      always did; only enum-read-inside-with reads it. }
    RecSurface: TStringList;
    HideRec   : TStringList; // with-hides-outer-symbol: the members of a record target (2.7 RULEFIX27)
    WithByte  : Integer    ; // start byte of the with node that pushed this layer
  end;

{ with-hides-outer-symbol (owner request 2026-08-30). Inside `with`, a bare
  `Height` or `Width` silently binds to the with-target instead of the form the
  author meant, and the compiler says nothing. The owner asked for it in those
  words, having spent a long time on exactly that bug months earlier.

  IT SHIPS ENABLED AND NOISY, ON THE OWNER'S EXPLICIT RULING: "Even 1 out of 100
  might be really useful." The plan's volume gate (kill above 300 findings) was
  WITHDRAWN by him. What was NOT withdrawn is the PRECISION gate, and the two
  are different failures: he accepted noise, not wrong findings. So every
  silencer below stays.

  FOUR THINGS BUY SILENCE, and each is a decision rather than a shortcut:
   1. The with-target's type does not resolve -> nothing. No surface, no claim.
   2. The name is not a member of any layer -> nothing. It is an ordinary
      identifier that happens to live in a with body.
   3. No OUTER declaration of the name is provable -> nothing. Both halves must
      be real or the finding is a guess.
   4. The name is a member of TObject -> nothing, on BOTH sides. Free,
      ClassName and ToString are members of everything, so counting them would
      make every `with` in the codebase a finding.

  DEVIATION FROM THE PLAN TEXT, recorded because it is deliberate: the plan says
  Self's side counts "methods only". Its OWN worked example is
  `it hides TfrmReport.Width (inherited from TCustomForm)` -- and Width is a
  PROPERTY, not a method. Methods-only would have missed the example the rule
  was specified from, and with it the owner's actual bug. Fields, properties and
  methods all count, on both sides.

  Resolution is INNERMOST-FIRST, matching Delphi: `with A, B do` makes B inner,
  and a nested `with` stacks on top.

  enum-read-inside-with (2026-09-23, INBOX-lint-rules-from-new-facts section 1)
  rides the SAME walk and the same layer surfaces, because its first half is
  exactly "which with-target member does this bare name bind to". Its second
  half is not an outer declaration but the index's own verdict: a ref at this
  identifier's position bound to an enum_value symbol. That was risk R7 (the
  resolver did not model `with` scope) made visible. Since resolver 1.8.0 it
  does, and binds such a read to the MEMBER whenever it can type the target
  and see its whole surface; the enum binding survives only under a target the
  resolver cannot type, so this now reports exactly that residual -- targets
  this walk types by NAME (across the library index too) and the resolver
  could not. Requiring the ref --
  rather than any same-named enum value anywhere -- keeps scoped-enum values
  (FMX `Left`, `Top`) and invisible library enums from ever firing. It also
  admits RECORD targets (RecSurface), which the older rule does not: the spec's
  own control is a record, and `with Rec do` is where the collision lives. }
var
  { v170b LINTPERF: CheckEnumBareReadScoped's run memo (BeginRunMemo .. EndRunMemo). }
  GEnumMemoOpen  : Boolean;                                { a memo is open }
  GEnumMemoStore : ISymbolStore;                           { the store it binds to (held, so its address is never reused); nil until the first call }
  GEnumMemoNamed : TDictionary<string, TArray<TSymbol>>;   { lower name -> FindSymbolsByExactName rows }
  GEnumMemoParent: TDictionary<Int64, TSymbol>;            { enum value parent id -> the scoped enum, or Default }

class procedure TAstChecker.BeginRunMemo;
begin
  EndRunMemo;
  GEnumMemoNamed := TDictionary<string, TArray<TSymbol>>.Create;
  GEnumMemoParent:= TDictionary<Int64, TSymbol>.Create;
  GEnumMemoStore := nil;
  GEnumMemoOpen  := True;
end;

class procedure TAstChecker.EndRunMemo;
begin
  GEnumMemoOpen := False;
  GEnumMemoStore:= nil;
  FreeAndNil(GEnumMemoNamed);
  FreeAndNil(GEnumMemoParent);
end;

class function TAstChecker.CheckEnumBareReadScoped(const AFile: string; const AStore: ISymbolStore;
  AFileId: Int64): TArray<TLintFinding>;
type
  { One visible scoped value of the name under test: its symbol id and the
    type-qualified spelling the compiler wants (TEnum.Value). }
  TScopedVal = record
    ValId   : Int64;
    EnumName: string;
    Spelling: string;
  end;
const
  SCOPED_DIRECTIVE = 'scopedenums';
  RULE_ID          = 'enum-bare-read-scoped';
  SYSTEM_TYPES: array[0..27] of string = ('Integer', 'Cardinal', 'Word', 'Byte', 'ShortInt', 'SmallInt', 'LongInt', 'LongWord', 'Int64',
    'UInt64', 'NativeInt', 'NativeUInt', 'Boolean', 'Char', 'AnsiChar', 'WideChar', 'string', 'AnsiString', 'WideString', 'Single',
    'Double', 'Extended', 'Currency', 'Comp', 'Real', 'Pointer', 'Variant', 'TObject');
var
  Findings: TList<TLintFinding>;
  ByName  : TDictionary<string, TArray<TScopedVal>>; { lower name -> visible scoped values }
  Scoped  : TDictionary<Int64, TSymbol>;             { enum type id -> the type; Id = 0 when not a scoped enum }
  HasOther: TDictionary<string, Boolean>;            { lower name -> a symbol of that name that is NOT a scoped value is in reach }
  UsedUnits: TArray<string>;
  Lines   : TArray<string>;                          { AFile's text, loaded on first need }
  LinesRead: Boolean;
  ByLine  : TDictionary<Integer, TArray<TReference>>; { line -> this file's refs on it }
  Memo    : TDictionary<string, TArray<TSymbol>>;    { the run memo of store reads, or nil (BeginRunMemo) }

  { True when the enum type AEnum is declared in this file or in a unit the
    file names in a uses clause (prefix match on the qualified name, so a
    dotted unit name works and a nested enum TFoo.TKind counts too). }
  function Visible(const AEnum: TSymbol): Boolean;
  begin
    Result:= AEnum.FileId = AFileId;
    if Result then Exit;
    for var U: string in UsedUnits do
      if StartsText(U + '.', AEnum.QualifiedName) then Exit(True);
  end;

  { The visible values of a SCOPEDENUMS ON enum named exactly AName. Cached,
    and records in HasOther whether another symbol of that name, of any kind, is in reach of
    this file (2.9: a stranger in a unit the file does not use is no reason to be silent). }
  function ScopedValuesNamed(const AName: string): TArray<TScopedVal>;
  begin
    if ByName.TryGetValue(LowerCase(AName), Result) then Exit;
    Result:= nil;
    var Named: TArray<TSymbol>;
    if (Memo = nil) or not Memo.TryGetValue(LowerCase(AName), Named) then { v170b LINTPERF: else an earlier file asked }
    begin
      Named:= AStore.FindSymbolsByExactName(AName);
      if Memo <> nil then Memo.Add(LowerCase(AName), Named);
    end;
    for var V: TSymbol in Named do
    begin
      if not SameText(V.Name, AName) then Continue;
      var Enm: TSymbol:= Default(TSymbol);
      if (V.Kind = skEnumValue) and (V.ParentId > 0) and not Scoped.TryGetValue(V.ParentId, Enm) then
      begin
        Enm:= AStore.GetSymbolById(V.ParentId);
        if (Enm.Kind <> skEnum) or not ContainsText(Enm.Directives, SCOPED_DIRECTIVE) then
          Enm:= Default(TSymbol);
        Scoped.Add(V.ParentId, Enm);
      end;
      if (Enm.Id <= 0) or not Visible(Enm) then Continue;
      var SV: TScopedVal;
      SV.ValId   := V.Id;
      SV.EnumName:= Enm.Name;
      SV.Spelling:= Enm.Name + '.' + V.Name;
      Result:= Result + [SV];
    end;
    if Result <> nil then
      for var Other: TSymbol in BareInReach(AStore, AFileId, Named) do
      begin
        var Enm: TSymbol;
        if SameText(Other.Name, AName) and not ((Other.Kind = skEnumValue) and Scoped.TryGetValue(Other.ParentId, Enm) and (Enm.Id > 0)) then
          HasOther.AddOrSetValue(LowerCase(AName), True);
      end;
    ByName.Add(LowerCase(AName), Result);
  end;

  function Spellings(const AVals: TArray<TScopedVal>): string;
  begin
    Result:= '';
    for var SV: TScopedVal in AVals do
      Result:= Result + IfThen(Result = '', '', ' or ') + SV.Spelling;
  end;

  function EnumNames(const AVals: TArray<TScopedVal>): string;
  begin
    Result:= '';
    for var SV: TScopedVal in AVals do
      Result:= Result + IfThen(Result = '', '', ' or ') + SV.EnumName;
  end;

  { A const declared as `X = TEnum.X` (the Vcl.Dialogs compatibility idiom)
    IS the scoped value under another name: binding to it is what was meant. }
  function IsAliasOf(const ABound: TSymbol; const AVals: TArray<TScopedVal>): Boolean;
  begin
    Result:= False;
    if ABound.Kind <> skConstDecl then Exit;
    var Sig: string:= Trim(ABound.Signature);
    for var SV: TScopedVal in AVals do
      if EndsText(SV.Spelling, Sig) then Exit(True);
  end;

  { The declared type text of a bound symbol: its signature, with a typed
    const's initialiser cut off; '' for an untyped const. }
  function TypeOfSym(const ASym: TSymbol): string;
  begin
    Result:= Trim(ASym.Signature);
    if ASym.Kind = skConstDecl then
    begin
      var P: Integer:= Pos('=', Result);
      if P > 0 then Result:= Trim(Copy(Result, 1, P - 1));
    end;
  end;

  { The scoped value among AVals whose enum type the type text AType names
    (bare or unit-qualified); ValId = 0 when none. }
  function MatchEnum(const AType: string; const AVals: TArray<TScopedVal>): TScopedVal;
  begin
    Result:= Default(TScopedVal);
    if AType = '' then Exit;
    for var SV: TScopedVal in AVals do
      if SameText(AType, SV.EnumName) or EndsText('.' + SV.EnumName, AType) then Exit(SV);
  end;

  function RefEnd(const ARef: TReference): Integer;
  begin
    Result:= ARef.StartCol + Length(ARef.NameText);
  end;

  { The source line ALine (1-based), '' when the file or the line is not there. }
  function SourceLine(ALine: Integer): string;
  begin
    if not LinesRead then
    begin
      LinesRead:= True;
      try
        if FileExists(AFile) then Lines:= TSourceFile.ReadAllLines(AFile);
      except
        on EInOutError do Lines:= nil;
        on EEncodingError do Lines:= nil;
      end;
    end;
    Result:= if InRange(ALine, 1, Length(Lines)) then Lines[ALine - 1] else '';
  end;

  { 2.6 XFP26-3: is ARef the first segment of a unit-qualified name (`System` in `System.SysUtils.Beep`)? A '.'
    follows it and it is, or begins, the name of a used unit; System is used by every unit. }
  function AtUnitHead(const ARef: TReference): Boolean;
  begin
    Result:= False;
    if not StartsStr('.', TrimLeft(Copy(SourceLine(ARef.StartLine), RefEnd(ARef), MaxInt))) then Exit;
    if SameText(ARef.NameText, 'System') then Exit(True);
    for var U: string in UsedUnits do
      if SameText(U, ARef.NameText) or StartsText(ARef.NameText + '.', U) then Exit(True);
  end;

  { 2.6 XFP26-3: is ARef used as a type: cast or called (`TObject(X)`), or asked to construct (`TObject.Create`)? No
    enum value can stand there. The index need not hold System's own TObject, so the name alone does not tell. }
  function AtTypeUse(const ARef: TReference): Boolean;
  const
    CCreate = '.Create';
  begin
    var After: string:= TrimLeft(Copy(SourceLine(ARef.StartLine), RefEnd(ARef), MaxInt));
    { 2.13: `TArray<string>.Create(..)`: type arguments, closed and followed by a member or a call, are no comparison }
    Result:= StartsStr('(', After) or StartsText(CCreate, After) or TRegEx.IsMatch(After, '^<[\w\s.,<>]+>\s*[.(]');
  end;

  { The type the site's TARGET expects, from the source line and the refs on
    it: the LHS of ':=' (a write ref), or the other operand of '=', '<>' or
    'in' (the element type of a 'set of T'). Only an operator standing ALONE
    between the two refs counts. '' when the index cannot type it -- an
    argument, an operand that is an expression, a statement split over lines. }
  function SiteTargetType(const ARef: TReference): string;
  begin
    Result:= '';
    var Row : TArray<TReference>;
    var Line: string:= SourceLine(ARef.StartLine);
    if (Line = '') or not ByLine.TryGetValue(ARef.StartLine, Row) then Exit;
    var Left : TReference:= Default(TReference);
    var Right: TReference:= Default(TReference);
    for var O: TReference in Row do
    begin
      if (O.SymbolId <= 0) or (O.StartCol = ARef.StartCol) then Continue;
      if (RefEnd(O) <= ARef.StartCol) and ((Left.Id = 0) or (O.StartCol > Left.StartCol)) then Left:= O;
      if (O.StartCol >= RefEnd(ARef)) and ((Right.Id = 0) or (O.StartCol < Right.StartCol)) then Right:= O;
    end;
    if Left.Id <> 0 then
    begin
      var Op: string:= Trim(Copy(Line, RefEnd(Left), ARef.StartCol - RefEnd(Left)));
      if ((Op = ':=') and SameText(Left.Kind, 'write')) or (Op = '=') or (Op = '<>') then
        Exit(TypeOfSym(AStore.GetSymbolById(Left.SymbolId)));
    end;
    if Right.Id <> 0 then
    begin
      var Op: string:= Trim(Copy(Line, RefEnd(ARef), Right.StartCol - RefEnd(ARef)));
      if (Op = '=') or (Op = '<>') then
        Exit(TypeOfSym(AStore.GetSymbolById(Right.SymbolId)));
      if SameText(Op, 'in') then
      begin
        var T: string:= TypeOfSym(AStore.GetSymbolById(Right.SymbolId));
        if StartsText('set of ', T) then Exit(Trim(Copy(T, Length('set of ') + 1, MaxInt)));
      end;
    end;
  end;

begin
  Result:= nil;
  if (AStore = nil) or (AFileId <= 0) then Exit;
  UsedUnits:= nil;
  Lines    := nil;
  LinesRead:= False;
  for var U: TUnitUse in AStore.GetUnitUsesForFile(AFileId) do
    UsedUnits:= UsedUnits + [U.UnitName];
  Memo:= nil;
  if GEnumMemoOpen and ((GEnumMemoStore = nil) or (GEnumMemoStore = AStore)) then
  begin
    GEnumMemoStore:= AStore;
    Memo:= GEnumMemoNamed;
  end;
  Findings:= TList<TLintFinding>.Create;
  ByName  := TDictionary<string, TArray<TScopedVal>>.Create;
  { the parent -> scoped-enum answers are per store, not per file: the run memo's when it is open }
  Scoped  := if Memo <> nil then GEnumMemoParent else TDictionary<Int64, TSymbol>.Create;
  HasOther:= TDictionary<string, Boolean>.Create;
  ByLine  := TDictionary<Integer, TArray<TReference>>.Create;
  try
    var Refs: TArray<TReference>:= AStore.GetReferencesFromFile(AFileId);
    for var R: TReference in Refs do
    begin
      var Row: TArray<TReference>;
      if not ByLine.TryGetValue(R.StartLine, Row) then Row:= nil;
      ByLine.AddOrSetValue(R.StartLine, Row + [R]);
    end;
    for var R: TReference in Refs do
    begin
      if (R.ReceiverText <> '') or not SameText(R.Kind, 'read') or (R.NameText = '') then Continue;
      if MatchText(R.NameText, SYSTEM_TYPES) then Continue; { 2.8: SizeOf(Integer), Default(Word): the type, not a value of that name }
      var Vals: TArray<TScopedVal>:= ScopedValuesNamed(R.NameText);
      if Vals = nil then Continue;
      if AtUnitHead(R) then Continue;
      if AtTypeUse(R) then Continue;
      var Bound: TSymbol:= Default(TSymbol);
      if R.SymbolId > 0 then Bound:= AStore.GetSymbolById(R.SymbolId);
      { An index parsed before E14 may still bind the bare name to the scoped
        value itself: the compiler would not, so that is the unbound case. }
      for var SV: TScopedVal in Vals do
        if Bound.Id = SV.ValId then Bound:= Default(TSymbol);
      if (Bound.Id > 0) and IsAliasOf(Bound, Vals) then Continue;
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId    := RULE_ID;
      F.FilePath  := AFile;
      F.StartLine := R.StartLine;
      F.StartCol  := R.StartCol;
      F.EndLine   := R.EndLine;
      F.EndCol    := R.EndCol;
      F.SymbolName:= R.NameText;
      if Bound.Id > 0 then
      begin
        { Owner ruling 2026-10-26: warn only where the types say the enum may
          have been meant -- (i) the bound symbol is OF the enum type, or (ii)
          the site's target is typed as the enum. No guessing: an untypable
          target is skipped -- 571 of the 613 bound sites on the 2026-10-26
          VCL/FMX library slice. }
        var Hit: TScopedVal:= MatchEnum(TypeOfSym(Bound), Vals);
        if Hit.ValId = 0 then
        begin
          var Target: string:= SiteTargetType(R);
          if Target = '' then Continue;
          Hit:= MatchEnum(Target, Vals);
          if Hit.ValId = 0 then Continue;
        end;
        F.Severity:= 'warning';
        F.Message := Format(
          '''%s'' here is %s (%s), not the scoped value %s -- write %s if the enum value was meant',
          [R.NameText, Bound.QualifiedName, Bound.Kind.ToText, Hit.Spelling, Hit.Spelling]);
      end
      else if HasOther.ContainsKey(LowerCase(R.NameText)) then
        Continue { unbound, but another symbol carries the name: the resolver
                   declined for its own reason (an untypable with target, an
                   unindexed ancestor), not E2003 -- not this rule's claim }
      else
      begin
        F.Severity:= 'hint';
        F.Message := Format(
          '''%s'' is a value of scoped enum %s; under {$SCOPEDENUMS ON} write %s (else E2003)',
          [R.NameText, EnumNames(Vals), Spellings(Vals)]);
      end;
      Findings.Add(F);
    end;
    Result:= Findings.ToArray;
  finally
    ByLine.Free;
    HasOther.Free;
    if Memo = nil then Scoped.Free; { else the run memo owns it }
    ByName.Free;
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckWithHiding(const AFile: string; const AStore: ISymbolStore;
  const ALibStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>;
const
  { The floor. Also resolved from the stores when they carry TObject, but
    hardcoded as well so the floor exists even against an index that does not --
    a missing floor turns every with body into findings, and this list only ever
    SILENCES, so a stale entry costs a finding rather than inventing one. }
  CObjectMembers: array[0..24] of string = (
    'Free', 'Create', 'Destroy', 'ClassName', 'ClassType', 'ClassParent',
    'ClassInfo', 'InstanceSize', 'InheritsFrom', 'ToString', 'Equals',
    'GetHashCode', 'DisposeOf', 'FieldAddress', 'GetInterface',
    'GetInterfaceEntry', 'GetInterfaceTable', 'UnitName', 'QualifiedClassName',
    'SafeCallException', 'AfterConstruction', 'BeforeDestruction', 'Dispatch',
    'DefaultHandler', 'NewInstance');
var
  Src        : TBytes             ;
  PF         : TParsedFile        ;
  Findings   : TList<TLintFinding>;
  SurfaceMemo: TObjectDictionary<string, TStringList>;
  Floor      : TStringList        ;
  EnumRefs   : TDictionary<string, TReference>; { 'line:col' -> ref; nil until first needed }
  Names      : TUnitNames         ; { 2.7 RULEFIX27: the unit's variables, the locals of enclosing routines }

  function NodeStr(const ANode: TTSNode): string;
  var B: TBytes;
  begin
    if ANode.IsNull or (ANode.StartByte >= ANode.EndByte) then Exit('');
    SetLength(B, Integer(ANode.EndByte) - Integer(ANode.StartByte));
    Move(Src[ANode.StartByte], B[0], Length(B));
    Result:= TEncoding.UTF8.GetString(B);
  end;

  { Every member name of AClassName and of its whole ancestry, from the project
    store or else from the library store. nil when no class of that name exists in
    either -- which is silencer 1, and the reason this returns nil rather than an
    empty list. Memoized: lint-all visits thousands of with statements. }
  function SurfaceOf(const AClassName: string): TStringList;
  var
    Key  : string     ;
    L    : TStringList;
    Found: Boolean    ;

    procedure AddMembersFrom(const S: ISymbolStore; ASymId: Int64);
    begin
      for var M: TSymbol in S.FindAllChildSymbols(ASymId) do
      begin
        if M.Name = '' then Continue;
        if not (M.Kind in [skMethod, skProcedure, skFunction, skConstructor,  // dl:ok nonminimal-bool@ebd6 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
                           skDestructor, skProperty, skField]) then Continue;
        { A private member of a type declared in ANOTHER unit is not visible
          here, so it can neither hide nor be hidden. }
        if (M.FileId <> AFileId) and ContainsText(M.Modifiers, 'private') then Continue;
        if L.IndexOf(M.Name) < 0 then L.Add(M.Name);
      end;
    end;

    procedure Harvest(const S: ISymbolStore; const AName: string; ADepth: Integer; AInReach: Boolean = False);
    begin
      if (S = nil) or (ADepth > 8) or (Trim(AName) = '') then Exit;
      var Named: TArray<TSymbol>:= S.FindSymbolsByExactName(AName);
      if AInReach then Named:= InReach(S, AFileId, Named);
      for var Sy: TSymbol in Named do
      begin
        if Sy.Kind <> skClass then Continue;
        Found:= True;
        AddMembersFrom(S, Sy.Id);
        for var Anc: TTypeAncestor in S.GetTransitiveAncestors(Sy.Id) do
          if (Anc.SymbolId > 0) and SameText(Anc.Kind, 'class') then
            AddMembersFrom(S, Anc.SymbolId)
          else if (ALibStore <> nil) and (S <> ALibStore) then
            { THE ANCESTRY BRIDGE. A project class descends TForm, which the
              project index cannot resolve; the climb continues by NAME in the
              library index. Without it every VCL-derived form has a surface of
              only its own members, and the owner's Width/Height case -- which
              lives on TCustomForm -- is invisible. }
            Harvest(ALibStore, Anc.Name, ADepth + 1);
      end;
    end;

    function SeesRecord(const AName: string): Boolean;
    begin
      Result:= False;
      var Named: TArray<TSymbol>:= if Assigned(AStore) then InReach(AStore, AFileId, AStore.FindSymbolsByExactName(AName)) else nil;
      if Assigned(ALibStore) then Named:= Named + ALibStore.FindSymbolsByExactName(AName);
      for var Sy: TSymbol in Named do Result:= Result or (Sy.Kind = skRecord);
    end;

  begin
    Result:= nil;
    Key:= LowerCase(Trim(AClassName));
    if Key = '' then Exit;
    if SurfaceMemo.TryGetValue(Key, L) then Exit(L);
    L:= TStringList.Create;
    L.CaseSensitive:= False;
    Found:= False;
    { 2.8: the class of the project that this file sees; the library's classes of the name only without one. An old copy of
      the class in the library, with another ancestor, added members that the class does not have. }
    Harvest(AStore, Trim(AClassName), 0, {AInReach=}True);
    if not Found then Harvest(ALibStore, Trim(AClassName), 0);
    { 2.12: a class of a unit that this file does not use comes last, after a record the file can mean (TRect) }
    if not Found and not SeesRecord(Trim(AClassName)) then Harvest(AStore, Trim(AClassName), 0);
    if not Found then
    begin
      L.Free;
      SurfaceMemo.AddOrSetValue(Key, nil);
      Exit(nil);
    end;
    SurfaceMemo.AddOrSetValue(Key, L);
    Result:= L;
  end;

  { The own members of a RECORD named ARecName in the project store, or nil
    when there is none. No ancestry (records have none) and no library climb:
    enum-read-inside-with only ever reports a ref the PROJECT index bound, so a
    record it cannot see here cannot be its with-target anyway. }
  function RecordSurfaceOf(const ARecName: string): TStringList;
  var
    Key: string     ;
    L  : TStringList;
  begin
    Result:= nil;
    Key:= 'record:' + LowerCase(Trim(ARecName));
    if (Key = 'record:') or (AStore = nil) then Exit;
    if SurfaceMemo.TryGetValue(Key, L) then Exit(L);
    L:= nil;
    for var Sy: TSymbol in TypesMeant(AStore, AFileId, ARecName) do
    begin
      if Sy.Kind <> skRecord then Continue;
      if L = nil then
      begin
        L:= TStringList.Create;
        L.CaseSensitive:= False;
      end;
      for var M: TSymbol in AStore.FindAllChildSymbols(Sy.Id) do
        if (M.Name <> '') and (M.Kind in [skMethod, skProcedure, skFunction,
            skConstructor, skProperty, skField]) and (L.IndexOf(M.Name) < 0) then
          L.Add(M.Name);
    end;
    SurfaceMemo.AddOrSetValue(Key, L);
    Result:= L;
  end;

  { 2.7 RULEFIX27: the members of a record target for with-hides-outer-symbol, or nil. Unlike RecordSurfaceOf it also asks
    the library index (`with R do Left := 0` on a TRect inside a form is the textbook case) and is strict about names two
    units share: the record of this file wins, else only a member ALL records of that name have counts. }
  function HidingRecordSurface(const ARecName: string): TStringList;
  var
    Key : string     ;
    Mine: TStringList;

    procedure Take(const S: ISymbolStore; const ANamed: TArray<TSymbol>);
    begin
      if Assigned(Result) then Exit;
      var Own: Boolean:= False;
      for var Sy: TSymbol in ANamed do Own:= Own or ((Sy.Kind = skRecord) and (S = AStore) and (Sy.FileId = AFileId));
      for var Sy: TSymbol in ANamed do
      begin
        if (Sy.Kind <> skRecord) or (Own and (Sy.FileId <> AFileId)) then Continue;
        Mine:= TStringList.Create;
        Mine.CaseSensitive:= False;
        for var M: TSymbol in S.FindAllChildSymbols(Sy.Id) do
          if (M.Kind in [skMethod, skProcedure, skFunction, skProperty, skField]) and (M.Name <> '')
            and not (ContainsText(M.Modifiers, 'private') and not ((S = AStore) and (M.FileId = AFileId))) then Mine.Add(M.Name);
        if Assigned(Result) then
        begin
          for var I: Integer:= Result.Count - 1 downto 0 do
            if Mine.IndexOf(Result[I]) < 0 then Result.Delete(I);
          Mine.Free;
        end
        else Result:= Mine;
      end;
    end;

  begin
    Result:= nil;
    Key:= 'hiderec:' + LowerCase(ARecName);
    if SurfaceMemo.TryGetValue(Key, Result) then Exit;
    Result:= nil;
    { 2.9: a record this file sees, then the library's, then one of a unit the file does not use (the type of a field) }
    var Named: TArray<TSymbol>:= if Assigned(AStore) then AStore.FindSymbolsByExactName(ARecName) else nil;
    Take(AStore, InReach(AStore, AFileId, Named));
    if Assigned(ALibStore) then Take(ALibStore, ALibStore.FindSymbolsByExactName(ARecName));
    Take(AStore, Named);
    SurfaceMemo.AddOrSetValue(Key, Result);
  end;

  { 2.7 RULEFIX27: SurfaceOf holds the members of every library class of that name, so `Width` in `with ACanvas do` was read
    as a member of the VCL canvas while only the FireMonkey and the WinUI one have it. True when no class of the frameworks
    this file can mean has AName. Asked only for a use that would be reported. }
  function OnlyForeignNamesakeHas(const AClassName, AName: string): Boolean;

    function HasMember(const ASym: TSymbol): Boolean;
    begin
      for var M: TSymbol in ALibStore.FindAllChildSymbols(ASym.Id) do
        if SameText(M.Name, AName) then Exit(True);
      for var Anc: TTypeAncestor in ALibStore.GetTransitiveAncestors(ASym.Id) do
      begin
        if Anc.SymbolId <= 0 then Exit(True);   { an unresolved ancestor may have it }
        for var M: TSymbol in ALibStore.FindAllChildSymbols(Anc.SymbolId) do
          if SameText(M.Name, AName) then Exit(True);
      end;
      Result:= False;
    end;

  begin
    Result:= False;
    if not Assigned(ALibStore) then Exit;
    if Assigned(AStore) then
      for var Own: TSymbol in NamedInReach(AStore, AFileId, AClassName) do
        if Own.Kind = skClass then Exit;
    for var Sy: TSymbol in ALibStore.FindSymbolsByExactName(AClassName) do
    begin
      if Sy.Kind <> skClass then Continue;
      var Foreign: Boolean:= False;
      for var Prefix: string in ['FMX.', 'Winapi.Microsoft.UI.'] do
        Foreign:= Foreign or (Sy.QualifiedName.StartsWith(Prefix, True) and not ContainsText(NodeStr(PF.Tree.RootNode), Prefix));
      if Foreign then Continue;
      if HasMember(Sy) then Exit(False);
      Result:= True;
    end;
  end;
  { The members a bare name in the body of ALayer can bind to; nil when its target could not be typed. }
  function HidingSurface(const ALayer: TWithLayer): TStringList;
  begin
    Result:= if Assigned(ALayer.Surface) then ALayer.Surface else ALayer.HideRec;
  end;

  { The ref the index recorded at this identifier, keyed by its 1-based
    position, when it is bound to a symbol. False when there is none -- which
    includes AFileId = 0 and an index that never saw this file. }
  function RefAt(const ANode: TTSNode; out ARef: TReference): Boolean;
  var P: TTSPoint;
  begin
    ARef:= Default(TReference);
    if AFileId <= 0 then Exit(False);
    if EnumRefs = nil then
    begin
      EnumRefs:= TDictionary<string, TReference>.Create;
      for var R: TReference in AStore.GetReferencesFromFile(AFileId) do
        if R.SymbolId > 0 then
          EnumRefs.AddOrSetValue(IntToStr(R.StartLine) + ':' + IntToStr(R.StartCol), R)
        else if (R.Kind = 'read') and (R.ExternalTarget = '') then
          EnumRefs.TryAdd(IntToStr(R.StartLine) + ':' + IntToStr(R.StartCol), R);
    end;
    P:= ANode.StartPoint;
    Result:= EnumRefs.TryGetValue(IntToStr(Integer(P.Row) + 1) + ':' +
                                  IntToStr(TAstParseCache.CharCol(AFile, P)), ARef); { refs carry character columns }
  end;

  { The one enum value named AName that this file sees by its bare name: declared here or in a unit it uses. }
  function VisibleEnumValue(const AName: string; out AVal: TSymbol): Boolean;
  begin
    AVal:= Default(TSymbol);
    if AFileId = 0 then Exit(False);
    for var S: TSymbol in InReach(AStore, AFileId, AStore.FindSymbolsByNameAnyCase(AName)) do
    begin
      if S.Kind <> skEnumValue then Continue;
      if AVal.Id > 0 then Exit(False);                         { two of them: no claim }
      AVal:= S;
    end;
    Result:= AVal.Id > 0;
  end;

  { A bare type name, or '' when the text is anything else -- an array, a
    pointer, a generic instantiation. Silencer 1 again: no bare name, no
    surface, no finding. }
  function BareTypeName(const AText: string): string;
  var I: Integer;
  begin
    Result:= Trim(AText);
    if Result = '' then Exit;
    for I:= 1 to Length(Result) do
      if not (IsNameChar(Result[I]) or (Result[I] = '.')) then Exit('');
  end;

  procedure CheckProc(const ADefProc: TTSNode);
  var
    LocalNames: TDictionary<string, Boolean>;   { locals + params, lowercased }
    LocalTypes: TDictionary<string, string> ;   { name -> declared type text }
    SelfClass : string                      ;
    Layers    : TList<TWithLayer>               ;
    Reported  : TDictionary<string, Boolean>;
    HideIdx   : TDictionary<string, Integer>;      { 1.62 FP-WITH2: with block key -> index of its finding }
    HideNames : TObjectDictionary<string, TStringList>; { with block key -> every distinct hidden name, first = reported one }

    procedure CollectDecls(const N: TTSNode);
    var TypeN: TTSNode; TB: Integer; TName: string;
    begin
      if N.IsNull then Exit;
      if (N.NodeType = 'declArg') or (N.NodeType = 'declVar') then
      begin
        TypeN:= N.ChildByField('type');
        TB:= -1;
        TName:= '';
        if not TypeN.IsNull then
        begin
          TB   := Integer(TypeN.StartByte);
          TName:= BareTypeName(NodeStr(TypeN));
        end;
        for var I: Integer:= 0 to N.NamedChildCount - 1 do
        begin
          var C: TTSNode:= N.NamedChild(I);
          if C.NodeType <> 'identifier' then Continue;
          { names precede the type node in `A, B: T` }
          if (TB >= 0) and (Integer(C.StartByte) >= TB) then Continue;
          var Nm: string:= LowerCase(NodeStr(C));
          if Nm = '' then Continue;
          LocalNames.AddOrSetValue(Nm, True);
          if TName <> '' then LocalTypes.AddOrSetValue(Nm, TName);
        end;
        Exit;
      end;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do
      begin
        if N.NamedChild(I).NodeType = 'defProc' then Continue; { own scope }
        CollectDecls(N.NamedChild(I));
      end;
    end;

    { The type a with-entity denotes, or '' for silence. 2.7 RULEFIX27: also a variable of this unit. Deliberately narrow: a
      routine local or parameter, a field of the enclosing class, an `as` cast,
      a constructor call, or a unit-level function with ONE indexed declaration. Anything else is not worth a guess -- and the
      per-ROUTINE decl map matters, not a file-wide one: a same-named local in
      another routine must not decide this routine's type. }
    function EntityType(const E: TTSNode): string;  // dl:ok too-many-exit-points@3c0b -- REVIEWED 2026-11-21 SLZ-S04: 10 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    var Nm: string;
    begin
      Result:= '';
      if E.IsNull then Exit;
      if E.NodeType = 'identifier' then
      begin
        Nm:= LowerCase(NodeStr(E));
        if LocalTypes.TryGetValue(Nm, Result) then Exit;
        if (SelfClass <> '') and (AStore <> nil) then
        begin
          { 2.9: the class of this file; another class of that name says nothing about the fields }
          var Mine: TSymbol:= ClassInReach(AStore, SelfClass, AFileId);
          if (Mine.Id > 0) and (Mine.Kind = skClass) then
            for var M: TSymbol in AStore.FindAllChildSymbols(Mine.Id) do
              if (M.Kind = skField) and SameText(M.Name, NodeStr(E)) then
                Exit(BareTypeName(M.Signature));
        end;
        { A unit-level FUNCTION named by the entity (`with GetObj do`): its declared
          return type, when exactly ONE function of that name is in reach and no
          local shadows it. Since 2.9 the resolver types such a target too; where
          another target of the list is untyped it still binds a same-named bare
          read to the enum value or leaves it open -- the residual this rule reports. Two
          candidates = silence. }
        if (AStore <> nil) and not LocalNames.ContainsKey(Nm) then
        begin
          var FnType: string:= '';
          var FnCount: Integer:= 0;
          for var Sy: TSymbol in NamedInReach(AStore, AFileId, NodeStr(E)) do
            if Sy.Kind = skFunction then
            begin
              Inc(FnCount);
              var Colon: Integer:= Sy.Signature.LastDelimiter(':');
              FnType:= if Colon >= 0 then BareTypeName(Sy.Signature.Substring(Colon + 1)) else '';
            end;
          if FnCount = 1 then Exit(FnType);
          if (FnCount = 0) and Names.IsUnitVar(Nm, E.StartByte) then Exit(BareTypeName(Names.UnitVars[Nm]));
        end;
        Exit('');
      end;
      if E.NodeType = 'exprBinary' then
      begin
        var Op: TTSNode:= E.ChildByField('operator');
        if (not Op.IsNull) and SameText(Trim(NodeStr(Op)), 'as') then
          Exit(BareTypeName(NodeStr(E.ChildByField('rhs'))));
        Exit('');
      end;
      if E.NodeType = 'exprDot' then
      begin
        var R: TTSNode:= E.ChildByField('rhs');
        if (not R.IsNull) and SameText(Trim(NodeStr(R)), 'Create') then
          Exit(BareTypeName(NodeStr(E.ChildByField('lhs'))));
        Exit('');
      end;
      if E.NodeType = 'exprCall' then
        Exit(EntityType(E.ChildByField('entity')));
    end;

    { 2.2 LSPS4: the with-target the index-side reading above cannot type may still have a FRESH DelphiLSP fact (typefacts
      sidecar) at the position of its last name. '' without one -- silencer 1 stays: no surface, no claim. }
    function TypedEntityType(const E: TTSNode): string;
    var T: string;
    begin
      Result:= '';
      var A: TTSNode:= TypedAnchorOf(E);
      if A.IsNull then Exit;
      if TypedTypeAt(AStore, AFile, Integer(A.StartPoint.Row) + 1, TAstParseCache.CharCol(AFile, A.StartPoint), T) then
        Result:= BareTypeName(T);
    end;

    { enum-read-inside-with. The winner is the innermost layer whose class OR
      record surface has the name -- records count here, unlike below. Then the
      index must have bound THIS identifier to an enum_value of the same name;
      anything less is silence. }
    procedure ConsiderEnumRead(const N: TTSNode; const Nm: string);  // dl:ok param-name-prefix@46f2 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    var
      Win : Integer   ;
      Surf: TStringList;
      Ref : TReference;
      Val : TSymbol   ;
      Enm : TSymbol   ;
    begin
      Win:= -1;
      for var I: Integer:= Layers.Count - 1 downto 0 do         { innermost first }
      begin
        Surf:= if Layers[I].Surface <> nil then Layers[I].Surface else Layers[I].RecSurface;
        if (Surf <> nil) and (Surf.IndexOf(Nm) >= 0) then
        begin
          Win:= I;
          Break;
        end;
      end;
      if Win < 0 then Exit;
      if not RefAt(N, Ref) then Exit;
      if not SameText(Ref.NameText, Nm) then Exit;              { stale ref }
      if Ref.SymbolId > 0 then Val:= AStore.GetSymbolById(Ref.SymbolId)
      else if not VisibleEnumValue(Nm, Val) then Exit;          { 2.9: the resolver leaves a doubtful read open }
      if Val.Kind <> skEnumValue then Exit;
      Enm:= AStore.GetSymbolById(Val.ParentId);

      var K: string:= 'enum:' + LowerCase(Nm) + '@' + IntToStr(Layers.Count);
      if Reported.ContainsKey(K) then Exit;
      Reported.AddOrSetValue(K, True);

      var P: TTSPoint:= N.StartPoint;
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId   := 'enum-read-inside-with';
      F.Severity := 'warning';
      F.FilePath := AFile;
      F.StartLine:= Integer(P.Row   ) + 1;
      F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
      F.EndLine  := F.StartLine;
      F.EndCol   := F.StartCol + Length(Nm);
      F.Message  := Format(
        '''%s'' binds to the with-target member %s.%s via ''with %s do'', not to the enum value ' +
        '%s.%s -- the compiler picks the member; the index leaves the read open when another target could own the name. ' +
        'Qualify it -- through the with-target for the member, or as %s.%s for the enum value.',
        [Nm, Layers[Win].TypeName, Nm, Layers[Win].EntityText, Enm.Name, Val.Name,
         Enm.Name, Val.Name]);
      Findings.Add(F);
    end;

    { 1.62 FP-WITH2 (row 3): the block reports ONE finding at the first hiding use, but a with block can hide
      many names. A further distinct hiding name is appended to that finding's message as ' (+N more: a, b)', so
      the reader sees the whole blast radius without N findings. Same-name repeats (any case) add nothing. }
    procedure NoteMoreHidden(const AKey, AName: string);
    var
      Names: TStringList;
      Cut  : Integer;
      F    : TLintFinding;
      Idx  : Integer;
    begin
      if not (HideNames.TryGetValue(AKey, Names) and HideIdx.TryGetValue(AKey, Idx)) then Exit;
      for var I: Integer:= 0 to Names.Count - 1 do
        if SameText(Names[I], AName) then Exit;
      Names.Add(AName);
      F:= Findings[Idx];
      Cut:= F.Message.IndexOf(' (+');
      if Cut >= 0 then F.Message:= F.Message.Substring(0, Cut);
      var Rest: string:= '';
      for var I: Integer:= 1 to Names.Count - 1 do
        Rest:= Rest + IfThen(I > 1, ', ', '') + Names[I];
      F.Message:= Format('%s (+%d more: %s)', [F.Message, Names.Count - 1, Rest]);
      Findings[Idx]:= F;
    end;

    { Name := Name: both sides are the member of the object in the with. }
    function GivenToItself(const AName: TTSNode): Boolean;
    begin
      var Up: TTSNode:= AName.Parent;
      Result:= (not Up.IsNull) and (Up.NodeType = 'assignment')
        and SameText(Trim(NodeStr(Up.ChildByField('lhs'))), Trim(NodeStr(Up.ChildByField('rhs'))));
    end;

    { 2.9: with TRow.Create do Capacity := Count: a member that nothing has set yet is copied into another member of the
      new object. The value is always the default one, so the outer Count was meant. }
    function CopiesFreshValue(const AName: TTSNode; const ALayer: TWithLayer): Boolean;
    begin
      var Up: TTSNode:= AName.Parent;
      if Up.IsNull or (Up.NodeType <> 'assignment') or (not (Up.ChildByField('rhs') = AName)) or not Assigned(HidingSurface(ALayer))  // dl:ok nonminimal-bool@e2c3 -- TTSNode declares = but no <>
        or (HidingSurface(ALayer).IndexOf(Trim(NodeStr(Up.ChildByField('lhs')))) < 0) then Exit(False);
      var Before: string:= TEncoding.UTF8.GetString(Src, ALayer.WithByte, Integer(Up.StartByte) - ALayer.WithByte);
      Result:= TRegEx.IsMatch(Before, '^with\b[^;]*?\bdo\s+((begin|try)\s+)*(\w+\s*:=[^;]*;\s*)*$', [roIgnoreCase])
        and not TRegEx.IsMatch(Before, '\b' + TRegEx.Escape(Trim(NodeStr(AName))) + '\s*:=', [roIgnoreCase]);
    end;

    { 2.12: the member came with Delphi XE2, the record is older. Code from before meant the outer name (Width of the form), and the new
      compiler takes the record without a word. }
    function CameWithXE2(const ARecord, AName: string): Boolean;
    const
      OLD_RECORDS: array[0..3] of string = ('TRect', 'TPoint', 'TSmallPoint', 'TSize');
      OLD_MEMBERS: array[0..3] of string = ('Left Top Right Bottom TopLeft BottomRight', 'X Y', 'X Y', 'cx cy');
    begin
      var Known: Integer:= IndexText(ARecord.Substring(ARecord.LastIndexOf('.') + 1), OLD_RECORDS);
      Result:= (Known >= 0) and not MatchText(AName, OLD_MEMBERS[Known].Split([' ']));
    end;

    procedure Consider(const N: TTSNode);  // dl:ok too-many-exit-points@1909 -- REVIEWED 2026-12-27 INT29: now too-many-exit-points 8, more branches of the same kind, the reason stands; REVIEWED 2026-11-21 SLZ-S04: 6 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    var
      Nm : string ;
      Win: Integer;
      Hid: string ;
      I  : Integer;
    begin
      if Layers.Count = 0 then Exit;
      Nm:= Trim(NodeStr(N));
      if Nm = '' then Exit;
      if Floor.IndexOf(Nm) >= 0 then Exit;                      { silencer 4 }

      ConsiderEnumRead(N, Nm);

      Win:= -1;
      for I:= Layers.Count - 1 downto 0 do                      { innermost first }
        if Assigned(HidingSurface(Layers[I])) and (HidingSurface(Layers[I]).IndexOf(Nm) >= 0) then
        begin
          Win:= I;
          Break;
        end;
      if Win < 0 then Exit;                                     { silencer 2 }

      Hid:= '';
      for I:= Win - 1 downto 0 do
        if Assigned(HidingSurface(Layers[I])) and (HidingSurface(Layers[I]).IndexOf(Nm) >= 0) then
        begin
          Hid:= Format('the outer with layer ''%s'' (%s)',
                       [Layers[I].EntityText, Layers[I].TypeName]);
          Break;
        end;
      if (Hid = '') and LocalNames.ContainsKey(LowerCase(Nm)) then
        Hid:= 'this routine''s own local or parameter';
      if (Hid = '') and (SelfClass <> '') then
      begin
        var SelfSurface: TStringList:= SurfaceOf(SelfClass);
        if (SelfSurface <> nil) and (SelfSurface.IndexOf(Nm) >= 0) then
          if SameText(Layers[Win].TypeName, SelfClass) then
            { THE Assign/AssignTo SHAPE, and it needs its own sentence. When the
              with-target is another instance of the class we are already inside,
              'TmcFoo.ID hides TmcFoo.ID' reads like a defect in this rule -- and
              a reader who concludes that stops reading the rest. The hazard is
              real and is about INSTANCES, not types: measured 2026-08-30, every
              generated `Assign`/`AssignTo` in ORM3 written as
              `with Source as TmcFoo do fID := ID` assigns Source's property to
              Source's own field and copies NOTHING. }
            Hid:= Format('Self.%s -- the with-target is a DIFFERENT instance of %s, ' +
                         'so this copies nothing', [Nm, SelfClass])
          else
            Hid:= Format('%s.%s', [SelfClass, Nm]);
      end;
      if (Hid = '') and Names.IsUnitVar(Nm, N.StartByte) then Hid:= 'the variable of this unit';   { 2.7 RULEFIX27 }
      if Hid = '' then Exit;                                    { silencer 3 }
      if Assigned(Layers[Win].Surface) and OnlyForeignNamesakeHas(Layers[Win].TypeName, Nm) then Exit;
      { 2.8 PREC28-B: with TfmSearch.Create(nil) do ShowModal: the block is there to fill and use the new object. One that
        gives a member its own value (Name := Name) keeps the finding. }
      if TRegEx.IsMatch(Layers[Win].EntityText, '\.\s*Create\w*\s*(\(.*)?$', [roIgnoreCase, roSingleLine]) and not GivenToItself(N)
        and not CopiesFreshValue(N, Layers[Win]) then Exit;

      { ONE finding per with block, at the first hiding use site (1.61 FP-WITH;
        1.60 reported once per identifier, which on ORM3's generated Assign
        gave fX and X as two findings on one line). The key is the with node
        that owns the winning layer, so a nested with is a different finding. }
      var Newer: Boolean:= CameWithXE2(Layers[Win].TypeName, Nm);
      var K: string:= (if Newer then 'newer@' else 'with@') + IntToStr(Layers[Win].WithByte);
      if Reported.ContainsKey(K) then
      begin
        NoteMoreHidden(K, Nm);
        Exit;
      end;
      Reported.AddOrSetValue(K, True);
      HideNames.Add(K, TStringList.Create);
      HideNames[K].Add(Nm);
      HideIdx.Add(K, Findings.Count);

      var P: TTSPoint:= N.StartPoint;
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId   := 'with-hides-outer-symbol';
      F.Severity := 'warning';
      F.FilePath := AFile;
      F.StartLine:= Integer(P.Row   ) + 1;
      F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
      F.EndLine  := F.StartLine;
      F.EndCol   := F.StartCol + Length(Nm);
      F.Message  := Format(
        '''%s'' binds to %s.%s via ''with %s do''; it hides %s. Qualify it explicitly.',
        [Nm, Layers[Win].TypeName, Nm, Layers[Win].EntityText, Hid]);
      if Newer then
      begin
        F.RuleId := WITH_NEWER_MEMBER_RULE;
        F.Message:= Format(
          '''%s'' is %s.%s here, a member %s has since Delphi XE2; in code from before it was %s. Write the owner of the name you mean.',
          [Nm, Layers[Win].TypeName, Nm, Layers[Win].TypeName, Hid]);
      end;
      Findings.Add(F);
    end;

    { One walker, self-recursive. A `with` pushes its layers, walks its body and
      pops them; nested withs therefore stack naturally. Called on the whole
      routine body, so identifiers outside any `with` are visited too -- they
      cost one Layers.Count test each and can never produce a finding. }
    procedure WalkBody(const N: TTSNode);
    var
      Body : TTSNode;
      Added: Integer;
      Lay  : TWithLayer;
    begin
      if N.IsNull then Exit;
      if N.NodeType = 'defProc' then Exit;          { nested routine, own scope }

      if N.NodeType = 'with' then
      begin
        Body := N.ChildByField('body');
        Added:= 0;
        { The entities are every named child EXCEPT the body. `with A, B do` is
          ONE with node with REPEATED 'entity' fields, so ChildByField('entity')
          would see only A -- the same single-field trap that costs the indexer
          its refs for entities 2..n. }
        for var I: Integer:= 0 to N.NamedChildCount - 1 do
        begin
          var C: TTSNode:= N.NamedChild(I);
          if (not Body.IsNull) and (C.StartByte = Body.StartByte)
                               and (C.EndByte   = Body.EndByte  ) then Continue;
          Lay.EntityText:= Trim(NodeStr(C));
          Lay.TypeName  := EntityType(C);
          if Lay.TypeName = '' then Lay.TypeName:= TypedEntityType(C);
          Lay.Surface:= if Lay.TypeName = '' then nil else SurfaceOf(Lay.TypeName);
          Lay.RecSurface:= nil;
          Lay.HideRec   := if Assigned(Lay.Surface) or (Lay.TypeName = '') then nil else HidingRecordSurface(Lay.TypeName);
          Lay.WithByte  := Integer(N.StartByte);
          if (Lay.Surface = nil) and (Lay.TypeName <> '') then
            Lay.RecSurface:= RecordSurfaceOf(Lay.TypeName);
          Layers.Add(Lay);
          Inc(Added);
        end;
        try
          WalkBody(Body);
        finally
          for var K: Integer:= 1 to Added do Layers.Delete(Layers.Count - 1);
        end;
        Exit;
      end;

      if N.NodeType = 'identifier' then
      begin
        Consider(N);
        Exit;
      end;

      if N.NodeType = 'exprDot' then
      begin
        { The rhs NAMES A MEMBER of the lhs. It is already qualified -- it is
          exactly what this rule tells people to write -- so it is never a
          finding. Its arguments still are, when it is a call. }
        WalkBody(N.ChildByField('lhs'));
        var R: TTSNode:= N.ChildByField('rhs');
        if (not R.IsNull) and (R.NodeType <> 'identifier') then WalkBody(R);
        Exit;
      end;

      for var I: Integer:= 0 to N.NamedChildCount - 1 do WalkBody(N.NamedChild(I));
    end;

  var
    Hdr, Nm, Body: TTSNode;
  begin
    LocalNames:= TDictionary<string, Boolean>.Create;
    LocalTypes:= TDictionary<string, string> .Create;
    Layers    := TList<TWithLayer>               .Create;
    Reported  := TDictionary<string, Boolean>.Create;
    HideIdx   := TDictionary<string, Integer>.Create;
    HideNames := TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
    try
      { the locals of the routines around a nested one are outer declarations, and may be the with-target }
      Names.AddLocals(ADefProc, LocalTypes);
      for var Nested: string in LocalTypes.Keys do LocalNames.AddOrSetValue(Nested, True);
      for var Nested: string in LocalTypes.Keys.ToArray do LocalTypes[Nested]:= BareTypeName(LocalTypes[Nested]);
      CollectDecls(ADefProc);
      SelfClass:= '';
      Hdr:= ADefProc.ChildByField('header');
      if not Hdr.IsNull then
      begin
        Nm:= Hdr.ChildByField('name');
        if (not Nm.IsNull) and (Nm.NodeType = 'genericDot') then
          SelfClass:= Trim(NodeStr(Nm.ChildByField('lhs')));
      end;
      Body:= ADefProc.ChildByField('body');
      if Body.IsNull then Exit;
      WalkBody(Body);
    finally
      HideNames .Free;
      HideIdx   .Free;
      Reported  .Free;
      Layers    .Free;
      LocalTypes.Free;
      LocalNames.Free;
    end;
  end;

  procedure VisitProcs(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then CheckProc(N);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do VisitProcs(N.NamedChild(I));
  end;

begin
  Result:= nil;
  if AStore = nil then Exit;              { neither half is provable without it }
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings   := TList<TLintFinding>.Create;
  SurfaceMemo:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  Floor      := TStringList.Create;
  EnumRefs   := nil;
  Names      := TUnitNames.Create(PF.Tree.RootNode, Src);
  try
    Floor.CaseSensitive:= False;
    for var S: string in CObjectMembers do Floor.Add(S);
    { and whatever the indexes actually say TObject carries, on top }
    var TObj: TStringList:= SurfaceOf('TObject');
    if TObj <> nil then
      for var I: Integer:= 0 to TObj.Count - 1 do
        if Floor.IndexOf(TObj[I]) < 0 then Floor.Add(TObj[I]);
    VisitProcs(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Names      .Free;
    EnumRefs   .Free;
    Floor      .Free;
    SurfaceMemo.Free;
    Findings   .Free;
  end;
end;

class function TAstChecker.CheckMutableGlobalVars(const AFile: string; const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>;
type
  TKindSet = set of TSymbolKind;
var
  Src     : TBytes;
  PF      : TParsedFile;
  Findings: TList<TLintFinding>;
  LooseWrites: TArray<TReference>;    { the write refs of this file without a receiver, read once: a unit of 1000 variables has 20000 refs }
  LooseRead: Boolean;
  DfmRootName, DfmRootType: string;   { #0 = not read yet; '' = no .dfm; '?' = header unreadable }

  function NodeStr(const ANode: TTSNode): string;
  var B: TBytes;
  begin
    if ANode.IsNull or (ANode.StartByte >= ANode.EndByte) then Exit('');
    SetLength(B, Integer(ANode.EndByte) - Integer(ANode.StartByte));
    Move(Src[ANode.StartByte], B[0], Length(B));
    Result:= TEncoding.UTF8.GetString(B);
  end;

  { The writes the index knows of the variable this file declares at ALine: the refs of kind 'write' bound
    to it (any unit), plus the same-named write refs of this file the resolver left unbound. AFound is False
    when there is no store or no such variable symbol (the caller then reports as before). }
  function WritesOf(const AName: string; ALine: Integer; out AFound: Boolean): TArray<TReference>;
  const
    REF_KIND_WRITE = 'write';
  var
    S    : TSymbol;
    R    : TReference;
    Bound: TDictionary<Int64, Boolean>;
  begin
    Result:= nil;
    AFound:= False;
    if (AStore = nil) or (AFileId <= 0) then Exit;
    for S in AStore.FindSymbolsByExactName(AName) do
    begin
      if (S.Kind <> skVarDecl) or (S.FileId <> AFileId) or (S.StartLine <> ALine) then Continue;
      AFound:= True;
      Bound:= TDictionary<Int64, Boolean>.Create;
      try
        for R in AStore.FindReferencesTo(S.Id) do
        begin
          Bound.AddOrSetValue(R.Id, True);
          if R.Kind = REF_KIND_WRITE then Result:= Result + [R];
        end;
        if not LooseRead then
        begin
          LooseRead:= True;
          for R in AStore.GetReferencesFromFile(AFileId) do
            if (R.Kind = REF_KIND_WRITE) and (R.ReceiverText = '') then LooseWrites:= LooseWrites + [R];
        end;
        for R in LooseWrites do
          if SameText(R.NameText, AName) and not Bound.ContainsKey(R.Id) then Result:= Result + [R];
      finally
        Bound.Free;
      end;
      Exit;
    end;
  end;

  { True when a symbol encloses ARef and its kind is one of AKinds. }
  function EnclosingIsSection(const ARef: TReference; const AKinds: TKindSet): Boolean;
  begin
    Result:= (ARef.EnclosingSymbolId > 0) and (AStore.GetSymbolById(ARef.EnclosingSymbolId).Kind in AKinds);
  end;

  { 1.45 la (row 21, index fact F2): True when the variable declared at ALine has at least one write
    and EVERY write the index knows (WritesOf) sits inside this unit's initialization section: a value set
    once before the program runs is not shared MUTABLE state. A write outside it, or one with no enclosing
    symbol, answers False. No store, no section attribution (an index older than 1.44) or no write at all:
    False, the variable is reported as before. }
  function WrittenOnlyInInitialization(const AName: string; ALine: Integer): Boolean;
  var
    Found : Boolean;
    Writes: TArray<TReference>;
  begin
    Writes:= WritesOf(AName, ALine, Found);
    Result:= Found and (Length(Writes) > 0);
    for var R: TReference in Writes do
      if not EnclosingIsSection(R, [skInitialization]) then Exit(False);
  end;

  { 1.68 FP168-MISC FP151-3 (owner ruling OQ10: the lazy singleton stays, as a hint): the name of the ONE
    routine that holds every write (WritesOf) of the variable declared at ALine outside the initialization /
    finalization sections -- the `if G = nil then G:= T.Create` accessor shape. '' when there is no store, no
    such write, two routines write it, or a write has no enclosing symbol. }
  function SoleWriterRoutine(const AName: string; ALine: Integer): string;
  var
    Found: Boolean;
    Owner: Int64;
  begin
    Result:= '';
    Owner:= 0;
    for var R: TReference in WritesOf(AName, ALine, Found) do
    begin
      if R.EnclosingSymbolId <= 0 then Exit;
      if EnclosingIsSection(R, [skInitialization, skFinalization]) then Continue;
      if (Owner <> 0) and (Owner <> R.EnclosingSymbolId) then Exit;
      Owner:= R.EnclosingSymbolId;
    end;
    if Owner > 0 then Result:= AStore.GetSymbolById(Owner).Name;
  end;
  { 1.51.1 R8 (docs\INBOX-orm3-fp-hunt-151.md RESULT-A, ~58% of the CLIENT sample): True for
    the IDE form variable of a form unit -- `frmX: TfrmX` where the unit has a .dfm beside it whose
    root object is `object frmX: TfrmX` (or inherited / inline). That variable is the designer's
    contract (Application.CreateForm fills it), not designed shared state. A binary .dfm (no text
    header) is matched by the naming convention instead: type = 'T' + variable name. No .dfm, or
    a variable of another type in the same unit: False, reported as before. }
  function IsDfmFormVariable(const AVarName, ATypeName: string): Boolean;
  var
    Line, Kw, Rest: string;
    Colon, Sp     : Integer;
  begin
    Result:= False;
    if DfmRootName = #0 then
    begin
      DfmRootName:= '';
      DfmRootType:= '';
      var DfmPath: string:= ChangeFileExt(AFile, '.dfm');
      if not FileExists(DfmPath) then DfmPath:= ChangeFileExt(AFile, '.fmx'); { 2.8 PREC28-B: a FireMonkey form }
      if FileExists(DfmPath) then
      begin
        DfmRootName:= '?';   { exists; '?' = binary or unreadable header }
        Line:= '';
        try
          Line:= TSourceFile.ReadAllText(DfmPath, TSourcePage.Machine).TrimLeft.Split([#10], 2)[0].TrimRight;
        except
          on EInOutError do Line:= '';   { locked / unreadable, and reported: fall back to the naming match }
        end;
        Sp:= Pos(' ', Line);
        Colon:= Pos(':', Line);
        if (Sp > 0) and (Colon > Sp) then
        begin
          Kw:= LowerCase(Copy(Line, 1, Sp - 1));
          Rest:= Trim(Copy(Line, Colon + 1, MaxInt));
          if MatchStr(Kw, ['object', 'inherited', 'inline']) then
          begin
            DfmRootName:= Trim(Copy(Line, Sp + 1, Colon - Sp - 1));
            Sp:= Pos(' ', Rest);
            DfmRootType:= if Sp > 0 then Copy(Rest, 1, Sp - 1) else Rest;
          end;
        end;
      end;
    end;
    if DfmRootName = '' then Exit;
    if DfmRootName = '?' then Exit(SameText(ATypeName, 'T' + AVarName));
    Result:= SameText(AVarName, DfmRootName) and SameText(ATypeName, DfmRootType);
  end;

  { True when the declVars block N declares no shared unit state (1.67 FP-F1, MEASURE-ON): a `threadvar`
    block (one copy per thread), a plain `var` block inside a class / record body (instance fields), or a
    `class var` block in a private / strict private section (reached only through the class's own methods --
    re-measure class-var-strict-private, 4 NOISE). A public / protected `class var` stays reported: one copy
    for every instance that any unit can write. }
  function IsNotSharedVarBlock(const N: TTSNode): Boolean;
  var
    I     : Integer;
    Up    : TTSNode;
    IsCls : Boolean;
  begin
    IsCls:= False;
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      if N.NamedChild(I).NodeType = 'kThreadvar' then Exit(True);
      if N.NamedChild(I).NodeType = 'kClass' then IsCls:= True;
    end;
    Up:= N.Parent;
    while not Up.IsNull do
    begin
      if IsCls and (Up.NodeType = 'declSection') then
      begin
        for I:= 0 to Up.NamedChildCount - 1 do
          if Up.NamedChild(I).NodeType = 'kPrivate' then Exit(True);
        Exit(False);
      end;
      if Up.NodeType = 'declClass' then Exit(not IsCls);
      if Up.NodeType = 'declType' then Break;
      Up:= Up.Parent;
    end;
    Result:= False;
  end;

  { True for the module node of a program or library with a header (`program X;` / `library X;`): its
    vars are visible to that file only, no unit can use them (1.67 FP-F1 re-measure, two .dpr samples).
    A headerless parse (an include file reads as a program without kProgram) is not one. }
  function IsProgramModule(const N: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result:= N.NodeType = 'library';
    if N.NodeType <> 'program' then Exit;
    for I:= 0 to N.NamedChildCount - 1 do
      if N.NamedChild(I).NodeType = 'kProgram' then Exit(True);
  end;
  { Find every unit-scope declVars -> declVar and emit one finding per declared identifier.
    Exits on defProc/defFunc so locals/params are excluded. 'const' sections are declConst
    nodes (not declVars), so they are never visited here. 1.67 FP-F1: the implementation
    section is not visited (a var there is private to the unit -- MEASURE-ON classed all 12 such
    samples NOISE and every TP sat in the interface section), nor a program / library file
    (IsProgramModule), nor a threadvar, class-body var or private class var block (IsNotSharedVarBlock). }
  procedure CheckGlobalVarDecls(const N: TTSNode);
  var
    I, J, K   : Integer;
    DV, DVType, NameId: TTSNode;
    VarName   : string;
    TypeStart : Integer;
    P         : TTSPoint;
    F         : TLintFinding;
  begin
    if N.IsNull then Exit;
    { skip all procedure/function bodies -- vars inside are local }
    if (N.NodeType = 'defProc') or (N.NodeType = 'defFunc') or (N.NodeType = 'implementation') or IsProgramModule(N) then Exit;
    if (N.NodeType = 'declVars') and IsNotSharedVarBlock(N) then Exit;
    if N.NodeType = 'declVars' then
    begin
      var DllEntry: TRegEx:= TRegEx.Create('\b(function|procedure)\b.*\b(stdcall|cdecl|winapi|safecall)\b', [roIgnoreCase, roSingleLine]);
      for J:= 0 to N.NamedChildCount - 1 do
      begin
        DV:= N.NamedChild(J);
        if DV.NodeType <> 'declVar' then Continue;
        DVType:= DV.ChildByField('type');
        if DVType.IsNull then Continue;
        TypeStart:= Integer(DVType.StartByte);
        for K:= 0 to DV.NamedChildCount - 1 do
        begin
          NameId:= DV.NamedChild(K);
          if NameId.NodeType <> 'identifier' then Continue;
          if Integer(NameId.StartByte) >= TypeStart then Continue;
          VarName:= NodeStr(NameId);
          if VarName = '' then Continue;
          P:= NameId.StartPoint;
          if IsDfmFormVariable(VarName, Trim(NodeStr(DVType))) then Continue;
          { 2.11: the entry point of a DLL function, bound when the DLL is loaded: a declaration, not state }
          if DllEntry.IsMatch(NodeStr(DV)) or DllEntry.IsMatch(NodeStr(DVType)) then Continue;
          { a type that follows text the parser did not understand reads as a variable: it has no colon }
          if not NodeStr(DV).Contains(':') then Continue;
          if WrittenOnlyInInitialization(VarName, Integer(P.Row) + 1) then Continue;
          var Writer: string:= SoleWriterRoutine(VarName, Integer(P.Row) + 1);
          F:= Default(TLintFinding);
          F.RuleId  := 'mutable-global-variable';
          F.Severity:= 'info';
          F.Message := Format(
            'Mutable global variable ''%s'' -- shared mutable state; prefer a scoped/encapsulated alternative.',
            [VarName]);
          F.FilePath := AFile;
          F.StartLine:= Integer(P.Row   ) + 1;
          F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
          F.EndLine  := F.StartLine;
          F.EndCol   := F.StartCol + Length(VarName);
          if Writer <> '' then  { 1.68 FP151-3: the lazy singleton stays, as a hint naming its one writer }
          begin
            F.Severity:= 'hint';
            F.Message := F.Message + Format(' Only %s writes it (one writer, e.g. a lazy singleton accessor): move the variable to the implementation section and read it through a function.', [Writer]);
          end;
          Findings.Add(F);
        end;
      end;
      Exit; { handled; do not recurse into the var block itself }
    end;
    for I:= 0 to N.NamedChildCount - 1 do
      CheckGlobalVarDecls(N.NamedChild(I));
  end;

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  DfmRootName:= #0;
  LooseRead:= False;
  LooseWrites:= nil;
  Findings:= TList<TLintFinding>.Create;
  try
    CheckGlobalVarDecls(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

{ ---- lazy memo shape (2.3 CQSMEMO23) ------------------------------------------ }

{ The lowercased names of a routine's locals + parameters (declArg / declVar names, never their type names). Does
  not cross into a nested routine's own scope. }
procedure CollectRoutineLocals(const ADefProc: TTSNode; const ASrc: TBytes; ANames: TDictionary<string, Boolean>);

  procedure AddIdentsUnder(const N: TTSNode; ATypeBoundary: Integer);
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'identifier' then
    begin
      if (ATypeBoundary < 0) or (Integer(N.StartByte) < ATypeBoundary) then
      begin
        var Nm: string:= LowerCase(SrcText(N, ASrc));
        if Nm <> '' then ANames.AddOrSetValue(Nm, True);
      end;
      Exit;
    end;
    for var I:= 0 to N.NamedChildCount - 1 do AddIdentsUnder(N.NamedChild(I), ATypeBoundary);
  end;

  procedure WalkDecls(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'declArg') or (N.NodeType = 'declVar') then
    begin
      var TypeN: TTSNode:= N.ChildByField('type');
      AddIdentsUnder(N, if TypeN.IsNull then -1 else Integer(TypeN.StartByte));
      Exit;
    end;
    for var I:= 0 to N.NamedChildCount - 1 do
      if N.NamedChild(I).NodeType <> 'defProc' then WalkDecls(N.NamedChild(I));
  end;

begin
  WalkDecls(ADefProc);
end;

{ The lowercased root of an assignment target: `Self.FCache[I].X` -> 'fcache'. }
function MemoTargetRoot(const ALhs: string): string;
begin
  Result:= LowerCase(Trim(ALhs));
  if StartsStr('self.', Result) then Result:= Copy(Result, Length('self.') + 1, MaxInt);
  for var I:= 1 to Length(Result) do
    if not IsNameChar(Result[I]) then Exit(Copy(Result, 1, I - 1));
end;

{ True when an identifier under N is ARoot (lowercase). }
function NamesMemoRoot(const N: TTSNode; const ASrc: TBytes; const ARoot: string): Boolean;
begin
  if N.IsNull then Exit(False);
  if N.NodeType = 'identifier' then Exit(SameText(SrcText(N, ASrc), ARoot));
  for var I:= 0 to N.NamedChildCount - 1 do
    if NamesMemoRoot(N.NamedChild(I), ASrc, ARoot) then Exit(True);
  Result:= False;
end;

{ An `if C then Exit..` whose every ancestor up to ABody is a plain statement list: it runs on every path. }
function IsTopExitGuard(const AIf, ABody: TTSNode; const ASrc: TBytes): Boolean;
begin
  var ThenText: string:= LowerCase(Trim(SrcText(AIf.ChildByField('then'), ASrc)));
  if not ((ThenText = 'exit') or StartsStr('exit(', ThenText) or StartsStr('exit;', ThenText)) then Exit(False);
  var P: TTSNode:= AIf.Parent;
  while (not P.IsNull) and not ((P.StartByte = ABody.StartByte) and (P.EndByte = ABody.EndByte)) do
  begin
    if not MatchStr(P.NodeType, ['block', 'statements', 'try']) then Exit(False);
    P:= P.Parent;
  end;
  Result:= not P.IsNull;
end;

{ ---- keyed cache memo shape (2.4 CQSTAIL24) ------------------------------------ }

const
  MEMO_SELF_DOT    = 'self.';
  MEMO_TRYGETVALUE = 'trygetvalue';
  MEMO_NOT         = 'not';

{ Lowercased text with every blank removed: `Self.FCache` -> 'self.fcache'. }
function MemoSqueezed(const AText: string): string;
begin
  Result:= LowerCase(AText).Replace(' ', '').Replace(#9, '').Replace(#10, '').Replace(#13, '');
end;

{ The root of `FCache` / `Self.FCache` (no deeper member), else ''. }
function MemoBareRoot(const AText: string): string;
begin
  Result:= MemoSqueezed(AText);
  if StartsStr(MEMO_SELF_DOT, Result) then Result:= Copy(Result, Length(MEMO_SELF_DOT) + 1, MaxInt);
  if (Result = '') or (MemoTargetRoot(Result) <> Result) then Result:= '';
end;

{ The exprCall whose entity is ADot (`FCache.Add` in `FCache.Add(K, V)`), else a null node. }
function MemoCallOf(const ADot: TTSNode): TTSNode;
begin
  Result:= ADot.Parent;
  if Result.IsNull or (Result.NodeType <> 'exprCall') then Exit(Default(TTSNode));
  var Ent: TTSNode:= Result.ChildByField('entity');
  if Ent.IsNull or (Ent.StartByte <> ADot.StartByte) or (Ent.EndByte <> ADot.EndByte) then
    Result:= Default(TTSNode);
end;

{ The squeezed text of argument AIndex (0-based) of ACall, '' when there is none. }
function MemoArgText(const ACall: TTSNode; AIndex: Integer; const ASrc: TBytes): string;
begin
  Result:= '';
  if ACall.IsNull then Exit;
  var Args: TTSNode:= ACall.ChildByField('args');
  if (not Args.IsNull) and (Args.NamedChildCount > AIndex) then
    Result:= MemoSqueezed(SrcText(Args.NamedChild(AIndex), ASrc));
end;

{ Is the whole condition ACond a probe of ARoot for AKey -- `ARoot.TryGetValue(AKey, X)` or
  `ARoot.ContainsKey(AKey)` -- or `not` that probe? 1 = True when the key is present, -1 = True when it is absent,
  0 = any other condition (a combined one included). }
function MemoProbePolarity(const ACond: TTSNode; const ARoot, AKey: string; const ASrc: TBytes): Integer;
begin
  Result:= 0;
  if ACond.IsNull then Exit;
  var S: string:= LowerCase(Trim(SrcText(ACond, ASrc)));
  var Sign: Integer:= 1;
  if StartsStr(MEMO_NOT, S) and (Length(S) > Length(MEMO_NOT)) and
     CharInSet(S[Length(MEMO_NOT) + 1], [' ', '(', #9, #10, #13]) then
  begin
    Sign:= -1;
    S:= Trim(Copy(S, Length(MEMO_NOT) + 1, MaxInt));
  end;
  S:= MemoSqueezed(S);
  while StartsStr('(', S) and EndsStr(')', S) do S:= Copy(S, 2, Length(S) - 2);
  if StartsStr(MEMO_SELF_DOT, S) then S:= Copy(S, Length(MEMO_SELF_DOT) + 1, MaxInt);
  var Probe: string:= ARoot + '.containskey(' + AKey + ')';
  if S = Probe then Exit(Sign);
  Probe:= ARoot + '.' + MEMO_TRYGETVALUE + '(' + AKey + ',';
  if not StartsStr(Probe, S) then Exit;
  var Tail: string:= Copy(S, Length(Probe) + 1, MaxInt);
  { the out argument is one plain name: `result)` }
  if EndsStr(')', Tail) and (Tail.IndexOfAny(['(', ',']) < 0) and (Tail.IndexOf(')') = Length(Tail) - 1) and
     (Length(Tail) > 1) then
    Result:= Sign;
end;

function MemoWithin(const AInner, AOuter: TTSNode): Boolean;
begin
  Result:= (not AOuter.IsNull) and (AInner.StartByte >= AOuter.StartByte) and (AInner.EndByte <= AOuter.EndByte);
end;

{ The nearest if / if-else above N, below ABody, whose condition names ARoot, else a null node. }
function MemoGuardIfOf(const N, ABody: TTSNode; const ARoot: string; const ASrc: TBytes): TTSNode;
begin
  Result:= N.Parent;
  while (not Result.IsNull) and not ((Result.StartByte = ABody.StartByte) and (Result.EndByte = ABody.EndByte)) do
  begin
    if MatchStr(Result.NodeType, ['if', 'ifElse']) and NamesMemoRoot(Result.ChildByField('condition'), ASrc, ARoot)
    then Exit;
    Result:= Result.Parent;
  end;
  Result:= Default(TTSNode);
end;
{ 2.4 CQSTAIL24: the routine body behind RoutineWritesOnlyMemo; ACacheRoots (may be nil) receives the bare roots of
  the accepted cache inserts. }
function MemoShape(const ADefProc: TTSNode; const ASrc: TBytes; ACacheRoots: TList<string>): Boolean;
const
  CWriterBuiltins: array[0..10] of string = ('Inc', 'Dec', 'Include', 'Exclude', 'FillChar', 'Move', 'SetLength',
    'FreeAndNil', 'Delete', 'Insert', 'Str');
  CSqlWrite = '\b(INSERT|UPDATE|DELETE|MERGE|REPLACE|UPSERT|CREATE|DROP|ALTER|EXECUTE|TRUNCATE|GRANT)\b';
  CCacheInserts: array[0..2] of string = ('add', 'addorsetvalue', 'tryadd');
  { members that change a container in place other than by a memo insert: on a non-local they are no memo }
  CContainerMutators: array[0..22] of string = ('clear', 'remove', 'delete', 'extract', 'extractpair', 'trimexcess',
    'insert', 'exchange', 'move', 'sort', 'reverse', 'pack', 'free', 'disposeof', 'push', 'pop', 'enqueue',
    'dequeue', 'addrange', 'insertrange', 'deleterange', 'assign', 'setcapacity');
var
  Locals : TDictionary<string, Boolean>;
  Guards : TList<TTSNode>;
  Writes : TList<TTSNode>;
  Inserts: TList<TTSNode>;
  Bad    : Boolean;
  Body   : TTSNode;
  OwnName: string;

  function IsNonLocal(const ARoot: string): Boolean;
  begin
    Result:= (ARoot <> '') and (ARoot <> 'result') and (ARoot <> OwnName) and not Locals.ContainsKey(ARoot);
  end;

  { Does a probe of ARoot for AKey keep ADot on the key-absent side? An earlier top-of-body exit guard whose
    condition is the probe, or an enclosing if / if-else whose condition is the (negated) probe with ADot in the
    branch that runs when the key is absent. }
  function KeyAbsentAt(const ADot: TTSNode; const ARoot, AKey: string): Boolean;
  begin
    for var G: TTSNode in Guards do
      if (G.EndByte <= ADot.StartByte) and (MemoProbePolarity(G.ChildByField('condition'), ARoot, AKey, ASrc) = 1) then
        Exit(True);
    var P: TTSNode:= ADot.Parent;
    while (not P.IsNull) and not ((P.StartByte = Body.StartByte) and (P.EndByte = Body.EndByte)) do
    begin
      if MatchStr(P.NodeType, ['if', 'ifElse']) then
      begin
        var Cond: TTSNode:= P.ChildByField('condition');
        var Pol : Integer:= MemoProbePolarity(Cond, ARoot, AKey, ASrc);
        if (Pol <> 0) and not MemoWithin(ADot, Cond) then  // dl:ok used-as-enum@7f0d -- REVIEWED 2026-12-23 INTFP24 (re-stamp of CQSTAIL24): Pol is the sign MemoProbePolarity returns (-1 / 0 / 1), read as a sign, not an enum
        begin
          var InThen: Boolean:= MemoWithin(ADot, P.ChildByField('then'));
          { if-else exposes no 'else' field: outside the condition and the then branch is the else branch }
          if (InThen and (Pol = -1)) or ((not InThen) and (Pol = 1)) then Exit(True);
          Exit(False);
        end;
      end;
      P:= P.Parent;
    end;
    Result:= False;
  end;

  procedure Walk(const N: TTSNode);
  begin
    if N.IsNull or Bad or (N.NodeType = 'defProc') then Exit;
    if N.NodeType = 'with' then Bad:= True
    else if (N.NodeType = 'literalString') and TRegEx.IsMatch(SrcText(N, ASrc), CSqlWrite, [roIgnoreCase]) then Bad:= True
    else if N.NodeType = 'if' then
    begin
      if IsTopExitGuard(N, Body, ASrc) then Guards.Add(N);
    end
    else if N.NodeType = 'exprDot' then
    begin
      { 2.4 CQSTAIL24: a cache insert / probe on a non-local; any other member call is the callee's business }
      var Meth: string:= LowerCase(Trim(SrcText(N.ChildByField('rhs'), ASrc)));
      var Lhs : string:= SrcText(N.ChildByField('lhs'), ASrc);
      var Root: string:= MemoTargetRoot(Lhs);
      if IsNonLocal(Root) and MatchStr(Meth, CContainerMutators) then Bad:= True
      else if IsNonLocal(Root) and MatchStr(Meth, CCacheInserts) then
      begin
        if MemoCallOf(N).IsNull or (MemoBareRoot(Lhs) <> Root) then Bad:= True
        else Inserts.Add(N);
      end
      else if IsNonLocal(Root) and (Meth = MEMO_TRYGETVALUE) and IsNonLocal(MemoTargetRoot(MemoArgText(MemoCallOf(N), 1, ASrc))) then
        Bad:= True;
    end
    else if N.NodeType = 'assignment' then
    begin
      var Root: string:= MemoTargetRoot(SrcText(N.ChildByField('lhs'), ASrc));
      if (Root = '') and (Trim(SrcText(N.ChildByField('lhs'), ASrc)) <> '') then Bad:= True
      else if IsNonLocal(Root) then Writes.Add(N);
    end
    else if N.NodeType = 'exprCall' then
    begin
      var Entity: TTSNode:= N.ChildByField('entity');
      var Args  : TTSNode:= N.ChildByField('args');
      var IsWriter: Boolean:= (not Entity.IsNull) and (Entity.NodeType = 'identifier') and
        MatchText(SrcText(Entity, ASrc), CWriterBuiltins);
      if IsWriter and (not Args.IsNull) and (Args.NamedChildCount > 0) and
         IsNonLocal(MemoTargetRoot(SrcText(Args.NamedChild(0), ASrc))) then
        Bad:= True;
    end;
    for var I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

  function Guarded(const AAssign: TTSNode; const ARoot: string): Boolean;
  begin
    for var G in Guards do
      if (G.EndByte <= AAssign.StartByte) and (NamesMemoRoot(G.ChildByField('condition'), ASrc, ARoot) or
         NamesMemoRoot(G.ChildByField('then'), ASrc, ARoot)) then Exit(True);
    var P: TTSNode:= AAssign.Parent;
    while (not P.IsNull) and not ((P.StartByte = Body.StartByte) and (P.EndByte = Body.EndByte)) do
    begin
      if MatchStr(P.NodeType, ['if', 'ifElse']) and NamesMemoRoot(P.ChildByField('condition'), ASrc, ARoot) then
        Exit(True);
      P:= P.Parent;
    end;
    Result:= False;
  end;

  { 2.4 CQSTAIL24: a build-once fill -- ADot inserts into a container the routine creates (`ARoot:= T.Create`)
    earlier under the same guard that names ARoot (`if ARoot = nil then begin ARoot:= ..Create; ARoot.Add(..)`, or
    a top-of-body `if ARoot <> nil then Exit;`). }
  function BuiltOnce(const ADot: TTSNode; const ARoot: string): Boolean;
  begin
    if not Guarded(ADot, ARoot) then Exit(False);
    var GD: TTSNode:= MemoGuardIfOf(ADot, Body, ARoot, ASrc);
    for var W: TTSNode in Writes do
    begin
      if (MemoTargetRoot(SrcText(W.ChildByField('lhs'), ASrc)) <> ARoot) or (W.EndByte > ADot.StartByte) or
         (not LowerCase(SrcText(W.ChildByField('rhs'), ASrc)).Contains('.create')) or not Guarded(W, ARoot) then
        Continue;
      var GW: TTSNode:= MemoGuardIfOf(W, Body, ARoot, ASrc);
      if GW.IsNull and GD.IsNull then Exit(True);
      if (not GW.IsNull) and (not GD.IsNull) and (GW.StartByte = GD.StartByte) and (GW.EndByte = GD.EndByte) then
        Exit(True);
    end;
    Result:= False;
  end;

  { Does the answer -- a Result / own-name assignment or an Exit(..) value -- read ARoot? }
  function AnswerReads(const N: TTSNode; const ARoot: string): Boolean;
  begin
    if N.IsNull or (N.NodeType = 'defProc') then Exit(False);
    if N.NodeType = 'assignment' then
    begin
      var L: string:= MemoTargetRoot(SrcText(N.ChildByField('lhs'), ASrc));
      if ((L = 'result') or (L = OwnName)) and NamesMemoRoot(N.ChildByField('rhs'), ASrc, ARoot) then Exit(True);
    end
    else if (N.NodeType = 'exprCall') and SameText(Trim(SrcText(N.ChildByField('entity'), ASrc)), 'Exit') and
      NamesMemoRoot(N.ChildByField('args'), ASrc, ARoot) then
      Exit(True)
    else if (N.NodeType = 'exprDot') and (MemoBareRoot(SrcText(N.ChildByField('lhs'), ASrc)) = ARoot) and
      SameText(Trim(SrcText(N.ChildByField('rhs'), ASrc)), MEMO_TRYGETVALUE) then
    begin
      { 2.4 CQSTAIL24: `ARoot.TryGetValue(K, Result)` answers from the cache }
      var OutArg: string:= MemoArgText(MemoCallOf(N), 1, ASrc);
      if (OutArg = 'result') or (OutArg = OwnName) then Exit(True);
    end;
    for var I:= 0 to N.NamedChildCount - 1 do
      if AnswerReads(N.NamedChild(I), ARoot) then Exit(True);
    Result:= False;
  end;

begin
  Result:= False;
  if ADefProc.IsNull then Exit;
  Body:= ADefProc.ChildByField('body');
  if Body.IsNull then Exit;
  var NameN: TTSNode:= ADefProc.ChildByField('header').ChildByField('name');
  OwnName:= LowerCase(Trim(SrcText(NameN, ASrc)));
  if OwnName.Contains('.') then OwnName:= Copy(OwnName, OwnName.LastIndexOf('.') + 2, MaxInt);
  Locals := TDictionary<string, Boolean>.Create;
  Guards := TList<TTSNode>.Create;
  Writes := TList<TTSNode>.Create;
  Inserts:= TList<TTSNode>.Create;
  try
    CollectRoutineLocals(ADefProc, ASrc, Locals);
    Bad:= False;
    Walk(Body);
    if Bad then Exit;
    var AnswerSeen: Boolean:= (Writes.Count = 0) and (Inserts.Count = 0);
    for var W in Writes do
    begin
      var Root: string:= MemoTargetRoot(SrcText(W.ChildByField('lhs'), ASrc));
      if NamesMemoRoot(W.ChildByField('rhs'), ASrc, Root) or not Guarded(W, Root) then Exit;
      AnswerSeen:= AnswerSeen or AnswerReads(Body, Root);
    end;
    { 2.4 CQSTAIL24: a keyed cache insert -- same-key probe on the key-absent side, arguments not reading the cache }
    var Roots: TList<string>:= TList<string>.Create;
    try
      for var D: TTSNode in Inserts do
      begin
        var Root: string:= MemoTargetRoot(SrcText(D.ChildByField('lhs'), ASrc));
        var Call: TTSNode:= MemoCallOf(D);
        var Key : string:= MemoArgText(Call, 0, ASrc);
        if (Key = '') or NamesMemoRoot(Call.ChildByField('args'), ASrc, Root) or
           not (KeyAbsentAt(D, Root, Key) or BuiltOnce(D, Root)) then
          Exit;
        AnswerSeen:= AnswerSeen or AnswerReads(Body, Root);
        if not Roots.Contains(Root) then Roots.Add(Root);
      end;
      Result:= AnswerSeen;
      if Result and Assigned(ACacheRoots) then ACacheRoots.AddRange(Roots);
    finally
      Roots.Free;
    end;
  finally
    Inserts.Free;
    Writes.Free;
    Guards.Free;
    Locals.Free;
  end;
end;

function RoutineWritesOnlyMemo(const ADefProc: TTSNode; const ASrc: TBytes): Boolean;
begin
  Result:= MemoShape(ADefProc, ASrc, nil);
end;

{ The defProc that starts on 0-based row ARow under N, else a null node. }
function MemoDefProcAt(const N: TTSNode; ARow: Integer): TTSNode;
begin
  Result:= Default(TTSNode);
  if N.IsNull or (Integer(N.StartPoint.Row) > ARow) or (Integer(N.EndPoint.Row) < ARow) then Exit;
  if (N.NodeType = 'defProc') and (Integer(N.StartPoint.Row) = ARow) then Exit(N);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
  begin
    Result:= MemoDefProcAt(N.NamedChild(I), ARow);
    if not Result.IsNull then Exit;
  end;
end;

function RoutineAtWritesOnlyMemo(const AFile: string; AImplLine: Integer;
  out ACacheRoots: TArray<string>): Boolean;
begin
  Result:= False;
  ACacheRoots:= nil;
  if AImplLine <= 0 then Exit;
  var PF: TParsedFile:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  var Roots: TList<string>:= TList<string>.Create;
  try
    Result:= MemoShape(MemoDefProcAt(PF.Tree.RootNode, AImplLine - 1), PF.Src, Roots);
    ACacheRoots:= Roots.ToArray;
  finally
    Roots.Free;
  end;
end;

function RoutineAtWritesOnlyMemo(const AFile: string; AImplLine: Integer): Boolean;
begin
  var Roots: TArray<string>;
  Result:= RoutineAtWritesOnlyMemo(AFile, AImplLine, Roots);
end;

{ A Boolean function named as a command verb (`Save`, `TryLock`, `StartClient`): it does something and reports
  whether it worked -- a command with status, not a query. The verb must end the name or be followed by a new word. }
function IsBooleanVerbCommand(const ADefProc: TTSNode; const ASrc: TBytes): Boolean;
const
  CVerbs: array[0..39] of string = ('Save', 'Load', 'Try', 'Start', 'Stop', 'Recover', 'Restore', 'Open', 'Close',
    'Connect', 'Disconnect', 'Execute', 'Exec', 'Run', 'Apply', 'Commit', 'Rollback', 'Post', 'Send', 'Write',
    'Read', 'Flush', 'Init', 'Initialize', 'Register', 'Unregister', 'Import', 'Export', 'Reset', 'Refresh', 'Lock',
    'Unlock', 'Acquire', 'Release', 'Install', 'Uninstall', 'Prepare', 'Process', 'Login', 'Attach');
  CWordStart: TSysCharSet = ['A'..'Z', '_', '0'..'9'];
begin
  Result:= False;
  var Hdr: TTSNode:= ADefProc.ChildByField('header');
  if Hdr.IsNull or not SameText(Trim(SrcText(Hdr.ChildByField('type'), ASrc)), 'Boolean') then Exit;
  var Nm: string:= Trim(SrcText(Hdr.ChildByField('name'), ASrc));
  if Nm.Contains('.') then Nm:= Copy(Nm, Nm.LastIndexOf('.') + 2, MaxInt);
  for var V in CVerbs do
    if StartsStr(V, Nm) and ((Length(Nm) = Length(V)) or CharInSet(Nm[Length(V) + 1], CWordStart)) then
      Exit(True);
end;

{ FPFIX26-6: a function of any type whose name begins with a verb of doing (`NextID`, `RunAll`, `TakeRow`, `ExecuteDml`):
  the name says that it acts, the result is what the action gave. `RunCount` / `LoadFactor` name a value and stay a query;
  so does `NewName`, where `New` is an adjective. }
function IsVerbCommand(const ADefProc: TTSNode; const ASrc: TBytes): Boolean;
begin
  var Hdr: TTSNode:= ADefProc.ChildByField('header');
  if Hdr.IsNull then Exit(False);
  var Nm: string:= Trim(SrcText(Hdr.ChildByField('name'), ASrc));
  Nm:= Copy(Nm, Nm.LastIndexOf('.') + 2, MaxInt);
  Result:= TRegEx.IsMatch(Nm, '^(Next|Take|Pop|Push|Dequeue|Enqueue|Run|Exec|Execute|Await|Wait|Acquire|Apply|Start|Stop|Resume|' +
      'Process|Parse|Seek|Send|Receive|Post|Save|Load|Read|Write|Open|Close|Connect|Add|Insert|Delete|Remove|Register|Reserve|' +
      'Allocate|Refuse|Fail|NewInstance)($|[A-Z0-9_])')
    and not TRegEx.IsMatch(Nm, '(Count|Length|Size|Total|Factor|Time|Name|Index|State|Status|Mode|Only)$');
end;

class function TAstChecker.CheckSeparateQueryFromModifier(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes;
  PF      : TParsedFile;
  Findings: TList<TLintFinding>;

  function NodeStr(const ANode: TTSNode): string;
  var B: TBytes;
  begin
    if ANode.IsNull or (ANode.StartByte >= ANode.EndByte) then Exit('');
    SetLength(B, Integer(ANode.EndByte) - Integer(ANode.StartByte));
    Move(Src[ANode.StartByte], B[0], Length(B));
    Result:= TEncoding.UTF8.GetString(B);
  end;

  { True when AName looks like an F-prefixed field ('F' + an uppercase letter). }
  function LooksLikeFieldName(const AName: string): Boolean;
  begin
    Result:= (Length(AName) >= 2) and (AName[1] = 'F') and CharInSet(AName[2], ['A'..'Z']);
  end;

  { True if this defProc header declares a value-returning function (has a return
    'type' child). Constructors/destructors/procedures have no return type. }
  function IsFunction(const ADefProc: TTSNode): Boolean;
  var Hdr: TTSNode;
  begin
    Hdr:= ADefProc.ChildByField('header');
    Result:= (not Hdr.IsNull) and (not Hdr.ChildByField('type').IsNull);
  end;

  { FPFIX26-6: a write under a test that the field is still empty (`if FX = nil then`, `if not Assigned(FX) then`,
    `if not FLoaded then FLoaded:= True`) creates or loads something on first use: the caller sees the same answer. }
  function IsFirstUseWrite(const AAssign, ABody: TTSNode; const AField: string): Boolean;
  begin
    var Name: string:= TRegEx.Escape(AField);
    var Empty: TRegEx:= TRegEx.Create('^\(?\s*((Self\.)?' + Name + '\s*=\s*(nil|'''')|not\s+Assigned\s*\(\s*(Self\.)?' + Name +
      '\s*\)|not\s+(Self\.)?' + Name + ')\s*\)?$', [roIgnoreCase]);
    var Child: TTSNode:= AAssign;
    var Up: TTSNode:= Child.Parent;
    while (not Up.IsNull) and (Child.StartByte <> ABody.StartByte) do
    begin
      if MatchStr(Up.NodeType, ['if', 'ifElse']) and (Child.StartByte = Up.ChildByField('then').StartByte) and
         Empty.IsMatch(Trim(NodeStr(Up.ChildByField('condition')))) then Exit(True);
      Child:= Up;
      Up:= Up.Parent;
    end;
    Result:= False;
  end;

  { FPFIX26-6: every value the function returns is Self: a setter that can be chained, not a query. }
  function ReturnsOnlySelf(const ABody: TTSNode): Boolean;
  begin
    var Values: TMatchCollection:= TRegEx.Matches(NodeStr(ABody), '(?i)(?<![\w.])(?:Result\s*:=\s*|Exit\s*\(\s*)([^;)]*)');
    Result:= Values.Count > 0;
    for var V: TMatch in Values do Result:= Result and SameText(Trim(V.Groups[1].Value), 'Self');
  end;

  { Scan a function body for a state mutation: 'Self.X := ...' OR 'FXxx := ...'
    (F-prefixed, not a local/param). Returns True on the first hit. Does not
    descend into nested defProcs (own scope). }
  function BodyMutatesField(const ABody: TTSNode; ALocals: TDictionary<string, Boolean>): Boolean;
  var Hit: Boolean;
    procedure Walk(const N: TTSNode);
    var I: Integer; Lhs, Base, Mem: TTSNode; Nm: string;
    begin
      if N.IsNull or Hit then Exit;
      if N.NodeType = 'defProc' then Exit; { nested routine -- its own scope }
      if N.NodeType = 'assignment' then
      begin
        Lhs:= N.ChildByField('lhs');
        if not Lhs.IsNull then
        begin
          { 'Self.X := ...' -- explicit field/property write }
          if Lhs.NodeType = 'exprDot' then
          begin
            Base:= Lhs.ChildByField('lhs');
            Mem := Lhs.ChildByField('rhs');
            if (not Base.IsNull) and (Base.NodeType = 'identifier')
               and SameText(NodeStr(Base), 'Self') and (not Mem.IsNull) and not IsFirstUseWrite(N, ABody, NodeStr(Mem)) then
            begin Hit:= True;
            Exit; end;
          end
          { 'FXxx := ...' -- bare F-prefixed identifier that is not a local/param }
          else if Lhs.NodeType = 'identifier' then
          begin
            Nm:= NodeStr(Lhs);
            if LooksLikeFieldName(Nm) and (not ALocals.ContainsKey(LowerCase(Nm))) and not IsFirstUseWrite(N, ABody, Nm) then
            begin Hit:= True;
            Exit; end;
          end;
        end;
      end;
      for I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
    end;
  begin
    Hit:= False;
    Walk(ABody);
    Result:= Hit;
  end;

  procedure VisitProc(const ADefProc: TTSNode);
  var
    Body, Hdr: TTSNode;
    Locals   : TDictionary<string, Boolean>;
    P        : TTSPoint;
    F        : TLintFinding;
  begin
    if not IsFunction(ADefProc) then Exit;
    Body:= ADefProc.ChildByField('body');
    if Body.IsNull then Exit;
    Locals:= TDictionary<string, Boolean>.Create;
    try
      CollectRoutineLocals(ADefProc, Src, Locals);
      { 2.3 CQSMEMO23: a lazy memo (RoutineWritesOnlyMemo) changes nothing a caller can observe, and a Boolean
        verb command (Save, TryLock, StartClient) returns the status of what it does: neither is a CQS breach. }
      if BodyMutatesField(Body, Locals) and not RoutineWritesOnlyMemo(ADefProc, Src) and
         not IsBooleanVerbCommand(ADefProc, Src) and not IsVerbCommand(ADefProc, Src) and not ReturnsOnlySelf(Body) then
      begin
        Hdr:= ADefProc.ChildByField('header');
        P:= Hdr.StartPoint;
        F:= Default(TLintFinding);
        F.RuleId  := 'separate-query-from-modifier';
        F.Severity:= 'info';
        F.Message := 'Function returns a value AND mutates state (writes a field) -- a Command-Query Separation violation. Split it into a pure query and a separate command.';
        F.FilePath:= AFile;
        F.StartLine:= Integer(P.Row   ) + 1;
        F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
        F.EndLine := F.StartLine;
        F.EndCol  := F.StartCol + 1;
        Findings.Add(F);
      end;
    finally
      Locals.Free;
    end;
  end;

  procedure VisitProcs(const N: TTSNode);
  var I: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then VisitProc(N);
    for I:= 0 to N.NamedChildCount - 1 do VisitProcs(N.NamedChild(I));
  end;

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try
    VisitProcs(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.Check(const AStore: ISymbolStore; const AFile: string): TArray<TLintFinding>;
begin
  Result:= nil;
  var Guard: TRuleGuard:= TRuleGuard.Start(AFile); { 2.7: a check that raises costs only its own findings }
  while Guard.NextPass do
  try
    if Guard.Open(['syntax-error'], True) then Result:= Result + CheckSyntaxErrors(AFile);
    if Guard.Open(['unbalanced-begin-end'], True) then Result:= Result + CheckUnbalancedBeginEnd(AFile);
    if Guard.Open(['undeclared-identifier'], AStore <> nil) then Result:= Result + CheckUndeclared(AStore, AFile);
  except
    on E: Exception do Guard.Failed(E);
  end;
end; // function

class function TAstChecker.CheckShellExec(const AFile: string): TArray<TLintFinding>;
var
  Src      : TBytes             ;
  PF       : TParsedFile        ;
  Findings : TList<TLintFinding>;
  AsgnCount: TDictionary<string, Integer>;
  AsgnRhs  : TDictionary<string, TTSNode>;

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

  { ---------------------------------------------------------------------------
    v(2026-08-14): the FIXED-SCHEME URI exemption.

    THE FALSE POSITIVE. This rule asked one syntactic question -- "is the command
    argument a literalString?" -- and answered `error` for everything else. That
    reports CWE-78 on the standard, correct way to open a URL:

        Uri:= 'obsidian://open?vault=' + TNetEncoding.URL.Encode(BaseName);
        ShellExecute(0, 'open', PChar(Uri), nil, nil, SW_SHOWNORMAL);

    which is `DRagLint.CLI.DoObsidian`, where the argument had ALREADY been
    hardened for this rule (the encode call exists because of it) and the finding
    fired anyway. A rule whose advice has been followed and which still fires
    teaches people to disable it.

    THE PRINCIPLE, not a heuristic. CWE-78 is about the attacker choosing WHAT
    RUNS. When the argument opens with a hardcoded URI scheme, the program is
    selected by the OS registration for that scheme; the variable part lands in
    the path/query of a URI whose handler is already decided, and no amount of
    user data changes it. So a fixed scheme is a genuine safety property, not a
    guess about intent.

    `file:` IS DELIBERATELY EXCLUDED from the exemption, and it is the whole
    reason this is scheme-aware rather than "starts with a literal": `file://` +
    user data lets the caller pick an arbitrary file, and the program that then
    runs is chosen by that file's EXTENSION -- exactly the thing this rule
    exists to catch. `'cmd.exe /c ' + X` is likewise unaffected: it has no
    scheme, so it is still reported.

    ONE ASSIGNMENT ONLY. The argument is normally a variable (`PChar(Uri)`), so
    this has to look at what was assigned to it. It does that file-wide and
    refuses to reason when the name is assigned more than ONCE anywhere in the
    file -- a second assignment could be the unsafe one, and this is a security
    rule where a false negative costs more than a false positive. Same-named
    locals in other routines only push the count up, so the failure direction is
    "keep reporting", which is the safe one.
    --------------------------------------------------------------------------- }

  { Leftmost string literal of a (possibly nested) binary chain: `'a' + X + Y`
    descends to 'a'. '' when the leftmost leaf is not a literal. }
  function LeftmostLiteralText(const N: TTSNode): string;
  var
    Cur, L: TTSNode;
  begin
    Result:= '';
    Cur   := N;
    while (not Cur.IsNull) and (Cur.NodeType = 'exprBinary') do
    begin
      L:= Cur.ChildByField('lhs');
      if L.IsNull then Exit;
      Cur:= L;
    end;
    if (not Cur.IsNull) and (Cur.NodeType = 'literalString') then Result:= NodeStr(Cur);
  end;

  { True when ALit is a Delphi string literal opening `scheme://` for a scheme
    other than file:. }
  function IsFixedSchemeUri(const ALit: string): Boolean;
  var
    S, Scheme: string;
    I        : Integer;
  begin
    Result:= False;
    if (Length(ALit) < 2) or (ALit[1] <> '''') then Exit;
    S:= Copy(ALit, 2, MaxInt);
    if (S = '') or (not CharInSet(S[1], ['A'..'Z', 'a'..'z'])) then Exit;
    I     := 1;
    Scheme:= '';
    while (I <= Length(S)) and CharInSet(S[I], ['A'..'Z', 'a'..'z', '0'..'9', '+', '-', '.']) do
    begin
      Scheme:= Scheme + S[I];  // dl:ok concat-in-loop@db2e -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
      Inc(I);
    end;
    if Copy(S, I, 3) <> '://' then Exit;
    Result:= not SameText(Scheme, 'file');
  end;

  { PChar(X) / PWideChar(X) / PAnsiChar(X) -> X; anything else unchanged. }
  function UnwrapCast(const A: TTSNode): TTSNode;
  var
    E, Args: TTSNode;
    Nm     : string ;
  begin
    Result:= A;
    if A.IsNull or (A.NodeType <> 'exprCall') then Exit;
    E:= A.ChildByField('entity');
    if E.IsNull or (E.NodeType <> 'identifier') then Exit;
    Nm:= NodeStr(E);
    if not (SameText(Nm, 'PChar') or SameText(Nm, 'PWideChar') or SameText(Nm, 'PAnsiChar')) then Exit;
    Args:= A.ChildByField('args');
    if Args.IsNull or (Args.NamedChildCount <> 1) then Exit;
    Result:= Args.NamedChild(0);
  end;

  { Every `X := <rhs>` in ASubtree, counted by lowercased LHS name. }
  procedure CollectAssignments(const N: TTSNode);
  var
    I  : Integer;
    L  : TTSNode;
    Nm : string ;
    Cnt: Integer;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'assignment' then
    begin
      L:= N.ChildByField('lhs');
      if (not L.IsNull) and (L.NodeType = 'identifier') then
      begin
        Nm:= LowerCase(NodeStr(L));
        if AsgnCount.TryGetValue(Nm, Cnt) then
          AsgnCount[Nm]:= Cnt + 1
        else
        begin
          AsgnCount.Add(Nm, 1);
          AsgnRhs  .Add(Nm, N.ChildByField('rhs'));
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectAssignments(N.NamedChild(I));
  end;

  { AProc is the ENCLOSING routine, and the scope must be exactly that.
    File-wide counting was tried first and is wrong in the direction that
    matters: `Uri` / `Cmd` / `S` are assigned once per routine in a dozen
    routines, the file-wide count is therefore >1 everywhere, and the exemption
    never applies to the very code it was written for. Measured on the probe --
    five of six cases behaved and the one real-world shape did not. }
  function ArgIsFixedSchemeUri(const A0, AProc: TTSNode): Boolean;  // dl:ok too-many-exit-points@4478 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    A, Rhs: TTSNode;
    Nm    : string ;
    Cnt   : Integer;
  begin
    Result:= False;
    A     := UnwrapCast(A0);
    if A.IsNull then Exit;
    if A.NodeType = 'exprBinary' then Exit(IsFixedSchemeUri(LeftmostLiteralText(A)));
    if A.NodeType <> 'identifier' then Exit;
    { No enclosing routine -> no scope to reason within -> keep reporting. }
    if AProc.IsNull then Exit;
    AsgnCount.Clear;
    AsgnRhs  .Clear;
    CollectAssignments(AProc);
    Nm:= LowerCase(NodeStr(A));
    if not AsgnCount.TryGetValue(Nm, Cnt) then Exit;
    if Cnt <> 1 then Exit; { assigned more than once IN THIS ROUTINE -- refuse to reason }
    if not AsgnRhs.TryGetValue(Nm, Rhs) then Exit;
    Result:= IsFixedSchemeUri(LeftmostLiteralText(Rhs));
  end;

  { ---------------------------------------------------------------------
    THE INJECTION HAS TO HAVE SOMEWHERE TO GO.

    This rule fired `error` on:

      ShellExecute(Handle, 'open', PChar(FConfigService.DataFolder), nil, nil, SW_SHOWNORMAL);

    which opens a config-derived folder in Explorer. It was flagged because
    lpFile is not a literal -- but ShellExecute's signature is
    (hWnd, lpOperation, lpFile, lpParameters, lpDirectory, nShowCmd), and with
    lpParameters nil and lpOperation the literal 'open' there is NO COMMAND
    LINE AT ALL. lpFile is passed as one opaque path; nothing tokenises it, so
    no metacharacter can split an argument off. CWE-78 cannot occur.

    WHAT IS STILL DANGEROUS, and stays flagged:
      * a non-literal lpParameters -- that IS a command line being built;
      * a verb that is not a plain open ('runas' elevates; a non-literal verb
        is unknowable);
      * lpFile naming an INTERPRETER, because `cmd.exe` with a runtime path is
        the classic payload even when lpParameters looks harmless.

    THE RESIDUAL RISK, STATED RATHER THAN HIDDEN: a runtime lpFile could still
    name an executable instead of a folder. That is CWE-73/427 (untrusted
    search path), a different and weaker class than what this rule claims, and
    a rule that cries CWE-78 at every ShellExecute('open') teaches people to
    ignore it. Per the owner's standard -- a finding count in the thousands IS
    the defect -- the answer is to narrow the rule, not to sprinkle dl:ok
    markers over a pervasive benign idiom.
    --------------------------------------------------------------------- }

  { Interpreters: an lpFile naming one of these is a command processor no
    matter how benign the rest of the call looks. Matched on the leftmost
    literal so a concatenated 'cmd' + '.exe' is caught too. }
  { LeftmostLiteralText returns NodeStr -- the RAW SOURCE of the literal, quotes
    and all. IsFixedSchemeUri knows that and skips ALit[1] by hand; these
    comparisons need the same, and the first version of them did not do it, so
    Verb was "'open'" and never equalled "open". Every suppression silently
    failed and the fixture reported the unchanged 7 findings.
    Doubled quotes inside the literal are irrelevant here: every string being
    compared is a shell verb or a program name. }
  function UnquoteLiteral(const ALit: string): string;
  begin
    Result:= Trim(ALit);
    if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
      Result:= Copy(Result, 2, Length(Result) - 2);
  end;

  function NamesAnInterpreter(const A0, AProc: TTSNode): Boolean;
  const
    SHELLS: array[0..8] of string = (
      'cmd', 'cmd.exe', 'command.com', 'powershell', 'powershell.exe',
      'pwsh', 'wscript', 'cscript', 'mshta');
  var
    Txt : string ;
    Sh  : string ;
    P   : Integer;
    A   : TTSNode;
    Rhs : TTSNode;
    Cnt : Integer;
  begin
    Result:= False;
    A:= UnwrapCast(A0);
    Txt:= LowerCase(UnquoteLiteral(LeftmostLiteralText(A)));
    { See through ONE local assignment, the same reasoning (and the same
      refusal above one) ArgIsFixedSchemeUri already applies:
      `Cmd := 'cmd.exe /c ' + P; ShellExecute(..., PChar(Cmd), ...)` hides
      the interpreter behind a variable, and that is the shape a real
      attacker-facing call actually has. }
    if (Txt = '') and (not A.IsNull) and (A.NodeType = 'identifier')
       and (not AProc.IsNull) then
    begin
      AsgnCount.Clear;
      AsgnRhs  .Clear;
      CollectAssignments(AProc);
      if AsgnCount.TryGetValue(LowerCase(NodeStr(A)), Cnt) and (Cnt = 1)
         and AsgnRhs.TryGetValue(LowerCase(NodeStr(A)), Rhs) then
        Txt:= LowerCase(UnquoteLiteral(LeftmostLiteralText(Rhs)));
    end;
    if Txt = '' then Exit;
    { FIRST TOKEN, not the whole literal. `Cmd := 'cmd.exe /c ' + P` leaves
      'cmd.exe /c ' as the leftmost literal; the program is the part before
      the first space, and the rest is already its argument list. }
    P:= Pos(' ', Txt);
    if P > 0 then Txt:= Copy(Txt, 1, P - 1);
    Txt:= ExtractFileName(Txt);
    for Sh in SHELLS do
      if Txt = Sh then Exit(True);
    { rundll32 takes its payload in lpParameters, but the file itself is the
      launcher -- treat it as an interpreter so the pair is never suppressed. }
    Result:= (Txt = 'rundll32') or (Txt = 'rundll32.exe');
  end;

  { Can this ShellExecute call carry a command line the caller controls?

    THE ONE PREDICATE the rule now turns on for ShellExecute. Its three limbs
    are the only ways a command line can exist; lpFile merely being runtime-
    built is NOT one of them, which is the owner ruling of 2026-08-27 and the
    whole reason this replaced the old literal test.

    AInterp reports the interpreter limb so the message can name it, because
    "cmd.exe with your data appended" and "runas on a variable" deserve
    different sentences. }
  function ShellExecuteIsInjectable(const AArgs, AProc: TTSNode;
    out AInterp: Boolean): Boolean;
  const
    SAFE_VERBS: array[0..4] of string = ('open', 'explore', 'edit', 'print', 'find');
    OP_IDX    = 1;  { lpOperation  }
    FILE_IDX  = 2;  { lpFile       }
    PARAM_IDX = 3;  { lpParameters }
  var
    Op, Prm : TTSNode;
    Verb, V : string ;
    VerbSafe: Boolean;
    HasArgs : Boolean;
  begin
    AInterp:= False;
    Result := False;
    { Too few arguments to be the WinAPI ShellExecute -- say nothing rather
      than index past the end and guess. }
    if AArgs.IsNull or (AArgs.NamedChildCount <= PARAM_IDX) then Exit;

    { LIMB ORDER IS ABOUT THE MESSAGE, not about correctness -- any limb alone
      makes the call injectable. The interpreter check runs FIRST because it is
      the most specific thing we can say; when it ran last, a `cmd.exe` call
      that also had runtime parameters got the generic sentence and the reader
      lost the actual diagnosis. }

    { 1. lpFile naming an INTERPRETER. This is why nil lpParameters proves
         nothing on its own: `Cmd := 'cmd.exe /c ' + P` puts the arguments
         INSIDE lpFile. The old rule -- which only asked whether lpFile was a
         literal -- could not see `ShellExecute(0, 'open', 'cmd.exe',
         PChar(Data), ...)` at all, because 'cmd.exe' IS a literal. }
    if NamesAnInterpreter(AArgs.NamedChild(FILE_IDX), AProc) then
    begin
      AInterp:= True;
      Exit(True);
    end;

    { 2. The verb. Only a LITERAL plain verb is provably harmless: `runas`
         elevates, and a verb read from a variable could be anything. }
    Op      := UnwrapCast(AArgs.NamedChild(OP_IDX));
    VerbSafe:= False;
    if (not Op.IsNull) and (Op.NodeType = 'literalString') then
    begin
      Verb:= LowerCase(UnquoteLiteral(LeftmostLiteralText(Op)));
      for V in SAFE_VERBS do
        if Verb = V then begin VerbSafe:= True;
        Break; end;
    end;
    { 2.5 FPFIX25-1: a nil verb is the file type's DEFAULT verb -- what 'open' asks for -- so it is as plain as
      the literal; `ShellExecute(0, nil, PChar(SaveDialog.FileName), nil, nil, SW_SHOW)` opens the saved document. }
    if (not Op.IsNull) and SameText(Trim(NodeStr(Op)), 'nil') then VerbSafe:= True;
    if not VerbSafe then Exit(True);

    { 3. lpParameters. nil or a literal carries nothing the caller controls;
         anything else IS a runtime-built command line. }
    Prm    := UnwrapCast(AArgs.NamedChild(PARAM_IDX));
    HasArgs:= (not Prm.IsNull)
              and (Prm.NodeType <> 'literalString')
              and (not SameText(Trim(NodeStr(Prm)), 'nil'));
    if HasArgs then Exit(True);
  end;

  { 1.65 FP165: the operands of N's + chain, left to right (parentheses seen through). }
  procedure PlusOperands(const N: TTSNode; AList: TList<TTSNode>);
  var
    Op: TTSNode;
  begin
    if N.IsNull then Exit;
    Op:= N.ChildByField('operator');
    if (N.NodeType = 'exprParens') and (N.NamedChildCount = 1) then PlusOperands(N.NamedChild(0), AList)
    else if (N.NodeType = 'exprBinary') and (not Op.IsNull) and (Op.NodeType = 'kAdd') then
    begin
      PlusOperands(N.ChildByField('lhs'), AList);
      PlusOperands(N.ChildByField('rhs'), AList);
    end
    else AList.Add(N);
  end;

  { 1.65 FP165: True when the CreateProcess command line A0 -- or its ONE assignment in AProc, the
    refusal above one that ArgIsFixedSchemeUri applies -- is `'"' + <program> + '"..' + ..`. Windows
    takes a quoted first token verbatim as the program, so the arguments cannot choose it: the same
    trust as that program in lpApplicationName, which this rule accepts (uOcrProcessRunner.pas:102). }
  function PinsQuotedProgram(const A0, AProc: TTSNode): Boolean;
  const
    COpenQuote  = 0; { '"'                                }
    CProgram    = 1; { the runtime program path            }
    CCloseQuote = 2; { '" ' -- the literal that closes it  }
  var
    A, Rhs: TTSNode;
    Cnt   : Integer;
    Ops   : TList<TTSNode>;

    function IsLit(AIdx: Integer; const AWant: string): Boolean;
    begin
      Result:= (Ops[AIdx].NodeType = 'literalString') and (Copy(UnquoteLiteral(NodeStr(Ops[AIdx])), 1, Length(AWant)) = AWant);
    end;

  begin
    Result:= False;
    A:= UnwrapCast(A0);
    if (not A.IsNull) and (A.NodeType = 'identifier') and (not AProc.IsNull) then
    begin
      AsgnCount.Clear;
      AsgnRhs  .Clear;
      CollectAssignments(AProc);
      if AsgnCount.TryGetValue(LowerCase(NodeStr(A)), Cnt) and (Cnt = 1)
         and AsgnRhs.TryGetValue(LowerCase(NodeStr(A)), Rhs) then A:= Rhs;
    end;
    Ops:= TList<TTSNode>.Create;
    try
      PlusOperands(A, Ops);
      if Ops.Count <= CCloseQuote then Exit;
      var Pinned: Boolean:= IsLit(COpenQuote, '"') and (UnquoteLiteral(NodeStr(Ops[COpenQuote])) = '"');
      Result:= Pinned and (Ops[CProgram].NodeType <> 'literalString') and IsLit(CCloseQuote, '"');
    finally
      Ops.Free;
    end;
  end;

  { True when the routine part N declares AName as a local variable: no parameter, no variable of an outer scope. }
  function DeclaresLocal(const N: TTSNode; const AName: string): Boolean;
  begin
    var Declares: Boolean:= MatchStr(N.NodeType, ['declVar', 'varDef', 'varAssignDef']);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      var C: TTSNode:= N.NamedChild(I);
      if Declares and (C.NodeType = 'identifier') and SameText(NodeStr(C), AName) then Exit(True);
      if not MatchStr(C.NodeType, ['defProc', 'lambda']) and DeclaresLocal(C, AName) then Exit(True);
    end;
    Result:= False;
  end;

  { True when a call that starts before AUse gets AName itself and may change it: Insert(AUser, Cmd, 9), Build(Cmd), @Cmd.
    A cast, Length and UniqueString leave the text as it is. }
  function MayChangeByCall(const N: TTSNode; const AName: string; AUse: Cardinal): Boolean;
  begin
    if N.StartByte >= AUse then Exit(False);
    if (N.NodeType = 'identifier') and SameText(NodeStr(N), AName) then
    begin
      var Up: TTSNode:= N.Parent;
      if Up.NodeType = 'exprUnary' then Exit(Up.ChildByField('operator').NodeType = 'kAt');
      Exit((Up.NodeType = 'exprArgs')
        and not MatchText(NodeStr(Up.Parent.ChildByField('entity')), ['PChar', 'PWideChar', 'PAnsiChar', 'Pointer', 'UniqueString', 'Length']));
    end;
    Result:= False;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if MayChangeByCall(N.NamedChild(I), AName, AUse) then Exit(True);
  end;

  { PREC28-B: True when the command line is a local variable whose ONE assignment is a string literal: nothing of it is
    built at run time. CreateProcessW wants a writable buffer, so a literal has to go through such a variable.
    2.9: a parameter with a default for '' comes from the caller, and Insert(AUser, Cmd, 9) builds the line too. }
  function IsFixedLine(const A0, AProc: TTSNode): Boolean;
  var
    Cnt: Integer;
    Rhs: TTSNode;
  begin
    var A: TTSNode:= UnwrapCast(A0);
    if A.IsNull or AProc.IsNull or (A.NodeType <> 'identifier') then Exit(False);
    AsgnCount.Clear;
    AsgnRhs  .Clear;
    CollectAssignments(AProc);
    Result:= AsgnCount.TryGetValue(LowerCase(NodeStr(A)), Cnt) and (Cnt = 1)
      and AsgnRhs.TryGetValue(LowerCase(NodeStr(A)), Rhs) and (Rhs.NodeType = 'literalString')
      and DeclaresLocal(AProc, NodeStr(A)) and not MayChangeByCall(AProc.ChildByField('body'), NodeStr(A), A.StartByte);
  end;

  function CmdArgIndex(const ACallee: string; out AIdx: Integer): Boolean;
  begin
    Result:= True;
    AIdx  := -1;
    if SameText(ACallee, 'WinExec') then AIdx:= 0
    else if SameText(ACallee, 'ShellExecute') then AIdx:= 2
    else if SameText(ACallee, 'CreateProcess') then AIdx:= 1
    else Result:= False;
  end;

  procedure Visit(const N: TTSNode; const AProc: TTSNode);
  var
    I, Idx      : Integer ;
    Flag, Interp: Boolean ;
    Ent, Args, A: TTSNode ;
    P           : TTSPoint;
    F           : TLintFinding;
    Cur         : TTSNode ;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    { Innermost enclosing routine wins, so a nested procedure reasons about its
      OWN locals rather than the outer routine's. }
    Cur:= AProc;
    if N.NodeType = 'defProc' then Cur:= N;
    if N.NodeType = 'exprCall' then
    begin
      Ent:= N.ChildByField('entity');
      if (not Ent.IsNull) and (Ent.NodeType = 'identifier') and CmdArgIndex(NodeStr(Ent), Idx) then
      begin
        Args:= N.ChildByField('args');
        if (not Args.IsNull) and (Args.NamedChildCount > Idx) then
        begin
          A:= Args.NamedChild(Idx);
          Interp:= False;

          if SameText(NodeStr(Ent), 'ShellExecute') then
          begin
            { SHELLEXECUTE IS JUDGED ON WHETHER A COMMAND LINE CAN EXIST,
              NOT ON WHETHER lpFile IS A LITERAL. Owner ruling 2026-08-27.

              The old test -- "lpFile is not a string literal" -- fired `error`
              on `ShellExecute(h, 'open', PChar(SomeFolder), nil, nil, ...)`,
              which is how every Delphi program opens a folder in Explorer. With
              lpParameters nil and a plain literal verb there is NO COMMAND LINE:
              lpFile is one opaque path, nothing tokenises it, and CWE-78 cannot
              occur. It is now SILENT.

              WHAT THIS GIVES UP, stated plainly rather than discovered later.
              DLTester DLT.T4ds4.ShellexecFixedScheme previously required
              three of these to fire -- a bare runtime path, a `file://` + data
              URI, and a variable reassigned after a safe value -- on the
              reasoning that a runtime path can still CHOOSE THE PROGRAM
              (CWE-73/427). That reasoning is sound and is NOT refuted here; the
              owner has ruled that the noise costs more than the signal, since
              there is no AST difference between a config folder and an
              attacker's path, and the rule fired on every benign open. Those
              three cases were rewritten to expect silence, with this note.

              WHAT STILL FIRES, and why each one is a real command line:
                * runtime-built lpParameters -- that IS a command line;
                * a verb that is not a plain literal open/explore/edit/print/
                  find -- `runas` elevates, and a variable verb is unknowable;
                * lpFile naming an INTERPRETER -- `cmd.exe /c ` + data hides the
                  arguments inside lpFile itself, so nil lpParameters proves
                  nothing. This is the case the old rule MISSED entirely,
                  because it only looked at whether lpFile was a literal. }
            Flag:= ShellExecuteIsInjectable(Args, Cur, Interp);
          end
          else if SameText(NodeStr(Ent), 'CreateProcess') then
          begin
            { CREATEPROCESS IS JUDGED ON WHETHER A SHELL IS INTERPRETING THE
              LINE, NOT ON WHETHER lpCommandLine IS A LITERAL. Reported by
              DataCopy 2026-08-31, and their diagnosis was right.

              The old test -- "argument 1 is not a string literal" -- ignored
              argument 0 (lpApplicationName) entirely, which made the rule
              UNSATISFIABLE for any caller that passes an argument. Their note
              put it exactly: the advice was "validate or use a fixed literal",
              and a fixed literal is not available to anything that takes a
              path. An `error` nobody can act on is the combination most likely
              to teach people to ignore errors, which is the opposite of what
              this severity is for.

              THE SECURITY-RELEVANT AXIS IS THE SHELL.
                * lpApplicationName NON-NIL: the executable is named directly
                  and lpCommandLine is argument data. Nothing tokenises a
                  program out of it -- this is ordinary argument passing that
                  every process launcher must do. SILENT.
                * lpApplicationName NIL: Windows parses the program out of
                  lpCommandLine, so a runtime-built line chooses the program.
                  Still reported.
              And the sharper case, which the old test could not distinguish at
              all: a line beginning `cmd.exe /c` (or another interpreter) IS a
              command line by construction, so it gets the stronger interpreter
              message rather than the generic one.

              WHAT THIS DELIBERATELY KEEPS FIRING ON: the reporting project's own
              code, `'cmd.exe /c ' + ACommandLine`, with a nil lpApplicationName.
              They asked for a rewrite they could actually perform, not for the
              finding to disappear -- and passing the resolved exe in
              lpApplicationName now clears it, while routing through cmd.exe
              does not. }
            var AppName: TTSNode:= Args.NamedChild(0);
            var HasApp : Boolean := (not AppName.IsNull)
                                    and (not SameText(Trim(NodeStr(AppName)), 'nil'));
            { NamesAnInterpreter is reused rather than reimplemented: it already
              unwraps casts, sees through ONE local assignment -- which is
              exactly the `LCmd := 'cmd.exe /c ' + X; CreateProcess(nil,
              PChar(LCmd), ...)` shape reported -- and compares the first token
              only, so a line's arguments cannot be mistaken for its program. }
            Interp:= (not HasApp) and NamesAnInterpreter(A, Cur);
            Flag  := (not HasApp)
                     and (A.NodeType <> 'literalString')
                     and (not IsFixedLine(A, Cur))
                     and (not ArgIsFixedSchemeUri(A, Cur))
                     and (not PinsQuotedProgram(A, Cur));
          end
          else
            { WinExec takes a whole COMMAND LINE and has no application-name
              slot at all, so a non-literal there is injection by construction.
              Unchanged. }
            Flag:= (A.NodeType <> 'literalString') and (not IsFixedLine(A, Cur)) and (not ArgIsFixedSchemeUri(A, Cur));

          if Flag then
          begin
            P:= Ent.StartPoint;
            F:= Default(TLintFinding);
            F.RuleId  := 'unsafe-shellexecute';
            F.Severity:= 'error';
            if Interp and SameText(NodeStr(Ent), 'CreateProcess') then
              F.Message := 'CreateProcess routes this through a command interpreter with a nil lpApplicationName -- whatever follows the shell is a command line, so this is command injection (CWE-78). Pass the executable in lpApplicationName and drop the shell.'
            else if Interp then
              F.Message := Format('%s launches a command interpreter -- whatever follows it is a command line, so this is command injection (CWE-78). Launch the target program directly instead.', [NodeStr(Ent)])
            else if SameText(NodeStr(Ent), 'CreateProcess') then
              { NOT "use a fixed literal": with lpApplicationName nil, Windows
                parses the program out of lpCommandLine, so the actionable fix
                is to name the executable -- which a caller taking a path can
                actually do, and a fixed literal is not. }
              F.Message := 'CreateProcess is called with lpApplicationName nil, so Windows parses the program name out of a runtime-built lpCommandLine (CWE-78). Pass the resolved executable path in lpApplicationName; the arguments may stay dynamic.'
            else if SameText(NodeStr(Ent), 'ShellExecute') then
              F.Message := 'ShellExecute builds a command line at runtime -- a non-literal lpParameters, or a verb that is not a plain literal open/explore/edit/print/find (CWE-78). Pass fixed arguments, or use a plain open with no parameters.'
            else
              F.Message := Format('%s called with a non-literal command argument -- a runtime-built command path is an injection risk (CWE-78). Validate or use a fixed literal.', [NodeStr(Ent)]);
            F.FilePath:= AFile;
            F.StartLine:= Integer(P.Row   ) + 1;
            F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
            F.EndLine:= F.StartLine;
            F.EndCol := F.StartCol + 1;
            Findings.Add(F);
          end;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I), Cur);
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings := TList<TLintFinding>.Create;
  AsgnCount:= TDictionary<string, Integer>.Create;
  AsgnRhs  := TDictionary<string, TTSNode>.Create;
  try
    { The maps are (re)built per ShellExecute site from its enclosing routine --
      see ArgIsFixedSchemeUri -- so nothing is collected up front. }
    Visit(PF.Tree.RootNode, Default(TTSNode));
    Result:= Findings.ToArray;
  finally
    AsgnRhs  .Free;
    AsgnCount.Free;
    Findings .Free;
  end;
end; // function

class function TAstChecker.CheckPathTraversal(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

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

  function PathArgIndex(const N: TTSNode; out AIdx: Integer): Boolean;
  var
    Ent, R: TTSNode;
    Nm    : string ;
  begin
    Result:= False;
    AIdx  := -1;
    Ent:= N.ChildByField('entity');
    if Ent.IsNull then Exit;
    if Ent.NodeType = 'identifier' then
    begin
      Nm:= NodeStr(Ent);
      if SameText(Nm, 'AssignFile') then begin AIdx:= 1;
      Exit(True); end;
      if SameText(Nm, 'FileOpen') or SameText(Nm, 'CreateFile') then begin AIdx:= 0;
      Exit(True); end;
    end
    else if Ent.NodeType = 'exprDot' then
    begin
      R:= Ent.ChildByField('rhs');
      if (not R.IsNull) and (R.NodeType = 'identifier') and SameText(NodeStr(R), 'Open') then begin AIdx:= 0;
      Exit(True); end;
    end;
  end;

  { 2.5 FPFIX25-1: the concatenation is SQL text, not a path: its leftmost operand is a string literal
    that starts with an SQL statement verb and a blank (`Q.Open('SELECT * FROM ' + T)`, FireDAC / dataset Open).
    2.5 SQLINJNEG25: a folder named like a verb (`'Update\' + FileName`) is a path. }
  function IsSqlText(const AConcat: TTSNode): Boolean;
  begin
    var Lhs: TTSNode:= AConcat;
    while (not Lhs.IsNull) and (Lhs.NodeType = 'exprBinary') do Lhs:= Lhs.ChildByField('lhs');
    Result:= (not Lhs.IsNull) and (Lhs.NodeType = 'literalString')
      and TRegEx.IsMatch(NodeStr(Lhs), '^''\s*(SELECT|WITH|INSERT|UPDATE|DELETE|MERGE|EXECUTE|EXEC)(\s|''$)', [roIgnoreCase]);
  end;

  { 2.12: only a part behind the first one can leave the folder: a literal, a number, a date and the result of ExtractFileName
    cannot, and the first part is the folder itself (ExtractFilePath(ParamStr(0)) + 'result.txt'). }
  function CanLeaveFolder(const AConcat: TTSNode; AIsFirst: Boolean): Boolean;
  const
    HARMLESS = '^(?:(?:ExtractFileName|ExtractFileExt|IntToStr|IntToHex|FormatDateTime|TPath\.(?:GetFileName|GetExtension)\w*)\s*\(.*\)|PathDelim|TPath\.DirectorySeparatorChar)$';
  begin
    if AConcat.IsNull then Exit(False);
    if AConcat.NodeType = 'exprBinary' then
      Exit(CanLeaveFolder(AConcat.ChildByField('lhs'), AIsFirst) or CanLeaveFolder(AConcat.ChildByField('rhs'), False));
    Result:= not AIsFirst and not AConcat.NodeType.StartsWith('literal') and not TRegEx.IsMatch(NodeStr(AConcat), HARMLESS, [roIgnoreCase, roSingleLine]);
  end;

  procedure Visit(const N: TTSNode);
  var
    I, Idx     : Integer ;
    Args, A, Op: TTSNode ;
    P          : TTSPoint;
    F          : TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if (N.NodeType = 'exprCall') and PathArgIndex(N, Idx) then
    begin
      Args:= N.ChildByField('args');
      if (not Args.IsNull) and (Args.NamedChildCount > Idx) then
      begin
        A:= Args.NamedChild(Idx);
        if A.NodeType = 'exprBinary' then
        begin
          Op:= A.ChildByField('operator');
          if (not Op.IsNull) and (Op.NodeType = 'kAdd') and not IsSqlText(A) and CanLeaveFolder(A, True) then
          begin
            P:= A.StartPoint;
            F:= Default(TLintFinding);
            F.RuleId  := 'path-traversal';
            F.Severity:= 'warning';
            F.Message := 'Concatenated file path -- a user-controlled segment can escape the intended directory (path traversal, CWE-22). Validate or canonicalize the path.';
            F.FilePath:= AFile;
            F.StartLine:= Integer(P.Row   ) + 1;
            F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
            F.EndLine:= F.StartLine;
            F.EndCol := F.StartCol + 1;
            Findings.Add(F);
          end;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

{ 2.5 FPFIX25-1: the unit is a test unit -- a line opens with the DUnitX fixture attribute, or a uses
  entry names the DUnitX or DUnit test framework unit (followed by ',' or ';'). Its fake paths
  ('C:\stub\a.pas', 'Z:\NonExistentShare') and its temp-file cleanup are test scaffolding, not machine-bound
  production code. Text test on the source, so it holds without an index; anchored so prose that merely
  mentions the framework does not count. }
function SourceIsTestUnit(const ASrc: TBytes): Boolean;
begin
  var Txt: string:= TEncoding.UTF8.GetString(ASrc);
  Result:= TRegEx.IsMatch(Txt, '(?m)^\s*\[\s*TestFixture\b|\bDUnitX\.TestFramework\s*[,;]|(?:^|\buses\b|,)\s*TestFramework\s*[,;]',
    [roIgnoreCase, roMultiLine]);
end;

class function TAstChecker.CheckHardcodedPath(const AFile: string; const AStore: ISymbolStore): TArray<TLintFinding>;
{ ---------------------------------------------------------------------------
  A HARDCODED PATH PORTION THAT ACTUALLY REACHES A FILESYSTEM SINK.
  Owner specification + staged design: docs\INBOX-b7-path-literal-reverse-taint-plan.md
  (2026-08-31). This is STAGE 1 -- intra-routine, store-free.

  IT REPLACES rules\hardcoded-absolute-path.scm, which was one predicate --
  "a string literal starting with a drive letter, ANYWHERE":

      ((literalString) @warn (#match? @warn "^'[A-Za-z]:"))

  73 findings on DataCopy, 55% of their whole report, and the failures were all
  literals that touch no filesystem: an argument to a domain helper, a `Pos`
  search needle, an IniFile DEFAULT VALUE -- that last one advising the author
  to do exactly what the line already does.

  THE OWNER'S SPEC, in his words:
    * "if we see any specific hardcoded part of location - doesn't have to be a
      complete address we put this message";
    * "The pure file name and extension can be hardcoded, but the path to it
      not. Be it partial or complete path.";
    * "BUT if it is computed and not from string const, but from some
      environment, like form field or INI file, then it is OK.";
    * "propagate back say up to 4 steps ... if none of them is a text const we
      consider it not hard coded".

  SO THE SHAPE IS SINK-ANCHORED, NOT LITERAL-ANCHORED. Anchor on a real file /
  directory / table operation, take the operand that names the file, walk
  BACKWARDS up to MAX_DEPTH steps through single-assignment locals, `+`
  concatenations and path combinators, and classify the leaves. A string
  literal carrying a path PORTION is the finding; config, UI, parameter, field
  or function result is fine. This composes two precedents that already live in
  this unit: CheckPathTraversal's mini sink table (PathArgIndex) driving
  CheckShellExec's routine-scoped assignment resolution (CollectAssignments).

  IT ALSO FIXES A FALSE NEGATIVE. Being drive-letter anchored, the old pattern
  could not see `'subdir\report.csv'` or UNC `'\\server\share\x'` at all.
  IsPathPortion below is separator-based, not drive-based, so "partial path"
  from the spec is a first-class case rather than an afterthought.

  SILENCE IS THE SAFE DIRECTION -- AND THAT IS INVERTED FROM CheckShellExec.
  There, a name assigned more than once makes the checker REFUSE TO REASON and
  keep reporting, because it is a security rule where a false negative costs
  more than a false positive (see the note at ArgIsFixedSchemeUri). Here the
  cost runs the other way: this rule over-reports today, so every case the walk
  cannot settle -- assigned zero times or more than once, depth exceeded, a
  call this checker does not model -- is CLEAN and SILENT. That is precisely
  the owner's "if none of them is a text const we consider it not hard coded".

  THE SINK TABLE IS THE MAINTENANCE COST, AND ITS OMISSION COST IS STATED
  HONESTLY: a sink MISSING from SinkOf is a FALSE NEGATIVE NOBODY NOTICES --
  the rule simply says nothing, and silence looks like health. So when a real
  sink turns up, add it HERE, in the plan doc, and as a fixture line for its
  FAMILY in DLTester DLT.T4cs3.HardcodedPathSink, in the same change.

  NOT DONE HERE, DELIBERATELY: following the operand into a callee body (the
  owner's "2 lines back we see ABC(Filename, XYZ) then we need to examine ABC")
  is Stage 2 of the plan -- one interprocedural hop, store-backed. Stage 1
  classifies those CLEAN.
  --------------------------------------------------------------------------- }
const
  { The owner's number: "propagate back say up to 4 steps". }
  MAX_DEPTH = 4;
  { STAGE 2 cap: callee follows per FILE. Each one re-parses the callee's unit,
    and lint-all clears TAstParseCache between files, so these parses are not
    amortised across the corpus. Raise it with measurements in hand, not before. }
  MAX_CALLEE_FOLLOWS = 8;
var
  Src      : TBytes                              ;
  PF       : TParsedFile                         ;
  Findings : TList<TLintFinding>                 ;
  AsgnNodes: TObjectDictionary<string, TList<TTSNode>>;
  Seen     : TDictionary<string, Boolean>        ;
  { Start byte of the sink call currently being reasoned about. An assignment
    that occurs AFTER the sink cannot reach it, so the walk needs the position;
    it is a field rather than a parameter because Classify recurses through
    several shapes and every one of them would have to thread it through. }
  SinkByte : Cardinal                            ;
  { STAGE 2 bounds. The callee follow re-parses the callee's UNIT, and lint-all
    clears TAstParseCache between files, so those parses are NOT amortised across
    the corpus. Both bounds are the ones the plan fixed in advance: a per-file
    memo keyed callee#target, and a hard cap on follows per file. Raising the cap
    is a decision to take with measurements in hand, not a default. }
  FollowMemo : TDictionary<string, Boolean>      ;
  FollowCount: Integer                           ;
  { RULING 2 (owner, 2026-09-02): a path literal reaching NO sink is reported at
    `info` rather than staying silent. This rule is SINK-ANCHORED, so such a
    literal is never visited on the reasoning path at all -- it has to be
    collected separately during the same walk and emitted afterwards, once Seen
    holds every position the sink-anchored tiers already claimed.

    THE COST WAS STATED BEFORE THE DECISION AND IS NOT A SURPRISE: this
    re-admits the literals B7 was built to remove (~73 on DataCopy), one
    severity lower. It is bounded by IsPathPortion still requiring a drive
    letter or a UNC lead, so a relative portion stays silent (ruling (a)). }
  Orphans    : TList<TTSNode>                    ;

  { The source text of a node, read from an EXPLICIT buffer. Stage 2 reads nodes
    from a CALLEE's file, whose bytes are not in Src -- and the range check below
    returns '' for an out-of-range node rather than failing, so a wrong buffer is
    a SILENT wrong answer. Hence a parameter rather than a capture. }
  function SrcStr(const N: TTSNode; const ASrc: TBytes): string;
  var
    S: Integer;
    E: Integer;
    L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(ASrc)) then Exit;
    Result:= TEncoding.UTF8.GetString(ASrc, S, L);
  end;

  { The file under lint. One line, so the two spellings cannot drift apart. }
  function NodeStr(const N: TTSNode): string;
  begin
    Result:= SrcStr(N, Src);
  end;

  { NodeStr returns the RAW SOURCE of a literal, quotes and all -- the trap
    CheckShellExec hit and documented (every comparison silently failed). }
  function UnquoteLiteral(const ALit: string): string;
  begin
    Result:= Trim(ALit);
    if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
      Result:= Copy(Result, 2, Length(Result) - 2);
  end;

  { PChar(X) / PWideChar(X) / PAnsiChar(X) -> X; anything else unchanged.
    Same shape as CheckShellExec's UnwrapCast -- a WinAPI sink almost always
    wears one of these. }
  function UnwrapCast(const A: TTSNode): TTSNode;
  var
    E, Args: TTSNode;
    Nm     : string ;
  begin
    Result:= A;
    if A.IsNull or (A.NodeType <> 'exprCall') then Exit;
    E:= A.ChildByField('entity');
    if E.IsNull or (E.NodeType <> 'identifier') then Exit;
    Nm:= NodeStr(E);
    if not (SameText(Nm, 'PChar') or SameText(Nm, 'PWideChar') or SameText(Nm, 'PAnsiChar')) then Exit;
    Args:= A.ChildByField('args');
    if Args.IsNull or (Args.NamedChildCount <> 1) then Exit;
    Result:= Args.NamedChild(0);
  end;

  { EVERY `X := <rhs>` in ASubtree, in source order, keyed by lowercased LHS.
    ALL of them are kept, which is the change of 2026-09-01: the old map counted
    them and the walk REFUSED whenever the count was not exactly 1. See the
    reaching-definitions note at SurvivingAssignments for why counting was the
    wrong question. }
  procedure CollectAssignments(const N: TTSNode);
  var
    I : Integer         ;
    L : TTSNode         ;
    Nm: string          ;
    Lst: TList<TTSNode> ;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'assignment' then
    begin
      L:= N.ChildByField('lhs');
      if (not L.IsNull) and (L.NodeType = 'identifier') then
      begin
        Nm:= LowerCase(NodeStr(L));
        if not AsgnNodes.TryGetValue(Nm, Lst) then
        begin
          Lst:= TList<TTSNode>.Create;
          AsgnNodes.Add(Nm, Lst);
        end;
        Lst.Add(N);
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectAssignments(N.NamedChild(I));
  end;

  { Is this assignment inside a branch -- i.e. can control reach the sink
    WITHOUT it having executed? Walked from the assignment up to the enclosing
    routine; any conditional or loop construct on the way makes it so. }
  function IsConditionalAsgn(const AAsgn, AProc: TTSNode): Boolean;
  var
    P: TTSNode;
  begin
    Result:= False;
    if AAsgn.IsNull then Exit;
    P:= AAsgn.Parent;
    while (not P.IsNull) and (P.StartByte <> AProc.StartByte) do
    begin
      if MatchText(P.NodeType, ['if', 'ifElse', 'case', 'caseCase',
                                'try', 'while', 'repeat', 'for']) then Exit(True);
      P:= P.Parent;
    end;
  end;

  { The scope is the INNERMOST enclosing routine, not the file. File-wide
    counting was tried in CheckShellExec first and is wrong in the direction
    that matters -- `LPath` is assigned once in each of a dozen routines, the
    file-wide count is >1 everywhere, and the reasoning never applies to the
    code it was written for. }
  procedure BuildMap(const AProc: TTSNode);
  begin
    AsgnNodes.Clear;
    if not AProc.IsNull then CollectAssignments(AProc);
  end;

  { REACHING DEFINITIONS, to the owner's ruling of 2026-09-01:

      "Even in case of hardcoded default; if X then <computed> we also should
       issue because the default is a possible outcome."

    So the question is not "how many times was this assigned" -- the old map
    counted, and refused whenever the answer was not 1 -- but "which assignments
    can still be in effect at the sink". That refusal silenced the single
    commonest Delphi spelling of this bug, and the old drive-letter rule DID
    catch it, so leaving it was a regression against the rule this replaced:

      BdsDir := GetEnvironmentVariable('BDS');
      if BdsDir = '' then BdsDir := 'C:\Program Files (x86)\...';   // MISSED
      LibRelease := TPath.Combine(BdsDir, 'lib\' + PlatDir + '\release');

    An assignment SURVIVES to the sink unless a later UNCONDITIONAL assignment
    overwrites it first. Conditional ones never kill, because the branch may not
    be taken -- that is exactly the owner's "the default is a possible outcome",
    and it is why the mirror shape (hardcoded default, then a conditional
    computed overwrite) reports too.

    The one case that stays SILENT is a dead store -- an unconditional overwrite
    makes the earlier value impossible, so it cannot break on any machine:

      LPath := 'C:\out\report.csv';   // can never reach the sink
      LPath := ReadCfg('EdtFrom');
      TFile.WriteAllText(LPath, 'x');

    Ordering is by StartByte rather than by collection order, because the
    collection walk is pre-order over the whole routine and a branch body can be
    visited before a statement that textually follows the branch. }
  function SurvivingAssignments(const AName: string; const ASinkByte: Cardinal;
                                const AProc: TTSNode): TArray<TTSNode>;
  var
    Lst      : TList<TTSNode>;
    Res      : TList<TTSNode>;
    N        : TTSNode       ;
    I, LastU : Integer       ;
  begin
    Result:= nil;
    if not AsgnNodes.TryGetValue(AName, Lst) then Exit;

    Res:= TList<TTSNode>.Create;
    try
      { The last UNCONDITIONAL assignment before the sink kills every earlier
        assignment, conditional or not. }
      LastU:= -1;
      for I:= 0 to Lst.Count - 1 do
      begin
        N:= Lst[I];
        if N.StartByte >= ASinkByte then Continue;
        if (not IsConditionalAsgn(N, AProc)) and ((LastU < 0) or (N.StartByte > Lst[LastU].StartByte)) then LastU:= I;
      end;

      for I:= 0 to Lst.Count - 1 do
      begin
        N:= Lst[I];
        if N.StartByte >= ASinkByte then Continue;
        if (LastU >= 0) and (N.StartByte < Lst[LastU].StartByte) then Continue;
        Res.Add(N);
      end;
      Result:= Res.ToArray;
    finally
      Res.Free;
    end;
  end;

  { THE CLASSIFIER: an ABSOLUTE ROOT is the finding. Nothing else is.
      * PORTION  -- a drive prefix `X:` or a UNC lead `\\`. These are the two
                    ways a literal names a location on ONE machine.
      * CLEAN    -- everything else, INCLUDING a relative path with directory
                    structure ('subdir\data.csv'), a bare 'report.csv', a bare
                    '.tmp' extension, and any non-path-ish string that happens
                    to reach a sink argument (a Format mask fragment, say).

    NARROWED 2026-09-01 ON THE OWNER'S RULING, and this REVERSES the previous
    behaviour for relative paths:

      "a hardcoded relative portion should be allowed. Not a risk. We can also
       flag hard paths with drives included."

    A separator alone used to be enough, which made every relative remainder a
    finding. But the harm this rule exists to prevent is a path that BREAKS ON
    ANOTHER MACHINE, and a relative remainder under a computed base does not:

      TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'rules\builtin.txt')
      TPath.Combine(GetEnvironmentVariable('APPDATA'),   'obsidian\x.json')

    Both are CORRECT code -- computed base plus fixed remainder is the shape you
    WANT -- and the old predicate flagged all four such sites in drag-lint's own
    source. The owner's own suggested fix for the CLI.pas:16844 case is itself
    of that shape, which confirms it.

    The cost is stated rather than hidden: a relative path under a base that is
    ALSO hardcoded is now reported only via the base, and a relative path used
    against a process working directory is no longer reported at all. Both were
    already weak signals, and the corpus showed the false positives dominating.

    ONE GUARD against the obvious over-trigger: a literal containing '://' is a
    URI, not a filesystem path. Fixed-scheme reasoning belongs to
    unsafe-shellexecute (IsFixedSchemeUri), not here. }
  function IsPathPortion(const AText: string): Boolean;
  var
    I: Integer;
  begin
    Result:= False;
    if AText = '' then Exit;
    if AText.Contains('://') then Exit;

    { UNC root, either slash spelling: \\server\share or //server/share.

      A SERVER NAME IS REQUIRED, and that requirement is load-bearing rather
      than cosmetic. Testing only for the leading PAIR classifies '//', '///',
      '\\', '// ---' and '//\s*(TODO|FIXME)\b' as paths -- comment markers and
      regex fragments, of which drag-lint's own comment-parsing code holds
      about thirty. That was unreachable while the rule was purely
      sink-anchored (no comment marker flows into TFile.WriteAllText), so it sat
      here harmlessly until ruling 2's backstop began asking about EVERY
      literal. The backstop did not create this; it made it visible.

      '?' is admitted alongside a name character because Windows spells the
      extended-length family that way -- '\\?\C:\very\long\path' -- and that
      prefix wraps a REAL drive path, so it is machine-bound like any other.

      '.' IS DELIBERATELY NOT ADMITTED (owner ruling 2026-09-02, "named pipes
      are out"). The device namespace '\\.\' -- '\\.\pipe\Micronite\Greeting',
      '\\.\PhysicalDrive0' -- resolves on EVERY machine, so by this rule's own
      harm test ("names one machine's filesystem and will not exist on another")
      it can never be the defect this rule reports. It was the largest group
      left on ORM3 after the two root-test fixes: 6 of 16, all named pipes.

      THE COST IS NAMED HONESTLY: a hardcoded pipe name is still a hardcoded
      resource name, and it is now invisible to this rule. That is accepted
      because this rule is about PORTABILITY BETWEEN MACHINES, and a pipe name
      does not vary between them. If hardcoded pipe names are ever worth
      reporting, they want a rule of their own, not a false positive in this one.

      A SHARE SEPARATOR IS REQUIRED TOO, and the reason it is not simply "the
      first character must be a letter" is '\\192.168.1.10\share': a UNC host
      may be an IP address, and an IP-addressed share is the MOST machine-bound
      path there is -- exactly what this rule exists to catch. So digits stay
      legal in the host, and what separates '\\192.168.1.10\share' from the
      doc-comment marker '//1' is that a real UNC names a SHARE after the host.
      The cost is that a bare '\\server' with no share is no longer a path
      portion; it names a machine, not a location, so that is the right side to
      err on. }
    if (Length(AText) >= 3)
       and CharInSet(AText[1], ['\', '/'])
       and CharInSet(AText[2], ['\', '/'])
       and CharInSet(AText[3], ['A'..'Z', 'a'..'z', '0'..'9', '?']) then
    begin
      for I:= 4 to Length(AText) do
        if CharInSet(AText[I], ['\', '/']) then Exit(True);
      Exit(False);
    end;

    { Drive-letter root: 'C:', 'C:\out\x', 'C:/out/x'.

      A SEPARATOR MUST FOLLOW THE COLON unless the literal ENDS there, and that
      clause is the difference between a path and a TIME FORMAT. 'letter, colon'
      alone also describes `h:nn`, `hh:mm:ss` and `m:ss` -- FormatDateTime
      pictures, of which ORM3-Micronite2027 holds eleven. They were the single
      largest group this rule reported on that corpus (11 of 28) once ruling 2's
      backstop started asking about every literal, and not one of them is a path.

      Same shape as the UNC defect above: a root test loose enough to match
      ordinary text, harmless while the rule was sink-anchored (no time format
      flows into TFile.WriteAllText) and visible the moment it was not.

      'C:' and 'C:\' still qualify -- they are the bare-root case IsCompleteAbsolute
      deliberately reports at info. What is dropped is the DRIVE-RELATIVE form
      'C:Temp' (legal Windows, meaning Temp under C:'s current directory), which
      is not an absolute root and so was never this rule's business. }
    Result:= (Length(AText) >= 2) and (AText[2] = ':')
             and CharInSet(AText[1], ['A'..'Z', 'a'..'z'])
             and ((Length(AText) = 2) or CharInSet(AText[3], ['\', '/']));
  end;

  { A COMPLETE location, not merely a root: a drive plus something under it, or
    a UNC share. 'C:\Temp\log.txt' and '\\server\share' qualify; 'C:' and 'C:\'
    do not -- they name a device, and the thing that breaks on another machine
    is the PLACE. Drives the severity split in Report. }
  { 2.8: a literal that reaches no file operation is judged by its text and its place. The prefix \\?\ of long names with nothing
    behind it, a text that starts with // (XPath, a comment that is written) and a bare drive root (the dummy of SHGetFileInfo)
    name no place; a bare root that is the default of a ReadString is where the program looks when nothing is set. }
  function NamesOwnPlace(const ALiteral: TTSNode): Boolean;
  const
    BARE_ROOT = 3; { C:\ }
  begin
    var Text: string:= UnquoteLiteral(NodeStr(ALiteral));
    if (Length(Text) = BARE_ROOT) and (Text[2] = ':') then
    begin
      var Args: TTSNode:= ALiteral.Parent;
      Exit((Args.NodeType = 'exprArgs') and EndsText('ReadString', Trim(NodeStr(Args.Parent.ChildByField('entity')))));
    end;
    Result:= not (Text.StartsWith('//') or MatchText(Text, ['\\?\', '\\?\UNC\']));
  end;

  { SHGetFileInfo with SHGFI_USEFILEATTRIBUTES reads no file: the path is a dummy that carries an extension. }
  function AsksByExtension(const ALiteral: TTSNode): Boolean;
  begin
    var Args: TTSNode:= ALiteral.Parent;
    Result:= (Args.NodeType = 'exprArgs') and ContainsText(NodeStr(Args), 'SHGFI_USEFILEATTRIBUTES');
  end;

  function IsCompleteAbsolute(const AText: string): Boolean;
  begin
    Result:= False;
    if not IsPathPortion(AText) then Exit;

    { UNC: needs a name after the leading pair. }
    if (Length(AText) >= 2) and CharInSet(AText[1], ['\', '/'])
                            and CharInSet(AText[2], ['\', '/']) then
      Exit(Length(Trim(Copy(AText, 3, MaxInt))) > 0);

    { Drive: needs a separator AND at least one character under it. }
    Result:= (Length(AText) >= 4) and CharInSet(AText[3], ['\', '/'])
             and (Length(Trim(Copy(AText, 4, MaxInt))) > 0);
  end;

  { The path-building helpers whose ARGUMENTS are still the path, so the walk
    passes through them. Every OTHER call is a computed value -- the owner's
    "from some environment" -- and is therefore CLEAN. }
  function IsPathCombinator(const ACall: TTSNode): Boolean;
  var
    Ent, L, R: TTSNode;
  begin
    Result:= False;
    Ent:= ACall.ChildByField('entity');
    if Ent.IsNull then Exit;
    if Ent.NodeType = 'identifier' then
      Exit(MatchText(Trim(NodeStr(Ent)), ['IncludeTrailingPathDelimiter',
                                          'ExcludeTrailingPathDelimiter',
                                          'ExpandFileName', 'ExtractFilePath',
                                          'Format']));
    if Ent.NodeType <> 'exprDot' then Exit;
    L:= Ent.ChildByField('lhs');
    R:= Ent.ChildByField('rhs');
    if L.IsNull or R.IsNull then Exit;
    Result:= SameText(Trim(NodeStr(L)), 'TPath') and SameText(Trim(NodeStr(R)), 'Combine');
  end;

  { THE SINK TABLE (v1). Entry = (callee shape, path-argument index), matched
    the way PathArgIndex and CmdArgIndex already match -- a bare identifier
    callee, or an exprDot whose rhs names the member. AIdx1 is -1 unless the
    sink has a SECOND path operand (a copy/rename target).
    Read the omission-cost note in this routine's header before trimming it. }
  function SinkOf(const ACall: TTSNode; out AIdx0, AIdx1: Integer;  // dl:ok too-many-exit-points@ea5f -- REVIEWED 2026-11-21 SLZ-S04: 15 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
                  out AName: string): Boolean;
  var
    Ent, L, R: TTSNode;
    Nm, Recv : string ;
  begin
    Result:= False;
    AIdx0 := -1;
    AIdx1 := -1;
    AName := '';
    Ent:= ACall.ChildByField('entity');
    if Ent.IsNull then Exit;

    if Ent.NodeType = 'identifier' then
    begin
      Nm   := Trim(NodeStr(Ent));
      AName:= Nm;
      { Classic Pascal / RTL file + directory I/O. }
      if SameText(Nm, 'AssignFile') then begin AIdx0:= 1;
      Exit(True); end;
      { DirectoryExists/MkDir/RmDir/FindFirst added 2026-09-01. DirectoryExists
        is the owner's own stated idiom -- "to figure out if the software is
        running on a test computer or customer, to check for existence of some
        folder. I don't open any files, just check" -- and its absence made
        exactly that shape invisible, which is the silent-false-negative cost
        this table's header warns about. MkDir/RmDir are the direct siblings of
        ChDir, already here; FindFirst's first operand is a path mask. }
      if MatchText(Nm, ['FileOpen', 'FileCreate', 'FileExists', 'DeleteFile',
                        'ForceDirectories', 'CreateDir', 'ChDir', 'RemoveDir',
                        'CreateFile', 'DirectoryExists', 'MkDir', 'RmDir',
                        'FindFirst']) then begin AIdx0:= 0;
                        Exit(True); end;
      if MatchText(Nm, ['RenameFile', 'CopyFile', 'MoveFile']) then
        begin AIdx0:= 0;
        AIdx1:= 1;
        Exit(True); end;
      { ShellExecute is taken here in its PATH role only (lpFile). Injection
        remains unsafe-shellexecute's job -- two rules, two questions. }
      if SameText(Nm, 'ShellExecute') then begin AIdx0:= 2;
      Exit(True); end;
      Exit;
    end;

    if Ent.NodeType <> 'exprDot' then Exit;
    L:= Ent.ChildByField('lhs');
    R:= Ent.ChildByField('rhs');
    if R.IsNull or (R.NodeType <> 'identifier') then Exit;
    Nm  := Trim(NodeStr(R));
    Recv:= '';
    if (not L.IsNull) and (L.NodeType = 'identifier') then Recv:= Trim(NodeStr(L));
    AName:= if Recv = '' then Nm else Recv + '.' + Nm;

    { RECEIVER-BLIND ON PURPOSE: TStringList, TStrings, TPicture, TMemoryStream
      and dataset persistence all spell it the same way and all take a file
      name at argument 0. Requiring a known receiver here would silently drop
      the single most common Delphi file sink there is. }
    if MatchText(Nm, ['LoadFromFile', 'SaveToFile']) then begin AIdx0:= 0;
    Exit(True); end;

    { System.IOUtils. }
    if SameText(Recv, 'TFile') then
    begin
      if MatchText(Nm, ['Copy', 'Move']) then begin AIdx0:= 0;
      AIdx1:= 1;
      Exit(True); end;
      if MatchText(Nm, ['Open', 'OpenRead', 'OpenWrite', 'OpenText', 'Create',
                        'Delete', 'Exists', 'ReadAllText', 'ReadAllLines',
                        'ReadAllBytes', 'WriteAllText', 'WriteAllLines',
                        'WriteAllBytes', 'AppendAllText']) then
        begin AIdx0:= 0;
        Exit(True); end;
      Exit;
    end;
    if SameText(Recv, 'TDirectory') then
    begin
      if MatchText(Nm, ['CreateDirectory', 'Delete', 'Exists', 'GetFiles',
                        'GetDirectories']) then begin AIdx0:= 0;
                        Exit(True); end;
      Exit;
    end;

    { Streams, and config-as-file (an .ini IS a file on disk). }
    if SameText(Nm, 'Create')
       and MatchText(Recv, ['TFileStream', 'TBufferedFileStream',
                            'TIniFile', 'TMemIniFile', 'TRegistryIniFile']) then
      begin AIdx0:= 0;
      Exit(True); end;
  end;

  { The owner's "table opening": a dataset or connection is pointed at a
    location by PROPERTY, not by a call, so the assignment itself is the sink.
    'TableName' is deliberately ABSENT -- a table name is not a path. }
  function IsPathProperty(const ALhs: TTSNode; out AName: string): Boolean;
  var
    R: TTSNode;
  begin
    Result:= False;
    AName := '';
    R:= ALhs.ChildByField('rhs');
    if R.IsNull or (R.NodeType <> 'identifier') then Exit;
    if not MatchText(Trim(NodeStr(R)), ['DatabaseName', 'Directory', 'FileName',
                                        'ConnectionString']) then Exit;
    AName := Trim(NodeStr(ALhs));
    Result:= True;
  end;

  { Reported AT THE LITERAL, not at the sink: that is where the author has to
    type, and it keeps existing dl:ok markers and baselines on the same line
    the old .scm rule used. Deduplicated by position, because one literal can
    be reached from two operands of the same sink. }
  { Reports AT a node in THIS file, while the tier is decided by TEXT supplied by
    the caller. Stage 2 needs the split: the offending literal lives in the
    CALLEE's file and its bytes are not in Src, so `NodeStr(ALit)` would read the
    wrong buffer -- silently, since NodeStr range-checks against Src and returns
    '' rather than failing. The finding still points at the sink operand in the
    file being linted, which is where the reader is. }
  procedure ReportAt(const AAt: TTSNode; const ASink: string; const ALitText: string);
  var
    P  : TTSPoint    ;
    F  : TLintFinding;
    Key: string      ;
  begin
    if Findings.Count >= 200 then Exit;  // dl:ok large-magic-number@d581 -- REVIEWED 2026-11-21 SLZ-S04: literal 200,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    P  := AAt.StartPoint;
    Key:= Format('%d:%d', [Integer(P.Row), Integer(P.Column)]);
    if Seen.ContainsKey(Key) then Exit;
    Seen.Add(Key, True);
    F:= Default(TLintFinding);
    F.RuleId  := 'hardcoded-absolute-path';
    { TWO TIERS, owner ruling 2026-09-01: "issue a stronger message when we see
      any complete path including drive letter". A literal that names a WHOLE
      location -- a drive root plus something under it, or a UNC share -- is the
      one that certainly breaks on another machine, so it is a warning and says
      so. A bare root ('C:', 'C:\') still reports, but at info: it is a drive
      reference, not yet a place. }
    if IsCompleteAbsolute(ALitText) then
    begin
      F.Severity:= 'warning';
      F.Message := Format('COMPLETE hardcoded path reaches %s -- this names one machine''s filesystem and will not exist on another. Take the root from configuration, the environment, or a known-folder API (TPath.GetHomePath / GetDocumentsPath, GetEnvironmentVariable) and keep only the relative remainder in the source.', [ASink]);
    end
    else
      F.Message := Format('Hardcoded path portion reaches %s -- a path baked into the source breaks on other machines and deployments. The file name and extension may be constants; the path to them should come from configuration or be computed at runtime (TPath, known-folder APIs).', [ASink]);
    if F.Severity = '' then F.Severity:= 'info';
    F.FilePath := AFile;
    F.StartLine:= Integer(P.Row   ) + 1;
    F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
    F.EndLine  := F.StartLine;
    F.EndCol   := F.StartCol + 1;
    Findings.Add(F);
  end;

  { Stage 1's call shape: the literal IS the node reported, so its text comes
    from this file's Src. }
  procedure Report(const ALit: TTSNode; const ASink: string);
  begin
    ReportAt(ALit, ASink, UnquoteLiteral(NodeStr(ALit)));
  end;

  { RULING 2 (owner, 2026-09-02): "a path literal reaching NO sink becomes info,
    not silence."

    THE MESSAGE MUST NOT ASSERT A USE. What distinguishes this tier from the
    other two is precisely that there is NO evidence the literal is used as a
    path -- no sink claimed it, and the reason may be a sink we do not model, a
    second interprocedural hop, or the literal being genuinely inert. Wording it
    like the warning tier ("reaches X ... will not exist on another machine")
    would state a fact the checker has not established, which is the failure
    this repo has hit five times in text-scan rules. It reports for REVIEW.

    Runs AFTER the walk: Seen is only complete once the sink-anchored pass has
    claimed its positions, so a literal the warning tier already reported is
    skipped here rather than reported twice. }
  procedure ReportOrphanLiterals;
  var
    I  : Integer     ;
    P  : TTSPoint    ;
    F  : TLintFinding;
    Key: string      ;
    Txt: string      ;
  begin
    { 2.5 FPFIX25-1: a path literal in a test unit that reaches no sink is a fixture value ('C:\stub\a.pas');
      a test literal that DOES reach a sink is still reported by the sink tier. }
    if (Orphans.Count > 0) and SourceIsTestUnit(Src) then Exit;
    for I:= 0 to Orphans.Count - 1 do
    begin
      if Findings.Count >= 200 then Exit;  // dl:ok large-magic-number@d581 -- REVIEWED 2026-11-21 SLZ-S04: literal 200,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
      P  := Orphans[I].StartPoint;
      Key:= Format('%d:%d', [Integer(P.Row), Integer(P.Column)]);
      if Seen.ContainsKey(Key) then Continue;
      Seen.Add(Key, True);
      Txt:= UnquoteLiteral(NodeStr(Orphans[I]));
      { 1.51.1 B15: a bare two-character drive root ('n:', 'i:', 'c:') that reaches
        NO sink is a key prefix or a format fragment (`Exit('n:' + IntToStr(V))`,
        `StartsStr('n:', Def)`), not a location -- five such literals needed dl:ok
        markers in DRagLint.V151.CMP.pas. With no sink evidence and nothing under
        the root there is nothing to review. The same literal reaching a sink
        still reports (sink tier, Report), and 'C:\x' orphans still report here. }
      if Length(Txt) = 2 then Continue;
      F:= Default(TLintFinding);
      F.RuleId   := 'hardcoded-absolute-path';
      F.Severity := 'info';
      F.Message  := Format('Absolute path literal "%s" is not reached by any filesystem operation this checker models, so it is reported for REVIEW rather than as an established defect. If it does name a real location -- a folder probed on a test or customer machine, or a path handed to code not analysed here -- take the root from configuration, the environment, or a known-folder API. If it is inert, retire it or record a dl:ok review saying so.', [Txt]);
      F.FilePath := AFile;
      F.StartLine:= Integer(P.Row   ) + 1;
      F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
      F.EndLine  := F.StartLine;
      F.EndCol   := F.StartCol + 1;
      Findings.Add(F);
    end;
  end;

{ ---------------------------------------------------------------------------
  STAGE 2 -- ONE interprocedural hop. The owner's case, in his words: "Say we
  suspect Filename contains a path. Then 2 lines back we see ABC(Filename, XYZ)
  then we need to examine ABC and XYZ."

  Two shapes, and only these two:
    (a) FN := Foo(...)   -- a first-party FUNCTION RESULT
    (b) Foo(FN, ...)     -- FN at a var/out parameter position

  Everything else stays CLEAN, which is this rule's stated failure direction:
  third-party, no body in the index, cross-file name ambiguity, a nested call
  inside the callee (no second hop), or the cap being reached.

  The callee's literal is NOT reported at its own position. The finding belongs
  at the sink in the file being linted -- that is the line the reader is looking
  at, and the callee may not even be part of this project. Hence ReportAt.
  --------------------------------------------------------------------------- }


  { The implementation `defProc` named AName whose body spans AImplStartLine,
    falling back to the first same-named one. Mirrors FlowChecks.FindCalleeDefProc,
    which is unit-private there; a local twelve-line walk is cheaper than either
    duplicating that unit's exports or taking a dependency on Cfg for
    CfgFindProcs. The node type 'defProc' is read from CfgFindProcs, not guessed
    -- this repo has spelled a grammar node name wrong five times. }
  function FindDefProcNamed(const ARoot: TTSNode; const AName: string;
                            AImplStartLine: Integer; const ASrc: TBytes): TTSNode;
  var
    Fallback: TTSNode;
    Found   : TTSNode;

    procedure Walk(const N: TTSNode);
    var
      I      : Integer;
      Hdr, Nm: TTSNode;
      SR, ER : Integer;
    begin
      if N.IsNull or (not Found.IsNull) then Exit;
      if N.NodeType = 'defProc' then
      begin
        Hdr:= N.ChildByField('header');
        if not Hdr.IsNull then
        begin
          Nm:= Hdr.ChildByField('name');
          if (not Nm.IsNull) and SameText(Trim(SrcStr(Nm, ASrc)), AName) then
          begin
            if Fallback.IsNull then Fallback:= N;
            SR:= Integer(N.StartPoint.Row) + 1;
            ER:= Integer(N.EndPoint  .Row) + 1;
            if InRange(AImplStartLine, SR, ER) then
            begin
              Found:= N;
              Exit;
            end;
          end;
        end;
      end;
      for I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
    end;

  begin
    Fallback:= Default(TTSNode);
    Found   := Default(TTSNode);
    Walk(ARoot);
    Result:= if not Found.IsNull then Found else Fallback;
  end;

  { Resolve a callee name to a single first-party body, exactly as the OwnsOracle
    in FlowChecks does: reject cross-FILE ambiguity (an interface forward-decl
    and its implementation share a file and are not ambiguous), require a body in
    the index, then parse that unit. }
  function CalleeBody(const AName: string; out ADefProc: TTSNode; out ASrc: TBytes): Boolean;
  var
    Syms : TArray<TSymbol>;
    RSym : TSymbol        ;
    CalleeFid: Int64      ;
    Have, Ambig: Boolean  ;
    CPath: string         ;
    CPF  : TParsedFile    ;
  begin
    Result  := False;
    ADefProc:= Default(TTSNode);
    ASrc    := nil;
    if AStore = nil then Exit;
    Syms:= BareInReach(AStore, AStore.FindFileIdByPath(AFile), AStore.FindSymbolsByExactName(AName));
    Have := False;
    Ambig:= False;
    CalleeFid:= -1;
    RSym := Default(TSymbol);
    for var Item in Syms do
      if Item.Kind in [skProcedure, skFunction, skMethod] then
      begin
        if not Have then
        begin
          CalleeFid:= Item.FileId;
          RSym     := Item;
          Have     := True;
        end
        else if Item.FileId <> CalleeFid then Ambig:= True;
        if Item.ImplStartLine > 0 then RSym:= Item; { prefer the bodied one }
      end;
    if (not Have) or Ambig or (RSym.ImplStartLine <= 0) then Exit;
    CPath:= AStore.GetFilePath(RSym.FileId);
    if (CPath = '') or (not TFile.Exists(CPath)) then Exit;
    CPF:= TAstParseCache.Get(CPath);
    if CPF.Tree = nil then Exit;
    ASrc:= CPF.Src;
    ADefProc:= FindDefProcNamed(CPF.Tree.RootNode, AName, RSym.ImplStartLine, CPF.Src);
    Result:= not ADefProc.IsNull;
  end;

  { Does this RHS, read in the CALLEE's buffer, carry a hardcoded path portion?
    A deliberately small classifier: literal, parenthesised, and `+` concatenation
    only. It does NOT chase identifiers and does NOT hop again -- the plan caps
    Stage 2 at one hop, and a nested unknown call inside the callee is CLEAN. }
  function CalleeRhsTaints(const N: TTSNode; const ASrc: TBytes; ADepth: Integer;
                           out ALitText: string): Boolean;
  var
    I : Integer;
    Op: TTSNode;
  begin
    Result  := False;
    ALitText:= '';
    if N.IsNull or (ADepth > MAX_DEPTH) then Exit;
    if N.NodeType = 'literalString' then
    begin
      ALitText:= UnquoteLiteral(SrcStr(N, ASrc));
      Result  := IsPathPortion(ALitText);
    end
    else if N.NodeType = 'exprParens' then
    begin
      for I:= 0 to N.NamedChildCount - 1 do
        if CalleeRhsTaints(N.NamedChild(I), ASrc, ADepth, ALitText) then
        begin
          Result:= True;
          Break;
        end;
    end
    else if N.NodeType = 'exprBinary' then
    begin
      Op:= N.ChildByField('operator');
      { or short-circuits, so a tainted LHS leaves ALitText holding ITS literal
        and the RHS is not walked -- which is what the message should quote. }
      if (not Op.IsNull) and (Op.NodeType = 'kAdd') then
        Result:= CalleeRhsTaints(N.ChildByField('lhs'), ASrc, ADepth + 1, ALitText)
              or CalleeRhsTaints(N.ChildByField('rhs'), ASrc, ADepth + 1, ALitText);
    end;
  end;

  { Walks the callee body for `ATarget := <rhs>` and tests each RHS. ATarget is
    'result' for shape (a) or the formal's name for shape (b). }
  function BodyTaints(const N: TTSNode; const ASrc: TBytes; const ATarget: string;
                      out ALitText: string): Boolean;
  var
    I  : Integer;
    Lhs: TTSNode;
  begin
    Result  := False;
    ALitText:= '';
    if N.IsNull then Exit;
    if N.NodeType = 'assignment' then
    begin
      Lhs:= N.ChildByField('lhs');
      if ((not Lhs.IsNull) and SameText(Trim(SrcStr(Lhs, ASrc)), ATarget)) and (CalleeRhsTaints(N.ChildByField('rhs'), ASrc, 0, ALitText)) then Exit(True);
    end;
    for I:= 0 to N.NamedChildCount - 1 do
      if BodyTaints(N.NamedChild(I), ASrc, ATarget, ALitText) then Exit(True);
  end;

  { The formal name at AArgIdx, and whether it is var/out. A value parameter
    cannot carry anything back to the caller, so shape (b) requires var/out. }
  function FormalAt(const ADefProc: TTSNode; AArgIdx: Integer; const ASrc: TBytes;
                    out AName: string; out AIsVarOut: Boolean): Boolean;
  var
    Hdr, Args, DA, Ch: TTSNode;
    I, J, Idx        : Integer;
    Kind             : string ;
  begin
    Result   := False;
    AName    := '';
    AIsVarOut:= False;
    Hdr:= ADefProc.ChildByField('header');
    if Hdr.IsNull then Exit;
    Args:= Hdr.ChildByField('args');
    if Args.IsNull then Exit;
    Idx:= 0;
    for I:= 0 to Args.NamedChildCount - 1 do
    begin
      DA:= Args.NamedChild(I);
      if DA.NodeType <> 'declArg' then Continue;
      Kind:= '';
      for J:= 0 to DA.NamedChildCount - 1 do
      begin
        Ch:= DA.NamedChild(J);
        if (Ch.NodeType = 'kVar') or (Ch.NodeType = 'kOut') then Kind:= 'varout';
      end;
      for J:= 0 to DA.NamedChildCount - 1 do
      begin
        Ch:= DA.NamedChild(J);
        if Ch.NodeType = 'identifier' then
        begin
          if Idx = AArgIdx then
          begin
            AName    := LowerCase(Trim(SrcStr(Ch, ASrc)));
            AIsVarOut:= Kind = 'varout';
            Exit(AName <> '');
          end;
          Inc(Idx);
        end;
      end;
    end;
  end;

  { The one entry point. AArgIdx < 0 means shape (a) -- follow the function
    RESULT; otherwise shape (b) -- follow that argument position, which must be
    var/out. Memoised and capped. }
  function CalleeTaints(const ACalleeName: string; AArgIdx: Integer;
                        out ALitText: string): Boolean;
  var
    Key    : string  ;
    Cached : Boolean ;
    DefProc: TTSNode ;
    CSrc   : TBytes  ;
    PName  : string  ;
    IsVarOut: Boolean;
  begin
    Result  := False;
    ALitText:= '';
    if (AStore = nil) or (ACalleeName = '') then Exit;
    Key:= LowerCase(ACalleeName) + '#' + IntToStr(AArgIdx);
    if FollowMemo.TryGetValue(Key, Cached) then
    begin
      { The memo stores the VERDICT only. A cached True still has to re-derive the
        literal text for the message, so it re-follows; that is bounded by the
        same cap and keeps the memo a pure yes/no rather than a second cache with
        its own invalidation. }
      if not Cached then Exit(False);
    end
    else
    begin
      if FollowCount >= MAX_CALLEE_FOLLOWS then Exit;
      Inc(FollowCount);
    end;
    PName   := '';
    IsVarOut:= False;
    { One expression, one memo write. Each refusal -- unresolvable callee, no such
      formal, a VALUE parameter that cannot carry anything back to the caller --
      simply leaves Result False. }
    if CalleeBody(ACalleeName, DefProc, CSrc) then
      if AArgIdx < 0 then
        Result:= BodyTaints(DefProc, CSrc, 'result', ALitText)
      else if FormalAt(DefProc, AArgIdx, CSrc, PName, IsVarOut) and IsVarOut then
        Result:= BodyTaints(DefProc, CSrc, PName, ALitText);
    FollowMemo.AddOrSetValue(Key, Result);
  end;

  { STAGE 2 (b) locator: a statement `Foo(AName, ...)` in this routine, starting
    BEFORE the sink, whose callee is a bare identifier. Returns the callee and
    the position AName sits at, so CalleeTaints can check that the formal is
    var/out and see what the callee assigns to it.

    `ABefore` is the same ordering rule SurvivingAssignments applies: a call that
    happens after the sink cannot have filled the operand the sink reads. The
    LAST such call wins -- it is the one whose effect survives to the sink. }
  function VarOutCallFor(const AProc: TTSNode; const AName: string; ABefore: Cardinal;
                         out ACallee: string; out AArgIdx: Integer): Boolean;
  var
    BestByte: Cardinal;
    FoundAny: Boolean ;
    OutCallee: string ;
    OutIdx   : Integer;

    procedure Walk(const N: TTSNode);
    var
      I, J   : Integer;
      Ent, Ar: TTSNode;
    begin
      if N.IsNull then Exit;
      Ent:= N.ChildByField('entity');
      Ar := N.ChildByField('args');
      { One combined guard rather than three nested ones -- the checks are
        independent and nesting them only deepened the routine. }
      if (N.NodeType = 'exprCall') and (N.StartByte < ABefore)
         and (not Ent.IsNull) and (Ent.NodeType = 'identifier') and (not Ar.IsNull) then
        for J:= 0 to Ar.NamedChildCount - 1 do
          if (Ar.NamedChild(J).NodeType = 'identifier')
             and SameText(Trim(NodeStr(Ar.NamedChild(J))), AName)
             and ((not FoundAny) or (N.StartByte > BestByte)) then
          begin
            BestByte := N.StartByte;
            OutCallee:= Trim(NodeStr(Ent));
            OutIdx   := J;
            FoundAny := True;
            Break;
          end;
      for I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
    end;

  begin
    ACallee := '';
    AArgIdx := -1;
    BestByte:= 0;
    FoundAny:= False;
    OutCallee:= '';
    OutIdx   := -1;
    if AProc.IsNull then Exit(False);
    Walk(AProc);
    ACallee:= OutCallee;
    AArgIdx:= OutIdx;
    Result := FoundAny;
  end;

  { THE BACKWARD WALK. ADepth counts steps taken away from the sink operand;
    every branch that is not a literal, a concatenation, a combinator or a
    once-assigned local ends the walk SILENTLY -- see the inversion note in the
    routine header. }
  procedure Classify(const A0: TTSNode; const ADepth: Integer;  // dl:ok too-many-exit-points@d1df -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
                     const AProc: TTSNode; const ASink: string);
  var
    A, Rhs, Args, Op: TTSNode;
    Asgn, Ent       : TTSNode;
    Nm, LitText     : string ;
    I               : Integer;
    VoCallee        : string ;
    VoArgIdx        : Integer;
  begin
    if ADepth > MAX_DEPTH then Exit; { depth exceeded -> CLEAN }
    A:= UnwrapCast(A0);
    if A.IsNull then Exit;

    if A.NodeType = 'literalString' then
    begin
      if IsPathPortion(UnquoteLiteral(NodeStr(A))) then Report(A, ASink);
      Exit;
    end;

    if A.NodeType = 'exprParens' then
    begin
      for I:= 0 to A.NamedChildCount - 1 do Classify(A.NamedChild(I), ADepth, AProc, ASink);
      Exit;
    end;

    { `'C:\out\' + FileName` is the canonical true positive: a portion on
      EITHER side taints the result, so both sides are classified. }
    if A.NodeType = 'exprBinary' then
    begin
      Op:= A.ChildByField('operator');
      if Op.IsNull or (Op.NodeType <> 'kAdd') then Exit;
      Classify(A.ChildByField('lhs'), ADepth + 1, AProc, ASink);
      Classify(A.ChildByField('rhs'), ADepth + 1, AProc, ASink);
      Exit;
    end;

    if A.NodeType = 'exprCall' then
    begin
      if not IsPathCombinator(A) then
      begin
        { STAGE 2 (a): a first-party FUNCTION RESULT. Stage 1 stopped here and
          called it CLEAN; one hop into the callee asks whether its Result is
          assigned a hardcoded path. Restricted to a BARE IDENTIFIER callee: a
          dotted `TFoo.Bar` is a method whose receiver type would have to be
          resolved first, and guessing that is how a rule starts reporting the
          wrong routine's body. }
        Ent:= A.ChildByField('entity');
        if (not Ent.IsNull) and (Ent.NodeType = 'identifier')
           and CalleeTaints(Trim(NodeStr(Ent)), -1, LitText) then
          ReportAt(A, ASink, LitText);
        Exit;
      end;
      Args:= A.ChildByField('args');
      if Args.IsNull then Exit;
      for I:= 0 to Args.NamedChildCount - 1 do
        Classify(Args.NamedChild(I), ADepth + 1, AProc, ASink);
      Exit;
    end;

    { exprDot (form field, record member), indexed expressions, anything else
      the walk does not model -> CLEAN. }
    if A.NodeType <> 'identifier' then Exit;
    if AProc.IsNull then Exit;
    Nm:= LowerCase(NodeStr(A));
    { Not assigned in this routine at all: a parameter, a field, a global, a
      with-alias -- every one of them "from some environment". CLEAN. }
    { EVERY surviving assignment is classified, not just a lone one. A name with
      several live definitions is several possible values at the sink, and any
      one of them being a hardcoded path is the finding. }
    for Asgn in SurvivingAssignments(Nm, SinkByte, AProc) do
    begin
      Rhs:= Asgn.ChildByField('rhs');
      if not Rhs.IsNull then Classify(Rhs, ADepth + 1, AProc, ASink);
    end;

    { STAGE 2 (b): the operand was never ASSIGNED here -- it was filled by a
      first-party routine through a var/out parameter, which is the owner's
      literal example ("2 lines back we see ABC(Filename, XYZ)"). Stage 1 saw no
      assignment and stopped.

      Only when there is no surviving assignment: if the name IS assigned in this
      routine, that assignment is what the sink reads and the walk above has
      already judged it. Following the call as well would report the callee's
      literal for a value the caller then overwrote. }
    if Length(SurvivingAssignments(Nm, SinkByte, AProc)) = 0 then
    begin
      if (VarOutCallFor(AProc, Nm, SinkByte, VoCallee, VoArgIdx)) and (CalleeTaints(VoCallee, VoArgIdx, LitText)) then begin
          ReportAt(A, ASink, LitText);
          Exit;
        end;

      { STAGE 2 (a), and the reason it needs to be HERE rather than only in the
        exprCall branch: Delphi lets a parameterless function be called without
        parentheses, so `FN := DefaultPath;` parses as an ordinary identifier and
        never reaches that branch at all. The first version of this hook lived
        only under exprCall and the function-result case silently did not fire --
        the same paren-less shape that makes `find-callers` under-report
        (docs\INBOX-parenless-call-is-not-a-caller.md), biting twice in one day.

        Reached only when the name has no surviving assignment in this routine,
        so an ordinary local is never sent to the store; and CalleeTaints returns
        False immediately for anything that is not a resolvable first-party
        routine, which a variable name is not. }
      if CalleeTaints(Nm, -1, LitText) then
        ReportAt(A, ASink, LitText);
    end;
  end;

  procedure Visit(const N: TTSNode; const AProc: TTSNode);
  var
    I, I0, I1: Integer;
    Args, Lhs: TTSNode;
    Cur      : TTSNode;
    SinkName : string ;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    { Innermost enclosing routine wins, so a nested procedure reasons about its
      OWN locals rather than the outer routine's (CheckShellExec's Visit). }
    Cur:= AProc;
    if N.NodeType = 'defProc' then Cur:= N;

    { RULING 2 -- candidates are COLLECTED here and REPORTED after the walk.
      Whether a literal reaches a sink is not knowable at the literal: the sink
      may be several statements later, and the sink-anchored pass is what
      populates Seen. Reporting here would race that and duplicate every
      literal the warning tier is about to claim. }
    if (N.NodeType = 'literalString') and (IsPathPortion(UnquoteLiteral(NodeStr(N))))
      and NamesOwnPlace(N) and not AsksByExtension(N) then Orphans.Add(N);

    if N.NodeType = 'exprCall' then
    begin
      if SinkOf(N, I0, I1, SinkName) then
      begin
        Args:= N.ChildByField('args');
        if not Args.IsNull then
        begin
          { Rebuilt per sink site from its enclosing routine -- sinks are rare,
            so nothing is collected up front. }
          BuildMap(Cur);
          SinkByte:= N.StartByte;
          if (I0 >= 0) and (Args.NamedChildCount > I0) then
            Classify(Args.NamedChild(I0), 0, Cur, SinkName);
          if (I1 >= 0) and (Args.NamedChildCount > I1) then
            Classify(Args.NamedChild(I1), 0, Cur, SinkName);
        end;
      end;
    end
    else if N.NodeType = 'assignment' then
    begin
      Lhs:= N.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'exprDot') and IsPathProperty(Lhs, SinkName) then
      begin
        BuildMap(Cur);
        SinkByte:= N.StartByte;
        Classify(N.ChildByField('rhs'), 0, Cur, SinkName);
      end;
    end;

    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I), Cur);
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings := TList<TLintFinding>.Create;
  { OWNS the lists, so a routine's per-name assignment lists are freed on Clear
    at the next sink and again at teardown. }
  AsgnNodes:= TObjectDictionary<string, TList<TTSNode>>.Create([doOwnsValues]);
  Seen     := TDictionary<string, Boolean>.Create;
  { Stage 2 state is per FILE, matching the cap's unit and the parse cache's own
    lifetime -- lint-all clears TAstParseCache between files, so a memo that
    outlived the file would be keyed to parses that no longer exist. }
  FollowMemo := TDictionary<string, Boolean>.Create;
  FollowCount:= 0;
  Orphans    := TList<TTSNode>.Create;
  try
    Visit(PF.Tree.RootNode, Default(TTSNode));
    { RULING 2's backstop tier -- strictly after the walk, see ReportOrphanLiterals. }
    ReportOrphanLiterals;
    Result:= Findings.ToArray;
  finally
    Orphans   .Free;
    FollowMemo.Free;
    Seen      .Free;
    AsgnNodes .Free;
    Findings  .Free;
  end;
end; // function

class function TAstChecker.CheckLoopAtMostOnce(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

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

  { The first executable statement of a loop body, unwrapped from its 'statement'
    node. For a begin..end body (block) the first 'statement' child is taken,
    skipping the kBegin/kEnd keyword tokens. Returns the body itself (which will
    not match) when no statement is found. }
  function FirstStmtInner(const ABody: TTSNode): TTSNode;
  var
    I    : Integer;
    B, C : TTSNode;
    Found: Boolean;
  begin
    Result:= ABody;
    B:= ABody;
    if B.IsNull then Exit;
    if B.NodeType = 'block' then
    begin
      Found:= False;
      for I:= 0 to B.NamedChildCount - 1 do
      begin
        C:= B.NamedChild(I);
        { Skip keyword tokens (kBegin/kEnd). The first real statement is the first
          non-keyword child -- which may be a BARE construct node (case/if/while/for/
          with/try) and NOT a 'statement' wrapper. Searching only for 'statement'
          here skipped a leading 'case' and wrongly landed on a later Exit (FP-4). }
        if (C.NodeType <> '') and (C.NodeType[1] = 'k') then Continue;
        B:= C;
        Found:= True;
        Break;
      end;
      if not Found then Exit;
    end;
    if B.NodeType = 'statement' then
      Result:= if B.NamedChildCount >= 1 then B.NamedChild(0) else B
    else
      Result:= B;
  end;

  function IsAtMostOnceExit(const N: TTSNode): Boolean;
  var
    T: string;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = 'raise' then Exit(True);
    if N.NodeType = 'identifier' then T:= NodeStr(N)
    else if N.NodeType = 'exprCall' then T:= NodeStr(N.ChildByField('entity'))
    else Exit(False);
    Result:= SameText(T, 'Exit') or SameText(T, 'Break');
  end;

  { 2.7: True when a Continue anywhere in N can start another pass (a nested loop's own Continue counts too: the
    check then stays silent on that loop). }
  function HasContinue(const N: TTSNode): Boolean;
  begin
    if (N.NodeType = 'identifier') and SameText(NodeStr(N), 'Continue') then Exit(True);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if HasContinue(N.NamedChild(I)) then Exit(True);
    Result:= False;
  end;

  { 2.7: the Exit / Break / raise that ends the begin..end body of a loop, so that no second pass starts; a null node
    when there is none. Silent on `while True do begin .. Break; end` (a block with early ways out, written on
    purpose) and on a body with a Continue. }
  function LastLeavingStmt(const ALoop, ABody: TTSNode): TTSNode;
  begin
    Result:= Default(TTSNode);
    if ABody.IsNull or (ABody.NodeType <> 'block') or SameText(NodeStr(ALoop.ChildByField('condition')), 'True') then Exit;
    var Last: TTSNode:= Default(TTSNode);
    for var I: Integer:= 0 to ABody.NamedChildCount - 1 do
      if not ABody.NamedChild(I).NodeType.StartsWith('k') and (ABody.NamedChild(I).NodeType <> 'comment') then Last:= ABody.NamedChild(I);
    if not Last.IsNull and (Last.NodeType = 'statement') and (Last.NamedChildCount >= 1) then Last:= Last.NamedChild(0);
    if IsAtMostOnceExit(Last) and not HasContinue(ABody) then Result:= Last;
  end;

  procedure Visit(const N: TTSNode);
  var
    I        : Integer ;
    Body, Fs : TTSNode ;
    P        : TTSPoint;
    F        : TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if (N.NodeType = 'for') or (N.NodeType = 'while') or (N.NodeType = 'repeat') then
    begin
      Body:= N.ChildByField('body');
      Fs:= FirstStmtInner(Body);
      if IsAtMostOnceExit(Fs) then
      begin
        P:= Fs.StartPoint;
        F:= Default(TLintFinding);
        F.RuleId  := 'loop-executes-at-most-once';
        F.Severity:= 'warning';
        F.Message := 'Loop body begins with Exit/Break/raise -- the loop runs at most once. Move the statement before the loop, or fix the loop logic.';
        F.FilePath:= AFile;
        F.StartLine:= Integer(P.Row   ) + 1;
        F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
        F.EndLine:= F.StartLine;
        F.EndCol := F.StartCol + 1;
        Findings.Add(F);
      end
      else
      begin
        Fs:= LastLeavingStmt(N, Body);
        if not Fs.IsNull then
        begin
          P:= Fs.StartPoint;
          F:= Default(TLintFinding);
          F.RuleId  := 'loop-executes-at-most-once';
          F.Severity:= 'warning';
          F.Message := 'Loop body always ends with Exit/Break/raise -- the loop runs at most once. Use an if, or fix the loop logic.';
          F.FilePath:= AFile;
          F.StartLine:= Integer(P.Row) + 1;
          F.StartCol := TAstParseCache.CharCol(AFile, P);
          F.EndLine:= F.StartLine;
          F.EndCol := F.StartCol + 1;
          Findings.Add(F);
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

{ The type Format sees for a literal number: 5 and $FF are integers, 1.5 and 1E3 are not. }
function NumberType(const AText: string): string;
begin
  Result:= if (not AText.StartsWith('$')) and (AText.IndexOfAny(['.', 'e', 'E']) >= 0) then 'Double' else 'Integer';
end;

class function TAstChecker.CheckFormatCall(const AFile: string; const AStore: ISymbolStore): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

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

  function BadSpec(const ALit: string): string; forward;

  { Ordered conversion chars (lowercased) in a Format literal, excluding %% escapes. }
  { Conversion chars (lowercased) in a Format literal, excluding %% escapes. Sets
    AComplex when the format uses an argument index (%N:) or a *-width/precision,
    which consume arguments in ways this simple counter cannot model -- the caller
    then skips the call (better silent than a false positive; field report FP-2/FP-3). }
  function SpecKinds(const ALit: string; out AComplex: Boolean): TArray<Char>;
  var
    M    : TMatch     ;
    Kinds: TList<Char>;
    Body : string     ;
    Conv : string     ;
  begin
    AComplex:= False;
    Body:= ALit;
    if (Length(Body) >= 2) and (Body[1] = '''') then Body:= Copy(Body, 2, Length(Body) - 2);
    Body:= StringReplace(Body, '%%', '', [rfReplaceAll]);
    Body:= TRegEx.Replace(Body, '^([^%]*%)\s*:', '$1'); { %: is index 0: in front of the others it changes nothing }
    if TRegEx.IsMatch(Body, '%\d*\s*:') then AComplex:= True; { %N: argument index; %: is index 0 }
    if BadSpec(ALit) <> '' then AComplex:= True; { what follows a malformed specifier pairs with no known argument }
    Kinds:= TList<Char>.Create;
    try
      for M in TRegEx.Matches(Body, '%[-+ 0#]*(\d+|\*)?(\.(\d+|\*)?)?([a-zA-Z])') do
      begin
        if Pos('*', M.Value) > 0 then AComplex:= True; { *-width or *-precision }  // dl:ok pos-for-contains@0322 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        Conv:= M.Groups[4].Value;
        if Conv <> '' then Kinds.Add(LowerCase(Conv)[1]);
      end;
      Result:= Kinds.ToArray;
    finally
      Kinds.Free;
    end;
  end;

  { 2.3 FMTSPEC23, for SpecKinds only; the rule itself is in DRagLint.V318.FormatCut. The first malformed conversion in a Format literal, or ''. Same literal decoding
    as SpecKinds (outer quotes, %% escapes); grammar %[N:][-][width|*][.prec|.*]type, type one of
    d u e f g n m p s x (any case). A literal built with '' escapes inside or with #nn pieces is
    not decoded here (returns '': better silent than wrong). }
  function BadSpec(const ALit: string): string;
  const
    TYPES = ['d', 'D', 'u', 'U', 'e', 'E', 'f', 'F', 'g', 'G', 'n', 'N', 'm', 'M', 'p', 'P', 's', 'S', 'x', 'X'];
  var
    Body: string ;
    I, J: Integer;
  begin
    Result:= '';
    Body:= ALit;
    if (Length(Body) < 2) or (Body[1] <> '''') or (Body[Length(Body)] <> '''') then Exit;
    Body:= Copy(Body, 2, Length(Body) - 2);
    if StringReplace(Body, '''''', '', [rfReplaceAll]).Contains('''') then Exit;
    Body:= StringReplace(Body, '''''', '''', [rfReplaceAll]);
    I:= 1;
    while I <= Length(Body) do
    begin
      if Body[I] <> '%' then
      begin
        Inc(I);
        Continue;
      end;
      J:= I + 1;
      if (J <= Length(Body)) and (Body[J] = '%') then
      begin
        I:= J + 1;
        Continue;
      end;
      while (J <= Length(Body)) and CharInSet(Body[J], ['0'..'9']) do Inc(J);
      if (J <= Length(Body)) and (Body[J] = ':') then Inc(J) else J:= I + 1; { %N: argument index; %: is index 0 }
      if (J <= Length(Body)) and (Body[J] = '-') then Inc(J);
      if (J <= Length(Body)) and (Body[J] = '*') then Inc(J)
      else while (J <= Length(Body)) and CharInSet(Body[J], ['0'..'9']) do Inc(J);
      if (J <= Length(Body)) and (Body[J] = '.') then
      begin
        Inc(J);
        if (J <= Length(Body)) and (Body[J] = '*') then Inc(J)
        else  { INT23F ruling: '.' with no digits is precision 0 -- Delphi's Format accepts '%.d' }
          while (J <= Length(Body)) and CharInSet(Body[J], ['0'..'9']) do Inc(J);
      end;
      if (J > Length(Body)) or (not CharInSet(Body[J], TYPES)) then Exit(Copy(Body, I, J - I + 1));
      I:= J + 1;
    end;
  end;

  { 2.8: a bare parameter or variable whose declaration in this unit names its type. Silent inside a with, where the
    name can be a member of its target. }
  function DeclaredHere(const AElem: TTSNode; out AType: string): Boolean;
  begin
    AType:= '';
    if AElem.NodeType <> 'identifier' then Exit(False);
    var Up: TTSNode:= AElem.Parent;
    while not Up.IsNull do
    begin
      if Up.NodeType = 'with' then Exit(False);
      Up:= Up.Parent;
    end;
    Result:= DeclaredTypeAt(PF.Tree.RootNode, Src, AElem.StartByte, NodeStr(AElem), AType);
  end;

  procedure Visit(const N: TTSNode);  // dl:ok deep-nesting@e3cf, cognitive-complexity@9e86 -- REVIEWED 2026-12-22 FMTSPEC23: re-measured 69 (max 65) after the nested format-specifier-invalid checker was added; design-level finding (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    I, J, AI                 : Integer ;
    Ent, Args, Fmt, Arr, Elem: TTSNode ;
    Elems                    : TArray<TTSNode>;
    Kinds                    : TArray<Char>;
    P, PE                    : TTSPoint;
    F                        : TLintFinding;
    K                        : Char    ;
    IsNum, BadType           : Boolean ;
    IsComplex                : Boolean ;
    ElemType                 : string  ;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.NodeType = 'exprCall' then
    begin
      Ent:= N.ChildByField('entity');
      if (not Ent.IsNull) and (Ent.NodeType = 'identifier') and SameText(NodeStr(Ent), 'Format') then
      begin
        Args:= N.ChildByField('args');
        if (not Args.IsNull) and (Args.NamedChildCount >= 2) then
        begin
          Fmt:= Args.NamedChild(0);
          Arr:= Args.NamedChild(1);
          if (Fmt.NodeType = 'literalString') and (Arr.NodeType = 'exprBrackets') then
          begin
            { A comment INSIDE the argument array is a named child of
              exprBrackets, so counting NamedChildCount counted it as an
              argument: an array holding one commented-out argument followed by
              one real argument was reported as "1 specifier but 2 arguments"
              against a single-specifier format string. Every 'error'-severity
              finding on the DataCopy corpus was this. Same skip as the
              executable-code walk above: a comment is not an argument. }
            Elems:= nil;
            for AI:= 0 to Arr.NamedChildCount - 1 do
              if Arr.NamedChild(AI).NodeType <> 'comment' then
                Elems:= Elems + [Arr.NamedChild(AI)];
            Kinds:= SpecKinds(NodeStr(Fmt), IsComplex);
            { count check -- skipped for indexed/star formats we cannot count reliably }
            if (not IsComplex) and (Length(Kinds) <> Length(Elems)) then
            begin
              P:= Ent.StartPoint;
              F:= Default(TLintFinding);
              F.RuleId  := 'format-argument-count';
              F.Severity:= 'error';
              F.Message := Format('Format string has %d specifier(s) but %d argument(s) were supplied.', [Length(Kinds), Length(Elems)]);
              F.FilePath:= AFile;
              F.StartLine:= Integer(P.Row   ) + 1;
              F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
              F.EndLine:= F.StartLine;
              F.EndCol := F.StartCol + 1;
              Findings.Add(F);
            end;
            { type check: literals, and names whose type is known -- skipped for complex formats }
            if not IsComplex then
            for J:= 0 to Length(Kinds) - 1 do
            begin
              if J >= Length(Elems) then Break;
              Elem:= Elems[J]; { comment-free, so specifier J lines up with argument J }
              K:= Kinds[J];
              IsNum:= CharInSet(K, ['d', 'u', 'x', 'i', 'f', 'g', 'e', 'n']);
              BadType:= False;
              if Elem.NodeType = 'literalString' then BadType:= IsNum
              else if Elem.NodeType = 'literalNumber' then BadType:= FormatSpecRejects(NumberType(NodeStr(Elem)), K)
              else if TypedTypeOfExpr(AStore, AFile, Elem, ElemType) or DeclaredHere(Elem, ElemType) then BadType:= FormatSpecRejects(ElemType, K); { 2.2 LSPS5 (R11) }
              if BadType then
              begin
                PE:= Elem.StartPoint;
                F:= Default(TLintFinding);
                F.RuleId  := 'format-specifier-type-mismatch';
                F.Severity:= 'error';
                F.Message := Format('Argument %d is incompatible with format specifier "%%%s".', [J + 1, string(K)]);
                F.FilePath:= AFile;
                F.StartLine:= Integer(PE.Row   ) + 1;
                F.StartCol := TAstParseCache.CharCol(AFile, PE); { 1.52 BK-COLS2: character column }
                F.EndLine:= F.StartLine;
                F.EndCol := F.StartCol + 1;
                Findings.Add(F);
              end;
            end;
          end;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckSwallowedExcept(const AFile: string): TArray<TLintFinding>;
var
  ServiceHint: Boolean;  { v156 RF-2: the file is a service or console unit; adds the log-file hint to the message }
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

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

  { The nearest enclosing 'defProc' ancestor of N (its own routine), or a null
    node if N is not inside one. Used to look up Result / var / out parameter
    names for the "assignment is handling" check below. }
  function EnclosingDefProc(const N: TTSNode): TTSNode;
  begin
    Result:= N.Parent;
    while (not Result.IsNull) and (Result.NodeType <> 'defProc') do
      Result:= Result.Parent;
  end;

  { Populates AHandled (case-insensitive) with the names an assignment INSIDE
    an except handler may target to count as "handling" the exception rather
    than swallowing it: the routine's own Result (only when it actually has a
    return type -- a procedure has no Result, so a coincidental local named
    "Result" does not count), and any 'var'/'out' parameter (the standard
    Delphi TryXxx idiom converts a caught exception into a status the caller
    is required to inspect via one of these). Value/const parameters and
    plain locals are deliberately excluded HERE -- an assignment to a local
    that nothing outside the routine can observe does not communicate the
    failure by itself. A local the routine READS after the try is accepted
    separately (ReadAfterTry, 1.20.6 Task 4). }
  procedure CollectHandlingAssignTargets(const ADefProc: TTSNode; AHandled: TStrings);
  var
    Hdr, RetType, Args, DA, Modi, NameId: TTSNode;
    I, J: Integer;
    IsVarOrOut: Boolean;
  begin
    if ADefProc.IsNull then Exit;
    Hdr:= ADefProc.ChildByField('header');
    if Hdr.IsNull then Exit;
    RetType:= Hdr.ChildByField('type');
    if not RetType.IsNull then
    begin
      AHandled.Add('result');
      { 2.18: ReadInteger := Default in the function ReadInteger is the older way to write Result }
      AHandled.Add(LowerCase(TRegEx.Replace(NodeStr(Hdr.ChildByField('name')), '^.*\.|\s', '')));
    end;
    Args:= Hdr.ChildByField('args');
    if Args.IsNull then Exit;
    for I:= 0 to Args.NamedChildCount - 1 do
    begin
      DA:= Args.NamedChild(I);
      if DA.NodeType <> 'declArg' then Continue;
      IsVarOrOut:= False;
      for J:= 0 to DA.ChildCount - 1 do
      begin
        Modi:= DA.Child(J);
        if (Modi.NodeType = 'kVar') or (Modi.NodeType = 'kOut') then IsVarOrOut:= True;
      end;
      if not IsVarOrOut then Continue;
      for J:= 0 to DA.NamedChildCount - 1 do
      begin
        NameId:= DA.NamedChild(J);
        if NameId.NodeType = 'identifier' then AHandled.Add(LowerCase(Trim(NodeStr(NameId))));
      end;
    end;
  end;

  { True if the subtree contains a raise, an identifier/call whose text names a
    handler (HandleException/ShowException) or a logging/reporting routine, or
    an assignment to one of AHandled (the routine's Result / var / out
    parameters -- see CollectHandlingAssignTargets). That last case is the
    standard Delphi TryXxx shape: 'except Result:= False; end' converts the
    exception into a status the caller is required to check, so it is not
    silent even though it neither raises nor logs. An assignment to any other
    (plain local) name does NOT count here -- on its own that is still the
    case this rule exists to catch; Visit accepts it only when ReadAfterTry
    finds the routine reading that local after the try. }
  { True when the already-lowercased node text is a call to `exit` WITH an
    argument -- `exit(False)`, `exit (X)`. A bare `exit;` answers False: it
    returns without saying anything, which is the swallow this rule is for. }
  function StartsWithExitCall(const AText: string): Boolean;
  var S: string; I: Integer;
  begin
    Result:= False;
    S:= TrimLeft(AText);
    if Copy(S, 1, 4) <> 'exit' then Exit;
    I:= 5;
    while (I <= Length(S)) and (S[I] = ' ') do Inc(I);
    Result:= (I <= Length(S)) and (S[I] = '(');
  end;

  { True when the call N is FreeAndNil whose single argument is a bare identifier listed in
    AHandled (the routine's Result or a var/out parameter). }
  function IsFreeAndNilOf(const N: TTSNode; const AHandled: TStrings): Boolean;
  var
    Ent, Args: TTSNode;
  begin
    Result:= False;
    Ent:= N.ChildByField('entity');
    if Ent.IsNull or (not SameText(Trim(NodeStr(Ent)), 'FreeAndNil')) then Exit;
    Args:= N.ChildByField('args');
    if Args.IsNull or (Args.NamedChildCount <> 1) or (Args.NamedChild(0).NodeType <> 'identifier') then Exit;
    Result:= AHandled.IndexOf(LowerCase(Trim(NodeStr(Args.NamedChild(0))))) >= 0;
  end;

  { 2.18: True when the call N is a routine of the RTL that writes its first argument, and that is one of AHandled. }
  function WritesHandled(const N: TTSNode; const AHandled: TStrings): Boolean;
  const
    WRITERS: array[0..7] of string = ('Inc', 'Dec', 'VarClear', 'Finalize', 'SetLength', 'FillChar', 'Include', 'Exclude');
  begin
    var Args: TTSNode:= N.ChildByField('args');
    Result:= MatchText(Trim(NodeStr(N.ChildByField('entity'))), WRITERS) and (not Args.IsNull) and (Args.NamedChildCount > 0)
      and (Args.NamedChild(0).NodeType = 'identifier') and (AHandled.IndexOf(LowerCase(Trim(NodeStr(Args.NamedChild(0))))) >= 0);
  end;

  { 2.9: the word N names a routine that runs here: Error(SText), Self.RaiseLoadError. A variable of that name
    (RaisedCount := 1, Error := True) tells nobody anything. AUse receives the whole call. }
  function RunsHere(const N: TTSNode; out AUse: TTSNode): Boolean;
  begin
    AUse:= N;
    while (AUse.Parent.NodeType = 'exprDot') and (AUse.Parent.ChildByField('rhs') = AUse) do AUse:= AUse.Parent;
    if (AUse.Parent.NodeType = 'exprCall') and (AUse.Parent.ChildByField('entity') = AUse) then
    begin
      AUse:= AUse.Parent;
      Exit(True);
    end;
    var Up: TTSNode:= AUse.Parent;
    Result:= not Up.NodeType.StartsWith('expr') and (Up.NodeType <> 'assignment') and not (Up.ChildByField('condition') = AUse);  // dl:ok nonminimal-bool@dbe0 -- TTSNode declares = but no <>
  end;

  { The declaration of the type AName in this file, or a null node. }
  function TypeDeclOf(const N: TTSNode; const AName: string): TTSNode;
  begin
    if (N.NodeType = 'declType') and SameText(TRegEx.Replace(NodeStr(N.ChildByField('name')), '<.*|\s', ''), AName)
      and not TRegEx.IsMatch(NodeStr(N), '=\s*class\s*;?\s*$', [roIgnoreCase]) then Exit(N); { TParser = class; only announces it }
    Result:= Default(TTSNode);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if Result.IsNull and (N.NamedChild(I).NodeType <> 'defProc') then Result:= TypeDeclOf(N.NamedChild(I), AName);
  end;

  { 2.8 PREC28-B: True when a property at or below N reads the field AField: `property Error: string read FError`. }
  function PropertyReads(const N: TTSNode; const AField: string): Boolean;
  begin
    if N.NodeType = 'declProp' then Exit(SameText(Trim(NodeStr(N.ChildByField('getter'))), AField));
    Result:= False;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if PropertyReads(N.NamedChild(I), AField) then Exit(True);
  end;

  { 2.8 PREC28-B: FError := E.Message where a property hands FError out: the owner of the object reads what went wrong.
    A field without such a property says nothing to anybody outside (ruling R22).
    2.9: the property belongs to the class of the method or to an ancestor in this file; another class has its own FError. }
  function KeptForProperty(const AAssignment, ALhs: TTSNode): Boolean;
  begin
    Result:= False;
    if ALhs.IsNull or (ALhs.NodeType <> 'identifier')
      or not TRegEx.IsMatch(NodeStr(AAssignment.ChildByField('rhs')), '\.\s*Message\b', [roIgnoreCase]) then Exit;
    var Proc: TTSNode:= EnclosingDefProc(AAssignment);
    while (not Proc.IsNull) and (not Proc.Parent.IsNull) and not EnclosingDefProc(Proc).IsNull do Proc:= EnclosingDefProc(Proc);
    if Proc.IsNull then Exit;
    var Path: TArray<string>:= TRegEx.Replace(NodeStr(Proc.ChildByField('header').ChildByField('name')), '<[^.]*>|\s', '').Split(['.']);
    if Length(Path) <= 1 then Exit;
    var Owner: string:= Path[High(Path) - 1];
    var Seen: string:= '|';
    while (Owner <> '') and not Seen.Contains('|' + Owner + '|') do
    begin
      Seen:= Seen + Owner + '|';  // dl:ok concat-in-loop@60eb -- the ancestors of one class, one to three names
      var Decl: TTSNode:= TypeDeclOf(PF.Tree.RootNode, Owner);
      if Decl.IsNull then Exit;
      if PropertyReads(Decl, Trim(NodeStr(ALhs))) then Exit(True);
      Owner:= TRegEx.Replace(NodeStr(Decl), '^[^=]*=\s*class\b\s*(?:abstract|sealed)?\s*(?:\(\s*(?:\w+\.)*(\w+))?.*$', '$1', [roIgnoreCase, roSingleLine]);  // dl:ok regex-created-in-loop@9df6 -- the ancestors of one class, one to three passes
    end;
  end;

  function HandlesException(const N: TTSNode; const AHandled: TStrings): Boolean;  // dl:ok too-many-exit-points@e4da -- INT29: now too-many-exit-points 18, more branches of the same kind, the reason stands SLZ-S04: 10 Exit statements; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain) DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
  const
    NAMES_AN_ERROR = '^((?!get|clear|reset|is(?!sue)|has|find|count|ignore|suppress|hide|skip|no(?!t)|free|init)\w*error\w+|(ssl|x509|\w+_)\w*err)$';
  var
    I  : Integer;
    T  : string ;
    Lhs: TTSNode;
    Use: TTSNode;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if N.NodeType = 'raise' then Exit(True);
    if N.NodeType = 'assignment' then
    begin
      Lhs:= N.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier')
         and (AHandled.IndexOf(LowerCase(Trim(NodeStr(Lhs)))) >= 0) then Exit(True);
      { v(2026-08-13b): writing the exception's own text THROUGH another object --
        `FResult.Text := '[Format error] ' + E.ClassName + ': ' + E.Message` puts
        it in a VCL memo on screen -- is reporting, and Task 9c's own test says
        why: the question is whether anything outside this routine can observe
        it. A member access reaches an object that outlives the routine, so it
        can. A bare local cannot, which is why this is keyed on exprDot and the
        LocalOnly/LocalOnlyFromException cases still fire.

        Deliberately narrower than "any exprDot LHS": the RHS must carry the
        exception. Assigning an unrelated value to a field is not reporting, and
        blanket-accepting a field write would gut the rule. }
      if (not Lhs.IsNull) and (Lhs.NodeType = 'exprDot') then
      begin
        T:= LowerCase(NodeStr(N));
        if (T.Contains('.message')) or (T.Contains('.classname')) then Exit(True);
      end;
      { 2.9: error := E.ClassName + E.Message keeps what went wrong under a name that says so; Error := True does not }
      if (not Lhs.IsNull) and SameText(Trim(NodeStr(Lhs)), 'Error')
        and TRegEx.IsMatch(NodeStr(N.ChildByField('rhs')), '\.\s*(Message|ClassName)\b', [roIgnoreCase]) then Exit(True);
      { 2.8 PREC28-B: Caption := SInvalidImage: the user reads it on the form. 2.9: a plain literal may be any text ('Ready to go'),
        so it must say that something went wrong ('not a number') }
      if (not Lhs.IsNull) and TRegEx.IsMatch(Trim(NodeStr(Lhs)), '^([\w.]+\.)?(Caption|SimpleText)$', [roIgnoreCase])
        and ((N.ChildByField('rhs').NodeType <> 'literalString')
          or TRegEx.IsMatch(NodeStr(N.ChildByField('rhs')), '^''(?=.*\s).*\b(not|no|cannot|unable|fail\w*|errors?|invalid|wrong|missing|denied)\b', [roIgnoreCase])) then Exit(True);
      if KeptForProperty(N, Lhs) then Exit(True);
    end;
    if (N.NodeType = 'identifier') or (N.NodeType = 'exprCall') or (N.NodeType = 'exprDot') then
    begin
      T:= LowerCase(NodeStr(N));
      if (T.Contains('handleexception')) or (T.Contains('showexception'))
         or (T.Contains('log')) or (T.Contains('report')) or (T.Contains('capture')) then Exit(True);
      { v(2026-08-10): a CONSOLE diagnostic is reporting, same as calling a
        routine with 'log' in its name. This rule already accepted log*/report*,
        but drag-lint is a CLI: its actual logging idiom is
        `Writeln(ErrOutput, ...)`, which contains neither substring -- so the
        rule reported "silently swallowed" on except bodies that visibly print
        the error. Two of twelve sampled findings were exactly that.

        Matched on 'writeln' rather than 'write' deliberately: bare 'write'
        appears in ordinary calls (WriteSymbol, TFile.WriteAllText, Rewrite),
        and accepting those would turn a real swallow into a false negative --
        the direction that costs more for this rule. }
      if (T.Contains('writeln')) or (T.Contains('outputdebugstring'))
         or (T.Contains('showmessage')) then Exit(True);
      { 2.8 PREC28-B: Exception.RaiseOuterException(ENew.Create(..)) IS a raise -- the RTL way to raise with the
        caught exception as the inner one; AcquireExceptionObject hands the caught one to somebody else. }
      if (T.Contains('raiseouterexception')) or (T.Contains('throwouterexception')) then Exit(True);
      { 2.9: a statement of its own drops the exception object it took over, so nobody has it }
      if (T = 'acquireexceptionobject') and (N.NodeType = 'identifier') then
      begin
        RunsHere(N, Use);
        if Use.Parent.NodeType.StartsWith('expr') or (Use.Parent.NodeType = 'assignment') then Exit(True);
      end;
      { 2.8 PREC28-B: RaiseStError(..), RaiseLastOSError, HandleError, the VCL idiom Error(SText): the name says what happens }
      if (N.NodeType = 'identifier') and TRegEx.IsMatch(T, '^(raise(?!d$)\w+|handle\w*error|error)$') and RunsHere(N, Use) then Exit(True);
      { 2.11: SendError(..), InternalError(..), the text of GetExceptMessage, a dialog of the program (PumpDlg(..)), and the
        Check(..) / Fail(..) of a test, which expects the exception. GetLastError and ClearError tell nobody. }
      if (N.NodeType = 'identifier') and TRegEx.IsMatch(T, '^((?!get|clear|reset)\w*error|check(true|false|equals)?|fail|\w+dlg)$')
        and RunsHere(N, Use) then Exit(True);
      { 2.18: the word error in the middle of the name, with something to say: SendErrorNotification(Id, Text), ErrorExpected(SNumber),
        DatabaseErrorFmt(..), and the error queue of a C library, SSLerr(Func, Reason). Without an argument (ErrorsFound) nothing is told. }
      if (N.NodeType = 'identifier') and TRegEx.IsMatch(T, NAMES_AN_ERROR) and RunsHere(N, Use) and (Use.NodeType = 'exprCall') then
      begin
        var Args: TTSNode:= Use.ChildByField('args');
        if (not Args.IsNull) and (Args.NamedChildCount > 0) then Exit(True);
      end;
      if (N.NodeType = 'identifier') and (T = 'getexceptmessage') then Exit(True);
      { 2.8 PREC28-B: a message routine of the project: ShowErrorMessage(..), ShowErr.., Dlg.ShowMessageBox(..). }
      if (N.NodeType = 'identifier') and T.StartsWith('show') and (T.Contains('error') or T.Contains('message')) and RunsHere(N, Use) then Exit(True);
      { v(2026-08-13): a MODAL DIALOG carrying the exception is reporting, and it
        is the loudest form of it -- the user cannot miss it. The rule already
        accepted ShowMessage but not MessageDlg/MessageBox, which are the VCL and
        Win32 idioms for the same act. Measured on YADFOT: two of three sampled
        findings were `except on E: Exception do MessageDlg('YADFOT: format
        failed.' + E.ClassName + ': ' + E.Message, mtError, [mbOK], 0)` --
        reported as "silently swallowed" while putting the class AND message on
        screen. }
      if (T.Contains('messagedlg')) or (T.Contains('messagebox')) then Exit(True);
      { v(2026-08-13b): stop guessing the SINK's name and look at what is being
        passed instead. The three amendments above (log/report, then writeln,
        then messagedlg/messagebox) are the same patch three times: each new
        codebase reports through a routine whose name nobody had listed yet.
        YADF's idiom is `DoIniStatus('  (save failed: ' + E.Message + ')')` --
        a UI status line carrying the message, matching none of the substrings,
        reported as "silently swallowed" on six handlers that visibly show the
        error.

        A sink can be called anything, but an exception cannot be reported
        without TOUCHING it. So: a CALL whose text carries the exception's own
        message or class name is reporting it, whoever it calls.

        Restricted to exprCall on purpose -- that is what keeps Task 9c's line
        intact. `FLocal := E.Message` is an ASSIGNMENT, not a call, and stays
        flagged exactly as tests/lint/try-except-swallowed.pas's LocalOnly case
        requires: handing the text to a local nothing outside the routine can
        observe still communicates nothing, while handing it to a callee, by
        definition, hands it somewhere else. }
      if (N.NodeType = 'exprCall')
         and ((T.Contains('.message')) or (T.Contains('.classname'))) then Exit(True);
      { v(2026-08-13c): `exit(X)` IS "assign Result, then return" -- the very
        TryXxx conversion Task 9c already accepts, written the other way round.
        The check above it looks for an `assignment` NODE, so the most common
        Delphi spelling of that idiom read as a silent swallow:

            except
              exit(False);          <- reported "silently swallowed"
            end;

        Measured on DataCopy: 3 of the 5 findings that survived every other
        clause were exactly this (uFileUtils.pas 1099, 1669, 1699), one of them
        returning a documented safe default. `exit` WITH an argument is legal
        only in a function, so accepting it cannot loosen the procedure case --
        a bare `exit;` carries no status and is deliberately NOT matched here. }
      if (N.NodeType = 'exprCall') and StartsWithExitCall(T) then Exit(True);
      { 2.1 N10 (FPORM-C, ORM3 GAGEFRM2.PAS:241): `FreeAndNil(Result)` / `FreeAndNil(AOut)` IS
        "free it, then assign nil" -- the caller receives nil, the same status `Result := nil`
        hands it above. Only when the argument is one of AHandled; a field or a plain local
        still fires. }
      if (N.NodeType = 'exprCall') and IsFreeAndNilOf(N, AHandled) then Exit(True);
      { 2.18: Inc(Result), VarClear(Result), SetLength(AOut, 0) write the same status as Result := .. }
      if (N.NodeType = 'exprCall') and WritesHandled(N, AHandled) then Exit(True);
    end;
    for I:= 0 to N.ChildCount - 1 do
      if HandlesException(N.Child(I), AHandled) then Exit(True);
  end;

  { v(1.20.6 Task 4, OWNER RULING): "a handler that assigns a plain LOCAL which
    the SAME routine reads after the try ends is handling the exception, not
    swallowing it. A local that is never read afterwards still fires." The
    helpers below decide "read after the try ends in the same routine" on the
    AST:

      * the routine is the nearest defProc or lambda -- a read inside a NESTED
        routine or an anonymous method does not count (nothing says it runs);
      * a read is an identifier occurrence that is not the LHS of an
        assignment, not a member name after a dot, and not a declaration;
      * a read inside the except part of ANOTHER try does not count -- it runs
        only if a second exception happens -- unless the capturing try sits in
        that same except part (then the read is ordinary code after it). }
  function IsRoutineScope(const N: TTSNode): Boolean;
  begin
    Result:= (N.NodeType = 'defProc') or (N.NodeType = 'lambda');
  end;

  function SameNode(const A, B: TTSNode): Boolean;
  begin
    Result:= (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte) and (A.NodeType = B.NodeType);
  end;

  { Appends (lowercased) every bare identifier assigned anywhere under N, not
    descending into a nested routine or anonymous method. }
  procedure CollectAssignedNames(const N: TTSNode; var ANames: TArray<string>);
  var
    I  : Integer;
    Lhs: TTSNode;
  begin
    if N.IsNull or IsRoutineScope(N) then Exit;
    if N.NodeType = 'assignment' then
    begin
      Lhs:= N.ChildByField('lhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') then
        ANames:= ANames + [LowerCase(Trim(NodeStr(Lhs)))];
    end;
    for I:= 0 to N.ChildCount - 1 do CollectAssignedNames(N.Child(I), ANames);
  end;

  { False for an identifier that only WRITES or NAMES something: the LHS of an
    assignment, the member after a dot, a var declaration. }
  function IsReadOccurrence(const AId: TTSNode): Boolean;
  var
    P, Lhs: TTSNode;
  begin
    P:= AId.Parent;
    if P.IsNull then Exit(True);
    if P.NodeType = 'assignment' then
    begin
      Lhs:= P.ChildByField('lhs');
      if (not Lhs.IsNull) and SameNode(Lhs, AId) then Exit(False);
    end;
    if (P.NodeType = 'exprDot') and (P.ChildCount > 0) and (not SameNode(P.Child(0), AId)) then Exit(False);
    Result:= (P.NodeType <> 'varAssignDef') and (P.NodeType <> 'declVar');
  end;

  { True when AId lies in the except part of a try other than one whose except
    part also holds ATry (see the block comment above). }
  function InOtherHandler(const AId, ATry, AScope: TTSNode): Boolean;
  var
    A, P, K: TTSNode;
    J      : Integer;
  begin
    Result:= False;
    A:= AId;
    P:= A.Parent;
    while (not P.IsNull) and (not SameNode(P, AScope)) do
    begin
      if P.NodeType = 'try' then
        for J:= 0 to P.ChildCount - 1 do
        begin
          K:= P.Child(J);
          if K.NodeType <> 'kExcept' then Continue;
          if (A.StartByte > K.StartByte)
             and not ((ATry.StartByte > K.StartByte) and (ATry.EndByte <= P.EndByte)) then Exit(True);
          Break;
        end;
      A:= P;
      P:= P.Parent;
    end;
  end;

  { Appends (lowercased) the names declared DIRECTLY by declaration node N:
    its own identifier children, not identifiers inside its type. }
  procedure AddDeclaredNames(const N: TTSNode; var ANames: TArray<string>);
  var
    I: Integer;
  begin
    for I:= 0 to N.NamedChildCount - 1 do
      if N.NamedChild(I).NodeType = 'identifier' then
        ANames:= ANames + [LowerCase(Trim(NodeStr(N.NamedChild(I))))];
  end;

  { Appends the routine's VALUE / const parameter names from a declArgs node;
    var/out parameters are CollectHandlingAssignTargets' business. }
  procedure AddValueArgs(const AArgs: TTSNode; var ANames: TArray<string>);
  var
    I, J  : Integer;
    DA    : TTSNode;
    ByRef : Boolean;
  begin
    if AArgs.IsNull then Exit;
    for I:= 0 to AArgs.NamedChildCount - 1 do
    begin
      DA:= AArgs.NamedChild(I);
      if DA.NodeType <> 'declArg' then Continue;
      ByRef:= False;
      for J:= 0 to DA.ChildCount - 1 do
        if (DA.Child(J).NodeType = 'kVar') or (DA.Child(J).NodeType = 'kOut') then ByRef:= True;
      if not ByRef then AddDeclaredNames(DA, ANames);
    end;
  end;

  { Appends the locals the routine N itself declares -- var-section declVar,
    inline varDef / varAssignDef -- not descending into nested routines or
    anonymous methods (their locals are not this routine's). }
  procedure CollectOwnLocals(const N, AScope: TTSNode; var ANames: TArray<string>);
  var
    I: Integer;
  begin
    if N.IsNull then Exit;
    if IsRoutineScope(N) and (not SameNode(N, AScope)) then Exit;
    if (N.NodeType = 'declVar') or (N.NodeType = 'varDef') or (N.NodeType = 'varAssignDef') then
      AddDeclaredNames(N, ANames);
    for I:= 0 to N.ChildCount - 1 do CollectOwnLocals(N.Child(I), AScope, ANames);
  end;

  { v(1.20.6 Task 4, ruling R22): the names that are the routine AScope's OWN
    plain locals -- its declared locals and its value parameters. A field, a
    global, or anything reached through Self is never in this list, so a
    handler that only writes one of those still fires. }
  function RoutineLocals(const AScope: TTSNode): TArray<string>;
  var
    Hdr: TTSNode;
    I  : Integer;
  begin
    Result:= nil;
    CollectOwnLocals(AScope, AScope, Result);
    if AScope.NodeType = 'defProc' then
    begin
      Hdr:= AScope.ChildByField('header');
      if not Hdr.IsNull then AddValueArgs(Hdr.ChildByField('args'), Result);
    end
    else
      for I:= 0 to AScope.NamedChildCount - 1 do
        if AScope.NamedChild(I).NodeType = 'declArgs' then AddValueArgs(AScope.NamedChild(I), Result);
  end;

  { True when the routine AScope reads AName (lowercased) after ATry ends. }
  function ReadAfterTry(const N: TTSNode; const AName: string; const ATry, AScope: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result:= False;
    if N.IsNull or (N.EndByte <= ATry.EndByte) then Exit;
    { 1.68 FP168-MISC ORM3S-16: an ANONYMOUS METHOD after the try that reads the captured local hands the
      value on -- `TThread.Queue(nil, procedure begin Apply(LBuf, LErr) end)` (ORM3 uJobList2.pas:322) -- so
      its read counts, unless the lambda declares its own variable of that name. A nested NAMED routine
      still does not (nothing says it runs). }
    if (N.NodeType = 'lambda') and (not SameNode(N, AScope)) then
    begin
      if IndexStr(AName, RoutineLocals(N)) >= 0 then Exit;
    end
    else if IsRoutineScope(N) and (not SameNode(N, AScope)) then Exit;
    if (N.NodeType = 'identifier') and (N.StartByte >= ATry.EndByte)
       and (LowerCase(Trim(NodeStr(N))) = AName)
       and IsReadOccurrence(N) and (not InOtherHandler(N, ATry, AScope)) then Exit(True);
    for I:= 0 to N.ChildCount - 1 do
      if ReadAfterTry(N.Child(I), AName, ATry, AScope) then Exit(True);
  end;

  { v161 FP-ORM3B: a handler that hands the exception OBJECT to a callee --
    `on E: Exception do CP2Trap('FormCreate', E)` (ORM3 ControlPlan2.pas, 7
    handlers) -- reports it: the callee receives everything `.Message` /
    `.ClassName` would have carried, so this is the existing call-carries-the-
    exception acceptance (v2026-08-13b) without the dot. Only an argument that
    IS the handler's variable counts; a call that does not receive it still
    fires. Storing the text in a field is NOT accepted here: ruling R22 (fix
    round 1, FieldCapture / GlobalCapture in tests\lint\try-except-swallowed.pas)
    keeps that firing. Guard: tests\lint\v161_fporm3b_swallowed.pas. }
  function HandlerVar(const AHandler: TTSNode): string;
  var
    M: TMatch;
  begin
    Result:= '';
    if AHandler.NodeType <> 'exceptionHandler' then Exit;
    M:= TRegEx.Match(NodeStr(AHandler), '^\s*on\s+([A-Za-z_]\w*)\s*:', [roIgnoreCase]);
    if M.Success then Result:= LowerCase(M.Groups[1].Value);
  end;

  { 2.8 PREC28-B: exc := E; FilterException(exc): the other name of the exception object. }
  function SecondName(const AHandler: TTSNode; const AVar: string): string;
  begin
    Result:= '';
    if AVar = '' then Exit;
    var M: TMatch:= TRegEx.Match(NodeStr(AHandler), '\b(\w+)\s*:=\s*' + AVar + '\s*;', [roIgnoreCase]);
    if M.Success then Result:= LowerCase(M.Groups[1].Value);
  end;

  function PassesException(const N: TTSNode; const AVar: string): Boolean;
  var
    I   : Integer;
    Args: TTSNode;
  begin
    Result:= False;
    if N.IsNull or (AVar = '') or IsRoutineScope(N) then Exit;
    if N.NodeType = 'exprCall' then
    begin
      Args:= N.ChildByField('args');
      if not Args.IsNull then
        for I:= 0 to Args.NamedChildCount - 1 do
          if (Args.NamedChild(I).NodeType = 'identifier')
             and (LowerCase(Trim(NodeStr(Args.NamedChild(I)))) = AVar) then Exit(True);
    end;
    for I:= 0 to N.ChildCount - 1 do
      if PassesException(N.Child(I), AVar) then Exit(True);
  end;

  { True when a comment carries HUMAN PROSE rather than a tool-written marker.

    `// dl:ok <rule>@<hash>` and `// drag-lint:ignore <rule>` are written by
    drag-lint itself (or for it), never as an explanation of why an exception is
    dropped. Letting one count as documentation would make the marker
    self-fulfilling: allow the finding, the marker silences the rule, the marker
    is then reported unused, removing it brings the finding back. Excluding them
    here is what keeps `try-except-swallowed` OUT of COMMENT_SENSITIVE -- the
    marker leaves the rule firing, so it suppresses normally and is accounted
    for. A human comment that merely also carries a marker still documents the
    swallow and still counts; the payload check, not Parse(), draws that line. }
  function IsExplanatoryComment(const AComment: TTSNode): Boolean;
  const
    MARKERS: array[0..1] of string = ('dl:ok', 'drag-lint:ignore');
  var
    S: string;
    M: string;
  begin
    S:= Trim(NodeStr(AComment));
    if Copy(S, 1, 2) = '//' then Delete(S, 1, 2)
    else if Copy(S, 1, 2) = '(*' then
    begin
      Delete(S, 1, 2);
      if Copy(S, Length(S) - 1, 2) = '*)' then SetLength(S, Length(S) - 2);
    end
    else if Copy(S, 1, 1) = '{' then
    begin
      Delete(S, 1, 1);
      if Copy(S, Length(S), 1) = '}' then SetLength(S, Length(S) - 1);
    end;
    { A doc-comment's third slash, and the leading $ of a compiler directive,
      are not prose either. A directive is code; it explains nothing. }
    while Copy(S, 1, 1) = '/' do Delete(S, 1, 1);
    if Copy(S, 1, 1) = '$' then Exit(False);
    S:= Trim(S);
    if S = '' then Exit(False);
    for M in MARKERS do
      if SameText(Copy(S, 1, Length(M)), M) then Exit(False);
    Result:= True;
  end;

  { 2.1 N10: True when AHandler is an `on [E:] X do` clause with no statement after `do`. An
    explanatory comment inside it sets ADocumented. }
  function IsEmptyOnHandler(const AHandler: TTSNode; var ADocumented: Boolean): Boolean;
  var
    J     : Integer;
    K     : TTSNode;
    SeenDo: Boolean;
    Doc   : Boolean;
  begin
    Result:= False;
    if AHandler.NodeType <> 'exceptionHandler' then Exit;
    SeenDo:= False;
    Doc   := False;
    for J:= 0 to AHandler.ChildCount - 1 do
    begin
      K:= AHandler.Child(J);
      if K.NodeType = 'comment' then Doc:= Doc or IsExplanatoryComment(K)
      else if K.NodeType = 'kDo' then SeenDo:= True
      else if SeenDo and K.IsNamed then Exit;
    end;
    Result:= SeenDo;
    if Result and Doc then ADocumented:= True;
  end;

  { FPFIX24-1 P1: appends the whitespace-free lower-case text of the left-hand side of every assignment
    under N (any LHS shape: identifier, field, member access), not entering nested routines. }
  procedure CollectAssignLhsTexts(const N: TTSNode; var ATexts: TArray<string>);
  var
    I  : Integer;
    Lhs: TTSNode;
  begin
    if N.IsNull or IsRoutineScope(N) then Exit;
    if N.NodeType = 'assignment' then
    begin
      Lhs:= N.ChildByField('lhs');
      if not Lhs.IsNull then
        ATexts:= ATexts + [StringReplace(LowerCase(Trim(NodeStr(Lhs))), ' ', '', [rfReplaceAll])];
    end;
    for I:= 0 to N.ChildCount - 1 do CollectAssignLhsTexts(N.Child(I), ATexts);
  end;

  { FPFIX24-1 P1: True when AHandler is a bare statement that is a teardown CALL (Close / Free / FreeAndNil /
    Release ...). An assignment is never accepted here, so `Dummy:= False` (a local nobody reads) still fires. }
  function IsCleanupCallHandler(const AHandler: TTSNode): Boolean;
  var
    T: string;
  begin
    { member calls only (`FConn.Close`, `Obj.Free()`): the bare `FreeAndNil(X)` of a field / local stays a swallow
      (DLT.V210n10.SwallowedFp C1 / C4, owner-ruled). Judged on the statement text so it does not depend on
      how the grammar wraps a bare call. }
    T:= Trim(NodeStr(AHandler));
    if T.EndsWith(';') then T:= Trim(Copy(T, 1, Length(T) - 1));
    Result:= TRegEx.IsMatch(T, '^(([A-Za-z_][\w]*(\.[A-Za-z_][\w]*)*\.(Close|Free|Release|Disconnect|Terminate|DisposeOf|Unlock))|((([A-Za-z_][\w]*)(\.[A-Za-z_][\w]*)*\.)?(Cancel|CancelUpdates|Rollback|RollbackRetaining|ReleaseHandle)))(\(\s*\))?$',
      [roIgnoreCase]);
  end;

  { 2.18: the calls under N that are statements of their own and have two or more arguments, as `name|first argument`:
    Stack.SetBool(Row, True) in the try and Stack.SetBool(Row, False) in the handler write the same status. }
  procedure CollectStatusCalls(const N: TTSNode; var ACalls: TArray<string>);
  begin
    if N.IsNull or IsRoutineScope(N) then Exit;
    if (N.NodeType = 'exprCall') and (N.Parent.NodeType = 'statement') then
    begin
      var Args: TTSNode:= N.ChildByField('args');
      if (not Args.IsNull) and (Args.NamedChildCount > 1) and not SameText(Trim(NodeStr(Args.NamedChild(0))), 'nil') then
        ACalls:= ACalls + [LowerCase(Trim(NodeStr(N.ChildByField('entity'))) + '|' + Trim(NodeStr(Args.NamedChild(0))))];
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do CollectStatusCalls(N.NamedChild(I), ACalls);
  end;

  procedure Visit(const N: TTSNode);  // dl:ok cyclomatic-complexity@4fed, cognitive-complexity@42cd -- REVIEWED 2027-01-01: FALSE318C: one walker with a branch for each form of handler, the helpers stand outside; a split is a refactor of its own
  var
    I        : Integer ;
    HasExcept: Boolean ;
    Handled  : Boolean ;
    TryCalls    : TArray<string>;
    HandlerCalls: TArray<string>;
    Documented  : Boolean;
    TryLhs      : TArray<string>;
    HandlerLhs  : TArray<string>;
    CleanupOnly : Boolean;
    CommentsOnly: Boolean;
    C        : TTSNode ;
    ExceptPt : TTSPoint;
    F        : TLintFinding;
    HandledNames: TStringList;
    Captured    : TArray<string>;
    Locals      : TArray<string>;
    Scope       : TTSNode;
    Name        : string;
    HandlerNodes: TArray<TTSNode>;
    H           : TTSNode;
  begin
    if N.IsNull or (Findings.Count >= 100) then Exit;
    if N.NodeType = 'try' then
    begin
      HasExcept:= False;
      Handled  := False;
      Documented  := False;
      CommentsOnly:= True;
      ExceptPt := Default(TTSPoint);
      Captured := nil;
      HandlerNodes:= nil;
      HandledNames:= TStringList.Create;
      try
        HandledNames.CaseSensitive:= False;
        CollectHandlingAssignTargets(EnclosingDefProc(N), HandledNames);
        for I:= 0 to N.ChildCount - 1 do
        begin
          C:= N.Child(I);
          if C.NodeType = 'kExcept' then
          begin
            HasExcept:= True;
            ExceptPt := C.StartPoint;
          end
          else if not HasExcept then
          begin
            CollectAssignLhsTexts(C, TryLhs);
            CollectStatusCalls(C, TryCalls);
          end
          else if HasExcept then
          begin
            { STOP at the closing keyword, do not merely skip it. A `try` node's
              LAST child is an anonymous `;` that sits AFTER kEnd, and the
              s-expression form of the tree does not show it (ToString prints
              named children only). Skipping kEnd and continuing therefore let
              that semicolon through as "a non-comment child of the handler",
              which silently set CommentsOnly to False on EVERY try node in the
              file -- so a documented swallow still fired and the shape looked
              impossible to reproduce. `tools\dumpnode` prints named and
              anonymous children alike, which is what made it visible. }
            if (C.NodeType = 'kEnd') or (C.NodeType = 'kFinally') then Break;
            if (not C.IsNamed) or (Trim(NodeStr(C)) = ';') then Continue; { punctuation is not code, and an empty statement is none }
            if C.NodeType = 'comment' then
            begin
              if IsExplanatoryComment(C) then Documented:= True;
            end
            { 2.1 N10: `on E: X do;` runs no code -- it keeps CommentsOnly, so a documented one
              is the owner-ruled deliberate swallow below (ORM3 uDIContainerConfig.pas:429). }
            { 2.8 PREC28-B: EAbort is the silent exception, on EAbort do; keeps it silent }
            else if TRegEx.IsMatch(NodeStr(C), '^\s*on\s+(\w+\s*:\s*)?(System\.SysUtils\.)?EAbort\s+do\b', [roIgnoreCase]) then Handled:= True  // dl:ok regex-created-in-loop@3d62 -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
            else if not IsEmptyOnHandler(C, Documented) then
            begin
              CommentsOnly:= False;
              if HandlesException(C, HandledNames) then Handled:= True;
              CollectAssignedNames(C, Captured);
              HandlerNodes:= HandlerNodes + [C];
            end;
          end;
        end;
        { FPFIX24-1 P1: (a) a handler that assigns the SAME target the try body assigns is the
          fallback-value idiom (`try D:= StrToDate(S) except D:= Now end`): the target is left usable.
          (b) a handler made only of teardown CALLS (Close / Free ...) cleans up after the failure.
          A handler assigning something the try never assigned (LocalOnly, FieldWriteWithoutException)
          and an empty handler are untouched. }
        if HasExcept and (not Handled) and (Length(HandlerNodes) > 0) then
        begin
          HandlerLhs:= nil;
          HandlerCalls:= nil;
          CleanupOnly:= True;
          for H in HandlerNodes do
          begin
            CollectAssignLhsTexts(H, HandlerLhs);
            CollectStatusCalls(H, HandlerCalls);
            if not IsCleanupCallHandler(H) then CleanupOnly:= False;
          end;
          if CleanupOnly then Handled:= True;
          for Name in HandlerCalls do
            if IndexStr(Name, TryCalls) >= 0 then Handled:= True;
          for Name in HandlerLhs do
            if IndexStr(Name, TryLhs) >= 0 then
            begin
              Handled:= True;
              Break;
            end;
        end;
        { 1.20.6 Task 4: a local the handler captures into, read after the try
          in the same routine, is the exception being acted on. }
        if HasExcept and (not Handled) and (Length(Captured) > 0) then
        begin
          Scope:= N.Parent;
          while (not Scope.IsNull) and (not IsRoutineScope(Scope)) do Scope:= Scope.Parent;
          if not Scope.IsNull then
          begin
            Locals:= RoutineLocals(Scope);
            for Name in Captured do
              if (IndexStr(Name, Locals) >= 0) and ReadAfterTry(Scope, Name, N, Scope) then
              begin
                Handled:= True;
                Break;
              end;
          end;
        end;
        { v161 FP-ORM3B: the exception object handed to a callee (see HandlerVar /
          PassesException above). }
        if HasExcept and (not Handled) then
          for H in HandlerNodes do
            if PassesException(H, HandlerVar(H)) or PassesException(H, SecondName(H, HandlerVar(H))) then
            begin
              Handled:= True;
              Break;
            end;
        if HasExcept and (not Handled) and CommentsOnly then Handled:= HidesNoError(N, Src);
      finally
        HandledNames.Free;
      end;
      { v(2026-08-13, owner ruling): a DOCUMENTED deliberate swallow is accepted.
        The shape is an except body that runs NO code and carries an explanation
        of why dropping the exception is the lesser evil -- the canonical case
        being a destructor running during Spring's GlobalContainer finalization,
        where an escaping exception is far worse than a lost settings write.

        Both halves are required. `CommentsOnly` is what keeps the rule's teeth:
        a handler that DOES run code and merely carries a trailing `// retry
        backoff` still fires, because there the exception vanishes while
        something else happens -- the more dangerous case, not the documented
        one. Only a handler that visibly does nothing, on purpose, in writing,
        is accepted.

        This also lines the rule up with `empty-except`, which stops firing on
        the same shape (its .scm anchors kExcept ADJACENT to kEnd, and a comment
        breaks the adjacency). Before this, a documented empty handler produced
        one finding and not the other, from the same two lines of source. }
      if HasExcept and (not Handled) and (not (Documented and CommentsOnly)) then
      begin
        F:= Default(TLintFinding);
        F.RuleId  := 'try-except-swallowed';
        F.Severity:= 'warning';
        F.Message := 'Exception silently swallowed -- add raise, logging, or Application.HandleException.';
        { 1.68 FP168-MISC ORM3S-16: an EMPTY handler around nothing but best-effort teardown
          (`try RS.Close; except end;` in a finally, a FormDestroy that frees and nils) is the
          cleanup idiom, not lost work: a hint, still visible. A handler that runs code is not this. }
        if CommentsOnly and OnlyCleansUp(N, Src) then
        begin
          F.Severity:= 'hint';
          F.Message := 'Exception swallowed around best-effort cleanup (Close / Free / nil) -- acceptable in teardown; log it if a failed cleanup matters.';
        end;
        if ServiceHint then
          F.Message:= F.Message + ' In a service or console program nobody sees a dialog: write the exception to a log file and an EurekaLog report with the call stack.';
        F.FilePath:= AFile;
        F.StartLine:= Integer(ExceptPt.Row   ) + 1;
        F.StartCol := TAstParseCache.CharCol(AFile, ExceptPt); { 1.52 BK-COLS2: character column }
        F.EndLine:= F.StartLine;
        F.EndCol := F.StartCol + 6;
        Findings.Add(F);
      end;
    end;
    for I:= 0 to N.ChildCount - 1 do Visit(N.Child(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  ServiceHint:= TRegEx.IsMatch(TEncoding.UTF8.GetString(PF.RawSrc), '(?i)\bSvcMgr\b|\bTService\b|\{\$APPTYPE\s+CONSOLE\s*\}');
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckDatasetOpen(const AFile: string; const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore): TArray<TLintFinding>;
var
  Reader         : TExprTypeReader            ;  // 1.45 la: F1 static type of the receiver; nil without a store
  Src            : TBytes                     ;
  PF      : TParsedFile        ;
  Findings       : TList<TLintFinding>        ;
  Opened         : TDictionary<string, TTSPoint>;
  ClosedInFinally: TDictionary<string, Boolean> ;
  PlainActiveTypes: TDictionary<string, Boolean>;  // N-13: types with an Active FIELD
  LocalTypes     : TDictionary<string, string> ;  // this routine's local -> type name
  PreClosed      : TDictionary<string, Boolean>;  // v166 FP166 A1: closed outside a finally before its open
  SecondNames    : TDictionary<string, string>;   // 2.9: 'last=q' -> 'q' for Last := Q between two locals
  Borrowed       : TDictionary<string, string>;   // 2.9 W52: local -> the names of the datasets it was set to; empty = it may own one
  MemberTypes    : TDictionary<string, string> ;  // v166 FP166 A2: field / unit var -> type name, '?' if ambiguous
  RoutineResultType: string;                      // v166 FP166 A2: this routine's return type, '' for a procedure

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

  { X.M or X.M(...) -> AVar=lower(X), AMethod=M. }
  function DotMethod(const N: TTSNode; out AVar, AMethod: string): Boolean;
  var
    Dot, L, R, Ent: TTSNode;
  begin
    Result:= False;
    Dot:= N;
    if N.NodeType = 'exprCall' then
    begin
      Ent:= N.ChildByField('entity');
      if Ent.IsNull or (Ent.NodeType <> 'exprDot') then Exit;
      Dot:= Ent;
    end
    else if N.NodeType <> 'exprDot' then Exit;
    L:= Dot.ChildByField('lhs');
    R:= Dot.ChildByField('rhs');
    if L.IsNull or R.IsNull or (L.NodeType <> 'identifier') or (R.NodeType <> 'identifier') then Exit;
    AVar   := LowerCase(NodeStr(L));
    AMethod:= NodeStr(R);
    Result := True;
  end;

  { X.Active := True (AWantTrue) or X.Active := False. }
  function IsActiveAssign(const N: TTSNode; AWantTrue: Boolean; out AVar: string): Boolean;  // dl:ok too-many-exit-points@1ccc -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    L, R, DL, DR: TTSNode;
  begin
    Result:= False;
    if N.NodeType <> 'assignment' then Exit;
    L:= N.ChildByField('lhs');
    R:= N.ChildByField('rhs');
    if L.IsNull or (L.NodeType <> 'exprDot') then Exit;
    DR:= L.ChildByField('rhs');
    if DR.IsNull or not SameText(NodeStr(DR), 'Active') then Exit;
    DL:= L.ChildByField('lhs');
    if DL.IsNull or (DL.NodeType <> 'identifier') then Exit;
    if AWantTrue and (R.NodeType <> 'kTrue') then Exit;
    if (not AWantTrue) and (R.NodeType <> 'kFalse') then Exit;
    AVar:= LowerCase(NodeStr(DL));
    Result:= True;
  end;

  { DESTROYING a dataset closes it. TDataSet.Destroy calls Close before it frees
    anything, so `try Q.Open ... finally Q.Free end` leaks no cursor and is a
    perfectly ordinary Delphi idiom -- the same one the RTL's own examples use.

    The rule did not model this, and that single omission was 95 of the findings
    on this repo alone (Storage.SQLite.pas:491, 524, 626 among them). Every one
    told the reader to add a Close that the language already guarantees. A rule
    whose advice is redundant is not a lesser bug than one whose advice is
    wrong: it costs the same attention and it teaches the reader to skim.

    Free / Destroy / DisposeOf as a method call, and FreeAndNil(X) as a free
    function, all mean the same thing here. }
  function IsDestroyingCall(const N: TTSNode; out AVar: string): Boolean;
  var
    M   : string ;
    Ent, Args, A0: TTSNode;
  begin
    if DotMethod(N, AVar, M) then
      Exit(SameText(M, 'Free') or SameText(M, 'Destroy') or SameText(M, 'DisposeOf'));
    Result:= False;
    if N.NodeType <> 'exprCall' then Exit;
    Ent:= N.ChildByField('entity');
    if Ent.IsNull or (Ent.NodeType <> 'identifier') or not MatchText(NodeStr(Ent), ['FreeAndNil', 'FDFree', 'FDFreeAndNil']) then Exit;
    Args:= N.ChildByField('args');
    if Args.IsNull or (Args.NamedChildCount < 1) then Exit;
    A0:= Args.NamedChild(0);
    if A0.NodeType = 'identifier' then begin AVar:= LowerCase(NodeStr(A0));
    Result:= True; end;
  end;

  { A dataset open is a bare `X.Open;` / `X.Open();` STATEMENT -- the parser
    wraps one in a `statement` node in every position (block, then/else arm,
    loop body, case arm, try/finally/except body). An `X.Open` whose parent is
    anything else is an OPERAND: `AState.Open[i]` (exprSubscript),
    `Length(AState.Open)` (exprArgs), `if Q.Open then` (condition), a
    `:=` rhs. A record with a dynamic-array field named Open fired eight times
    on drag-lint's own source this way (INBOX 2026-09-17, section 2). }
  function IsWholeStatement(const N: TTSNode): Boolean;
  var
    P: TTSNode;
  begin
    P:= N.Parent;
    Result:= (not P.IsNull) and (P.NodeType = 'statement');
  end;

  { N-13. True when ADeclNode (a declField / declVar) names AName before its
    type -- the identifiers of `A, B: T` all precede the type field. }
  function DeclNames(const ADeclNode: TTSNode; const AName: string): Boolean;
  var
    I, TypeStart: Integer;
    Ty, Ch      : TTSNode;
  begin
    Result:= False;
    Ty:= ADeclNode.ChildByField('type');
    TypeStart:= if Ty.IsNull then MaxInt else Integer(Ty.StartByte);
    for I:= 0 to ADeclNode.NamedChildCount - 1 do
    begin
      Ch:= ADeclNode.NamedChild(I);
      if (Ch.NodeType = 'identifier') and (Integer(Ch.StartByte) < TypeStart) and SameText(NodeStr(Ch), AName) then Exit(True);
    end;
  end;

  function HasActiveField(const N: TTSNode): Boolean;
  var
    I: Integer;
  begin
    Result:= False;
    if N.IsNull then Exit;
    if (N.NodeType = 'declField') and DeclNames(N, 'Active') then Exit(True);
    for I:= 0 to N.NamedChildCount - 1 do
      if HasActiveField(N.NamedChild(I)) then Exit(True);
  end;

  { N-13. A class or record declared in this file with its own FIELD named
    Active is not a TDataSet (whose Active is a property), so X.Active := True
    on a local of that type opens no cursor. Single-file lint has no type
    information, so only types declared in the same file are recognised. }
  procedure CollectPlainActiveTypes(const N: TTSNode);
  var
    I    : Integer;
    NameN: TTSNode;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declType' then
    begin
      NameN:= N.ChildByField('name');
      if not NameN.IsNull and HasActiveField(N.ChildByField('type')) then
        PlainActiveTypes.AddOrSetValue(LowerCase(NodeStr(NameN)), True);
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectPlainActiveTypes(N.NamedChild(I));
  end;

  { Records ADefProc's own local var names -> declared type name (lower case). }
  procedure CollectLocalTypes(const ADefProc: TTSNode);
  var
    I, J, K: Integer;
    Sec, DV, Ty, Ch: TTSNode;
  begin
    for I:= 0 to ADefProc.NamedChildCount - 1 do
    begin
      Sec:= ADefProc.NamedChild(I);
      if Sec.NodeType <> 'declVars' then Continue;
      for J:= 0 to Sec.NamedChildCount - 1 do
      begin
        DV:= Sec.NamedChild(J);
        if DV.NodeType <> 'declVar' then Continue;
        Ty:= DV.ChildByField('type');
        if Ty.IsNull then Continue;
        for K:= 0 to DV.NamedChildCount - 1 do
        begin
          Ch:= DV.NamedChild(K);
          if (Ch.NodeType = 'identifier') and (Ch.StartByte < Ty.StartByte) then
            LocalTypes.AddOrSetValue(LowerCase(NodeStr(Ch)), LowerCase(Trim(NodeStr(Ty))));
        end;
      end;
    end;
  end;

  function IsPlainActiveLocal(const AVar: string): Boolean;
  var
    Ty: string;
  begin
    Result:= LocalTypes.TryGetValue(AVar, Ty) and PlainActiveTypes.ContainsKey(Ty);
  end;

  { v166 FP166 A1. Adds the routine's INLINE locals (`var Q: T;`, `var Q := X;`)
    to LocalTypes, so a dataset declared inline counts as a local exactly as one
    from the var section does. Type '' when the declaration names no type. Does
    not descend into a nested routine (its locals are not this routine's). }
  procedure CollectInlineLocals(const N: TTSNode);
  var
    I, TyStart: Integer;
    Ty, Ch    : TTSNode;
    TyText    : string ;
  begin
    if N.IsNull or (N.NodeType = 'defProc') or (N.NodeType = 'lambda') then Exit;
    if (N.NodeType = 'varDef') or (N.NodeType = 'varAssignDef') then
    begin
      Ty:= N.ChildByField('type');
      TyStart:= if Ty.IsNull then MaxInt else Integer(Ty.StartByte);
      TyText := if Ty.IsNull then '' else LowerCase(Trim(NodeStr(Ty)));
      for I:= 0 to N.NamedChildCount - 1 do
      begin
        Ch:= N.NamedChild(I);
        if Ch.NodeType <> 'identifier' then Continue;
        if Integer(Ch.StartByte) >= TyStart then Break;
        if not LocalTypes.ContainsKey(LowerCase(NodeStr(Ch))) then LocalTypes.Add(LowerCase(NodeStr(Ch)), TyText);
        if N.NodeType = 'varAssignDef' then Break;  { one name; later identifiers are the initialiser }
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectInlineLocals(N.NamedChild(I));
  end;

  { v166 FP166 A2. Records every field and unit-level variable declared in the
    file (outside routine bodies) -> declared type, lower case. A name declared
    twice with different types maps to '?', which no in-memory test accepts. }
  procedure CollectMemberTypes(const N: TTSNode);
  var
    I, TyStart: Integer;
    Ty, Ch    : TTSNode;
    Nm, TyText, Old: string;
  begin
    if N.IsNull or (N.NodeType = 'defProc') then Exit;
    if (N.NodeType = 'declField') or (N.NodeType = 'declVar') then
    begin
      Ty:= N.ChildByField('type');
      if not Ty.IsNull then
      begin
        TyStart:= Integer(Ty.StartByte);
        TyText := LowerCase(Trim(NodeStr(Ty)));
        for I:= 0 to N.NamedChildCount - 1 do
        begin
          Ch:= N.NamedChild(I);
          if (Ch.NodeType <> 'identifier') or (Integer(Ch.StartByte) >= TyStart) then Continue;
          Nm:= LowerCase(NodeStr(Ch));
          if MemberTypes.TryGetValue(Nm, Old) and (Old <> TyText) then MemberTypes[Nm]:= '?'
          else MemberTypes.AddOrSetValue(Nm, TyText);
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectMemberTypes(N.NamedChild(I));
  end;

  { v166 FP166 A2. True for a type name (any case, qualified or not) of an
    IN-MEMORY dataset: it has no server cursor, so an open without a Close in
    a finally leaks nothing the rule's message describes. }
  function IsInMemoryTypeName(const ATypeName: string): Boolean;
  const
    MEM_DATASETS: array[0..5] of string = (
      'tfdmemtable', 'tclientdataset', 'tdxmemdata', 'tkbmmemtable', 'tvirtualtable', 'tjvmemorydata');
  var
    Leaf: string;
    P   : Integer;
  begin
    Leaf:= LowerCase(Trim(ATypeName));
    P:= LastDelimiter('.', Leaf);
    if P > 0 then Leaf:= Copy(Leaf, P + 1, MaxInt);
    Result:= MatchStr(Leaf, MEM_DATASETS) or ContainsStr(Leaf, 'memtable');
  end;

  { v166 FP166 A2. True when the receiver AVar of the open node N is an
    in-memory dataset: by its declaration in this file (local, inline local,
    the routine's Result, a field or unit variable) or, with an index, by the
    static type of the receiver or its ancestry. }
  function IsInMemoryReceiver(const N: TTSNode; const AVar: string): Boolean;
  var
    Ty, Leaf: string;
    Dot, L  : TTSNode;
  begin
    if LocalTypes.TryGetValue(AVar, Ty) then Exit(IsInMemoryTypeName(Ty));
    if (AVar = 'result') and (RoutineResultType <> '') then Exit(IsInMemoryTypeName(RoutineResultType));
    Result:= MemberTypes.TryGetValue(AVar, Ty) and IsInMemoryTypeName(Ty);
    if Result or (Reader = nil) then Exit;
    Dot:= if N.NodeType = 'exprCall' then N.ChildByField('entity') else N;
    L:= if Dot.IsNull then Dot else Dot.ChildByField('lhs');
    if (not L.IsNull) and Reader.TypeLeafOf(L, Leaf) then
      Result:= IsInMemoryTypeName(Leaf) or (Reader.Descends(Leaf, 'TFDMemTable') = tdYes)
        or (Reader.Descends(Leaf, 'TClientDataSet') = tdYes);
  end;

  { 1.45 la (row 10): True only when index fact F1 types the receiver of the X.M node N and the whole
    ancestry of that type is known and has no TDataSet in it (a port, a connection, a report). No
    store, no ref_types table, no row, an unknown or library-only ancestry: False, and the finding
    stands as it always did. }
  function ReceiverKnownNotDataset(const N: TTSNode): Boolean;
  var
    Dot : TTSNode;
    Leaf: string ;
  begin
    Result:= False;
    if Reader = nil then Exit;
    Dot:= N;
    if N.NodeType = 'exprCall' then Dot:= N.ChildByField('entity');
    if Dot.IsNull then Exit;
    var L: TTSNode:= Dot.ChildByField('lhs');
    if L.IsNull or not Reader.TypeLeafOf(L, Leaf) then Exit;
    Result:= Reader.Descends(Leaf, 'TDataSet') = tdNo;
  end;

  { 2.10 R3: the declared type of the local AVar is no dataset: a form, a sheet, an XML document with Open or Active. The
    ancestry has to prove it: a type the index does not know stays reported. }
  function DeclaredNoDataset(const AVar: string): Boolean;
  begin
    var Ty: string;
    if not LocalTypes.TryGetValue(AVar, Ty) or not TRegEx.IsMatch(Ty, '^[\w.]+$') then Exit(False);
    var Leaf: string:= Ty.Substring(Ty.LastIndexOf('.') + 1);
    Result:= (Reader <> nil) and (Reader.Descends(Leaf, 'TDataSet') = tdNo);
  end;

  { 2.10 R3: AName is a function of this file that makes no object: what it returns belongs to somebody else. }
  function IsGetterOfFile(const AName: string): Boolean;
  begin
    var Def: TMatch:= TRegEx.Match(TEncoding.UTF8.GetString(Src), '^function\s+(?:[\w<>,]+\.)*' + TRegEx.Escape(AName) + '\s*:[^;]*;[\s\S]*?^end;', [roIgnoreCase, roMultiLine]);
    Result:= Def.Success and not TRegEx.IsMatch(Def.Value, '\b(?:Create|New|Make|Build|Clone|Copy|Open|Alloc)\w*', [roIgnoreCase]);
  end;

  { 2.5 FPFIX25-1: the opened object is not this routine's to close: (a) the function's own Result -- the
    caller receives the open dataset and owns its Close; (b) a receiver whose type, declared in this file,
    is a connection / database / session (TFDConnection.Open, TIBDatabase.Open): no cursor at all. Works
    without an index; with one, ReceiverKnownNotDataset already covers (b) by ancestry. }
  function ReceiverNotThisRoutinesCursor(const AVar: string): Boolean;
  var
    Ty: string;
  begin
    if (AVar = 'result') and (RoutineResultType <> '') then Exit(True);
    if not LocalTypes.TryGetValue(AVar, Ty) and not MemberTypes.TryGetValue(AVar, Ty) then Exit(False);
    var P: Integer:= LastDelimiter('.', Ty);
    if P > 0 then Ty:= Copy(Ty, P + 1, MaxInt);
    Ty:= LowerCase(Trim(Ty));
    { 2.8: an interface variable releases its object, and with it the cursor, at the end of the routine }
    Result:= EndsText('connection', Ty) or EndsText('database', Ty) or EndsText('session', Ty) or ((Length(Ty) > 2) and (Ty[1] = 'i'));
  end;

  { 2.5 FPFIX25-1: the receiver holds no cursor this routine must close: an in-memory dataset, the function's own
    Result or a connection-typed receiver. One predicate, so WalkBody keeps its branch count. }
  function NotACursorToClose(const N: TTSNode; const AVar: string): Boolean;
  begin
    Result:= IsInMemoryReceiver(N, AVar) or ReceiverNotThisRoutinesCursor(AVar) or DeclaredNoDataset(AVar);
  end;

  { 2.9: Last := Q is a second name for the cursor in Q, no owner. An interface variable releases what it holds. }
  function IsSecondName(const N: TTSNode; out AVar, AOther: string): Boolean;
  var
    Ty: string;
  begin
    Result:= False;
    if (N.NodeType <> 'assignment') or (N.ChildByField('rhs').NodeType <> 'identifier') then Exit;
    var Target: TTSNode:= N.ChildByField('lhs');
    if Target.NodeType = 'varAssignDef' then
      for var I: Integer:= 0 to Target.NamedChildCount - 1 do
        if Target.NamedChild(I).NodeType = 'identifier' then
        begin
          Target:= Target.NamedChild(I);
          Break;
        end;
    AOther:= LowerCase(NodeStr(Target));
    AVar  := LowerCase(NodeStr(N.ChildByField('rhs')));
    Result:= LocalTypes.TryGetValue(AOther, Ty) and not ((Length(Ty) > 2) and (Ty[1] = 'i'));
  end;

  { True when the cursor in AVar is closed or handed on, by that name or by a second one. }
  function IsClosed(const AVar: string): Boolean;
  begin
    if ClosedInFinally.ContainsKey(AVar) then Exit(True);
    Result:= False;
    for var Same: TPair<string, string> in SecondNames do
      if (Same.Value = AVar) and ClosedInFinally.ContainsKey(Same.Key.Substring(0, Same.Key.IndexOf('='))) then Exit(True);
  end;

  { 2.9 W52: N lets the local AVar name a dataset that exists elsewhere: DS := dsrOrders.DataSet, T := FTables[I]. Whoever owns
    it decides when it is closed. A call may make a new one, so a routine of the index (IsLent asks) and a name like NewQuery do
    not count. Neither does a bare name (Q := FQuery, Q := AData): it is the same dataset under a second name, and nothing closes it. AName is the name N reads. }
  function IsBorrowed(const N: TTSNode; out AVar: string; out AKnown: Boolean; out AName: string): Boolean;
  const
    PLACE = '^(?:T\w+\s*\(\s*)?(?:\w+\s*(?:\[[^\[\]()]*\]\s*)?\.\s*)*(\w+)\s*(\[[^\[\]()]*\])?(?:\s*\))?(?:\s+as\s+\w+)?$';
    MAKERS = '^(?:Create|New|Make|Build|Get|Open|Clone|Copy|Add|Alloc|Prepare|Run|Exec)';
  begin
    AVar  := '';
    AName := '';
    AKnown:= False;
    Result:= False;
    if N.NodeType <> 'assignment' then Exit;
    var Target: TTSNode:= N.ChildByField('lhs');
    if Target.NodeType = 'varAssignDef' then
      for var I: Integer:= Target.NamedChildCount - 1 downto 0 do
        if Target.NamedChild(I).NodeType = 'identifier' then
        begin
          Target:= Target.NamedChild(I);
          Break;
        end;
    AVar:= LowerCase(NodeStr(Target));
    if not LocalTypes.ContainsKey(AVar) or Borrowed.ContainsKey(AVar) and (Borrowed[AVar] = '') then Exit;
    var Value: string:= Trim(NodeStr(N.ChildByField('rhs')));
    if SameText(Value, 'nil') then Exit;
    AKnown:= True;
    var Place_: TMatch:= TRegEx.Match(Value, PLACE);
    if TRegEx.IsMatch(Value, '^Get\w+$', [roIgnoreCase]) and IsGetterOfFile(Value) then
    begin
      AName:= '[';
      Exit(True);
    end;
    var OfOther: Boolean:= TRegEx.IsMatch(TRegEx.Replace(Value, '\bSelf\s*\.', '', [roIgnoreCase]), '[.\[]');
    if not (Place_.Success and OfOther) then Exit;
    var Name: string:= Place_.Groups[1].Value;
    if LocalTypes.ContainsKey(LowerCase(Value)) or (Place_.Groups.Count <= 2) and TRegEx.IsMatch(Name, MAKERS, [roIgnoreCase]) then Exit;
    AName := if Place_.Groups.Count <= 2 then Name else '[';
    Result:= True;
  end;

  { Every store into AVar named a dataset that exists elsewhere, and none of the names is a routine. }
  function IsLent(const AVar: string): Boolean;
  begin
    var Names: string;
    if not Borrowed.TryGetValue(AVar, Names) or (Names = '') then Exit(False);
    if AStore <> nil then
      for var Name: string in Names.Split([';'], TStringSplitOptions.ExcludeEmpty) do
        if Name <> '[' then
          for var Sym: TSymbol in InReach(AStore, AFileId, AStore.FindSymbolsByNameAnyCase(Name)) do
            if Sym.Kind in [skFunction, skMethod] then Exit(False);
    Result:= True;
  end;

  { 2.9 W52: try .. except Q.Free; raise; end; Q.Free; closes on both ways out. The handler takes every exception, and no Exit
    leaves the try part. }
  function ClosesOnBothWays(const ATry: TTSNode; const AVar: string): Boolean;
  begin
    var Next: TTSNode:= ATry.NextNamedSibling;
    while not Next.IsNull and (Next.NodeType = 'comment') do Next:= Next.NextNamedSibling;
    if Next.IsNull or (Next.NodeType <> 'statement') or not StartsText(AVar, NodeStr(Next)) and not ContainsText(NodeStr(Next), 'Free') then Exit(False);
    var Parts: TMatch:= TRegEx.Match(TRegEx.Replace(NodeStr(ATry), '//[^\r\n]*|\{[^}]*\}|''[^''\r\n]*''', ' '), '^([\s\S]*)\bexcept\b([\s\S]*)$', [roIgnoreCase]);
    if not Parts.Success then Exit(False);
    var Closes: string:= '(?<![\w.])(?:' + TRegEx.Escape(AVar) + '\s*\.\s*(?:Close|Free)\b|FreeAndNil\s*\(\s*' + TRegEx.Escape(AVar) + '\s*\))';
    var Handler: string:= Parts.Groups[2].Value;
    if TRegEx.IsMatch(Parts.Groups[1].Value, '\bExit\b', [roIgnoreCase]) or not TRegEx.IsMatch(Handler, Closes, [roIgnoreCase])
       or not TRegEx.IsMatch(Handler, '\braise\b', [roIgnoreCase]) or TRegEx.IsMatch(Handler, '\bif\b|\bon\s+(?!(?:\w+\s*:\s*)?Exception\b)', [roIgnoreCase]) then Exit(False);
    Result:= TRegEx.IsMatch(NodeStr(Next), '^\s*' + Closes, [roIgnoreCase]);
  end;

  { 2.8: N gives the local AVar to a new owner, who closes it: Result:= Q, FQuery:= Q, TAdapter.Create(Q), List.Add(Q),
    SetData(Q). 2.9: Create, Add and Set are words of the name (not SetupColumns). }
  function IsHandedOn(const N: TTSNode; out AVar: string): Boolean;
  begin
    AVar:= '';
    var Value: TTSNode:= Default(TTSNode);
    if N.NodeType = 'assignment' then Value:= N.ChildByField('rhs')
    else if (N.NodeType = 'identifier') and (not N.Parent.IsNull) and (N.Parent.NodeType = 'exprArgs') then
    begin
      var Name: string:= NodeStr(N.Parent.Parent.ChildByField('entity'));
      if TRegEx.IsMatch(Name, '(^|\.|\s)((?i:create)(?![a-z])|(?i:from)<|[Aa]dd(?![a-z])|[Ss]et(?![a-z]))[^.]*$') then Value:= N;
    end;
    Result:= (not Value.IsNull) and (Value.NodeType = 'identifier');
    if Result then AVar:= LowerCase(NodeStr(Value));
  end;

  { 2.10 R3: Q.Active := WasActive puts back what the routine found. }
  function RestoresActive(const N: TTSNode; out AVar: string): Boolean;
  begin
    AVar:= '';
    if N.NodeType <> 'assignment' then Exit(False);
    var M: string;
    Result:= DotMethod(N.ChildByField('lhs'), AVar, M) and SameText(M, 'Active') and (N.ChildByField('rhs').NodeType = 'identifier');
  end;

  procedure WalkBody(const N: TTSNode; AInFinally: Boolean);
  var
    I   : Integer;
    V, M: string ;
    Lf  : Boolean;
    C   : TTSNode;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then Exit;
    if DotMethod(N, V, M) then
    begin
      if SameText(M, 'Open') then
      begin
        { FPFIX24-1 P2: only a LOCAL of this routine can leak here; a form / data-module component or field
          (qryMain.Open), a parameter, the Result and a session Open belong to their owner. }
        if IsWholeStatement(N) and not Opened.ContainsKey(V) and LocalTypes.ContainsKey(V) and not ReceiverKnownNotDataset(N)
           and not NotACursorToClose(N, V) then Opened.Add(V, N.StartPoint);
      end
      else if SameText(M, 'Close') and AInFinally then ClosedInFinally.AddOrSetValue(V, True)
      else if SameText(M, 'Close') and not Opened.ContainsKey(V) then PreClosed.AddOrSetValue(V, True);
    end
    else if IsActiveAssign(N, True, V) then
    begin
      if not Opened.ContainsKey(V) and LocalTypes.ContainsKey(V) and not IsPlainActiveLocal(V) and not ReceiverKnownNotDataset(N.ChildByField('lhs'))
         and not NotACursorToClose(N.ChildByField('lhs'), V) then
        Opened.Add(V, N.StartPoint);
    end
    else if (IsActiveAssign(N, False, V) or RestoresActive(N, V)) and AInFinally then ClosedInFinally.AddOrSetValue(V, True)
    else if IsActiveAssign(N, False, V) and not Opened.ContainsKey(V) then PreClosed.AddOrSetValue(V, True);
    { Checked SEPARATELY, not as an else-arm: the branch above already consumed
      the DotMethod result for the Open/Close names, and a Free would otherwise
      fall through it. }
    if AInFinally and IsDestroyingCall(N, V) then ClosedInFinally.AddOrSetValue(V, True);
    var Counts: Boolean;
    var Place: string;
    var Lent: Boolean:= IsBorrowed(N, V, Counts, Place);
    if Lent then Borrowed.AddOrSetValue(V, (if Borrowed.ContainsKey(V) then Borrowed[V] else '') + Place + ';')
    else if Counts then Borrowed.AddOrSetValue(V, '');
    { a routine that closes the dataset behind its Open means to close it: only the way of an exception is open }
    if IsDestroyingCall(N, V) or (DotMethod(N, V, M) and SameText(M, 'Close') or IsActiveAssign(N, False, V)) and Opened.ContainsKey(V) then
      Borrowed.AddOrSetValue(V, '');
    if N.NodeType = 'try' then
      for var Name: string in LocalTypes.Keys do
        if ClosesOnBothWays(N, Name) then ClosedInFinally.AddOrSetValue(Name, True);
    if IsSecondName(N, V, M) then SecondNames.AddOrSetValue(M + '=' + V, V)
    else if IsHandedOn(N, V) then ClosedInFinally.AddOrSetValue(V, True);
    if N.NodeType = 'try' then
    begin
      Lf:= False;
      for I:= 0 to N.ChildCount - 1 do
      begin
        C:= N.Child(I);
        if C.NodeType = 'kFinally' then Lf:= True;
        WalkBody(C, AInFinally or Lf);
      end;
    end
    else
      for I:= 0 to N.ChildCount - 1 do WalkBody(N.Child(I), AInFinally);
  end; // procedure

  procedure VisitProcs(const N: TTSNode);
  var
    I   : Integer ;
    Body: TTSNode ;
    Pair: TPair<string, TTSPoint>;
    F   : TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.NodeType = 'defProc' then
    begin
      Body:= N.ChildByField('body');
      if not Body.IsNull then
      begin
        Opened         := TDictionary<string, TTSPoint>.Create;
        ClosedInFinally:= TDictionary<string, Boolean> .Create;
        try
          LocalTypes.Clear;
          PreClosed.Clear;
          SecondNames.Clear;
          Borrowed.Clear;
          CollectLocalTypes(N);
          CollectInlineLocals(Body);
          var Hdr: TTSNode:= N.ChildByField('header');
          var RetTy: TTSNode:= if Hdr.IsNull then Default(TTSNode) else Hdr.ChildByField('type');
          RoutineResultType:= if RetTy.IsNull then '' else Trim(NodeStr(RetTy));
          WalkBody(Body, False);
          for Pair in Opened do
            { v166 FP166 A1: a dataset that is NOT this routine's local and is closed
              before it is opened is a REUSED cursor -- the generated
              `if QRYLoad.Active then QRYLoad.Close; ... QRYLoad.Open` of every
              ORM3 u*_SERVER.PAS Load (133 findings). It outlives the routine, the
              next call closes it and its owner's destructor does too, so nothing
              leaks. A local closed first still dies with the routine: it fires. }
            if not IsClosed(Pair.Key) and not IsLent(Pair.Key)
               and not (PreClosed.ContainsKey(Pair.Key) and not LocalTypes.ContainsKey(Pair.Key)) then
            begin
              F:= Default(TLintFinding);
              F.RuleId  := 'dataset-open-without-close';
              F.Severity:= 'warning';
              F.Message := Format('Dataset %s is opened without a matching Close in a finally block -- it leaks a server cursor on an exception path.', [Pair.Key]);
              F.FilePath:= AFile;
              F.StartLine:= Integer(Pair.Value.Row   ) + 1;
              F.StartCol := TAstParseCache.CharCol(AFile, Pair.Value); { 1.52 BK-COLS2: character column }
              F.EndLine:= F.StartLine;
              F.EndCol := F.StartCol + 1;
              Findings.Add(F);
            end;
        finally
          Opened.Free;
          ClosedInFinally.Free;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do VisitProcs(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Reader:= nil;
  Findings:= TList<TLintFinding>.Create;
  PlainActiveTypes:= TDictionary<string, Boolean>.Create;
  LocalTypes:= TDictionary<string, string>.Create;
  PreClosed:= TDictionary<string, Boolean>.Create;
  SecondNames:= TDictionary<string, string>.Create;
  Borrowed:= TDictionary<string, string>.Create;
  MemberTypes:= TDictionary<string, string>.Create;
  try
    if (AStore <> nil) and (AFileId > 0) then Reader:= TExprTypeReader.Create(AStore, ALibStore, AFileId, Src);
    CollectPlainActiveTypes(PF.Tree.RootNode);
    CollectMemberTypes(PF.Tree.RootNode);
    VisitProcs(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Reader.Free;
    MemberTypes.Free;
    SecondNames.Free;
    Borrowed.Free;
    PreClosed.Free;
    LocalTypes.Free;
    PlainActiveTypes.Free;
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckCriticalSection(const AFile: string; const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore): TArray<TLintFinding>;
const
  { Namespaces the TMonitor keys so a lock named 'lock' passed to
    TMonitor.Enter can never be discharged by an instance Lock.Leave. }
  MONITOR_KEY_PREFIX = 'tmonitor:';
var
  Src             : TBytes                       ;
  PF      : TParsedFile        ;
  Findings        : TList<TLintFinding>          ;
  Acquired        : TDictionary<string, TTSPoint>;
  ReleasedInFinally: TDictionary<string, Boolean>;
  Reader          : TExprTypeReader              ;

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

  { X.M or X.M(...) -> AVar=lower(X), AMethod=M. }
  function DotMethod(const N: TTSNode; out AVar, AMethod: string): Boolean;  // dl:ok duplicate-code@27ce -- REVIEWED 2026-11-21 SLZ-S04: 153 tokens; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    Dot, L, R, Ent: TTSNode;
  begin
    Result:= False;
    Dot:= N;
    if N.NodeType = 'exprCall' then
    begin
      Ent:= N.ChildByField('entity');
      if Ent.IsNull or (Ent.NodeType <> 'exprDot') then Exit;
      Dot:= Ent;
    end
    else if N.NodeType <> 'exprDot' then Exit;
    L:= Dot.ChildByField('lhs');
    R:= Dot.ChildByField('rhs');
    if L.IsNull or R.IsNull or (L.NodeType <> 'identifier') or (R.NodeType <> 'identifier') then Exit;
    AVar   := LowerCase(NodeStr(L));
    AMethod:= NodeStr(R);
    Result := True;
  end;

  { TMonitor.Enter(L) / TMonitor.Exit(L) -> AKey = 'tmonitor:' + collapsed
    lower(L). The lock is the ARGUMENT, not the receiver, so the argument is
    what must key the acquire/release pair -- keying on the bare 'tmonitor'
    receiver would collapse Enter(A) and Enter(B) into a single entry and let
    one Exit discharge both. Returns False (so the call is IGNORED) for an
    argument list that is not exactly one expression: TMonitor.Enter(Obj,
    Timeout) is a conditional Boolean acquire whose lock may never be taken. }
  function MonitorArgKey(const N: TTSNode; out AKey: string): Boolean;
  var
    Args, A0: TTSNode;
    S       : string ;
  begin
    Result:= False;
    AKey  := '';
    Args:= N.ChildByField('args');
    if Args.IsNull or (Args.NamedChildCount <> 1) then Exit;
    A0:= Args.NamedChild(0);
    if A0.IsNull then Exit;
    { Whitespace inside the argument span ('Self . FLock', an argument wrapped
      over two lines) must not make two spellings of one lock look different. }
    S:= NodeStr(A0);
    S:= StringReplace(S, ' ' , '', [rfReplaceAll]);
    S:= StringReplace(S, #9  , '', [rfReplaceAll]);
    S:= StringReplace(S, #13 , '', [rfReplaceAll]);
    S:= StringReplace(S, #10 , '', [rfReplaceAll]);
    if S = '' then Exit;
    AKey  := MONITOR_KEY_PREFIX + LowerCase(S);
    Result:= True;
  end;

  { The last part of a type name, without generic arguments. }
  function TypeLeaf(const AType: string): string;
  begin
    Result:= AType;
    if Result.Contains('<') then Result:= Result.Substring(0, Result.IndexOf('<'));
    Result:= Trim(Result.Substring(Result.LastIndexOf('.') + 1)).TrimRight([';']);
  end;

  { True for a type that is a lock with an Enter or Acquire: a known one, a class the index proves to descend from one, or an
    alias of one. The word `lock` in a name proves nothing: any class may have a method Enter. }
  function IsLockType(const ALeaf: string): Boolean;
  const
    LOCK_TYPES: array[0..9] of string = (
      'tcriticalsection', 'tmutex', 'tspinlock', 'trtlcriticalsection', '_rtl_critical_section', 'rtl_critical_section',
      'icriticalsection', 'tinterfacedcriticalsection', 'tomnics', 'iomnicriticalsection');  // Spring4D, OmniThreadLibrary
    LOCK_BASES = 2;  // the first entries are the classes a project class may descend from
    MAX_HOPS = 4;
  begin
    Result:= False;
    var LName: string:= ALeaf;
    var LHome: Int64:= AFileId; { the file that writes LName }
    for var LHop: Integer:= 1 to MAX_HOPS do
    begin
      if MatchText(LName, LOCK_TYPES) then Exit(True);
      if Reader = nil then Exit;
      for var I: Integer:= 0 to LOCK_BASES - 1 do
        if Reader.Descends(LName, LOCK_TYPES[I]) = tdYes then Exit(True);
      var LAliases: TArray<TSymbol>:= InReach(AStore, LHome, AStore.FindSymbolsByNameOfKinds(LName, [skTypeAlias]));
      if Length(LAliases) <> 1 then Exit;
      LHome:= LAliases[0].FileId;
      LName:= TypeLeaf(LAliases[0].Signature);
    end;
  end;

  { Adds the type name every declaration of AName at or below N gives it; a nested routine is entered only when it is N. }
  procedure AddDeclaredTypes(const N: TTSNode; const AName: string; ATop: Boolean; const ATypes: TList<string>);
  begin
    if N.IsNull or (not ATop and (N.NodeType = 'defProc')) then Exit;
    if MatchStr(N.NodeType, ['declVar', 'declField', 'declArg', 'varDef']) then
    begin
      var LType: TTSNode:= N.ChildByField('type');
      for var I: Integer:= 0 to N.NamedChildCount - 1 do
        if (not LType.IsNull) and (N.NamedChild(I).NodeType = 'identifier') and (N.NamedChild(I).StartByte < LType.StartByte)
          and SameText(NodeStr(N.NamedChild(I)), AName) then ATypes.Add(TypeLeaf(NodeStr(LType)));
    end
    else if (N.NodeType = 'assignment') and (N.ChildByField('lhs').NodeType = 'varAssignDef') then
    begin
      { var L := TCriticalSection.Create }
      var LClass, LMethod: string;
      if not DotMethod(N.ChildByField('rhs'), LClass, LMethod) or not SameText(LMethod, 'Create') then Exit;
      var LVar: TTSNode:= N.ChildByField('lhs');
      for var I: Integer:= 0 to LVar.NamedChildCount - 1 do
        if (LVar.NamedChild(I).NodeType = 'identifier') and SameText(NodeStr(LVar.NamedChild(I)), AName) then ATypes.Add(LClass);
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do AddDeclaredTypes(N.NamedChild(I), AName, False, ATypes);
  end;

  { 'TStore' for the header of TStore.LockState, '' for a routine of the unit. }
  function OwnerOf(const ADefProc: TTSNode): string;
  begin
    var Name: string:= Trim(NodeStr(ADefProc.ChildByField('header').ChildByField('name')));
    Result:= Copy(Name, 1, LastDelimiter('.', Name) - 1);
  end;

  { 2.9: another routine of the owner of ADefProc releases the lock behind AKey without taking it: UnlockState beside
    LockState, the destructor beside the constructor. A guard may keep the lock in a field: FLock := ALock; ALock.Enter. }
  function PartnerReleases(const ADefProc: TTSNode; const AKey: string): Boolean;
  var
    Calls, Takes: string;

    function Search(const N: TTSNode): Boolean;
    begin
      if (N.NodeType = 'defProc') and (N.StartByte <> ADefProc.StartByte) and SameText(OwnerOf(N), OwnerOf(ADefProc)) then
      begin
        var Body: string:= NodeStr(N.ChildByField('body'));
        if TRegEx.IsMatch(Body, Calls, [roIgnoreCase]) and not TRegEx.IsMatch(Body, Takes, [roIgnoreCase]) then Exit(True);
      end;
      Result:= False;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do
        if Search(N.NamedChild(I)) then Exit(True);
    end;

  begin
    var IsMonitor: Boolean:= AKey.StartsWith(MONITOR_KEY_PREFIX);
    var Lock: string:= if IsMonitor then AKey.Substring(Length(MONITOR_KEY_PREFIX)) else AKey;
    if Lock.StartsWith('self.') then Lock:= Lock.Substring(Length('self.'));
    var Names: string:= TRegEx.Escape(Lock);
    for var Kept: TMatch in TRegEx.Matches(NodeStr(ADefProc.ChildByField('body')), '(\w+)\s*:=\s*' + TRegEx.Escape(Lock) + '\s*;', [roIgnoreCase]) do
      Names:= Names + '|' + Kept.Groups[1].Value; // dl:ok concat-in-loop@7c4c -- a routine keeps its lock in one or two fields
    Calls:= if IsMonitor then '\bTMonitor\s*\.\s*Exit\s*\(\s*(?:Self\s*\.\s*)?(?:' + Names + ')\s*\)'
      else '\b(?:' + Names + ')\s*\.\s*(?:Leave|Release|Exit)\b';
    Takes:= if IsMonitor then '\bTMonitor\s*\.\s*(?:Try)?Enter\s*\(\s*(?:Self\s*\.\s*)?(?:' + Names + ')\b'
      else '\b(?:' + Names + ')\s*\.\s*(?:Enter|Acquire)\b';
    Result:= Search(PF.Tree.RootNode);
  end;

  { True when the receiver of the X.Enter / X.Acquire node N is a lock: by its static type when the index has one, else by the
    type the routine, or the rest of the unit, declares for X. Nothing known about X: False. }
  function ReceiverIsLock(const N: TTSNode; const AName: string): Boolean;
  begin
    var LDot: TTSNode:= if N.NodeType = 'exprCall' then N.ChildByField('entity') else N;
    var LLeaf: string;
    if (Reader <> nil) and Reader.Ready and Reader.TypeLeafOf(LDot.ChildByField('lhs'), LLeaf) then Exit(IsLockType(LLeaf));
    Result:= False;
    var LTypes: TList<string>:= TList<string>.Create;
    try
      var LScope: TTSNode:= N.Parent;
      while not LScope.IsNull and (LTypes.Count = 0) do
      begin
        if (LScope.NodeType = 'defProc') or LScope.Parent.IsNull then AddDeclaredTypes(LScope, AName, True, LTypes);
        LScope:= LScope.Parent;
      end;
      for var LType: string in LTypes do
        if not IsLockType(LType) then Exit;
      Result:= LTypes.Count > 0;
    finally
      LTypes.Free;
    end;
  end;
  procedure WalkBody(const N: TTSNode; AInFinally: Boolean);
  var
    I   : Integer;
    V, M: string ;
    K   : string ;
    Lf  : Boolean;
    C   : TTSNode;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then Exit;
    if DotMethod(N, V, M) then
    begin
      if V = 'tmonitor' then
      begin
        { The class-method form: TMonitor.Enter(L) ... finally TMonitor.Exit(L).
          Only the exprCall shape carries the argument list, so the exprDot twin
          the recursion also visits is skipped here rather than double-counted.
          TryEnter is ignored by the exact 'Enter' match -- it returns a Boolean
          and does not necessarily acquire. }
        if (N.NodeType = 'exprCall') and MonitorArgKey(N, K) then
        begin
          if SameText(M, 'Enter') then
          begin if not Acquired.ContainsKey(K) then Acquired.Add(K, N.StartPoint); end
          else if SameText(M, 'Exit') and AInFinally then ReleasedInFinally.AddOrSetValue(K, True);
        end;
      end
      else if SameText(M, 'Enter') or SameText(M, 'Acquire') then
      begin if not Acquired.ContainsKey(V) and ReceiverIsLock(N, V) then Acquired.Add(V, N.StartPoint); end
      else if MatchText(M, ['Leave', 'Release', 'Exit']) and AInFinally then ReleasedInFinally.AddOrSetValue(V, True); { Exit: TSpinLock (2.8) }
    end;
    if N.NodeType = 'try' then
    begin
      Lf:= False;
      for I:= 0 to N.ChildCount - 1 do
      begin
        C:= N.Child(I);
        if C.NodeType = 'kFinally' then Lf:= True;
        WalkBody(C, AInFinally or Lf);
      end;
    end
    else
      for I:= 0 to N.ChildCount - 1 do WalkBody(N.Child(I), AInFinally);
  end; // procedure

  procedure VisitProcs(const N: TTSNode);
  var
    I   : Integer ;
    Body: TTSNode ;
    Pair: TPair<string, TTSPoint>;
    F   : TLintFinding;
    LockName: string;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.NodeType = 'defProc' then
    begin
      Body:= N.ChildByField('body');
      if not Body.IsNull then
      begin
        Acquired         := TDictionary<string, TTSPoint>.Create;
        ReleasedInFinally:= TDictionary<string, Boolean> .Create;
        try
          WalkBody(Body, False);
          { 2.8: Lock / BeginRead / TryEnter, or the constructor of a guard class, only acquires; its partner method releases }
          { the verb is a word of the name: neither the noun of ReleaseLocks nor the end of UpdateBlock }
          { 2.9: only the bare verb is taken at its word; LockState or a constructor must have that partner in this file }
          { 2.12: _AddRef and _Release, Pause and Resume: no release here at all, and a method of the class that only releases }
          var NoRelease: Boolean:= not TRegEx.IsMatch(NodeStr(Body), '\.\s*(leave|release|exit)\b', [roIgnoreCase]);
          var OnlyAcquires: Boolean:= TRegEx.IsMatch(NodeStr(N.ChildByField('header')),
               '^(?:\s*(?i:constructor)\b|[^(:;]*\b(?:\w*(?:Lock|Enter|Acquire|Begin(?:Read|Write|Update)?)(?![a-z])\w*|(?i:lock|enter|acquire|beginread|beginwrite))\s*[(:;])')
             and NoRelease;
          if OnlyAcquires and TRegEx.IsMatch(NodeStr(N.ChildByField('header').ChildByField('name')),
               '(?:^|\.)\s*(?:Try)?(?:Lock|Enter|Acquire|Begin(?:Read|Write|Update))\s*$', [roIgnoreCase]) then Acquired.Clear;
          for Pair in Acquired do
            if not ReleasedInFinally.ContainsKey(Pair.Key) and not (NoRelease and PartnerReleases(N, Pair.Key)) then
            begin
              { The TMonitor keys are namespaced so Enter(A)/Enter(B) stay
                distinct; the namespace is an implementation detail, so the
                message reports the lock the user actually wrote. }
              LockName:= Pair.Key;
              if LockName.StartsWith(MONITOR_KEY_PREFIX) then
                LockName:= Copy(LockName, Length(MONITOR_KEY_PREFIX) + 1, MaxInt);
              F:= Default(TLintFinding);
              F.RuleId  := 'criticalsection-not-released';
              F.Severity:= 'error';
              F.Message := Format('Critical section %s is acquired without a matching Leave/Release (or TMonitor.Exit) in a finally block -- a lock leaked on an exception path deadlocks.', [LockName]);
              F.FilePath:= AFile;
              F.StartLine:= Integer(Pair.Value.Row   ) + 1;
              F.StartCol := TAstParseCache.CharCol(AFile, Pair.Value); { 1.52 BK-COLS2: character column }
              F.EndLine:= F.StartLine;
              F.EndCol := F.StartCol + 1;
              Findings.Add(F);
            end;
        finally
          Acquired.Free;
          ReleasedInFinally.Free;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do VisitProcs(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Reader:= nil;
  Findings:= TList<TLintFinding>.Create;
  try
    if (AStore <> nil) and (AFileId > 0) then Reader:= TExprTypeReader.Create(AStore, ALibStore, AFileId, Src);
    VisitProcs(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Reader.Free;
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckTooManyExitPoints(const AFile: string): TArray<TLintFinding>;
begin
  Result:= CheckTooManyExitPoints(AFile, 5);   // historic default
end;

class function TAstChecker.CheckTooManyExitPoints(const AFile: string; AMaxExits: Integer): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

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

  function CountExits(const N: TTSNode): Integer;
  var
    I  : Integer;
    T  : string ;
    Ent: TTSNode;
    C  : TTSNode;
    ViaCall: Boolean;
  begin
    Result:= 0;
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then Exit; { nested routine counted separately }
    ViaCall:= False;
    if N.NodeType = 'identifier' then T:= NodeStr(N)
    else if N.NodeType = 'exprCall' then
    begin
      Ent:= N.ChildByField('entity');
      T  := NodeStr(Ent);
      ViaCall:= True;
    end
    else T:= '';
    if SameText(T, 'Exit') then Inc(Result);
    for I:= 0 to N.ChildCount - 1 do
    begin
      C:= N.Child(I);
      { THE DOUBLE COUNT. `Exit(Value)` parses as exprCall(entity: identifier
        'Exit', args: ...). The arm above counts the CALL, and then this loop
        used to descend into that same entity identifier -- whose text is also
        'Exit' -- and count it a SECOND time. A bare `exit;` is a plain
        identifier with no entity child, so it counted once, and the two forms
        disagreed inside the same routine with nothing to show for it.

        Measured before the fix: 3 x `Exit(False)` reported "6", so a routine in
        the modern guard-clause style was judged against an effective threshold
        of ~2.5 instead of 5 -- the rule fired hardest on the CLEANEST code.

        The entity is skipped by BYTE RANGE rather than by testing the child's
        text for 'Exit': a text test would also swallow a genuine second exit
        that happened to sit inside this call's arguments (`Exit(F(Exit))` is
        not legal, but `Exit(A[Ord(x)])` shows arguments do get walked), and the
        args subtree must keep being counted. }
      if ViaCall and (not Ent.IsNull)
         and (C.StartByte = Ent.StartByte) and (C.EndByte = Ent.EndByte) then Continue;
      Result:= Result + CountExits(C);
    end;
  end;

  procedure Visit(const N: TTSNode);
  var
    I, NExit  : Integer ;
    Hdr, Body : TTSNode ;
    P         : TTSPoint;
    F         : TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.NodeType = 'defProc' then
    begin
      Body:= N.ChildByField('body');
      NExit:= CountExits(Body);
      if NExit > AMaxExits then
      begin
        Hdr:= N.ChildByField('header');
        if Hdr.IsNull then Hdr:= N;
        P:= Hdr.StartPoint;
        F:= Default(TLintFinding);
        F.RuleId  := 'too-many-exit-points';
        F.Severity:= 'info';
        F.Message := Format('Routine has %d Exit statements (max %d) -- consolidate exits or use guard clauses.', [NExit, AMaxExits]);
        F.Metric  := NExit;   { binds a dl:ok review to the count it was granted for }
        F.FilePath:= AFile;
        F.StartLine:= Integer(P.Row   ) + 1;
        F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
        F.EndLine:= F.StartLine;
        F.EndCol := F.StartCol + 1;
        Findings.Add(F);
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

// v(ADP2 T3): shared cyclomatic decision-count, extracted from
// CheckCyclomaticComplexity's former local CountDecisions so BOTH the lint
// rule (via TAstChecker.CyclomaticOf below) and the Auto-Document Complexity
// fact (DRagLint.Doc.SymbolFacts) use the exact same formula and can never
// diverge on what one routine's complexity is. Recursively counts
// decision-point nodes -- if/ifElse/exprIf/while/for/foreach (for..in, since 2.20)/repeat/kAnd/kOr/caseCase --
// under N, stopping at (not descending into) a nested defProc: a local
// routine is counted separately, the next time it is visited on its own.
// Node kinds verified against the grammar by
// tests\lint\cyclomatic-complexity.pas/.expected. exprIf (1.52 GA-1, owner ruling
// 2026-11-18): since grammar v1.4.4 it is ONLY the if-EXPRESSION (X := if C then A
// else B), a real decision point; guard tests\autotest\run_v152_BK-OWNGATED.ps1.
function CyclomaticCountDecisions(const N: TTSNode): Integer;
var
  I: Integer;
  K: string ;
begin
  Result:= 0;
  if N.IsNull then Exit;
  if N.NodeType = 'defProc' then Exit; { nested routine counted separately }
  K:= N.NodeType;
  if MatchStr(K, ['if', 'ifElse', 'exprIf', 'while', 'for', 'foreach', 'repeat', 'kAnd', 'kOr', 'caseCase']) then
    Inc(Result);
  for I:= 0 to N.ChildCount - 1 do Result:= Result + CyclomaticCountDecisions(N.Child(I));
end;

{ The statement itself: without the wrapper node, and the only statement of a begin..end. A null node when there is none, the block itself
  when it holds several. }
function OnlyStatement(const pBody: TTSNode): TTSNode;
begin
  Result:= pBody;
  while (not Result.IsNull) and MatchStr(Result.NodeType, ['statement', 'block']) do
  begin
    var Inner: TTSNode:= Default(TTSNode);
    for var I: Integer:= 0 to Result.NamedChildCount - 1 do
    begin
      var Part: TTSNode:= Result.NamedChild(I);
      if MatchStr(Part.NodeType, ['comment', 'kBegin', 'kEnd']) then Continue;
      if not Inner.IsNull then Exit; { a second statement }
      Inner:= Part;
    end;
    Result:= Inner;
  end;
end;

{ A decision or an anonymous method somewhere in pNode. }
function HoldsLogic(const pNode: TTSNode): Boolean;
begin
  if MatchStr(pNode.NodeType, ['if', 'ifElse', 'exprIf', 'kAnd', 'kOr', 'lambda', 'ERROR']) then Exit(True);
  for var I: Integer:= 0 to pNode.ChildCount - 1 do
    if HoldsLogic(pNode.Child(I)) then Exit(True);
  Result:= False;
end;

{ 2.18: True for the body of a one-statement arm: nothing, or exactly one call, assignment or jump (Exit, raise, goto, inherited) without a
  decision of its own, bare or alone in begin..end. }
function IsOneStatement(const pBody: TTSNode): Boolean;
begin
  var Stmt: TTSNode:= OnlyStatement(pBody);
  Result:= Stmt.IsNull or not (MatchStr(Stmt.NodeType, ['block', 'for', 'foreach', 'while', 'repeat', 'with', 'try', 'case', 'asm']) or HoldsLogic(Stmt));
end;

{ 2.18: how many of N's decisions are only further members of a group. A group = the one-statement arms (IsOneStatement) of one case, or of
  one if / else if chain; it is one decision, so it contributes (members - 1). An arm with more than that counts in full, as does an `and`
  or `or` in a condition; ifs that stand one after the other are no group, each of them doubles the paths. Nested routines are left out, as
  in CyclomaticCountDecisions. Used by the LINT RULE's threshold test only: CyclomaticOf (the stored metric, the autodoc fact, the dl:ok
  hash) is unchanged. Until 2.17 only a case whose every arm stored a constant was one decision (1.71, INBOX-orm3-server-153). }
function CyclomaticGroupedArms(const N: TTSNode): Integer;
begin
  Result:= 0;
  if N.IsNull or (N.NodeType = 'defProc') then Exit;
  var Members: Integer:= 0;
  if N.NodeType = 'case' then
  begin
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if (N.NamedChild(I).NodeType = 'caseCase') and IsOneStatement(N.NamedChild(I).ChildByField('body')) then Inc(Members);
  end
  else if MatchStr(N.NodeType, ['if', 'ifElse']) then
  begin
    var Outer: TTSNode:= N.Parent;
    var OuterElse: TTSNode:= OwnElse(Outer);
    if OuterElse.IsNull or (OuterElse.StartByte <> N.StartByte) then { the head of a chain }
    begin
      var Link: TTSNode:= N;
      while (not Link.IsNull) and MatchStr(Link.NodeType, ['if', 'ifElse']) do
      begin
        if IsOneStatement(Link.ChildByField('then')) then Inc(Members);
        Link:= OwnElse(Link);
      end;
    end;
  end;
  if Members > 1 then Result:= Members - 1;
  for var J: Integer:= 0 to N.NamedChildCount - 1 do Result:= Result + CyclomaticGroupedArms(N.NamedChild(J));
end;

{ stat-gated-destructive -- INBOX-stat-gated-destructive-acts (from DataCopy).

  THE DEFECT CLASS. FileExists / TFile.Exists return False for ANY failure to
  stat -- a network blip, a permission change, a share dropping -- not only for
  genuine absence. Cash that boolean as a destructive act and a transient fault
  silently destroys data and returns success. Confirmed six times in one
  codebase, once inside the RTL itself.

  WHY A LINT RULE AND NOT A TEST, in the requester's words: the correct fix
  REMOVES the stat from the decision, so a test that injects a fake FileExists
  hooks nothing after the fix and degenerates into a trivial pass -- a test that
  certifies its own bug. Only a rule fires at write time, on code not yet
  written.

  ARGUMENT EQUALITY IS DELIBERATELY NOT REQUIRED, and that is a CORRECTION to
  the note, which asked for the destructive call to be "on the same path
  expression X". Measured against its own headline instance:

      if FileExists(F) then Append(TF) else Rewrite(TF);

  the stat is on the PATH and the destructive call takes the TEXTFILE HANDLE, so
  a same-argument matcher would have missed the very site the rule was requested
  for. Precision comes instead from the destructive NAME SET being small and
  specific, and from the whole match staying inside ONE statement.

  NOT MATCHED, deliberately: the note's pattern 3 (`if Exists then Size :=
  GetSize else Size := 0`, whose destructive consequence is a rollback hundreds
  of lines later). Its harm is genuinely cross-statement, the note itself
  declines dataflow, and a capture-site heuristic needs its own false-positive
  measurement before it earns any severity. }
class function TAstChecker.CheckStatGatedDestructive(const AFile: string): TArray<TLintFinding>;
var
  Src     : TBytes             ;
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

  function NodeStr(const N: TTSNode): string;
  var S, E, L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, S, L);
  end;

  { The callee as written: `FileExists`, or the whole dotted `TFile.Exists`. }
  function CalleeText(const ACall: TTSNode): string;
  begin
    Result:= '';
    if ACall.IsNull or (ACall.NodeType <> 'exprCall') then Exit;
    if ACall.ChildCount = 0 then Exit;
    Result:= Trim(NodeStr(ACall.Child(0)));
  end;

  function IsExistenceName(const AName: string): Boolean;
  begin
    Result:= SameText(AName, 'FileExists'      ) or SameText(AName, 'TFile.Exists') or
             SameText(AName, 'DirectoryExists' ) or SameText(AName, 'TDirectory.Exists');
  end;

  { Small and specific ON PURPOSE. `Rewrite` is CREATE_ALWAYS; the rest delete
    or truncate. Anything wider -- every Free, every Clear -- turns this into
    noise, on a rule whose requester asked for error severity. }
  function IsDestructiveName(const AName: string): Boolean;
  begin
    Result:= SameText(AName, 'Rewrite'         ) or SameText(AName, 'DeleteFile') or
             SameText(AName, 'TFile.Delete'    ) or SameText(AName, 'SafeDelete') or
             SameText(AName, 'TruncateOutputTo');
  end;

  { The filename+append TStreamWriter overload, banned flat. Its RTL body is
    `if not Append or not FileExists(Filename) then TFileStream.Create(...,
    fmCreate)` -- the identical race one layer down, where no care at the call
    site can reach it. Told apart from the safe Create(Stream, Encoding) form by
    a BOOLEAN LITERAL as the second argument, which the stream overload -- whose
    second argument is an encoding -- never has. }
  function IsFilenameAppendWriter(const ACall: TTSNode): Boolean;
  var Args: TTSNode; A1: string;
  begin
    Result:= False;
    if not SameText(CalleeText(ACall), 'TStreamWriter.Create') then Exit;
    Args:= ACall.ChildByField('args');
    if Args.IsNull and (ACall.ChildCount > 2) then Args:= ACall.Child(2);
    if Args.IsNull or (Args.NamedChildCount < 2) then Exit;
    A1:= Trim(NodeStr(Args.NamedChild(1)));
    { APPEND=TRUE ONLY. With False the caller is ASKING to create/truncate and
      the RTL's internal FileExists cannot change the outcome; the race only
      bites when append was requested and a failed stat silently turns it into
      fmCreate. Measured: without this, DRagLint.CLI.pas:9295
      `TStreamWriter.Create(AArgs.Output, False, TEncoding.UTF8)` -- a
      deliberate create -- was reported. }
    Result:= SameText(A1, 'True');
  end;

  { First matching call in the subtree. Does not descend into a nested routine,
    whose statements are not part of this decision. 2.17: nor into an anonymous
    method, unless AIntoClosures asks for it: Add(procedure begin if TFile.Exists(A)
    then Read(A); TFile.Delete(B); end) is one statement, but no decision. Its own
    statements are visited one by one. }
  function FindCall(const N: TTSNode; AWantExistence: Boolean; AIntoClosures: Boolean = False): TTSNode;
  var I: Integer; R: TTSNode; T: string;
  begin
    Result:= Default(TTSNode);
    if N.IsNull or (N.NodeType = 'defProc') or ((N.NodeType = 'lambda') and not AIntoClosures) then Exit;
    if N.NodeType = 'exprCall' then
    begin
      T:= CalleeText(N);
      if AWantExistence and IsExistenceName(T) then Exit(N);
      if (not AWantExistence) and IsDestructiveName(T) then Exit(N);
    end;
    for I:= 0 to N.ChildCount - 1 do
    begin
      R:= FindCall(N.Child(I), AWantExistence, AIntoClosures);
      if not R.IsNull then Exit(R);
    end;
  end;

  { The argument list of a call as written, '' when it has none. }
  function ArgsText(const ACall: TTSNode): string;
  begin
    var Args: TTSNode:= ACall.ChildByField('args');
    Result:= if Args.IsNull then '' else Trim(NodeStr(Args));
  end;

  { An `Append(X)` call with the argument list AArgs anywhere in the subtree. }
  function HasAppendOf(const N: TTSNode; const AArgs: string): Boolean;
  begin
    Result:= False;
    if N.IsNull or (N.NodeType = 'defProc') then Exit;
    if (N.NodeType = 'exprCall') and SameText(CalleeText(N), 'Append') and (ArgsText(N) = AArgs) then Exit(True);
    for var Ci: Integer:= 0 to N.ChildCount - 1 do
      if HasAppendOf(N.Child(Ci), AArgs) then Exit(True);
  end;

  { 2.5 FPFIX25-1: two stat-gated shapes that destroy nothing worth a warning:
    (a) the best-effort log idiom `if FileExists(F) then Append(T) else Rewrite(T)` -- the same file
        variable is appended to on the other arm, so Rewrite is only the create-when-missing fallback;
    (b) a test unit deleting its own scratch file (`if FileExists(Tmp) then DeleteFile(Tmp)`). }
  function IsBenignGatedCall(const AIf, ADe: TTSNode): Boolean;
  begin
    var Callee: string:= CalleeText(ADe);
    if SameText(Callee, 'Rewrite') and (AIf.NodeType = 'ifElse') and (ArgsText(ADe) <> '') then
      Exit(HasAppendOf(AIf, ArgsText(ADe)));
    Result:= (SameText(Callee, 'DeleteFile') or SameText(Callee, 'TFile.Delete')) and SourceIsTestUnit(Src);
  end;

  { 2.11: ABranch runs only when the check AExists answered True: `if FileExists(F) then DeleteFile(F)`. A failed stat answers
    False, so nothing is deleted; the harm this rule is about lies on the other way. }
  function RunsOnlyWhenFound(const AIf, ACond, ABranch, AExists: TTSNode): Boolean;
  begin
    if ABranch.StartByte <> AIf.ChildByField('then').StartByte then Exit(False);
    Result:= True;
    var Up: TTSNode:= AExists;
    while not Up.IsNull and (Up.StartByte >= ACond.StartByte) and (Up.EndByte <= ACond.EndByte) do
    begin
      { not Exists(F), Exists(F) = False; an or lets the branch run without the file }
      if (Up.NodeType = 'exprUnary') or ((Up.NodeType = 'exprBinary') and (Up.ChildByField('operator').NodeType <> 'kAnd')) then Exit(False);
      Up:= Up.Parent;
    end;
  end;

  procedure Emit(const AAt: TTSNode; const AMsg: string);
  var P: TTSPoint; F: TLintFinding;
  begin
    if AAt.IsNull then Exit;
    P:= AAt.StartPoint;
    F:= Default(TLintFinding);
    F.RuleId  := 'stat-gated-destructive';
    F.Severity:= 'warning';
    F.Message := AMsg;
    F.FilePath:= AFile;
    F.StartLine:= Integer(P.Row) + 1;
    F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
    F.EndLine:= F.StartLine;
    F.EndCol := F.StartCol + 1;
    Findings.Add(F);
  end;

  procedure Visit(const N: TTSNode);
  var
    I: Integer;
    Cond, Branch, Ex, De: TTSNode;
    Handled: Boolean;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    Handled:= False;

    { Pattern 4 -- flow-free, so it is asked of every call node. }
    if (N.NodeType = 'exprCall') and IsFilenameAppendWriter(N) then
      Emit(N, 'TStreamWriter.Create(filename, append) decides internally with FileExists and ' +
              'can truncate on a failed stat -- open the stream yourself and use the ' +
              'Create(Stream, Encoding) overload.');

    { Pattern 1 -- an existence check in the CONDITION, a destructive call in a
      BRANCH. `if` (then only) and `ifElse` (then + else) are SEPARATE node
      types in this grammar; handling only one of them was the obvious way to
      half-implement this. }
    if (N.NodeType = 'if') or (N.NodeType = 'ifElse') then
    begin
      Cond:= Default(TTSNode);
      for I:= 0 to N.ChildCount - 1 do
        if N.Child(I).NodeType = 'kThen' then Break
        else if N.Child(I).NodeType <> 'kIf' then Cond:= N.Child(I);
      Ex:= FindCall(Cond, True);
      if not Ex.IsNull then
        for I:= 0 to N.ChildCount - 1 do
        begin
          Branch:= N.Child(I);
          if (Branch.NodeType = 'kIf') or (Branch.NodeType = 'kThen') or
             (Branch.NodeType = 'kElse') then Continue;
          if Branch.StartByte < Cond.EndByte then Continue; { the condition itself }
          { SINGLE-STATEMENT BRANCHES ONLY, which is the note's own stated design
            ("keeping the match within one statement is what makes this precise
            rather than noisy") and is here because the wider form measured
            noisy. DRagLint.CLI.pas:20433 redirects stdout to the null device --
            `AssignFile(Output, 'NUL'); Rewrite(Output);` -- inside a try inside
            a multi-statement branch, and got paired with an unrelated
            TDirectory.Exists in the condition far above it. Rewriting the NUL
            device destroys nothing.

            KNOWN LIMITATION, named rather than hidden: `if Exists(F) then begin
            TFile.Delete(F); end;` is a genuine instance and is NOT matched. The
            block form is where an incidental destructive call is most likely to
            be unrelated to the stat, and a false ERROR on correct code costs
            more here than a missed one. }
          if Branch.NodeType = 'block' then Continue;
          De:= FindCall(Branch, False, {AIntoClosures=}True); { if not Exists(F) then Synchronize(procedure ..): the stat decides about the act in there }
          if (not De.IsNull) and (IsBenignGatedCall(N, De) or RunsOnlyWhenFound(N, Cond, Branch, Ex)) then Break;
          if not De.IsNull then
          begin
            Emit(De, Format('Destructive call %s is gated on %s -- a failed stat (a network blip, ' +
                            'a permission change) answers False, takes this branch, destroys data ' +
                            'and returns success. Act first and read the OS error instead.',
                            [CalleeText(De), CalleeText(Ex)]));
            Handled:= True;
            Break;
          end;
        end;
    end;

    { Pattern 2 -- ONE expression carrying both, e.g.
      `Result := (not TFile.Exists(X)) or SafeDelete(X, E);`
      Skipped when the if arm above already reported, so a single site is never
      counted twice. }
    if (not Handled) and ((N.NodeType = 'assignment') or (N.NodeType = 'statement')) then
    begin
      Ex:= FindCall(N, True);
      De:= FindCall(N, False);
      if (not Ex.IsNull) and (not De.IsNull) then
        Emit(De, Format('%s is short-circuited by %s in one expression -- a failed stat answers ' +
                        'False, the destructive call never runs, and the result still reads as ' +
                        'success.', [CalleeText(De), CalleeText(Ex)]));
    end;

    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  try
    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.CyclomaticOf(const ABody: TTSNode): Integer;
begin
  Result:= 1 + CyclomaticCountDecisions(ABody);
end;

class function TAstChecker.CheckCyclomaticComplexity(const AFile: string): TArray<TLintFinding>;
begin
  Result:= CheckCyclomaticComplexity(AFile, 15);   // historic default
end;

class function TAstChecker.CheckCyclomaticComplexity(const AFile: string; AMaxComplexity: Integer): TArray<TLintFinding>;
var
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

  procedure Visit(const N: TTSNode);
  var
    I, CC     : Integer ;
    Hdr, Body : TTSNode ;
    P         : TTSPoint;
    F         : TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.NodeType = 'defProc' then
    begin
      Body:= N.ChildByField('body');
      CC:= CyclomaticOf(Body); // v(ADP2 T3): shared formula (was: 1 + CountDecisions(Body))
      var Counted: Integer:= if CC > AMaxComplexity then CC - CyclomaticGroupedArms(Body) else CC; { 2.18: a group of one-statement arms is one decision }
      if Counted > AMaxComplexity then
      begin
        Hdr:= N.ChildByField('header');
        if Hdr.IsNull then Hdr:= N;
        P:= Hdr.StartPoint;
        F:= Default(TLintFinding);
        F.RuleId  := 'cyclomatic-complexity';
        F.Severity:= 'info';
        var Grouped: string:= if Counted = CC then '' else Format('; %d when each group of one-statement arms counts once', [Counted]);
        F.Message := Format('Routine has cyclomatic complexity %d (max %d%s) -- consider extracting sub-routines.', [CC, AMaxComplexity, Grouped]);
        F.Metric  := CC;      { binds a dl:ok review to the score it was granted for }
        F.FilePath:= AFile;
        F.StartLine:= Integer(P.Row   ) + 1;
        F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
        F.EndLine:= F.StartLine;
        F.EndCol := F.StartCol + 1;
        Findings.Add(F);
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Findings:= TList<TLintFinding>.Create;
  try

    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckCognitiveComplexity(const AFile: string): TArray<TLintFinding>;
begin
  Result:= CheckCognitiveComplexity(AFile, 25);   // default limit (cognitive scores higher than cyclomatic)
end;

class function TAstChecker.CheckCognitiveComplexity(const AFile: string; AMaxScore: Integer): TArray<TLintFinding>;
var
  PF      : TParsedFile        ;
  Findings: TList<TLintFinding>;

  { SonarSource-style: each control-flow structure adds 1 + its nesting depth;
    each boolean operator (and/or/xor) adds 1 (no nesting). Nested routines are
    scored separately (recursion stops at a nested defProc). An `else if` is a
    hybrid increment: +1 with NO nesting increment (the Sonar spec), so a flat
    N-arm ladder costs about N, not 1+2+..+N (INBOX-cognitive-else-if-chain).
    An if-EXPRESSION (exprIf, 1.52 GA-1) scores like the statement form, and its
    else-if arm is the same hybrid increment. }
  function Score(const N: TTSNode; ANest: Integer; AElseIf: Boolean = False): Integer;
  var I: Integer; K: string; AfterElse: Boolean; C: TTSNode;
  begin
    Result:= 0;
    if N.IsNull then Exit;
    K:= N.NodeType;
    if K = 'defProc' then Exit;
    if MatchStr(K, ['if', 'ifElse', 'exprIf', 'while', 'for', 'repeat', 'case', 'exceptionHandler']) then
    begin
      Result:= 1 + (if AElseIf then 0 else ANest);
      AfterElse:= False;
      for I:= 0 to N.ChildCount - 1 do
      begin
        C:= N.Child(I);
        // else-if: same nesting as its parent if
        Result:= Result + (if AfterElse and MatchStr(C.NodeType, ['if', 'ifElse', 'exprIf']) then Score(C, ANest, True) else Score(C, ANest + 1));
        AfterElse:= C.NodeType = 'kElse';
      end;
      Exit;
    end;
    if (K = 'kAnd') or (K = 'kOr') or (K = 'kXor') then Result:= 1;
    for I:= 0 to N.ChildCount - 1 do Result:= Result + Score(N.Child(I), ANest);
  end;

  procedure Visit(const N: TTSNode);
  var
    I, CC     : Integer ;
    Hdr, Body : TTSNode ;
    P         : TTSPoint;
    F         : TLintFinding;
  begin
    if N.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@150f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,150,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.NodeType = 'defProc' then
    begin
      Body:= N.ChildByField('body');
      CC:= Score(Body, 0);  // dl:ok duplicate-code@c7a5 -- REVIEWED 2026-11-21 SLZ-S04: 156 tokens; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
      if CC > AMaxScore then
      begin
        Hdr:= N.ChildByField('header');
        if Hdr.IsNull then Hdr:= N;
        P:= Hdr.StartPoint;
        F:= Default(TLintFinding);
        F.RuleId  := 'cognitive-complexity';
        F.Severity:= 'info';
        F.Message := Format('Routine cognitive complexity %d (max %d) -- deeply nested / branchy control flow is hard to follow; flatten or extract sub-routines.', [CC, AMaxScore]);
        F.Metric  := CC;      { binds a dl:ok review to the score it was granted for }
        F.FilePath:= AFile;
        F.StartLine:= Integer(P.Row   ) + 1;
        F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
        F.EndLine:= F.StartLine;
        F.EndCol := F.StartCol + 1;
        Findings.Add(F);
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  end; // procedure

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Findings:= TList<TLintFinding>.Create;
  try
    Visit(PF.Tree.RootNode);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
  end;
end; // function

class function TAstChecker.CheckVirtualInConstructor(const AFile: string; const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>;
const
  SELF_DOT = 'self.'; { a set key 'self.value': only Self.Value means the method, the bare name is a parameter or local }
var
  Src        : TBytes                                          ;
  PF      : TParsedFile        ;
  Findings   : TList<TLintFinding>                             ;
  VirtByClass: TDictionary<string, TDictionary<string, Boolean>>;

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

  { True if the subtree declares a virtual/dynamic/override attribute. }
  function HasVirtualAttr(const N: TTSNode): Boolean;
  var
    I: Integer;
    K: string ;
  begin
    Result:= False;
    if N.IsNull then Exit;
    K:= N.NodeType;
    if (K = 'kVirtual') or (K = 'kDynamic') or (K = 'kOverride') then Exit(True);
    for I:= 0 to N.ChildCount - 1 do
      if HasVirtualAttr(N.Child(I)) then Exit(True);
  end;

  function HasChildOfType(const N: TTSNode; const AType: string): Boolean;
  begin
    Result:= False;
    for var I: Integer:= 0 to N.ChildCount - 1 do
      if N.Child(I).NodeType = AType then Exit(True);
  end;

  { Add the names of virtually-dispatched methods declared directly in ADeclClass; the value says "is a function". }
  procedure CollectClassMethods(const ADeclClass: TTSNode; const ASet: TDictionary<string, Boolean>);

    procedure Walk(const N: TTSNode);
    var
      I       : Integer;
      NameNode: TTSNode;
      MName   : string ;
    begin
      if N.IsNull then Exit;
      if N.NodeType = 'declProc' then
      begin
        { 2.8 PREC28-B: a constructor that delegates to a sibling constructor (Create(nil);) is the way to share
          set-up, no early dispatch into a half-built descendant }
        if HasVirtualAttr(N) and not HasChildOfType(N, 'kConstructor') then
        begin
          NameNode:= N.ChildByField('name');
          if (not NameNode.IsNull) and (NameNode.NodeType = 'identifier') then
          begin
            MName:= LowerCase(NodeStr(NameNode));
            if MName <> '' then ASet.AddOrSetValue(MName, HasChildOfType(N, 'kFunction'));
          end;
        end;
        Exit; { a method decl has no virtual methods of its own nested below }
      end;
      for I:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
    end; // procedure

  begin
    Walk(ADeclClass);
  end; // procedure

  { Pass 1: map each class name (lower) -> set of its virtual method names (lower). }
  procedure CollectClasses(const N: TTSNode);  // dl:ok deep-nesting@b48b -- REVIEWED 2026-11-21 SLZ-S04: 6 deep; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    I, K              : Integer ;
    NameNode, TypeNode: TTSNode ;
    CName             : string  ;
    Setm              : TDictionary<string, Boolean>;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'declType' then
    begin
      NameNode:= N.ChildByField('name');
      TypeNode:= N.ChildByField('type');
      if (not NameNode.IsNull) and (not TypeNode.IsNull) then
        for K:= 0 to TypeNode.ChildCount - 1 do
          if TypeNode.Child(K).NodeType = 'declClass' then
          begin
            CName:= LowerCase(NodeStr(NameNode));
            if CName <> '' then
            begin
              if not VirtByClass.TryGetValue(CName, Setm) then
              begin
                Setm:= TDictionary<string, Boolean>.Create;
                VirtByClass.Add(CName, Setm);
              end;
              CollectClassMethods(TypeNode.Child(K), Setm);
            end;
            Break;
          end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CollectClasses(N.NamedChild(I));
  end; // procedure

  { 2.9: Self.Value still means the method where a parameter or local variable is named Value, see DropOwnNames. }
  function IsVirtual(const AName: string; AThroughSelf: Boolean; const ASet: TDictionary<string, Boolean>; out AIsFunc: Boolean): Boolean;
  begin
    Result:= ASet.TryGetValue(LowerCase(AName), AIsFunc) or (AThroughSelf and ASet.TryGetValue(SELF_DOT + LowerCase(AName), AIsFunc));
  end;

  { The type text of the first declaration of the kind AKind below N that names AName; '' without one. }
  function DeclaredTypeText(const N: TTSNode; const AKind, AName: string): string;
  begin
    Result:= '';
    if N.NodeType = AKind then
    begin
      var Ty: TTSNode:= N.ChildByField('type');
      if Ty.IsNull then Exit;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do
        if (N.NamedChild(I).NodeType = 'identifier') and (N.NamedChild(I).StartByte < Ty.StartByte) and SameText(NodeStr(N.NamedChild(I)), AName) then
          Exit(Trim(NodeStr(Ty)));
      Exit;
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if Result = '' then Result:= DeclaredTypeText(N.NamedChild(I), AKind, AName);
  end;

  { 2.8 PREC28-B: FPicture.OnProgress := Progress stores the method, it does not call it: a procedure has no value
    to assign. A function name on the right side is a call. The same for an argument: Register(Handle). }
  function IsMethodReference(const M: TTSNode; const ASet: TDictionary<string, Boolean>): Boolean;
  var
    Up    : TTSNode;
    Name  : string ;
    IsFunc: Boolean;
  begin
    Result:= False;
    if (M.NodeType <> 'identifier') and (M.NodeType <> 'exprDot') then Exit;
    Up:= M.Parent;
    if Up.IsNull then Exit;
    if Up.NodeType = 'assignment' then
    begin
      if Up.ChildByField('rhs').StartByte <> M.StartByte then Exit;
      { FParser.OnGetVariable := GetVariable: an event takes the function itself.
        2.9: OnHandQty := CalcQty, both of type Integer, calls it }
      var Target: string:= Trim(NodeStr(Up.ChildByField('lhs')));
      if TRegEx.IsMatch(Target, '(^|\.)F?On[A-Z]\w*$') then
      begin
        var Held: string:= DeclaredTypeText(PF.Tree.RootNode, 'declField', Target.Substring(Target.LastIndexOf('.') + 1));
        Name:= NodeStr(M);
        Exit((Held = '') or not SameText(Held, DeclaredTypeText(PF.Tree.RootNode, 'declProc', Name.Substring(Name.LastIndexOf('.') + 1))));
      end;
    end
    else if Up.NodeType <> 'exprArgs' then Exit;
    Name:= LowerCase(NodeStr(M));
    var ThroughSelf: Boolean:= Name.StartsWith(SELF_DOT);
    if ThroughSelf then Name:= Name.Substring(Length(SELF_DOT));
    Result:= IsVirtual(Name, ThroughSelf, ASet, IsFunc) and not IsFunc;
  end;

  { Flag any virtually-dispatched self-call inside a constructor body. }
  procedure FlagCalls(const M: TTSNode; const ASet: TDictionary<string, Boolean>);
  var
    I        : Integer    ;
    Lhs, Rhs : TTSNode    ;
    P        : TTSPoint   ;
    F        : TLintFinding;
    IsFunc   : Boolean    ;
  begin
    if M.IsNull or (Findings.Count >= 200) then Exit;  // dl:ok large-magic-number@d16f -- REVIEWED 2026-11-21 SLZ-S04: literal 200,2026,11,21; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if (M.NodeType = 'defProc') or (M.NodeType = 'inherited') then Exit; { nested routine / static ancestor call }
    if IsMethodReference(M, ASet) then Exit;
    if M.NodeType = 'exprDot' then
    begin
      Lhs:= M.ChildByField('lhs');
      Rhs:= M.ChildByField('rhs');
      if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') and SameText(NodeStr(Lhs), 'Self') and  // dl:ok boolean-expression-complexity@9012 -- REVIEWED 2026-11-21 SLZ-S04: 5 and/or/xor operators; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
         (not Rhs.IsNull) and (Rhs.NodeType = 'identifier') and IsVirtual(NodeStr(Rhs), True, ASet, IsFunc) then
      begin
        P:= Rhs.StartPoint;
        F:= Default(TLintFinding);
        F.RuleId  := 'virtual-method-in-constructor';
        F.Severity:= 'warning';
        F.Message := Format('Constructor calls virtual/dynamic method "%s" -- it dispatches to a descendant override whose fields are not yet initialised. Move the call out of the constructor or make the method non-virtual.', [NodeStr(Rhs)]);
        F.FilePath:= AFile;
        F.StartLine:= Integer(P.Row   ) + 1;
        F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
        F.EndLine:= F.StartLine;
        F.EndCol := F.StartCol + Length(NodeStr(Rhs));
        Findings.Add(F);
      end;
      FlagCalls(Lhs, ASet); { receiver may itself contain a call; member name (rhs) is not a self-call }
      Exit;
    end;
    if M.NodeType = 'identifier' then
    begin
      if ASet.ContainsKey(LowerCase(NodeStr(M))) then
      begin
        P:= M.StartPoint;
        F:= Default(TLintFinding);
        F.RuleId  := 'virtual-method-in-constructor';
        F.Severity:= 'warning';
        F.Message := Format('Constructor calls virtual/dynamic method "%s" -- it dispatches to a descendant override whose fields are not yet initialised. Move the call out of the constructor or make the method non-virtual.', [NodeStr(M)]);
        F.FilePath:= AFile;
        F.StartLine:= Integer(P.Row   ) + 1;
        F.StartCol := TAstParseCache.CharCol(AFile, P); { 1.52 BK-COLS2: character column }
        F.EndLine:= F.StartLine;
        F.EndCol := F.StartCol + Length(NodeStr(M));
        Findings.Add(F);
      end;
      Exit;
    end;
    for I:= 0 to M.NamedChildCount - 1 do FlagCalls(M.NamedChild(I), ASet);
  end; // procedure

  { Adds a virtual method the index knows, of the class or an ancestor: no constructor, and the value says "is a
    function" (a result type behind the parameters). }
  procedure AddFromStore(const AClass, AMethod: string; const ASet: TDictionary<string, Boolean>);
  begin
    if ASet.ContainsKey(AMethod) then Exit;
    var Owner: Int64:= AStore.ResolveTypeNameToClass(AClass, AFileId).Id;
    var Method: TSymbol:= AStore.FindChildSymbolByName(Owner, AMethod);
    if Method.Id <= 0 then
      for var Up: TTypeAncestor in AStore.GetTransitiveAncestors(Owner) do
      begin
        if Up.Resolved then Method:= AStore.FindChildSymbolByName(Up.SymbolId, AMethod);
        if Method.Id > 0 then Break;
      end;
    if Method.Kind = skConstructor then Exit;
    var AfterParams: string:= Method.Signature.Substring(Method.Signature.LastIndexOf(')') + 1);
    ASet.AddOrSetValue(AMethod, (Method.Id <= 0) or AfterParams.Contains(':'));
  end;

  { 2.8 PREC28-B: in Create(const Value: string) the word Value is the parameter, not the virtual method of that name; the
    same for a local variable. 2.9: Self.Value stays the method, so the name is kept in that spelling. }
  procedure DropOwnNames(const N: TTSNode; const ASet: TDictionary<string, Boolean>);
  var
    IsFunc: Boolean;
  begin
    if N.IsNull or (N.NodeType = 'block') then Exit;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if MatchStr(N.NodeType, ['declArg', 'declVar']) then
      begin
        var Own: string:= LowerCase(NodeStr(N.NamedChild(I)));
        if (N.NamedChild(I).NodeType = 'identifier') and ASet.TryGetValue(Own, IsFunc) then
        begin
          ASet.Remove(Own);
          ASet.AddOrSetValue(SELF_DOT + Own, IsFunc);
        end;
      end
      else if N.NamedChild(I).NodeType <> 'defProc' then DropOwnNames(N.NamedChild(I), ASet);
  end;

  { The names used below N. }
  procedure CollectNames(const N: TTSNode; const ANames: TDictionary<string, Boolean>);
  begin
    if N.NodeType = 'identifier' then ANames.AddOrSetValue(LowerCase(NodeStr(N)), True);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do CollectNames(N.NamedChild(I), ANames);
  end;

  { The virtual methods the index knows for AClass and its ancestors, as far as ABody names them. One question to the index per
    ancestor for each method: a control has hundreds of them, a constructor names a few. }
  procedure AddNamedFromStore(const AClass: string; const ABody: TTSNode; const ASet: TDictionary<string, Boolean>);
  begin
    if (AStore = nil) or ABody.IsNull then Exit;
    var Named: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      CollectNames(ABody, Named);
      for var Vn: string in AStore.GetVirtualMethodsIncludingAncestors(AClass, AFileId) do
        if Named.ContainsKey(LowerCase(Vn)) then AddFromStore(AClass, LowerCase(Vn), ASet);
    finally
      Named.Free;
    end;
  end;

  { Pass 2: walk constructor implementations, resolve their class's virtual set. }
  procedure CheckCtors(const N: TTSNode);  // dl:ok deep-nesting@b3f1 -- REVIEWED 2026-11-21 SLZ-S04: 7 deep; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  var
    I              : Integer;
    Hdr, NameNode  : TTSNode;
    Lhs, Body      : TTSNode;
    CName          : string ;
    IsCtor         : Boolean;
    Setm           : TDictionary<string, Boolean>;
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'defProc' then
    begin
      Hdr:= N.ChildByField('header');
      if not Hdr.IsNull then
      begin
        IsCtor:= False;
        for I:= 0 to Hdr.ChildCount - 1 do
          if Hdr.Child(I).NodeType = 'kConstructor' then begin IsCtor:= True;
          Break; end;
        if IsCtor then
        begin
          NameNode:= Hdr.ChildByField('name');
          if (not NameNode.IsNull) and (NameNode.NodeType = 'genericDot') then
          begin
            Lhs:= NameNode.ChildByField('lhs');
            if (not Lhs.IsNull) and (Lhs.NodeType = 'identifier') then
            begin
              CName:= LowerCase(NodeStr(Lhs));
              { Effective virtual set = this class's own virtuals (from the file
                AST) UNION, when a store is present, the inherited virtuals from
                cross-unit ancestors. So a ctor calling an ancestor-declared
                virtual is caught even though it is not declared in this file. }
              var Eff:= TDictionary<string, Boolean>.Create;
              try
                if VirtByClass.TryGetValue(CName, Setm) then
                  for var Kn in Setm.Keys do Eff.AddOrSetValue(Kn, Setm[Kn]);
                AddNamedFromStore(NodeStr(Lhs), N.ChildByField('body'), Eff);
                DropOwnNames(N, Eff);
                if Eff.Count > 0 then
                begin
                  Body:= N.ChildByField('body');
                  if not Body.IsNull then FlagCalls(Body, Eff);
                end;
              finally
                Eff.Free;
              end;
            end;
          end;
        end;
      end;
    end;
    for I:= 0 to N.NamedChildCount - 1 do CheckCtors(N.NamedChild(I));
  end; // procedure

var
  Inner: TDictionary<string, Boolean>;
begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;
  Findings:= TList<TLintFinding>.Create;
  VirtByClass:= TDictionary<string, TDictionary<string, Boolean>>.Create;
  try

    if PF.Tree <> nil then
    begin
      CollectClasses(PF.Tree.RootNode);
      CheckCtors   (PF.Tree.RootNode);
    end;
    Result:= Findings.ToArray;
  finally
    for Inner in VirtByClass.Values do Inner.Free;
    VirtByClass.Free;
    Findings.Free;
  end;
end; // function

initialization
  BuildKeywordSet; { 1.71 PARWALK: built once at start, so no two threads race the lazy build in IsKeyword }

finalization
GKeywordSet.Free;
GKeywordSet:= nil;

end.
