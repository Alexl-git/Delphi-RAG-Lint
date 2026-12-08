unit DRagLint.Diagnostics.ParseCache;

interface

uses
  System.SysUtils, System.Generics.Collections, TreeSitter, TreeSitterLib,  // dl:ok uses-movable-to-implementation@14c9 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  DRagLint.Preprocess, DRagLint.Preprocess.Types;

type
  /// <summary>One parsed source file: raw bytes + the tree-sitter tree. The owning
  /// TAstParseCache frees Tree; consumers must not.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Q.ControlFlow.Emit (DRagLint.Charts.Q.ControlFlow.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnbalancedBeginEnd (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUndeclared (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals (DRagLint.Diagnostics.AstChecks.pas) (+140 more)</para>
  /// <para>Used in units: DRagLint.Charts.Q.ControlFlow, DRagLint.Diagnostics.AstChecks, DRagLint.Diagnostics.BoundsNilChecks, DRagLint.Diagnostics.CloneChecks, DRagLint.Diagnostics.ConcurrencyChecks, DRagLint.Diagnostics.ControlFlowChecks, DRagLint.Diagnostics.DeadCodeChecks, DRagLint.Diagnostics.DeclChecks, DRagLint.Diagnostics.DeclParityChecks, DRagLint.Diagnostics.EnumOrdinalCast (+70 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TParsedFile = record
    { What the parser saw and what every AST rule slices. Since the lint walk
      started preprocessing, this is the PREPROCESSED text: dead branches and
      the directives themselves are blanked to spaces. }
    Src   : TBytes;
    { The bytes as they are ON DISK. Kept because blanking removes the
      DIRECTIVES, so any check that reads directive TEXT out of the source --
      CheckSyntaxErrors.BuildConditionalRanges is the one that does -- must read
      this and not Src, or it sees no conditionals at all. Offsets are identical
      between the two: the preprocessor is offset-preserving by construction. }
    RawSrc: TBytes;
    Tree  : TTSTree;
    { 1.52 BK-COLS2: the byte offset of every line start in RawSrc, filled only when RawSrc holds a
      byte >= $80 -- nil means pure ASCII, where a tree-sitter byte column IS the character column.
      TAstParseCache.CharCol reads it. }
    LineStarts: TArray<Integer>;
  end;

  /// <summary>Process-wide parse-once cache so the many TAstChecker rules reuse one
  /// TTSTree per file instead of each re-reading and re-parsing it.</summary>
  /// <remarks>
  /// Not thread-safe; the lint pipeline is single-threaded per process.
  /// Call Clear between files in a batch to bound memory.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.ApplyLineMarkers.LineIsPreprocessorInactive (DRagLint.CLI.pas), DRagLint.CLI.ConfigureLspLint (DRagLint.CLI.pas), DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.CLI.DoLintTree (DRagLint.CLI.pas) (+272 more)</para>
  /// <para>Used in units: DRagLint.Charts.Q.ControlFlow, DRagLint.CLI, DRagLint.CLI.Unwith, DRagLint.Core.Indexer, DRagLint.Diagnostics.AstChecks, DRagLint.Diagnostics.BoundsNilChecks, DRagLint.Diagnostics.CloneChecks, DRagLint.Diagnostics.ConcurrencyChecks, DRagLint.Diagnostics.ControlFlowChecks, DRagLint.Diagnostics.DeadCodeChecks (+89 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TAstParseCache = class
  strict private
    class var FMap: TDictionary<string, TParsedFile>;
    class var FPreprocess: Boolean;
    class var FProfile   : TDefineProfile;
    class var FProfileSet: Boolean;
    class var FResolver  : TFunc<string, TDefineProfile>;
    class var FIncCtx    : TDictionary<string, TBytes>; { lane INC2: lowercase full .inc path -> includer-context bytes }
    /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TDefineProfile -- Observed: FProfile; FileProfile.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.HostIncludeSites (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.UnresolvedIfs (DRagLint.Diagnostics.ParseCache.pas)</para>
    /// <para>Calls: FResolver</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearIncludeContexts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ProfileFor(const AFile: string): TDefineProfile;
  public
    /// <summary>Lane INC2: makes ApplyPreprocess return ABytes -- the bytes the
    /// preprocessor produced for this include file UNDER ITS INCLUDER'S live defines
    /// (a TPPIncludeSite.Resolved) -- instead of preprocessing the file standalone,
    /// exactly as the indexer parses an .inc in a project run.</summary>
    /// <param name="AIncFile">The include file.</param>
    /// <param name="ABytes">Its includer-context bytes (same length as the file).</param>
    /// <remarks>
    /// Survives Clear (it is not a parse); ClearIncludeContexts drops it. Used
    /// only while preprocessing is enabled. A context whose transcoded length differs
    /// from the file's is ignored (offset identity would break).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.InstallLintIncludeContexts (DRagLint.CLI.pas)</para>
    /// <para>Calls: LowerCase</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearIncludeContexts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetIncludeContext(const AIncFile: string; const ABytes: TBytes);
    /// <summary>Lane INC2: drops every include context SetIncludeContext registered.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.InstallLintIncludeContexts (DRagLint.CLI.pas), DRagLint.CLI.Run (DRagLint.CLI.pas)</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure ClearIncludeContexts;
    /// <summary>Lane INC2: the active, resolved include sites of one host unit,
    /// preprocessed with the profile ApplyPreprocess would use for it, the host's
    /// folder, and ASearchPaths -- the 'defines-only' run the indexer makes.</summary>
    /// <param name="AHostFile">A .pas / .dpr / .dpk file.</param>
    /// <param name="ASearchPaths">The build's absolute search path (may be empty).</param>
    /// <returns>The sites in source order, nested ones included; empty when
    /// preprocessing is off, the file is unreadable or the preprocess raised.</returns>
    /// <remarks>
    /// Never raises (fail-open: no context, the include is linted standalone).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.InstallLintIncludeContexts (DRagLint.CLI.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor, DRagLint.Preprocess.Preprocess/3, DRagLint.Preprocess.Types.NormalizeLoneCR, DRagLint.Preprocess.Types.TPPOptionsDefault</para>
    /// <para>Returns: nil</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor"/>
    /// <seealso cref="DRagLint.Preprocess.Preprocess"/>
    /// <seealso cref="DRagLint.Preprocess.Types.NormalizeLoneCR"/>
    /// <seealso cref="DRagLint.Preprocess.Types.TPPOptionsDefault"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function HostIncludeSites(const AHostFile: string; const ASearchPaths: TArray<string>): TArray<TPPIncludeSite>;
    /// <summary>Lane INC3: the IF / ELSEIF directives of AFile, evaluated in
    /// active code under the profile ApplyPreprocess would use, whose
    /// expression names something the symbol table could not resolve.</summary>
    /// <param name="AFile">A .pas / .dpr / .dpk / .inc file.</param>
    /// <returns>The directives in source order; empty when preprocessing is
    /// off, the file is unreadable or the preprocess raised.</returns>
    /// <remarks>
    /// Never raises. Re-reads and re-preprocesses the file (only the
    /// pp-unresolved-if rule asks).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.PpChecks.TPpChecker.Check (DRagLint.Diagnostics.PpChecks.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor, DRagLint.Preprocess.PreprocessReport, DRagLint.Preprocess.Types.NormalizeLoneCR, DRagLint.Preprocess.Types.TPPOptionsDefault</para>
    /// <para>Returns: nil; Report.Unresolved</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor"/>
    /// <seealso cref="DRagLint.Preprocess.PreprocessReport"/>
    /// <seealso cref="DRagLint.Preprocess.Types.NormalizeLoneCR"/>
    /// <seealso cref="DRagLint.Preprocess.Types.TPPOptionsDefault"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function UnresolvedIfs(const AFile: string): TArray<TPPUnresolvedIf>;
    /// <summary>Installs the per-file profile source ApplyPreprocess consults BEFORE the
    /// process-wide profile from SetPreprocess. nil restores the single profile.</summary>
    /// <param name="AResolver">Returns the profile for a path; an empty Defines array or an
    /// exception means "use the process-wide profile" (fail-open: the fault is swallowed and the
    /// file keeps the pre-C10 treatment).</param>
    /// <remarks>
    /// Does not clear memoised entries (same contract as SetPreprocess). The CLI
    /// installs it once per verb, before the first Get; the LSP installs it at start-up and the
    /// resolver's own cache handles .dproj/.delphilsp.json changes per lookup.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.InstallFileProfileResolver (DRagLint.CLI.pas)</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearIncludeContexts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetProfileResolver(const AResolver: TFunc<string, TDefineProfile>);
    /// <summary>Enables the same preprocessing the INDEX side already does, so the
    /// lint walk stops reporting findings inside branches the compiler never sees.</summary>
    /// <param name="AEnabled">False restores raw-byte parsing (what --no-preprocess asks for).</param>
    /// <param name="AProfile">The define profile; resolve it the way the indexer does.</param>
    /// <remarks>
    /// Mirrors TIndexer.SetPreprocess. Call BEFORE the first Get for a file --
    /// entries are memoized, so flipping this mid-run leaves earlier files parsed
    /// the old way. The CLI sets it once per verb, before any walking starts.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ConfigureLspLint (DRagLint.CLI.pas), DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.CLI.DoUnwith (DRagLint.CLI.pas), DRagLint.Core.Indexer.TIndexer.SetPreprocess (DRagLint.Core.Indexer.pas)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearIncludeContexts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetPreprocess(AEnabled: Boolean; const AProfile: TDefineProfile);
    /// <summary>Applies the configured preprocessing to AUtf8, or returns it unchanged.</summary>
    /// <param name="AUtf8"><!-- drag-lint:auto type -->const TBytes</param>
    /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TBytes -- Observed: NormalizeLoneCR(AUtf8);
    /// Preprocess(Normalised, PpOpts, Sites).</returns>
    /// <remarks>
    /// ONE transform and ONE fail-open path, shared by this cache and by
    /// TLinter -- which deliberately builds its own parser and would otherwise
    /// need a second copy of the same logic. Two copies is how the two lint
    /// entry points would drift into disagreeing about which branches are live,
    /// which is the defect this whole change exists to close.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ApplyLineMarkers.LineIsPreprocessorInactive (DRagLint.CLI.pas), DRagLint.CLI.DoLintTree (DRagLint.CLI.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (DRagLint.Diagnostics.ParseCache.pas), DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.Parse (DRagLint.FieldRepo.DfmReadCalc.pas), DRagLint.LSP.Server.TLSPServer.IdentTreeFor (DRagLint.LSP.Server.pas) (+4 more)</para>
    /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor, DRagLint.Index.IncludeUses.MarkBodyExprIncludes, DRagLint.Index.IncludeUses.MarkUsesListIncludes, DRagLint.Preprocess.Preprocess/3, DRagLint.Preprocess.Types.NormalizeLoneCR, DRagLint.Preprocess.Types.TPPOptionsDefault, ExtractFileExt, LowerCase, MatchText</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor"/>
    /// <seealso cref="DRagLint.Index.IncludeUses.MarkBodyExprIncludes"/>
    /// <seealso cref="DRagLint.Index.IncludeUses.MarkUsesListIncludes"/>
    /// <seealso cref="DRagLint.Preprocess.Preprocess"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ApplyPreprocess(const AUtf8: TBytes; const AFile: string): TBytes;
    /// <summary>Returns the parse-once result for AFile: its raw bytes and tree-sitter tree,
    /// parsing and memoizing on the first call and returning the cached entry thereafter.</summary>
    /// <param name="AFile">Path to the source file; resolved to a normalized full path used as the cache key.</param>
    /// <returns>A TParsedFile whose Tree is nil when AFile is missing or unreadable. The cache owns Tree;
    /// callers must NOT free it (call Clear to release all trees).</returns>
    /// <exception cref="ETreeSitterException"><!-- drag-lint:auto exc -->via TreeSitter.TTSParser.SetLanguage: Failed to set parser language to 0x%p</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.ControlFlow.Emit (DRagLint.Charts.Q.ControlFlow.pas), DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity/2 (DRagLint.Diagnostics.AstChecks.pas) (+149 more)</para>
    /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Diagnostics.ParseCache.LineStartsIfNonAscii, DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess, DRagLint.Diagnostics.ParseCache.tree_sitter_delphi13, Integer, LowerCase, Move, TreeSitter.TTSParser.Create, TreeSitter.TTSParser.Parse, TreeSitter.TTSParser.SetLanguage</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.LineStartsIfNonAscii"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.tree_sitter_delphi13"/>
    /// <seealso cref="TreeSitter.TTSParser.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Get(const AFile: string): TParsedFile;
    /// <summary>The 1-based CHARACTER (UTF-16) column of a tree-sitter point in AFile -- the column a
    /// lint finding reports and every fixer, the LSP and the IDE count in.</summary>
    /// <param name="AFile">The file the point's tree was parsed from (Get's key).</param>
    /// <param name="APoint">A node's StartPoint or EndPoint: 0-based row, 0-based UTF-8 BYTE column.</param>
    /// <returns>APoint.column + 1 on a pure-ASCII file (or one Get cannot read); fewer on a line whose
    /// prefix holds a multi-byte character.</returns>
    /// <remarks>
    /// 1.52 BK-COLS2: tree-sitter reports byte columns, so every AST rule that copied
    /// StartPoint.column into a finding moved its column right by one per extra byte of every non-ASCII
    /// character earlier on the line. Counts on RawSrc (the bytes on disk, transcoded), so a directive the
    /// preprocessor blanked still counts its real characters. Not thread-safe (the cache is not).
    /// Pinned by tests\autotest\run_v152_BK-COLS2.ps1.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits.HandleProc (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.CheckList (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity.Visit (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally.SearchFinally (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection.VisitProcs (DRagLint.Diagnostics.AstChecks.pas) (+102 more)</para>
    /// <para>Calls: Cardinal, DRagLint.Core.Encoding.Utf8ByteColToCharCol, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, Integer</para>
    /// <para>Returns: Integer(APoint.column) + 1; Utf8ByteColToCharCol(PF.RawSrc, Cardinal(PF.LineStarts[Row]) + APoint.column, APoint.column) + 1</para>
    /// <seealso cref="DRagLint.Core.Encoding.Utf8ByteColToCharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CharCol(const AFile: string; const APoint: TTSPoint): Integer;
    /// <summary>The inverse of CharCol: the 1-based UTF-8 BYTE column of the 1-based CHARACTER column ACharCol on
    /// 1-based line ALine of AFile -- for code that walks the tree from a finding's position.</summary>
    /// <param name="AFile">The file (Get's key).</param>
    /// <param name="ALine">1-based line.</param>
    /// <param name="ACharCol">1-based character column (a finding's StartCol).</param>
    /// <returns>ACharCol on a pure-ASCII file or line prefix; larger past a multi-byte character.</returns>
    /// <remarks>
    /// 1.52 BK-COLS2. Not thread-safe (the cache is not).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Fix.V151.Legacy.WithLineOf (DRagLint.Fix.V151.Legacy.pas), DRagLint.Fix.V167.RCF1.ReceiverIsVariable (DRagLint.Fix.V167.RCF1.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.Utf8CharColToByteCol, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get</para>
    /// <para>Returns: ACharCol; Utf8CharColToByteCol(PF.RawSrc, PF.LineStarts[ALine - 1], ACharCol)</para>
    /// <seealso cref="DRagLint.Core.Encoding.Utf8CharColToByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ByteCol(const AFile: string; ALine, ACharCol: Integer): Integer;
    /// <summary>Frees every cached tree and empties the cache. Call between files in a batch to bound
    /// memory, and once at the end of a single-file lint.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoCheckAst (DRagLint.CLI.pas), DRagLint.CLI.DoLint (DRagLint.CLI.pas), DRagLint.CLI.DoLintAll (DRagLint.CLI.pas), DRagLint.CLI.Run (DRagLint.CLI.pas), DRagLint.CLI.Unwith.RunUnwith (DRagLint.CLI.Unwith.pas) (+124 more)</para>
    /// <para>Pure</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearIncludeContexts"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Clear;
  end;

implementation

uses
  System.IOUtils, System.StrUtils, DRagLint.Core.Encoding,
  DRagLint.Index.IncludeUses; { 150 EX3: MarkUsesListIncludes in ApplyPreprocess }

{ DECLARED HERE, NOT IN THE INTERFACE, and that is the point rather than a
  tidiness preference. DRagLint.Parser.Delphi13 already exports this same
  external import from ITS interface, so exporting it here too meant any unit
  that used both got whichever came last in its uses clause -- the exact
  uses-order hazard duplicate-global-decl exists to report, in our own tree.
  Surfaced 2026-08-31 when that rule was widened past ('const','var').
  DRagLint.Diagnostics.AstChecks already declares it in its implementation for
  the same reason; this now matches. Only TAstParseCache.Get uses it. }
function tree_sitter_delphi13: PTSLanguage; cdecl; external 'tree-sitter-delphi13';  // dl:ok method-pascalcase@9995 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)

{ 1.52 BK-COLS2: nil for pure-ASCII bytes (no column needs mapping), else the byte offset of each line start. }
function LineStartsIfNonAscii(const ABytes: TBytes): TArray<Integer>;
const
  LF = 10;
  HIGH_BIT = $80;
begin
  Result:= nil;
  var HasHigh: Boolean:= False;
  for var B: Byte in ABytes do
    if B >= HIGH_BIT then
    begin
      HasHigh:= True;
      Break;
    end;
  if not HasHigh then Exit;
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    L.Add(0);
    for var I: Integer:= 0 to High(ABytes) do
      if ABytes[I] = LF then L.Add(I + 1);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

class function TAstParseCache.CharCol(const AFile: string; const APoint: TTSPoint): Integer;
begin
  Result:= Integer(APoint.column) + 1;
  var PF: TParsedFile:= Get(AFile);
  var Row: Integer:= Integer(APoint.row);
  if (PF.LineStarts = nil) or (Row >= Length(PF.LineStarts)) then Exit;
  Result:= Utf8ByteColToCharCol(PF.RawSrc, Cardinal(PF.LineStarts[Row]) + APoint.column, APoint.column) + 1;
end;

class function TAstParseCache.ByteCol(const AFile: string; ALine, ACharCol: Integer): Integer;
begin
  Result:= ACharCol;
  var PF: TParsedFile:= Get(AFile);
  if (PF.LineStarts = nil) or (ALine < 1) or (ALine > Length(PF.LineStarts)) then Exit;
  Result:= Utf8CharColToByteCol(PF.RawSrc, PF.LineStarts[ALine - 1], ACharCol);
end;

class function TAstParseCache.Get(const AFile: string): TParsedFile;
var
  Key   : string;
  Parser: TTSParser;
  PF    : TParsedFile;
begin
  Key:= LowerCase(TPath.GetFullPath(AFile));
  if FMap = nil then FMap:= TDictionary<string, TParsedFile>.Create;
  if FMap.TryGetValue(Key, Result) then Exit;

  PF.Src := nil;
  PF.Tree:= nil;
  if TFile.Exists(AFile) then
  begin
    // v0.86 (Task 3): transcode ANSI/UTF-16 sources to valid UTF-8 up front.
    // PF.Src is fed to tree-sitter below AND sliced by every AST rule
    // downstream (all assume UTF-8), so transcoding here fixes them all.
    PF.RawSrc:= EnsureUtf8Bytes(TFile.ReadAllBytes(AFile));
    PF.Src   := PF.RawSrc;
    PF.LineStarts:= LineStartsIfNonAscii(PF.RawSrc);
    { THE LINT WALK NOW PREPROCESSES, and before this it never did -- not "with
      the wrong defines", but not at all: Preprocess had three production
      callers and every one was on the index side. So `lint` parsed raw bytes
      and reported code the compiler never compiles. Measured: 592 findings,
      3.7% of ORM3 SERVER's entire lint-all, from ONE file whose 7,074-line body
      sits inside a never-defined IFDEF.

      It also fixes the OPPOSITE and more dangerous direction. The grammar
      handles IFDEF/ELSE itself and unconditionally keeps the FIRST
      branch, so a TAKEN ELSE branch was never linted at all -- silently, with no
      count anywhere going up to say so.

      FAIL-OPEN, matching the indexer (Indexer.pas:948): if preprocessing
      throws, parse the RAW bytes. Findings are kept. The safe direction here is
      noise, never silent suppression.

      Offsets are preserved by construction -- the preprocessor blanks to spaces
      rather than deleting -- so every finding's line/col stays valid and no
      caller needs remapping. }
    PF.Src:= ApplyPreprocess(PF.RawSrc, AFile);
    Parser:= TTSParser.Create;
    try
      Parser.Language:= tree_sitter_delphi13;
      PF.Tree:= Parser.Parse(
        function (AByteIndex: UInt32; APosition: TTSPoint; var ABytesRead: UInt32): TBytes
        var Remaining: Integer;
        begin
          Remaining:= Length(PF.Src) - Integer(AByteIndex);
          if Remaining <= 0 then begin ABytesRead:= 0;
          SetLength(Result, 0);
          Exit; end;
          SetLength(Result, Remaining);
          Move(PF.Src[AByteIndex], Result[0], Remaining);
          ABytesRead:= Remaining;
        end, TTSInputEncoding.TSInputEncodingUTF8);
    finally
      Parser.Free; { the tree outlives the parser }
    end;
  end;
  FMap.Add(Key, PF);
  Result:= PF;
end;

class function TAstParseCache.ApplyPreprocess(const AUtf8: TBytes; const AFile: string): TBytes;
begin
  { LINE-ENDING NORMALISATION FIRST, and BEFORE the early exit below, because it
    must happen whether or not preprocessing is enabled.

    tree-sitter advances its row counter on LF only, so a CR that is not part of
    a CRLF does not start a new line for it -- while Delphi, the RAD Studio IDE,
    VS Code and .NET all treat it as a terminator. Every line reported after such
    a byte is then one lower than the editor shows, which is what makes
    `allow --fix-line N` write its review marker to the WRONG line: the user
    reads N off the report and the marker lands one line off. Gutter icons and
    the Problems panel point at the wrong line for the same reason, and
    review-marker-stale then hashes the wrong line, so markers in such a file can
    never verify.

    THIS IS THE CHOKE POINT FOR BOTH LINT ENTRY POINTS. TLinter builds its own
    TTSParser and does not share this cache, but both call HERE, which is exactly
    why the transform belongs in this function and not in either caller.

    NO EXTRACTOR BUMP. src\diagnostics is outside the hash surface
    (run_extractor_version_guard: src\parser, src\preprocess, src\index), so this
    half ships without a reindex. The indexer's own copy lives in
    DRagLint.Parser.Delphi13.Parse and DOES bill the bump.

    Length-preserving, so every finding's line/col offset stays valid -- the same
    property the preprocessor's blank-to-spaces rule relies on. }
  Result:= NormalizeLoneCR(AUtf8);
  if not (FPreprocess and FProfileSet) then Exit;
  { Lane INC2: an include registered with its includer's context is linted from
    THOSE bytes -- the ones the indexer parsed -- not preprocessed standalone. }
  var Ctx: TBytes;
  if (FIncCtx <> nil) and (AFile <> '') and FIncCtx.TryGetValue(LowerCase(TPath.GetFullPath(AFile)), Ctx) then
  begin
    Ctx:= NormalizeLoneCR(EnsureUtf8Bytes(Ctx));
    if Length(Ctx) = Length(Result) then Exit(Ctx);
  end;
  try
    var PpOpts: TPPOptions:= TPPOptionsDefault;
    PpOpts.Profile    := ProfileFor(AFile);
    PpOpts.IncludeMode:= 'defines-only';
    PpOpts.BaseDir    := TPath.GetDirectoryName(AFile);
    { Preprocess the NORMALISED bytes (Result), never the raw AUtf8 -- passing
      AUtf8 here silently discards the line-ending normalisation above whenever
      preprocessing is enabled, which is the default. Both are the same length,
      so this is not a behaviour change for any file without a lone CR. }
    var Sites: TArray<TPPIncludeSite>;
    var Normalised:= Result;
    Result:= Preprocess(Normalised, PpOpts, Sites);
    { 150 EX3 (EX2 150 row): the indexer's uses-list include patch, applied to the lint / LSP
      parse too. A uses list that is an include directive, with the entries and the `;` in the .inc leaves the host a
      uses clause with no entries once the directive is blanked; the clause then swallows the
      next section and every rule saw a parser-error the indexer never had. Same call, same
      guard as TIndexer.IndexFileBody: Delphi hosts only, same-length patch (offsets kept). }
    if (Length(Sites) > 0) and MatchText(ExtractFileExt(AFile), ['.pas', '.dpr', '.dpk']) then
    begin
      MarkUsesListIncludes(Sites, Normalised, Result);
      MarkBodyExprIncludes(Sites, Normalised, Result); { 1.63 X2: same patch as the indexer }
    end;
  except
    { FAIL-OPEN, matching the indexer (Indexer.pas:948). If preprocessing throws,
      lint the RAW bytes: findings are KEPT. The safe direction here is noise,
      never silent suppression -- a swallowed exception that dropped a file's
      findings would be invisible, and no count anywhere would move. }
    { NORMALISED, not raw: the fallback drops the PREPROCESSING, which is what
      threw, and must not also drop the line-ending normalisation, which cannot
      throw and is what keeps reported lines pointing where the editor does. }
    on E: Exception do Result:= NormalizeLoneCR(AUtf8);
  end;
end;

class function TAstParseCache.ProfileFor(const AFile: string): TDefineProfile;
begin
  Result:= FProfile;
  { LSP C10: the file's own project profile, when a resolver is installed and has one.
    An empty answer or a fault keeps the process-wide profile (the pre-C10 treatment). }
  if Assigned(FResolver) and (AFile <> '') then
    try
      var FileProfile: TDefineProfile:= FResolver(AFile);
      if Length(FileProfile.Defines) > 0 then Result:= FileProfile;
    except
      on E: Exception do Result:= FProfile;
    end;
end;

class procedure TAstParseCache.SetIncludeContext(const AIncFile: string; const ABytes: TBytes);
begin
  if FIncCtx = nil then FIncCtx:= TDictionary<string, TBytes>.Create;
  FIncCtx.AddOrSetValue(LowerCase(TPath.GetFullPath(AIncFile)), ABytes);
end;

class procedure TAstParseCache.ClearIncludeContexts;
begin
  if FIncCtx <> nil then FIncCtx.Clear;
end;

class function TAstParseCache.HostIncludeSites(const AHostFile: string; const ASearchPaths: TArray<string>): TArray<TPPIncludeSite>;
begin
  Result:= nil;
  if not (FPreprocess and FProfileSet) then Exit;
  try
    var PpOpts: TPPOptions:= TPPOptionsDefault;
    PpOpts.Profile    := ProfileFor(AHostFile);
    PpOpts.IncludeMode:= 'defines-only';
    PpOpts.BaseDir    := TPath.GetDirectoryName(AHostFile);
    PpOpts.SearchPaths:= ASearchPaths;
    Preprocess(NormalizeLoneCR(EnsureUtf8Bytes(TFile.ReadAllBytes(AHostFile))), PpOpts, Result);
  except
    on E: Exception do Result:= nil;
  end;
end;

class function TAstParseCache.UnresolvedIfs(const AFile: string): TArray<TPPUnresolvedIf>;
var
  Report: TPPReport;
begin
  Result:= nil;
  if not (FPreprocess and FProfileSet) then Exit;
  try
    var PpOpts: TPPOptions:= TPPOptionsDefault;
    PpOpts.Profile    := ProfileFor(AFile);
    PpOpts.IncludeMode:= 'defines-only';
    PpOpts.BaseDir    := TPath.GetDirectoryName(AFile);
    PreprocessReport(NormalizeLoneCR(EnsureUtf8Bytes(TFile.ReadAllBytes(AFile))), PpOpts, Report);
    Result:= Report.Unresolved;
  except // fail-open by contract: an unreadable file reports no directive
    on E: Exception do Result:= nil;
  end;
end;

class procedure TAstParseCache.SetProfileResolver(const AResolver: TFunc<string, TDefineProfile>);
begin
  FResolver:= AResolver;
end;

class procedure TAstParseCache.SetPreprocess(AEnabled: Boolean; const AProfile: TDefineProfile);
begin
  FPreprocess:= AEnabled;
  FProfile   := AProfile;
  FProfileSet:= True;
  { Entries already parsed keep the treatment they were parsed under, so a
    caller that flips this mid-walk gets a mixture. Clearing here would be worse
    -- it would silently discard trees other rules still hold. The contract is
    "set it before the first Get", and the CLI does. }
end;

class procedure TAstParseCache.Clear;
var PF: TParsedFile;
begin
  if FMap = nil then Exit;
  for PF in FMap.Values do
    if PF.Tree <> nil then PF.Tree.Free;
  FMap.Clear;
end;

end.
