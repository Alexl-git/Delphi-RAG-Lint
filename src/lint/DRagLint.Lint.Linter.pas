unit DRagLint.Lint.Linter;

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Types
  , System.Generics.Collections
  , TreeSitter
  , TreeSitterLib
  , DRagLint.Core  .Model
  , DRagLint.Lint  .QueryRules
  , DRagLint.Lint  .BodyShape
  , DRagLint.Lint  .ReviewMarker { REVIEW_MARK -- a tool-written marker is not a hand-written inline comment }  // dl:ok unused-unit-in-uses@5d1e -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  ;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// Used by: declaration (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics (DRagLint.LSP.Completion.pas), declaration (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.EnsureLinter (DRagLint.LSP.Server.pas), declaration (DRagLint.MCP.Server.pas) (+1 more)
  /// Used in units: DRagLint.LSP.Completion, DRagLint.LSP.Server, DRagLint.MCP.Server
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  { STAGE 1 of exception-class-unit. A candidate is a class someone already
    raises with a literal message; a site is a bare `raise Exception.Create(...)`
    waiting to be told which candidate covers it. Both are harvested from the
    AST during the parse the linter already does. }
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.ExceptionUnitWriter.pas), declaration (DRagLint.Lint.Linter.pas), DRagLint.Lint.ExceptionUnitWriter.PlanExceptionEntries (DRagLint.Lint.ExceptionUnitWriter.pas), DRagLint.Lint.Linter.TLinter.AddHarvest (DRagLint.Lint.Linter.pas), DRagLint.Lint.Linter.TLinter.HarvestExceptions (DRagLint.Lint.Linter.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Lint.ExceptionUnitWriter, DRagLint.Lint.Linter, DRagLint.Lint.ScanShard</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragExcCand = record
    ClsName: string; { the exception class raised, e.g. EInvoiceNotFound }
    Msg    : string; { its message, NORMALIZED                          }
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.ExceptionUnitWriter.pas), declaration (DRagLint.Lint.Linter.pas), DRagLint.Lint.ExceptionUnitWriter.PlanExceptionEntries (DRagLint.Lint.ExceptionUnitWriter.pas), DRagLint.Lint.Linter.TLinter.AddHarvest (DRagLint.Lint.Linter.pas), DRagLint.Lint.Linter.TLinter.HarvestExceptions (DRagLint.Lint.Linter.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Lint.ExceptionUnitWriter, DRagLint.Lint.Linter, DRagLint.Lint.ScanShard</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragExcSite = record
    FilePath: string ;
    Line    : Integer;
    Col     : Integer;
    Msg     : string ; { the bare raise's static message, NORMALIZED }
    Raw     : string ; { the SAME message, VERBATIM -- see below      }
  end;
  { THE KEY AND THE NAME NEED DIFFERENT INPUTS, and conflating them was a
    real defect here, not a hypothetical. Msg is normalized: lowercased,
    punctuation replaced by spaces, stopwords dropped -- exactly right for
    deciding whether two messages are THE SAME ERROR. Feed that to the class
    NAMER and every distinction it depends on has already been destroyed:
    casing (EConvertsidtostringsidFailed), the colon that marks a context
    prefix (ETblueprint4ModelAssignactivefieldvalue), and the apostrophe in
    can't. So the site carries BOTH, and DeriveExceptionClassName takes Raw.
    The key stays maximally discriminating; the name is cosmetic and its
    collisions are settled by a numeric suffix. }

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]declaration (DRagLint.LSP.Completion.pas) ?, [drag-lint]declaration (DRagLint.LSP.Context.pas) ?, [drag-lint]declaration (DRagLint.LSP.Proxy.Merge.pas) ?, [drag-lint]declaration (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.LintJobs.ScanInProcesses (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TakeOver (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TLintWorker.StartScan (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintRun.BuildExceptionRewriteEdits (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/3 (DRagLint.LSP.Completion.pas) ?,
  /// [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.EnsureLinter (DRagLint.LSP.Proxy.Merge.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.EnsureLinter (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.LSP.Server.TLspServerContextAdapter.Linter (DRagLint.LSP.Server.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.LintJobs, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.LSP.Context, [drag-lint]DRagLint.LSP.Proxy.Merge, [drag-lint]DRagLint.LSP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLinter = class
    strict private
      { See the WalkFilter property. nil = no scoping, which is every caller
        except the scoped directory walk. }
      FWalkFilter: TPredicate<string>;
      FLanguage  : PTSLanguage                                             ;
      FQueryRules: TArray<TQueryRule>                                      ;
      { exception-class-unit stage 1. FExcUnit = '' means the feature is OFF and
        HarvestExceptions never runs, so a project that has not opted in pays
        nothing. Plain arrays rather than dictionaries: these hold tens of
        entries on a real project (64 distinct messages measured on ORM3), the
        lookup is linear over that once per finding, and an array needs no
        construction in Create or teardown in Destroy. }
      FExcUnit   : string                                                  ;
      FExcCand   : TArray<TDragExcCand>                                    ;
      FExcSites  : TArray<TDragExcSite>                                    ;
      { See the OnlyRuleId property. '' = run every rule (every caller that
        does not set it). }
      FOnlyRuleId: string                                                  ;
      { See the DisabledRuleIds property. Empty = nothing switched off. }
      FDisabledRuleIds: TArray<string>                                         ;
      FBodyRule: TBodyRule; { see the BodyRule property }
      FManyFiles: Boolean                                                  ; { see the ManyFiles property }
      FBatch    : TQueryBatch                                              ; { the merged queries of a ManyFiles run, made at its first unit }
      { True when a run narrowed to FOnlyRuleId wants ARuleId computed and
        FDisabledRuleIds does not switch it off. }
      /// <summary><!-- drag-lint:auto sum -->True when a run narrowed to FOnlyRuleId
      /// wants ARuleId computed and FDisabledRuleIds does not switch it off.</summary>
      /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.Lint.Linter.TLinter.QueryRulesFor (DRagLint.Lint.Linter.pas), DRagLint.Lint.Linter.TLinter.WantsPascal (DRagLint.Lint.Linter.pas)</para>
      /// <para>Calls: System.StrUtils.MatchText, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1</para>
      /// <para>Reads: FDisabledRuleIds, FOnlyRuleId</para>
      /// <seealso cref="System.StrUtils.MatchText"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="System.SysUtils.Trim"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Wants(const ARuleId: string): Boolean;
      { v165 LAZYQ: the .scm rules a file with text ASource runs, in load order. }
      /// <summary><!-- drag-lint:auto sum -->v165 LAZYQ: the .scm rules a file with text
      /// ASource runs, in load order.</summary>
      /// <param name="ASource"><!-- drag-lint:auto type -->const TBytes</param>
      /// <returns><!-- drag-lint:auto type -->TArray&lt;TQueryRule&gt;</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas)</para>
      /// <para>Calls: DRagLint.Lint.Linter.TLinter.Wants, System.SysUtils.LowerCase/1, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.TStringHelper.Contains/1</para>
      /// <para>Reads: FQueryRules</para>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.Wants"/>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetString"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function QueryRulesFor(const ASource: TBytes): TArray<TQueryRule>;
      /// <summary>The first literalString inside the argument list
      /// is taken deliberately: for `Create('Disk quota exceeded on ' + S)` that is the
      /// STATIC PREFIX, which is what a class name can be derived from. Ruling 2 (exactly
      /// where the literal ends and the runtime data begins) is still open and gates
      /// stage 3, not this.</summary>
      /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
      /// <param name="ASource"><!-- drag-lint:auto type -->const TBytes</param>
      /// <param name="AColSource">1.52 BK-TAILS-ENG: the bytes before preprocessing (same length as ASource); the site column is counted on them, so it matches the raise-bare-exception finding's column.</param>
      /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.Lint.Linter.TLinter.HarvestExceptions (DRagLint.Lint.Linter.pas), DRagLint.Lint.Linter.TLinter.HarvestFile (DRagLint.Lint.Linter.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.Utf8ByteColToCharCol, DRagLint.Lint.Linter.NodeText, DRagLint.Lint.Linter.NormalizeExcMessage, DRagLint.Lint.Linter.TLinter.HarvestExceptions, DRagLint.Lint.Linter.TLinter.HarvestExceptions.FirstLiteralString, DRagLint.Lint.Linter.UnquotePascalString, Integer, System.SysUtils.SameText/2, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte, TreeSitter.TTSNodeHelper.StartPoint</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 62 lines (full implementation)</para>
      /// <para>Reads: FExcSites, FExcCand   Writes: FExcSites, FExcCand</para>
      /// <para>Recursive</para>
      /// <seealso cref="DRagLint.Core.Encoding.Utf8ByteColToCharCol"/>
      /// <seealso cref="DRagLint.Lint.Linter.NodeText"/>
      /// <seealso cref="DRagLint.Lint.Linter.NormalizeExcMessage"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.HarvestExceptions.FirstLiteralString"/>
      /// <seealso cref="DRagLint.Lint.Linter.UnquotePascalString"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HarvestExceptions(const ANode: TTSNode; const ASource, AColSource: TBytes; const AFilePath: string);
      /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->TArray&lt;TLintFinding&gt;</returns>
      /// <exception cref="ETreeSitterException"><!-- drag-lint:auto exc -->via TreeSitter.TTSParser.SetLanguage: Failed to set parser language to 0x%p</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.Linter.TLinter.LintFile (DRagLint.Lint.Linter.pas), DRagLint.Lint.Linter.TLinter.LintFolder (DRagLint.Lint.Linter.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Core.Encoding.TSourceFile.Report, DRagLint.Core.FormText.IsBinaryForm, DRagLint.Core.FormText.ReadFormBytes, DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess, DRagLint.Lint.Linter.CheckDfmCredentials, DRagLint.Lint.Linter.CollectDfmParseErrors, DRagLint.Lint.Linter.EmptyBranchIsCommented (+36 more)</para>
      /// <para>Complexity: 38 (cyclomatic, outer body), 191 lines (full implementation)</para>
      /// <para>Reads: FOnlyRuleId, FDisabledRuleIds, FLanguage, FExcUnit, FManyFiles, FBatch, FQueryRules   Writes: FBatch</para>
      /// <para>Catches: ETreeTooDeep (swallowed); Exception (re-raise); Exception (swallowed)</para>
      /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.Report"/>
      /// <seealso cref="DRagLint.Core.FormText.IsBinaryForm"/>
      /// <seealso cref="DRagLint.Core.FormText.ReadFormBytes"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function CheckFileImpl(const AFilePath: string): TArray<TLintFinding>;
    public
      /// <summary>Constructor of the linter.</summary>
      /// <param name="ARulesDir"><!-- drag-lint:auto type -->const string = ''</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.BuildExceptionRewriteEdits (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.EnsureLinter (DRagLint.LSP.Proxy.Merge.pas) (+1 more)</para>
      /// <para>Calls: DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadDeferred, DRagLint.Parser.Delphi13.tree_sitter_delphi13, ParamStr</para>
      /// <para>constructor</para>
      /// <para>Reads: FLanguage   Writes: FLanguage, FQueryRules</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadDeferred"/>
      /// <seealso cref="DRagLint.Parser.Delphi13.tree_sitter_delphi13"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.AddHarvest"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.CheckFileImpl"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.DefaultDisabledRuleIds"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const ARulesDir: string = '');
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Reads: FBatch, FQueryRules</para>
      /// <para>Pure</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.AddHarvest"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.CheckFileImpl"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.Create"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.DefaultDisabledRuleIds"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.EnrichExceptionFindings"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <summary>Lints a single file, dispatching by extension. A <c>.dfm</c> is parsed
      /// with the tree-sitter DFM grammar and only genuine grammar errors surface (as
      /// 'parser-error'); any other extension is parsed with the Pascal grammar and run
      /// through the built-in walks plus the external <c>.scm</c> query rules.</summary>
      /// <param name="AFilePath">Path to an existing file.</param>
      /// <returns>All findings for the file; empty array if clean.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>Calls: DRagLint.Lint.Linter.TLinter.CheckFileImpl</para>
      /// <para>Returns: CheckFileImpl(AFilePath)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.CheckFileImpl"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.AddHarvest"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.Create"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.DefaultDisabledRuleIds"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LintFile(const AFilePath: string): TArray<TLintFinding>                          ;
      /// <summary>Names the unit that owns the project's exception classes,
      /// enabling stage 1 of exception-class-unit. Set it BEFORE linting; empty
      /// (the default) disables the harvest entirely.</summary>
      property ExceptionsUnit: string read FExcUnit write FExcUnit;  // dl:ok property-accessor-name@cca9 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
      /// <summary>Rewrites every raise-bare-exception finding to name the
      /// existing exception class whose message covers it, or to say plainly
      /// that none does.</summary>
      /// <param name="AFindings">Findings for the WHOLE run; modified in place.</param>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// Must be called after every file has been linted and while the
      /// linter is still alive: a class's message routinely lives in a different
      /// unit from the bare raise, so no per-file answer can be correct. No-op
      /// when ExceptionsUnit is empty.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: DRagLint.Lint.ExceptionNaming.DeriveExceptionClassName, DRagLint.Lint.ExceptionNaming.UniqueExceptionClassName, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
      /// <para>Complexity: 16 (cyclomatic, outer body), 84 lines (full implementation)</para>
      /// <para>Reads: FExcUnit, FExcCand, FExcSites</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Lint.ExceptionNaming.DeriveExceptionClassName"/>
      /// <seealso cref="DRagLint.Lint.ExceptionNaming.UniqueExceptionClassName"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure EnrichExceptionFindings(var AFindings: TArray<TLintFinding>);
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ARecursive"><!-- drag-lint:auto type -->Boolean = True</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed:
      /// All.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.Report, DRagLint.Lint.Linter.TLinter.CheckFileImpl, DRagLint.Lint.RuleGuard.NoteRuleSkipped, FWalkFilter, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
      /// <para>Reads: FWalkFilter</para>
      /// <para>Catches: ESettingsUnreadable (re-raise); ESourceUnreadable (empty); Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.Report"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.CheckFileImpl"/>
      /// <seealso cref="DRagLint.Lint.RuleGuard.NoteRuleSkipped"/>
      /// <seealso cref="System.Generics.Collections.TList.Add"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LintFolder(const APath: string; ARecursive: Boolean = True): TArray<TLintFinding>;
      /// <summary>Optional scope for the DIRECTORY WALK only: when assigned,
      /// LintFolder does not even PARSE a file for which this returns False.</summary>
      /// <remarks>
      /// The walk used to parse every *.pas it globbed and then discard the
      /// findings of files no project compiles -- 84 of 284 on ORM3 CLIENT, so
      /// 30% of the parse budget spent to produce output that was thrown away.
      /// The DROP is not new and is not what this changes; only the cost is.
      ///
      /// Caller-owned and caller-set. An explicit `lint &lt;file&gt;` must never
      /// assign it: the user naming a file is a different act from the tool
      /// finding one, and that path has to keep working for a file no index
      /// covers at all -- which is exactly what the IDE does through
      /// --stand-in-for.
      /// </remarks>
      property WalkFilter: TPredicate<string> read FWalkFilter write FWalkFilter;
      /// <summary>Set by a sweep over many files (lint-all) before the first LintFile: the query rules then run as
      /// TQueryBatch, a few tree walks per file instead of one per rule (2.0 LINTSPEED). Same findings, same
      /// order. False (the default) suits one small file: nothing is compiled twice. A large file runs as TQueryBatch
      /// whatever is set here (2.10).</summary>
      property ManyFiles: Boolean read FManyFiles write FManyFiles;
      /// <summary>Narrows EXECUTION to one rule id, or to a comma list of ids (v1511 B16,
      /// lint-all --rule a,b): when non-empty, only the .scm query rules with these ids and
      /// the built-in walks that emit them run,
      /// and a file none of them wants is not even parsed. Empty (the default)
      /// runs everything.</summary>
      /// <remarks>
      /// D17, 2026-09-23. `lint --rule X` and `lint-all --rule X` used to run
      /// every query over every file and filter the findings afterwards; the
      /// report was right and the cost was the whole catalogue. The caller
      /// still filters the RESULT -- this changes cost, not answers. Callers
      /// must leave it empty for a review-marker-* rule, which is computed from
      /// every other rule's findings (CLI LintNarrowRule).
      /// </remarks>
      property OnlyRuleId: string read FOnlyRuleId write FOnlyRuleId;
      /// <summary>Does this run want any query rule or built-in walk for a Pascal file? (2.9)</summary>
      /// <returns>False when LintFile would read the file and return nothing. Ask it after OnlyRuleId, DisabledRuleIds and
      /// ExceptionsUnit are set.</returns>
      function WantsPascal: Boolean;
      /// <summary>Rule ids switched off for this run (--disable, a config "disabled"
      /// entry or a rule_overrides entry): their .scm queries and built-in walks do
      /// not run, and a file no remaining rule wants is not even parsed. Empty (the
      /// default) switches nothing off.</summary>
      /// <remarks>
      /// DISABLEFIX-167. --disable used to filter the REPORT only: `lint &lt;file&gt;
      /// --disable &lt;every default-on rule&gt;` printed nothing and still ran the whole
      /// .scm catalogue (5.7 s of 8.7 s on a 2500-line unit). An explicitly
      /// disabled id is dropped by the report filter unconditionally
      /// (TLintConfig.ShouldKeep), so this changes cost, not answers. Caller-owned
      /// and caller-set, like OnlyRuleId.
      /// </remarks>
      property DisabledRuleIds: TArray<string> read FDisabledRuleIds write FDisabledRuleIds;
      /// <summary>Which bodies missing-begin-end reports: the complex ones (default), every single statement but a try or a case, or
      /// those that are a compound statement themselves (the settings bodies and thresholds.missing-begin-end).</summary>
      /// <remarks>Set by the caller from the lint settings of the run, before LintFile.</remarks>
      property BodyRule: TBodyRule read FBodyRule write FBodyRule;
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: Length(FQueryRules).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Reads: FQueryRules</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.AddHarvest"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.CheckFileImpl"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.Create"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.DefaultDisabledRuleIds"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ExternalRuleCount: Integer                                                       ;
      /// <summary>Rule ids of loaded .scm rules whose sidecar json declared
      /// "enabled": false (ship off-by-default). Findings from these are dropped
      /// downstream unless re-enabled via config "enabled" / --enable.</summary>
      /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>Reads: FQueryRules</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.AddHarvest"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.CheckFileImpl"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.Create"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.Destroy"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.EnrichExceptionFindings"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function DefaultDisabledRuleIds: TArray<string>                                          ;
      /// <summary>Parses AFilePath and harvests its raise sites and exception
      /// candidates, running NO rules.</summary>
      /// <param name="AFilePath">A .pas or .dpr on disk.</param>
      /// <remarks>
      /// <para>This is what `exceptions-sync` walks a project with. LintFile
      /// would give the same harvest, but it also executes 114 tree-sitter
      /// queries and every built-in AST check per file -- work whose findings
      /// the writer then throws away. The harvest is the only output that verb
      /// has, so it pays for the parse and nothing else.</para>
      /// <para>ACCUMULATES across calls, exactly as LintFile does: the whole
      /// point is a PROJECT-WIDE message set, because a stable unique name
      /// cannot be allocated from one file's view. Set ExceptionsUnit first --
      /// this is a no-op while it is empty, matching the LintFile path.</para>
      /// <para>A file that fails to read or parse is skipped in silence; a
      /// harvest is best-effort enrichment, and refusing to write the unit
      /// because one unrelated unit is malformed would be the wrong trade.</para>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.BuildExceptionRewriteEdits (DRagLint.CLI.LintRun.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess, DRagLint.Lint.Linter.TLinter.HarvestExceptions, Integer, Move, System.SysUtils.ExtractFileExt, System.SysUtils.SameText/2, TreeSitter.TTSParser.Create, TreeSitter.TTSParser.Parse, TreeSitter.TTSParser.SetLanguage, TreeSitter.TTSTree.RootNode</para>
      /// <para>Reads: FExcUnit, FLanguage</para>
      /// <para>Catches: Exception (empty)</para>
      /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
      /// <seealso cref="DRagLint.Lint.Linter.TLinter.HarvestExceptions"/>
      /// <seealso cref="System.SysUtils.ExtractFileExt"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HarvestFile(const AFilePath: string);
      /// <summary>Takes over what a scan process of lint-all --jobs harvested from one file.</summary>
      /// <param name="ASites">Its bare raises.</param>
      /// <param name="ACandidates">Its exception classes with a message.</param>
      /// <remarks>Call it in the order of the files: EnrichExceptionFindings depends on it.</remarks>
      procedure AddHarvest(const ASites: TArray<TDragExcSite>; const ACandidates: TArray<TDragExcCand>);
      /// <summary>Every bare `raise Exception.Create(...)` seen so far.</summary>
      /// <remarks>Read-only view for the exceptions-unit writer. Order is the
      /// order files were harvested in, and the writer depends on that: it is
      /// what makes suffix allocation reproducible for a given file list.</remarks>
      property ExcSites: TArray<TDragExcSite> read FExcSites;
      /// <summary>Exception classes already raised WITH a literal message.</summary>
      /// <remarks>Their names are taken, so the writer must not re-allocate
      /// them, and their messages are already covered -- neither needs a
      /// generated class.</remarks>
      property ExcCandidates: TArray<TDragExcCand> read FExcCand;  // dl:ok property-accessor-name@5fc6 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  end;

/// <summary>Ticks spent building the tree-sitter tree inside CheckFileImpl,
/// across every LintFile call so far. Diagnostic only.</summary>
/// <returns>Accumulated TStopwatch ticks; divide by TStopwatch.Frequency.</returns>
/// <remarks>
/// TLinter builds its OWN parser rather than sharing TAstParseCache
/// with the AST checks, so every file is parsed twice per lint-all. This
/// separates that parse from executing the .scm queries, because only the parse
/// half could be recovered by sharing the cache -- and the split had never been
/// measured. Not thread-safe; lint-all is single-threaded here.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <para>Returns: GLintParseTicks</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LinterParseTicks: Int64;
/// <summary>Number of files parsed by CheckFileImpl so far. Diagnostic only.</summary>
/// <returns>Call count, for the ms/file figure beside LinterParseTicks.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <para>Returns: GLintParseCount</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LinterParseCount: Int64;
/// <summary>Reduces a raise message to its IDENTITY: two messages sharing this
/// key are the same error and get one class.</summary>
/// <param name="AMsg">Message text, already unquoted.</param>
/// <returns>Lowercased, punctuation-stripped, specifier-blanked, stopword-free.</returns>
/// <remarks>
/// Interface-visible because the exceptions-unit writer re-derives the
/// key from the `//` comment it reads back out of the generated block -- that
/// comment IS the persisted message-to-name map. If the writer computed the key
/// any other way, a rerun would fail to recognise its own output and would
/// append a duplicate class on every run.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ExceptionUnitWriter.ParseExceptionBlock (DRagLint.Lint.ExceptionUnitWriter.pas), DRagLint.Lint.Linter.TLinter.HarvestExceptions (DRagLint.Lint.Linter.pas)</para>
/// <para>Calls: System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Split/2</para>
/// <para>Returns: string.Join(' ', Keep)</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 61 lines (full implementation)</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NormalizeExcMessage(const AMsg: string): string;

/// <summary>The dfm-hardcoded-credential findings of one text form file: a password property, or a 'Password=..' text in a
/// parameter list or connection string.</summary>
/// <param name="AFilePath">Full path of the .dfm; read from disk.</param>
/// <returns>Findings located in the form file; nil for a binary form or one without such a value.</returns>
/// <remarks>`lint X.dfm` runs the same check on its own tree; this is the entry for the form of a unit (lint X.pas, a folder, lint-all).</remarks>
function DfmCredentialFindings(const AFilePath: string): TArray<TLintFinding>;

implementation

uses
  System.Math,
  DRagLint.Core.Encoding,
  DRagLint.Core.FormText,
  DRagLint.Parser.Delphi13,
  DRagLint.Lint.ExceptionNaming,
  DRagLint.Lint.RuleGuard,
  DRagLint.Diagnostics.ParseCache,
  System.Diagnostics, { TStopwatch -- the parse-vs-query split below }
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  System.StrUtils; { MatchText -- DisabledRuleIds }

{ FPBATCH2 class 1 (v154): sql-injection-concat is a syntactic candidate generator
  (literal + identifier). It cannot see that the identifier only ever holds
  digits: F:= IntToStr(Id); Q.SQL.Text:= 'DELETE FROM T WHERE ID=' + F carries
  no text from outside, so there is nothing to parameterise. This post-filter
  drops a candidate only when EVERY operand of the whole + chain it starts is a
  string literal, sLineBreak, a named constant (SqlIsNamedConst), a quoting or
  number-printing call (SqlIsSanitised), a parameter every caller of a unit-private
  routine fills with such text (SqlCallersPassConstants), or a LOCAL of the
  enclosing routine whose EVERY assignment there is IntToStr(..) / IntToHex(..) or
  a string literal (the finding stands for the chain: 'ID=' + F + AUser is
  reported for AUser). Any other parameter, a field, a global, a compound assignment
  (F:= F + AParam), a for-in variable, any other right-hand side, or no assignment
  at all keeps the finding -- unknown fails towards reporting. }
function SqlNodeText(const N: TTSNode; const ASrc: TBytes): string;
begin
  Result:= '';
  if N.IsNull or (N.EndByte <= N.StartByte) or (Integer(N.EndByte) > Length(ASrc)) then Exit;
  Result:= Trim(TEncoding.UTF8.GetString(ASrc, Integer(N.StartByte), Integer(N.EndByte - N.StartByte)));
end;

{ True when an identifier that is a direct child of the declaration N is AName. }
function SqlDeclNames(const N: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I: Integer;
begin
  Result:= False;
  for I:= 0 to N.NamedChildCount - 1 do
    if (N.NamedChild(I).NodeType = 'identifier') and SameText(SqlNodeText(N.NamedChild(I), ASrc), AName) then Exit(True);
end;

{ True when the statement list the inline declaration N stands in also holds AUse, after N. }
function SqlInlineCovers(const N, AUse: TTSNode): Boolean;
var
  P: TTSNode;
begin
  P:= N.Parent;
  while (not P.IsNull) and (P.NodeType <> 'block') and (P.NodeType <> 'statements') do P:= P.Parent;
  Result:= (not P.IsNull) and (N.EndByte <= AUse.StartByte) and (P.StartByte <= AUse.StartByte) and (P.EndByte >= AUse.EndByte);
end;

{ True when AName is declared by a var section of the routine or by an inline var in scope at AUse. }
function SqlDeclaresLocal(const N, AUse: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  if (N.NodeType = 'declVar') and SqlDeclNames(N, AName, ASrc) then Exit(True);
  if ((N.NodeType = 'varAssignDef') or (N.NodeType = 'varDef')) and SqlDeclNames(N, AName, ASrc) and SqlInlineCovers(N, AUse) then Exit(True);
  for I:= 0 to N.ChildCount - 1 do
    if (N.Child(I).NodeType <> 'defProc') and SqlDeclaresLocal(N.Child(I), AUse, AName, ASrc) then Exit(True);
end;

{ True when an identifier named AName occurs anywhere under N (an argument expression). }
function SqlMentions(const N: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  if (N.NodeType = 'identifier') and SameText(SqlNodeText(N, ASrc), AName) then Exit(True);
  for I:= 0 to N.ChildCount - 1 do
    if SqlMentions(N.Child(I), AName, ASrc) then Exit(True);
end;

{ True for the few callees that only READ their arguments (never var / out). 1.65 FP165: Format --
  its arguments are `const Fmt` and `const Args: array of const` (uPipeSessionBuilder.pas:2977
  `Format(.., [NewPp, OpId, F])` made six splices of a digits-only F report CWE-89). }
function SqlCalleeOnlyReads(const ACallee: string): Boolean;
const
  READERS: array[0..6] of string = ('IntToStr', 'IntToHex', 'Length', 'Trim', 'Write', 'Writeln', 'Format');
var
  S: string;
begin
  Result:= False;
  for S in READERS do
    if SameText(ACallee, S) then Exit(True);
end;
{ True when AExpr is text no outside value can reach: a string literal, or IntToStr(..) / IntToHex(..). }
function SqlSafeValue(const AExpr: TTSNode; const ASrc: TBytes): Boolean;
var
  Callee: string;
begin
  Result:= False;
  if AExpr.IsNull then Exit;
  if AExpr.NodeType = 'literalString' then Exit(True);
  if AExpr.NodeType <> 'exprCall' then Exit;
  Callee:= SqlNodeText(AExpr.ChildByField('entity'), ASrc);
  Result:= SameText(Callee, 'IntToStr') or SameText(Callee, 'IntToHex');
end;

{ True when ATarget (an assignment's left side, a for-in iterator) is AName itself, AName declared
  inline (var F:= ..), or an element of it (F[1]:= ..). }
function SqlTargets(const ATarget: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
begin
  Result:= False;
  if ATarget.IsNull then Exit;
  if ATarget.NodeType = 'identifier' then Result:= SameText(SqlNodeText(ATarget, ASrc), AName)
  else if ATarget.NodeType = 'varAssignDef' then Result:= SqlDeclNames(ATarget, AName, ASrc)
  else if ATarget.NodeType = 'exprSubscript' then Result:= SqlTargets(ATarget.ChildByField('entity'), AName, ASrc);
end;

{ The places other than an assignment or a call where AName gets a value the scan cannot see: the
  iterator of a for-in, its address taken (@F), and a parameter of a lambda or nested routine that
  carries the same name (inside it F is that parameter). }
function SqlUnseenWrite(const N: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
begin
  Result:= False;
  if N.NodeType = 'foreach' then Result:= SqlTargets(N.ChildByField('iterator'), AName, ASrc)
  else if N.NodeType = 'declArg' then Result:= SqlDeclNames(N, AName, ASrc)
  else if N.NodeType = 'exprUnary' then Result:= SameText(SqlNodeText(N, ASrc), '@' + AName);
end;

{ v160 FP-ORM3 shape 1: True when the call argument AArg can hand AName itself to a var / out
  parameter. Only a variable reference can: AName, (AName), AName[..] or anything else that
  mentions it. An operator expression (`'..' + F`) is a VALUE and binds nothing; a nested call
  (`Trim(F)`, a `string(F)` cast) is a value here too and is judged as a call of its own by the
  scan's recursion. Every other shape that mentions AName fails towards "may bind".
  (uPipeSessionBuilder.pas: ExecSQL('.. FLDRID = ' + F) with F:= IntToStr(AFldrId).) }
function SqlArgMayBind(const AArg: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
begin
  Result:= (not AArg.IsNull) and (AArg.NodeType <> 'exprBinary') and (AArg.NodeType <> 'exprCall')
    and SqlMentions(AArg, AName, ASrc);
end;

{ True when the call N may rewrite AName through an argument: an argument of AArgs that
  SqlArgMayBind accepts, or -- when the call has no args node -- any child other than the
  callee AEnt that mentions AName (unknown shape fails towards "may bind"). }
function SqlCallMayBind(const N, AEnt, AArgs: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if not AArgs.IsNull then
  begin
    for I:= 0 to AArgs.NamedChildCount - 1 do
      if SqlArgMayBind(AArgs.NamedChild(I), AName, ASrc) then Exit(True);
    Exit;
  end;
  for I:= 0 to N.ChildCount - 1 do
    if (not (N.Child(I) = AEnt)) and SqlMentions(N.Child(I), AName, ASrc) then Exit(True);  // dl:ok nonminimal-bool@5685 -- REVIEWED 2026-11-29 v160 FP-ORM3 (moved from SqlScanAssigns, was @28d2 INT-W2): TTSNode has no <> operator (E2015)
end;

procedure SqlScanAssigns(const N: TTSNode; const AName: string; const ASrc: TBytes; var ASafe, AUnsafe: Integer);
var
  I     : Integer;
  Ent   : TTSNode;
  Args  : TTSNode;
  Callee: string;
begin
  if N.IsNull then Exit;
  if SqlUnseenWrite(N, AName, ASrc) then Inc(AUnsafe);
  { A call that takes the identifier as an argument may bind it to a var / out parameter and
    rewrite it with anything, so it counts as an unknown assignment. Calls that only read it
    (IntToStr, Length, Trim, Write, Writeln) do not, and neither does an argument that only
    USES it inside an operator expression (SqlArgMayBind, v160 FP-ORM3). }
  if N.NodeType = 'exprCall' then
  begin
    Ent:= N.ChildByField('entity');
    Callee:= SqlNodeText(Ent, ASrc);
    Args:= N.ChildByField('args');
    if (not SqlCalleeOnlyReads(Callee)) and SqlCallMayBind(N, Ent, Args, AName, ASrc) then Inc(AUnsafe);
  end;
  if (N.NodeType = 'assignment') and SqlTargets(N.ChildByField('lhs'), AName, ASrc) then
  begin
    if SqlSafeValue(N.ChildByField('rhs'), ASrc) then Inc(ASafe)
    else Inc(AUnsafe);
  end;
  for I:= 0 to N.ChildCount - 1 do SqlScanAssigns(N.Child(I), AName, ASrc, ASafe, AUnsafe);
end;

function SqlRhsIsDigitsOnly(const ARoutine, ARhs: TTSNode; const ASrc: TBytes): Boolean;
var
  Name         : string;
  Safe, Unsafe: Integer;
begin
  Result:= False;
  if ARoutine.IsNull then Exit;
  Name:= SqlNodeText(ARhs, ASrc);
  Safe:= 0;
  Unsafe:= 0;
  SqlScanAssigns(ARoutine, Name, ASrc, Safe, Unsafe);
  Result:= (Safe > 0) and (Unsafe = 0) and SqlDeclaresLocal(ARoutine, ARhs, Name, ASrc);
end;

{ True when N is a real node of the given type. }
function SqlNodeIs(const N: TTSNode; const AType: string): Boolean;
begin
  Result:= (not N.IsNull) and (N.NodeType = AType);
end;

{ The root of the + chain N belongs to (parentheses inside the chain included). }
function SqlChainRoot(const N: TTSNode): TTSNode;
var
  P: TTSNode;
begin
  Result:= N;
  P:= N.Parent;
  while SqlNodeIs(P, 'exprParens') or (SqlNodeIs(P, 'exprBinary') and SqlNodeIs(P.ChildByField('operator'), 'kAdd')) do
  begin
    Result:= P;
    P:= P.Parent;
  end;
end;

{ The operands of the + chain N, left to right (parentheses inside the chain opened). }
function SqlChainParts(const N: TTSNode): TArray<TTSNode>;
begin
  if SqlNodeIs(N, 'exprParens') and (N.NamedChildCount = 1) then Result:= SqlChainParts(N.NamedChild(0))
  else if SqlNodeIs(N, 'exprBinary') and SqlNodeIs(N.ChildByField('operator'), 'kAdd') then
    Result:= SqlChainParts(N.ChildByField('lhs')) + SqlChainParts(N.ChildByField('rhs'))
  else Result:= [N];
end;

{ True when a variable, parameter or field of the file under N is called AName. }
function SqlDeclaresVariable(const N: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  if MatchStr(N.NodeType, ['declVar', 'declArg', 'declField', 'varDef', 'varAssignDef']) and SqlDeclNames(N, AName, ASrc) then Exit(True);
  for I:= 0 to N.ChildCount - 1 do
    if SqlDeclaresVariable(N.Child(I), AName, ASrc) then Exit(True);
end;

{ True when the constant declaration N can be meant at AUse: an inline const in its statement list, a const section in the
  routine around AUse, or one at unit level. A constant of a class, or of another routine, says nothing about the name here. }
function SqlConstIsVisible(const N, AUse: TTSNode): Boolean;
begin
  if N.NodeType = 'constInline' then Exit(SqlInlineCovers(N, AUse));
  var Up: TTSNode:= N.Parent;
  while not Up.IsNull do
  begin
    if Up.NodeType = 'declType' then Exit(False);
    if Up.NodeType = 'defProc' then Exit((Up.StartByte <= AUse.StartByte) and (Up.EndByte >= AUse.EndByte));
    Up:= Up.Parent;
  end;
  Result:= True;
end;

{ True when the file under N assigns to AName or takes its address: a typed constant under $J+ is a variable in all but name. }
function SqlIsWritten(const N: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
begin
  Result:= False;
  if N.IsNull then Exit;
  if (N.NodeType = 'assignment') and SqlTargets(N.ChildByField('lhs'), AName, ASrc) then Exit(True);
  if (N.NodeType <> 'declArg') and SqlUnseenWrite(N, AName, ASrc) then Exit(True);
  for var I: Integer:= 0 to N.ChildCount - 1 do
    if SqlIsWritten(N.Child(I), AName, ASrc) then Exit(True);
end;

type
  { 2.10: the tree of one file for all its sql-injection-concat candidates. What does not depend on the place of the candidate is
    read once; each candidate used to walk the whole tree for every name in it. Lives as long as the check of the file. }
  TSqlFile = class
  strict private
    FVariables: TList<TTSNode>;                 { declVar, declArg, declField, varDef, varAssignDef }
    FConstants: TList<TTSNode>;                 { declConst, constInline }
    FVariable : TDictionary<string, Boolean>;   { lower-case name -> it is a variable or the file writes it }
    procedure Collect(const N: TTSNode);
  public
    Root   : TTSNode;
    Src    : TBytes;
    Callers: TDictionary<string, Boolean>;      { SqlCallersPassConstants: routine and parameter -> answer }
    constructor Create(const ARoot: TTSNode; const ASrc: TBytes);
    destructor Destroy; override;
    { SqlDeclaresConst for the whole file }
    function DeclaresConst(const AUse: TTSNode; const AName: string): Boolean;
    { SqlDeclaresVariable or SqlIsWritten for the whole file }
    function IsVariable(const AName: string): Boolean;
  end;

constructor TSqlFile.Create(const ARoot: TTSNode; const ASrc: TBytes);
begin
  inherited Create;
  Root:= ARoot;
  Src := ASrc;
  FVariables:= TList<TTSNode>.Create;
  FConstants:= TList<TTSNode>.Create;
  FVariable := TDictionary<string, Boolean>.Create;
  Callers  := TDictionary<string, Boolean>.Create;
  Collect(ARoot);
end;

destructor TSqlFile.Destroy;
begin
  Callers.Free;
  FVariable.Free;
  FConstants.Free;
  FVariables.Free;
  inherited Destroy;
end;

procedure TSqlFile.Collect(const N: TTSNode);
begin
  if N.IsNull then Exit;
  var Kind: string:= N.NodeType;
  if MatchStr(Kind, ['declVar', 'declArg', 'declField', 'varDef', 'varAssignDef']) then FVariables.Add(N)
  else if MatchStr(Kind, ['declConst', 'constInline']) then FConstants.Add(N);
  for var I: Integer:= 0 to N.ChildCount - 1 do Collect(N.Child(I));
end;

function TSqlFile.DeclaresConst(const AUse: TTSNode; const AName: string): Boolean;
begin
  for var N: TTSNode in FConstants do
    if SqlDeclNames(N, AName, Src) and SqlConstIsVisible(N, AUse) then Exit(True);
  Result:= False;
end;

function TSqlFile.IsVariable(const AName: string): Boolean;
begin
  var Key: string:= LowerCase(AName);
  if FVariable.TryGetValue(Key, Result) then Exit;
  Result:= False;
  for var N: TTSNode in FVariables do Result:= Result or SqlDeclNames(N, AName, Src);
  Result:= Result or SqlIsWritten(Root, AName, Src);
  FVariable.Add(Key, Result);
end;

{ 2.5 FPFIX25-5 / SQLINJNEG25: True for the name of a declared string constant: ALL CAPS with an underscore (SQL_TAIL,
  MIC_NONE_DATE_SQL), the Delphi convention, or (2.7) any constant this file declares where N can see it (cTail, CIsFts);
  never when the file writes the name or declares a variable, parameter or field of that name. }
function SqlIsNamedConst(AFile: TSqlFile; const N: TTSNode; const ASrc: TBytes): Boolean;
const
  CONST_NAME_RX = '^[A-Z][A-Z0-9]*(_[A-Z0-9]+)+$';
begin
  var Name: string:= SqlNodeText(N, ASrc);
  Result:= (TRegEx.IsMatch(Name, CONST_NAME_RX) or AFile.DeclaresConst(N, Name)) and not AFile.IsVariable(Name);
end;
{ True for a call that quotes its argument or prints a number: the text it returns cannot end a value early. }
function SqlIsSanitised(const N: TTSNode; const ASrc: TBytes): Boolean;
begin
  Result:= SqlNodeIs(N, 'exprCall') and MatchText(SqlNodeText(N.ChildByField('entity'), ASrc),
    ['QuotedStr', 'AnsiQuotedStr', 'IntToStr', 'Int64ToStr', 'UIntToStr', 'IntToHex', 'FloatToStr']);
end;

{ True when the chain operand N alone is proven to carry no text from outside. }
function SqlPartIsSafe(AFile: TSqlFile; const ARoutine, N: TTSNode; const ASrc: TBytes): Boolean;
begin
  Result:= if SqlNodeIs(N, 'identifier') then
      SameText(SqlNodeText(N, ASrc), 'sLineBreak') or SqlIsNamedConst(AFile, N, ASrc) or SqlRhsIsDigitsOnly(ARoutine, N, ASrc)
    else SqlSafeValue(N, ASrc) or SqlIsSanitised(N, ASrc);
end;

{ The position of AName among the by-value / const parameters of ARoutine, -1 when it is none (or a var / out one). }
function SqlParamIndex(const ARoutine: TTSNode; const AName: string; const ASrc: TBytes): Integer;
begin
  Result:= -1;
  var Header: TTSNode:= ARoutine.ChildByField('header');
  if Header.IsNull then Exit;
  var Args: TTSNode:= Header.ChildByField('args');
  if Args.IsNull then Exit;
  var Position: Integer:= 0;
  for var I: Integer:= 0 to Args.NamedChildCount - 1 do
  begin
    var Decl: TTSNode:= Args.NamedChild(I);
    if Decl.NodeType <> 'declArg' then Continue;
    var ByReference: Boolean:= False;
    for var J: Integer:= 0 to Decl.ChildCount - 1 do
    begin
      if MatchStr(Decl.Child(J).NodeType, ['kVar', 'kOut']) then ByReference:= True;
      if Decl.Child(J).NodeType <> 'identifier' then Continue;
      if SameText(SqlNodeText(Decl.Child(J), ASrc), AName) then Exit(if ByReference then -1 else Position);
      Inc(Position);
    end;
  end;
end;

{ True when nothing in ARoutine after its header declares AName again or may write it. }
function SqlParamIsUntouched(const ARoutine: TTSNode; const AName: string; const ASrc: TBytes): Boolean;
begin
  var Safe: Integer:= 0;
  var Unsafe: Integer:= 0;
  for var I: Integer:= 0 to ARoutine.ChildCount - 1 do
  begin
    if ARoutine.Child(I).NodeType = 'declProc' then Continue;
    if SqlDeclaresVariable(ARoutine.Child(I), AName, ASrc) then Exit(False);
    SqlScanAssigns(ARoutine.Child(I), AName, ASrc, Safe, Unsafe);
  end;
  Result:= Safe + Unsafe = 0;
end;

{ The argument at APosition of the call ACall; a null node when the call passes fewer. }
function SqlArgAt(const ACall: TTSNode; APosition: Integer): TTSNode;
begin
  Result:= Default(TTSNode);
  var Args: TTSNode:= ACall.ChildByField('args');
  if Args.IsNull then Exit;
  var Position: Integer:= 0;
  for var I: Integer:= 0 to Args.NamedChildCount - 1 do
  begin
    if Args.NamedChild(I).NodeType = 'comment' then Continue;
    if Position = APosition then Exit(Args.NamedChild(I));
    Inc(Position);
  end;
end;

type
  { One search for the callers of a routine: what is asked, and the counts found so far. }
  TSqlCallerScan = record
    InFile  : TSqlFile;
    Target  : TTSNode;  { the defProc whose callers are read }
    Name    : string ;
    Position: Integer;  { of the argument that must be proven }
    Calls   : Integer;  { calls whose argument is proven safe where it is written }
    Other   : Integer;  { everything that ends the proof }
  end;

{ Counts one mention N of the routine's name in a routine header: its own header and its forward declaration are neutral, a
  second body and a declaration in the interface section (other units call it) end the proof. }
procedure SqlCountHeader(const N: TTSNode; var AScan: TSqlCallerScan);
begin
  var Up: TTSNode:= N.Parent.Parent;
  if SqlNodeIs(Up, 'defProc') and (Up.StartByte <> AScan.Target.StartByte) then Inc(AScan.Other);
  while not Up.IsNull do
  begin
    if Up.NodeType = 'interface' then Inc(AScan.Other);
    Up:= Up.Parent;
  end;
end;

{ Counts what the file under N does with the routine of AScan; ARoutine is the routine N stands in. A mention that is not a
  plain call (@Name, a procedural value, X.Name) ends the proof. }
procedure SqlCountCallers(const N, ARoutine: TTSNode; const ASrc: TBytes; var AScan: TSqlCallerScan);
begin
  if N.IsNull then Exit;
  if (N.NodeType = 'identifier') and SameText(SqlNodeText(N, ASrc), AScan.Name) then
  begin
    var Parent: TTSNode:= N.Parent;
    if SqlNodeIs(Parent, 'declProc') then
    begin
      SqlCountHeader(N, AScan);
      Exit;
    end;
    var Proven: Boolean:= False;
    if SqlNodeIs(Parent, 'exprCall') and (Parent.ChildByField('entity') = N) then
    begin
      var Arg: TTSNode:= SqlArgAt(Parent, AScan.Position);
      Proven:= not Arg.IsNull;
      if Proven then
        for var Part: TTSNode in SqlChainParts(Arg) do
          if not SqlPartIsSafe(AScan.InFile, ARoutine, Part, ASrc) then Proven:= False;
    end;
    if Proven then Inc(AScan.Calls) else Inc(AScan.Other);
    Exit;
  end;
  var Routine: TTSNode:= if N.NodeType = 'defProc' then N else ARoutine;
  for var I: Integer:= 0 to N.ChildCount - 1 do SqlCountCallers(N.Child(I), Routine, ASrc, AScan);
end;
{ 2.7 RULETAILS27: True when the identifier N is a parameter of ARoutine that carries no text from outside: the routine is
  a plain one of the implementation section, never writes the parameter, and every call of it in the file passes a proven
  constant there. DRagLint.Storage.SQLite FileIdsWhere(pConn, ' WHERE ..') is the case. A method is never proven: an
  interface or a base class may call it from another unit. }
function SqlCallersPassConstants(AFile: TSqlFile; const ARoutine, N: TTSNode; const ASrc: TBytes): Boolean;  // dl:ok data-clump@c4d8 -- REVIEWED 2026-12-24 RULETAILS27: root, node and source bytes are the calling convention of every Sql helper of this unit
begin
  Result:= False;
  if ARoutine.IsNull or not SqlNodeIs(N, 'identifier') then Exit;
  var Header: TTSNode:= ARoutine.ChildByField('header');
  if Header.IsNull or not SqlNodeIs(Header.ChildByField('name'), 'identifier') then Exit;
  var ParamName: string:= SqlNodeText(N, ASrc);
  var Asked: string:= ARoutine.StartByte.ToString + ' ' + LowerCase(ParamName);
  if AFile.Callers.TryGetValue(Asked, Result) then Exit;
  var Scan: TSqlCallerScan:= Default(TSqlCallerScan);
  Scan.InFile  := AFile;
  Scan.Target  := ARoutine;
  Scan.Name    := SqlNodeText(Header.ChildByField('name'), ASrc);
  Scan.Position:= SqlParamIndex(ARoutine, ParamName, ASrc);
  if (Scan.Position >= 0) and SqlParamIsUntouched(ARoutine, ParamName, ASrc) then
  begin
    SqlCountCallers(AFile.Root, Default(TTSNode), ASrc, Scan);
    Result:= (Scan.Calls > 0) and (Scan.Other = 0);
  end;
  AFile.Callers.Add(Asked, Result);
end;

{ True when EVERY operand of the + chain N is safe: one proven operand never answers for another. A call the rule does not know
  (`Sq(Name)`, a project's own quoting function) is unproven, but with ATrustCalls it is passed over. }
function SqlChainIsSafe(AFile: TSqlFile; const ARoutine, N: TTSNode; const ASrc: TBytes; ATrustCalls: Boolean): Boolean;  // dl:ok boolean-flag-parameter@a908 -- REVIEWED 2026-12-24 SQLINJNEG25: one walk with one tolerance; two routines would repeat the chain rule
begin
  Result:= True;
  for var Part: TTSNode in SqlChainParts(N) do
    if not ((ATrustCalls and SqlNodeIs(Part, 'exprCall')) or SqlPartIsSafe(AFile, ARoutine, Part, ASrc)
      or SqlCallersPassConstants(AFile, ARoutine, Part, ASrc)) then Exit(False);
end;

procedure SqlWalkConcats(AFile: TSqlFile; const N, ARoutine: TTSNode; const ASrc: TBytes; ALine: Integer; var AFound, ABad: Integer);
var
  I      : Integer;
  Routine: TTSNode;
  Op     : TTSNode;
  Lhs    : TTSNode;
  Rhs    : TTSNode;
begin
  if N.IsNull or (Integer(N.StartPoint.Row) + 1 > ALine) or (Integer(N.EndPoint.Row) + 1 < ALine) then Exit; { nothing in N starts on that line }
  Routine:= ARoutine;
  if N.NodeType = 'defProc' then Routine:= N;
  if (N.NodeType = 'exprBinary') and (Integer(N.StartPoint.Row) + 1 = ALine) then
  begin
    Op := N.ChildByField('operator');
    Lhs:= N.ChildByField('lhs');
    Rhs:= N.ChildByField('rhs');
    if SqlNodeIs(Op, 'kAdd') and SqlNodeIs(Lhs, 'literalString') and (SqlNodeIs(Rhs, 'identifier') or SqlIsSanitised(Rhs, ASrc)) then
    begin
      Inc(AFound);
      { a chain that starts with a sanitised call is reported for a variable or a property further on, not for another call }
      if not SqlChainIsSafe(AFile, Routine, SqlChainRoot(N), ASrc, not SqlNodeIs(Rhs, 'identifier')) then Inc(ABad);
    end;
  end;
  for I:= 0 to N.ChildCount - 1 do SqlWalkConcats(AFile, N.Child(I), Routine, ASrc, ALine, AFound, ABad);
end;

function SqlConcatIsProven(AFile: TSqlFile; ALine: Integer): Boolean;
var
  Found, Bad: Integer;
  NoRoutine : TTSNode;
begin
  Found:= 0;
  Bad  := 0;
  NoRoutine:= Default(TTSNode);
  SqlWalkConcats(AFile, AFile.Root, NoRoutine, AFile.Src, ALine, Found, Bad);
  Result:= (Found > 0) and (Bad = 0);
end;
{ SESSION 25 B2 follow-up, DIAGNOSTIC ONLY. `Linter.LintFile` is 56.17 s of
  ORM3's 145.86 s per-file scan and this splits it into READ+PARSE versus
  executing the 114 .scm queries. Read by LinterParseProfile, printed under
  DRAGLINT_PROFILE beside the per-check breakdown. }
var
  GLintParseTicks: Int64;
  GLintParseCount: Int64;

{ Ticks and call count spent building the tree inside CheckFileImpl. }
function LinterParseTicks: Int64;
begin
  Result:= GLintParseTicks;
end;

function LinterParseCount: Int64;
begin
  Result:= GLintParseCount;
end;

{ The DFM grammar lives in tree-sitter-dfm.dll (already a runtime dependency of
  the exe via the indexer's TDFMParser). Re-declared here so the linter can parse
  .dfm files with the correct grammar -- same pattern AstChecks uses for
  tree_sitter_delphi13. }
function tree_sitter_dfm: PTSLanguage; cdecl;
external 'tree-sitter-dfm' delayed;

function NodeText(const ANode: TTSNode; const ASource: TBytes): string;
var
  StartIdx: Integer;
  EndIdx  : Integer;
  Len     : Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  StartIdx:= Integer(ANode.StartByte);
  EndIdx  := Integer(ANode.EndByte  );
  Len:= EndIdx - StartIdx;
  if (Len <= 0) or (StartIdx < 0) or (EndIdx > Length(ASource)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASource, StartIdx, Len);
end;

{ Returns the `FieldByName` name node of a `<expr>.FieldByName(...)` call, or a null
  node when ANode is not such a call. The name node -- not the call -- is what a
  finding anchors on, so the caret lands on the offending lookup. }
function FieldByNameNameNode(const ANode: TTSNode; const ASource: TBytes): TTSNode;
var
  Entity: TTSNode;
  Rhs   : TTSNode;
begin
  Result:= Default(TTSNode);
  if ANode.IsNull or (ANode.NodeType <> 'exprCall') then Exit;
  Entity:= ANode.ChildByField('entity');
  if Entity.IsNull or (Entity.NodeType <> 'exprDot') then Exit;
  Rhs:= Entity.ChildByField('rhs');
  if Rhs.IsNull then Exit;
  if SameText(NodeText(Rhs, ASource), 'FieldByName') then Result:= Rhs;
end; // function

{ The literal field name of a FieldByName('x') call, unquoted; '' when the argument
  is not a plain literal (a variable, an expression, a const). }
function FieldByNameArgText(const ANode: TTSNode; const ASource: TBytes): string;
var
  Args: TTSNode;
  Arg0: TTSNode;
begin
  Result:= '';
  Args:= ANode.ChildByField('args');
  if Args.IsNull or (Args.NamedChildCount = 0) then Exit;
  Arg0:= Args.NamedChild(0);
  if Arg0.IsNull then Exit;
  Result:= Trim(NodeText(Arg0, ASource));
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then Result:= Copy(Result, 2, Length(Result) - 2);
end; // function

{ Lower-case names the loop itself changes: the targets of its assignments (a for loop's start is one) and the
  variable of a for .. in. }
procedure CollectLoopNames(const ANode: TTSNode; const ASource: TBytes; ANames: TStrings);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'assignment' then ANames.Add(LowerCase(Trim(NodeText(ANode.ChildByField('lhs'), ASource))));
  if ANode.NodeType = 'foreach' then ANames.Add(LowerCase(Trim(NodeText(ANode.ChildByField('iterator'), ASource))));
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do CollectLoopNames(ANode.NamedChild(I), ASource, ANames);
end;

{ True when the expression names one of ANames. }
function MentionsName(const ANode: TTSNode; const ASource: TBytes; ANames: TStrings): Boolean;
begin
  if ANode.IsNull then Exit(False);
  if (ANode.NodeType = 'identifier') and (ANames.IndexOf(LowerCase(NodeText(ANode, ASource))) >= 0) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if MentionsName(ANode.NamedChild(I), ASource, ANames) then Exit(True);
  Result:= False;
end;

procedure CollectFieldByNameCalls(const ANode: TTSNode; const ASource: TBytes; ACalls: TList<TTSNode>);
var
  I: Integer;
begin
  if ANode.IsNull then Exit;
  if not FieldByNameNameNode(ANode, ASource).IsNull then ACalls.Add(ANode);
  for I:= 0 to ANode.NamedChildCount - 1 do CollectFieldByNameCalls(ANode.NamedChild(I), ASource, ACalls);
end; // procedure

{ One finding for the whole loop, naming the fields to hoist. Its columns are counted on AColSource, the
  bytes before the preprocessor blanked inactive branches (1.52 BK-TAILS-ENG). }
procedure EmitFieldByNameLoopFinding(const ALoop: TTSNode; const ASource, AColSource: TBytes; const AFilePath: string; AFindings: TList<TLintFinding>);
const
  MAX_NAMES_LISTED = 6;
var
  Calls  : TList<TTSNode>;
  Names  : TStringList   ;
  Finding: TLintFinding  ;
  Anchor : TTSNode       ;
  Nm     : string        ;
  Detail : string        ;
  Listed : TArray<string>;
  Shown  : Integer       ;
  I      : Integer       ;
  Oracle : ITypeOracle   ;
begin
  Calls:= TList<TTSNode>.Create;
  Names:= TStringList.Create;
  try
    CollectFieldByNameCalls(ALoop, ASource, Calls);
    { 1.45 lj (row 10): a receiver the index proves is some other class is not a dataset lookup. }
    Oracle:= TQueryTypeOracleScope.Current;
    if Oracle <> nil then
      for I:= Calls.Count - 1 downto 0 do
        if ReceiverProvenOtherClass(Oracle, Calls[I].ChildByField('entity').ChildByField('lhs'), ASource, ['TDataSet']) then Calls.Delete(I);
    { 2.8: a field name that changes with the loop (Names[I], a loop variable) leaves nothing to hoist }
    CollectLoopNames(ALoop, ASource, Names);
    for I:= Calls.Count - 1 downto 0 do
      if MentionsName(Calls[I].ChildByField('args'), ASource, Names) then Calls.Delete(I);
    Names.Clear;
    if Calls.Count = 0 then Exit;

    Names.Sorted    := True    ;
    Names.Duplicates:= dupIgnore;
    for I:= 0 to Calls.Count - 1 do
    begin
      Nm:= FieldByNameArgText(Calls[I], ASource);
      if Nm <> '' then Names.Add(Nm);
    end;

    Detail:= '';
    if Names.Count > 0 then
    begin
      Shown:= Min(Names.Count, MAX_NAMES_LISTED);
      SetLength(Listed, Shown);
      for I:= 0 to Shown - 1 do Listed[I]:= Names[I];
      Detail:= string.Join(', ', Listed); { not S := S + X in a loop -- see concat-in-loop }
      if Names.Count > MAX_NAMES_LISTED then Detail:= Detail + Format(', +%d more', [Names.Count - MAX_NAMES_LISTED]);
      Detail:= ' (' + Detail + ')';
    end;

    Anchor:= FieldByNameNameNode(Calls[0], ASource);
    Finding:= Default(TLintFinding);
    Finding.RuleId  := 'field-by-name-in-loop';
    Finding.Severity:= 'warning';
    Finding.Message := Format('FieldByName() called %d time(s) inside this loop%s -- cache the TField reference(s) ' + 'in locals before the loop and reuse them', [Calls.Count, Detail]);
    Finding.FilePath := AFilePath;
    Finding.StartLine:= Integer(Anchor.StartPoint.row   ) + 1;
    Finding.StartCol := Utf8ByteColToCharCol(AColSource, Anchor.StartByte, Anchor.StartPoint.column) + 1; { 1.52 BK-COLS2: character column }
    Finding.EndLine  := Integer(Anchor.EndPoint  .row   ) + 1;
    Finding.EndCol   := Utf8ByteColToCharCol(AColSource, Anchor.EndByte, Anchor.EndPoint.column) + 1;
    AFindings.Add(Finding);
  finally
    Names.Free;
    Calls.Free;
  end; // try
end; // procedure

{ v0.85: ONE finding per OUTERMOST loop, not one per call site.
  The old walk emitted a finding for every FieldByName token below a loop. Across
  this repo that turned 66 loops into 340 findings -- a single 8-line row-reader
  accounted for 8 of them. The remedy is per loop (hoist the lookups above it), so
  the finding has to be per loop as well, otherwise the count measures how wide the
  row-reader is rather than how many places need fixing.
  Nested loops are deliberately NOT descended into: they are inside the outermost
  loop's body, and hoisting happens above that loop. }
{ THE NORMALIZER behind the owner's 2026-08-25 ruling that "fits" means a
  NORMALIZED MESSAGE MATCH. 'Invoice not found' and 'Invoice was not found' must
  collapse to one key, or stage 3 generates EInvoiceNotFound AND
  EInvoiceWasNotFound and the collision the whole note is about is built in
  rather than avoided.

  Casing and punctuation go; a short stopword list goes. Deliberately NOT
  stemming: 'found'/'finding' surviving as different keys costs a duplicate
  suggestion, while over-stemming silently merges two genuinely different errors
  onto one class, and a wrong merge is the expensive direction here.

  2026-08-30 -- FORMAT SPECIFIERS NOW GO TOO, and until this was fixed THE
  NOTE'S OWN MOTIVATING PAIR DID NOT COLLAPSE. The 2026-08-16 measurement
  recorded exactly one collapsing pair on ORM3,

      'LookupAccountName failed: '     and     'LookupAccountName failed: %s'

  and they did not share a key: replacing non-alphanumerics with spaces left the
  's' of '%s' standing as a word. So the one case the whole normalizer was
  justified by was the one it missed, silently, because nothing compares the two
  keys unless a raise site happens to produce both. A specifier is runtime data
  by definition and can never be part of the identity of a message. }
function NormalizeExcMessage(const AMsg: string): string;
const
  STOPWORDS: array[0..10] of string =
    ('was', 'were', 'is', 'are', 'be', 'been', 'the', 'a', 'an', 'has', 'have');
var
  T    : string        ;
  I, K : Integer       ;
  Parts: TArray<string>;
  Keep : TArray<string>;
  Skip : Boolean       ;
begin
  T:= LowerCase(AMsg);
  { blank out %-specifiers and #NN control parts BEFORE the character sweep --
    afterwards '%s' is already two spaces and an 's', indistinguishable from a
    real word }
  I:= 1;
  while I <= Length(T) do
  begin
    if T[I] = '%' then
    begin
      T[I]:= ' ';
      Inc(I);
      while (I <= Length(T)) and CharInSet(T[I], ['-', '.', '0'..'9', '*']) do
      begin
        T[I]:= ' ';
        Inc(I);
      end;
      if (I <= Length(T)) and CharInSet(T[I], ['a'..'z']) then
      begin
        T[I]:= ' ';
        Inc(I);
        Inc(I);
      end;
    end
    else if T[I] = '#' then
    begin
      T[I]:= ' ';
      Inc(I);
      begin
        T[I]:= ' ';
        Inc(I);
      end;
    end
    else Inc(I);
  end;
  for I:= 1 to Length(T) do
    if not CharInSet(T[I], ['a'..'z', '0'..'9']) then T[I]:= ' ';
  Parts:= T.Split([' '], TStringSplitOptions.ExcludeEmpty);
  SetLength(Keep, 0);
  for var Item in Parts do
  begin
    Skip:= False;
    for K:= Low(STOPWORDS) to High(STOPWORDS) do
      if Item = STOPWORDS[K] then
      begin
        Skip:= True;
        Break;
      end;
    if not Skip then Keep:= Keep + [Item];
  end;
  Result:= string.Join(' ', Keep);
end;

{ A literalString node's text still carries its quotes and Pascal's doubled-quote
  escape. Read it from the NODE, never from the source line: a regex over the
  line is the method that produced the 2026-08-17 measurement this feature's note
  had to retract -- it recovered 80 of 139 sites and then reported the 59 it
  could not parse as "sites with no literal", writing an extractor limitation up
  as a property of the code. }
function UnquotePascalString(const ALit: string): string;
begin
  Result:= ALit;
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
    Result:= Copy(Result, 2, Length(Result) - 2);
  Result:= StringReplace(Result, '''''', '''', [rfReplaceAll]);
end;

procedure WalkForFieldByNameInLoop(const ANode: TTSNode; const ASource, AColSource: TBytes; const AFilePath: string; AFindings: TList<TLintFinding>);
var
  NT: string ;
  I : Integer;
begin
  if ANode.IsNull then Exit;
  NT:= ANode.NodeType;
  if (NT = 'while') or (NT = 'for') or (NT = 'repeat') then
  begin
    EmitFieldByNameLoopFinding(ANode, ASource, AColSource, AFilePath, AFindings);
    Exit;
  end;
  for I:= 0 to ANode.NamedChildCount - 1 do WalkForFieldByNameInLoop(ANode.NamedChild(I), ASource, AColSource, AFilePath, AFindings);
end; // procedure

// v0.57: DFM files are parsed with the dedicated tree-sitter DFM grammar
// (tree_sitter_dfm), not the Pascal grammar. The Pascal grammar cannot represent
// the textual-DFM `object .. end` form or the Pascal set-literals used in property
// values ([biSystemMenu, biHelp], [], [akLeft, akTop, akRight]), so it emitted one
// spurious ERROR -> 'parser-error' per construct on every *valid* DFM. Under the
// DFM grammar a valid form parses clean; only a genuinely malformed DFM yields
// ERROR/MISSING nodes -- surfaced here as the same 'parser-error' rule id/message
// the .scm rule uses for Pascal, so a real DFM problem is still caught. Mirrors
// the ERROR/MISSING walk in TAstChecker.CheckSyntaxErrors (cap 100, no descent
// into an error node, skip clean subtrees via HasError).
procedure CollectDfmParseErrors(const ARoot: TTSNode; const ASource: TBytes; const AFilePath: string; AFindings: TList<TLintFinding>);

  procedure Visit(const N: TTSNode);
  var
    I: Integer     ;
    F: TLintFinding;
    P: TTSPoint    ;
  begin
    if N.IsNull or (AFindings.Count >= 100) then Exit;  // dl:ok magic-literal@49dd -- REVIEWED 2026-11-21 SLZ-S05: literal 100; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if N.IsError or N.IsMissing then
    begin
      P:= N.StartPoint;
      F:= Default(TLintFinding);
      F.RuleId  := 'parser-error';
      F.Severity:= 'error';
      F.Message := 'Syntax error: parser failed to recognize this construct';
      F.FilePath:= AFilePath;
      F.StartLine:= Integer(P.Row   ) + 1;
      F.StartCol := Utf8ByteColToCharCol(ASource, N.StartByte, P.Column) + 1; { 1.52 BK-COLS2: character column }
      F.EndLine  := F.StartLine;
      F.EndCol   := F.StartCol + 1;
      AFindings.Add(F);
      Exit; { do not descend into an error node }
    end; // if
    if not N.HasError then Exit; { clean subtree -> skip }
    for I:= 0 to N.ChildCount - 1 do Visit(N.Child(I));
  end; // procedure

begin
  Visit(ARoot);
end; // procedure

// v0.76 (#10 security): scan a parsed DFM tree for a credential-named property
// (Password/Pwd/Secret/ApiKey/...) assigned a non-empty string LITERAL. A secret
// checked into a form resource is an anti-pattern (it ships in the exe and lands
// in source control). Only a `string` value node fires -- an empty string, an
// event binding, or a numeric/set value does not. Uses the DFM grammar node
// types (see DRagLint.Parser.DFM: object -> property{name,value}; value 'string'
// is quoted_string/char_code atoms). Emitted as a 'warning' rule; low-FP.
function DfmDecodeStringValue(const ANode: TTSNode; const ASource: TBytes): string;
var
  i   : Integer;
  Atom: TTSNode;
  Raw : string ;
begin
  Result:= '';
  for i:= 0 to ANode.NamedChildCount - 1 do
  begin
    Atom:= ANode.NamedChild(i);
    if Atom.IsNull then Continue;
    if Atom.NodeType = 'quoted_string' then
    begin
      Raw:= NodeText(Atom, ASource);
      if (Length(Raw) >= 2) and (Raw[1] = '''') and (Raw[Length(Raw)] = '''') then
        Raw:= Copy(Raw, 2, Length(Raw) - 2);
      Result:= Result + StringReplace(Raw, '''''', '''', [rfReplaceAll]);  // dl:ok concat-in-loop@e758 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    end
    else if Atom.NodeType = 'char_code' then
      Result:= Result + ' ';  // dl:ok concat-in-loop@9c4f -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  end;
end; // function

function IsCredentialPropName(const AName: string): Boolean;
var
  Seg: string;
  P  : Integer;
begin
  // Match the final dotted segment so 'DB.Password' fires but 'PasswordHint'
  // (a caption) does not accidentally widen the net beyond the keyword set.
  Seg:= LowerCase(Trim(AName));
  P:= LastDelimiter('.', Seg);
  if P > 0 then Seg:= Copy(Seg, P + 1, MaxInt);
  Result:=
    (Seg = 'password') or (Seg = 'passwd') or (Seg = 'pwd') or
    (Seg = 'secret') or (Seg = 'apikey') or (Seg = 'privatekey') or
    (Seg = 'passphrase') or (Seg = 'connectionpassword') or (Seg = 'encryptedpassword'); { encrypted with the key of the component library }
end; // function

{ 'Password=x' as an item of a parameter list, or inside a connection string. The name must open the item or follow a ';'. }
function HoldsPasswordPair(const AText: string): Boolean;
begin
  { asked for every text of every form file: the regex is made only for one that can match }
  Result:= AText.Contains('=') and TRegEx.IsMatch(AText, '(^|;)\s*(password|passwd|pwd)\s*=\s*[^;\s]', [roIgnoreCase]);
end;

procedure CheckDfmCredentials(const ARoot: TTSNode; const ASource: TBytes; const AFilePath: string; AFindings: TList<TLintFinding>);
const
  MAX_FINDINGS = 100; { of one form file }

  procedure Report(const N: TTSNode; const AMessage: string);
  begin
    var P: TTSPoint:= N.StartPoint;
    var F: TLintFinding:= Default(TLintFinding);
    F.RuleId   := 'dfm-hardcoded-credential';
    F.Severity := 'warning';
    F.Message  := AMessage;
    F.FilePath := AFilePath;
    F.StartLine:= Integer(P.Row) + 1;
    F.StartCol := Utf8ByteColToCharCol(ASource, N.StartByte, P.Column) + 1; { 1.52 BK-COLS2: character column }
    F.EndLine  := F.StartLine;
    F.EndCol   := F.StartCol + 1;
    AFindings.Add(F);
  end;

  { AProp = the property the node belongs to, '' above the first one }
  procedure Visit(const N: TTSNode; const AProp: string);
  begin
    if N.IsNull or (AFindings.Count >= MAX_FINDINGS) then Exit;
    var Prop: string:= AProp;
    if N.NodeType = 'property' then
    begin
      Prop:= NodeText(N.ChildByField('name'), ASource);
      var Value: TTSNode:= N.ChildByField('value');
      if (not Value.IsNull) and (Value.NodeType = 'string') and IsCredentialPropName(Prop) then
      begin
        if Trim(DfmDecodeStringValue(Value, ASource)) <> '' then
          Report(N, Format('Hardcoded credential in DFM: property "%s" assigns a literal string; move secrets out of the form resource', [Prop]));
        Exit;
      end;
    end
    else if (N.NodeType = 'string') and HoldsPasswordPair(DfmDecodeStringValue(N, ASource)) then
    begin
      Report(N, Format('Hardcoded credential in DFM: a text of "%s" holds a password; move secrets out of the form resource', [Prop]));
      Exit;
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I), Prop);
  end;

begin
  Visit(ARoot, '');
end;

function DfmCredentialFindings(const AFilePath: string): TArray<TLintFinding>;
begin
  Result:= nil;
  var Raw: TBytes:= ReadFormBytes(AFilePath);
  if IsBinaryForm(Raw) then Exit;  { damaged }
  var Source: TBytes:= EnsureUtf8Bytes(Raw, AFilePath);
  { most forms hold no such word: they are not parsed }
  if not TRegEx.IsMatch(TEncoding.UTF8.GetString(Source), 'passw|pwd|secret|apikey|privatekey|passphrase', [roIgnoreCase]) then Exit;
  var Parser: TTSParser:= TTSParser.Create;
  try
    Parser.Language:= tree_sitter_dfm;
    var Tree: TTSTree:= Parser.Parse(
      function(AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
      begin
        Result:= Copy(Source, Integer(AByteIndex), Length(Source));
        ABytesRead:= Length(Result);
      end, TTSInputEncoding.TSInputEncodingUTF8);
    var Found: TList<TLintFinding>:= TList<TLintFinding>.Create;
    try
      if Tree <> nil then CheckDfmCredentials(Tree.RootNode, Source, AFilePath, Found);
      Result:= Found.ToArray;
    finally
      Found.Free;
      Tree.Free;
    end;
  finally
    Parser.Free;
  end;
end;
{ TLinter }

constructor TLinter.Create(const ARulesDir: string);
var
  ResolvedDir: string;
begin
  inherited Create;
  FLanguage:= tree_sitter_delphi13;
  FBodyRule:= TBodyRule.Preset;
  ResolvedDir:= if ARulesDir = '' then TPath.Combine( TPath.GetDirectoryName(ParamStr(0)), 'rules') else ARulesDir;
  { v165 LAZYQ: compile nothing here; CheckFileImpl compiles the rules a file runs, on first use. }
  FQueryRules:= TQueryRuleLoader.LoadDeferred(FLanguage, ResolvedDir);
end;

destructor TLinter.Destroy;
var
  R: TQueryRule;
begin
  FBatch.Free; { before the rules it refers to }
  for R in FQueryRules do R.Free;
  inherited;
end;

function TLinter.ExternalRuleCount: Integer;
begin
  Result:= Length(FQueryRules);
end;

function TLinter.DefaultDisabledRuleIds: TArray<string>;
var
  R: TQueryRule;
begin
  Result:= nil;
  for R in FQueryRules do
    if (not R.Enabled) and (R.RuleId <> '') then
      Result:= Result + [R.RuleId];
end;

{ True when an empty case branch reported at ALine carries an explanatory
  comment, which empty-case-branch's own message offers as the way to say "this
  no-op is deliberate".

  The comment usually sits on the STATEMENT line rather than the label line --

      #$00B0, #$2300, #$00F8, #$00D8:
        ; // Skip/Eliminate

  so both the label line and the one after it are inspected. An opening brace
  immediately followed by a dollar sign is a COMPILER DIRECTIVE, not a comment,
  and must not silence the rule. }
function EmptyBranchIsCommented(const ASource: TBytes; ALine: Integer): Boolean;
var
  Lines: TArray<string>;
  I    : Integer       ;
  S    : string        ;
  P    : Integer       ;
begin
  Result:= False;
  if ALine < 1 then Exit;
  Lines:= TEncoding.UTF8.GetString(ASource).Replace(#13#10, #10).Split([#10]);
  for I:= ALine - 1 to ALine do   { 0-based: the label line and the next one }
  begin
    if (I < 0) or (I > High(Lines)) then Continue;
    S:= Lines[I];
    if S.Contains('//') then Exit(True);
    if S.Contains('(*') then Exit(True);
    P:= Pos('{', S);
    if (P > 0) and not ((P < Length(S)) and (S[P + 1] = '$')) then Exit(True);
  end;
end;

const
  { missing-begin-end, bodies = complex }
  COMPLEX_BODY = 'This body without begin..end has %d lines and %d control words (max %d) -- put begin..end around it, so that one sees where it stops.';

{ missing-begin-end: does this run report a body that starts at this place? The query finds every body without begin; try and case bring
  their own end and count only when the compound bodies are asked for. pLines: the lines of the unit. }
function ReportsBody(const pLines: TArray<string>; const pFinding: TLintFinding; pCompoundOnly: Boolean): Boolean;
begin
  if not InRange(pFinding.StartLine, 1, Length(pLines)) then Exit(not pCompoundOnly);
  var Text: string:= pLines[pFinding.StartLine - 1];
  var First: Integer:= Max(pFinding.StartCol, 1);
  var Last: Integer:= First;
  while (Last <= Length(Text)) and IsNameChar(Text[Last]) do Inc(Last);
  var Word: string:= Copy(Text, First, Last - First);
  Result:= if pCompoundOnly then MatchText(Word, ['if', 'for', 'while', 'repeat', 'with', 'try', 'case'])
    else not MatchText(Word, ['try', 'case']);
end;

function TLinter.Wants(const ARuleId: string): Boolean;
begin
  if (Length(FDisabledRuleIds) > 0) and MatchText(ARuleId, FDisabledRuleIds) then Exit(False); { DISABLEFIX-167 }
  if FOnlyRuleId = '' then Exit(True);
  for var Id: string in FOnlyRuleId.Split([',']) do { v1511 B16: a comma list of ids }
    if SameText(Trim(Id), ARuleId) then Exit(True);
  Result:= False;
end;

function TLinter.WantsPascal: Boolean;
begin
  if (FOnlyRuleId = '') and (Length(FDisabledRuleIds) = 0) then Exit(True);
  Result:= Wants('field-by-name-in-loop') or ((FExcUnit <> '') and Wants('raise-bare-exception'));
  for var QR: TQueryRule in FQueryRules do
    if Wants(QR.Id) then Exit(True);
end;

{ v165 LAZYQ: the .scm rules this file runs, in load order -- the D17 OnlyRuleId filter, the
  literal pre-filter and the file-text scope, moved out of CheckFileImpl unchanged so the pending
  ones among them compile in one parallel batch before any runs. }
function TLinter.QueryRulesFor(const ASource: TBytes): TArray<TQueryRule>;
var
  R: TQueryRule;
begin
  { LITERAL PRE-FILTER -- see TQueryRule.RequiredText.
    A rule whose predicate is anchored to a literal cannot match a file whose
    text does not contain that literal, so running its query over the AST is
    provably wasted. Measured on ORM3: gettickcount-wraparound alone was
    17.48 s of the 52.82 s all 55 rules cost together, for ONE finding.
    The lowercased copy is built at most ONCE per file, and only when some
    rule actually declares a literal -- a corpus of rules that declare none
    pays nothing. LowerReady is a separate flag because an EMPTY file
    lowercases to '' and must not be mistaken for "not computed yet". }
  var LowerSrc  : string  := '';
  var LowerReady: Boolean := False;
  Result:= nil;
  for R in FQueryRules do
  begin
    if not Wants(R.Id) then Continue; { D17: see OnlyRuleId }
    if R.RequiredText <> '' then
    begin
      if not LowerReady then
      begin
        LowerSrc  := LowerCase(TEncoding.UTF8.GetString(ASource));
        LowerReady:= True;
      end;
      if not LowerSrc.Contains(R.RequiredText) then Continue;
    end;
    { FILE-TEXT SCOPE -- see TQueryRule.RequireFileText. Distinct from the
      pre-filter above: that one is a provable optimisation derived from the
      query, this one is the rule declaring WHERE it is meaningful at all.
      Reuses the same lowercased copy, so scope costs nothing extra. }
    if Length(R.RequireFileText) > 0 then
    begin
      if not LowerReady then
      begin
        LowerSrc  := LowerCase(TEncoding.UTF8.GetString(ASource));
        LowerReady:= True;
      end;
      var InScope: Boolean:= False;
      for var Needle: string in R.RequireFileText do
        if LowerSrc.Contains(Needle) then
        begin
          InScope:= True;
          Break;
        end;
      if not InScope then Continue;
    end;
    Result:= Result + [R];
  end;
end;

function TLinter.CheckFileImpl( const AFilePath: string): TArray<TLintFinding>;
const
  LARGE_FILE = 256 * 1024; { bytes; from here on one walk for many queries saves more than merging them costs }
var
  Parser  : TTSParser          ;
  Tree    : TTSTree            ;
  Source  : TBytes             ;
  Findings: TList<TLintFinding>;
  IsDfm   : Boolean            ;
  TextIndex: TSourceTextIndex  ;
  SqlFile  : TSqlFile          ;
begin
  Findings:= TList<TLintFinding>.Create;
  TextIndex:= nil;
  SqlFile  := nil;
  Tree  := nil;
  Parser:= nil;
  try
    // v0.86 (Task 3): transcode ANSI/UTF-16 sources to valid UTF-8 before the
    // parse/slice pipeline (both assume UTF-8). This is the direct lint/lint-all
    // path; without it a valid CP1252 file (SOFTWID class) errored here.
    { 2.8 SIBLING28: a binary .dfm is linted as the text the IDE shows for it; the places are those of that text }
    var RawBytes: TBytes:= if SameText(ExtractFileExt(AFilePath), '.dfm') then ReadFormBytes(AFilePath) else TSourceFile.ReadAllBytes(AFilePath);
    { B30: one that is still binary here is damaged; say so instead of a bogus 1:1 parse error. }
    if SameText(ExtractFileExt(AFilePath), '.dfm') and IsBinaryForm(RawBytes) then
    begin
      if Wants('parser-error') then
      begin
        var BinF: TLintFinding:= Default(TLintFinding);
        BinF.RuleId  := 'parser-error';
        BinF.Severity:= 'warning';
        BinF.Message := 'Binary DFM (TPF0) that cannot be read as a form: damaged or cut short -- not linted';
        BinF.FilePath:= AFilePath;
        BinF.StartLine:= 1;
        BinF.StartCol := 1;
        BinF.EndLine  := 1;
        BinF.EndCol   := 2;
        Findings.Add(BinF);
      end;
      Exit(Findings.ToArray);
    end;
    Source:= EnsureUtf8Bytes(RawBytes, AFilePath);
    { 1.52 BK-TAILS-ENG: the preprocess below blanks an inactive branch to one space per BYTE, so a
      non-ASCII character in it would count as two or three columns. Finding columns are counted on
      these bytes instead (same length -- the offsets agree). }
    var ColSource: TBytes:= Source;
    { Same preprocessing the AST checks now get, through the SAME call, so the
      two lint entry points cannot drift into disagreeing about which branches
      are live. TLinter builds its own parser (see the note below), which is
      exactly why this has to be applied here as well and not only in
      TAstParseCache. Offsets are preserved, so every finding's line/col below
      stays valid; a disabled or failing preprocess returns the bytes unchanged. }
    Source:= TAstParseCache.ApplyPreprocess(Source, AFilePath);
    { Pick the grammar by extension: .dfm -> DFM grammar, everything else -> Pascal.
      Parsing a .dfm with the Pascal grammar produced a spurious parser-error per
      set-literal/root object (see CollectDfmParseErrors). }
    IsDfm:= SameText(ExtractFileExt(AFilePath), '.dfm');
    { D17: a run narrowed to one rule that nothing in this file can emit does
      not pay for the parse at all; nor does one whose rules are all disabled
      (DISABLEFIX-167). }
    if (FOnlyRuleId <> '') or (Length(FDisabledRuleIds) > 0) then
    begin
      var AnyWanted: Boolean:= if IsDfm then Wants('parser-error') or Wants('dfm-hardcoded-credential') else WantsPascal;
      if not AnyWanted then Exit(nil);
    end;
    { SESSION 25 B2 follow-up: time the READ+PARSE alone, separately from
      executing the rule queries.

      Established by inspection: this routine builds its OWN TTSParser, so it
      does not share TAstParseCache with the built-in AST checks -- every file
      is parsed TWICE per lint-all. What that does NOT say is how much of the
      56.17 s this slot costs is the parse rather than the 114 tree-sitter
      queries, and routing this through the cache can only ever recover the
      parse half. Measure before doing the work; this counter is that
      measurement and nothing else. }
    Inc(GLintParseCount);
    var TP0: Int64:= TStopwatch.GetTimeStamp;
    Parser:= TTSParser.Create;
    Parser.Language:= if IsDfm then tree_sitter_dfm else FLanguage;
    try
    Tree:= Parser.Parse(
      function (AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
      var
        Remaining: Integer;
      begin
        Remaining:= Length(Source) - Integer(AByteIndex);
        if Remaining <= 0 then
        begin
          ABytesRead:= 0;
          SetLength(Result, 0);
          Exit;
        end;
        SetLength(Result, Remaining);
        Move(Source[AByteIndex], Result[0], Remaining);
        ABytesRead:= Remaining;
      end, TTSInputEncoding.TSInputEncodingUTF8);
    except
      on E: ETreeTooDeep do { 2.10: every rule would refuse it one by one; the file is left out as one that cannot be read }
      begin
        TSourceFile.Report(AFilePath, E.Message);  // the error is raised in the next line whether or not a hook took the report
        Exception.RaiseOuterException(ESourceTooDeep.Create(Format('cannot read %s: %s', [AFilePath, E.Message]), AFilePath));
      end;
    end;
    Inc(GLintParseTicks, TStopwatch.GetTimeStamp - TP0);
    if IsDfm then
      { DFM: the Pascal *.scm rules and the Pascal-specific walks key off node types
        that don't exist in the DFM grammar (and the queries are compiled against the
        Pascal language), so the only meaningful diagnostic is a genuine grammar error. }
    begin
      var Guard: TRuleGuard:= TRuleGuard.Start(AFilePath);
      while Guard.NextPass do
      try
        if Guard.Open(['parser-error'], Wants('parser-error')) then CollectDfmParseErrors(Tree.RootNode, Source, AFilePath, Findings);
        if Guard.Open(['dfm-hardcoded-credential'], Wants('dfm-hardcoded-credential')) then CheckDfmCredentials(Tree.RootNode, Source, AFilePath, Findings); // v0.76 #10
      except
        on E: Exception do Guard.Failed(E);
      end;
    end
    else
    begin
      var Guard: TRuleGuard:= TRuleGuard.Start(AFilePath); { 2.7: a query that raises costs only its own findings }
      while Guard.NextPass do
      try
        if Guard.Open(['field-by-name-in-loop'], Wants('field-by-name-in-loop')) then
          WalkForFieldByNameInLoop(Tree.RootNode, Source, ColSource, AFilePath, Findings);
      { Rides the parse above rather than adding one. Returns immediately when
        the project has not opted in; its only consumer is the
        raise-bare-exception enrichment. }
        if Guard.Open(['raise-bare-exception'], (FExcUnit <> '') and Wants('raise-bare-exception')) then HarvestExceptions(Tree.RootNode, Source, ColSource, AFilePath);
      except
        on E: Exception do Guard.Failed(E);
      end;
      // External *.scm rules
      var R: TQueryRule;
      var ToRun: TArray<TQueryRule>:= QueryRulesFor(Source); { v165 LAZYQ: pick first, compile once per batch }
      TextIndex:= TSourceTextIndex.Create(Source); { 2.0 LINTSPEED: lets a query that cannot match this text be skipped }
      { 2.12: one file compiles only what can match in it; the rest stays pending. With many files nearly every rule is needed soon. }
      TQueryRuleLoader.CompilePending(if FManyFiles then ToRun else TQueryRuleLoader.NeededFor(ToRun, Tree.RootNode, TextIndex));
      if (FManyFiles or (Length(Source) >= LARGE_FILE)) and (FBatch = nil) then
      begin
        var Batched: TArray<TQueryRule>:= nil;
        for R in FQueryRules do
          if Wants(R.Id) and (FManyFiles or (R.CompileState <> qcsPending)) then Batched:= Batched + [R];
        TQueryRuleLoader.CompilePending(Batched);
        FBatch:= TQueryBatch.Create(FLanguage, Batched);
      end;
      var FromBatch: TArray<TArray<TLintFinding>>:= nil;
      if FBatch <> nil then
        try
              FromBatch:= FBatch.Run(Tree.RootNode, Source, AFilePath, ColSource, TextIndex, ToRun);
        except
          { the merged run cannot say which query raised: this file's queries run one by one below }
          on E: Exception do if TRuleGuard.MustPass(E, AFilePath) then raise;
        end;
      TRuleGuard.MendStack;
      var BodyLines: TArray<string>:= nil; { read at the first finding of missing-begin-end }
      for var RunNo: Integer:= 0 to High(ToRun) do
      begin
        R:= ToRun[RunNo];
        var QFindings: TArray<TLintFinding>:= nil;
        try
          TRuleGuard.TestFault([R.Id]);
          QFindings:= if (FromBatch <> nil) and FBatch.Holds(R) then FromBatch[RunNo]
              else if R.CompileState = qcsPending then nil { it cannot match here, see NeededFor }
              else R.Run(Tree.RootNode, Source, AFilePath, nil, ColSource, TextIndex);
        except
          on E: Exception do NoteRuleSkipped([R.Id], AFilePath, E);
        end;
        TRuleGuard.MendStack;
        for var Found: TLintFinding in QFindings do
        begin
          var F: TLintFinding:= Found;
          { empty-case-branch's own message says "or add a comment if
            intentional" -- but the .scm only anchors on the caseLabel being the
            branch's last child, so it fired whether or not the comment was
            there and the documented escape hatch did not exist. Honour it. }
          if SameText(F.RuleId, 'empty-case-branch') and EmptyBranchIsCommented(Source, F.StartLine) then Continue;
          { their patterns take the else of a case for the one of the if before it }
          if MatchText(F.RuleId, ['empty-conditional', 'empty-case-branch', 'boolean-assign-if', 'boolean-result-returned-directly', 'ifthen-to-if-expression', 'prefer-case'])
            and TBodyShape.IsAtElseOfCase(Tree.RootNode, ColSource, F.StartLine, F.StartCol) then Continue;
          if SameText(F.RuleId, 'missing-begin-end') then
          begin
            if BodyLines = nil then BodyLines:= TEncoding.UTF8.GetString(ColSource).Replace(#13#10, #10).Split([#10]);
            if FBodyRule.Reported = rbComplex then
            begin
              if F.EndLine - F.StartLine + 1 < MIN_LINES then Continue;
              var Shape: TBodyShape:= TBodyShape.At(Tree.RootNode, ColSource, F.StartLine, F.StartCol);
              if not Shape.NeedsBeginEnd(FBodyRule.MaxWords) then Continue;
              F.Message:= Format(COMPLEX_BODY, [Shape.Lines, Shape.ControlWords, FBodyRule.MaxWords]);
            end
            else if not ReportsBody(BodyLines, F, FBodyRule.Reported = rbCompound) then Continue;
          end;
          if SameText(F.RuleId, 'sql-injection-concat') then
          begin
            if SqlFile = nil then SqlFile:= TSqlFile.Create(Tree.RootNode, Source);
            if SqlConcatIsProven(SqlFile, F.StartLine) then Continue;
          end;
          Findings.Add(F);
        end;
      end;
    end;
    Result:= Findings.ToArray;
  finally
    SqlFile.Free;
    TextIndex.Free;
    Tree.Free;
    Parser.Free;
    Findings.Free;
  end; // try
end; // function

{ Collects both halves of stage 1 in ONE walk: every `raise X.Create('lit')`.
  X = Exception is a SITE needing advice; anything else is a CANDIDATE whose
  literal is that class's known message.

  WHY CANDIDATES ARE NOT RESTRICTED TO THE CONFIGURED UNIT. A class declaration
  carries no message -- the only place a message exists is a raise site -- so the
  map has to be built from raise sites wherever they are, and a class raised
  anywhere in the project is a genuine candidate. The config key's job is to turn
  the feature on and to name where a NEW class should go; it is not a filter.

  The first literalString inside the argument list is taken deliberately: for
  `Create('Disk quota exceeded on ' + S)` that is the STATIC PREFIX, which is
  what a class name can be derived from. Ruling 2 (exactly where the literal ends
  and the runtime data begins) is still open and gates stage 3, not this. }
{ The rules-free harvest that `exceptions-sync` walks a project with.

  It deliberately does NOT go through CheckFileImpl. That routine runs 114
  tree-sitter queries and every built-in AST check, and the writer discards all
  of it -- on ORM3 CLIENT that is the difference between paying for a lint-all
  and paying for a parse. What it DOES copy from CheckFileImpl, line for line,
  is how the bytes are obtained: EnsureUtf8Bytes then ApplyPreprocess. Skipping
  the preprocess here would harvest raises inside branches the compiler never
  sees, and the unit would then declare classes for dead messages -- the same
  class of error that put 592 findings into a lint-all before the walk
  preprocessed at all.

  Failure is SILENT and per-file by design: one unreadable or malformed unit
  must not stop a project's exceptions unit from being written, because the
  alternative is a verb that refuses to run until every file in the project
  parses. }
procedure TLinter.HarvestFile(const AFilePath: string);
var
  Parser: TTSParser;
  Tree  : TTSTree  ;
  Source: TBytes   ;
begin
  if FExcUnit = '' then Exit;
  if SameText(ExtractFileExt(AFilePath), '.dfm') then Exit;
  Tree  := nil;
  Parser:= nil;
  try
    try
      Source:= EnsureUtf8Bytes(TSourceFile.ReadAllBytes(AFilePath), AFilePath);
      var ColSource: TBytes:= Source; { 1.52 BK-TAILS-ENG: columns are counted before blanking }
      Source:= TAstParseCache.ApplyPreprocess(Source, AFilePath);
      Parser:= TTSParser.Create;
      Parser.Language:= FLanguage;
      Tree:= Parser.Parse(
        function (AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
        var Remaining: Integer;
        begin
          Remaining:= Length(Source) - Integer(AByteIndex);
          if Remaining <= 0 then
          begin
            ABytesRead:= 0;
            SetLength(Result, 0);
            Exit;
          end;
          SetLength(Result, Remaining);
          Move(Source[AByteIndex], Result[0], Remaining);
          ABytesRead:= Remaining;
        end, TTSInputEncoding.TSInputEncodingUTF8);
      if Tree <> nil then HarvestExceptions(Tree.RootNode, Source, ColSource, AFilePath);
    except
      { see the remark above -- best-effort, never fatal }
    end;
  finally
    Tree.Free;
    Parser.Free;
  end;
end;

procedure TLinter.HarvestExceptions(const ANode: TTSNode; const ASource, AColSource: TBytes; const AFilePath: string);

  function FirstLiteralString(const N: TTSNode): string;
  var
    I: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    if N.NodeType = 'literalString' then Exit(NodeText(N, ASource));
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      Result:= FirstLiteralString(N.NamedChild(I));
      if Result <> '' then Exit;
    end;
  end;

var
  I                : Integer      ;
  Call, Dot, Lhs, Args: TTSNode   ;
  Cls, Msg         : string       ;
  Cand             : TDragExcCand ;
  Site             : TDragExcSite ;
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'raise' then
  begin
    Call:= ANode.ChildByField('exception');
    if (not Call.IsNull) and (Call.NodeType = 'exprCall') then
    begin
      Dot:= Call.ChildByField('entity');
      if (not Dot.IsNull) and (Dot.NodeType = 'exprDot') then
      begin
        Lhs:= Dot.ChildByField('lhs');
        if not Lhs.IsNull then
        begin
          Cls := NodeText(Lhs, ASource);
          Args:= Call.ChildByField('args');
          Msg := NormalizeExcMessage(UnquotePascalString(FirstLiteralString(Args)));
          if SameText(Cls, 'Exception') then
          begin
            { The position must match what the .scm rule reports, or the
              enrichment silently attaches to nothing: its @warn capture is the
              `raise` node, so this is that node's own start. }
            Site.FilePath:= AFilePath;
            Site.Line    := Integer(ANode.StartPoint.row   ) + 1;
            Site.Col     := Utf8ByteColToCharCol(AColSource, ANode.StartByte, ANode.StartPoint.column) + 1; { 1.52 BK-COLS2: character column, counted before blanking (BK-TAILS-ENG) }
            Site.Msg     := Msg;
            Site.Raw     := UnquotePascalString(FirstLiteralString(Args));
            FExcSites:= FExcSites + [Site];
          end
          else if Msg <> '' then
          begin
            Cand.ClsName:= Cls;
            Cand.Msg    := Msg;
            FExcCand:= FExcCand + [Cand];
          end;
        end;
      end;
    end;
  end;
  for I:= 0 to ANode.NamedChildCount - 1 do
    HarvestExceptions(ANode.NamedChild(I), ASource, AColSource, AFilePath);
end;

procedure TLinter.AddHarvest(const ASites: TArray<TDragExcSite>; const ACandidates: TArray<TDragExcCand>);
begin
  FExcSites:= FExcSites + ASites;
  FExcCand := FExcCand + ACandidates;
end;

procedure TLinter.EnrichExceptionFindings(var AFindings: TArray<TLintFinding>);
var
  I, J, K  : Integer       ;
  Key, Cls : string        ;
  Raw      : string        ;
  Gen      : string        ;
  Taken    : TArray<string>;
  Assigned : TDictionary<string, string>;
begin
  if FExcUnit = '' then Exit;
  { Names already spoken for. Seeded with every exception class the harvest
    found, so a generated name can never shadow one that already exists, and
    grown as names are handed out so two messages in one run cannot collide. }
  SetLength(Taken, 0);
  for K:= 0 to High(FExcCand) do
    if FExcCand[K].ClsName <> '' then Taken:= Taken + [FExcCand[K].ClsName];
  { KEY -> the name already handed out for it. Without this the SAME message
    at N sites gets N DIFFERENT names: the corpus run produced
    EPlanSetOnHUBScreen10 and ESublotTablePointingToWrongRecord10 because
    those messages are raised from ten places each, and every repeat
    collided with the name given to the previous one. A numeric suffix must
    separate DIFFERENT messages that collide on a name, never the same
    message from itself -- one message is one class, which is the entire
    premise of the feature. Not reachable by the fixture, which has eight
    distinct messages and no repeats; only the corpus showed it. }
  Assigned:= TDictionary<string, string>.Create;
  try
  for I:= 0 to High(AFindings) do
  begin
    if AFindings[I].RuleId <> 'raise-bare-exception' then Continue;
    Key:= '';
    Raw:= '';
    for J:= 0 to High(FExcSites) do
      if (FExcSites[J].Line = AFindings[I].StartLine) and
         (FExcSites[J].Col  = AFindings[I].StartCol ) and
         SameText(FExcSites[J].FilePath, AFindings[I].FilePath) then
      begin
        Key:= FExcSites[J].Msg;
        Raw:= FExcSites[J].Raw;
        Break;
      end;
    Cls:= '';
    if Key <> '' then
      for var Item in FExcCand do
        if Item.Msg = Key then
        begin
          Cls:= Item.ClsName;
          Break;
        end;
    if Cls <> '' then
      AFindings[I].Message:= AFindings[I].Message +
        Format(' %s already covers this message -- raise it instead.', [Cls])
    else
    begin
      { STAGE 3: name the class that WOULD be generated, rather than telling the
        reader to invent one. "add one to X" is advice they still have to do the
        hard part of; a name they can paste is advice they can act on, which is
        this rule's whole reason for existing.

        Gen is '' when the message has no nameable words -- a bare variable, or
        a pure control string. Such a site is SKIPPED BY THE NAMER, NOT BY THE
        RULE: the finding still fires, it just falls back to the old text.
        Inventing EDontKnow for a contentless message would be the same failure
        this rule was written to fix, wearing a class name. }
      if not Assigned.TryGetValue(Key, Gen) then
      begin
        Gen:= UniqueExceptionClassName(DeriveExceptionClassName(Raw), Taken);
        if Gen <> '' then
        begin
          Taken:= Taken + [Gen];
          Assigned.Add(Key, Gen);
        end;
      end;
      if Gen <> '' then
        AFindings[I].Message:= AFindings[I].Message +
          Format(' No existing exception class covers this message -- add %s to %s.', [Gen, FExcUnit])
      else
        AFindings[I].Message:= AFindings[I].Message +
          Format(' No existing exception class covers this message -- add one to %s.', [FExcUnit]);
    end;
  end;
  finally
    Assigned.Free;
  end;
end;

function TLinter.LintFile( const AFilePath: string): TArray<TLintFinding>;
begin
  Result:= CheckFileImpl(AFilePath);
end;

function TLinter.LintFolder(const APath: string; ARecursive: Boolean): TArray<TLintFinding>;
var
  Mode    : TSearchOption       ;
  Files   : TArray<string>      ;
  F       : string              ;
  All     : TList<TLintFinding> ;
  PartArr : TArray<TLintFinding>;
  P       : TLintFinding        ;
  Patterns: TArray<string>      ;
  Pattern : string              ;
begin
  Mode:= if ARecursive then TSearchOption.soAllDirectories else TSearchOption.soTopDirectoryOnly;
  Patterns:= ['*.pas', '*.dpr', '*.dpk'];
  All:= TList<TLintFinding>.Create;
  try
    for Pattern in Patterns do
    begin
      Files:= TDirectory.GetFiles(APath, Pattern, Mode);
      for F in Files do
      begin
        { SCOPE BEFORE PARSE. Skipping here rather than discarding findings
          later is the whole point: parsing a file to throw its findings away
          is pure cost. The caller records what was skipped so the run can NAME
          it -- a scope filter that reports nothing is indistinguishable from a
          clean codebase. }
        if Assigned(FWalkFilter) and (not FWalkFilter(F)) then Continue;
        try
          PartArr:= CheckFileImpl(F);
          for P in PartArr do All.Add(P);
        except
          on ESettingsUnreadable do raise; { an ESourceUnreadable, but it ends the run }
          on ESourceUnreadable do ; { 2.7 LOCK27: the reader has named it }  // dl:ok empty-on-handler@b304 -- REVIEWED 2026-12-24 LOCK27: the shared reader has already named the file
          { stdout is the --json document (and the transport of the MCP server) }
          on E: Exception do
            if not TSourceFile.Report(F, E.ClassName + ': ' + E.Message) then NoteRuleSkipped(['query rules'], F, E);
        end;
        TRuleGuard.MendStack;
      end;
    end;
    Result:= All.ToArray;
  finally
    All.Free;
  end; // try
end; // function

end.
