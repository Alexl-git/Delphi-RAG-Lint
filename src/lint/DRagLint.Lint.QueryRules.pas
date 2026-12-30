unit DRagLint.Lint.QueryRules;  // dl:ok unit-too-large@5456 -- REVIEWED 2026-11-21 SLZ-S05: 2590 lines; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.JSON
  , System.Generics.Collections
  , System.RegularExpressions
  , TreeSitter
  , TreeSitterLib
  , TreeSitter.Query
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>Static facts about the file being linted that a tree-sitter query cannot see
  /// (index fact F1, ref_types; type ancestry), offered to the predicates of a .scm rule (O2).</summary>
  /// <remarks>
  /// Optional everywhere: no oracle, an index older than 1.44 or an unknown answer means
  /// the rule decides exactly as it did before. An answer may only ADD evidence; an unknown never
  /// silences a rule. An implementation belongs to ONE file and one thread.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.QueryOracleForFile (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.Diagnostics.ExprChecks.TExprChecker.Check (DRagLint.Diagnostics.ExprChecks.pas), [drag-lint]DRagLint.Lint.Linter.EmitFieldByNameLoopFinding (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.Lint.QueryRules.CreateStoreTypeOracle/3 (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.QueryRules.ReceiverProvenOtherClass (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.QueryRules.TQueryRule.Run (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.QueryRules.TQueryTypeOracleScope.Create (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.QueryRules.TQueryTypeOracleScope.Current (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.Diagnostics.ExprChecks, [drag-lint]DRagLint.Lint.Linter, [drag-lint]DRagLint.Lint.QueryRules, [drag-lint]DRagLint.LSP.Completion</para>
  /// <para>Implemented by: TStoreTypeOracle</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ITypeOracle = interface
    ['{6B1F5E0A-3C57-4B8E-9D52-1E0C7A44F2B9}']
    /// <summary>The static type and origin ref_types records for the reference at a position.</summary>
    /// <param name="ALine">1-based line of the identifier.</param>
    /// <param name="ACol">1-based column of the identifier.</param>
    /// <param name="AName">The name written there; a ref of another name is no answer.</param>
    /// <param name="ALeaf">Out: the type's leaf name.</param>
    /// <param name="AVia">Out: where the type came from: decl, member, result, ctor, cast or inline.</param>
    /// <returns>False with no table, no row or a conflicting row.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.QueryRules.EvalNotMetaclassReceiver (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.EvalOracleVia (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.OracleTypeOf (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.ReceiverProvenOtherClass (DRagLint.Lint.QueryRules.pas)</para>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.ClassDescends"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsDynamicArray"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsMetaclass"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsProjectConstant"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsRecord"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeAt(ALine, ACol: Integer; const AName: string; out ALeaf, AVia: string): Boolean;
    /// <summary>Whether a class is PROVEN to descend from an ancestor (index fact type_ancestors).</summary>
    /// <param name="AClassLeaf">The class name, leaf only.</param>
    /// <param name="AAncestorLeaf">The ancestor name, leaf only.</param>
    /// <returns>True only when the whole ancestry was followed and the ancestor is in it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.QueryRules.EvalDeclaredClassDescends (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.EvalEnclosingDescends (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.EvalNotMetaclassReceiver (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.ReceiverProvenOtherClass (DRagLint.Lint.QueryRules.pas)</para>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsDynamicArray"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsMetaclass"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsProjectConstant"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsRecord"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.TypeAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ClassDescends(const AClassLeaf, AAncestorLeaf: string): Boolean;
    /// <summary>Whether a type name is a metaclass (`class of T`) in the project or the library index.</summary>
    /// <param name="ALeaf">The type's leaf name; case-insensitive.</param>
    /// <returns>True only on a classref symbol of that name, with no class of the same name in that index.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.QueryRules.EvalNotMetaclassReceiver (DRagLint.Lint.QueryRules.pas)</para>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.ClassDescends"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsDynamicArray"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsProjectConstant"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.IsRecord"/>
    /// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.TypeAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsMetaclass(const ALeaf: string): Boolean;
    /// <summary>Whether a type name is a record in the project or, when the project does not know it, the library index.</summary>
    /// <param name="ALeaf">The type's leaf name; case-insensitive.</param>
    /// <returns>True only when a record of that name is known and no class or interface of it in that index.</returns>
    function IsRecord(const ALeaf: string): Boolean;
    /// <summary>Whether a bare name is an enum value or a constant the PROJECT declares.</summary>
    /// <param name="AName">The name; matched exactly first, then without regard to case.</param>
    /// <returns>True when the project index knows the name and every symbol of that name is an enum value or a constant.</returns>
    /// <remarks>The library index is not asked: a VCL colour is a constant too, but not one that names a project number.</remarks>
    function IsProjectConstant(const AName: string): Boolean;
    /// <summary>Whether a bare name can only be a value: the project or the library index knows it, and neither knows a type of it.</summary>
    /// <param name="AName">The name; matched exactly first, then without regard to case.</param>
    /// <returns>False with no index, for a name that no index knows, and as soon as one type has the name.</returns>
    function NamesOnlyValues(const AName: string): Boolean;
    /// <summary>Whether a type name is a dynamic array: TArray, TBytes, or a name that stands for one.</summary>
    /// <param name="ALeaf">The type's leaf name, generic arguments allowed (TArray&lt;string&gt;); case-insensitive.</param>
    /// <returns>True only when every type of that name in the project and the library index is an alias that ends in a dynamic
    /// array; False for an unknown name and for a name that is a class, a record or an interface anywhere.</returns>
    function IsDynamicArray(const ALeaf: string): Boolean;
  end;

  /// <summary>One entry of a rule sidecar's "fix" key (autofix wave A0,
  /// 2026-10-27): what the autofix does with the finding's span.</summary>
  /// <remarks>
  /// Grammar (rules\&lt;id&gt;.json): "fix" is ONE object or an ARRAY of
  /// objects; each is { "when_capture": "&lt;name&gt;" (optional), then exactly one
  /// of "replace": "&lt;template&gt;" | "delete": "span" | "statement", plus
  /// optional "uses": "&lt;Unit&gt;" and "risky": true }. The FIRST entry whose
  /// when_capture is bound in the match (or that has none) and whose template
  /// expands completely wins; no winner = the finding carries no fix. Templates
  /// substitute {capture} with the capture's RAW source text (not
  /// regex-escaped, unlike exclude_if_preceded_by) and may span lines ("\n").
  /// An object with neither replace nor a known delete value is ignored.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.QueryRules.pas) ?, DRagLint.Lint.QueryRules.ParseSidecarFix (DRagLint.Lint.QueryRules.pas) ?, DRagLint.Lint.QueryRules.ParseSidecarFix.AddOne (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.TQueryRule.AttachFix (DRagLint.Lint.QueryRules.pas) ?, DRagLint.Lint.QueryRules.TQueryRule.InitFromSidecar (DRagLint.Lint.QueryRules.pas) ?</para>
  /// <para>Used in units: DRagLint.Lint.QueryRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSidecarFix = record
    WhenCapture: string      ;  { '' = always; else applies only when this capture is bound }
    Kind       : TLintFixKind;  { lfkReplace / lfkDeleteSpan / lfkDeleteStatement }
    Template   : string      ;  { lfkReplace only }
    UsesUnit   : string      ;  { '' = none }
    Risky      : Boolean     ;  { behaviour-changing fix: tagged risky, still applied }
    NeedsCompiler: Integer   ;  { 1.38 "needs_compiler": a match that binds this entry is dropped under an older --target-compiler; 0 = any }
  end;

  /// <summary>Where a rule's tree-sitter query is (v165 LAZYQ): not compiled yet, compiled and
  /// usable, or failed (compile error or unknown predicate; reported once as RULE-LOAD-FAIL).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.QueryRules.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TQueryCompileState = (qcsPending, qcsReady, qcsFailed);

  /// <summary>Answers "does this file's text contain the literal X" for many literals over one file,
  /// ASCII case-insensitively, without scanning the text for a literal that cannot be there.</summary>
  /// <remarks>2.0 LINTSPEED: a bitmap of the text's 3-byte sequences rejects almost every absent literal in a few
  /// probes; only a literal whose every sequence occurs is searched for. Never answers False for a
  /// literal that is present. Immutable after Create, so it may be read from several threads.</remarks>
  TSourceTextIndex = class
    strict private
      FText : RawByteString  ; { the file's bytes, ASCII letters lowercased }
      FGrams: TArray<UInt64> ; { bit per hashed 3-byte sequence of FText }
    public
      /// <summary>Indexes one file's text.</summary>
      /// <param name="ASource">The bytes the queries run over (after preprocessing).</param>
      constructor Create(const ASource: TBytes);
      /// <summary>Whether the text contains ALiteral.</summary>
      /// <param name="ALiteral">A lowercase ASCII literal of at least three characters.</param>
      /// <returns>True when it occurs, ignoring ASCII case.</returns>
      function Contains(const ALiteral: string): Boolean;
  end;

  /// <summary>What one query pattern needs from a file's text: every element is a list of literals of which
  /// at least one must occur. Empty = the pattern can match any file.</summary>
  TPatternNeeds = TArray<TArray<string>>;

  // A loaded external lint rule expressed as a tree-sitter S-expression query.
  // Sister .json file (same basename) supplies metadata: id, severity, message.
  /// <summary><!-- drag-lint:auto sum -->A loaded external lint rule expressed as a
  /// tree-sitter S-expression query. Sister .json file (same basename) supplies metadata:
  /// id, severity, message.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Lint.Linter.pas) ?, [drag-lint]declaration (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]declaration (DRagLint.Query.ScmFind.pas) ?, [drag-lint]DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.Linter.TLinter.DefaultDisabledRuleIds (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.Linter.TLinter.Destroy (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.Linter.TLinter.QueryRulesFor (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.Linter.TLinter.WantsPascal (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TQueryBatch.Create (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TQueryBatch.Holds (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TQueryBatch.Run (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TQueryRuleLoader.CompilePending (DRagLint.Lint.QueryRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadAll (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadDeferred (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.QueryRules.TQueryRuleLoader.NeededFor (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Query.ScmFind.CompileScm (DRagLint.Query.ScmFind.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.Lint.Linter, [drag-lint]DRagLint.Lint.QueryRules, [drag-lint]DRagLint.Query.ScmFind</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TQueryRule = class  // dl:ok high-response@f0d0 -- REVIEWED 2026-11-21 SLZ-S05: RFC 59; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    strict private
      FQuery          : TTSQuery       ;
      FOwnsQuery      : Boolean        ; { False = FQuery belongs to TQueryRuleLoader's shared cache }
      FId             : string         ;
      FSeverity       : string         ;
      FMessage        : string         ;
      { v167 DECIDE: optional wording used instead of FMessage when the matched field has NO
        read-only property facade in its class (JSON "message_writable"). '' = not used. }
      FMessageWritable: string         ;
      FSourcePath     : string         ;
      FWarnCapture    : string         ;
      FEnabled        : Boolean        ;
      FRuleId         : string         ;
      { A literal that MUST appear in a file's text for this query to have any
        chance of matching, or '' when none could be proven. See RequiredText. }
      FRequiredText   : string         ;
      FExcludeAncestors: TArray<string>;
      { Node kinds the picked node's DIRECT PARENT must not be (JSON "exclude_if_parent", 2.4 IDXBOUND24). Empty = no
        exemption. index-before-bounds-check lists exprBinary: its bound test guards a LATER operand of a longer and/or chain
        ((S[I] = c) and (I < Length(S)) and (S[I + 1] = d)), so a match that is itself an operand of an outer
        and/or is not an access-before-bound. exclude_if_ancestor cannot say this: it tests the picked node itself too. }
      FExcludeParents: TArray<string>;
      { The MIRROR of FExcludeAncestors: node kinds at least one of which must be
        an ancestor for the match to count at all. Empty = no requirement, which
        is every existing rule, so this changes nothing that does not ask for it.

        Added for concat-in-loop, whose id, comment and message all say "in a
        loop" while its query matched `S := S + X` ANYWHERE -- 328 findings on
        drag-lint's own source, most of them single-shot concatenations that are
        not quadratic in anything. A rule that cannot express its own
        precondition cannot be calibrated; this is that precondition. }
      FRequireAncestors: TArray<string>;
      { Lowercased substrings, ANY of which must occur in the FILE TEXT for
        this rule to run at all. Empty = no requirement (every existing rule).

        This is SCOPE, not the optimisation FRequiredText is. sleep-in-vcl is
        the case that forced it: its query matches any `Sleep(` call anywhere,
        while its id and its whole message are about freezing a VCL UI. A
        headless console or test unit has no UI to freeze, so the finding was
        never true there -- DataCopy carried 11 of them in one DUnitX unit
        whose uses clause names no VCL unit at all.

        A rule that cannot express its own precondition cannot be calibrated,
        which is the same reasoning that added require_ancestor. }
      FRequireFileText: TArray<string>;
      { Callee names whose ARGUMENTS this rule must not fire on. Empty = no
        exemption (every pre-existing rule), so this changes nothing that does
        not ask for it.

        large-magic-number is the case that forced it. `EncodeDate(2026, 8, 11)`
        was reported as a magic number whose remedy is to name the constant --
        but the literal is a YEAR, and `YEAR_2026 = 2026` is a worse way of
        writing 2026. DataCopy carried 16 of these. Reported 2026-08-31 and
        accepted by the owner in the same reply.

        WHY NOT exclude_if_ancestor. That tests an ancestor's NODE KIND, and the
        kind here is `exprCall` -- shared by every call in the language, so
        listing it would silence the rule almost everywhere. The distinguishing
        fact is WHICH routine is being called, which is a node's TEXT, not its
        kind.

        WHY THE NEAREST ENCLOSING CALL, not any ancestor call. In
        `EncodeDate(2026, 8, Foo(5000))` the 5000 is an argument of Foo and must
        still fire; only the nearest exprArgs decides. Verified against a real
        AST dump rather than assumed -- the grammar's node names have been wrong
        in this repo's comments five times. }
      FExcludeArgOf: TArray<string>;
      { Optional PRECEDING-TEXT exemption ("exclude_if_preceded_by", N-14): regexes,
        case-insensitive, with (*name*)-style placeholders -- the capture name in curly braces -- replaced by the regex-escaped text of capture
        @name. The match is dropped when one of them matches the source text of the
        enclosing routine before the picked node. A pattern naming a capture the match
        did not bind never excludes. }
      FExcludePrecededBy: TArray<string>;
      { 2.4.0 FPFIX24-8 ("exclude_if_followed_by"): regexes, case-insensitive, matched against the rest of
        the picked node's LINE (from the node's end byte to the line end). The match is dropped when one
        matches -- large-magic-number uses it to leave a literal its own line already explains with a comment.
        2.5 MARKERUNUSEDFP25: a trailing line comment that IS a review marker (dl:ok / drag-lint:ignore) is cut
        off the tail first -- the marker is no explanation, and counting it made a marker silence its own finding,
        so review-marker-unused called it unused and the autofix removal brought the finding back. }
      FExcludeFollowedBy: TArray<string>;
      { 2.4.0 FPFIX24-8 ("exclude_if_file_matches"): regexes, case-insensitive, matched against the file's
        base name. The match is dropped when one matches -- large-magic-number leaves test units alone. }
      FExcludeFileMatches: TArray<string>;
      { The sidecar "fix" entries (autofix wave A0), in file order; empty = the
        rule carries no sidecar fix. See TSidecarFix. }
      FFixes: TArray<TSidecarFix>;
    private { unit-visible: TQueryRuleLoader.CompilePending reads and completes these }
      { v165 LAZYQ: a deferred rule (CreateDeferred) keeps its language and .scm text and compiles
        on first use (TQueryRuleLoader.CompilePending); FCompileState says where it is. }
      FLanguage    : PTSLanguage       ;
      FQuerySource : string            ;
      FCompileState: TQueryCompileState;
      { 2.0 LINTSPEED: per pattern of FQuery, the literals the file text must hold (PatternNeeds); set with the query. }
      FNeeds       : TArray<TPatternNeeds>;
      { 2.0 LINTSPEED: the .scm text, kept for TQueryBatch, which compiles several rules into one query. }
      FScmText     : string            ;
      FWarned      : Boolean           ; { its RULE-LOAD-WARN lines are printed }
      { 2.12: prints the RULE-LOAD-WARN lines of this rule, once. }
      procedure PrintWarnings;
      property Query: TTSQuery read FQuery; { 2.0 LINTSPEED: the compiled query, for TQueryBatch }
      { Which of this rule's patterns AText allows; nil = none, the rule cannot report here. }
      function PossibleIn(const AText: TSourceTextIndex): TArray<Boolean>;
      { One match of FQuery: evaluates its predicates (APlan) and the sidecar's exemptions and appends the finding,
        if any, to AFound. APlan and ADecls are the private TPredicatePlan and TDeclScopeCache of this unit. }
      procedure TakeMatch(const AMatch: TTSQueryMatch; APlan, ADecls: TObject; const ASource, AColSource: TBytes;
        const AFilePath: string; AFound: TList<TLintFinding>);
      { Everything CreateCompiled does except the query: id, severity, message and every sidecar key. }
      /// <summary><!-- drag-lint:auto sum -->Everything CreateCompiled does except the
      /// query: id, severity, message and every sidecar key.</summary>
      /// <param name="AQuerySource"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AScmPath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AJsonPath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.TQueryRule.CreateCompiled (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.TQueryRule.CreateDeferred (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadSettings, DRagLint.Lint.QueryRules.ExtractRequiredLiteral, DRagLint.Lint.QueryRules.ParseSidecarFix, DRagLint.Lint.RuleCatalog.RegisterSidecarFixRule, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONArray.TEnumerator.GetCurrent, System.JSON.TJSONArray.TEnumerator.MoveNext, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Format/2, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
      /// <para>Complexity: 21 (cyclomatic, outer body), 92 lines (full implementation)</para>
      /// <para>Reads: FId, FExcludeParents, FExcludeAncestors, FExcludeArgOf, FExcludePrecededBy, FExcludeFollowedBy, FExcludeFileMatches, FRequireAncestors (+2 more)   Writes: FSourcePath, FId, FSeverity, FMessage, FWarnCapture, FEnabled, FRequiredText, FRuleId (+10 more)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadSettings"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.ExtractRequiredLiteral"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.ParseSidecarFix"/>
      /// <seealso cref="DRagLint.Lint.RuleCatalog.RegisterSidecarFixRule"/>
      /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure InitFromSidecar(const AQuerySource, AScmPath, AJsonPath: string);
      { Takes AQuery (compiled elsewhere, nil allowed) and checks it: '' = usable, else the
        RULE-LOAD-FAIL text (compile failure or unknown predicate). Sets FCompileState. }
      /// <summary><!-- drag-lint:auto sum -->Takes AQuery (compiled elsewhere, nil
      /// allowed) and checks it: '' = usable, else the RULE-LOAD-FAIL text (compile
      /// failure or unknown predicate). Sets FCompileState.</summary>
      /// <param name="AQuery"><!-- drag-lint:auto type -->const TTSQuery</param>
      /// <param name="AErrOff"><!-- drag-lint:auto type -->const UInt32</param>
      /// <param name="AErrType"><!-- drag-lint:auto type -->const TTSQueryError</param>
      /// <param name="AOwnsQuery"><!-- drag-lint:auto type -->const Boolean</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: Format('tree-sitter query
      /// compile failed: rule "%s" (offset %d, errType %d, source %s)', [FId, AErrOff,
      /// Ord(AErrType), FSourcePath]); ''.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.TQueryRule.CreateCompiled (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.TQueryRuleLoader.CompilePending (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: DRagLint.Lint.QueryRules.PatternNeeds, DRagLint.Lint.QueryRules.UnknownPredicate, System.SysUtils.Format/2, TreeSitter.Query.TTSQuery.PatternCount</para>
      /// <para>Reads: FQuery, FId, FSourcePath, FNeeds   Writes: FQuery, FOwnsQuery, FQuerySource, FCompileState, FNeeds</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.PatternNeeds"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.UnknownPredicate"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="TreeSitter.Query.TTSQuery.PatternCount"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AttachFix"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function AdoptQuery(const AQuery: TTSQuery; const AErrOff: UInt32; const AErrType: TTSQueryError; const AOwnsQuery: Boolean): string;
    strict private
      { True if the picked node (or any ancestor up to the root) is one of the
        node kinds in FExcludeAncestors -- used to suppress a match that sits in
        a structural context the rule should not flag (e.g. an integer literal
        that IS the value of a const definition, for large-magic-number). }
      /// <summary><!-- drag-lint:auto sum -->True if the picked node (or any ancestor up
      /// to the root) is one of the node kinds in FExcludeAncestors -- used to suppress a
      /// match that sits in a structural context the rule should not flag (e.g. an
      /// integer literal that IS the value of a const definition, for
      /// large-magic-number).</summary>
      /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.TQueryRule.TakeMatch (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: System.SysUtils.SameText/2, TreeSitter.TTSNodeHelper.IsError, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
      /// <para>Reads: FExcludeAncestors</para>
      /// <para>Pure</para>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.IsError"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Parent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function InExcludedAncestor(const ANode: TTSNode): Boolean;
      /// <summary>True when the class enclosing ANode declares a read-only property
      /// (a property ... read <field> with no write) over the field ANode names.</summary>
      /// <param name="ANode">The field-name node the rule picked.</param>
      /// <param name="ASource">UTF-8 bytes of the file the node belongs to.</param>
      /// <returns>False when ANode has no enclosing declClass or no such property exists.</returns>
      class function HasReadOnlyFacade(const ANode: TTSNode; const ASource: TBytes): Boolean; static;
      { True when FRequireAncestors is empty (no requirement) or the node has an
        ancestor of one of those kinds. }
      /// <summary><!-- drag-lint:auto sum -->True when FRequireAncestors is empty (no
      /// requirement) or the node has an ancestor of one of those kinds.</summary>
      /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.TQueryRule.TakeMatch (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: System.SysUtils.SameText/2, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
      /// <para>Reads: FRequireAncestors</para>
      /// <para>Pure</para>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.Parent"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AdoptQuery"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function HasRequiredAncestor(const ANode: TTSNode): Boolean;
      /// <summary>True when the node sits in the argument list of a call whose
      /// callee is named in <c>exclude_if_argument_of</c>.</summary>
      /// <param name="ANode">The node the finding would be reported on.</param>
      /// <param name="ASource">The file's bytes; the callee name is node TEXT,
      /// so it cannot be answered from the tree shape alone.</param>
      /// <returns>True to DROP the match. False when no exemption is declared,
      /// which is every pre-existing rule.</returns>
      /// <remarks>
      /// Only the NEAREST enclosing argument list is consulted, so a
      /// literal nested in an inner call is judged by that inner callee. See
      /// <c>FExcludeArgOf</c> for why this cannot be an ancestor-kind test.
      /// Pure.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.TQueryRule.TakeMatch (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: DRagLint.Lint.QueryRules.NodeText, System.SysUtils.SameText/2, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
      /// <para>Returns: False</para>
      /// <para>Reads: FExcludeArgOf</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.NodeText"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="System.SysUtils.Trim"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
      /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsArgumentOfExcludedCallee(const ANode: TTSNode; const ASource: TBytes): Boolean;
      /// <summary><!-- drag-lint:auto sum -->N-14. See FExcludePrecededBy. The window is
      /// the enclosing routine (defProc) up to the picked node, or the file start when
      /// the match is outside a routine. Each brace-wrapped capture name becomes the
      /// regex-escaped text of capture @name, so the pattern can insist on the SAME array
      /// the match named.</summary>
      /// <param name="APicked"><!-- drag-lint:auto type -->const TTSNode</param>
      /// <param name="ACaptures"><!-- drag-lint:auto type -->const TTSQueryCaptureArray</param>
      /// <param name="ASource"><!-- drag-lint:auto type -->const TBytes</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
      /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.TQueryRule.TakeMatch (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Escape, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Lint.QueryRules.NodeText, Integer, System.SysUtils.StringReplace, System.SysUtils.TEncoding.GetString/3, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.Trim, System.SysUtils.TStringHelper.EndsWith/1, TreeSitter.Query.TTSQuery.CaptureNameForID, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent, TreeSitter.TTSNodeHelper.StartByte</para>
      /// <para>Complexity: 18 (cyclomatic, outer body), 60 lines (full implementation)</para>
      /// <para>Reads: FExcludePrecededBy, FQuery</para>
      /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Escape"/>
      /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.NodeText"/>
      /// <seealso cref="System.SysUtils.StringReplace"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetString"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsPrecededByExcludedText(const APicked: TTSNode; const ACaptures: TTSQueryCaptureArray; const ASource: TBytes): Boolean;
      /// <summary>2.4.0 FPFIX24-8. See FExcludeFollowedBy: tests the rest of the picked node's line.</summary>
      /// <param name="APicked">The node the finding would pin to.</param>
      /// <param name="ASource">The file's UTF-8 bytes.</param>
      /// <returns>True when a "exclude_if_followed_by" regex matches the text after the node on its line, a trailing
      /// review-marker line comment (dl:ok / drag-lint:ignore) left out.</returns>
      /// <exception cref="EEncodingError">Not raised for valid UTF-8; a malformed tail raises it.</exception>
      /// <remarks>2.5 MARKERUNUSEDFP25: the answer is the same with and without a review marker on the line, so a
      /// marker is judged on the finding the line has without it (DLTester v250markerunusedfp25).</remarks>
      function IsFollowedByExcludedText(const APicked: TTSNode; const ASource: TBytes): Boolean;
      /// <summary>2.4.0 FPFIX24-8. See FExcludeFileMatches: tests the file's base name.</summary>
      /// <param name="AFilePath">The file being linted.</param>
      /// <returns>True when an "exclude_if_file_matches" regex matches the base name.</returns>
      function IsExcludedFile(const AFilePath: string): Boolean;
      { Expands the first applicable fix entry onto AFinding. False = that entry's
        needs_compiler is newer than ActiveTargetCompiler: the caller drops the match. }
      /// <summary><!-- drag-lint:auto sum -->Expands the first applicable fix entry onto
      /// AFinding. False = that entry's needs_compiler is newer than
      /// ActiveTargetCompiler: the caller drops the match.</summary>
      /// <param name="AFinding"><!-- drag-lint:auto type -->var TLintFinding</param>
      /// <param name="ACaptures"><!-- drag-lint:auto type -->const TTSQueryCaptureArray</param>
      /// <param name="ASource"><!-- drag-lint:auto type -->const TBytes</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.TQueryRule.TakeMatch (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: DRagLint.Lint.QueryRules.ExpandFixTemplate, DRagLint.Lint.QueryRules.NodeText, DRagLint.Lint.TargetCompiler.ActiveTargetCompiler, DRagLint.Lint.TargetCompiler.IsGatedByTarget, System.StrUtils.IndexText, TreeSitter.Query.TTSQuery.CaptureNameForID</para>
      /// <para>Reads: FQuery, FFixes</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.ExpandFixTemplate"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.NodeText"/>
      /// <seealso cref="DRagLint.Lint.TargetCompiler.ActiveTargetCompiler"/>
      /// <seealso cref="DRagLint.Lint.TargetCompiler.IsGatedByTarget"/>
      /// <seealso cref="System.StrUtils.IndexText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function AttachFix(var AFinding: TLintFinding; const ACaptures: TTSQueryCaptureArray; const ASource: TBytes): Boolean;
    public
      /// <param name="ALanguage"><!-- drag-lint:auto type -->const PTSLanguage</param>
      /// <param name="AQuerySource"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AScmPath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AJsonPath"><!-- drag-lint:auto type -->const string</param>
      /// <exception cref="Exception"><!-- drag-lint:auto exc -->via DRagLint.Lint.QueryRules.TQueryRule.CreateCompiled</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Lint.QueryRules.TQueryRule.CreateCompiled, TreeSitter.Query.TTSQuery.Create, TSQueryError</para>
      /// <para>constructor</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.CreateCompiled"/>
      /// <seealso cref="TreeSitter.Query.TTSQuery.Create"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AdoptQuery"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AttachFix"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.CreateDeferred"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const ALanguage: PTSLanguage; const AQuerySource, AScmPath, AJsonPath: string);
      /// <summary>Builds the rule around a query compiled elsewhere -- the loader
      /// compiles every .scm in parallel, then builds the rules in path order.</summary>
      /// <param name="AQuerySource">The .scm text AQuery was compiled from.</param>
      /// <param name="AScmPath">Path of the .scm; its base name is the default id.</param>
      /// <param name="AJsonPath">Sidecar json path; skipped when it does not exist.</param>
      /// <param name="AQuery">The compiled query, or nil. Ownership passes to the
      /// rule at entry, so it is freed even when this constructor raises.</param>
      /// <param name="AErrOff">ts_query_new error offset, reported on failure.</param>
      /// <param name="AErrType">ts_query_new error type, reported on failure.</param>
      /// <param name="AOwnsQuery">False for a query from the loader's shared cache (ShareCompiled):
      /// the rule then never frees it. Default True (the rule owns AQuery).</param>
      /// <exception cref="Exception">AQuery is nil or did not compile, or names a predicate
      /// outside KNOWN_PREDICATES (v165: a misspelt predicate used to pass every match).</exception>
      /// <remarks>
      /// Same observable effects, in the same order, as Create.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.TQueryRule.Create (DRagLint.Lint.QueryRules.pas), DRagLint.Query.ScmFind.CompileScm (DRagLint.Query.ScmFind.pas)</para>
      /// <para>Calls: DRagLint.Lint.QueryRules.TQueryRule.AdoptQuery, DRagLint.Lint.QueryRules.TQueryRule.InitFromSidecar, System.SysUtils.Exception.Create/1</para>
      /// <para>constructor</para>
      /// <para>Writes: FQuery, FOwnsQuery, FScmText</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AdoptQuery"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.InitFromSidecar"/>
      /// <seealso cref="System.SysUtils.Exception.Create"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AttachFix"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor CreateCompiled(const AQuerySource, AScmPath, AJsonPath: string; const AQuery: TTSQuery; const AErrOff: UInt32; const AErrType: TTSQueryError; const AOwnsQuery: Boolean = True);
      /// <summary>Builds the rule from its .scm text and sidecar WITHOUT compiling the query
      /// (v165 LAZYQ): the query is compiled on first use, by TQueryRuleLoader.CompilePending
      /// or by Run itself.</summary>
      /// <param name="ALanguage">The grammar the query is compiled against later; not nil.</param>
      /// <param name="AQuerySource">The .scm text; kept until the compile.</param>
      /// <param name="AScmPath">Path of the .scm; its base name is the default id.</param>
      /// <param name="AJsonPath">Sidecar json path; skipped when it does not exist.</param>
      /// <exception cref="Exception">Only what reading the sidecar raises; a query that does not
      /// compile is reported at first use (RULE-LOAD-FAIL), never here.</exception>
      /// <remarks>
      /// Id, severity, message, enabled, the pre-filters and the fixes are all known
      /// here, so the duplicate-id check and DefaultDisabledRuleIds need no compile.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadDeferred (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: DRagLint.Lint.QueryRules.TQueryRule.InitFromSidecar</para>
      /// <para>constructor</para>
      /// <para>Writes: FLanguage, FQuerySource, FScmText, FOwnsQuery, FCompileState</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.InitFromSidecar"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AdoptQuery"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AttachFix"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.Create"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.CreateCompiled"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor CreateDeferred(const ALanguage: PTSLanguage; const AQuerySource, AScmPath, AJsonPath: string);
      /// <summary>Where this rule's query is: pending (deferred, not used yet), ready or failed.</summary>
      property CompileState: TQueryCompileState read FCompileState;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Reads: FOwnsQuery, FQuery</para>
      /// <para>Pure</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AdoptQuery"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AttachFix"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.Create"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.CreateCompiled"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.CreateDeferred"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <param name="ARootNode"><!-- drag-lint:auto type -->const TTSNode</param>
      /// <param name="ASource"><!-- drag-lint:auto type -->const TBytes</param>
      /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AOracle">Optional (O2): static facts for #declared-type?, #oracle-via? and #enclosing-class-descends?. nil asks TQueryTypeOracleScope.Current; none = the rule decides as before.</param>
      /// <param name="AColSource">Optional (1.52 BK-TAILS-ENG): the UTF-8 bytes BEFORE the preprocessor blanked inactive branches, same length as ASource; finding columns are counted on it, because a blanked non-ASCII character is one space per BYTE. nil = ASource.</param>
      /// <param name="AText">Optional (2.0 LINTSPEED): the text index of ASource. With it, a query none of whose patterns can match this text is not run, and a match of a pattern that cannot pass is dropped before its predicates are evaluated. nil = no such filter; the findings are the same.</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed:
      /// FoundList.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.Query.ScmFind.TScmRun.PlacesIn (DRagLint.Query.ScmFind.pas)</para>
      /// <para>Calls: DRagLint.Lint.QueryRules.NoteRuleTicks, DRagLint.Lint.QueryRules.RuleProfileArmed, DRagLint.Lint.QueryRules.TDeclScopeCache.Create, DRagLint.Lint.QueryRules.TPredicatePlan.Create, DRagLint.Lint.QueryRules.TQueryRule.PossibleIn, DRagLint.Lint.QueryRules.TQueryRule.TakeMatch, DRagLint.Lint.QueryRules.TQueryRuleLoader.CompilePending, DRagLint.Lint.QueryRules.TQueryTypeOracleScope.Current, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.Query.TTSQueryCursor.Create, TreeSitter.Query.TTSQueryCursor.Execute, TreeSitter.Query.TTSQueryCursor.NextMatch</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 52 lines (full implementation)</para>
      /// <para>Reads: FCompileState, FQuery, FRuleId</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.NoteRuleTicks"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.RuleProfileArmed"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TDeclScopeCache.Create"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TPredicatePlan.Create"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.PossibleIn"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Run(const ARootNode: TTSNode; const ASource: TBytes; const AFilePath: string; const AOracle: ITypeOracle = nil; const AColSource: TBytes = nil; const AText: TSourceTextIndex = nil): TArray<TLintFinding>;
      /// <summary>A literal the FILE TEXT must contain for this rule's query to
      /// be capable of matching -- a cheap pre-filter the caller may use to skip
      /// running the query at all. '' when no such literal could be proven.</summary>
      /// <remarks>
      /// WHY. Measured on ORM3 2026-08-24: `gettickcount-wraparound` cost 17.48 s
      /// of the 52.82 s ALL 55 .scm rules cost together -- a third of the phase --
      /// to produce ONE finding on the whole corpus. It matches bare
      /// `(identifier)`, so tree-sitter visits every identifier in every file and
      /// runs a regex on each.
      ///
      /// The tempting fix is to narrow the pattern to `(exprCall ...)` like its
      /// cheap sibling `outputdebugstring` (1.41 s, same job). That is WRONG: the
      /// rule's one real hit is `GetTickCount` WITHOUT parentheses, passed as an
      /// argument, so narrowing would buy 16 s by deleting the only finding it has
      /// ever produced here.
      ///
      /// This is the semantics-preserving alternative. The predicate is anchored
      /// to a literal, so the query provably cannot match a file whose text does
      /// not contain that literal -- skipping it changes no result.
      ///
      /// DELIBERATELY CONSERVATIVE: set ONLY when the .scm holds exactly ONE
      /// `#match?` whose pattern is exactly `(?i)^word$`. More than one predicate,
      /// or any regex machinery beyond that, and this stays '' and the rule runs
      /// as before. A wrong literal here would silence a rule, which is far worse
      /// than a slow one -- so the bar is "provable", not "probably fine".
      /// </remarks>
      property RequiredText: string read FRequiredText;
      /// <summary>Lowercased substrings, ANY of which must appear in a file's
      /// text before this rule runs against it. Empty means no requirement.</summary>
      property RequireFileText: TArray<string> read FRequireFileText;
      property Id        : string  read FId      ;
      property Severity  : string  read FSeverity;
      property Message   : string  read FMessage ;
      property SourcePath: string  read FSourcePath;
      property Enabled   : Boolean read FEnabled ;
      property RuleId    : string  read FRuleId  ;
      /// <summary>The sidecar "fix" entries; empty when the rule has none.</summary>
      property Fixes     : TArray<TSidecarFix> read FFixes;
  end;

  /// <summary>Runs many query rules over a file in a few tree walks instead of one walk per rule.</summary>
  /// <remarks>2.0 LINTSPEED, for a sweep over many files. The rules' .scm texts are compiled into a few merged
  /// queries; each match is handed to the rule whose pattern it is, renumbered to that rule's own query, so
  /// predicates, exemptions, messages and fixes are the rule's own code. The findings per rule are those of
  /// TQueryRule.Run, in the same order. Costs a second compile, so it does not pay for a single file. Does
  /// not own the rules, which must outlive it. Not thread-safe.</remarks>
  TQueryBatch = class
    strict private
      type
        TGroup = record
          Query  : TTSQuery              ;
          RuleOf : TArray<Integer>       ; { merged pattern -> index in FRules }
          LocalOf: TArray<Integer>       ; { merged pattern -> pattern of that rule's query }
          CapOf  : TArray<TArray<Integer>>; { [position of the rule in this group][merged capture] -> its own id, -1 = none }
          SlotOf : TArray<Integer>       ; { merged pattern -> first index of CapOf }
        end;
      var
        FRules : TArray<TQueryRule>      ;
        FPlans : TArray<TObject>         ; { TPredicatePlan per rule: decoded once, regexes compiled once }
        FGroups: TArray<TGroup>          ;
      procedure BuildGroup(const ALanguage: PTSLanguage; AFirst, AStep: Integer; var AGroup: TGroup);
    public
      /// <summary>Compiles the merged queries.</summary>
      /// <param name="ALanguage">The grammar the rules are for.</param>
      /// <param name="ARules">The rules; one that is not CompileState ready is left out.</param>
      constructor Create(const ALanguage: PTSLanguage; const ARules: TArray<TQueryRule>);
      destructor Destroy; override;
      /// <summary>Whether ARule can be asked through this batch.</summary>
      /// <param name="ARule">A rule of the caller's set.</param>
      /// <returns>False for a rule that was not ready or whose merged query did not compile: call its Run.</returns>
      function Holds(const ARule: TQueryRule): Boolean;
      /// <summary>Runs the active rules over one tree.</summary>
      /// <param name="ARootNode">The tree.</param>
      /// <param name="ASource">The bytes the tree was parsed from.</param>
      /// <param name="AFilePath">The path findings carry.</param>
      /// <param name="AColSource">As TQueryRule.Run.</param>
      /// <param name="AText">The text index of ASource.</param>
      /// <param name="AActive">The rules to run on this file; those the batch does not hold are skipped.</param>
      /// <returns>One element per element of AActive: its findings.</returns>
      function Run(const ARootNode: TTSNode; const ASource: TBytes; const AFilePath: string; const AColSource: TBytes;
        const AText: TSourceTextIndex; const AActive: TArray<TQueryRule>): TArray<TArray<TLintFinding>>;
  end;
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.Lint.Linter.TLinter.Create (DRagLint.Lint.Linter.pas), DRagLint.Lint.QueryRules.finalization (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.TQueryRule.Run (DRagLint.Lint.QueryRules.pas)</para>
  /// <para>Used in units: DRagLint.Lint.Linter, DRagLint.Lint.QueryRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TQueryRuleLoader = class
    public
      // Loads every *.scm under ARulesDir as a TQueryRule, paired with the
      // sibling <basename>.json if present. Skips and warns on compile failures.
      /// <summary><!-- drag-lint:auto sum -->Loads every *.scm under ARulesDir as a
      /// TQueryRule, paired with the sibling &lt;basename&gt;.json if present. Skips and
      /// warns on compile failures.</summary>
      /// <param name="ALanguage"><!-- drag-lint:auto type -->const PTSLanguage</param>
      /// <param name="ARulesDir"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->TArray&lt;TQueryRule&gt;</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Lint.QueryRules.TQueryRuleLoader.CompilePending, DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadDeferred</para>
      /// <para>Catches: Exception (re-raise)</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.CompilePending"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadDeferred"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.ClearCompiledCache"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.CompiledCacheCount"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.NeededFor"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LoadAll(const ALanguage: PTSLanguage; const ARulesDir: string): TArray<TQueryRule>;
      /// <summary>Loads every *.scm under ARulesDir like LoadAll but compiles NO query
      /// (v165 LAZYQ, owner ruling 2026-12-02): each rule compiles on first use.</summary>
      /// <param name="ALanguage">The grammar the queries compile against later.</param>
      /// <param name="ARulesDir">The rules folder; a missing folder loads nothing.</param>
      /// <returns>The rules in sorted-path order, all pending; the caller owns them.</returns>
      /// <remarks>
      /// RULE-DUPLICATE-ID and a sidecar that cannot be read still print here. A query
      /// that does not compile, or names an unknown predicate, is reported as RULE-LOAD-FAIL when
      /// the rule is first used -- a rule no file ever runs is never compiled and never reported.
      /// ts_query_new was ~all of a single-file lint's fixed start (114 rules, 1.3-3.1 s wall).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.Linter.TLinter.Create (DRagLint.Lint.Linter.pas), DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadAll (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadSettings, DRagLint.Lint.QueryRules.IsUnderNestedRulesDir, DRagLint.Lint.QueryRules.RuleProfileArmed, DRagLint.Lint.QueryRules.TQueryRule.CreateDeferred, DRagLint.Lint.RetiredRules.NoteRetiredRuleFiles, System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add (+10 more)</para>
      /// <para>Catches: ESettingsUnreadable (re-raise); Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadSettings"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.IsUnderNestedRulesDir"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.RuleProfileArmed"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.CreateDeferred"/>
      /// <seealso cref="DRagLint.Lint.RetiredRules.NoteRetiredRuleFiles"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LoadDeferred(const ALanguage: PTSLanguage; const ARulesDir: string): TArray<TQueryRule>;
      /// <summary>Compiles, in parallel, every rule of ARules that is still pending; then, in
      /// ARules order, prints RULE-LOAD-FAIL for each one that failed.</summary>
      /// <param name="ARules">Any rules; ready or failed ones are skipped. nil entries are not allowed.</param>
      /// <remarks>
      /// Serialised by a process-wide lock, so two linters may call it at once. Honours
      /// ShareCompiled. Under DRAGLINT_PROFILE prints one `[rule-load] N rules compiled` line per
      /// call that compiled something.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), DRagLint.Lint.QueryRules.TQueryRule.Run (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadAll (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: CompileOne, DRagLint.Lint.QueryRules.CachedQuery, DRagLint.Lint.QueryRules.PublishQuery, DRagLint.Lint.QueryRules.RuleProfileArmed, DRagLint.Lint.QueryRules.TQueryRule.AdoptQuery, DRagLint.Lint.QueryRules.TQueryRule.PrintWarnings, System.Math.Min/2, System.SysUtils.Format/2, System.SysUtils.Format/3, System.SysUtils.TFormatSettings.Invariant, System.Threading.TParallel.&amp;For/3, TreeSitter.Query.TTSQuery.Create, Writeln</para>
      /// <para>Complexity: 14 (cyclomatic, outer body), 98 lines (full implementation)</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.CachedQuery"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.PublishQuery"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.RuleProfileArmed"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.AdoptQuery"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRule.PrintWarnings"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure CompilePending(const ARules: TArray<TQueryRule>);
      /// <summary>The rules of ARules this file needs compiled: all but the pending ones whose .scm text proves that no
      /// pattern of theirs can match in the tree below ARoot (2.12).</summary>
      /// <param name="ARules">Any rules; one that is compiled already, or failed, stays in the answer.</param>
      /// <param name="ARoot">The root of the parsed file.</param>
      /// <param name="AText">The text index of the same file.</param>
      /// <returns>In the order of ARules. A rule that is left out stays pending and reports nothing for this file.</returns>
      /// <remarks>A pattern cannot match when the tree has no node of a kind it asks for, or the text lacks a literal one of
      /// its predicates needs. A text that is not understood, that names an unknown kind, field, capture or predicate, is
      /// always in the answer, so the compiler reports it. A pattern the grammar can never produce is reported with the first
      /// file that holds all of its kinds. One compile takes about 15 ms, a one-file run did 125 of them.</remarks>
      class function NeededFor(const ARules: TArray<TQueryRule>; const ARoot: TTSNode; const AText: TSourceTextIndex): TArray<TQueryRule>;
      /// <summary>Number of compiled queries the process-wide cache holds (0 while
      /// <see cref="ShareCompiled"/> has never been on).</summary>
      /// <returns>The cache entry count; one entry per distinct (language, query text).</returns>
      /// <remarks>
      /// Thread-safe. Pinned by tests\dltester\areas\selftest\DLT.SelfTest.RuleQueryCache.pas.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Returns: if GQueryCache = nil then 0</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.ClearCompiledCache"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.CompilePending"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadAll"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadDeferred"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.NeededFor"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CompiledCacheCount: Integer;
      /// <summary>Frees every cached compiled query and empties the cache.</summary>
      /// <remarks>
      /// The caller must have freed every TQueryRule that a shared load returned
      /// first: those rules point at the cached queries and do not own them. Runs at unit
      /// finalization as well.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.QueryRules.finalization (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Calls: System.SysUtils.FreeAndNil</para>
      /// <seealso cref="System.SysUtils.FreeAndNil"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.CompiledCacheCount"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.CompilePending"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadAll"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryRuleLoader.LoadDeferred"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure ClearCompiledCache;
      /// <summary>Opt-in (default False): LoadAll keeps each compiled query in a
      /// process-wide cache keyed by (language, exact .scm text) and hands later loads the
      /// same compiled query instead of running ts_query_new again.</summary>
      /// <remarks>For processes that run many lint verbs in one address space (the
      /// DLTester white-box harness): ts_query_new is ~all of a single-file lint's fixed
      /// start (114 rules, 1.3-3.1 s wall, measured 2026-12-02). A CLI process loads the
      /// rules once and leaves it off, so its behaviour and output are unchanged. The
      /// RULE-LOAD-FAIL / RULE-DUPLICATE-ID messages still print on every load; a query
      /// that failed to compile is never cached. Set it before the first load.</remarks>
      class var ShareCompiled: Boolean;
  end;

  /// <summary>One rule's share of the .scm query cost, accumulated across every
  /// file this process linted.</summary>
  /// <remarks>
  /// Diagnostic only, and populated ONLY while DRAGLINT_PROFILE is set.
  /// See QueryRuleTimings for why this exists.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.CLI.LintRun.PrintQueryRuleTimes (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.Lint.QueryRules.QueryRuleTimings (DRagLint.Lint.QueryRules.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.Lint.QueryRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
type
  TQueryRuleTiming = record
    /// <summary>The rule id as the sidecar json declares it.</summary>
    RuleId : string ;
    /// <summary>Seconds spent inside TQueryRule.Run for this rule.</summary>
    Seconds: Double ;
    /// <summary>Times Run was entered -- normally once per scanned file.</summary>
    Calls  : Int64  ;
  end;

/// <summary>The literals of which at least one must occur in any text APattern matches (2.0 LINTSPEED).</summary>
/// <param name="APattern">A rule predicate's regex, optionally starting with (?i).</param>
/// <returns>Lowercase ASCII literals of three or more characters; nil when none can be PROVEN, which
/// callers must read as "may match any text".</returns>
/// <remarks>Never claims a literal it cannot prove: look-arounds, back-references, inline flag groups and
/// non-ASCII characters all answer nil.</remarks>
function RegexNeedsOneOf(const APattern: string): TArray<string>;

type
  /// <summary>One thing wrong with a .scm rule text that the query compiler accepts silently (RULEESC25).</summary>
  TScmWarning = record
    /// <summary>1-based line of the .scm text where the string literal (or the escape in it) sits.</summary>
    Line   : Integer;
    /// <summary>What is wrong, for RULE-LOAD-WARN: names the escape, or the regex error.</summary>
    Message: string ;
  end;

/// <summary>Finds the .scm string escapes tree-sitter swallows and the predicate regexes that cannot compile.</summary>
/// <param name="AScmText">The full text of one rules\*.scm file.</param>
/// <returns>One entry per swallowed escape and per regex that fails to compile, in text order; empty when the rule is sound.</returns>
/// <remarks>The tree-sitter query parser keeps only n, r, t, 0, a backslash and a double quote as escapes; for any other
/// `\c` it drops the backslash, so `"\w+"` reaches the regex engine as `w+` and a rule written that way is silently dead
/// (a regex backslash is written `\\w`). A `#match?`-family regex that fails to compile matches nothing, also silently.
/// Comments (from a semicolon to the end of the line) are not read. Pure; thread-safe.</remarks>
function ScmRuleWarnings(const AScmText: string): TArray<TScmWarning>;

/// <summary>Per-rule .scm query cost, most expensive first.</summary>
/// <returns>One entry per rule that ran; empty when DRAGLINT_PROFILE was unset.</returns>
/// <remarks>
/// SESSION 36 (P3). The .scm queries are the largest single item left in
/// lint-all -- 54.35 s of a 277 s ORM3 run -- but that is the cost of all 114
/// TOGETHER, which is not something a fix can be aimed at. The standing
/// instruction on this item is to MEASURE PER RULE BEFORE TOUCHING ANYTHING,
/// because the last two attempts to optimise this phase from the aggregate
/// picked the wrong target: the quadratic `Findings := Findings + X` measured
/// 0.00 s, and the .scm double parse was real but worth 1.38 s of 271 s.
/// Two QueryPerformanceCounter reads per rule per file, and only when armed.
/// Not thread-safe; lint-all is single-threaded here.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.PrintQueryRuleTimes (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: System.Generics.Collections.TArray.Sort/2, System.Generics.Collections.TDictionary.GetEnumerator, System.Generics.Collections.TDictionary.TPairEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TPairEnumerator.MoveNext, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.CompareText/2</para>
/// <para>Pure</para>
/// <seealso cref="System.Generics.Collections.TArray.Sort"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetEnumerator"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TPairEnumerator.GetCurrent"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TPairEnumerator.MoveNext"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function QueryRuleTimings: TArray<TQueryRuleTiming>;


type

  /// <summary>Makes an oracle the .scm rules of the current thread consult until it is freed.</summary>
  /// <remarks>
  /// Linter.LintFile runs the rules without a store, so the verbs that own one wrap the
  /// call in a scope instead of widening that signature. Scopes nest (the previous one is
  /// restored). Create and Free on the SAME thread; an explicit AOracle on TQueryRule.Run wins.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.Lint.Linter.EmitFieldByNameLoopFinding (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.Lint.QueryRules.TQueryBatch.Run (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.QueryRules.TQueryRule.Run (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.Lint.Linter, [drag-lint]DRagLint.Lint.QueryRules, [drag-lint]DRagLint.LSP.Completion</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TQueryTypeOracleScope = class
    strict private
      FOracle  : ITypeOracle;
      FPrevious: TQueryTypeOracleScope;
    public
      /// <param name="AOracle">May be nil: the scope then answers "no oracle" to the rules.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
      /// <para>constructor</para>
      /// <para>Writes: FOracle, FPrevious</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryTypeOracleScope.Current"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryTypeOracleScope.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const AOracle: ITypeOracle);
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Reads: FPrevious</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryTypeOracleScope.Create"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryTypeOracleScope.Current"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <summary>The oracle of the innermost live scope on this thread.</summary>
      /// <returns>nil when no scope is live.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Lint.Linter.EmitFieldByNameLoopFinding (DRagLint.Lint.Linter.pas), DRagLint.Lint.QueryRules.TQueryBatch.Run (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.QueryRules.TQueryRule.Run (DRagLint.Lint.QueryRules.pas)</para>
      /// <para>Returns: if GOracleScope = nil then nil</para>
      /// <para>Effect-free (proven)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryTypeOracleScope.Create"/>
      /// <seealso cref="DRagLint.Lint.QueryRules.TQueryTypeOracleScope.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Current: ITypeOracle; static;
  end;

/// <summary>An oracle over the project index for ONE file.</summary>
/// <param name="AStore">The project index; nil or a store that is not SQLite answers nil.</param>
/// <param name="AFileId">The file's id in AStore; 0 answers nil.</param>
/// <param name="ALibStore">The platform library index, or nil. Without it ClassDescends cannot
/// follow an ancestor outside the project and answers False.</param>
/// <returns>An oracle, or nil when there is nothing to ask.</returns>
/// <remarks>
/// Reads the file's ref_types rows once, on the first question. No ref_types table
/// (an index older than 1.44) = TypeAt answers False for ever.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.QueryOracleForFile (DRagLint.CLI.LintRun.pas) ?, DRagLint.Diagnostics.ExprChecks.TExprChecker.Check.CheckDoubleLookup (DRagLint.Diagnostics.ExprChecks.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas)</para>
/// <para>Calls: DRagLint.Lint.QueryRules.TStoreTypeOracle.Create</para>
/// <para>Returns: TStoreTypeOracle.Create(AStore, AFileId, ALibStore, nil)</para>
/// <para>Overload 1 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Lint.QueryRules.TStoreTypeOracle.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CreateStoreTypeOracle(const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore = nil): ITypeOracle; overload;
/// <summary>CreateStoreTypeOracle with a library opened only if a rule asks about an ancestry.</summary>
/// <param name="AStore">See the other overload.</param>
/// <param name="AFileId">See the other overload.</param>
/// <param name="ALibOpener">Called at most once, on the first ClassDescends; may return nil.</param>
/// <returns>An oracle, or nil when there is nothing to ask.</returns>
/// <remarks>
/// For `lint &lt;file&gt;`, whose .scm pass runs before the library store is open: most files
/// never ask, and resolving the library costs a manifest load.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.Lint.QueryRules.TStoreTypeOracle.Create</para>
/// <para>Returns: TStoreTypeOracle.Create(AStore, AFileId, nil, ALibOpener)</para>
/// <para>Overload 2 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Lint.QueryRules.TStoreTypeOracle.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CreateStoreTypeOracle(const AStore: ISymbolStore; AFileId: Int64; const ALibOpener: TFunc<ISymbolStore>): ITypeOracle; overload;
/// <summary>Whether the index PROVES a rule's receiver is some other class (1.45 lane lj, row 10).</summary>
/// <param name="AOracle">May be nil: nothing is proven.</param>
/// <param name="ARecv">The receiver expression: an identifier, or a dotted name (its last identifier is asked).</param>
/// <param name="ASource">The file's bytes the node belongs to.</param>
/// <param name="ARoots">Leaf names the rule is about (TDataSet, TDictionary, ...); a receiver that is one of them or descends from one is kept.</param>
/// <returns>True only when ref_types gives a leaf type whose whole ancestry is known (it reaches TObject)
/// and neither it nor an ancestor is in ARoots. No table, no row, an interface or a half-known ancestry = False.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.ExprChecks.TExprChecker.Check.CheckDoubleLookup (DRagLint.Diagnostics.ExprChecks.pas), DRagLint.Lint.Linter.EmitFieldByNameLoopFinding (DRagLint.Lint.Linter.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Encoding.Utf8ByteColToCharCol, DRagLint.Lint.QueryRules.ITypeOracle.ClassDescends, DRagLint.Lint.QueryRules.ITypeOracle.TypeAt, DRagLint.Lint.QueryRules.NodeText, Integer, Pos, System.SysUtils.SameText/2, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte, TreeSitter.TTSNodeHelper.StartPoint</para>
/// <para>Returns: False; AOracle.ClassDescends(Leaf, 'TObject')</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 19 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Encoding.Utf8ByteColToCharCol"/>
/// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.ClassDescends"/>
/// <seealso cref="DRagLint.Lint.QueryRules.ITypeOracle.TypeAt"/>
/// <seealso cref="DRagLint.Lint.QueryRules.NodeText"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReceiverProvenOtherClass(const AOracle: ITypeOracle; const ARecv: TTSNode; const ASource: TBytes; const ARoots: array of string): Boolean;
/// <summary>The declared type of AName as seen from byte offset AByte of a
/// parsed file -- the same scope walk #declared-type? makes.</summary>
/// <param name="ARoot">Root node of the file's tree.</param>
/// <param name="ASource">The bytes the tree was parsed from.</param>
/// <param name="AByte">A byte offset inside the routine that uses AName.</param>
/// <param name="AName">The identifier to resolve; case-insensitive.</param>
/// <param name="AType">Out: the declared type text, whitespace removed.</param>
/// <returns>True when a same-routine local, parameter, inline var or unit-level
/// var declares AName with an explicit type; False for a field, a with-member,
/// an untyped inline var or anything else the source does not show.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall.DeclaredHere (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Fix.V167.RCF1.ReceiverIsVariable (DRagLint.Fix.V167.RCF1.pas), DRagLint.Lint.Autofix.DeclTypeOf (DRagLint.Lint.Autofix.pas), DRagLint.V151.MEM.Support.TMemRun.DeclTypeOf (DRagLint.V151.MEM.Support.pas)</para>
/// <para>Calls: DRagLint.Lint.QueryRules.NamedChildrenOf, DRagLint.Lint.QueryRules.TDeclScopeCache.Create, DRagLint.Lint.QueryRules.TDeclScopeCache.Find, TreeSitter.TTSNodeHelper.EndByte, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.Parent, TreeSitter.TTSNodeHelper.StartByte</para>
/// <para>Returns: False</para>
/// <para>Mutates: AType (out)</para>
/// <seealso cref="DRagLint.Lint.QueryRules.NamedChildrenOf"/>
/// <seealso cref="DRagLint.Lint.QueryRules.TDeclScopeCache.Create"/>
/// <seealso cref="DRagLint.Lint.QueryRules.TDeclScopeCache.Find"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DeclaredTypeAt(const ARoot: TTSNode; const ASource: TBytes; AByte: UInt32;
  const AName: string; out AType: string): Boolean;

/// <summary>2.7 CLAIMS27-B: does the routine around AByte declare AName itself -- an inline var above the use, a local variable or a
/// parameter, also of the routine it is nested in?</summary>
/// <param name="ARoot">The file's root node.</param>
/// <param name="ASource">The parsed bytes.</param>
/// <param name="AByte">The use site's byte offset.</param>
/// <param name="AName">The name, any case.</param>
/// <param name="AType">The declared type's text without blanks; '' when it has none (an untyped inline var) or on False.</param>
/// <returns>False for a unit variable, a field and every other name the routine does not declare; unlike DeclaredTypeAt, True for an
/// untyped inline var.</returns>
/// <remarks>Does not look at with statements: a member of the with object may hide the local.</remarks>
function DeclaredInRoutine(const ARoot: TTSNode; const ASource: TBytes; AByte: UInt32;
  const AName: string; out AType: string): Boolean;

implementation

uses
  DRagLint.Core.NameRegEx,
  DRagLint.Lint.InReach,
  FireDAC.Comp.Client    { TFDQuery -- the store oracle reads ref_types }
  , DRagLint.Core.Encoding { 1.52 EXTGAPS2: Utf8ByteColToCharCol -- the oracle is keyed by index CHARACTER columns }
  , DRagLint.Storage.SQLite { TSQLiteSymbolStore -- the connection behind ISymbolStore }
  , DRagLint.Diagnostics.ParseCache { TAstParseCache -- the source the class reader looks at }
  , DRagLint.Lint.RefTypeRules { TExprTypeReader -- ancestry for the class oracle }
  , DRagLint.Lint.QueryShapes { the structural questions behind EvalShape }
  , DRagLint.Analysis.UnitNames { reads-storage? }
  , DRagLint.Core.PascalText { SamePascalText -- #eq? / #any-of? compare names as the compiler does, without case }
  , System.Diagnostics       { TStopwatch -- the per-rule .scm timing below }
  , System.SyncObjs         { TInterlocked }
  , System.Threading        { TParallel.For -- the loader compiles the .scm queries in parallel }
  , System.StrUtils        { IndexText -- capture-name lookup for sidecar fixes }
  , DRagLint.Lint.RuleCatalog { RegisterSidecarFixRule -- a rule with a "fix" key is fixable }
  , DRagLint.Lint.TargetCompiler { per-entry needs_compiler gate in AttachFix }
  , DRagLint.Lint.RetiredRules { NoteRetiredRuleFiles: shipped rule files an older zip left behind }
  , System.Generics.Defaults { TComparer -- sorting that table by cost }
  , System.Math            { Min }
  , System.RegularExpressionsCore { ERegularExpressionError -- a bad rule regex }
  ;

{ Armed once, from DRAGLINT_PROFILE, so the unarmed path costs one Boolean test
  per rule per file rather than an environment read. }
var
  GRuleProfileArmed: Boolean;
  GRuleProfileRead : Boolean;
  GRuleTicks       : TDictionary<string, Int64>;
  GRuleCalls       : TDictionary<string, Int64>;

function RuleProfileArmed: Boolean;
begin
  if not GRuleProfileRead then
  begin
    GRuleProfileArmed:= GetEnvironmentVariable('DRAGLINT_PROFILE') <> '';
    GRuleProfileRead := True;
    if GRuleProfileArmed then
    begin
      GRuleTicks:= TDictionary<string, Int64>.Create;
      GRuleCalls:= TDictionary<string, Int64>.Create;
    end;
  end;
  Result:= GRuleProfileArmed;
end;

procedure NoteRuleTicks(const ARuleId: string; ATicks: Int64);
var
  Prior: Int64;
begin
  if GRuleTicks = nil then Exit;
  if not GRuleTicks.TryGetValue(ARuleId, Prior) then Prior:= 0;
  GRuleTicks.AddOrSetValue(ARuleId, Prior + ATicks);
  if not GRuleCalls.TryGetValue(ARuleId, Prior) then Prior:= 0;
  GRuleCalls.AddOrSetValue(ARuleId, Prior + 1);
end;

function QueryRuleTimings: TArray<TQueryRuleTiming>;
var
  Pair: TPair<string, Int64>;
  T   : TQueryRuleTiming    ;
  N   : Int64               ;
begin
  SetLength(Result, 0);
  if GRuleTicks = nil then Exit;
  for Pair in GRuleTicks do
  begin
    T.RuleId := Pair.Key;
    T.Seconds:= Pair.Value / TStopwatch.Frequency;
    if not GRuleCalls.TryGetValue(Pair.Key, N) then N:= 0;
    T.Calls  := N;
    Result:= Result + [T];
  end;
  { Most expensive first -- the whole point is to name the top few. }
  TArray.Sort<TQueryRuleTiming>(Result, TComparer<TQueryRuleTiming>.Construct(
    function(const L, R: TQueryRuleTiming): Integer
    begin
      if L.Seconds > R.Seconds then Result:= -1
      else if L.Seconds < R.Seconds then Result:= 1
      else Result:= CompareText(L.RuleId, R.RuleId);
    end));
end;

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

{ TQueryRule }

function TQueryRule.InExcludedAncestor(const ANode: TTSNode): Boolean;
var
  Cur: TTSNode;
  Ex : string ;
begin
  Result:= False;
  if Length(FExcludeAncestors) = 0 then Exit;
  Cur:= if ANode.IsError then ANode.Parent else ANode; { parser-error: an error is no part of itself }
  while not Cur.IsNull do
  begin
    for Ex in FExcludeAncestors do
      if SameText(Cur.NodeType, Ex) then Exit(True);
    Cur:= Cur.Parent;
  end;
end;

class function TQueryRule.HasReadOnlyFacade(const ANode: TTSNode; const ASource: TBytes): Boolean;
var
  Cls    : TTSNode;
  FldName: string ;
  ClsText: string ;
  M      : TMatch ;
begin
  Result:= False;
  Cls:= ANode.Parent;
  while (not Cls.IsNull) and (Cls.NodeType <> 'declClass') do Cls:= Cls.Parent;
  if Cls.IsNull then Exit;
  if (Integer(ANode.EndByte) > Length(ASource)) or (Integer(Cls.EndByte) > Length(ASource)) then Exit;
  FldName:= Trim(TEncoding.UTF8.GetString(ASource, Integer(ANode.StartByte), Integer(ANode.EndByte - ANode.StartByte)));
  if FldName = '' then Exit;
  ClsText:= TEncoding.UTF8.GetString(ASource, Integer(Cls.StartByte), Integer(Cls.EndByte - Cls.StartByte));
  M:= TRegEx.Match(ClsText, '\bproperty\b[^;]*?\bread\s+' + TRegEx.Escape(FldName) + '\b[^;]*;', [roIgnoreCase]);
  while M.Success do
  begin
    if not TRegEx.IsMatch(M.Value, '\bwrite\b', [roIgnoreCase]) then Exit(True);
    M:= M.NextMatch;
  end;
end;

function TQueryRule.HasRequiredAncestor(const ANode: TTSNode): Boolean;
var
  Cur: TTSNode;
  Rq : string ;
begin
  { No requirement declared -> every match qualifies. This is the path every
    pre-existing rule takes, so the feature cannot change their behaviour. }
  if Length(FRequireAncestors) = 0 then Exit(True);
  Result:= False;
  Cur:= ANode;
  while not Cur.IsNull do
  begin
    for Rq in FRequireAncestors do
      if SameText(Cur.NodeType, Rq) then Exit(True);
    Cur:= Cur.Parent;
  end;
end;

{ AST SHAPE, DUMPED NOT GUESSED (tools\dumpnode, 2026-09-03):

    exprCall  ChildCount=4 NamedChildCount=2
      child[0] identifier  named=True   EncodeDate
      child[1] (           named=False
      child[2] exprArgs    named=True   2026, 8, 11
      child[3] )           named=False

  So the argument list is an `exprArgs` whose parent is the `exprCall`, and the
  callee is that call's FIRST NAMED child. This repo's own comments have named
  grammar nodes wrongly five times, which is why it was dumped.

  The climb STOPS at the first exprArgs. `EncodeDate(2026, 8, Foo(5000))` dumps
  as two nested exprCalls, and 5000's nearest exprArgs belongs to Foo -- so it
  is judged against Foo and still fires. Walking all the way to the root would
  exempt it, which would be a silent false negative inside the very shape this
  exemption is narrowest about. }
function TQueryRule.IsArgumentOfExcludedCallee(const ANode: TTSNode; const ASource: TBytes): Boolean;
var
  Cur   : TTSNode;
  Call  : TTSNode;
  Callee: string ;
  Ex    : string ;
begin
  Result:= False;
  { Not declared -> never runs. Every pre-existing rule takes this path. }
  if Length(FExcludeArgOf) = 0 then Exit;
  Cur:= ANode;
  while not Cur.IsNull do
  begin
    if SameText(Cur.NodeType, 'exprArgs') then
    begin
      Call:= Cur.Parent;
      if Call.IsNull or (not SameText(Call.NodeType, 'exprCall')) then Exit;
      if Call.NamedChildCount = 0 then Exit;
      Callee:= Trim(NodeText(Call.NamedChild(0), ASource));
      for Ex in FExcludeArgOf do
        if SameText(Callee, Ex) then Exit(True);
      Exit; { nearest argument list decides -- see the header }
    end;
    Cur:= Cur.Parent;
  end;
end;

{ N-14. See FExcludePrecededBy. The window is the enclosing routine (defProc)
  up to the picked node, or the file start when the match is outside a routine.
  Each brace-wrapped capture name becomes the regex-escaped text of capture @name, so the pattern can
  insist on the SAME array the match named. }
function TQueryRule.IsPrecededByExcludedText(const APicked: TTSNode; const ACaptures: TTSQueryCaptureArray; const ASource: TBytes): Boolean;
var
  Cur     : TTSNode;
  StartB  : Integer;
  Window  : string ;
  Pat     : string ;
  Expanded: string ;
  Cap     : TTSQueryCapture;
  CapName : string ;
  Bound   : Boolean;
  TailWindow : string ;
  TailB      : Integer;
  EndAnchored: Boolean;
const
  CEndAnchoredTailBytes = 512;
  CUtf8ContMask         = $C0; // a UTF-8 continuation byte is 10xxxxxx: never start the tail mid-character
  CUtf8ContBits         = $80;
begin
  Result:= False;
  if Length(FExcludePrecededBy) = 0 then Exit;
  StartB:= 0;
  Cur:= APicked.Parent;
  while not Cur.IsNull do
  begin
    if Cur.NodeType = 'defProc' then
    begin
      StartB:= Integer(Cur.StartByte);
      Break;
    end;
    Cur:= Cur.Parent;
  end;
  { A node at byte 0 has an empty window: a pattern that tests "nothing but blanks before the node" (a file-top match) must still run. }
  if (Integer(APicked.StartByte) <= StartB) and (StartB > 0) then Exit;
  Window:= '';
  TailWindow:= '';
  for Pat in FExcludePrecededBy do
  begin
    { An END-anchored pattern (`...$`) describes the text right before the node, so it
      reads only the last CEndAnchoredTailBytes of the window. Decoding and scanning the
      whole routine once per match was quadratic for a rule that fires on every literal
      (large-magic-number's dispid exclusion: 10000-line open 16 s -> 74 s, v1511 BATFIX). }
    EndAnchored:= Pat.EndsWith('$') and not Pat.EndsWith('\$');
    if EndAnchored and (TailWindow = '') then
    begin
      TailB:= Integer(APicked.StartByte) - CEndAnchoredTailBytes;
      if TailB < StartB then TailB:= StartB;
      while (TailB < Integer(APicked.StartByte)) and ((ASource[TailB] and CUtf8ContMask) = CUtf8ContBits) do Inc(TailB);
      TailWindow:= TEncoding.UTF8.GetString(ASource, TailB, Integer(APicked.StartByte) - TailB);
    end
    else if not EndAnchored and (Window = '') then
      Window:= TEncoding.UTF8.GetString(ASource, StartB, Integer(APicked.StartByte) - StartB);
    Expanded:= Pat;
    for Cap in ACaptures do
    begin
      CapName:= FQuery.CaptureNameForID(Cap.index);
      Expanded:= StringReplace(Expanded, '{' + CapName + '}', TRegEx.Escape(Trim(NodeText(Cap.node, ASource))), [rfReplaceAll, rfIgnoreCase]);
    end;
    Bound:= not TRegEx.IsMatch(Expanded, '\{[A-Za-z0-9_]+\}');
    if Bound and TRegEx.IsMatch(if EndAnchored then TailWindow else Window, Expanded, [roIgnoreCase]) then Exit(True);
  end;
end;

{ 2.5 MARKERUNUSEDFP25: ATail (the rest of a line after a node) without its line comment when that comment is a
  review marker -- `// dl:ok ...` or `// drag-lint:ignore ...` (the two tags of DRagLint.Lint.ReviewMarker) -- so
  the marker never counts as an explaining comment. A line comment runs to the line end, so the cut takes the
  marker's reason too. Text before the marker (a `// why` or a brace comment) is kept: that line stays explained
  with or without the marker. }
function WithoutMarkerComment(const ATail: string): string;
const
  MARKER_COMMENT = '//[/\s]*(?:dl:ok|drag-lint:ignore).*$';
begin
  Result:= TRegEx.Replace(ATail, MARKER_COMMENT, '', [roIgnoreCase]);
end;

{ 2.4.0 FPFIX24-8. See FExcludeFollowedBy. }
function TQueryRule.IsFollowedByExcludedText(const APicked: TTSNode; const ASource: TBytes): Boolean;
var
  StartB: Integer;
  EndB  : Integer;
  Tail  : string ;
  Pat   : string ;
begin
  Result:= False;
  if Length(FExcludeFollowedBy) = 0 then Exit;
  StartB:= Integer(APicked.EndByte);
  EndB:= StartB;  // dl:ok index-possibly-out-of-range@b01b -- REVIEWED 2026-12-22 FPFIX24-8: the loop condition tests EndB < Length(ASource) before ASource[EndB] (short-circuit and), and StartB is a node end byte inside ASource
  while (EndB < Length(ASource)) and (ASource[EndB] <> 10) and (ASource[EndB] <> 13) do Inc(EndB);
  if EndB = StartB then Exit;
  Tail:= WithoutMarkerComment(TEncoding.UTF8.GetString(ASource, StartB, EndB - StartB));
  for Pat in FExcludeFollowedBy do
    if TRegEx.IsMatch(Tail, Pat, [roIgnoreCase]) then Exit(True);
end;

{ 2.4.0 FPFIX24-8. See FExcludeFileMatches. }
function TQueryRule.IsExcludedFile(const AFilePath: string): Boolean;
var
  Base: string;
  Pat : string;
begin
  Result:= False;
  if Length(FExcludeFileMatches) = 0 then Exit;
  Base:= ExtractFileName(AFilePath);
  for Pat in FExcludeFileMatches do
    if TRegEx.IsMatch(Base, Pat, [roIgnoreCase]) then Exit(True);
end;

{ The literal a query's text must contain for it to be able to match -- see
  TQueryRule.RequiredText for why this exists and why it is this strict.

  PROVEN, NOT GUESSED. Returns a literal ONLY for the exact shape

      (#match? @cap "(?i)^word$")

  appearing EXACTLY ONCE in the .scm, where word is [A-Za-z0-9_]+. Anything else
  -- a second #match?, a #not-match?, alternation, character classes, an unanchored
  pattern -- returns '' and the rule runs unfiltered. Getting this wrong silences a
  rule, which is far worse than a slow rule, so the bar is deliberately high and
  the failure direction is "run it anyway".

  Comment lines (';' to end of line) are ignored: a rule's header prose routinely
  mentions the API name and must not be mistaken for a predicate. }
function ExtractRequiredLiteral(const AQuerySource: string): string;
var
  Code: TStringBuilder;
  Line: string        ;
  P    : Integer      ;
  M    : TMatchCollection;
begin
  Result:= '';
  { Strip ';' comments first. }
  Code:= TStringBuilder.Create;
  try
    for Line in AQuerySource.Split([sLineBreak, #10]) do
    begin
      P:= Pos(';', Line);
      if P > 0 then Code.AppendLine(Copy(Line, 1, P - 1))
               else Code.AppendLine(Line);
    end;
    { Every #match?-family predicate, so a second one (or a #not-match?) is seen
      and disqualifies the rule rather than being skipped over. }
    M:= TRegEx.Matches(Code.ToString, '#(?:not-)?match\?\s+@\S+\s+"([^"]*)"');
    if M.Count <> 1 then Exit;
    var Pat: string:= M.Item[0].Groups[1].Value;
    { Exactly the anchored case-insensitive word form, nothing else. }
    var W: TMatch:= TRegEx.Match(Pat, '^\(\?i\)\^([A-Za-z0-9_]+)\$$');
    if not W.Success then Exit;
    { And it must be a #match?, not a #not-match? -- absence of the literal makes
      a NEGATED predicate TRUE, so the file would still need visiting. }
    if Code.ToString.Contains('#not-match?') then Exit;
    Result:= LowerCase(W.Groups[1].Value);
  finally
    Code.Free;
  end;
end;

{ TSourceTextIndex }

const
  TEXT_GRAM_LEN  = 3;        { the sequence length the bitmap is keyed on, and the shortest usable literal }
  TEXT_GRAM_BITS = 1 shl 18; { 32 KB per file: a 2 MB unit holds a few ten thousand distinct sequences }
  BITS_PER_WORD  = 64;
  GRAM_HASH      = 2_654_435_761; { Knuth's multiplicative constant }
  GRAM_SHIFT     = 14;
  ASCII_LOWER_BIT = $20;
  BYTE_BITS      = 8;  { the second and third byte of a gram sit above the first }
  ASCII_MAX      = $7F;

{ The bitmap slot of three text bytes. }
function GramSlot(A, B, C: Byte): Cardinal; inline;
begin
  { 64-bit product, so no overflow check can fire; the modulus keeps 18 well-mixed bits }
  Result:= Cardinal((UInt64(Cardinal(A) or (Cardinal(B) shl BYTE_BITS) or (Cardinal(C) shl (2 * BYTE_BITS))) * GRAM_HASH shr GRAM_SHIFT) mod TEXT_GRAM_BITS);
end;

constructor TSourceTextIndex.Create(const ASource: TBytes);
begin
  inherited Create;
  SetLength(FText, Length(ASource));
  SetLength(FGrams, TEXT_GRAM_BITS div BITS_PER_WORD);
  var Lowered: PByte:= PByte(PAnsiChar(FText)); { through a pointer: FText[I]:= checks uniqueness per byte }
  var B1: Byte:= 0;
  var B2: Byte:= 0;
  for var I: Integer:= 0 to High(ASource) do
  begin
    var B: Byte:= ASource[I];
    if B in [Ord('A')..Ord('Z')] then B:= B or ASCII_LOWER_BIT;
    Lowered^:= B;
    Inc(Lowered);
    var Slot: Cardinal:= GramSlot(B1, B2, B); { the first two windows hold zero bytes and only set a spare bit }
    B1:= B2;
    B2:= B;
    FGrams[Slot div BITS_PER_WORD]:= FGrams[Slot div BITS_PER_WORD] or (UInt64(1) shl (Slot mod BITS_PER_WORD));
  end;
end;

function TSourceTextIndex.Contains(const ALiteral: string): Boolean;
begin
  for var I: Integer:= TEXT_GRAM_LEN to Length(ALiteral) do
  begin
    var Slot: Cardinal:= GramSlot(Ord(ALiteral[I - 2]), Ord(ALiteral[I - 1]), Ord(ALiteral[I]));
    if FGrams[Slot div BITS_PER_WORD] and (UInt64(1) shl (Slot mod BITS_PER_WORD)) = 0 then Exit(False);
  end;
  { ALiteral is ASCII (PatternNeeds keeps no other), so the narrowing loses nothing; RawByteString has no Contains }
  Result:= Pos(RawByteString(ALiteral), FText) > 0;  // dl:ok lossy-cast@208b, pos-for-contains@208b -- REVIEWED 2026-12-20 v200 LINTSPEED: ASCII-only literal; byte search over the lowered file bytes
end;

{ 2.0 LINTSPEED: reads a predicate regex just far enough to say which literals a matching text must hold.
  Same bar as ExtractRequiredLiteral: PROVEN, NOT GUESSED. Anything it does not know (a look-around, a
  back-reference, an inline flag group, a counted quantifier on an unknown shape, a non-ASCII character) sets
  Failed and the regex then yields no requirement, so the rule runs as before. }
type
  TRegexNeedReader = record
  strict private
    FPat: string ;
    FPos: Integer;
    function AtEnd: Boolean;
    { Steps over a quantifier; True when it allows ZERO occurrences of the atom before it. }
    function SkipQuantifier(out AHad: Boolean): Boolean;
    procedure SkipClass;
    function ReadSequence: TArray<string>;
    function ReadAlternation: TArray<string>;
  public
    Failed: Boolean;
    function Read(const APattern: string): TArray<string>;
  end;

function TRegexNeedReader.AtEnd: Boolean;
begin
  Result:= FPos > Length(FPat);
end;

function TRegexNeedReader.SkipQuantifier(out AHad: Boolean): Boolean;
begin
  Result:= False;
  AHad:= False;
  if AtEnd or not CharInSet(FPat[FPos], ['*', '+', '?', '{']) then Exit;
  AHad:= True;
  Result:= FPat[FPos] <> '+'; { a counted quantifier is read as "may be absent": the weaker claim }
  if FPat[FPos] = '{' then
  begin
    while not AtEnd and (FPat[FPos] <> '}') do Inc(FPos);
    if AtEnd then Failed:= True;
  end;
  Inc(FPos);
  if not AtEnd and CharInSet(FPat[FPos], ['?', '+']) then Inc(FPos); { lazy / possessive }
end;

{ FPos is on the opening bracket; leaves it behind the closing one. }
procedure TRegexNeedReader.SkipClass;
begin
  Inc(FPos);
  if not AtEnd and (FPat[FPos] = '^') then Inc(FPos);
  if not AtEnd and (FPat[FPos] = ']') then Inc(FPos); { a leading ] is a member }
  while not AtEnd and (FPat[FPos] <> ']') do
  begin
    if FPat[FPos] = '[' then Failed:= True; { [:alpha:] and friends: not read }
    if FPat[FPos] = '\' then Inc(FPos);
    Inc(FPos);
  end;
  if AtEnd then Failed:= True;
  Inc(FPos);
end;

{ One branch: the longest literal run, or the literal set of a mandatory group, that every match of the branch
  holds. nil = none. }
function TRegexNeedReader.ReadSequence: TArray<string>;
var
  Best   : TArray<string>;
  BestLen: Integer       ;
  Lit    : string        ; { the run being collected }

  procedure Offer(const ASet: TArray<string>);
  begin
    if Length(ASet) = 0 then Exit;
    var Shortest: Integer:= MaxInt;
    for var S: string in ASet do Shortest:= Min(Shortest, Length(S));
    if (Shortest < TEXT_GRAM_LEN) or (Shortest <= BestLen) then Exit;
    Best:= ASet;
    BestLen:= Shortest;
  end;

  procedure EndRun;
  begin
    Offer([Lit]);
    Lit:= '';
  end;

  procedure TakeLiteral(C: Char);
  begin
    if Ord(C) > ASCII_MAX then Failed:= True;
    Inc(FPos);
    var Had: Boolean;
    var Optional: Boolean:= SkipQuantifier(Had);
    if not Optional then Lit:= Lit + LowerCase(C);
    if Had then EndRun; { what follows need not touch the run }
  end;

begin
  Best:= nil;
  BestLen:= 0;
  Lit:= '';
  while not (Failed or AtEnd) and not CharInSet(FPat[FPos], ['|', ')']) do  // dl:ok loop-control-flag@774f -- REVIEWED 2026-12-20 v200 LINTSPEED: Failed is set three levels down (nested readers); the loop must stop wherever it was set
  begin
    var Had: Boolean;
    case FPat[FPos] of
      '(':
        begin
          EndRun;
          Inc(FPos);
          if not AtEnd and (FPat[FPos] = '?') then
          begin
            if Copy(FPat, FPos, 2) <> '?:' then Failed:= True;
            Inc(FPos, 2);
          end;
          var Group: TArray<string>:= ReadAlternation;
          if AtEnd or (FPat[FPos] <> ')') then Failed:= True;
          Inc(FPos);
          if not SkipQuantifier(Had) then Offer(Group);
        end;
      '[':
        begin
          EndRun;
          SkipClass;
          SkipQuantifier(Had);
        end;
      '.', '^', '$':
        begin
          EndRun;
          Inc(FPos);
          SkipQuantifier(Had);
        end;
      '*', '+', '?', '{': Failed:= True;
      '\':
        begin
          Inc(FPos);
          if AtEnd then Failed:= True
          else if CharInSet(FPat[FPos], ['d', 'D', 's', 'S', 'w', 'W', 'b', 'B', 'r', 'n', 't']) then
          begin
            EndRun;
            Inc(FPos);
            SkipQuantifier(Had);
          end
          else if CharInSet(FPat[FPos], ['A'..'Z', 'a'..'z', '0'..'9']) then Failed:= True
          else TakeLiteral(FPat[FPos]);
        end;
    else
      TakeLiteral(FPat[FPos]);
    end;
  end;
  EndRun;
  Result:= Best;
end;

{ Every branch must need something, else the alternation needs nothing. }
function TRegexNeedReader.ReadAlternation: TArray<string>;
begin
  Result:= ReadSequence;
  var Open: Boolean:= Length(Result) = 0;
  while not (Failed or AtEnd) and (FPat[FPos] = '|') do
  begin
    Inc(FPos);
    var Branch: TArray<string>:= ReadSequence;
    Open:= Open or (Length(Branch) = 0);
    Result:= Result + Branch;
  end;
  if Open then Result:= nil;
end;

function TRegexNeedReader.Read(const APattern: string): TArray<string>;
const
  CASELESS_PREFIX = '(?i)';
begin
  FPat:= APattern;
  FPos:= 1;
  Failed:= False;
  if StartsStr(CASELESS_PREFIX, FPat) then FPos:= Length(CASELESS_PREFIX) + 1;
  Result:= ReadAlternation;
  if Failed or not AtEnd then Result:= nil;
end;

function RegexNeedsOneOf(const APattern: string): TArray<string>;
var
  Reader: TRegexNeedReader;
begin
  Result:= Reader.Read(APattern);
end;

const
  VALUES_FROM = 2; { a predicate: op, capture, then the value(s) }

{ Adds to ANeeds the literal set one predicate proves, if any. AArgs = op, then its arguments, '' for a capture;
  AUnread: a capture stands among the values, or a literal in the place of the capture. }
procedure AddPredicateNeeds(const AArgs: TArray<string>; AUnread: Boolean; var ANeeds: TPatternNeeds);

  procedure Take(const ASet: TArray<string>; var AInto: TPatternNeeds);
  begin
    if Length(ASet) = 0 then Exit;
    for var S: string in ASet do
    begin
      if Length(S) < TEXT_GRAM_LEN then Exit;
      for var C: Char in S do
        if Ord(C) > ASCII_MAX then Exit;
    end;
    AInto:= AInto + [ASet];
  end;

begin
  if (Length(AArgs) <= VALUES_FROM) or AUnread or (AArgs[1] <> '') then Exit;
  var IsOne: Boolean:= Length(AArgs) = VALUES_FROM + 1;
  if AArgs[0] = 'match?' then
  begin
    if IsOne then Take(RegexNeedsOneOf(AArgs[VALUES_FROM]), ANeeds);
  end
  else if (AArgs[0] = 'any-of?') or ((AArgs[0] = 'eq?') and IsOne) then
  begin
    var Values: TArray<string>:= Copy(AArgs, VALUES_FROM);
    for var I: Integer:= 0 to High(Values) do Values[I]:= LowerCase(Values[I]);
    Take(Values, ANeeds);
  end;
end;

{ What pattern APattern of AQuery needs from the file text: one literal set per positive #match? / #eq? /
  #any-of? predicate that proves one. A match needs EVERY predicate to pass, and a captured text is a slice
  of the file, so a file missing one whole set cannot hold a reportable match. }
function PatternNeeds(const AQuery: TTSQuery; APattern: UInt32): TPatternNeeds;
var
  Args : TArray<string>; { the current predicate: '' stands for a capture }
  AnyCapValue: Boolean;

  procedure ClosePredicate;
  begin
    AddPredicateNeeds(Args, AnyCapValue, Result);
    Args:= nil;
    AnyCapValue:= False;
  end;

begin
  Result:= nil;
  Args:= nil;
  AnyCapValue:= False;
  for var Step: TTSQueryPredicateStep in AQuery.PredicatesForPattern(APattern) do
    case Step.&type of
      TSQueryPredicateStepTypeDone: ClosePredicate;
      TSQueryPredicateStepTypeCapture:
        begin
          AnyCapValue:= AnyCapValue or (Length(Args) >= VALUES_FROM);
          Args:= Args + [''];
        end;
      TSQueryPredicateStepTypeString:
        begin
          var Value: string:= AQuery.StringValueForID(Step.value_id);
          { a literal in the CAPTURE position is no capture: keep the predicate unread }
          AnyCapValue:= AnyCapValue or (Length(Args) = 1);
          Args:= Args + [Value];
        end;
    end;
end;

{ Whether a file with this text can hold a match of a pattern with these needs. }
function NeedsMet(const ANeeds: TPatternNeeds; const AText: TSourceTextIndex): Boolean;
begin
  for var OneOf: TArray<string> in ANeeds do
  begin
    var Found: Boolean:= False;
    for var Literal: string in OneOf do
      if AText.Contains(Literal) then
      begin
        Found:= True;
        Break;
      end;
    if not Found then Exit(False);
  end;
  Result:= True;
end;

{ Parses a sidecar "fix" value (one object or an array of objects) into its
  entries, in order; malformed objects are dropped. Grammar: TSidecarFix. }
function ParseSidecarFix(const AValue: TJSONValue): TArray<TSidecarFix>;

  procedure AddOne(const AObj: TJSONObject);
  var
    Fx: TSidecarFix;
    V : TJSONValue ;
  begin
    Fx:= Default(TSidecarFix);
    V:= AObj.GetValue('when_capture');
    if V <> nil then Fx.WhenCapture:= Trim(V.Value);
    V:= AObj.GetValue('uses');
    if V <> nil then Fx.UsesUnit:= Trim(V.Value);
    V:= AObj.GetValue('risky');
    Fx.Risky:= (V <> nil) and SameText(V.Value, 'true');
    V:= AObj.GetValue('needs_compiler');
    if V <> nil then Fx.NeedsCompiler:= StrToIntDef(V.Value, 0);
    if AObj.GetValue('replace') <> nil then
    begin
      Fx.Kind    := lfkReplace;
      Fx.Template:= AObj.GetValue('replace').Value;
    end
    else if AObj.GetValue('delete') <> nil then
    begin
      V:= AObj.GetValue('delete');
      if SameText(V.Value, 'span') then Fx.Kind:= lfkDeleteSpan
      else if SameText(V.Value, 'statement') then Fx.Kind:= lfkDeleteStatement
      else Exit;   { unknown delete target: the entry is ignored }
    end
    else Exit;     { neither replace nor delete: ignored }
    Result:= Result + [Fx];
  end;

begin
  Result:= nil;
  if AValue is TJSONObject then AddOne(TJSONObject(AValue))
  else if AValue is TJSONArray then
    for var Item: TJSONValue in TJSONArray(AValue) do
      if Item is TJSONObject then AddOne(TJSONObject(Item));
end;

{ Expands a sidecar fix template: each brace-wrapped capture name becomes the RAW
  text of that capture (case-insensitive). False when a placeholder is left
  unbound -- the entry then does not apply, so a half-expanded template is never
  written. }
function ExpandFixTemplate(const ATemplate: string; const ANames, ATexts: TArray<string>; out AText: string): Boolean;
var
  i   : Integer       ;
  Ph  : TMatch        ;
  Last: Integer       ;
  SB  : TStringBuilder;
begin
  AText:= ATemplate;
  { Every placeholder must be bound BEFORE anything is substituted: a capture's
    own text may hold a brace comment such as (*x*) written with braces, which
    must neither count as unbound nor be expanded again. }
  for Ph in TRegEx.Matches(ATemplate, '\{([A-Za-z_][A-Za-z0-9_]*)\}') do
    if IndexText(Ph.Groups[1].Value, ANames) < 0 then Exit(False);
  { one pass over the template, so substituted text is never re-scanned }
  SB:= TStringBuilder.Create;
  try
    Last:= 1;
    for Ph in TRegEx.Matches(ATemplate, '\{([A-Za-z_][A-Za-z0-9_]*)\}') do
    begin
      SB.Append(Copy(ATemplate, Last, Ph.Index - Last));
      i:= IndexText(Ph.Groups[1].Value, ANames);
      SB.Append(if i <= High(ATexts) then ATexts[i] else Ph.Value);   { i >= 0: checked above }
      Last:= Ph.Index + Ph.Length;
    end;
    SB.Append(Copy(ATemplate, Last, MaxInt));
    AText:= SB.ToString;
  finally
    SB.Free;
  end;
  Result:= True;
end;

{ v165 LAZYQ: every predicate name EvalPredicate dispatches on. A name outside this list used to
  fall through to "unknown predicate: pass", so a typo (#mathc? for #match?) silently WIDENED its
  rule to every match of the pattern. Keep it in step with EvalPredicate: a predicate added there
  and missing here makes the rules that use it fail to load (loud), never the reverse (silent). }
const
  KNOWN_PREDICATES: array[0..47] of string = (
    'eq?', 'not-eq?', 'match?', 'not-match?', 'any-of?', 'not-any-of?', 'in?', 'not-in?',
    'parent?', 'not-parent?', 'reset-in-loop?', 'not-reset-in-loop?', 'declared-numeric?',
    'not-declared-numeric?', 'in-virtual-method?', 'not-in-virtual-method?', 'declared-type?',
    'not-declared-type?', 'oracle-via?', 'not-oracle-via?', 'not-metaclass-receiver?', 'enclosing-class-descends?',
    'not-enclosing-class-descends?', 'not-declared-var?', 'declared-var?', 'value-match?', 'declared-class-descends?', 'not-declared-class-descends?',
    'in-scope-text?', 'not-in-scope-text?', 'not-in-receiver-text?', 'not-self-named-case?', 'not-cursor-reset?', 'not-test-double?',
    'not-conditional-body?', 'not-normal-inherited?', 'not-fixed-length-loop?', 'not-test-tally?', 'not-console-program?',
    'not-dynamic-array?', 'not-in-closure?', 'not-own-field?', 'not-harmless?', 'not-enclosing-text?', 'runtime-length?', 'not-variant?', 'not-boolean?',
    'may-name-type?');

{ The first predicate name in AQuery that is not in KNOWN_PREDICATES, or '' when all are known.
  A predicate's name is the string step that opens it (after a Done step, or at the start). }
function UnknownPredicate(const AQuery: TTSQuery): string;
var
  Steps: TTSQueryPredicateStepArray;
  AtOp : Boolean;
  Op   : string ;
begin
  Result:= '';
  for var P: UInt32:= 1 to AQuery.PatternCount do
  begin
    Steps:= AQuery.PredicatesForPattern(P - 1);
    AtOp:= True;
    for var Step: TTSQueryPredicateStep in Steps do
      if Step.&type = TSQueryPredicateStepTypeDone then AtOp:= True
      else
      begin
        if AtOp and (Step.&type = TSQueryPredicateStepTypeString) then
        begin
          Op:= AQuery.StringValueForID(Step.value_id);
          if (IndexStr(Op, KNOWN_PREDICATES) < 0) and (Op <> PREDICATE_READS_STORAGE) then Exit(Op);
        end;
        AtOp:= False;
      end;
  end;
end;

{ --- 2.12: what a .scm text asks for, read without compiling it --- }

type
  { All of the sets must be met; one kind of a set is enough. }
  TKindNeeds = TArray<TArray<TSSymbol>>;

  TScmPattern = record
    Kinds: TKindNeeds   ;
    Needs: TPatternNeeds;
  end;

  { Reads the patterns of a .scm text the way ts_query_new does, for the kinds and literals each cannot do without. Gives up
    (Read = False) on everything it does not know: the caller then compiles the rule, which also reports the error. }
  TScmReader = record
  strict private
    FLanguage: PTSLanguage   ;
    FText    : string        ;
    FPos     : Integer       ;
    FFailed  : Boolean       ;
    FCaptures: TArray<string>;
    FNeeds   : TPatternNeeds ; { of the pattern being read }
    function Next: Char;
    procedure SkipBlanks;
    function ReadName: string;
    function ReadString: string;
    procedure ReadField;
    procedure ReadPredicate;
    function KindOf(const AName: string; ANamed: Boolean): TKindNeeds;
    function ReadChildren: TKindNeeds;
    function ReadAnyOf: TKindNeeds;
    function ReadInParentheses: TKindNeeds;
    function ReadNode: TKindNeeds;
  public
    function Read(ALanguage: PTSLanguage; const AText: string; out APatterns: TArray<TScmPattern>): Boolean;
  end;

{ The character at the read position, #0 behind the end. }
function TScmReader.Next: Char;
begin
  Result:= if FPos <= Length(FText) then FText[FPos] else #0;
end;

procedure TScmReader.SkipBlanks;
begin
  while True do
    case Next of
      ' ', #9, #10, #13: Inc(FPos);
      ';': while not CharInSet(Next, [#0, #10]) do Inc(FPos);
    else Exit;
    end;
end;

function TScmReader.ReadName: string;
begin
  var Start: Integer:= FPos;
  while IsNameChar(Next) or CharInSet(Next, ['-', '.']) do Inc(FPos);
  Result:= Copy(FText, Start, FPos - Start);
  if Result = '' then FFailed:= True;
end;

{ At the opening quote; the escapes of tree-sitter's string reader (see KEPT_ESCAPES). }
function TScmReader.ReadString: string;
begin
  Result:= '';
  var Buffer: TStringBuilder:= TStringBuilder.Create;
  try
    Inc(FPos);
    while not FFailed and (Next <> '"') do
    begin
      var Escaped: Boolean:= Next = '\';
      if Escaped then Inc(FPos);
      var C: Char:= Next;
      if Escaped then
        case C of
          'n': C:= #10;
          'r': C:= #13;
          't': C:= #9;
          '0': C:= #0;
        end;
      if C = #0 then FFailed:= True; { the end of the text, or a character no rule needs }
      Buffer.Append(C);
      Inc(FPos);
    end;
    Inc(FPos);
    Result:= Buffer.ToString;
  finally
    Buffer.Free;
  end;
end;

{ A field name the grammar must know. }
procedure TScmReader.ReadField;
begin
  if FLanguage^.FieldId[ReadName] = 0 then FFailed:= True;
end;

{ At the '#'. Its literals go to FNeeds. }
procedure TScmReader.ReadPredicate;
begin
  Inc(FPos);
  var Op: string:= ReadName;
  Op:= Op + Next; { a statement of its own: ReadName moves FPos }
  Inc(FPos);
  if (IndexStr(Op, KNOWN_PREDICATES) < 0) and (Op <> PREDICATE_READS_STORAGE) then FFailed:= True;
  var Args: TArray<string>:= [Op];
  var Unread: Boolean:= False;
  SkipBlanks;
  while not FFailed and (Next <> ')') do
  begin
    var Value: string:= '';
    if Next = '@' then
    begin
      Inc(FPos);
      if IndexStr(ReadName, FCaptures) < 0 then FFailed:= True;
      Unread:= Unread or (Length(Args) >= VALUES_FROM);
    end
    else
    begin
      Unread:= Unread or (Length(Args) = 1);
      Value:= if Next = '"' then ReadString else ReadName;
    end;
    Args:= Args + [Value];
    SkipBlanks;
  end;
  Inc(FPos);
  if not FFailed then AddPredicateNeeds(Args, Unread, FNeeds);
end;

{ The need for one node kind; none for a kind that stands for others (a supertype) and for ERROR. }
function TScmReader.KindOf(const AName: string; ANamed: Boolean): TKindNeeds;
begin
  Result:= nil;
  if FFailed or (AName = 'ERROR') then Exit;
  var Kind: TSSymbol:= FLanguage^.SymbolForName[AName, ANamed];
  if Kind = 0 then FFailed:= True
  else if FLanguage^.SymbolType[Kind] in [TSSymbolTypeRegular, TSSymbolTypeAnonymous] then Result:= [[Kind]];
end;

{ Everything up to the closing parenthesis, which is taken too. }
function TScmReader.ReadChildren: TKindNeeds;
begin
  Result:= nil;
  while not FFailed do
  begin
    SkipBlanks;
    case Next of
      ')':
        begin
          Inc(FPos);
          Exit;
        end;
      '.': Inc(FPos);
      '!': { this field is absent }
        begin
          Inc(FPos);
          ReadField;
        end;
    else Result:= Result + ReadNode;
    end;
  end;
end;

{ At the '['. One set: a kind each branch cannot do without; none when a branch has no such kind. }
function TScmReader.ReadAnyOf: TKindNeeds;
begin
  Inc(FPos);
  var OneOf: TArray<TSSymbol>:= nil;
  var Open: Boolean:= False;
  SkipBlanks;
  while not FFailed and (Next <> ']') do
  begin
    var Branch: TKindNeeds:= ReadNode;
    if Branch = nil then Open:= True else OneOf:= OneOf + Branch[0];
    SkipBlanks;
  end;
  Inc(FPos);
  Result:= if Open or (OneOf = nil) then nil else [OneOf];
end;

{ Behind the '(' of a node or a group. }
function TScmReader.ReadInParentheses: TKindNeeds;
begin
  Result:= nil;
  if not CharInSet(Next, ['(', '"', '[']) then
  begin
    var Name: string:= ReadName;
    if (Name = 'MISSING') or (Next = '/') then FFailed:= True;
    if Name <> '_' then Result:= KindOf(Name, True);
  end;
  Result:= Result + ReadChildren;
end;

{ One node, group, choice or predicate with what follows it: quantifier and captures. }
function TScmReader.ReadNode: TKindNeeds;
begin
  Result:= nil;
  SkipBlanks;
  case Next of
    '[': Result:= ReadAnyOf;
    '"': Result:= KindOf(ReadString, False);
    '(':
      begin
        Inc(FPos);
        SkipBlanks;
        if Next = '#' then
        begin
          ReadPredicate;
          Exit;
        end;
        Result:= ReadInParentheses;
      end;
  else
    begin
      var Start: Integer:= FPos;
      if ReadName <> '_' then
      begin
        FPos:= Start;
        ReadField;
        SkipBlanks;
        if Next <> ':' then FFailed:= True;
        Inc(FPos);
        if not FFailed then Result:= ReadNode;
      end;
    end;
  end;
  while not FFailed do
  begin
    SkipBlanks;
    case Next of
      '+': Inc(FPos);
      '*', '?':
        begin
          Inc(FPos);
          Result:= nil; { it may be absent }
        end;
      '@':
        begin
          Inc(FPos);
          FCaptures:= FCaptures + [ReadName];
        end;
    else Exit;
    end;
  end;
end;

function TScmReader.Read(ALanguage: PTSLanguage; const AText: string; out APatterns: TArray<TScmPattern>): Boolean;
begin
  FLanguage:= ALanguage;
  FText:= AText;
  FPos:= 1;
  FFailed:= False;
  FCaptures:= nil;
  APatterns:= nil;
  SkipBlanks;
  while not FFailed and (FPos <= Length(FText)) do
  begin
    var One: TScmPattern;
    FNeeds:= nil;
    One.Kinds:= ReadNode;
    One.Needs:= FNeeds;
    APatterns:= APatterns + [One];
    SkipBlanks;
  end;
  Result:= not FFailed;
end;

{ Which node kinds occur in the tree below ARoot, by symbol number. }
function KindsBelow(const ARoot: TTSNode): TArray<Boolean>;
begin
  SetLength(Result, High(TSSymbol) + 1);
  var Cursor: TTSTreeCursor:= TTSTreeCursor.Create(ARoot);
  try
    while True do
    begin
      Result[Cursor.CurrentNode.Symbol]:= True;
      if Cursor.GotoFirstChild then Continue;
      while not Cursor.GotoNextSibling do
        if not Cursor.GotoParent then Exit;
    end;
  finally
    Cursor.Free;
  end;
end;

{ Whether each set of ANeeds has a kind that is in AKinds. }
function KindsMet(const ANeeds: TKindNeeds; const AKinds: TArray<Boolean>): Boolean;
begin
  for var OneOf: TArray<TSSymbol> in ANeeds do
  begin
    var Found: Boolean:= False;
    for var Kind: TSSymbol in OneOf do Found:= Found or AKinds[Kind];
    if not Found then Exit(False);
  end;
  Result:= True;
end;

const
  { Predicates whose string arguments are regexes (EvalPredicate / TPredicatePlan.RegexPasses / the type and via tests). }
  REGEX_PREDICATES: array[0..5] of string = ('match?', 'not-match?', 'declared-type?', 'not-declared-type?', 'oracle-via?', 'not-oracle-via?');
  { The escapes tree-sitter's string reader keeps (n r t 0 translated; backslash and quote as themselves). }
  KEPT_ESCAPES = 'nrt0\"';

function ScmRuleWarnings(const AScmText: string): TArray<TScmWarning>;
var
  I   : Integer      ;
  Line: Integer      ;
  Rx  : string       ;
  Buf : TStringBuilder;
  Len : Integer      ;

  procedure Add(ALine: Integer; const AText: string);
  var
    W: TScmWarning;
  begin
    W.Line:= ALine;
    W.Message:= AText;
    Result:= Result + [W];
  end;

  procedure ReadString;
  var
    StartLine: Integer;
    Esc      : Char   ;
  begin
    StartLine:= Line;
    Buf.Clear;
    Inc(I);
    while (I <= Len) and (AScmText[I] <> '"') do
    begin
      if (AScmText[I] = '\') and (I < Len) then
      begin
        Inc(I);
        Esc:= AScmText[I];
        if not KEPT_ESCAPES.Contains(Esc) then
          Add(Line, Format('string escape "\%s" is swallowed (the string reaches the query as "%s"): write "\\%s" for a regex backslash', [Esc, Esc, Esc]));
        case Esc of
          'n': Buf.Append(#10);
          'r': Buf.Append(#13);
          't': Buf.Append(#9);
          '0': Buf.Append(#0);
        else Buf.Append(Esc);
        end;
      end
      else
      begin
        Buf.Append(AScmText[I]);
      end;
      if AScmText[I] = #10 then
        Inc(Line);
      Inc(I);
    end;
    if (Rx <> '') and (IndexStr(Rx, REGEX_PREDICATES) >= 0) then
      try
        TRegEx.IsMatch('', Buf.ToString); { the regex compiles on first use }
      except
        on E: ERegularExpressionError do Add(StartLine, Format('#%s regex does not compile and matches nothing: %s', [Rx, E.Message]));
      end;
  end;

begin
  Result:= nil;
  Len:= Length(AScmText);
  Line:= 1;
  Rx:= '';
  Buf:= TStringBuilder.Create;
  try
    I:= 1;
    while I <= Len do
    begin
      if AScmText[I] = #10 then
        Inc(Line)
      else if AScmText[I] = ';' then
      begin
        while (I < Len) and (AScmText[I + 1] <> #10) do
          Inc(I);
      end
      else if AScmText[I] = '"' then
        ReadString
      else if AScmText[I] = ')' then
        Rx:= ''
      else if (AScmText[I] = '(') and (I < Len) and (AScmText[I + 1] = '#') then
      begin
        var J: Integer:= I + 2;
        while (J <= Len) and not CharInSet(AScmText[J], [' ', #9, #10, #13, ')']) do
          Inc(J);
        Rx:= Copy(AScmText, I + 2, J - I - 2);
        I:= J - 1;
      end;
      Inc(I);
    end;
  finally
    Buf.Free;
  end;
end;

constructor TQueryRule.Create(const ALanguage: PTSLanguage; const AQuerySource, AScmPath, AJsonPath: string);
var
  ErrOff : UInt32       ;
  ErrType: TTSQueryError;
begin
  ErrOff:= 0;
  ErrType:= TSQueryError(0);  // dl:ok enum-ordinal-cast@60b6 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  CreateCompiled(AQuerySource, AScmPath, AJsonPath, TTSQuery.Create(ALanguage, AQuerySource, ErrOff, ErrType), ErrOff, ErrType);
end; // constructor

constructor TQueryRule.CreateCompiled(const AQuerySource, AScmPath, AJsonPath: string; const AQuery: TTSQuery; const AErrOff: UInt32; const AErrType: TTSQueryError; const AOwnsQuery: Boolean);
begin
  inherited Create;
  FQuery:= AQuery; { first: Destroy frees it if anything below raises }
  FOwnsQuery:= AOwnsQuery;
  FScmText:= AQuerySource;
  InitFromSidecar(AQuerySource, AScmPath, AJsonPath);
  var Err: string:= AdoptQuery(AQuery, AErrOff, AErrType, AOwnsQuery);
  if Err <> '' then raise Exception.Create(Err); // dl:ok raise-bare-exception@5e2a -- REVIEWED 2026-12-02 v165 LAZYQ: a rule-load failure is only shown as text by the loader (RULE-LOAD-FAIL), which catches Exception; a subclass would add nothing for any caller
end; // constructor

constructor TQueryRule.CreateDeferred(const ALanguage: PTSLanguage; const AQuerySource, AScmPath, AJsonPath: string);
begin
  inherited Create;
  FLanguage:= ALanguage;
  FQuerySource:= AQuerySource;
  FScmText:= AQuerySource;
  FOwnsQuery:= True;
  FCompileState:= qcsPending;
  InitFromSidecar(AQuerySource, AScmPath, AJsonPath);
end; // constructor

function TQueryRule.AdoptQuery(const AQuery: TTSQuery; const AErrOff: UInt32; const AErrType: TTSQueryError; const AOwnsQuery: Boolean): string;
begin
  FQuery:= AQuery;
  FOwnsQuery:= AOwnsQuery;
  FQuerySource:= ''; { compiled or not, the text is not needed again }
  FCompileState:= qcsFailed;
  if (FQuery = nil) or (FQuery.Query = nil) then
    Exit(Format('tree-sitter query compile failed: rule "%s" (offset %d, errType %d, source %s)', [FId, AErrOff, Ord(AErrType), FSourcePath]));
  { v165 LAZYQ: an unknown predicate is a load failure, not a pass (see KNOWN_PREDICATES). }
  var Unknown: string:= UnknownPredicate(FQuery);
  if Unknown <> '' then Exit(Format('unknown predicate "#%s" in rule "%s" (source %s)', [Unknown, FId, FSourcePath]));
  FNeeds:= nil;
  SetLength(FNeeds, FQuery.PatternCount);
  for var P: Integer:= 0 to High(FNeeds) do FNeeds[P]:= PatternNeeds(FQuery, P);
  FCompileState:= qcsReady;
  Result:= '';
end; // function

procedure TQueryRule.InitFromSidecar(const AQuerySource, AScmPath, AJsonPath: string);
var
  JSON   : TJSONObject  ;
  RawJson: string       ;
  ExArr  : TJSONArray   ;
  ExVal  : TJSONValue   ;
begin
  FSourcePath:= AScmPath;
  FId:= TPath.GetFileNameWithoutExtension(AScmPath);
  FSeverity:= 'warning';
  FMessage:= Format('matched rule "%s"', [FId]);
  FWarnCapture:= 'warn';
  FEnabled:= True;   // rules run unless their sidecar json says "enabled": false
  FRequiredText:= ExtractRequiredLiteral(AQuerySource);

  if (AJsonPath <> '') and TFile.Exists(AJsonPath) then
  begin
    RawJson:= TSourceFile.ReadSettings(AJsonPath);
    JSON:= TJSONObject.ParseJSONValue(RawJson) as TJSONObject;
    if Assigned(JSON) then
    try
      if JSON.GetValue('id'          ) <> nil then begin FId:= JSON.GetValue('id').Value;
      FRuleId:= FId; end;
      if JSON.GetValue('severity'    ) <> nil then FSeverity   := JSON.GetValue('severity'    ).Value;
      if JSON.GetValue('message'     ) <> nil then FMessage    := JSON.GetValue('message'     ).Value;
      if JSON.GetValue('warn_capture') <> nil then FWarnCapture:= JSON.GetValue('warn_capture').Value;
      if JSON.GetValue('message_writable') <> nil then FMessageWritable:= JSON.GetValue('message_writable').Value;
      if JSON.GetValue('enabled'     ) <> nil then
        FEnabled:= not SameText(JSON.GetValue('enabled').Value, 'false');
      { Optional structural exemption: node kinds whose subtree should NOT fire
        this rule. A match is dropped when the picked node has an ancestor of any
        listed kind. E.g. large-magic-number lists "declConst" so a literal that
        IS a const's value is not told to "name the constant" -- it already is. }
      ExArr:= JSON.GetValue('exclude_if_parent') as TJSONArray;
      if Assigned(ExArr) then
        for ExVal in ExArr do
          FExcludeParents:= FExcludeParents + [ExVal.Value];
      ExArr:= JSON.GetValue('exclude_if_ancestor') as TJSONArray;
      if Assigned(ExArr) then
        for ExVal in ExArr do
          FExcludeAncestors:= FExcludeAncestors + [ExVal.Value];
      { Optional CALLEE exemption ("exclude_if_argument_of"): the match is
        dropped when it sits in the argument list of a call to one of these
        routines. large-magic-number lists the date constructors, so
        `EncodeDate(2026, 8, 11)` is not told to name a constant for the year.
        See FExcludeArgOf for why an ancestor-KIND test cannot express this. }
      ExArr:= JSON.GetValue('exclude_if_argument_of') as TJSONArray;
      if Assigned(ExArr) then
        for ExVal in ExArr do
          FExcludeArgOf:= FExcludeArgOf + [ExVal.Value];
      ExArr:= JSON.GetValue('exclude_if_preceded_by') as TJSONArray;
      if Assigned(ExArr) then
        for ExVal in ExArr do
          FExcludePrecededBy:= FExcludePrecededBy + [ExVal.Value];
      ExArr:= JSON.GetValue('exclude_if_followed_by') as TJSONArray;
      if Assigned(ExArr) then
        for ExVal in ExArr do
          FExcludeFollowedBy:= FExcludeFollowedBy + [ExVal.Value];
      ExArr:= JSON.GetValue('exclude_if_file_matches') as TJSONArray;
      if Assigned(ExArr) then
        for ExVal in ExArr do
          FExcludeFileMatches:= FExcludeFileMatches + [ExVal.Value];
      { Optional structural REQUIREMENT ("require_ancestor"): the match counts
        only inside one of these node kinds. E.g. concat-in-loop lists the four
        loop kinds (for / foreach / while / repeat), so `S := S + X` executed
        once no longer reports a quadratic cost that a single execution cannot
        have. `foreach` is the for-in node; it was missing until D20. }
      ExArr:= JSON.GetValue('require_ancestor') as TJSONArray;
      if Assigned(ExArr) then
        for ExVal in ExArr do
          FRequireAncestors:= FRequireAncestors + [ExVal.Value];
      { Optional FILE-TEXT requirement ("require_file_text"): the rule does not
        run at all against a file whose text contains none of these. Matched
        case-insensitively against the whole file, so it sees the uses clause,
        qualified calls and the dfm-bearing header alike. See FRequireFileText. }
      ExArr:= JSON.GetValue('require_file_text') as TJSONArray;
      if Assigned(ExArr) then
        for ExVal in ExArr do
          if Trim(ExVal.Value) <> '' then
            FRequireFileText:= FRequireFileText + [LowerCase(Trim(ExVal.Value))];
      { Optional sidecar FIX ("fix", autofix wave A0): see TSidecarFix. }
      FFixes:= ParseSidecarFix(JSON.GetValue('fix'));
    finally
      JSON.Free;
    end;
  end; // if
  if Length(FFixes) > 0 then
  begin
    var AnyRisky: Boolean:= False;
    for var Fx: TSidecarFix in FFixes do AnyRisky:= AnyRisky or Fx.Risky;
    RegisterSidecarFixRule(FId, AnyRisky);
  end;
end; // procedure

destructor TQueryRule.Destroy;
begin
  if FOwnsQuery then FQuery.Free;
  inherited;
end;

// Resolve a predicate step group to a list of args. The first arg is the
// operator (e.g. "eq?"); subsequent args are either captured node text or
// literal strings.
type
  TPredicateArg = record
    IsCapture   : Boolean;
    CaptureIndex: UInt32 ;
    StringValue : string ;
  end;

function ResolveCaptureText(const AMatch: TTSQueryMatch; ACaptureIndex: UInt32; const ASource: TBytes): string;
var
  Caps: TTSQueryCaptureArray;
begin
  Result:= '';
  Caps:= AMatch.CapturesArray;
  for var Item in Caps do
    if Item.index = ACaptureIndex then Exit(NodeText(Item.node, ASource));
end;

// The NODE behind a capture index, or a null node when the match has none.
function ResolveCaptureNode(const AMatch: TTSQueryMatch; ACaptureIndex: UInt32): TTSNode;
var
  Caps: TTSQueryCaptureArray;
begin
  Result:= Default(TTSNode);
  Caps:= AMatch.CapturesArray;
  for var Item in Caps do
    if Item.index = ACaptureIndex then Exit(Item.node);
end;

{ (#in? @cap "nodeType" ["nameRegex"]) / (#not-in? ...) -- 2026-09-16.

  True (for #in?) when SOME ancestor of the captured node has NodeType
  "nodeType" and, if a third argument is given, that ancestor's `name:` field
  matches the regex. #not-in? is the negation. Without the regex the predicate
  is purely structural ("is this literal inside a declConst at all").

  WHY A NEW PREDICATE. tree-sitter's own predicates see only the captured text,
  so a rule cannot say "unless the enclosing declaration is named like a
  version". hardcoded-ip-address needed exactly that: `YADF_MIN_VERSION =
  '1.0.6.6'` is the shape of an IPv4 literal AND of every dotted version
  constant a codebase has, and a rule wrong in a whole CATEGORY teaches people
  to skim it. Writing one pattern per syntactic context the literal can sit in
  (const, assignment, argument, ...) would need node names this repo has been
  wrong about five times; walking Parent from the capture needs none of them.

  The walk is bounded by the tree's depth and runs only for matches that
  already passed the cheaper predicates before it in the same pattern, so put
  it LAST in a rule. Unknown field / no `name:` on the ancestor counts as "no
  match" for the regex form, never as an error.

  "exprCall" WITH A REGEX (QRULES24) reads the call's `entity` (`FCache.Add`) and only the
  NEAREST call holding the capture inside its `args` counts: a call reached through its entity
  (the hash call itself) is skipped, and the first argument host decides, match or not -- so in
  `FCache.Add(Sign(MD5(x)))` the host is Sign, not FCache.Add. }
function AncestorNamedLike(const ANode: TTSNode; const ASource: TBytes; const ANodeType, ANameRx: string): Boolean;
var
  Cur : TTSNode;
  Nm  : TTSNode;
  Prev: TTSNode;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  Prev:= ANode;
  Cur:= ANode.Parent;
  while not Cur.IsNull do
  begin
    if (ANodeType = 'exprCall') and (ANameRx <> '') then
    begin
      { only the nearest call holding Prev as an argument; one reached through its entity is the capture's own call }
      if (Cur.NodeType = 'exprCall') and (Cur.ChildByField('args') = Prev) then
      begin
        Nm:= Cur.ChildByField('entity');
        if not Nm.IsNull then
          try
            Result:= TRegEx.IsMatch(NodeText(Nm, ASource), ANameRx);
          except
            { a bad regex in a rule file must not take the scan down }
          end;
        Exit;
      end;
      Prev:= Cur;
      Cur:= Cur.Parent;
      Continue;
    end;
    if Cur.NodeType = ANodeType then
    begin
      if ANameRx = '' then Exit(True);
      Nm:= Cur.ChildByField('name');
      { a defProc carries its name on the header (declProc), not on itself }
      if Nm.IsNull and (ANodeType = 'defProc') then
        Nm:= Cur.ChildByField('header').ChildByField('name');
      { an assignment carries its target on lhs: (#in? @cap "assignment" "re") reads the variable written (WEAKHASH23) }
      if Nm.IsNull and (ANodeType = 'assignment') then
        Nm:= Cur.ChildByField('lhs');
      { a section of a class has no name: its text starts with the visibility word (2.11) }
      if Nm.IsNull and (ANodeType = 'declSection') then
        Nm:= Cur;
      if not Nm.IsNull then
        try
          if TRegEx.IsMatch(NodeText(Nm, ASource), ANameRx) then Exit(True);
        except
          { a bad regex in a rule file must not take the scan down }
        end;
    end;
    Cur:= Cur.Parent;
  end;
end;

{ (#parent? @cap "nodeType" ["field"]) / (#not-parent? ...) -- 2026-11-18.
  True when the DIRECT parent of the captured node has type ANodeType and,
  when AField is given, the node sits in that parent's AField field. #in?
  walks every ancestor, which is too wide for "is this if/else the else arm
  of another if/else": an if/else nested inside a begin..end branch of an
  outer if/else also has an ifElse ancestor, and must keep firing. Born for
  ifthen-to-if-expression (the tail of an else-if chain is not a two-way
  choice). }
function ParentIsField(const ANode: TTSNode; const ANodeType, AField: string): Boolean;
var
  P: TTSNode;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  P:= ANode.Parent;
  if P.IsNull or (P.NodeType <> ANodeType) then Exit;
  Result:= (AField = '') or (P.ChildByField(AField) = ANode);
end;

{ True when ANode's subtree contains an `identifier` whose text is AName
  (case-insensitive -- Delphi identifiers are). }
function SubtreeHasIdentifier(const ANode: TTSNode; const ASource: TBytes; const AName: string): Boolean;
var
  I: Integer;
begin
  if ANode.IsNull then Exit(False);
  if (ANode.NodeType = 'identifier') and SameText(NodeText(ANode, ASource), AName) then Exit(True);
  for I:= 0 to Integer(ANode.NamedChildCount) - 1 do
    if SubtreeHasIdentifier(ANode.NamedChild(I), ASource, AName) then Exit(True);
  Result:= False;
end;

{ True when AStmt is `AName := <expr>` and <expr> does not read AName -- a
  statement that throws the old value away. Named children of an assignment
  are [identifier, kAssign, rhs] (keywords are named nodes in this grammar),
  so the right side is the LAST named child. }
function IsResetOf(const AStmt: TTSNode; const ASource: TBytes; const AName: string): Boolean;
const
  MIN_ASSIGN_CHILDREN = 3; // lhs, kAssign, rhs
var
  Lhs: TTSNode;
begin
  if AStmt.IsNull or (AStmt.NodeType <> 'assignment') then Exit(False);
  if Integer(AStmt.NamedChildCount) < MIN_ASSIGN_CHILDREN then Exit(False);
  Lhs:= AStmt.NamedChild(0);
  if (Lhs.NodeType <> 'identifier') or not SameText(NodeText(Lhs, ASource), AName) then Exit(False);
  Result:= not SubtreeHasIdentifier(AStmt.NamedChild(AStmt.NamedChildCount - 1), ASource, AName);
end;

{ True when AStmt is an inline variable declaration (`var X := e`, `var X: T`,
  `var X: T := e`) whose name is AName. 2.1 TAILS21A (G13): such a declaration
  inside a loop body opens a FRESH variable on every pass, so a later
  `X := X + Y` in the same scope cannot accumulate across passes. Only the
  first declared name is read (the grammar's 'name' field, else the first
  identifier child); `var A, B: string` with AName = B keeps the finding. }
function DeclaresInlineVar(const AStmt: TTSNode; const ASource: TBytes; const AName: string): Boolean;
var
  Decl, Nm: TTSNode;
  J       : Integer;
begin
  Result:= False;
  Decl:= AStmt;
  while (not Decl.IsNull) and (Decl.NodeType = 'statement') and (Decl.NamedChildCount >= 1) do
    Decl:= Decl.NamedChild(0);
  { `var X := e` / `var X: T := e` parse as an assignment whose lhs is the varAssignDef }
  if (not Decl.IsNull) and (Decl.NodeType = 'assignment') then Decl:= Decl.ChildByField('lhs');
  if Decl.IsNull or not ((Decl.NodeType = 'varDef') or (Decl.NodeType = 'varAssignDef')) then Exit;
  Nm:= Decl.ChildByField('name');
  if Nm.IsNull then
    for J:= 0 to Integer(Decl.NamedChildCount) - 1 do
      if Decl.NamedChild(J).NodeType = 'identifier' then
      begin
        Nm:= Decl.NamedChild(J);
        Break;
      end;
  Result:= (not Nm.IsNull) and SameText(NodeText(Nm, ASource), AName);
end;

{ (#reset-in-loop? @assign) / (#not-reset-in-loop? @assign) -- 2026-09-23, L6.

  True when the variable assigned by @assign (`S := S + X`) is ALSO reset --
  `S := <expr not reading S>` -- unconditionally in the same pass of the
  NEAREST enclosing loop. Then S does not accumulate across iterations: each
  pass rebuilds it, the concatenation is O(1) per pass, and concat-in-loop's
  "O(n^2), use TStringList" is false. `T := 'row '; T := T + IntToStr(J);` in
  a loop body is the reported shape.

  UNCONDITIONAL is the whole test. The reset must be a SIBLING statement in a
  statement list (`block`, or the `statements` of a repeat/try/case arm) that
  lies on the path from @assign up to the nearest loop: every statement of such
  a list runs whenever @assign's own statement does. A reset inside an `if`
  that is not on that path is conditional and does not count, so the finding
  stands. Siblings AFTER the concatenation count as well as siblings before it
  -- `S := S + X; Emit(S); S := ''` empties S before the next pass. The walk
  STOPS at the nearest loop (for / foreach / while / repeat, dumped not
  guessed), so an outer loop's reset never excuses an inner loop that really
  does accumulate. Early exits (Continue/Break/Exit between the two) are not
  modelled; they can only turn a real accumulation into a missed one. }
function ResetInSameIteration(const AAssign: TTSNode; const ASource: TBytes): Boolean;
const
  LOOP_KINDS: array[0..3] of string = ('for', 'foreach', 'while', 'repeat');
var
  Name  : string ;
  Cur   : TTSNode;
  Parent: TTSNode;
  Sib   : TTSNode;
  I     : Integer;
  Kind  : string ;
begin
  Result:= False;
  if AAssign.IsNull or (AAssign.NamedChildCount = 0) then Exit;
  Name:= NodeText(AAssign.NamedChild(0), ASource);
  if Name = '' then Exit;
  Cur:= AAssign;
  while True do
  begin
    Parent:= Cur.Parent;
    if Parent.IsNull then Exit;
    for Kind in LOOP_KINDS do
      if Parent.NodeType = Kind then Exit; { reached the nearest loop }
    if (Parent.NodeType = 'block') or (Parent.NodeType = 'statements') then
      for I:= 0 to Integer(Parent.NamedChildCount) - 1 do
      begin
        Sib:= Parent.NamedChild(I);
        if (Sib.StartByte = Cur.StartByte) and (Sib.EndByte = Cur.EndByte) then Continue;
        if IsResetOf(Sib, ASource, Name) then Exit(True);
        if (Sib.StartByte < Cur.StartByte) and DeclaresInlineVar(Sib, ASource, Name) then Exit(True);
      end;
    Cur:= Parent;
  end;
end;

{ (#reset-in-loop? @assign) / (#not-reset-in-loop? @assign) -- see
  ResetInSameIteration. Malformed arguments pass, like every predicate here:
  a directive we cannot read must not silently suppress matches. }
function EvalResetInLoop(const AMatch: TTSQueryMatch; const ASource: TBytes;
  const AArgs: TArray<TPredicateArg>; ANegated: Boolean): Boolean;
const
  OP_AND_CAPTURE = 2; // the operator + one capture
  CAP_ARG        = 1;
begin
  if (Length(AArgs) <> OP_AND_CAPTURE) or not AArgs[CAP_ARG].IsCapture then Exit(True);
  Result:= ResetInSameIteration(ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex), ASource);
  if ANegated then Result:= not Result;
end;

{ ANode's named children, in order, from ONE tree-cursor walk.

  NOT a loop over NamedChild(I): tree-sitter answers ts_node_named_child by
  re-walking the child list from the first child, so such a loop is O(n^2) on
  a wide node -- a routine body of 10k statements is one `block` with 10k
  children. The cursor steps sibling to sibling, O(n) in all. }
function NamedChildrenOf(const ANode: TTSNode): TArray<TTSNode>;
var
  Cur : TTSTreeCursor  ;
  List: TList<TTSNode> ;
begin
  List:= TList<TTSNode>.Create;
  try
    Cur:= TTSTreeCursor.Create(ANode);
    try
      if Cur.GotoFirstChild then
        repeat
          if Cur.CurrentNode.IsNamed then List.Add(Cur.CurrentNode);
        until not Cur.GotoNextSibling;
    finally
      Cur.Free;
    end;
    Result:= List.ToArray;
  finally
    List.Free;
  end; // try
end;

{ The text of ANode with any `<...>` generic argument list removed and whitespace dropped, so
  `TFoo<T>` and `TFoo` compare equal. }
function BareTypeName(const ANode: TTSNode; const ASource: TBytes): string;
begin
  Result:= NodeText(ANode, ASource);
  for var C: Char in Result do
    if CharInSet(C, [#0..' ', '<']) or (C > #127) then Exit(TRegEx.Replace(Result, '<[^>]*>|\s', ''));  { nearly all are one plain name }
end;

{ True when ADecl (a declProc) carries a `virtual` or `override` directive. }
function DeclIsVirtual(const ADecl: TTSNode): Boolean;
var
  Kid: TTSNode;
begin
  Result:= False;
  for Kid in NamedChildrenOf(ADecl) do
    if (Kid.NodeType = 'kVirtual') or (Kid.NodeType = 'kOverride') or DeclIsVirtual(Kid) then Exit(True);
end;

{ True when ANode (a declProc in a class body) declares AMethod inside the class named AClass. }
function DeclMatchesMethod(const ANode: TTSNode; const ASource: TBytes; const AClass, AMethod: string): Boolean;
var
  Cur: TTSNode;
begin
  Result:= False;
  if not SameText(BareTypeName(ANode.ChildByField('name'), ASource), AMethod) then Exit;
  Cur:= ANode.Parent;
  while not Cur.IsNull do
  begin
    if Cur.NodeType = 'declType' then
      Exit(SameText(BareTypeName(Cur.ChildByField('name'), ASource), AClass));
    if Cur.NodeType = 'defProc' then Exit;
    Cur:= Cur.Parent;
  end;
end;

{ True when the routine defining AMethod of AClass has a virtual / override declaration anywhere
  under ANode. Overloads share a name: ONE virtual overload exempts them all (a stub is the
  conservative kind of finding to lose). }
function TreeDeclaresVirtual(const ANode: TTSNode; const ASource: TBytes; const AClass, AMethod: string): Boolean;
var
  Kid: TTSNode;
begin
  Result:= False;
  if ANode.NodeType = 'declProc' then
    Exit(DeclMatchesMethod(ANode, ASource, AClass, AMethod) and DeclIsVirtual(ANode));
  if ANode.NodeType = 'defProc' then Exit;
  for Kid in NamedChildrenOf(ANode) do
    if TreeDeclaresVirtual(Kid, ASource, AClass, AMethod) then Exit(True);
end;

{ True when ANode sits in the body of a method (`TFoo.Bar`) whose class-body declaration is
  `virtual` or `override`. The .scm sees only the defProc, never the declaration, so
  (#not-in-virtual-method? @warn) is how compiler-magic-comments exempts the `raise
  ENotImplemented` abstract-stub idiom. Same-file lookup only: a Delphi class is declared in the
  unit that implements it. }
function InVirtualMethod(const ANode: TTSNode; const ASource: TBytes): Boolean;
var
  Cur  : TTSNode;
  Qual : string  ;
  Dot  : Integer ;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  Cur:= ANode.Parent;
  while not Cur.IsNull and (Cur.NodeType <> 'defProc') do Cur:= Cur.Parent;
  if Cur.IsNull then Exit;
  Qual:= BareTypeName(Cur.ChildByField('header').ChildByField('name'), ASource);
  Dot:= LastDelimiter('.', Qual);
  if Dot < 2 then Exit;
  while not Cur.Parent.IsNull do Cur:= Cur.Parent;
  Result:= TreeDeclaresVirtual(Cur, ASource, Copy(Qual, 1, Dot - 1), Copy(Qual, Dot + 1, MaxInt));
end;

{ (#in-virtual-method? @x) / (#not-in-virtual-method? @x) -- see InVirtualMethod. Malformed
  arguments pass, like every predicate here. }
function EvalVirtualMethod(const AMatch: TTSQueryMatch; const ASource: TBytes;
  const AArgs: TArray<TPredicateArg>; ANegated: Boolean): Boolean;
const
  OP_AND_CAPTURE = 2;
  CAP_ARG        = 1;
begin
  if (Length(AArgs) <> OP_AND_CAPTURE) or not AArgs[CAP_ARG].IsCapture then Exit(True);
  Result:= InVirtualMethod(ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex), ASource);
  if ANegated then Result:= not Result;
end;

{ The numeric type an inline `var X := <numeric literal>` declares (`Integer` for `0`, `Double`
  for `0.0` / `1e3`; a leading unary minus is looked through), or '' when ADef is not that shape.
  A numeric literal initialiser fixes the variable's type as a number, so a loop sum on it is
  arithmetic and not string concatenation. Anything else (a call, a name, a string) stays '' =
  unknown, which keeps the finding. }
function LiteralInitType(const ADef: TTSNode; const ASource: TBytes): string;
var
  P, R: TTSNode;
begin
  Result:= '';
  P:= ADef.Parent;
  if P.IsNull or (P.NodeType <> 'assignment') then Exit;
  R:= P.ChildByField('rhs');
  if (not R.IsNull) and (R.NodeType = 'exprUnary') and (R.NamedChildCount = 2) then R:= R.NamedChild(1);
  if R.IsNull or (R.NodeType <> 'literalNumber') then Exit;
  Result:= if TRegEx.IsMatch(NodeText(R, ASource), '^[0-9]+$|^\$') then 'Integer' else 'Double';
end;

{ (#not-declared-numeric? @id) -- 2026-10-09, Gitea drag-lint#7.

  concat-in-loop matched `X := X + Y` by shape alone, and a variable operand
  cannot be typed from the tree: `Total := Total + Qty` (Currency) and
  `S := S + Word` are the same subtree. Sampled on the production code, ~40% of its
  findings were numeric sums (Integer, Int64, Currency, Double), all told to
  "use TStringList".

  This answers from the DECLARATION, scoped to the routine the assignment sits
  in: its `var` sections, its parameters, its inline `var X: T`, and -- for
  `Result` -- its return type; then the enclosing routine's, for a nested one.
  The name's type must be written and unique there; anything else (a field, a
  global, an inline `var X := e`, two different declarations) is UNKNOWN, and
  unknown keeps the finding. Only a declared numeric type -- or (INT-164 FIX-B)
  a declared dynamic array / set / TBytes / Variant, the same non-string set the
  store path drops -- drops it, so a real string accumulation can never be
  hidden by this. Char is not numeric here: Char + Char is a string. }
function DeclaredTypeInRoutine(const AId: TTSNode; const ASource: TBytes): string;  // dl:ok too-many-exit-points@bdff -- REVIEWED 2026-10-30: guard clauses of a scope walk (no id, no name, lambda, Result, unique/ambiguous hit); a single exit would nest every guard
const
  UNKNOWN = ''; { not declared with a single written type in reach }
var
  Name: string;

  { Every written type of Name declared directly in ADef (not in a nested
    defProc). Adds '' for an untyped inline declaration. }
  procedure Collect(const N: TTSNode; ATypes: TStrings; ATop: Boolean);
  var J: Integer; Ch, T, Kid: TTSNode; TypeStart: Integer;
  begin
    if N.IsNull then Exit;
    if (not ATop) and ((N.NodeType = 'defProc') or (N.NodeType = 'lambda')) then Exit;
    if (N.NodeType = 'declVar') or (N.NodeType = 'declArg') then
    begin
      T:= N.ChildByField('type');
      if not T.IsNull then
      begin
        TypeStart:= Integer(T.StartByte);
        for J:= 0 to Integer(N.NamedChildCount) - 1 do
        begin
          Ch:= N.NamedChild(J);
          if (Ch.NodeType = 'identifier') and (Integer(Ch.StartByte) < TypeStart)
             and SameText(NodeText(Ch, ASource), Name) then ATypes.Add(Trim(NodeText(T, ASource)));
        end;
      end;
    end
    else if (N.NodeType = 'varDef') or (N.NodeType = 'varAssignDef') then
    begin
      Ch:= N.ChildByField('name');
      if Ch.IsNull then
        for J:= 0 to Integer(N.NamedChildCount) - 1 do
          if N.NamedChild(J).NodeType = 'identifier' then
          begin
            Ch:= N.NamedChild(J);
            Break;
          end;
      if (not Ch.IsNull) and SameText(NodeText(Ch, ASource), Name) then
      begin
        T:= N.ChildByField('type');
        if T.IsNull then
          for J:= 0 to Integer(N.NamedChildCount) - 1 do
            if N.NamedChild(J).NodeType = 'type' then
            begin
              T:= N.NamedChild(J);
              Break;
            end;
        if T.IsNull then ATypes.Add(LiteralInitType(N, ASource)) else ATypes.Add(Trim(NodeText(T, ASource)));
      end;
    end;
    { NamedChildrenOf, not NamedChild(I): O(n) on a wide block (see there). }
    for Kid in NamedChildrenOf(N) do Collect(Kid, ATypes, False);
  end;

var
  Cur  : TTSNode;
  Hdr  : TTSNode;
  I    : Integer;
  Types: TStringList;
begin
  Result:= UNKNOWN;
  if AId.IsNull then Exit;
  Name:= NodeText(AId, ASource);
  if Name = '' then Exit;
  Cur:= AId.Parent;
  while not Cur.IsNull do
  begin
    { an anonymous method: its own Result and names are not modelled, a captured name is that of the routine around it }
    if (Cur.NodeType = 'lambda') and (SameText(Name, 'Result') or TRegEx.IsMatch(NodeText(Cur, ASource),
      '\b' + TRegEx.Escape(Name) + '\s*(?:,[\w\s,]*)?:(?!=)|\bvar\s+' + TRegEx.Escape(Name) + '\b', [roIgnoreCase])) then Exit;
    if Cur.NodeType = 'defProc' then
    begin
      Hdr:= Default(TTSNode);
      for I:= 0 to Integer(Cur.NamedChildCount) - 1 do
        if Cur.NamedChild(I).NodeType = 'declProc' then
        begin
          Hdr:= Cur.NamedChild(I);
          Break;
        end;
      if SameText(Name, 'Result') then
      begin
        if not Hdr.IsNull then
        begin
          var RT: TTSNode:= Hdr.ChildByField('type');
          if not RT.IsNull then Result:= Trim(NodeText(RT, ASource));
        end;
        Exit;
      end;
      Types:= TStringList.Create;
      try
        Types.CaseSensitive:= False;
        Types.Duplicates:= dupIgnore;
        Types.Sorted:= True;
        Collect(Cur, Types, True);
        if Types.Count = 1 then Exit(Types[0]); { '' when the only declaration is untyped }
        if Types.Count > 1 then Exit(UNKNOWN);
      finally
        Types.Free;
      end;
      { not declared here: an enclosing routine's local, or a field/global }
    end;
    Cur:= Cur.Parent;
  end;
end;

function IsNumericTypeText(const AType: string): Boolean;
const
  NUMERIC: array[0..27] of string = (
    'integer', 'cardinal', 'shortint', 'smallint', 'longint', 'int64', 'byte', 'word',
    'longword', 'uint64', 'nativeint', 'nativeuint', 'int8', 'int16', 'int32', 'uint8',
    'uint16', 'uint32', 'single', 'double', 'extended', 'real', 'real48', 'currency',
    'comp', 'tdatetime', 'tdate', 'ttime');
var
  T: string;
  S: string;
begin
  T:= LowerCase(Trim(AType));
  if LastDelimiter('.', T) > 0 then T:= Copy(T, LastDelimiter('.', T) + 1, MaxInt); { System.Integer }
  for S in NUMERIC do
    if T = S then Exit(True);
  Result:= False;
end;

{ INT-164 FIX-B: a written type that can never hold a string although it is not
  numeric -- a dynamic array (`TArray<..>`, `array of ..`), a set, TBytes, or a
  Variant / OleVariant. TAstChecker.DropNonStringConcat (the store path) already
  drops these targets; without this the store-less path kept them, so the same
  file gave different concat-in-loop findings with and without --db
  (`Acc := Acc + One`, Acc: TArray<string>). Text-only, like the store path's
  IsContainerType: an alias (`TRows = TArray<string>`) stays unknown here. }
function IsNonStringNonNumericTypeText(const AType: string): Boolean;
var
  T: string;
begin
  T:= LowerCase(Trim(AType));
  Result:= T.StartsWith('tarray<') or T.StartsWith('system.tarray<') or T.StartsWith('array of')
    or T.StartsWith('set of') or MatchText(T, ['tbytes', 'system.sysutils.tbytes', 'variant', 'olevariant',
    'system.variant', 'system.olevariant']);
end;

function EnclosingClassLeaf(const ANode: TTSNode; const ASource: TBytes): string; forward;

{ 2.8: the written type of the field AId names in its own class, when that class is declared in this unit; '' otherwise, and '' when
  the routine itself declares the name (`FTotal:= FTotal + Value` on an Integer field was called string building without an index). }
function FieldTypeInUnit(const AId: TTSNode; const ASource: TBytes): string;
var
  ClassLeaf, Name: string;

  function Search(const N: TTSNode; AInClass: Boolean): string;
  begin
    Result:= '';
    if MatchStr(N.NodeType, ['defProc', 'declProc']) then Exit;
    var Inside: Boolean:= if N.NodeType = 'declType' then SameText(BareTypeName(N.ChildByField('name'), ASource), ClassLeaf) else AInClass;
    if Inside and (N.NodeType = 'declField') then
    begin
      var TypeNode: TTSNode:= N.ChildByField('type');
      if TypeNode.IsNull then Exit;
      for var Kid: TTSNode in NamedChildrenOf(N) do
        if (Kid.NodeType = 'identifier') and (Kid.StartByte < TypeNode.StartByte) and SameText(NodeText(Kid, ASource), Name) then
          Exit(Trim(NodeText(TypeNode, ASource)));
      Exit;
    end;
    for var Kid: TTSNode in NamedChildrenOf(N) do
    begin
      Result:= Search(Kid, Inside);
      if Result <> '' then Exit;
    end;
  end;

begin
  Result:= '';
  if AId.IsNull then Exit;
  ClassLeaf:= EnclosingClassLeaf(AId, ASource);
  Name:= NodeText(AId, ASource);
  if (ClassLeaf = '') or (Name = '') then Exit;
  var Top: TTSNode:= AId;
  while not Top.Parent.IsNull do
  begin
    Top:= Top.Parent;
    if (Top.NodeType = 'defProc') and TRegEx.IsMatch(NodeText(Top, ASource),  // dl:ok regex-created-in-loop@498f -- REVIEWED 2026-12-25: the pattern holds a value of this pass, or a cheap test before it lets few passes through
      '\b' + Name + '\s*(,[\w\s,]*)?:(?!=)|\bvar\s+' + Name + '\b', [roIgnoreCase]) then Exit;
  end;
  Result:= Search(Top, False);
end;
function EvalDeclaredNumeric(const AMatch: TTSQueryMatch; const ASource: TBytes;
  const AArgs: TArray<TPredicateArg>; ANegated: Boolean): Boolean;
const
  OP_AND_CAPTURE = 2;
  CAP_ARG        = 1;
begin
  if (Length(AArgs) <> OP_AND_CAPTURE) or not AArgs[CAP_ARG].IsCapture then Exit(True);
  var Id: TTSNode:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
  if Id.IsNull then Exit(True);
  var Bytes: TBytes:= ASource;
  var TypeOf: TFunc<TTSNode, string>:= function(AName: TTSNode): string
    begin
      Result:= DeclaredTypeInRoutine(AName, Bytes);
      if Result = '' then Result:= FieldTypeInUnit(AName, Bytes);
      if Result = '' then Result:= UnitVarType(AName, Bytes);
    end;
  var Written: string:= TypeOf(Id);
  { 2.10: an array is no string: an alias of this unit, the RTL names, and for a target of unknown type an array that is added }
  Result:= IsNumericTypeText(Written) or IsNonStringNonNumericTypeText(Written) or IsArrayTypeInUnit(Written, Id, ASource)
    or ((Written = '') and AddsAnArray(Id.Parent, ASource, TypeOf));
  if ANegated then Result:= not Result;
end;

{ The `type` field text of ADecl with all whitespace removed (`^ Char` ->
  `^Char`), or '' when the declaration carries no explicit type -- an
  inferred inline `var X := Expr`. }
function DeclTypeText(const ADecl: TTSNode; const ASource: TBytes): string;
var
  Ty: TTSNode;
begin
  Ty:= ADecl.ChildByField('type');
  if Ty.IsNull then Exit('');
  Result:= TRegEx.Replace(NodeText(Ty, ASource), '\s', '');
end;

type
  { One name a scope declares among its direct children (see
    TDeclScopeCache.Build). IsInline marks a block's inline var, which is in
    scope only for uses at or after EndByte. }
  TScopeDecl = record
    TypeText: string ;
    EndByte : UInt32 ;
    IsInline: Boolean;
  end;

{ ---- O2: the optional type oracle ---------------------------------------- }

threadvar
  GOracleScope: TQueryTypeOracleScope;

constructor TQueryTypeOracleScope.Create(const AOracle: ITypeOracle);
begin
  inherited Create;
  FOracle  := AOracle;
  FPrevious:= GOracleScope;
  GOracleScope:= Self;
end;

destructor TQueryTypeOracleScope.Destroy;
begin
  GOracleScope:= FPrevious;
  inherited Destroy;
end;

class function TQueryTypeOracleScope.Current: ITypeOracle;
begin
  Result:= if GOracleScope = nil then nil else GOracleScope.FOracle;
end;

type
  { ref_types for one file, read once. Key = line:col:lowername; a key with two different
    answers is a conflict and answers False (an unknown never decides a rule). }
  TStoreTypeOracle = class(TInterfacedObject, ITypeOracle)
    strict private
      FStore : ISymbolStore;
      FFileId: Int64;
      FLoaded: Boolean;
      FRows  : TDictionary<string, TArray<string>>;
      FLib   : ISymbolStore;
      FOpener: TFunc<ISymbolStore>;
      FReader: TExprTypeReader;
      procedure Load;
      procedure OpenLib;
    public
      constructor Create(const AStore: ISymbolStore; AFileId: Int64; const ALib: ISymbolStore; const AOpener: TFunc<ISymbolStore>);
      destructor Destroy; override;
      function TypeAt(ALine, ACol: Integer; const AName: string; out ALeaf, AVia: string): Boolean;
      function ClassDescends(const AClassLeaf, AAncestorLeaf: string): Boolean;
      function IsMetaclass(const ALeaf: string): Boolean;
      function IsRecord(const ALeaf: string): Boolean;
      function IsProjectConstant(const AName: string): Boolean;
      function NamesOnlyValues(const AName: string): Boolean;
      function IsDynamicArray(const ALeaf: string): Boolean;
  end;

constructor TStoreTypeOracle.Create(const AStore: ISymbolStore; AFileId: Int64; const ALib: ISymbolStore; const AOpener: TFunc<ISymbolStore>);
begin
  inherited Create;
  FStore := AStore;
  FFileId:= AFileId;
  FLib   := ALib;
  FOpener:= AOpener;
  FRows  := TDictionary<string, TArray<string>>.Create;
end;

destructor TStoreTypeOracle.Destroy;
begin
  FReader.Free;
  FRows.Free;
  inherited Destroy;
end;

{ The leaf of a qualified type name: `System.Classes.TStringList` -> `TStringList`; a generic
  keeps its arguments (`TList<System.Integer>` -> `TList<System.Integer>`). }
function LeafOfTypeName(const AQName: string): string;
var
  Cut: Integer;
  Lt : Integer;
begin
  Lt:= Pos('<', AQName);
  if Lt = 0 then Lt:= Length(AQName) + 1;
  Cut:= LastDelimiter('.', Copy(AQName, 1, Lt - 1));
  Result:= Copy(AQName, Cut + 1, MaxInt);
end;

procedure TStoreTypeOracle.Load;
const
  FLD_QNAME = 3; { column positions of the SELECT below }
  FLD_VIA   = 4;
var
  Q  : TFDQuery;
  Key: string  ;
  Old: TArray<string>;
  New: TArray<string>;
begin
  FLoaded:= True;
  if (FStore = nil) or (FFileId <= 0) or (FStore is not TSQLiteSymbolStore) then Exit;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= (FStore as TSQLiteSymbolStore).GetConnection;
    Q.SQL.Text  := 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''ref_types''';
    Q.Open;
    if Q.Eof then Exit;
    Q.Close;
    Q.SQL.Text:= 'SELECT r.start_line, r.start_col, r.name_text, t.type_qname, t.via ' +
                 'FROM refs r JOIN ref_types t ON t.ref_id = r.id WHERE r.file_id = :f';
    Q.ParamByName('f').AsLargeInt:= FFileId;
    Q.Open;
    while not Q.Eof do
    begin
      Key:= Format('%d:%d:%s', [Q.Fields[0].AsInteger, Q.Fields[1].AsInteger, LowerCase(Q.Fields[2].AsString)]);
      New:= [LeafOfTypeName(Q.Fields[FLD_QNAME].AsString), Q.Fields[FLD_VIA].AsString];
      if FRows.TryGetValue(Key, Old) then
      begin
        if (Length(Old) = 2) and ((Old[0] <> New[0]) or (Old[1] <> New[1])) then FRows[Key]:= nil;
      end
      else FRows.Add(Key, New);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TStoreTypeOracle.TypeAt(ALine, ACol: Integer; const AName: string; out ALeaf, AVia: string): Boolean;
var
  Hit: TArray<string>;
begin
  ALeaf:= '';
  AVia := '';
  if not FLoaded then Load;
  Result:= FRows.TryGetValue(Format('%d:%d:%s', [ALine, ACol, LowerCase(AName)]), Hit) and (Length(Hit) = 2);
  if Result then
  begin
    ALeaf:= Hit[0];
    AVia := Hit[1];
  end;
end;

function ReceiverProvenOtherClass(const AOracle: ITypeOracle; const ARecv: TTSNode; const ASource: TBytes; const ARoots: array of string): Boolean;
var
  Id  : TTSNode;
  Leaf: string ;
  Via : string ;
  Root: string ;
  P   : Integer;
begin
  Result:= False;
  if (AOracle = nil) or ARecv.IsNull then Exit;
  Id:= ARecv;
  if Id.NodeType = 'exprDot' then Id:= Id.ChildByField('rhs');
  if Id.IsNull or (Id.NodeType <> 'identifier') then Exit;
  if not AOracle.TypeAt(Integer(Id.StartPoint.Row) + 1, Utf8ByteColToCharCol(ASource, Id.StartByte, Id.StartPoint.Column) + 1, NodeText(Id, ASource), Leaf, Via) then Exit;
  P:= Pos('<', Leaf);
  if P > 0 then Leaf:= Copy(Leaf, 1, P - 1);
  for Root in ARoots do
    if SameText(Leaf, Root) or AOracle.ClassDescends(Leaf, Root) then Exit;
  Result:= AOracle.ClassDescends(Leaf, 'TObject');
end;
function TStoreTypeOracle.ClassDescends(const AClassLeaf, AAncestorLeaf: string): Boolean;
begin
  if FStore = nil then Exit(False);
  if FReader = nil then
  begin
    OpenLib;
    { with the file, two classes of one name are told apart by its uses clause }
    FReader:= TExprTypeReader.Create(FStore, FLib, FFileId, if FFileId > 0 then TAstParseCache.Get(FStore.GetFilePath(FFileId)).Src else nil);
  end;
  Result:= FReader.Descends(AClassLeaf, AAncestorLeaf) = tdYes;
end;

function TStoreTypeOracle.IsProjectConstant(const AName: string): Boolean;
begin
  Result:= False;
  if FStore = nil then Exit;
  for var S: TSymbol in BareInReach(FStore, FFileId, FStore.FindSymbolsByExactName(AName)) do
  begin
    Result:= S.Kind in [skEnumValue, skConstDecl];
    if not Result then Exit;
  end;
end;

function TStoreTypeOracle.NamesOnlyValues(const AName: string): Boolean;
begin
  Result:= False;
  OpenLib;
  for var Store: ISymbolStore in [FStore, FLib] do
    if Assigned(Store) then
      for var S: TSymbol in Store.FindSymbolsByExactName(AName) do
      begin
        if S.Kind in [skClass, skInterface, skRecord, skEnum, skTypeAlias, skClassRef, skForm] then Exit(False);
        Result:= True;
      end;
end;

{ Opens the library index when it was handed over as an opener. }
procedure TStoreTypeOracle.OpenLib;
begin
  if Assigned(FLib) or not Assigned(FOpener) then Exit;
  FLib   := FOpener();
  FOpener:= nil;
end;

const
  { a type that IS a dynamic array as written, white space removed; a static array[0..3] of is none }
  DYN_ARRAY_TYPE_RX = '^(packed)?arrayof|^(System\.)?TArray(<|$)|^(System\.)?(SysUtils\.)?TBytes$';
  MAX_ARRAY_ALIAS_HOPS = 4;

function TStoreTypeOracle.IsDynamicArray(const ALeaf: string): Boolean;

  { Every type named AName that the file AHome can mean leads to a dynamic array, and there is one. }
  function Leads(const AName: string; AHome: Int64; AHops: Integer): Boolean;
  begin
    if TRegEx.IsMatch(TRegEx.Replace(AName, '\s', ''), DYN_ARRAY_TYPE_RX, [roIgnoreCase]) then Exit(True);
    Result:= False;
    if (AName = '') or (AHops = 0) then Exit;
    for var Store: ISymbolStore in [FStore, FLib] do
      if Assigned(Store) then
      begin
        var Named: TArray<TSymbol>:= Store.FindSymbolsByExactName(LeafOfTypeName(AName));
        if Store = FStore then Named:= InReach(FStore, AHome, Named);
        for var S: TSymbol in Named do
        begin
          if S.Kind in [skClass, skInterface, skRecord, skClassRef] then Exit(False);
          if S.Kind <> skTypeAlias then Continue;
          if not Leads(S.Signature, if Store = FStore then S.FileId else IN_LIBRARY, AHops - 1) then Exit(False);
          Result:= True;
        end;
      end;
  end;

begin
  OpenLib;
  Result:= Leads(ALeaf, FFileId, MAX_ARRAY_ALIAS_HOPS);
end;

function TStoreTypeOracle.IsMetaclass(const ALeaf: string): Boolean;

  function Answer(const AStore: ISymbolStore; out AKnown: Boolean): Boolean;
  begin
    Result:= False;
    AKnown:= False;
    if AStore = nil then Exit;
    var Named: TArray<TSymbol>:= AStore.FindSymbolsByExactName(ALeaf);
    if AStore = FStore then Named:= InReach(FStore, FFileId, Named);
    for var S: TSymbol in Named do
      case S.Kind of
        skClassRef:
        begin
          AKnown:= True;
          Result:= True;
        end;
        skClass, skInterface, skRecord:
        begin
          AKnown:= True;
          Exit(False);
        end;
      end;
  end;

var
  Known: Boolean;
begin
  Result:= Answer(FStore, Known);
  if Known then Exit;
  OpenLib;
  Result:= Answer(FLib, Known);
end;

function TStoreTypeOracle.IsRecord(const ALeaf: string): Boolean;

  function Answer(const AStore: ISymbolStore; out AKnown: Boolean): Boolean;
  begin
    Result:= False;
    AKnown:= False;
    if AStore = nil then Exit;
    var Named: TArray<TSymbol>:= AStore.FindSymbolsByExactName(ALeaf);
    if AStore = FStore then Named:= InReach(FStore, FFileId, Named);
    for var S: TSymbol in Named do
      if S.Kind in [skClass, skInterface, skRecord, skClassRef] then
      begin
        AKnown:= True;
        Result:= S.Kind = skRecord;
        if not Result then Exit;
      end;
  end;

var
  Known: Boolean;
begin
  Result:= Answer(FStore, Known);
  if Known then Exit;
  OpenLib;
  Result:= Answer(FLib, Known);
end;

function CreateStoreTypeOracle(const AStore: ISymbolStore; AFileId: Int64; const ALibStore: ISymbolStore): ITypeOracle;
begin
  if (AStore = nil) or (AFileId <= 0) then Exit(nil);
  Result:= TStoreTypeOracle.Create(AStore, AFileId, ALibStore, nil);
end;

function CreateStoreTypeOracle(const AStore: ISymbolStore; AFileId: Int64; const ALibOpener: TFunc<ISymbolStore>): ITypeOracle;
begin
  if (AStore = nil) or (AFileId <= 0) then Exit(nil);
  Result:= TStoreTypeOracle.Create(AStore, AFileId, nil, ALibOpener);
end;

type
  { Per-scope declaration tables for ONE TQueryRule.Run (X-23, 2026-10-26).

    #declared-type? walks from a capture to every enclosing scope and asks
    "is this name declared here?". Answered by scanning the scope's children
    per match, that is O(children) per match: on a routine body of n
    statements each matched `X + n` paid for the whole block, O(n^2) per file
    (2k lines 11.7 s, 4k 40.8 s, 10k 252 s of `lint` / LSP didOpen). This
    builds each scope's table once, from one cursor walk, and answers every
    later question from it.

    Keyed by the node's identity (tree-sitter subtree id + start byte), so it
    is valid for ONE tree only -- Run creates and frees it around one cursor
    execution and never shares it. Not thread-safe; it never needs to be. }
  TDeclScopeCache = class
  strict private
    FScopes: TObjectDictionary<string, TDictionary<string, TArray<TScopeDecl>>>;
    FOracle: ITypeOracle;
    FFilePath: string;
    FRawSource: TBytes;
    class procedure AddNames(AMap: TDictionary<string, TArray<TScopeDecl>>; const ADecl: TTSNode;
      const ASource: TBytes; AEndByte: UInt32; AIsInline: Boolean); static;
    class procedure AddResult(AMap: TDictionary<string, TArray<TScopeDecl>>; const AHeader: TTSNode; const ASource: TBytes); static;
    class function Build(const AScope: TTSNode; const ASource: TBytes): TDictionary<string, TArray<TScopeDecl>>; static;
  public
    constructor Create;
    destructor Destroy; override;
    function Find(const AScope: TTSNode; const ASource: TBytes; const AName: string;
      ABeforeByte: UInt32; out AType: string): Boolean;
    { O2: the oracle of this Run, or nil. Rides on the per-Run cache because that is already
      handed to every predicate. }
    property Oracle: ITypeOracle read FOracle write FOracle;
    { 2.6 FPFIX26-2: the path of this Run's file and its bytes before the preprocessor blanked inactive branches. }
    property FilePath: string read FFilePath write FFilePath;
    property RawSource: TBytes read FRawSource write FRawSource;
  end;

constructor TDeclScopeCache.Create;
begin
  inherited Create;
  FScopes:= TObjectDictionary<string, TDictionary<string, TArray<TScopeDecl>>>.Create([doOwnsValues]);
end;

destructor TDeclScopeCache.Destroy;
begin
  FScopes.Free;
  inherited Destroy;
end;

{ Records every `identifier` directly under ADecl (`A, B: T` carries two; the
  type sits inside its own `type` node, so it is never mistaken for a name)
  under its lowercased text, in declaration order. }
class procedure TDeclScopeCache.AddNames(AMap: TDictionary<string, TArray<TScopeDecl>>; const ADecl: TTSNode;
  const ASource: TBytes; AEndByte: UInt32; AIsInline: Boolean);
var
  D   : TScopeDecl       ;
  Id  : TTSNode          ;
  Key : string           ;
  Prev: TArray<TScopeDecl>;
begin
  D.TypeText:= DeclTypeText(ADecl, ASource);
  D.EndByte := AEndByte;
  D.IsInline:= AIsInline;
  for Id in NamedChildrenOf(ADecl) do
    if Id.NodeType = 'identifier' then
    begin
      Key:= LowerCase(NodeText(Id, ASource));
      if AMap.TryGetValue(Key, Prev) then AMap[Key]:= Prev + [D]
      else AMap.Add(Key, [D]);
    end;
end;

{ Records the variable Result of the function AHeader heads. A header without a result type is a procedure, whose body may
  name the Result of the routine around it, or the short header of a function: nothing is recorded for either. }
class procedure TDeclScopeCache.AddResult(AMap: TDictionary<string, TArray<TScopeDecl>>; const AHeader: TTSNode; const ASource: TBytes);
begin
  if AHeader.ChildByField('type').IsNull then Exit;
  var D: TScopeDecl:= Default(TScopeDecl);
  D.TypeText:= DeclTypeText(AHeader, ASource);
  AMap.AddOrSetValue('result', [D]);
end;

{ The declarations among the direct children of AScope, in child order.
  Var sections (`declVars` > `declVar`) count wherever they sit; a routine's
  header contributes its `declArgs` and, for a function, the name Result with
  the type of the header (2.9); inline vars (`varDef`, and the
  `varAssignDef` lhs of an `assignment`) count only inside a `block` or a
  `statements` list (try, finally, except, repeat), or straight under a `case`
  or `exceptionElse` (their else arm has no node of its own), tagged
  IsInline with the END of the statement that declares them. A nested
  routine is a child of its parent's `defProc`, but its own locals are never
  visited here: they are not in scope for the parent. }
class function TDeclScopeCache.Build(const AScope: TTSNode; const ASource: TBytes): TDictionary<string, TArray<TScopeDecl>>;
var
  IsBlock: Boolean;
  Child  : TTSNode;
  Sub    : TTSNode;
  Args   : TTSNode;
  Kind   : string ;
begin
  Result:= TDictionary<string, TArray<TScopeDecl>>.Create;
  IsBlock:= MatchStr(AScope.NodeType, ['block', 'statements', 'case', 'exceptionElse']);
  if AScope.NodeType = 'lambda' then AddResult(Result, AScope, ASource);
  for Child in NamedChildrenOf(AScope) do
  begin
    Kind:= Child.NodeType;
    if Kind = 'declVars' then
    begin
      for Sub in NamedChildrenOf(Child) do
        if Sub.NodeType = 'declVar' then AddNames(Result, Sub, ASource, 0, False);
    end
    else if Kind = 'declProc' then
    begin
      Args:= Child.ChildByField('args');
      if not Args.IsNull then
        for Sub in NamedChildrenOf(Args) do
          if Sub.NodeType = 'declArg' then AddNames(Result, Sub, ASource, 0, False);
      if AScope.NodeType = 'defProc' then AddResult(Result, Child, ASource);
    end
    else if IsBlock then
    begin
      Sub:= Child;
      if Kind = 'assignment' then Sub:= Child.ChildByField('lhs');
      if (not Sub.IsNull) and ((Sub.NodeType = 'varDef') or (Sub.NodeType = 'varAssignDef')) then
        AddNames(Result, Sub, ASource, Child.EndByte, True);
    end;
  end; // for
end;

{ True, with AType set, when AScope's direct children declare AName in a way
  that is in scope at ABeforeByte; the FIRST such declaration in child order
  wins. An inline var counts only when its statement ENDS at or before
  ABeforeByte -- it is not in scope above its declaration. AType is '' for an
  untyped inline var. The scope's table is built on its first question. }
function TDeclScopeCache.Find(const AScope: TTSNode; const ASource: TBytes; const AName: string;
  ABeforeByte: UInt32; out AType: string): Boolean;
var
  Key : string                                  ;
  Map : TDictionary<string, TArray<TScopeDecl>> ;
  Hits: TArray<TScopeDecl>                      ;
  D   : TScopeDecl                              ;
begin
  AType:= '';
  Key:= Format('%p:%d', [AScope.id, AScope.StartByte]);
  if not FScopes.TryGetValue(Key, Map) then
  begin
    Map:= Build(AScope, ASource);
    FScopes.Add(Key, Map);
  end;
  if Map.TryGetValue(LowerCase(AName), Hits) then
    for D in Hits do
      if (not D.IsInline) or (D.EndByte <= ABeforeByte) then
      begin
        AType:= D.TypeText;
        Exit(True);
      end;
  Result:= False;
end;

{ The leaf of the type the oracle knows for the identifier ANode, by its position; False with no oracle or no row. }
function OracleTypeOf(const ANode: TTSNode; const ASource: TBytes; ACache: TDeclScopeCache; out AType: string): Boolean;
var
  Via: string;
begin
  AType:= '';
  Result:= Assigned(ACache.Oracle) and not ANode.IsNull and (ANode.NodeType = 'identifier')
    and ACache.Oracle.TypeAt(Integer(ANode.StartPoint.Row) + 1, Utf8ByteColToCharCol(ASource, ANode.StartByte, ANode.StartPoint.Column) + 1,
      NodeText(ANode, ASource), AType, Via);
end;

{ The type of the identifier ANode: as written in the innermost scope that declares it (white space removed), else the leaf
  the oracle knows for its position. False when neither says one. }
function TypeOfIdentifier(const ANode: TTSNode; const ASource: TBytes; ACache: TDeclScopeCache; out AType: string): Boolean;
var
  Name: string ;
  Cur : TTSNode;
begin
  AType:= '';
  Result:= False;
  if ANode.IsNull or (ANode.NodeType <> 'identifier') then Exit;
  Name:= NodeText(ANode, ASource);
  Cur:= ANode.Parent;
  while not Cur.IsNull do
  begin
    if ACache.Find(Cur, ASource, Name, ANode.StartByte, AType) then
    begin
      if AType <> '' then Exit(True);
      Break; { an untyped inline var: the oracle may know what the source does not show }
    end;
    Cur:= Cur.Parent;
  end;
  { O2: nothing typed in the declared scopes (a field, a global of another unit, an inline var):
    ask the oracle by the identifier's position. No oracle = False, as before. }
  Result:= OracleTypeOf(ANode, ASource, ACache, AType);
end;

{ (#declared-type? @ident "regex") -- 2026-10-14, pchar-arithmetic.

  True when the identifier captured by @ident is declared, in a scope the
  source itself shows, with a type whose text (whitespace removed) matches the
  case-insensitive regex. The walk goes from the capture outwards: each
  enclosing `block` (inline vars declared above the use), each enclosing
  routine (its var sections and parameters), then the unit's own var
  sections. The INNERMOST declaration wins, so a nested routine's local
  shadows its parent's.

  Anything it cannot SEE answers False: a field, a global from another unit,
  a `with` member, an untyped inline var (`var P := Expr`). That is a
  deliberate choice of silence over a guess -- the rule this was written for
  (pchar-arithmetic) used to guess from a `P` prefix and reported
  `PRows := PRows + [Row]` on a TArray. Malformed arguments pass, like every
  predicate here.

  ACache answers each scope's "declared here?" from a table built once per
  scope (X-23): without it every match re-scanned every enclosing scope and
  the rule was quadratic in the routine's length. }
function DeclaredTypeMatches(const ANode: TTSNode; const ASource: TBytes; const ATypeRx: string;
  ACache: TDeclScopeCache): Boolean;
var
  Ty: string;
begin
  Result:= False;
  if not TypeOfIdentifier(ANode, ASource, ACache, Ty) then Exit;
  try
    Result:= TRegEx.IsMatch(Ty, ATypeRx, [roIgnoreCase]);
  except  { a malformed rule regex answers "no match", never aborts the scan }
    on ERegularExpressionError do Result:= False;
  end;
end;

{ ALevels array dimensions taken off the type text ATypeText (white space removed): 'arrayofarrayofX', 1 -> 'arrayofX';
  'array[0..3,0..1]ofX', 1 -> 'array[0..1]ofX'. '' when the text does not show that many. }
function ElementTypeText(const ATypeText: string; ALevels: Integer): string;
const
  RX_OPEN  = '^(?:packed)?arrayof(.+)$';
  RX_FIXED = '^(?:packed)?array\[([^\]]+)\]of(.+)$';
  RX_TARRAY = '^(?:System\.)?TArray<(.+)>$';
begin
  Result:= ATypeText;
  var OneOpen: TRegEx:= TRegEx.Create(RX_OPEN, [roIgnoreCase, roSingleLine]);
  var OneFixed: TRegEx:= TRegEx.Create(RX_FIXED, [roIgnoreCase, roSingleLine]);
  var OneGeneric: TRegEx:= TRegEx.Create(RX_TARRAY, [roIgnoreCase, roSingleLine]);
  for var I: Integer:= 1 to ALevels do
  begin
    var Fixed: TMatch:= OneFixed.Match(Result);
    if Fixed.Success then
    begin
      var Bounds: string:= Fixed.Groups[1].Value;
      var Comma: Integer:= Bounds.IndexOf(',');
      Result:= if Comma < 0 then Fixed.Groups[2].Value else Format('array[%s]of%s', [Bounds.Substring(Comma + 1), Fixed.Groups[2].Value]);
      Continue;
    end;
    var Inner: TMatch:= OneOpen.Match(Result);
    if not Inner.Success then Inner:= OneGeneric.Match(Result);
    if not Inner.Success then Exit('');
    Result:= Inner.Groups[1].Value;
  end;
end;

{ The number of indexes in ANode, a subscript: A[I] 1, A[I, J] and A[I][J] 2. ABase: what is indexed. }
function IndexCount(const ANode: TTSNode; out ABase: TTSNode): Integer;
begin
  Result:= 0;
  ABase:= ANode;
  while not ABase.IsNull and (ABase.NodeType = 'exprSubscript') do
  begin
    var Args: TTSNode:= ABase.ChildByField('args');
    if not Args.IsNull then
      for var Arg: TTSNode in NamedChildrenOf(Args) do
        if Arg.NodeType <> 'comment' then Inc(Result);
    ABase:= ABase.ChildByField('entity');
  end;
end;

{ The type of AValue without its indexes: a name, a member (A.B: the type of B) or the call of either. ALevels: the number of
  indexes behind it. False when nobody knows the type. }
function TypeOfValue(const AValue: TTSNode; const ASource: TBytes; ACache: TDeclScopeCache; out AType: string; out ALevels: Integer): Boolean;
begin
  var Node: TTSNode;
  ALevels:= IndexCount(AValue, Node);
  var IsCall: Boolean:= not Node.IsNull and (Node.NodeType = 'exprCall');
  if IsCall then Node:= Node.ChildByField('entity');
  { a member and a routine are not names of the scope: a local that happens to be called the same says nothing about them }
  if not Node.IsNull and (Node.NodeType = 'exprDot') then Result:= OracleTypeOf(Node.ChildByField('rhs'), ASource, ACache, AType)
  else if IsCall then Result:= OracleTypeOf(Node, ASource, ACache, AType)
  else Result:= TypeOfIdentifier(Node, ASource, ACache, AType);
end;

{ (#not-variant? @expr), boolean-comparison-true, and (#not-boolean? @expr), not-comparison-precedence -- 2.12. Passes unless the
  type of @expr is known to be one of ATypes; an element of a Variant array or of a property of that type is one, too. Malformed
  arguments pass. }
function EvalNotOfType(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>; ACache: TDeclScopeCache;
  const ATypes: array of string): Boolean;
const
  OP_CAPTURE = 2; // the operator + one capture
begin
  if (Length(AArgs) <> OP_CAPTURE) or not AArgs[1].IsCapture then Exit(True);
  var Ty: string;
  var Levels: Integer;
  Result:= not TypeOfValue(ResolveCaptureNode(AMatch, AArgs[1].CaptureIndex), ASource, ACache, Ty, Levels)
    or not MatchText(Ty, ATypes);
end;

{ (#not-dynamic-array? @expr) -- 2.7 FPHARV27-B, nil-comparison. Passes unless the value of @expr is PROVEN a dynamic array:
  a name, a member (A.B: the type of B) or the call of either, whose type is written in scope or known to the oracle, and
  (2.9) an element of such an array when the type text itself shows the inner array. Anything else -- a cast, an element
  of an alias type, a name of unknown type, no index -- passes, so the rule reports as before.
  Malformed arguments pass, like every predicate here. }
function EvalNotDynamicArray(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>;
  ACache: TDeclScopeCache): Boolean;
const
  OP_CAPTURE = 2; // the operator + one capture
var
  Ty   : string ;
  Known: Boolean;
begin
  Result:= True;
  if (Length(AArgs) <> OP_CAPTURE) or not AArgs[1].IsCapture then Exit;
  var Levels: Integer;
  Known:= TypeOfValue(ResolveCaptureNode(AMatch, AArgs[1].CaptureIndex), ASource, ACache, Ty, Levels);
  if Known and (Levels > 0) then
  begin
    Ty:= ElementTypeText(Ty, Levels);
    Known:= Ty <> '';
  end;
  if not Known then Exit;
  Result:= not (TRegEx.IsMatch(Ty, DYN_ARRAY_TYPE_RX, [roIgnoreCase]) or (Assigned(ACache.Oracle) and ACache.Oracle.IsDynamicArray(Ty)));
end;
function DeclaredTypeAt(const ARoot: TTSNode; const ASource: TBytes; AByte: UInt32;
  const AName: string; out AType: string): Boolean;
var
  Cur  : TTSNode        ;
  Kid  : TTSNode        ;
  Found: Boolean        ;
  Cache: TDeclScopeCache;
begin
  AType:= '';
  Result:= False;
  if ARoot.IsNull or (AName = '') then Exit;
  { descend to the innermost named node holding AByte }
  Cur:= ARoot;
  repeat
    Found:= False;
    for Kid in NamedChildrenOf(Cur) do
    begin
      if (Kid.StartByte <= AByte) and (AByte < Kid.EndByte) then
      begin
        Cur:= Kid;
        Found:= True;
        Break;
      end;
    end;
  until not Found;
  Cache:= TDeclScopeCache.Create;
  try
    while not Cur.IsNull do
    begin
      if Cache.Find(Cur, ASource, AName, AByte, AType) then Exit(AType <> '');
      Cur:= Cur.Parent;
    end;
  finally
    Cache.Free;
  end;
end;

function DeclaredInRoutine(const ARoot: TTSNode; const ASource: TBytes; AByte: UInt32;
  const AName: string; out AType: string): Boolean;
var
  Cur  : TTSNode        ;
  Kid  : TTSNode        ;
  Path : TArray<TTSNode>;
  Found: Boolean        ;
  Cache: TDeclScopeCache;
begin
  AType:= '';
  Result:= False;
  if ARoot.IsNull or (AName = '') then Exit;
  Cur:= ARoot;
  Path:= nil;
  repeat
    Found:= False;
    for Kid in NamedChildrenOf(Cur) do
      if (Kid.StartByte <= AByte) and (AByte < Kid.EndByte) then
      begin
        Cur:= Kid;
        Found:= True;
        { from the outermost routine on: what lies outside of it is the unit's }
        if (Length(Path) > 0) or (Cur.NodeType = 'defProc') then Path:= Path + [Cur];
        Break;
      end;
  until not Found;
  Cache:= TDeclScopeCache.Create;
  try
    for var I: Integer:= High(Path) downto 0 do
      if Cache.Find(Path[I], ASource, AName, AByte, AType) then Exit(True);
  finally
    Cache.Free;
  end;
end;
function EvalDeclaredType(const AMatch: TTSQueryMatch; const ASource: TBytes;
  const AArgs: TArray<TPredicateArg>; ACache: TDeclScopeCache; ANegate: Boolean = False): Boolean;
const
  OP_CAPTURE_RX = 3; // the operator + one capture + the regex
  CAP_ARG       = 1;
  RX_ARG        = 2;
begin
  if (Length(AArgs) <> OP_CAPTURE_RX) or not AArgs[CAP_ARG].IsCapture or AArgs[RX_ARG].IsCapture then Exit(True);
  Result:= DeclaredTypeMatches(ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex), ASource,
    AArgs[RX_ARG].StringValue, ACache) <> ANegate;
end;

{ (#oracle-via? @cap "regex") / (#not-oracle-via? @cap "regex") -- O2.
  The positive form passes when the oracle knows the identifier at @cap and the way it got its
  type (decl, member, result, ctor, cast, inline) matches the regex. The negative form passes
  in every other case: no oracle, no row, not an identifier. That is the degradation rule:
  a rule that uses the negative form behaves as before whenever the fact is missing. }
{ (#not-declared-var? @cap) -- 1.67 TAILS167. Passes unless the identifier at @cap is a VARIABLE the
  source declares in a scope that encloses it: an inline var of an enclosing block (declared above the
  use), a var section or parameter of an enclosing routine, or the unit's own var sections -- exactly
  the scopes TDeclScopeCache indexes (a const section is not one of them, so a constant passes).
  Written for prefer-case: a case label must be a constant, so `if N = DefProc .. else if N = UseProc`
  over local variables is no case statement. Anything the scan cannot see (a field, a global of
  another unit, a with member) passes, so the rule keeps reporting what it reported before; the
  index oracle is not asked (it knows types, not whether a name is a constant). Malformed arguments
  pass, like every predicate here. }
{ 2.8 PREC28-B: True when AUse stands in a method of a class of this file that declares AName as a field. Below a with block
  the name may be a member of the with object, so the answer is no.
  AMembers: a property or a method of the class counts too. }
function IsOwnField(const AUse: TTSNode; const ASource: TBytes; const AName: string; AMembers: Boolean = False): Boolean;

  function DeclaredIn(const ANode: TTSNode; const AClass: string): Boolean;
  begin
    Result:= False;
    if ANode.NodeType = 'defProc' then Exit;
    if (ANode.NodeType = 'declField') or (AMembers and MatchStr(ANode.NodeType, ['declProp', 'declProc'])) then
    begin
      for var Part: TTSNode in NamedChildrenOf(ANode) do
        if (Part.NodeType = 'identifier') and SameText(NodeText(Part, ASource), AName) then
        begin
          var Up: TTSNode:= ANode.Parent;
          while not Up.IsNull and (Up.NodeType <> 'declType') do
            Up:= Up.Parent;
          Exit(not Up.IsNull and SameText(NodeText(Up.ChildByField('name'), ASource), AClass));
        end;
      Exit;
    end;
    for var Kid: TTSNode in NamedChildrenOf(ANode) do
      if DeclaredIn(Kid, AClass) then Exit(True);
  end;

begin
  Result:= False;
  var Owner: string:= '';
  var Cur: TTSNode:= AUse;
  while not Cur.Parent.IsNull do
  begin
    Cur:= Cur.Parent;
    if Cur.NodeType = 'with' then Exit;
    if Cur.NodeType = 'defProc' then
    begin
      var Head: TArray<string>:= NodeText(Cur.ChildByField('header').ChildByField('name'), ASource).Split(['.']);
      if Length(Head) > 1 then Owner:= Head[High(Head) - 1];
    end;
  end;
  Result:= (Owner <> '') and DeclaredIn(Cur, Owner);
end;

{ AInterface: a variable of the unit's own interface section, or a field of the class, counts as declared too. Only #declared-var? asks for it: the rules on
  #not-declared-var? keep what they reported. }
function EvalNotDeclaredVar(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>;
  ACache: TDeclScopeCache; AInterface: Boolean = False): Boolean;
const
  OP_CAPTURE = 2; // the operator + one capture
  CAP_ARG    = 1;
var
  Node: TTSNode;
  Cur : TTSNode;
  Name: string ;
  Ty  : string ;
begin
  Result:= True;
  if (Length(AArgs) <> OP_CAPTURE) or not AArgs[CAP_ARG].IsCapture then Exit;
  Node:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
  if Node.IsNull or (Node.NodeType <> 'identifier') then Exit;
  Name:= NodeText(Node, ASource);
  Cur:= Node.Parent;
  while not Cur.IsNull do
  begin
    if ACache.Find(Cur, ASource, Name, Node.StartByte, Ty) then Exit(False);
    if AInterface and (Cur.NodeType = 'implementation') then
      for var Kid: TTSNode in NamedChildrenOf(Cur.Parent) do
        if (Kid.NodeType = 'interface') and ACache.Find(Kid, ASource, Name, Node.StartByte, Ty) then Exit(False);
    Cur:= Cur.Parent;
  end;
  if AInterface and IsOwnField(Node, ASource, Name) then Result:= False;
end;

{ Does the qualifier AText stand for a unit the file uses, for the file's own unit, or for a type the file declares? A used unit counts by
  its last names too: `Classes` for System.Classes. }
function QualifiesType(const AFrom: TTSNode; const ASource: TBytes; const AText: string): Boolean;

  function Holds(const ANode: TTSNode): Boolean;
  begin
    if ANode.NodeType = 'defProc' then Exit(False);
    if ANode.NodeType = 'moduleName' then
    begin
      var Name: string:= NodeText(ANode, ASource);
      Exit(SameText(Name, AText) or EndsText('.' + AText, Name));
    end;
    if (ANode.NodeType = 'declType') and SameText(NodeText(ANode.ChildByField('name'), ASource), AText) then Exit(True);
    for var Kid: TTSNode in NamedChildrenOf(ANode) do
      if Holds(Kid) then Exit(True);
    Result:= False;
  end;

begin
  var Root: TTSNode:= AFrom;
  while not Root.Parent.IsNull do
    Root:= Root.Parent;
  Result:= Holds(Root);
end;

{ (#may-name-type? @cap) -- 2.12 EMPTYARGS312. Passes when the expression at @cap can be the name of a type: a plain or generic name that
  is no variable, parameter, field, property or method of the file and that the oracle does not know as a class reference; a dotted
  name only behind a used unit or a type of the file. Written for is-not-operator: `X is not C` takes no class reference. Malformed
  arguments pass, like every predicate here. }
function EvalMayNameType(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>; ACache: TDeclScopeCache): Boolean;  // dl:ok too-many-exit-points@89d0 -- REVIEWED 2026-12-29 EMPTYARGS312: one guard clause per kind of name
const
  OP_CAPTURE = 2; // the operator + one capture
  CAP_ARG    = 1;
var
  Ty: string;
begin
  if (Length(AArgs) <> OP_CAPTURE) or not AArgs[CAP_ARG].IsCapture then Exit(True);
  var Node: TTSNode:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
  if Node.IsNull or (Node.NodeType = 'typerefTpl') then Exit(True);
  if Node.NodeType = 'typerefDot' then Exit(QualifiesType(Node, ASource, NodeText(Node.ChildByField('lhs'), ASource)));
  if (Node.NodeType <> 'identifier') or not EvalNotDeclaredVar(AMatch, ASource, AArgs, ACache, True) then Exit(False);
  if IsOwnField(Node, ASource, NodeText(Node, ASource), True) then Exit(False);
  if OracleTypeOf(Node, ASource, ACache, Ty) and ACache.Oracle.IsMetaclass(Ty) then Exit(False);
  Result:= not Assigned(ACache.Oracle) or not ACache.Oracle.NamesOnlyValues(NodeText(Node, ASource));
end;

{ Appends to AValues the value text of every `declConst` named AName at or below ANode, '' for a const whose
  value is not one single expression. A const holds no declConst of its own, so the walk does not enter one. }
procedure CollectConstValues(const ANode: TTSNode; const ASource: TBytes; const AName: string; AValues: TList<string>);
begin
  if ANode.NodeType = 'declConst' then
  begin
    var Nm: TTSNode:= ANode.ChildByField('name');
    if Nm.IsNull or not SameText(NodeText(Nm, ASource), AName) then Exit;
    var Dv: TTSNode:= ANode.ChildByField('defaultValue');
    var Txt: string:= if Dv.IsNull then '' else Trim(NodeText(Dv, ASource));
    if StartsStr('=', Txt) then Txt:= Trim(Copy(Txt, 2, MaxInt));
    AValues.Add(Txt);
    Exit;
  end;
  for var Kid: TTSNode in NamedChildrenOf(ANode) do
    CollectConstValues(Kid, ASource, AName, AValues);
end;

{ (#value-match? @cap "regex") -- 1.70 DFMROUTE. Passes when the VALUE at @cap matches the regex: a literal's own
  text, or -- for an identifier -- the value of the constant of that name the same file declares (any `const`
  section, any depth). When the file declares the name more than once, every declaration must match. An
  identifier that names no const of this file (a variable, parameter, field, another unit's const) and any
  other node kind fail, so a rule using it stays silent on what it cannot read. Written for the Sonar
  crypto rules: `const KEY_BITS = 512; ... DH_generate_parameters_ex(pDh, KEY_BITS, ..)`. Put it LAST in a
  pattern: it walks the tree. Malformed arguments pass, like every predicate here. }
function EvalValueMatch(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>): Boolean;
const
  OP_CAPTURE_RX = 3; // the operator + one capture + the regex
  CAP_ARG       = 1;
  RX_ARG        = 2;
begin
  if (Length(AArgs) <> OP_CAPTURE_RX) or not AArgs[CAP_ARG].IsCapture or AArgs[RX_ARG].IsCapture then Exit(True);
  Result:= False;
  var Node: TTSNode:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
  if Node.IsNull then Exit;
  var Values: TList<string>:= TList<string>.Create;
  try
    if Node.NodeType = 'identifier' then
    begin
      var Root: TTSNode:= Node;
      while not Root.Parent.IsNull do
        Root:= Root.Parent;
      CollectConstValues(Root, ASource, NodeText(Node, ASource), Values);
    end
    else if (Node.NodeType = 'literalNumber') or (Node.NodeType = 'literalString') then
      Values.Add(NodeText(Node, ASource));
    if Values.Count = 0 then Exit;
    try
      for var V: string in Values do
        if not TRegEx.IsMatch(V, AArgs[RX_ARG].StringValue) then Exit;
      Result:= True;
    except  // dl:ok bare-except@79dc -- REVIEWED 2026-12-18 DFMROUTE: a malformed rule regex answers no match, never aborts the scan (same as match?)
      Result:= False;
    end;
  finally
    Values.Free;
  end;
end;

{ (#in-scope-text? @cap "routine"|"unit" "regex") / (#not-in-scope-text? ...) -- 2.5 FPFIX25-5. Passes (#in-) when the
  SOURCE TEXT of the scope around the capture matches the regex: "routine" = the nearest enclosing routine body (defProc), "unit" =
  the whole file. A capture outside a routine under "routine" does not match. Born for rules that must stand down on a fact
  stated elsewhere in the same routine (Password := '' beside OSAuthent := 'Yes') or in the same unit (a DUnitX test unit).
  Put it LAST in a pattern: it reads the scope text. A malformed rule regex answers no match; malformed arguments pass, like every
  predicate here. }
function EvalScopeText(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>; ANegate: Boolean): Boolean;
const
  OP_SCOPE_RX = 4; // the operator + one capture + the scope + the regex
  CAP_ARG     = 1;
  SCOPE_ARG   = 2;
  RX_ARG      = 3;
begin
  if (Length(AArgs) <> OP_SCOPE_RX) or not AArgs[CAP_ARG].IsCapture or AArgs[SCOPE_ARG].IsCapture or AArgs[RX_ARG].IsCapture then Exit(True);
  var Scope: TTSNode:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
  if Scope.IsNull then Exit(True);
  if SameText(AArgs[SCOPE_ARG].StringValue, 'routine') then
    while (not Scope.IsNull) and (Scope.NodeType <> 'defProc') do
      Scope:= Scope.Parent
  else
    while not Scope.Parent.IsNull do
      Scope:= Scope.Parent;
  var Hit: Boolean:= False;
  if not Scope.IsNull then
    try
      Hit:= TRegEx.IsMatch(NodeText(Scope, ASource), AArgs[RX_ARG].StringValue);
    except
      on ERegularExpressionError do Hit:= False;  // a malformed rule regex answers no match, never aborts the scan
    end;
  Result:= Hit <> ANegate;
end;

{ AText with every comment and (when AStrings) every string literal blanked; the length does not change. }
function BlankNonCode(const AText: string; AStrings: Boolean): string;  // dl:ok boolean-flag-parameter@5d8b -- REVIEWED 2026-12-24 KNOWN26: one scan, the flag only widens what it blanks; two routines would repeat the token pattern
const
  TOKENS = '''(?:[^''\r\n]|'''')*''|\{[^}]*\}|\(\*[\s\S]*?\*\)|//[^\r\n]*';
begin
  Result:= AText;
  for var M: TMatch in TRegEx.Matches(AText, TOKENS) do
    if AStrings or not M.Value.StartsWith('''') then
      for var K: Integer:= M.Index to M.Index + M.Length - 1 do Result[K]:= ' ';
end;

{ (#not-in-receiver-text? @stmt "regex") -- 2.6 KNOWN26. The receiver form of #not-in-scope-text? @stmt "routine": passes unless a
  statement of the same routine that matches the regex can be about the SAME object as @stmt (an assignment to <object>.Params...,
  <object>.Password). Born for empty-db-password: OSAuthent := 'Yes' on ANOTHER connection of the routine silenced this one.
  Same object = the statement names it; or either of them names no object (a with block); or one statement of the routine
  names both (P := Conn.Params; Conn.Params.Assign(List)). In doubt the rule stays silent. Comments are not read. Put it LAST in a pattern; a
  malformed rule regex answers no match; malformed arguments pass. }
function EvalNotInReceiverText(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>): Boolean;
const
  OP_CAPTURE_RX = 3;
  CAP_ARG       = 1;
  RX_ARG        = 2;
  { the object before .Params / .Password / .ConnectionString: the last operand of the text, without Self and any cast around it }
  OBJECT_RX     = '(?i)(?:\bself\s*\.\s*)?\b(?!self\b)([a-z_]\w*(?:\s*\.\s*(?!params\b|password\b|pwd\b|dbpassword\b|osauthent\b|connectionstring\b|values\b|add\b)[a-z_]\w*)*)\s*\.\s*'
    + '(?:params|password|pwd|dbpassword|osauthent|connectionstring|values|add)\b';

  function ObjectIn(const AStatement: string): string;
  begin
    var M: TMatch:= TRegEx.Match(AStatement, OBJECT_RX);
    Result:= if M.Success and not MatchText(M.Groups[1].Value, ['params', 'values', 'connectionstring']) then M.Groups[1].Value else '';
  end;

  function Names(const AStatement, AObject: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(AStatement, '(?i)(?<![\w.])(?:self\s*\.\s*)?' + TRegEx.Escape(AObject) + '\b');
  end;

begin
  if (Length(AArgs) <> OP_CAPTURE_RX) or not AArgs[CAP_ARG].IsCapture or AArgs[RX_ARG].IsCapture then Exit(True);
  var Stmt: TTSNode:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
  if Stmt.IsNull then Exit(True);
  var Scope: TTSNode:= Stmt;
  while (not Scope.IsNull) and (Scope.NodeType <> 'defProc') do
    Scope:= Scope.Parent;
  if Scope.IsNull then Exit(True);
  var Own: string:= ObjectIn(BlankNonCode(NodeText(Stmt, ASource), True));
  var Text: string:= BlankNonCode(NodeText(Scope, ASource), False);
  var Code: string:= BlankNonCode(Text, True); { same offsets; a ';' inside a connection string ends no statement }
  var Body: TMatch:= TRegEx.Match(Code, '(?i)\bbegin\b'); { a declaration "var A, B: TFDConnection" names both and links nothing }
  var Links: string:= if Body.Success then Code.Substring(Body.Index - 1) else Code;
  var HeadRx: TRegEx:= TRegEx.Create('(?i);|\b(?:begin|then|else|do|try|finally|except|repeat|of)\b');
  Result:= True;
  try
    for var Hit: TMatch in TRegEx.Matches(Text, AArgs[RX_ARG].StringValue) do
    begin
      var Before: string:= Code.Substring(0, Hit.Index - 1);
      var Heads: TMatchCollection:= HeadRx.Matches(Before);
      if Heads.Count > 0 then Before:= Before.Substring(Heads[Heads.Count - 1].Index + Heads[Heads.Count - 1].Length - 1);
      var Tail: string:= Code.Substring(Hit.Index - 1).Split([';'])[0];
      var Other: string:= ObjectIn(Before + Tail);
      if (Own = '') or (Other = '') or SameText(Own, Other) or Names(Before + Tail, Own) then Exit(False);
      for var Linked: string in Links.Split([';']) do
        if Names(Linked, Own) and Names(Linked, Other) then Exit(False);
    end;
  except
    on ERegularExpressionError do Result:= True; { a malformed rule regex answers no match, never aborts the scan }
  end;
end;

function EvalOracleVia(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>;
  ACache: TDeclScopeCache; ANegate: Boolean): Boolean;
const
  OP_CAPTURE_RX = 3;
  CAP_ARG       = 1;
  RX_ARG        = 2;
var
  Node: TTSNode;
  Leaf: string ;
  Via : string ;
  Hit : Boolean;
begin
  if (Length(AArgs) <> OP_CAPTURE_RX) or not AArgs[CAP_ARG].IsCapture or AArgs[RX_ARG].IsCapture then Exit(True);
  Hit:= False;
  Node:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
  if (ACache.Oracle <> nil) and (not Node.IsNull) and (Node.NodeType = 'identifier') then
  try
    Hit:= ACache.Oracle.TypeAt(Integer(Node.StartPoint.Row) + 1, Utf8ByteColToCharCol(ASource, Node.StartByte, Node.StartPoint.Column) + 1,
      NodeText(Node, ASource), Leaf, Via) and TRegEx.IsMatch(Via, AArgs[RX_ARG].StringValue);
  except { a malformed rule regex answers no match, never aborts the scan }
    on ERegularExpressionError do Hit:= False;
  end;
  Result:= Hit <> ANegate;
end;

{ The class a routine implementation belongs to, from its dotted header name:
  `TWorker.Execute` -> `TWorker`, `TOuter.TInner.Run` -> `TInner`, `TBox<T>.Put` -> `TBox`.
  '' for a plain routine. The nearest enclosing dotted routine wins (an anonymous method
  inside a method belongs to the method's class). }
function EnclosingClassLeaf(const ANode: TTSNode; const ASource: TBytes): string;
var
  Cur : TTSNode;
  Nm  : TTSNode;
  Txt : string ;
  Cut : Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  Cur:= ANode.Parent;
  while not Cur.IsNull do
  begin
    if Cur.NodeType = 'defProc' then
    begin
      Nm:= Cur.ChildByField('header').ChildByField('name');
      if not Nm.IsNull then
      begin
        Txt:= NodeText(Nm, ASource);
        Cut:= Pos('<', Txt);
        if Cut > 0 then Txt:= Copy(Txt, 1, Cut - 1) + Copy(Txt, Pos('>', Txt) + 1, MaxInt);
        Cut:= LastDelimiter('.', Txt);
        if Cut > 1 then
        begin
          Txt:= Copy(Txt, 1, Cut - 1);
          Exit(Copy(Txt, LastDelimiter('.', Txt) + 1, MaxInt));
        end;
      end;
    end;
    Cur:= Cur.Parent;
  end;
end;

{ 2.8: a record receiver answers like a metaclass, its constructor fills the variable in place.
  (#not-metaclass-receiver? @recv) -- passes unless the capture's declared or indexed type is a
  metaclass, whose `.Create` really does allocate: an inline `class of T`, a `T = class of`
  in this source, TClass, a classref symbol the oracle finds, or with no index answer a name
  of the `T*Class` convention (TComponentClass) that is not a known class. No type at all passes. }
function EvalNotMetaclassReceiver(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>;  // dl:ok too-many-exit-points@def5 -- REVIEWED 2026-11-06: guard clauses, each one the answer for one way a receiver can be a metaclass or unknown
  ACache: TDeclScopeCache): Boolean;
const
  OP_CAPTURE_NAME = 2;
  CAP_ARG         = 1;
var
  Node: TTSNode;
  Name: string ;
  Ty  : string ;
  Via : string ;
  Cur : TTSNode;
begin
  Result:= True;
  if (Length(AArgs) < OP_CAPTURE_NAME) or (not AArgs[CAP_ARG].IsCapture) then Exit;
  Node:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
  if Node.IsNull or (Node.NodeType <> 'identifier') then Exit;
  Name:= NodeText(Node, ASource);
  Ty  := '';
  Cur := Node.Parent;
  while (Ty = '') and not Cur.IsNull do
  begin
    if ACache.Find(Cur, ASource, Name, Node.StartByte, Ty) and (Ty = '') then Break;
    Cur:= Cur.Parent;
  end;
  if (Ty = '') and (ACache.Oracle <> nil)
     and not ACache.Oracle.TypeAt(Integer(Node.StartPoint.Row) + 1, Utf8ByteColToCharCol(ASource, Node.StartByte, Node.StartPoint.Column) + 1, Name, Ty, Via) then Ty:= '';
  if Ty = '' then Exit;
  if ContainsText(Ty, 'class of') then Exit(False);
  var Leaf: string:= Ty.Substring(Ty.LastIndexOf('.') + 1);
  if SameText(Leaf, 'TClass') then Exit(False);
  if ACache.Oracle <> nil then
  begin
    if ACache.Oracle.IsMetaclass(Leaf) or ACache.Oracle.IsRecord(Leaf.Split(['<'])[0]) then Exit(False);
    if ACache.Oracle.ClassDescends(Leaf, 'TObject') then Exit;
  end;
  if TRegEx.IsMatch(TEncoding.UTF8.GetString(ASource), '\b' + TRegEx.Escape(Leaf.Split(['<'])[0]) + '\s*(<[^>=]*>)?\s*=\s*(class\s+of|(packed\s+)?record)\b', [roIgnoreCase]) then Exit(False);
  if (ACache.Oracle = nil) and EndsText('Class', Leaf) then Exit(False);
end;

{ (#enclosing-class-descends? @cap "TThread") / (#not-enclosing-class-descends? @cap "TThread")
  -- O2. The positive form passes only when the oracle PROVES the class of the routine that
  encloses @cap descends from the named ancestor. The negative form passes otherwise (no
  oracle, a plain routine, an unknown or disproved ancestry). }
function EvalEnclosingDescends(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>;
  ACache: TDeclScopeCache; ANegate: Boolean): Boolean;
const
  OP_CAPTURE_NAME = 3;
  CAP_ARG         = 1;
  NAME_ARG        = 2;
var
  Cls: string ;
  Hit: Boolean;
begin
  if (Length(AArgs) <> OP_CAPTURE_NAME) or not AArgs[CAP_ARG].IsCapture or AArgs[NAME_ARG].IsCapture then Exit(True);
  Hit:= False;
  if ACache.Oracle <> nil then
  begin
    Cls:= EnclosingClassLeaf(ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex), ASource);
    Hit:= (Cls <> '') and ACache.Oracle.ClassDescends(Cls, AArgs[NAME_ARG].StringValue);
  end;
  Result:= Hit <> ANegate;
end;

{ (#not-own-field? @cap) -- 2.8 PREC28-B. Passes unless the identifier at @cap is a field of the class the routine belongs to
  (a tab sheet, a button): no constant, so no case label. }
function EvalNotOwnField(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>): Boolean;
begin
  Result:= True;
  if (Length(AArgs) < 2) or not AArgs[1].IsCapture then Exit;
  var Name: TTSNode:= ResolveCaptureNode(AMatch, AArgs[1].CaptureIndex);
  if not Name.IsNull and (Name.NodeType = 'identifier') then Result:= not IsOwnField(Name, ASource, NodeText(Name, ASource));
end;

{ (#not-enclosing-text? @cap "loop" "regex") / (#not-enclosing-text? @cap "header" "regex") -- 2.8 PREC28-B. Passes unless
  the text of a loop around @cap, or the header of a routine around it, matches the regex: a loop that repaints on purpose,
  a routine that is handed a task. "block" (2.9) looks at the nearest begin..end around @cap only. }
function EvalNotEnclosingText(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>): Boolean;
const
  ARGS_NEEDED = 4;  { op + @cap + kind + regex }
begin
  Result:= True;
  if (Length(AArgs) < ARGS_NEEDED) or not AArgs[1].IsCapture then Exit;
  var Up: TTSNode:= ResolveCaptureNode(AMatch, AArgs[1].CaptureIndex);
  var Loops: Boolean:= SameText(AArgs[2].StringValue, 'loop');
  if SameText(AArgs[2].StringValue, 'block') then
  begin
    while not Up.IsNull and (Up.NodeType <> 'block') do Up:= Up.Parent;
    Exit(Up.IsNull or not TRegEx.IsMatch(NodeText(Up, ASource), AArgs[High(AArgs)].StringValue));
  end;
  while not Up.IsNull do
  begin
    var Part: TTSNode:= Default(TTSNode);
    if Loops and MatchStr(Up.NodeType, ['for', 'foreach', 'while', 'repeat']) then Part:= Up
    else if not Loops and (Up.NodeType = 'defProc') then Part:= Up.ChildByField('header');
    if not Part.IsNull and TRegEx.IsMatch(NodeText(Part, ASource), AArgs[High(AArgs)].StringValue) then Exit(False);
    Up:= Up.Parent;
  end;
end;

{ (#not-in-closure? @cap) -- 2.8 PREC28-B. Passes when @cap stands in no anonymous method: the caller that gets such a body
  decides on which thread it runs (Parallel.Async, TTask.Run, CreateAnonymousThread). }
function EvalNotInClosure(const AMatch: TTSQueryMatch; const AArgs: TArray<TPredicateArg>): Boolean;
begin
  Result:= True;
  if (Length(AArgs) < 2) or not AArgs[1].IsCapture then Exit;
  var Up: TTSNode:= ResolveCaptureNode(AMatch, AArgs[1].CaptureIndex);
  while not Up.IsNull do
  begin
    if Up.NodeType = 'lambda' then Exit(False);
    Up:= Up.Parent;
  end;
end;

{ (#declared-class-descends? @cls "TForm" "TFrame") / (#not-declared-class-descends? @cls "TForm" "TFrame")
  -- DEBTAIL24. @cls is a declClass; its own name is the name of the declType that holds it. The positive
  form passes only when the oracle PROVES that class descends from at least one named ancestor, following
  the whole chain (a form deriving from a project base form is found). The negative form passes otherwise
  (no oracle, no proof), so a run with no index fires exactly as before. }
function EvalDeclaredClassDescends(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>;
  ACache: TDeclScopeCache; ANegate: Boolean): Boolean;
const
  MIN_ARGS = 3;  { op + @cap + at least one ancestor name }
  CAP_ARG  = 1;
  FIRST_NAME_ARG = 2;
var
  Cur: TTSNode;
  Nm : TTSNode;
  Cls: string ;
  Hit: Boolean;
begin
  if (Length(AArgs) < MIN_ARGS) or not AArgs[CAP_ARG].IsCapture then Exit(True);
  Hit:= False;
  if ACache.Oracle <> nil then
  begin
    Cur:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
    while not Cur.IsNull and (Cur.NodeType <> 'declType') do Cur:= Cur.Parent;
    if not Cur.IsNull then
    begin
      Nm := Cur.ChildByField('name');
      Cls:= NodeText(Nm, ASource);
      if Cls.Contains('<') then Cls:= Copy(Cls, 1, Pos('<', Cls) - 1);
      Cls:= Copy(Cls, LastDelimiter('.', Cls) + 1, MaxInt);
      if (not Nm.IsNull) and (Cls <> '') then
        for var I: Integer:= FIRST_NAME_ARG to High(AArgs) do
          if (not AArgs[I].IsCapture) and ACache.Oracle.ClassDescends(Cls, AArgs[I].StringValue) then
          begin
            Hit:= True;
            Break;
          end;
    end;
  end;
  Result:= Hit <> ANegate;
end;

const
  { EvalShape picks by position }
  SHAPE_PREDICATES: array[0..7] of string = ('not-self-named-case?', 'not-cursor-reset?', 'not-test-double?',
    'not-conditional-body?', 'not-normal-inherited?', 'not-fixed-length-loop?', 'not-test-tally?', 'not-console-program?');

{ 2.6 FPFIX26-2, 2.7 FPHARV27-A: the eight predicates whose question DRagLint.Lint.QueryShapes answers. Each one is the negative form: it
  passes, and the rule fires, unless the shape is proven harmless. Malformed arguments pass, like every predicate here.
    (#not-self-named-case? @case)       the case is a calendar table or gives each number its project constant
    (#not-cursor-reset? @call @dataset) nothing after the Locate needs the found record
    (#not-test-double? @defProc)        test code, and the method is a virtual one or its class implements an interface
    (#not-conditional-body? @node)      the raw text of the node holds a conditional directive
    (#not-normal-inherited? @inherited) message method, form event handler or parameterless constructor
    (#not-fixed-length-loop? @assign)   the source fixes how often every loop around the append runs
    (#not-test-tally? @assign)          test code, and the append stands under an if of its loop
    (#not-console-program? @decl)          a console program }
function EvalShape(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>; ACache: TDeclScopeCache;
  const AOp: string): Boolean;
const
  OP_CAPTURE = 2; // the operator + one capture
  CAP_ARG    = 1;
  NAME_ARG   = 2;
begin
  if (Length(AArgs) < OP_CAPTURE) or not AArgs[CAP_ARG].IsCapture then Exit(True);
  var Node: TTSNode:= ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex);
  if Node.IsNull then Exit(True);
  var Harmless: Boolean;
  case IndexStr(AOp, SHAPE_PREDICATES) of
    0: Harmless:= CaseNamesItsNumbers(Node, ASource,
         function(AName: string): Boolean
         begin
           Result:= (ACache.Oracle <> nil) and ACache.Oracle.IsProjectConstant(AName);
         end);
    1: Harmless:= (Length(AArgs) > NAME_ARG) and AArgs[NAME_ARG].IsCapture
         and OnlyPutsCursorBack(Node, ASource, ResolveCaptureText(AMatch, AArgs[NAME_ARG].CaptureIndex, ASource));
    2: Harmless:= IsTestCode(ASource, ACache.FilePath)
         and (InInterfaceClass(Node, ASource) or InVirtualMethod(Node.ChildByField('body'), ASource));
    3: Harmless:= HoldsConditionalDirective(Node, ACache.RawSource); // dl:ok case-magic-numbers@61bf -- REVIEWED 2026-12-24 FPMERGE26: index into SHAPE_PREDICATES, named there
    4: Harmless:= BareInheritedIsNormal(Node, ASource);              // dl:ok case-magic-numbers@41b2 -- REVIEWED 2026-12-24 FPMERGE26: index into SHAPE_PREDICATES, named there
    5: Harmless:= RunsFixedTimes(Node, ASource);                                       // dl:ok case-magic-numbers@312d -- REVIEWED 2026-12-24 FPHARV27-A: index into SHAPE_PREDICATES, named there
    6: Harmless:= CollectsOnlyMatches(Node) and IsTestCode(ASource, ACache.FilePath); // dl:ok case-magic-numbers@9552 -- REVIEWED 2026-12-24 FPHARV27-A: index into SHAPE_PREDICATES, named there
    7: Harmless:= IsConsoleProgram(ASource);                                       // dl:ok case-magic-numbers@4e9b -- REVIEWED 2026-12-28 OPEN311: index into SHAPE_PREDICATES, named there
    else Harmless:= False;
  end;
  Result:= not Harmless;
end;

{ (#not-harmless? @node "form") / (#not-harmless? @node "form" @other) -- 2.8 PREC28-A. Passes, and the rule fires, unless
  DRagLint.Lint.QueryShapes.IsHarmlessShape proves the named form. Put it LAST in a pattern. Malformed arguments pass, like every predicate here. }
function EvalHarmless(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>; ACache: TDeclScopeCache): Boolean;
const
  CAP_ARG   = 1;
  FORM_ARG  = 2;
  OTHER_ARG = 3;
begin
  if (Length(AArgs) <= FORM_ARG) or not AArgs[CAP_ARG].IsCapture or AArgs[FORM_ARG].IsCapture then Exit(True);
  var Other: string:= if (Length(AArgs) > OTHER_ARG) and AArgs[OTHER_ARG].IsCapture then ResolveCaptureText(AMatch, AArgs[OTHER_ARG].CaptureIndex, ASource) else '';
  Result:= not IsHarmlessShape(AArgs[FORM_ARG].StringValue, ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex), ASource, ACache.RawSource, Other);
end;

{ (#reads-storage? @cap) / (#reads-storage? @cap "no-float") -- 2.7 RULEFIX27, see DRagLint.Analysis.UnitNames.ReadsStorage.
  Malformed arguments pass, like every predicate here. }
function EvalReadsStorage(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>): Boolean;
const
  CAP_ARG = 1;
  OPT_ARG = 2;
begin
  if (Length(AArgs) <= CAP_ARG) or not AArgs[CAP_ARG].IsCapture then Exit(True);
  Result:= ReadsStorage(ResolveCaptureNode(AMatch, AArgs[CAP_ARG].CaptureIndex), ASource, Length(AArgs) > OPT_ARG);
end;

// Evaluate one predicate. Returns True if it passes.
function EvalPredicate(const AMatch: TTSQueryMatch; const ASource: TBytes; const AArgs: TArray<TPredicateArg>;  // dl:ok too-many-exit-points@2d38, cyclomatic-complexity@1aac, cognitive-complexity@5c2c -- REVIEWED 2026-12-27 INT29: now too-many-exit-points 39, cyclomatic-complexity 75, cognitive-complexity 102, more branches of the same kind, the reason stands; REVIEWED 2026-12-25: +1 dispatch line (declared-var?), measured 34 / 69 / 96; REVIEWED 2026-11-21 SLZ-S05: measured 84 (max 65); design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  ACache: TDeclScopeCache): Boolean;
const
  { #in? / #not-in? argument positions: (#in? @cap "nodeType" ["nameRegex"]) }
  CapArg    = 1;
  TypeArg   = 2;
  NameRxArg = 3;
  MinArgs   = 3; { op + @cap + "nodeType" }
  MaxArgs   = 4; { ... + "nameRegex" }
var
  i        : Integer;
  Op       : string ;
  FirstText: string ;
  Other    : string ;
  Pattern  : string ;
begin
  if Length(AArgs) < 1 then Exit(True);
  Op:= if not AArgs[0].IsCapture then AArgs[0].StringValue else '';

  if (Op = 'eq?') or (Op = 'not-eq?') then
  begin
    // (#eq? @cap "literal")  or  (#eq? @cap1 @cap2)
    // Resolve each subsequent arg to a string and compare all-equal.
    if Length(AArgs) < 3 then Exit(True);  // dl:ok magic-literal@e4a7 -- REVIEWED 2026-11-21 SLZ-S05: literal 3; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    FirstText:= if AArgs[1].IsCapture then ResolveCaptureText(AMatch, AArgs[1].CaptureIndex, ASource) else AArgs[1].StringValue;
    Result:= True;
    for i:= 2 to Length(AArgs) - 1 do
    begin
      Other:= if AArgs[i].IsCapture then ResolveCaptureText(AMatch, AArgs[i].CaptureIndex, ASource) else AArgs[i].StringValue;
      if not SamePascalText(FirstText, Other) then
      begin
        Result:= False;
        Break;
      end;
    end;
    if Op = 'not-eq?' then Result:= not Result;
    Exit;
  end; // if

  if (Op = 'match?') or (Op = 'not-match?') then
  begin
    if Length(AArgs) <> 3 then Exit(True);  // dl:ok magic-literal@6c6c -- REVIEWED 2026-11-21 SLZ-S05: literal 3; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if not AArgs[1].IsCapture then Exit(True);
    if AArgs[2].IsCapture then Exit(True);
    FirstText:= ResolveCaptureText(AMatch, AArgs[1].CaptureIndex, ASource);
    Pattern:= AArgs[2].StringValue;
    try
      Result:= TRegEx.IsMatch(FirstText, Pattern);
    except  // dl:ok bare-except@79dc -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
      Result:= False;
    end;
    if Op = 'not-match?' then Result:= not Result;
    Exit;
  end;

  if (Op = 'any-of?') or (Op = 'not-any-of?') then
  begin
    if Length(AArgs) < 3 then Exit(True);  // dl:ok magic-literal@e4a7 -- REVIEWED 2026-11-21 SLZ-S05: literal 3; each literal is self-describing at its single use site (size/count/index in a table-driven check); a named constant adds no meaning
    if not AArgs[1].IsCapture then Exit(True);
    FirstText:= ResolveCaptureText(AMatch, AArgs[1].CaptureIndex, ASource);
    Result:= False;
    for i:= 2 to Length(AArgs) - 1 do
      if (not AArgs[i].IsCapture) and SamePascalText(AArgs[i].StringValue, FirstText) then
      begin
        Result:= True;
        Break;
      end;
    if Op = 'not-any-of?' then Result:= not Result;
    Exit;
  end;

  if (Op = 'in?') or (Op = 'not-in?') then
  begin
    { (#in? @cap "nodeType") or (#in? @cap "nodeType" "nameRegex") -- see
      AncestorNamedLike. Malformed arguments pass, like every other predicate
      here: a directive we cannot read must not silently suppress matches. }
    if (Length(AArgs) < MinArgs) or (Length(AArgs) > MaxArgs) then Exit(True);
    if (not AArgs[CapArg].IsCapture) or AArgs[TypeArg].IsCapture then Exit(True);
    if (Length(AArgs) = MaxArgs) and AArgs[NameRxArg].IsCapture then Exit(True);
    Pattern:= '';
    if Length(AArgs) = MaxArgs then Pattern:= AArgs[NameRxArg].StringValue;
    Result:= AncestorNamedLike(ResolveCaptureNode(AMatch, AArgs[CapArg].CaptureIndex), ASource, AArgs[TypeArg].StringValue, Pattern);
    if Op = 'not-in?' then Result:= not Result;
    Exit;
  end;

  if (Op = 'parent?') or (Op = 'not-parent?') then
  begin
    { (#parent? @cap "nodeType" ["field"]) -- see ParentIsField. The third
      argument is a FIELD name here, not a name regex. Malformed arguments
      pass, as above. }
    if (Length(AArgs) < MinArgs) or (Length(AArgs) > MaxArgs) then Exit(True);
    if (not AArgs[CapArg].IsCapture) or AArgs[TypeArg].IsCapture then Exit(True);
    if (Length(AArgs) = MaxArgs) and AArgs[NameRxArg].IsCapture then Exit(True);
    Pattern:= '';
    if Length(AArgs) = MaxArgs then Pattern:= AArgs[NameRxArg].StringValue;
    Result:= ParentIsField(ResolveCaptureNode(AMatch, AArgs[CapArg].CaptureIndex), AArgs[TypeArg].StringValue, Pattern);
    if Op = 'not-parent?' then Result:= not Result;
    Exit;
  end;

  if (Op = 'reset-in-loop?') or (Op = 'not-reset-in-loop?') then
    Exit(EvalResetInLoop(AMatch, ASource, AArgs, Op = 'not-reset-in-loop?'));

  if (Op = 'declared-numeric?') or (Op = 'not-declared-numeric?') then
    Exit(EvalDeclaredNumeric(AMatch, ASource, AArgs, Op = 'not-declared-numeric?'));
  if (Op = 'in-virtual-method?') or (Op = 'not-in-virtual-method?') then
    Exit(EvalVirtualMethod(AMatch, ASource, AArgs, Op = 'not-in-virtual-method?'));
  if (Op = 'declared-type?') or (Op = 'not-declared-type?') then
    Exit(EvalDeclaredType(AMatch, ASource, AArgs, ACache, Op = 'not-declared-type?'));
  if (Op = 'oracle-via?') or (Op = 'not-oracle-via?') then
    Exit(EvalOracleVia(AMatch, ASource, AArgs, ACache, Op = 'not-oracle-via?'));
  if Op = 'not-metaclass-receiver?' then
    Exit(EvalNotMetaclassReceiver(AMatch, ASource, AArgs, ACache));
  if Op = PREDICATE_READS_STORAGE then Exit(EvalReadsStorage(AMatch, ASource, AArgs));
  if Op = 'not-declared-var?' then
    Exit(EvalNotDeclaredVar(AMatch, ASource, AArgs, ACache));
  if Op = 'may-name-type?' then
    Exit(EvalMayNameType(AMatch, ASource, AArgs, ACache));
  if Op = 'not-dynamic-array?' then
    Exit(EvalNotDynamicArray(AMatch, ASource, AArgs, ACache));
  if Op = 'not-variant?' then
    Exit(EvalNotOfType(AMatch, ASource, AArgs, ACache, ['Variant', 'OleVariant', 'System.Variant', 'System.OleVariant']));
  if Op = 'not-boolean?' then
    Exit(EvalNotOfType(AMatch, ASource, AArgs, ACache, ['Boolean', 'System.Boolean']));
  { (#runtime-length? @x "regex") -- 2.9: the declared type matches the regex, or it is a dynamic array under a name of its own
    (TRows = array of TRow). A fixed array and an unknown type fail. }
  if Op = 'runtime-length?' then
    Exit(EvalDeclaredType(AMatch, ASource, AArgs, ACache) or not EvalNotDynamicArray(AMatch, ASource, Copy(AArgs, 0, 2), ACache));
  { (#declared-var? @cap) -- 2.7, the opposite: passes only for a variable the source declares around the use. A name nobody
    declares here (a property, a global of another unit) fails, so a rule stays silent where a write can run code. }
  if Op = 'declared-var?' then
    Exit(not EvalNotDeclaredVar(AMatch, ASource, AArgs, ACache, True));
  if Op = 'value-match?' then
    Exit(EvalValueMatch(AMatch, ASource, AArgs));
  if SameText(Op, 'in-scope-text?') or SameText(Op, 'not-in-scope-text?') then
    Exit(EvalScopeText(AMatch, ASource, AArgs, SameText(Op, 'not-in-scope-text?')));
  if SameText(Op, 'not-in-receiver-text?') then
    Exit(EvalNotInReceiverText(AMatch, ASource, AArgs));
  if Op = 'not-harmless?' then Exit(EvalHarmless(AMatch, ASource, AArgs, ACache));
  if MatchStr(Op, SHAPE_PREDICATES) then
    Exit(EvalShape(AMatch, ASource, AArgs, ACache, Op));
  if Op = 'not-in-closure?' then Exit(EvalNotInClosure(AMatch, AArgs));
  if Op = 'not-own-field?' then Exit(EvalNotOwnField(AMatch, ASource, AArgs));
  if Op = 'not-enclosing-text?' then Exit(EvalNotEnclosingText(AMatch, ASource, AArgs));
  if (Op = 'enclosing-class-descends?') or (Op = 'not-enclosing-class-descends?') then
    Exit(EvalEnclosingDescends(AMatch, ASource, AArgs, ACache, Op = 'not-enclosing-class-descends?'));
  if (Op = 'declared-class-descends?') or (Op = 'not-declared-class-descends?') then
    Exit(EvalDeclaredClassDescends(AMatch, ASource, AArgs, ACache, Op = 'not-declared-class-descends?'));

  { Unreachable for a loaded rule since v165 LAZYQ: CreateCompiled refuses a query whose
    predicate is not in KNOWN_PREDICATES. Pass, as before, for any other caller. }
  Result:= True;
end; // function

{ 2.0 LINTSPEED: the predicates of one query, decoded once per Run instead of once per match, with each
  #match? regex compiled once. The static TRegEx.IsMatch compiles its pattern on every call, and a rule on
  `(identifier)` or `(comment)` asks once per such node of the unit -- that compile was the bulk of the .scm time.
  Lives inside one Run, so no regex object is ever shared between threads. }
type
  TPlannedPredicate = record
    Args    : TArray<TPredicateArg>;
    IsRegex : Boolean; { #match? / #not-match? on one capture and one literal pattern }
    Negated : Boolean;
    Compiled: Boolean;
    Regex   : TRegEx ;
  end;

  TPredicatePlan = class
  strict private
    FQuery   : TTSQuery                          ;
    FPatterns: TArray<TArray<TPlannedPredicate>> ;
    FDecoded : TArray<Boolean>                   ;
    procedure Decode(APattern: Integer);
    class function RegexPasses(var APred: TPlannedPredicate; const AMatch: TTSQueryMatch; const ASource: TBytes): Boolean; static;
  public
    constructor Create(const AQuery: TTSQuery);
    { Every predicate of AMatch's pattern holds. }
    function Passes(const AMatch: TTSQueryMatch; const ASource: TBytes; ACache: TDeclScopeCache): Boolean;
  end;

constructor TPredicatePlan.Create(const AQuery: TTSQuery);
begin
  inherited Create;
  FQuery:= AQuery;
  SetLength(FPatterns, AQuery.PatternCount);
  SetLength(FDecoded, AQuery.PatternCount);
end;

procedure TPredicatePlan.Decode(APattern: Integer);
const
  REGEX_ARGS = 3; { op, capture, pattern }
var
  Pred: TPlannedPredicate;
  Arg : TPredicateArg    ;
begin
  FDecoded[APattern]:= True;
  Pred:= Default(TPlannedPredicate);
  for var Step: TTSQueryPredicateStep in FQuery.PredicatesForPattern(APattern) do
    if Step.&type = TSQueryPredicateStepTypeDone then
    begin
      if (Length(Pred.Args) = REGEX_ARGS) and not Pred.Args[0].IsCapture and Pred.Args[1].IsCapture and not Pred.Args[2].IsCapture then
      begin
        Pred.Negated:= Pred.Args[0].StringValue = 'not-match?';
        Pred.IsRegex:= Pred.Negated or (Pred.Args[0].StringValue = 'match?');
      end;
      FPatterns[APattern]:= FPatterns[APattern] + [Pred];  // dl:ok index-possibly-out-of-range@ed4a -- REVIEWED 2026-12-20 v200 LINTSPEED: FPatterns and FDecoded have PatternCount entries and APattern / pattern_index come from that query
      Pred:= Default(TPlannedPredicate);
    end
    else
    begin
      Arg:= Default(TPredicateArg);
      Arg.IsCapture:= Step.&type = TSQueryPredicateStepTypeCapture;
      if Arg.IsCapture then Arg.CaptureIndex:= Step.value_id else Arg.StringValue:= FQuery.StringValueForID(Step.value_id);
      Pred.Args:= Pred.Args + [Arg];
    end;
end;

class function TPredicatePlan.RegexPasses(var APred: TPlannedPredicate; const AMatch: TTSQueryMatch; const ASource: TBytes): Boolean;
begin
  try
    if not APred.Compiled then
    begin
      APred.Regex:= TRegEx.Create(APred.Args[2].StringValue);
      APred.Compiled:= True;
    end;
    Result:= APred.Regex.IsMatch(ResolveCaptureText(AMatch, APred.Args[1].CaptureIndex, ASource));
  except
    on ERegularExpressionError do Result:= False; { a malformed rule regex matches nothing, as in EvalPredicate }
  end;
  Result:= Result <> APred.Negated;
end;

function TPredicatePlan.Passes(const AMatch: TTSQueryMatch; const ASource: TBytes; ACache: TDeclScopeCache): Boolean;
begin
  var P: Integer:= AMatch.pattern_index;  // dl:ok index-possibly-out-of-range@8e74 -- REVIEWED 2026-12-20 v200 LINTSPEED: FPatterns and FDecoded have PatternCount entries and APattern / pattern_index come from that query
  if not FDecoded[P] then Decode(P);
  for var I: Integer:= 0 to High(FPatterns[P]) do
    if FPatterns[P][I].IsRegex then
    begin
      if not RegexPasses(FPatterns[P][I], AMatch, ASource) then Exit(False);
    end
    else if not EvalPredicate(AMatch, ASource, FPatterns[P][I].Args, ACache) then Exit(False);
  Result:= True;
end;
function TQueryRule.PossibleIn(const AText: TSourceTextIndex): TArray<Boolean>;
begin
  SetLength(Result, Length(FNeeds));
  var Any: Boolean:= False;
  for var P: Integer:= 0 to High(FNeeds) do
  begin
    Result[P]:= NeedsMet(FNeeds[P], AText);
    Any:= Any or Result[P];
  end;
  if not Any then Result:= nil;
end;

procedure TQueryRule.TakeMatch(const AMatch: TTSQueryMatch; APlan, ADecls: TObject; const ASource, AColSource: TBytes;  // dl:ok too-many-exit-points@80a0 -- REVIEWED 2026-12-20 v200 LINTSPEED: the loop body of Run moved out unchanged; each Exit was a Continue, one per exemption; REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds; REVIEWED 2026-12-23 SELFLZ24: re-hashed after the INT24 merge (TakeMatch grew by 5 lines); reason re-read and unchanged
  const AFilePath: string; AFound: TList<TLintFinding>);
var
  Captures   : TTSQueryCaptureArray;
  Finding    : TLintFinding        ;
  Picked     : TTSNode             ;
  HasWarn    : Boolean             ;
begin
  // v0.3: evaluate predicates before emitting a finding.
  if not TPredicatePlan(APlan).Passes(AMatch, ASource, TDeclScopeCache(ADecls)) then Exit;

  Captures:= AMatch.CapturesArray;
  if Length(Captures) = 0 then Exit;
  // Prefer the capture named @<FWarnCapture>; otherwise pin to the
  // first capture.
  Picked := Captures[0].node;
  HasWarn:= False;
  for var I: Integer:= 0 to High(Captures) do
    if (not HasWarn) and SameText(FQuery.CaptureNameForID(Captures[I].index), FWarnCapture) then
    begin
      Picked := Captures[I].node;
      HasWarn:= True;
    end;

  { Structural exemption (JSON "exclude_if_ancestor"): drop the match when the
    picked node lives inside one of the excluded node kinds. }
  if InExcludedAncestor(Picked) then Exit;
  if (Length(FExcludeParents) > 0) and not Picked.Parent.IsNull then
    for var Ex: string in FExcludeParents do
      if SameText(Picked.Parent.NodeType, Ex) then Exit;
  { Callee exemption (JSON "exclude_if_argument_of"): drop the match when
    it is an argument of a call this rule declares uninteresting. }
  if IsArgumentOfExcludedCallee(Picked, ASource) then Exit;
  if IsPrecededByExcludedText(Picked, Captures, ASource) then Exit;
  if IsFollowedByExcludedText(Picked, ASource) then Exit;
  if IsExcludedFile(AFilePath) then Exit;
  if not HasRequiredAncestor(Picked) then Exit;

  Finding:= Default(TLintFinding);
  Finding.RuleId  := FId;
  Finding.Severity:= FSeverity;
  Finding.FilePath:= AFilePath;
  Finding.Message := FMessage;
  if (FMessageWritable <> '') and not HasReadOnlyFacade(Picked, ASource) then Finding.Message:= FMessageWritable;
  Finding.StartLine:= Integer(Picked.StartPoint.row   ) + 1;
  Finding.StartCol := Utf8ByteColToCharCol(AColSource, Picked.StartByte, Picked.StartPoint.column) + 1; { 1.52 BK-COLS2: character column }
  Finding.EndLine  := Integer(Picked.EndPoint  .row   ) + 1;
  Finding.EndCol   := Utf8ByteColToCharCol(AColSource, Picked.EndByte, Picked.EndPoint.column) + 1;
  if (Length(FFixes) > 0) and not AttachFix(Finding, Captures, ASource) then Exit;
  AFound.Add(Finding);
end;

function TQueryRule.Run(const ARootNode: TTSNode; const ASource: TBytes; const AFilePath: string; const AOracle: ITypeOracle; const AColSource: TBytes; const AText: TSourceTextIndex): TArray<TLintFinding>;
var
  Cursor     : TTSQueryCursor      ;
  Match      : TTSQueryMatch       ;
  FoundList  : TList<TLintFinding> ;
  ProfT0     : Int64               ;
  Profiled   : Boolean             ;
  DeclCache  : TDeclScopeCache     ; { X-23: #declared-type? scope tables, this tree only }
  Plan       : TPredicatePlan      ; { 2.0 LINTSPEED: the decoded predicates of FQuery }
  ColSrc     : TBytes              ; { 1.52 BK-TAILS-ENG: the bytes finding columns are counted on }
  Possible   : TArray<Boolean>     ; { 2.0 LINTSPEED: the patterns this file's text allows; nil = not asked }
begin
  { v165 LAZYQ: a deferred rule compiles here if no batch compiled it first; a failed one reports nothing. }
  if FCompileState = qcsPending then TQueryRuleLoader.CompilePending([Self]);
  if FCompileState <> qcsReady then Exit(nil);
  Possible:= nil;
  if AText <> nil then
  begin
    Possible:= PossibleIn(AText);
    if Possible = nil then Exit(nil); { nothing to report here: the query is not run }
  end;
  ColSrc:= if Length(AColSource) = Length(ASource) then AColSource else ASource;
  { P3 MEASUREMENT. Off unless DRAGLINT_PROFILE is set -- see QueryRuleTimings.
    try/finally rather than a tail call: several Exit paths below would otherwise
    drop the sample, and a per-rule table that silently omits its cheapest-
    looking rules is worse than none. }
  Profiled:= RuleProfileArmed;
  ProfT0:= if Profiled then TStopwatch.GetTimeStamp else 0;
  try
    FoundList:= TList<TLintFinding>.Create;
    Cursor:= TTSQueryCursor.Create;
    DeclCache:= TDeclScopeCache.Create;
    Plan:= TPredicatePlan.Create(FQuery);
    try
      DeclCache.Oracle:= AOracle;
      if DeclCache.Oracle = nil then DeclCache.Oracle:= TQueryTypeOracleScope.Current;
      DeclCache.FilePath:= AFilePath;
      DeclCache.RawSource:= ColSrc;
      Cursor.Execute(FQuery, ARootNode);
      while Cursor.NextMatch(Match) do
        if (Possible = nil) or Possible[Match.pattern_index] then
          TakeMatch(Match, Plan, DeclCache, ASource, ColSrc, AFilePath, FoundList);
      Result:= FoundList.ToArray;
    finally
      Plan.Free;
      DeclCache.Free;
      Cursor.Free;
      FoundList.Free;
    end; // try
  finally
    if Profiled then NoteRuleTicks(FRuleId, TStopwatch.GetTimeStamp - ProfT0);
  end; // try
end; // function

{ TQueryBatch }

const
  { Merged queries per batch. One would need the fewest walks but compiles on one thread; four compile in
    parallel in about the time the rules themselves take. }
  BATCH_GROUPS = 4;
  BATCH_PROFILE_ROW = '(shared tree walk)';

constructor TQueryBatch.Create(const ALanguage: PTSLanguage; const ARules: TArray<TQueryRule>);
begin
  inherited Create;
  for var R: TQueryRule in ARules do
    if R.CompileState = qcsReady then
    begin
      FRules:= FRules + [R];
      FPlans:= FPlans + [TPredicatePlan.Create(R.Query)];
    end;
  SetLength(FGroups, BATCH_GROUPS);
  {$IFDEF CPU32BITS}
  { One by one in a 32-bit process, as in the compile of the rules: each pool thread reserves 64 MB of the 2 GB, and in a scan process of lint-all the
    first file lost its query rules to a thread that could not be created. }
  for var G: Integer:= 0 to BATCH_GROUPS - 1 do BuildGroup(ALanguage, G, BATCH_GROUPS, FGroups[G]);
  {$ELSE}
  TParallel.For(0, BATCH_GROUPS - 1,
    procedure(AGroup: Integer)
    begin
      BuildGroup(ALanguage, AGroup, BATCH_GROUPS, FGroups[AGroup]);
    end);
  {$ENDIF}
end;

destructor TQueryBatch.Destroy;
begin
  for var G: Integer:= 0 to High(FGroups) do FGroups[G].Query.Free;
  for var P: TObject in FPlans do P.Free;
  inherited Destroy;
end;

{ The merged query of rules AFirst, AFirst + AStep, ... and its number tables. Left without a query when the
  merged text does not compile or does not have the sum of the rules' patterns: those rules then run alone. }
procedure TQueryBatch.BuildGroup(const ALanguage: PTSLanguage; AFirst, AStep: Integer; var AGroup: TGroup);
var
  ErrOff : UInt32       ;
  ErrType: TTSQueryError;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  var Merged: TTSQuery:= nil;
  try
    var R: Integer:= AFirst;
    while R <= High(FRules) do
    begin
      Text.Append(FRules[R].FScmText).Append(sLineBreak); { a file may end in a comment }
      for var P: Integer:= 0 to Integer(FRules[R].Query.PatternCount) - 1 do
      begin
        AGroup.RuleOf := AGroup.RuleOf + [R];
        AGroup.LocalOf:= AGroup.LocalOf + [P];
        AGroup.SlotOf := AGroup.SlotOf + [(R - AFirst) div AStep];
      end;
      Inc(R, AStep);
    end;
    if Text.Length = 0 then Exit;
    ErrOff:= 0;
    ErrType:= Default(TTSQueryError);
    Merged:= TTSQuery.Create(ALanguage, Text.ToString, ErrOff, ErrType);
    if (Merged.Query = nil) or (Integer(Merged.PatternCount) <> Length(AGroup.RuleOf)) then Exit;
    R:= AFirst;
    while R <= High(FRules) do
    begin
      var Ids: TArray<Integer>;
      SetLength(Ids, Merged.CaptureCount);
      for var C: Integer:= 0 to High(Ids) do
      begin
        Ids[C]:= -1;
        for var Own: Integer:= 0 to Integer(FRules[R].Query.CaptureCount) - 1 do
          if FRules[R].Query.CaptureNameForID(Own) = Merged.CaptureNameForID(C) then Ids[C]:= Own;
      end;
      AGroup.CapOf:= AGroup.CapOf + [Ids];
      Ids:= nil;
      Inc(R, AStep);
    end;
    AGroup.Query:= Merged;
    Merged:= nil;
  finally
    Merged.Free;
    Text.Free;
  end;
end;

function TQueryBatch.Holds(const ARule: TQueryRule): Boolean;
begin
  for var R: Integer:= 0 to High(FRules) do
    if FRules[R] = ARule then Exit(FGroups[R mod BATCH_GROUPS].Query <> nil);
  Result:= False;
end;

function TQueryBatch.Run(const ARootNode: TTSNode; const ASource: TBytes; const AFilePath: string; const AColSource: TBytes;
  const AText: TSourceTextIndex; const AActive: TArray<TQueryRule>): TArray<TArray<TLintFinding>>;
var
  Possible: TArray<TArray<Boolean>>    ; { per rule: its patterns this file allows; nil = not run here }
  Found   : TArray<TList<TLintFinding>>; { per rule, made on its first match }
  Ticks   : TArray<Int64>              ; { per rule, while profiled }
  Match   : TTSQueryMatch              ;
  Caps    : TTSQueryCaptureArray       ;
begin
  SetLength(Result, Length(AActive));
  SetLength(Possible, Length(FRules));
  SetLength(Found, Length(FRules));
  SetLength(Ticks, Length(FRules));
  var InGroup: array[0..BATCH_GROUPS - 1] of Boolean;
  for var G: Integer:= 0 to BATCH_GROUPS - 1 do InGroup[G]:= False;
  var RuleNo: TArray<Integer>; { per active rule: its index in FRules, -1 = not held }
  SetLength(RuleNo, Length(AActive));
  var Next: Integer:= 0; { both lists are in load order }
  for var A: Integer:= 0 to High(AActive) do
  begin
    RuleNo[A]:= -1;
    for var Step: Integer:= 0 to High(FRules) do
    begin
      var R: Integer:= (Next + Step) mod Length(FRules);  // dl:ok index-possibly-out-of-range@4f75 -- REVIEWED 2026-12-20 v200 LINTSPEED: mod Length(FRules)
      if FRules[R] <> AActive[A] then Continue;
      RuleNo[A]:= R;
      Next:= R + 1;
      Possible[R]:= FRules[R].PossibleIn(AText);
      if Possible[R] <> nil then InGroup[R mod BATCH_GROUPS]:= True;
      Break;
    end;
  end;

  var ColSrc: TBytes:= if Length(AColSource) = Length(ASource) then AColSource else ASource;
  var Profiled: Boolean:= RuleProfileArmed;
  var Start: Int64:= if Profiled then TStopwatch.GetTimeStamp else 0;
  var Cursor: TTSQueryCursor:= TTSQueryCursor.Create;
  var Decls: TDeclScopeCache:= TDeclScopeCache.Create; { one tree, one oracle: shared by the rules }
  try
    Decls.Oracle:= TQueryTypeOracleScope.Current;
    Decls.FilePath:= AFilePath;
    Decls.RawSource:= ColSrc;
    for var G: Integer:= 0 to BATCH_GROUPS - 1 do
    begin
      if not InGroup[G] or (FGroups[G].Query = nil) then Continue;
      Cursor.Execute(FGroups[G].Query, ARootNode);
      while Cursor.NextMatch(Match) do
      begin
        var P: Integer:= Match.pattern_index;
        var R: Integer:= FGroups[G].RuleOf[P];  // dl:ok index-possibly-out-of-range@2745 -- REVIEWED 2026-12-20 v200 LINTSPEED: RuleOf holds indexes of FRules only (BuildGroup)
        var Own: Integer:= FGroups[G].LocalOf[P];
        if (Possible[R] = nil) or not Possible[R][Own] then Continue;
        var T0: Int64:= if Profiled then TStopwatch.GetTimeStamp else 0;
        { the same match in the numbers of the rule's own query }
        Caps:= Match.CapturesArray;
        for var C: Integer:= 0 to High(Caps) do Caps[C].index:= FGroups[G].CapOf[FGroups[G].SlotOf[P]][Caps[C].index];
        Match.pattern_index:= Own;
        if Length(Caps) > 0 then Match.captures:= @Caps[0];
        if Found[R] = nil then Found[R]:= TList<TLintFinding>.Create;
        FRules[R].TakeMatch(Match, FPlans[R], Decls, ASource, ColSrc, AFilePath, Found[R]);
        if Profiled then Inc(Ticks[R], TStopwatch.GetTimeStamp - T0);
      end;
    end;
    for var A: Integer:= 0 to High(AActive) do
      if (RuleNo[A] >= 0) and (Found[RuleNo[A]] <> nil) then Result[A]:= Found[RuleNo[A]].ToArray;
  finally
    for var L: TList<TLintFinding> in Found do L.Free;
    Decls.Free;
    Cursor.Free;
  end;
  if not Profiled then Exit;
  var InRules: Int64:= 0;
  for var R: Integer:= 0 to High(FRules) do
    if Possible[R] <> nil then
    begin
      NoteRuleTicks(FRules[R].RuleId, Ticks[R]);
      Inc(InRules, Ticks[R]);
    end;
  NoteRuleTicks(BATCH_PROFILE_ROW, TStopwatch.GetTimeStamp - Start - InRules);
end;
{ Autofix wave A0: the FIRST fix entry that applies to this match is expanded
  onto the finding. An entry applies when its when_capture (if any) is bound
  and its template expands with no placeholder left over. }
function TQueryRule.AttachFix(var AFinding: TLintFinding; const ACaptures: TTSQueryCaptureArray; const ASource: TBytes): Boolean;
var
  Names: TArray<string>;
  Texts: TArray<string>;
  Fx   : TSidecarFix   ;
  Txt  : string        ;
  i    : Integer       ;
begin
  SetLength(Names, Length(ACaptures));
  SetLength(Texts, Length(ACaptures));
  for i:= 0 to High(ACaptures) do
  begin
    Names[i]:= FQuery.CaptureNameForID(ACaptures[i].index);
    Texts[i]:= NodeText(ACaptures[i].node, ASource);
  end;
  Result:= True;
  for Fx in FFixes do
  begin
    if (Fx.WhenCapture <> '') and (IndexText(Fx.WhenCapture, Names) < 0) then Continue;
    { two-way modernize (1.38): the pattern this entry fixes needs a newer
      compiler than the run targets -- the advice itself is void, drop the match }
    if IsGatedByTarget(Fx.NeedsCompiler, ActiveTargetCompiler) then Exit(False);
    Txt:= '';
    if (Fx.Kind = lfkReplace) and not ExpandFixTemplate(Fx.Template, Names, Texts, Txt) then Continue;
    AFinding.FixKind:= Fx.Kind;
    AFinding.FixText:= Txt;
    AFinding.FixUses:= Fx.UsesUnit;
    Exit;
  end;
end;

{ True when ScmPath sits below a sub-directory (relative to ARulesDir) named `rules`. }
function IsUnderNestedRulesDir(const ARulesDir, AScmPath: string): Boolean;
var
  Rel : string;
  Part: string;
begin
  Result:= False;
  Rel:= ExtractFilePath(ExtractRelativePath(IncludeTrailingPathDelimiter(ARulesDir), AScmPath));
  for Part in Rel.Split([PathDelim]) do
    if SameText(Part, 'rules') then Exit(True);
end; // function

{ TQueryRuleLoader }

{ ENG-START (DTEST0): the process-wide compiled-query cache behind ShareCompiled. Key =
  language pointer + the exact .scm text, so an edited rule is a new entry and never a
  stale hit. The dictionary owns its queries; a rule built from one does not. }
var
  GQueryCache    : TObjectDictionary<string, TTSQuery>;
  GQueryCacheLock: TObject;

function QueryCacheKey(ALanguage: PTSLanguage; const ASource: string): string;
begin
  Result:= IntToHex(NativeUInt(ALanguage)) + #1 + ASource;
end;

{ The cached query for (ALanguage, ASource), or nil. Thread-safe. }
function CachedQuery(ALanguage: PTSLanguage; const ASource: string): TTSQuery;
begin
  Result:= nil;
  TMonitor.Enter(GQueryCacheLock);
  try
    if GQueryCache <> nil then GQueryCache.TryGetValue(QueryCacheKey(ALanguage, ASource), Result);
  finally
    TMonitor.Exit(GQueryCacheLock);
  end;
end;

{ Hands AQuery (compiled, owned by the caller) to the cache and returns the cached
  instance: AQuery itself, or -- when another thread published the same text first --
  that one, with AQuery freed. Thread-safe. }
function PublishQuery(ALanguage: PTSLanguage; const ASource: string; AQuery: TTSQuery): TTSQuery;
begin
  TMonitor.Enter(GQueryCacheLock);
  try
    if GQueryCache = nil then GQueryCache:= TObjectDictionary<string, TTSQuery>.Create([doOwnsValues]);
    var Key: string:= QueryCacheKey(ALanguage, ASource);
    if GQueryCache.TryGetValue(Key, Result) then AQuery.Free  // dl:ok free-of-parameter@1652 -- REVIEWED 2026-12-02 DTEST0: ownership of AQuery moves INTO PublishQuery (documented above it); the only caller overwrites its reference with the returned instance in the same statement
    else
    begin
      GQueryCache.Add(Key, AQuery);
      Result:= AQuery;
    end;
  finally
    TMonitor.Exit(GQueryCacheLock);
  end;
end;

var
  { v165 LAZYQ: serialises CompilePending, so a rule is compiled once even when two linters share it. }
  GCompileLock: TObject;

class function TQueryRuleLoader.LoadDeferred(const ALanguage: PTSLanguage; const ARulesDir: string): TArray<TQueryRule>;
var
  Files  : TArray<string>   ;
  ScmPath: string           ;
  Rule   : TQueryRule       ;
  List   : TList<TQueryRule>;
  Seen   : TDictionary<string, string>;
  FirstAt: string           ;
  Wall   : TStopwatch       ;
begin
  SetLength(Result, 0);
  if not TDirectory.Exists(ARulesDir) then Exit;
  NoteRetiredRuleFiles(ARulesDir);
  Wall:= TStopwatch.StartNew;
  Files:= TDirectory.GetFiles(ARulesDir, '*.scm', TSearchOption.soAllDirectories);
  // Key = rule id + file name: one id may legitimately span several forms (hardcoded-credential
  // const + assignment), but the same id in the same-named file twice is a stray copy.
  TArray.Sort<string>(Files); // deterministic: first path wins a duplicate
  List:= TList<TQueryRule>.Create;
  Seen:= TDictionary<string, string>.Create;
  try
    for ScmPath in Files do
    begin
      // A nested directory named `rules` is an xcopy accident, never a rule folder.
      if IsUnderNestedRulesDir(ARulesDir, ScmPath) then Continue;
      try
        Rule:= TQueryRule.CreateDeferred(ALanguage, TSourceFile.ReadSettings(ScmPath), ScmPath, ChangeFileExt(ScmPath, '.json'));
        if Seen.TryGetValue(Rule.Id + '|' + LowerCase(ExtractFileName(ScmPath)), FirstAt) then
        begin
          Writeln(ErrOutput, Format('  RULE-DUPLICATE-ID %s: %s ignored (already loaded from %s)', [Rule.Id, ScmPath, FirstAt]));
          FreeAndNil(Rule);
          Continue;
        end;
        Seen.Add(Rule.Id + '|' + LowerCase(ExtractFileName(ScmPath)), ScmPath);
        List.Add(Rule);
      except
        on E: ESettingsUnreadable do raise; { 2.7 LOCK27: never lint without a rule the user has }
        on E: Exception do Writeln(ErrOutput, Format('  RULE-LOAD-FAIL %s: %s', [ScmPath, E.Message]));
      end;
    end;
    Result:= List.ToArray;
    if RuleProfileArmed then
      Writeln(ErrOutput, Format('[rule-load] %d rules loaded, compile deferred to first use: wall %.3f s',
        [Length(Result), Wall.Elapsed.TotalSeconds], TFormatSettings.Invariant));
  finally
    Seen.Free;
    List.Free;
  end; // try
end; // function

class procedure TQueryRuleLoader.CompilePending(const ARules: TArray<TQueryRule>);
const
  COMPILE_WORKERS = 8;
var
  Todo    : TArray<TQueryRule>   ;
  Queries : TArray<TTSQuery>     ;
  ErrOffs : TArray<UInt32>       ;
  ErrTypes: TArray<TTSQueryError>;
  Shared  : TArray<Boolean>      ;
  LoadErrs: TArray<string>       ;
  Ticks   : TArray<Int64>        ;
  Wall    : TStopwatch           ;
  Share   : Boolean              ;
  SumTicks: Int64                ;
  Err     : string               ;
begin
  TMonitor.Enter(GCompileLock);
  try
    Todo:= nil;
    for var R: TQueryRule in ARules do
      if R.FCompileState = qcsPending then Todo:= Todo + [R];
    if Length(Todo) = 0 then Exit;
    Wall:= TStopwatch.StartNew;
    { READ + COMPILE IN PARALLEL, ADOPT IN ORDER (lane IPERF, 2026-10-28; deferred to first use
      in v165 LAZYQ). ts_query_new is the whole cost -- 114 queries, ~30 ms each -- and each
      compiles against the read-only language independently, so the compiles fan out over the
      pool. The RULE-LOAD-FAIL messages stay in the serial loop below, in ARules order.
      Guard: tests\autotest\run_rule_load_parallel.ps1. }
    Share:= ShareCompiled; { read once: one batch is all-shared or all-owned }
    SetLength(Queries, Length(Todo));
    SetLength(ErrOffs, Length(Todo));
    SetLength(ErrTypes, Length(Todo));
    SetLength(Shared, Length(Todo));
    SetLength(LoadErrs, Length(Todo));
    SetLength(Ticks, Length(Todo));
    var CompileOne: TProc<Integer>:=
      procedure(AIdx: Integer)
      begin
        var T0: Int64:= TStopwatch.GetTimeStamp;
        try
          var Src: string:= Todo[AIdx].FQuerySource;
          var Lang: PTSLanguage:= Todo[AIdx].FLanguage;
          if Share then Queries[AIdx]:= CachedQuery(Lang, Src);
          if Queries[AIdx] <> nil then Shared[AIdx]:= True
          else
          begin
            Queries[AIdx]:= TTSQuery.Create(Lang, Src, ErrOffs[AIdx], ErrTypes[AIdx]);
            { Only a query that compiled is shared; a failure stays owned and is reported below. }
            if Share and (Queries[AIdx].Query <> nil) then
            begin
              Queries[AIdx]:= PublishQuery(Lang, Src, Queries[AIdx]);
              Shared[AIdx]:= True;
            end;
          end;
        except  // dl:ok try-except-swallowed@e8d3 -- not swallowed: the message is kept in LoadErrs and printed as RULE-LOAD-FAIL in order by the serial loop
          on E: Exception do LoadErrs[AIdx]:= E.Message;
        end;
        Ticks[AIdx]:= TStopwatch.GetTimeStamp - T0;
      end;
    {$IFDEF CPU32BITS}
    { One by one in a 32-bit process: every pool thread reserves the exe's 64 MB stack (MAXSTACKSIZE in drag-lint.dpr),
      so some 26 workers fill the 2 GB address space, thread creation fails, and lint died with EAggregateException or hung. }
    for var Idx: Integer:= 0 to High(Todo) do CompileOne(Idx);
    {$ELSE}
    { 2.12: a few workers that take the next rule. All of them allocate from one memory manager: 32 at once needed three times
      the processor time of one for the same queries. }
    var Taken: Integer:= -1;
    TParallel.For(1, Min(Length(Todo), COMPILE_WORKERS),
      procedure(AWorker: Integer)
      begin
        while True do
        begin
          var Idx: Integer:= TInterlocked.Increment(Taken);
          if Idx > High(Todo) then Break;
          CompileOne(Idx);
        end;
      end);
    {$ENDIF}
    SumTicks:= 0;
    for var I:= 0 to High(Todo) do
    begin
      Inc(SumTicks, Ticks[I]);
      if LoadErrs[I] = '' then Err:= Todo[I].AdoptQuery(Queries[I], ErrOffs[I], ErrTypes[I], not Shared[I])
      else
      begin
        if not Shared[I] then Queries[I].Free;
        Todo[I].AdoptQuery(nil, ErrOffs[I], ErrTypes[I], True);
        Err:= LoadErrs[I];
      end;
      if Err <> '' then Writeln(ErrOutput, Format('  RULE-LOAD-FAIL %s: %s', [Todo[I].SourcePath, Err]));
      Todo[I].PrintWarnings;
    end;
    if RuleProfileArmed then
      Writeln(ErrOutput, Format('[rule-load] %d rules compiled: wall %.3f s, cpu-sum %.3f s',
        [Length(Todo), Wall.Elapsed.TotalSeconds, SumTicks / TStopwatch.Frequency], TFormatSettings.Invariant));
  finally
    TMonitor.Exit(GCompileLock);
  end; // try
end; // procedure

{ RULEESC25: a swallowed .scm string escape or a regex that cannot compile leaves a rule silently dead; stderr, so --json stays clean. }
procedure TQueryRule.PrintWarnings;
begin
  if FWarned then Exit;
  FWarned:= True;
  for var W: TScmWarning in ScmRuleWarnings(FScmText) do
    Writeln(ErrOutput, Format('  RULE-LOAD-WARN %s:%d: rule "%s": %s', [SourcePath, W.Line, Id, W.Message]));
end;

class function TQueryRuleLoader.NeededFor(const ARules: TArray<TQueryRule>; const ARoot: TTSNode; const AText: TSourceTextIndex): TArray<TQueryRule>;
var
  Kinds   : TArray<Boolean>    ;
  Reader  : TScmReader         ;
  Patterns: TArray<TScmPattern>;
begin
  Result:= nil;
  Kinds:= nil;
  for var R: TQueryRule in ARules do
  begin
    var Needed: Boolean:= (R.CompileState <> qcsPending) or not Reader.Read(R.FLanguage, R.FScmText, Patterns);
    if not Needed then
    begin
      if Kinds = nil then Kinds:= KindsBelow(ARoot);
      for var P: TScmPattern in Patterns do Needed:= Needed or (KindsMet(P.Kinds, Kinds) and NeedsMet(P.Needs, AText));
    end;
    if Needed then Result:= Result + [R]
    else R.PrintWarnings;
  end;
  if RuleProfileArmed then
    Writeln(ErrOutput, Format('[rule-load] %d of %d rules cannot match in this file and are not compiled', [Length(ARules) - Length(Result), Length(ARules)]));
end;

class function TQueryRuleLoader.LoadAll(const ALanguage: PTSLanguage; const ARulesDir: string): TArray<TQueryRule>;
var
  All: TArray<TQueryRule>;
begin
  All:= LoadDeferred(ALanguage, ARulesDir);
  try
    CompilePending(All);
  except
    for var R: TQueryRule in All do R.Free;
    raise;
  end; // try
  { Eager contract, unchanged: only rules whose query compiled are returned. }
  Result:= nil;
  for var R: TQueryRule in All do
    if R.CompileState = qcsReady then Result:= Result + [R]
    else R.Free;
end; // function

class function TQueryRuleLoader.CompiledCacheCount: Integer;
begin
  TMonitor.Enter(GQueryCacheLock);
  try
    Result:= if GQueryCache = nil then 0 else GQueryCache.Count;
  finally
    TMonitor.Exit(GQueryCacheLock);
  end;
end;

class procedure TQueryRuleLoader.ClearCompiledCache;
begin
  TMonitor.Enter(GQueryCacheLock);
  try
    FreeAndNil(GQueryCache);
  finally
    TMonitor.Exit(GQueryCacheLock);
  end;
end;

initialization
  GQueryCacheLock:= TObject.Create;
  GCompileLock:= TObject.Create;

finalization
  TQueryRuleLoader.ClearCompiledCache;
  GQueryCacheLock.Free;
  GCompileLock.Free;

end.
