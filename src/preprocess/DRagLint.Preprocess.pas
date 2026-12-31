unit DRagLint.Preprocess;

// PP-Task-4/6: the chunk processor -- the core of tree-sitter-delphi13
// preprocessor/preprocess.js (the preprocess() function). Walks the lexer's
// chunk stream, maintains a defines table + a nested-IF state stack, and emits
// a preprocessed byte buffer where INACTIVE branches and ALL directives are
// BLANKED to spaces with newlines preserved.
//
// THE OFFSET-IDENTITY INVARIANT (the whole point of this design):
//   Length(Preprocess(bytes)) = Length(bytes)   -- in BYTES.
// Because output length == input length byte-for-byte, tree-sitter spans over
// the resolved text map 1:1 back to the original file with NO source map. So
// ALL blanking is done at the BYTE level: for each chunk we operate on the
// ORIGINAL input bytes AUtf8[SrcStart..SrcEnd) (not a re-encoded copy of the
// chunk's Value string), guaranteeing the byte count is preserved even if a
// text span carries multi-byte UTF-8. A blanked byte is a space (byte 32); only
// a LINE END is preserved through blanking: LF (byte 10), as the JS regex
// text.replace(/[^\n]/g, ' ') does, and a LONE CR (byte 13 with no LF after it),
// which the parser counts as a line end too (NormalizeLoneCR). The CR of a CRLF
// is blanked. The same holds for a directive's own bytes: one written over
// several lines keeps its line ends (2.6 LINESHIFT26 -- it lost them, and every
// line after it was counted too low; System.pas ended 5 lines short).
//
// INCLUDES (PP-Task-6): an {$I}/{$INCLUDE} directive is handled per the
// TPPOptions.IncludeMode of the new overload:
//   'off'          -- BLANK the directive, ignore its defines (Task-4 behavior;
//                     the 2-arg form delegates here so its output is unchanged).
//   'defines-only' -- when the directive is effectively ACTIVE, resolve the
//                     include name relative to BaseDir, read the .inc UTF-8
//                     bytes, and recurse the SAME defines/numeric dictionaries
//                     (BY REFERENCE) through PreprocessInto so the child's
//                     {$DEFINE}/{$UNDEF} mutate the PARENT'S live set (this is
//                     the Task-6 bug-fix: a parent {$IFDEF X} AFTER
//                     {$I config.inc} where config.inc defined X now resolves
//                     correctly). The child's OUTPUT TEXT is DISCARDED; the
//                     {$I} directive itself is BLANKED (same length). NO body
//                     splice -- offsets stay 1:1. Unresolved include / not
//                     effectively active / depth >= 64 all BLANK.
// The 'expand' body-splice branch of preprocess.js (lines 176-184) is
// deliberately NOT ported -- splicing a body would violate the offset-identity
// invariant. Length(output) == Length(input of the PARENT file) always holds.
//
// INCLUDE-DEFINE PROPAGATION (v1.2.1 port change #1): the JS v1.2.1 fix "include
// defines propagate in expand mode" is ALREADY satisfied here without a code
// change, because this port has no 'expand' mode -- and its 'defines-only'
// recursion already shares the parent's define dictionaries BY REFERENCE through
// every nesting level (see ApplyIncludeDefines below). So a {$DEFINE} in a
// nested include (main -> outer.inc -> inner.inc) propagates transitively to the
// top parent's later {$IFDEF}, byte-identically to the JS oracle. Regression-
// locked by tests/preprocess/run_include_modes.ps1 (the 'nested defines-only'
// block, oracle-diffed).
//
// BOM (v1.2.1 port change #3): a decoded UTF-8 BOM (the 3 bytes EF BB BF) at the
// START of the input is blanked to 3 spaces at every recursion entry -- it is
// encoding metadata, not source, and must not survive into the resolved text.
// The blanking is offset-preserving (3 bytes -> 3 space bytes), so the
// offset-identity invariant still holds. (In the production indexer path the
// top-level BOM is already removed by EnsureUtf8Bytes upstream; this keeps
// Preprocess robust for raw-byte callers -- e.g. the preprocess-file verb -- and
// oracle-parity with preprocess.js.)
//
// ENCODING NOTE: this feature is ABOUT braces, so this unit never writes a bare
// brace inside a // comment. Brace/dollar/space/newline literals in code are
// BYTE constants: 32 = space, 10 = newline (LF), 13 = CR.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Preprocess.Types,
  DRagLint.Preprocess.Decls;

const
  /// <summary>1.67 COND-EXT: TPPConditional.Roles bit -- the symbol is TESTED: an
  /// IFDEF / IFNDEF argument, a name of an IF / ELSEIF expression
  /// (PPExprDefineNames) or an IFOPT switch.</summary>
  PP_COND_TESTED = 1;
  /// <summary>1.67 COND-EXT: TPPConditional.Roles bit -- a DEFINE names the symbol.</summary>
  PP_COND_DEFINED = 2;
  /// <summary>1.67 COND-EXT: TPPConditional.Roles bit -- an UNDEF names the symbol.</summary>
  PP_COND_UNDEFINED = 4;
  /// <summary>1.67 COND-EXT: TPPConditional.Roles bit -- the symbol appears only in
  /// includes the file reaches, never in the file's own text.</summary>
  PP_COND_VIA_INCLUDE = 8;
  /// <summary>1.67 COND-EXT: hex digits of an active-code fingerprint
  /// (PPActiveCodeFingerprint, file_build.active_fp).</summary>
  PP_ACTIVE_FP_LEN = 16;

type
  /// <summary>1.67 COND-EXT: one symbol of a file's conditional header -- a row of
  /// file_conditionals.</summary>
  /// <remarks>
  /// Symbol is lowercased; an IFOPT switch test is '$' plus the switch letter
  /// ('$d' for IFOPT D+). Roles ORs the PP_COND_* bits over every occurrence in
  /// the file and every include it reaches, at any depth, in active AND inactive
  /// branches, so the set depends on the text alone, never on the profile the run
  /// used.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Preprocess.pas), DRagLint.Core.Indexer.ConditionalRows (DRagLint.Core.Indexer.pas), DRagLint.Preprocess.ConditionalsOf (DRagLint.Preprocess.pas)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Preprocess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPConditional = record
    Symbol: string;
    Roles : Integer;
  end;

  /// <summary>Lane INC3: an IF / ELSEIF directive, evaluated in active code,
  /// whose expression names something the symbol table could not resolve.
  /// The directive was taken as False.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Diagnostics.ParseCache.pas) ?, declaration (DRagLint.Preprocess.pas) ?, DRagLint.Diagnostics.ParseCache.TAstParseCache.UnresolvedIfs (DRagLint.Diagnostics.ParseCache.pas) ?, DRagLint.Diagnostics.PpChecks.TPpChecker.Check (DRagLint.Diagnostics.PpChecks.pas) ?, DRagLint.Preprocess.PreprocessInto.EvalIf (DRagLint.Preprocess.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Diagnostics.ParseCache, DRagLint.Diagnostics.PpChecks, DRagLint.Preprocess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPUnresolvedIf = record
    Line : Integer;          // 1-based line of the directive
    Col  : Integer;          // 1-based column of the directive
    Expr : string;           // the directive's expression text
    Names: TArray<string>;   // the unresolved names, first-seen order
    /// <summary>YADF6: Names are not unresolved but DECLARED names assumed True
    /// because the run has no library; the directive was evaluated with them.</summary>
    Assumed: Boolean;
  end;

  /// <summary>149 EX2 (F6): one branch of a conditional-compilation region of
  /// the TOP-LEVEL file (never inside an include), as the run evaluated it.</summary>
  /// <remarks>
  /// Region numbers the IFDEF / IFNDEF / IF / IFOPT blocks in source order from
  /// 0; Branch is 0 for the opening directive and counts each ELSEIF / ELSE.
  /// Parent is the enclosing block's Region (-1 at top level), Nesting its
  /// depth (0 at top level). Directive is the lowercase directive word,
  /// Condition its trimmed argument text. StartLine / EndLine are the 1-based
  /// lines of the directive that opens and the one that closes the branch (the
  /// file's last line when never closed). Active: the branch's text was kept.
  /// A stray ELSE / ELSEIF / ENDIF with no open block records nothing.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Preprocess.pas) ?, DRagLint.Core.Indexer.BuildPpDirectiveRows (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.IsInnerBranch (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.TIndexer.ExtractParse (DRagLint.Core.Indexer.pas) ?, DRagLint.Preprocess.PreprocessInto.OpenBranch (DRagLint.Preprocess.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Preprocess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPRegion = record
    Region   : Integer;
    Branch   : Integer;
    Parent   : Integer;
    Nesting  : Integer;
    Directive: string ;
    Condition: string ;
    StartLine: Integer;
    EndLine  : Integer;
    Active   : Boolean;
  end;

  /// <summary>1.69 PP-INC: one branch of a conditional region INSIDE an include the run entered,
  /// evaluated in THIS host's context (the host's defines as they stood at the {$I}).</summary>
  /// <remarks>
  /// Region holds the branch exactly as TPPRegion describes it, its lines counted in the
  /// INCLUDE file (1-based), its Region / Parent numbers per include entry (each entry numbers
  /// from 0). Path is the resolved include path; Entry the 0-based ordinal of the entry among the
  /// run's include directives (TPPReport.Probes order), so one .inc entered twice -- or under two
  /// hosts -- keeps separate, possibly different, answers. Nested includes report their own rows.
  /// Collected only with TPPOptions.CollectIncludeRegions; the host's own TPPReport.Regions are
  /// unchanged by it. The store keys these rows by host (EXT169-STORE: pp_regions host column).
  /// </remarks>
  TPPIncludeRegion = record
    Path  : string   ;
    Entry : Integer  ;
    Region: TPPRegion;
  end;

  /// <summary>Lane INC3: everything a preprocess run learned besides its bytes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Core.Indexer.TIndexer.ExtractParse (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.TIndexer.HostIncContexts (DRagLint.Core.Indexer.pas) ?, DRagLint.Preprocess.Preprocess/2 (DRagLint.Preprocess.pas), DRagLint.Preprocess.Preprocess/3 (DRagLint.Preprocess.pas), DRagLint.Preprocess.PreprocessReport (DRagLint.Preprocess.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Diagnostics.ParseCache, DRagLint.Index.Closure, DRagLint.Index.PPUnitSource, DRagLint.Preprocess, DRagLint.Project.CondSelect</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPReport = record
    Sites     : TArray<TPPIncludeSite>;   // as Preprocess(..., out ASites)
    Probes    : TArray<TPPIncludeProbe>;  // INCR18: every include directive the run tried to resolve
    Unresolved: TArray<TPPUnresolvedIf>;  // top-level file only (not inside includes)
    Exported  : TArray<TPPDecl>;          // the file's interface declarations
    UsedUnits : TArray<string>;           // the active uses clauses, source order
    Regions   : TArray<TPPRegion>;        // 149 EX2: top-level file only, source order of the branches
    Conditionals: TArray<TPPConditional>; // 1.67 COND-EXT: sorted by Symbol; only with TPPOptions.CollectConditionals
    ActiveFp    : string;                 // 1.67 COND-EXT: PreprocessReport only -- PPActiveCodeFingerprint of the result
    // 1.69 COND-SEL-INACT: resolved paths of the includes the run only SCANNED for their directives
    // (named in an inactive branch or past the depth cap, and every include those name), first-seen
    // order, each once; only with TPPOptions.CollectConditionals. An include also entered actively
    // elsewhere in the run is in Probes too -- a reader takes active over scanned.
    ScannedIncludes: TArray<string>;
    IncludeRegions : TArray<TPPIncludeRegion>; // 1.69 PP-INC: only with TPPOptions.CollectIncludeRegions
    IfNames        : TArray<TPPIfName>;        // 2.13: the declarations the IFs of the file's own text name; an include's: Sites
  end;

/// <summary>Runs the compiler-directive preprocessor over AUtf8 under the given
/// define profile, returning a byte buffer of identical length where inactive
/// conditional branches and every directive are blanked to spaces (newlines
/// preserved). A faithful port of preprocess.js's preprocess() chunk walk. This
/// 2-arg form uses IncludeMode 'off' (includes are simply blanked, their
/// defines ignored) -- it delegates to the TPPOptions overload with an empty
/// BaseDir, so its output is byte-identical to the pre-Task-6 behavior.</summary>
/// <param name="AUtf8">The source file as UTF-8 bytes. Not modified.</param>
/// <param name="AProfile">The active define profile: Defines are lowercased
/// symbol names seeding the live defines set; NumericDefines map lowercased
/// names to integers for {$IF X op N} comparisons.</param>
/// <returns>A new TBytes with Length = Length(AUtf8) exactly (the offset-identity
/// invariant). Active-branch bytes are copied verbatim; inactive-branch and
/// directive bytes are replaced by spaces with LF (byte 10) preserved.</returns>
/// <remarks>
/// No shared mutable state -- each call builds its own defines
/// dictionary and IF stack.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.Closure.TClosureResolver.MaybePreprocess (DRagLint.Index.Closure.pas)</para>
/// <para>Calls: DRagLint.Preprocess.Preprocess/2, DRagLint.Preprocess.Types.TPPOptionsDefault</para>
/// <para>Returns: Preprocess(AUtf8, Opts)</para>
/// <para>Overload 1 of 3</para>
/// <para>Pure</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Preprocess.Preprocess"/>
/// <seealso cref="DRagLint.Preprocess.Types.TPPOptionsDefault"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function Preprocess(const AUtf8: TBytes; const AProfile: TDefineProfile): TBytes; overload;

/// <summary>PP-Task-6: runs the preprocessor over AUtf8 with include handling
/// per AOptions.IncludeMode ('off' or 'defines-only'). In 'defines-only' mode
/// an active {$I name} whose file resolves under AOptions.BaseDir has its
/// {$DEFINE}/{$UNDEF} applied to the PARENT'S live defines set (shared by
/// reference through the recursion), its output text discarded, and the {$I}
/// directive blanked -- so a parent {$IFDEF} after the include sees the child's
/// defines while output offsets stay 1:1. NO body splice ('expand' is not
/// ported). Unresolved / inactive / depth >= 64 includes are blanked.</summary>
/// <param name="AUtf8">The source file as UTF-8 bytes. Not modified.</param>
/// <param name="AOptions">Profile (seed defines/numerics), IncludeMode
/// ('off'|'defines-only'), and BaseDir (directory a relative include resolves
/// against; '' disables resolution -> every include blanks).</param>
/// <returns>A new TBytes with Length = Length(AUtf8) exactly. The {$I}
/// directive is always blanked, never spliced.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoPreprocessFile (DRagLint.CLI.OtherVerbs.pas), DRagLint.Preprocess.Preprocess/2 (DRagLint.Preprocess.pas), DRagLint.V290.UsesReach.TUsesReach.ActiveNames (DRagLint.V290.UsesReach.pas)</para>
/// <para>Calls: Default, DRagLint.Preprocess.PreprocessWithSites</para>
/// <para>Returns: PreprocessWithSites(AUtf8, AOptions, nil, Report)</para>
/// <para>Overload 2 of 3</para>
/// <para>Pure</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Preprocess.PreprocessWithSites"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function Preprocess(const AUtf8: TBytes; const AOptions: TPPOptions): TBytes; overload;

/// <summary>N-06: the TPPOptions overload that also reports every active,
/// resolved include site it met. The returned bytes are byte-identical to
/// Preprocess(AUtf8, AOptions).</summary>
/// <param name="AUtf8">The source file as UTF-8 bytes. Not modified.</param>
/// <param name="AOptions">As for the 2-arg TPPOptions overload. Sites are only
/// produced in 'defines-only' mode (in 'off' no include is ever resolved).</param>
/// <param name="ASites">Receives the sites in source order, nested ones
/// included (TPPIncludeSite.Depth tells them apart); empty when none.</param>
/// <returns>A new TBytes with Length = Length(AUtf8) exactly.</returns>
/// <remarks>
/// Each site's Resolved bytes are the child output the recursion
/// already produced -- no second preprocess.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoPreprocessFile (DRagLint.CLI.OtherVerbs.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.HostIncludeSites (DRagLint.Diagnostics.ParseCache.pas)</para>
/// <para>Calls: Default, DRagLint.Preprocess.PreprocessWithSites, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
/// <para>Returns: PreprocessWithSites(AUtf8, AOptions, Sites, Report)</para>
/// <para>Overload 3 of 3</para>
/// <para>Mutates: ASites (out)</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Preprocess.PreprocessWithSites"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function Preprocess(const AUtf8: TBytes; const AOptions: TPPOptions;
  out ASites: TArray<TPPIncludeSite>): TBytes; overload;

/// <summary>Lane INC3: the TPPOptions preprocess that also reports what the
/// run learned -- include sites, IF directives with unresolved names, the
/// file's exported declarations and its uses clause; 1.67 COND-EXT: the
/// active-code fingerprint of the result (ActiveFp, always) and the
/// conditional header (Conditionals, when AOptions.CollectConditionals).</summary>
/// <param name="AUtf8">The source file as UTF-8 bytes. Not modified.</param>
/// <param name="AOptions">As for Preprocess(AUtf8, AOptions).</param>
/// <param name="AReport">Receives the report (see TPPReport).</param>
/// <returns>Bytes identical to Preprocess(AUtf8, AOptions).</returns>
/// <remarks>
/// IF expressions are evaluated against the constants declared
/// earlier in the active text, then against the units of the uses clause
/// through the installed PPUnitSource (none installed = same-file only).
/// Setting the environment variable DRAGLINT_PP_TRACE (see PPTracePath: a flag
/// or a file path) appends one TSV line per evaluated IF (base dir, line,
/// result, result without the symbol table, unresolved names, expression) --
/// a measurement aid.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.TIndexer.ExtractParse (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.HostIncContexts (DRagLint.Core.Indexer.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.UnresolvedIfs (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Index.Closure.TClosureResolver.TryPreprocessWithSites (DRagLint.Index.Closure.pas), DRagLint.Index.PPUnitSource.TPPUnitSourceResolver.Scan (DRagLint.Index.PPUnitSource.pas) (+1 more)</para>
/// <para>Calls: Default, DRagLint.Preprocess.PPActiveCodeFingerprint, DRagLint.Preprocess.PreprocessWithSites, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
/// <para>Returns: PreprocessWithSites(AUtf8, AOptions, Sites, AReport)</para>
/// <para>Mutates: AReport (out)</para>
/// <seealso cref="DRagLint.Preprocess.PPActiveCodeFingerprint"/>
/// <seealso cref="DRagLint.Preprocess.PreprocessWithSites"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PreprocessReport(const AUtf8: TBytes; const AOptions: TPPOptions;
  out AReport: TPPReport): TBytes;

/// <summary>The single reader of the DRAGLINT_PP_TRACE environment variable:
/// where the preprocessor and the directive lint rules append their trace.</summary>
/// <returns>'' = tracing off (variable unset or empty). A value of 1, true or
/// yes (any case) is a FLAG: the trace goes to %TEMP%\drag-lint-pp-trace.log
/// and one NOTE naming that file is written to stderr, once per process.
/// Anything else is taken as the trace file path.</returns>
/// <remarks>
/// Read once at unit initialization; the answer never changes during
/// the process. Thread-safe (immutable after initialization).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.IfdefUndefined.ScanFile (DRagLint.Lint.IfdefUndefined.pas), DRagLint.Preprocess.PreprocessInto.EvalIf (DRagLint.Preprocess.pas)</para>
/// <para>Returns: GTracePath</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PPTracePath: string;

/// <summary>Appends one line to the PPTracePath file, CRLF-terminated.</summary>
/// <param name="ALine">The text of the line, without a line terminator.</param>
/// <remarks>
/// Does nothing when tracing is off. Thread-safe: appends are
/// serialised by one lock shared with the preprocessor's own trace.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.IfdefUndefined.ScanFile (DRagLint.Lint.IfdefUndefined.pas), DRagLint.Preprocess.PreprocessInto.EvalIf (DRagLint.Preprocess.pas)</para>
/// <para>Touches: file system</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PPTraceAppend(const ALine: string);

/// <summary>INCR18: resolves an include name exactly as a 'defines-only'
/// preprocess run resolves it.</summary>
/// <param name="AName">The include name as written, quotes stripped.</param>
/// <param name="ABaseDir">The folder of the file that holds the directive.</param>
/// <param name="ANearSearch">TPPOptions.NearSearch of the run.</param>
/// <param name="ASearchPaths">TPPOptions.SearchPaths of the run.</param>
/// <returns>The absolute path of the file that answers, '' when none does.</returns>
/// <remarks>
/// The same routine the run calls: ABaseDir, then ASearchPaths in
/// order, then (ANearSearch) the nearest-first widened search. Directory
/// listings of the widened search are cached for the process lifetime.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.Closure.TClosureResolver.ResolveIncludeOnce (DRagLint.Index.Closure.pas), DRagLint.Lint.DirectiveNames.THiddenNameReader.Find (DRagLint.Lint.DirectiveNames.pas), DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan.WalkIncludes (DRagLint.Refactor.Rename.pas), DRagLint.Storage.SQLite.RecordedIncludesChanged (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Preprocess.ResolveInclude</para>
/// <para>Returns: ResolveInclude(AName, ABaseDir, ANearSearch, ASearchPaths)</para>
/// <seealso cref="DRagLint.Preprocess.ResolveInclude"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PPResolveInclude(const AName, ABaseDir: string; ANearSearch: Boolean;
  const ASearchPaths: TArray<string>): string;

/// <summary>2.10: while the result lives, the search for an include reads the names in a folder once and asks the disk no more
/// for a name the folder does not have. The files found are the same.</summary>
/// <returns>The holder; the names are dropped with the last one.</returns>
/// <remarks>For a run that looks at one state of the disk (index): an include file made meanwhile is not found. Not for a process
/// that stays (LSP, MCP). Any thread may search meanwhile.</remarks>
function PPKeepFolderNames: IInterface;

/// <summary>1.67 COND-EXT (SPEC-COND-INDEX 2.2): the active-code fingerprint of
/// one preprocess run -- what file_build.active_fp stores and what the
/// project-copy stage compares.</summary>
/// <param name="AOutput">The bytes the run returned (the text the parser sees:
/// inactive branches and directives blanked).</param>
/// <param name="ASites">The run's include sites, source order (TPPReport.Sites).</param>
/// <returns>The first PP_ACTIVE_FP_LEN lowercase hex digits of SHA1(AOutput
/// with every control byte below 32 except LF read as a space, then per site
/// the UTF-8 of its lowercased Path followed by its Resolved bytes).</returns>
/// <remarks>
/// Pure. Two answers are comparable only for the same source bytes:
/// the caller checks the file's sha256 first. PreprocessReport fills
/// TPPReport.ActiveFp with it, so a caller never recomputes it by hand.
/// 2.3 G3IFDEF: an inactive branch is blanked to spaces with LF kept, so the
/// CR / tab bytes are normalised to spaces before hashing -- an empty (blank or
/// whitespace-only) branch gives the same fingerprint taken or not; a branch
/// holding code or comments still changes it. Changing this changes every
/// stored file_build.active_fp: an extractor-fingerprint matter.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Preprocess.PreprocessReport (DRagLint.Preprocess.pas)</para>
/// <para>Calls: Copy, System.SysUtils.LowerCase/1, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: Copy(LowerCase(H.HashAsString), 1, PP_ACTIVE_FP_LEN)</para>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PPActiveCodeFingerprint(const AOutput: TBytes; const ASites: TArray<TPPIncludeSite>): string; // dl:ok unused-public-symbol@7c99 -- REVIEWED 2026-12-04 COND-EXT: public on purpose, the 1.67 project-copy stage (COND-SEL, another unit) fingerprints the library side with it

implementation

uses
  Winapi.Windows,               // 2.10: the codes of FindFirst (ReadFolderNames)
  System.Classes,               // 1.67 COND-EXT: EStreamError (ScanIncludeConditionals)
  System.IOUtils,
  System.Hash,                  // 1.67 COND-EXT: PPActiveCodeFingerprint
  DRagLint.Core.Encoding,       // 1.69 COND-EXT-ENC: an include decoded like its host (IncludeBytesUtf8)
  DRagLint.Preprocess.Lexer,
  DRagLint.Preprocess.Expr,
  DRagLint.Preprocess.Profile,  // dl:unit DRagLint.Preprocess.Profile accepted -- the one constant that says what the newest target is (YADF6)
  DRagLint.Preprocess.Tolerance; // v1.2.1 #5: opt-in dcc-tolerance pass

const
  // The numeric define LibraryMissKind reads the run's target from (lowercased).
  COMPILER_VERSION_KEY = 'compilerversion';

const
  // Cycle guard: matches preprocess.js maxIncludeDepth (option default 64).
  MAX_INCLUDE_DEPTH = 64;
  // v1.2.1 port change #2: how many parent levels the nearest-first {$I} search
  // climbs (preprocess.js options.searchLevels default 3).
  SEARCH_LEVELS = 3;
  // N-06: the LF byte; the include site's host column counts back to the line start.
  LF_BYTE = 10;
  CR_BYTE = 13;
  SPACE_BYTE = 32;

var
  // v1.2.1 port change #2: process-lifetime cache of directory listings for the
  // nearest-first include search (dir -> sorted absolute subdirectory paths).
  // Mirrors preprocess.js's _subdirCache: corpus scans call the resolver once
  // per file with heavily-repeated baseDirs, so caching the readdir keeps the
  // widened search cheap. No invalidation -- acceptable for a preprocessor
  // utility's process lifetime. Created lazily; freed in the unit finalization.
  GSubdirCache: TDictionary<string, TArray<string>> = nil;
  // Lane INC3: DRAGLINT_PP_TRACE target ('' = off), read once; GTraceLock
  // serialises the appends.
  GTracePath: string = '';
  GTraceLock: TObject = nil;
  // 2.10: PPKeepFolderNames: folder with its trailing backslash -> its names in capitals; nil = off. Under GTraceLock.
  GFolderNames: TObjectDictionary<string, THashSet<string>> = nil;
  GFolderNamesHolders: Integer = 0;

const
  PP_TRACE_ENV  = 'DRAGLINT_PP_TRACE';
  PP_TRACE_FILE = 'drag-lint-pp-trace.log';

type
  // Lane INC3: per-run state shared BY REFERENCE through the include recursion
  // (like the define tables): the declaration scanner, the name lookup built
  // over it, and the unresolved-IF sink.
  TPPRunCtx = record
    Scanner   : TPPDeclScanner;
    Lookup    : TPPNameLookup;
    Unresolved: TList<TPPUnresolvedIf>;
    Regions   : TList<TPPRegion>; // 149 EX2: top-level branches; nil = not collected
    Probes    : TList<TPPIncludeProbe>; // INCR18: include directives tried; nil = not collected
    // 1.67 COND-EXT: the conditional header (symbol -> PP_COND_* bits, plus PP_COND_IN_HOST
    // when seen in the top-level text); nil = not collected.
    Conds     : TDictionary<string, Integer>;
    // 1.67 COND-EXT: lowercased paths of includes whose directives are already in Conds
    // (read or scanned this run); an inactive include met again is not read twice.
    IncSeen   : TDictionary<string, Boolean>;
    // 1.69 COND-SEL-INACT: resolved paths ScanIncludeConditionals read (scanned, not entered),
    // first-seen order; nil = not collected (created with Conds).
    Scanned   : TList<string>;
    // 1.69 PP-INC: branches inside entered includes; nil = not collected.
    IncRegions: TList<TPPIncludeRegion>;
    // 2.13: the declarations the IFs of THIS level's text name; each include has its own list.
    IfNames   : TList<TPPIfName>;
    // 1.69 PP-INC: of the include THIS PreprocessInto level walks ('' at depth 0) and its entry
    // ordinal (TPPReport.Probes index); set on the copy ApplyIncludeDefines hands down.
    IncPath   : string;
    IncEntry  : Integer;
  end;

const
  // 1.67 COND-EXT: internal Conds bit -- the symbol occurs in the top-level file's own
  // text. Never stored: ConditionalsOf turns its ABSENCE into PP_COND_VIA_INCLUDE.
  PP_COND_IN_HOST = 16;

type
  // One nested-IF state frame (preprocess.js stack entries):
  //   Active        -- is THIS frame emitting text right now?
  //   TakenBranch   -- has any THEN/ELSEIF branch of this IF already been taken?
  //   AnyOuterFalse -- was some ancestor IF false (whole subtree inactive)?
  TIfState = record
    Active       : Boolean;
    TakenBranch  : Boolean;
    AnyOuterFalse: Boolean;
  end;

// YADF6 (1.43): what a name nothing answered means. With a library DB, or for an
// older target, it is really unknown. With NO library and the newest target nobody
// could have known: pnkNoEvidence, which DECLARED reads True (feature tests name
// what the current compiler usually has; `not Declared(TBytes)` shims are for old
// compilers, hence the target check). A profile with no CompilerVersion stays unknown.
function LibraryMissKind(const ASrc: IPPUnitSource; const ANumeric: TDictionary<string, Integer>): TPPNameKind;
var
  Target: Integer;
begin
  Result:= pnkUnknown;
  if not ANumeric.TryGetValue(COMPILER_VERSION_KEY, Target) or (Target < DEFAULT_COMPILER_VERSION) then Exit;
  if (ASrc = nil) or not ASrc.HasLibraryEvidence then Result:= pnkNoEvidence;
end;

// First whitespace-split token of AArgs, lowercased (JS ch.args.split(/\s+/)[0]).
// Empty when AArgs is empty/all-whitespace (guards an empty-name add/remove).
function FirstArgLower(const AArgs: string): string;
var
  T       : string ;
  SpacePos: Integer;
begin
  T:= Trim(AArgs);
  SpacePos:= 1;
  while (SpacePos <= Length(T)) and (T[SpacePos] > ' ') do Inc(SpacePos);
  Result:= LowerCase(Copy(T, 1, SpacePos - 1));
end;

// Strip ONE leading ' or " and ONE trailing ' or " from the include name, then
// trim (JS ch.args.replace(/^['"]|['"]$/g, '').trim()).
function StripQuotes(const AArgs: string): string;
var
  S: string;
begin
  S:= AArgs;
  if (Length(S) >= 1) and ((S[1] = '''') or (S[1] = '"')) then
    S:= Copy(S, 2, Length(S) - 1);
  if (Length(S) >= 1) and ((S[Length(S)] = '''') or (S[Length(S)] = '"')) then
    S:= Copy(S, 1, Length(S) - 1);
  Result:= Trim(S);
end;

// v1.2.1 port change #2: the sorted immediate subdirectories of ADir, cached for
// the process lifetime (mirrors preprocess.js subdirsOf + _subdirCache). An
// unreadable dir yields [] (treated as no subdirs). Absolute paths, ascending
// sort -- deterministic nearest-first candidate order.
function SubdirsOf(const ADir: string): TArray<string>;
var
  Entries: TArray<string>;
  Cached : TArray<string>;
begin
  { 1.71 PARWALK: the indexer's extraction workers share the cache: under GTraceLock (created at start). }
  TMonitor.Enter(GTraceLock);
  try
    if GSubdirCache = nil then GSubdirCache:= TDictionary<string, TArray<string>>.Create;
    if GSubdirCache.TryGetValue(ADir, Cached) then Exit(Cached);
  finally
    TMonitor.Exit(GTraceLock);
  end;
  try
    Entries:= TDirectory.GetDirectories(ADir); // immediate subdirs only (no recurse)
  except  // dl:ok bare-except@0763 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
    Entries:= nil; // unreadable dir -> no subdirs
  end;
  TArray.Sort<string>(Entries);
  TMonitor.Enter(GTraceLock);
  try
    GSubdirCache.AddOrSetValue(ADir, Entries);
  finally
    TMonitor.Exit(GTraceLock);
  end;
  Result:= Entries;
end;

type
  { PPKeepFolderNames' result. }
  TFolderNamesHolder = class(TInterfacedObject)
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TFolderNamesHolder.Create;
begin
  inherited Create;
  TMonitor.Enter(GTraceLock);
  try
    Inc(GFolderNamesHolders);
    if GFolderNames = nil then GFolderNames:= TObjectDictionary<string, THashSet<string>>.Create([doOwnsValues]);
  finally
    TMonitor.Exit(GTraceLock);
  end;
end;

destructor TFolderNamesHolder.Destroy;
begin
  TMonitor.Enter(GTraceLock);
  try
    Dec(GFolderNamesHolders);
    if GFolderNamesHolders = 0 then FreeAndNil(GFolderNames);
  finally
    TMonitor.Exit(GTraceLock);
  end;
  inherited;
end;

function PPKeepFolderNames: IInterface;
begin
  Result:= TFolderNamesHolder.Create;
end;

{ The names in AFolder in capitals; nil when the folder is there but cannot be read. }
function ReadFolderNames(const AFolder: string): THashSet<string>;
var
  Rec: TSearchRec;
begin
  Result:= THashSet<string>.Create;
  var Code: Integer:= FindFirst(AFolder + '*', faAnyFile, Rec);
  if Code = 0 then
    try
      while Code = 0 do
      begin
        Result.Add(UpperCase(Rec.Name));
        Code:= FindNext(Rec);
      end;
    finally
      System.SysUtils.FindClose(Rec);
    end;
  if (Code <> ERROR_FILE_NOT_FOUND) and (Code <> ERROR_PATH_NOT_FOUND) and (Code <> ERROR_NO_MORE_FILES) then FreeAndNil(Result);
end;

{ True when the kept names say that no file APath is there. False = ask the disk: nothing is kept, the folder has the name, or the
  name is of a kind a list of names does not answer (a short name with ~, a letter outside ASCII). }
function KnownMissing(const APath: string): Boolean;
var
  Names: THashSet<string>;
begin
  if GFolderNames = nil then Exit(False);
  var Leaf: string:= UpperCase(ExtractFileName(APath));
  if Leaf = '' then Exit(False);
  for var Ch: Char in Leaf do
    if (Ch = '~') or (Ch > #127) then Exit(False);
  var Folder: string:= ExtractFilePath(APath);
  TMonitor.Enter(GTraceLock);
  try
    if GFolderNames = nil then Exit(False);
    if not GFolderNames.TryGetValue(Folder, Names) then
    begin
      Names:= ReadFolderNames(Folder);
      GFolderNames.Add(Folder, Names);
    end;
    Result:= (Names <> nil) and not Names.Contains(Leaf);
  finally
    TMonitor.Exit(GTraceLock);
  end;
end;

// Try to resolve AName against ACandidateDir; return the existing full path or ''.
function TryResolveIn(const AName, ACandidateDir: string): string;
var
  P: string;
begin
  Result:= '';
  P:= TPath.GetFullPath(TPath.Combine(ACandidateDir, AName));
  if not KnownMissing(P) and TFile.Exists(P) then Result:= P;
end;

// Resolve an include name. First try ABaseDir directly (JS path.resolve). If
// ANearSearch, widen nearest-first (preprocess.js:116-136): ABaseDir's immediate
// subdirs, then up to SEARCH_LEVELS parent levels -- each parent dir itself plus
// its immediate subdirs -- stopping when the filesystem root is reached. Returns
// the resolved absolute path if it exists, '' otherwise (caller blanks the
// directive; offsets stay 1:1). An empty ABaseDir or an unresolvable name yields
// ''. A rooted AName is honored as-is. Lane INC: ASearchPaths (the build's
// search path) are tried after ABaseDir and before the widened search.
function ResolveInclude(const AName, ABaseDir: string; ANearSearch: Boolean;
  const ASearchPaths: TArray<string>): string;
var
  P    : string ;
  Dir  : string ;
  Sub  : string ;
  Lvl  : Integer;
  Parent: string;
  SP   : string ;
begin
  Result:= '';
  if (AName = '') or (ABaseDir = '') then Exit;

  // Rooted name -- honored directly, no search.
  if TPath.IsPathRooted(AName) then
  begin
    P:= TPath.GetFullPath(AName);
    if TFile.Exists(P) then Result:= P;
    Exit;
  end;

  // Pass 1: ABaseDir itself (the strict, pre-#2 behavior); pass 1b (lane INC):
  // then the build's search path, in order.
  for SP in [ABaseDir] + ASearchPaths do
  begin
    if SP = '' then Continue;
    Result:= TryResolveIn(AName, SP);
    if Result <> '' then Exit;
  end;

  // Pass 2: nearest-first widened search. Level 0 = ABaseDir's immediate subdirs
  // (ABaseDir itself was already tried above). Levels 1..SEARCH_LEVELS = the
  // parent dir itself + its immediate subdirs. Stop when GetDirectoryName no
  // longer changes (filesystem root). Skipped entirely when not ANearSearch.
  Dir:= TPath.GetFullPath(ABaseDir);
  if ANearSearch then
  begin
    for Lvl:= 0 to SEARCH_LEVELS do
    begin
      if Lvl > 0 then
      begin
        Result:= TryResolveIn(AName, Dir);
        if Result <> '' then Exit;
      end;
      for Sub in SubdirsOf(Dir) do
      begin
        Result:= TryResolveIn(AName, Sub);
        if Result <> '' then Exit;
      end;
      Parent:= TPath.GetDirectoryName(Dir);
      if (Parent = '') or (Parent = Dir) then Break;
      Dir:= Parent;
    end;
  end;
end;

function PPResolveInclude(const AName, ABaseDir: string; ANearSearch: Boolean;
  const ASearchPaths: TArray<string>): string;
begin
  Result:= ResolveInclude(AName, ABaseDir, ANearSearch, ASearchPaths);
end;

// Lane INC2: a directive's opening bytes (brace + dollar), and the length of
// that frame plus the closing brace -- what is cut to get the directive body.
const
  DIRECTIVE_OPEN      = #123'$';
  DIRECTIVE_FRAME_LEN = 3;
  STAR_DIRECTIVE_OPEN      = '(*$'; // the same directive in its paren-asterisk spelling
  STAR_DIRECTIVE_FRAME_LEN = 5;

// Lane INC2: the long names of the switch directives {$IFOPT} can test, and
// the letter each one sets ({$RANGECHECKS ON} = {$R+}). Parallel arrays.
const
  SWITCH_LONG_NAMES: array[0..19] of string = (
    'booleval', 'assertions', 'debuginfo', 'importeddata', 'longstrings',
    'iochecks', 'writeableconst', 'localsymbols', 'typeinfo', 'optimization',
    'openstrings', 'overflowchecks', 'rangechecks', 'typedaddress', 'safedivide',
    'varstringchecks', 'stackframes', 'extendedsyntax', 'referenceinfo', 'definitioninfo');
  SWITCH_LONG_LETTERS: array[0..19] of string = (
    'b', 'c', 'd', 'g', 'h', 'i', 'j', 'l', 'm', 'o',
    'p', 'q', 'r', 't', 'u', 'v', 'w', 'x', 'y', 'y');

// Lane INC2: applies one switch directive body (the text between the dollar
// and the closing brace) to ASwitches: a letter list 'R+' / 'R-,Q+' or a long
// form 'RANGECHECKS ON'. Anything else ({$R file.res}, {$WARN ...}) is left
// alone. dcc applies a switch in source order, so the caller calls this for
// active directives only.
procedure ApplySwitchText(const AText: string; ASwitches: TDictionary<string, Boolean>);
var
  Parts: TArray<string>;
  Part : string;
  LongName: string;
  Rest : string;
  Sp   : Integer;
  K    : Integer;
begin
  Parts:= Trim(AText).Split([',']);
  if Length(Parts) = 0 then Exit;
  // Letter list: every part is exactly <letter><sign>.
  var IsList: Boolean:= True;
  for Part in Parts do
    if not ((Length(Trim(Part)) = 2) and CharInSet(Trim(Part)[1], ['A'..'Z', 'a'..'z'])
            and CharInSet(Trim(Part)[2], ['+', '-'])) then IsList:= False;
  if IsList then
  begin
    for Part in Parts do
      ASwitches.AddOrSetValue(LowerCase(Trim(Part)[1]), Trim(Part)[2] = '+');
    Exit;
  end;
  // Long form: NAME ON|OFF.
  Rest:= Trim(AText);
  Sp:= Pos(' ', Rest);
  if Sp = 0 then Exit;
  LongName:= LowerCase(Copy(Rest, 1, Sp - 1));
  Rest := LowerCase(Trim(Copy(Rest, Sp + 1, MaxInt)));
  if (Rest <> 'on') and (Rest <> 'off') then Exit;
  for K:= Low(SWITCH_LONG_NAMES) to High(SWITCH_LONG_NAMES) do
    if LongName = SWITCH_LONG_NAMES[K] then
    begin
      ASwitches.AddOrSetValue(SWITCH_LONG_LETTERS[K], Rest = 'on');
      Exit;
    end;
end;

// Lane INC2: {$IFOPT X+} / {$IFOPT X-} against the live switch states. A
// letter no profile or directive set is False either way (conservative, the
// pre-INC2 answer for every IFOPT).
function EvalIfOpt(const AArgs: string; ASwitches: TDictionary<string, Boolean>): Boolean;
var
  A : string;
  On: Boolean;
begin
  A:= Trim(AArgs);
  if (Length(A) < 2) or not CharInSet(A[2], ['+', '-']) then Exit(False);
  if not ASwitches.TryGetValue(LowerCase(A[1]), On) then Exit(False);
  Result:= On = (A[2] = '+');
end;

// 1.67 COND-EXT: the symbol a DEFINE / UNDEF / IFDEF / IFNDEF names -- its leading
// identifier, lowercased (the rule BuildPpDirectiveRows stores in pp_directives.symbol);
// '' when the argument does not start with one.
function DirectiveSymbol(const AArgs: string): string;
var
  T  : string;
  Len: Integer;
begin
  T:= TrimLeft(AArgs);
  if (T = '') or not CharInSet(T[1], ['A'..'Z', 'a'..'z', '_']) then Exit('');
  Len:= 1;
  while (Len < Length(T)) and CharInSet(T[Len + 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(Len);
  Result:= LowerCase(Copy(T, 1, Len));
end;

// 1.67 COND-EXT: an I / INCLUDE directive that names a file (I+ / I- is the IOCHECKS switch).
function IsIncludeDirective(const AChunk: TPPChunk): Boolean;
begin
  Result:= (AChunk.Dir = 'include')
    or ((AChunk.Dir = 'i') and not ((AChunk.Args <> '') and CharInSet(AChunk.Args[1], ['+', '-'])));
end;

// 1.67 COND-EXT: adds what one directive chunk contributes to the conditional header.
// AInHost: the chunk stands in the top-level file's own text (not in an include).
procedure NoteConditional(AConds: TDictionary<string, Integer>; const AChunk: TPPChunk; AInHost: Boolean);

  procedure Note(const ASymbol: string; ARole: Integer);
  var
    Old: Integer;
  begin
    if ASymbol = '' then Exit;
    if not AConds.TryGetValue(ASymbol, Old) then Old:= 0;
    AConds.AddOrSetValue(ASymbol, Old or ARole or (if AInHost then PP_COND_IN_HOST else 0));
  end;

var
  A: string;
begin
  if AChunk.Kind <> ckDirective then Exit;
  if AChunk.Dir = 'define' then Note(DirectiveSymbol(AChunk.Args), PP_COND_DEFINED)
  else if AChunk.Dir = 'undef' then Note(DirectiveSymbol(AChunk.Args), PP_COND_UNDEFINED)
  else if (AChunk.Dir = 'ifdef') or (AChunk.Dir = 'ifndef') then Note(DirectiveSymbol(AChunk.Args), PP_COND_TESTED)
  else if (AChunk.Dir = 'if') or (AChunk.Dir = 'elseif') then
  begin
    for A in PPExprDefineNames(AChunk.Args) do Note(A, PP_COND_TESTED);
  end
  else if AChunk.Dir = 'ifopt' then
  begin
    A:= Trim(AChunk.Args);
    if (Length(A) >= 2) and CharInSet(A[2], ['+', '-']) then Note('$' + LowerCase(A[1]), PP_COND_TESTED);
  end;
end;

// 1.69 COND-EXT-ENC: an include's bytes decoded like a host's -- UTF-8 when they are valid UTF-8
// (a UTF-8 BOM is one, U+FEFF, and stays so the BOM blanking keeps its offsets), else
// EnsureUtf8Bytes (ANSI / UTF-16 -> UTF-8) with the UTF-8 BOM put back when the raw bytes had
// one. Before, a GBK or CP1252 include raised EEncodingError in PreprocessInto and turned the
// HOST's whole preprocess into the raw-text fallback (first branch of every IF parsed).
function IncludeBytesUtf8(const ARaw: TBytes; const APath: string): TBytes;
const
  BOM_UTF8: array[0..2] of Byte = ($EF, $BB, $BF);
begin
  Result:= EnsureUtf8Bytes(ARaw, APath);
  if (Length(ARaw) >= Length(BOM_UTF8)) and (ARaw[0] = BOM_UTF8[0]) and (ARaw[1] = BOM_UTF8[1]) and (ARaw[2] = BOM_UTF8[2]) then
    Result:= TBytes.Create(BOM_UTF8[0], BOM_UTF8[1], BOM_UTF8[2]) + Result;
end;

// 1.67 COND-EXT: an include the run does NOT enter (it stands in an inactive branch, or past
// the depth cap) still belongs to the header, or the header would depend on the profile:
// read its directives only -- and those of every include it names, whatever their branch --
// without touching the define tables. Each include is read at most once per run (IncSeen).
procedure ScanIncludeConditionals(const AName, ABaseDir: string; ANearSearch: Boolean;
  const ASearchPaths: TArray<string>; ADepth: Integer; const ACtx: TPPRunCtx);
var
  Resolved: string;
  Text    : string;
  C       : TPPChunk;
begin
  if ADepth > MAX_INCLUDE_DEPTH then Exit;
  Resolved:= ResolveInclude(AName, ABaseDir, ANearSearch, ASearchPaths);
  if (Resolved = '') or ACtx.IncSeen.ContainsKey(LowerCase(Resolved)) then Exit;
  ACtx.IncSeen.Add(LowerCase(Resolved), True);
  if ACtx.Scanned <> nil then ACtx.Scanned.Add(Resolved); // 1.69 COND-SEL-INACT
  try
    Text:= TEncoding.UTF8.GetString(IncludeBytesUtf8(TSourceFile.ReadAllBytes(Resolved), Resolved));
  except  // an unreadable or undecodable include contributes no symbol, exactly as an unresolved one; raising here would turn the host's whole preprocess into the raw-text fallback
    on E: EStreamError do Exit;
    on E: EEncodingError do Exit;
  end;
  for C in LexDirectives(Text) do
  begin
    NoteConditional(ACtx.Conds, C, False);
    if (C.Kind = ckDirective) and IsIncludeDirective(C) then
      ScanIncludeConditionals(StripQuotes(C.Args), TPath.GetDirectoryName(Resolved), ANearSearch, ASearchPaths,
        ADepth + 1, ACtx);
  end;
end;

// 1.67 COND-EXT: a run's Conds as TPPReport.Conditionals -- sorted by symbol, the internal
// PP_COND_IN_HOST bit dropped and PP_COND_VIA_INCLUDE set where it was absent.
function ConditionalsOf(AConds: TDictionary<string, Integer>): TArray<TPPConditional>;
var
  Keys: TArray<string>;
  I   : Integer;
  Bits: Integer;
begin
  Keys:= AConds.Keys.ToArray;
  TArray.Sort<string>(Keys);
  SetLength(Result, Length(Keys));
  for I:= 0 to High(Keys) do
  begin
    Bits:= AConds[Keys[I]];
    Result[I].Symbol:= Keys[I];
    Result[I].Roles := (Bits and not PP_COND_IN_HOST) or (if (Bits and PP_COND_IN_HOST) = 0 then PP_COND_VIA_INCLUDE else 0);
  end;
end;

// The recursive worker (the faithful port of preprocess.js's preprocess()).
// ADefines / ANumeric are threaded BY REFERENCE through the recursion so a
// 'defines-only' child's {$DEFINE}/{$UNDEF} mutate the PARENT'S live table --
// this is the Task-6 bug-fix. AOut is a pre-sized byte buffer (Length =
// Length(ABytes)) written at AOutPos; on return AOutPos has advanced by
// Length(ABytes) exactly (offset-identity). A defines-only child gets a
// THROWAWAY AOut buffer (its bytes are discarded -- only its define mutations,
// visible through the shared dictionaries, matter).
procedure PreprocessInto(
  const ABytes: TBytes;
  ADefines: TDictionary<string, Boolean>;
  ANumeric: TDictionary<string, Integer>;
  ASwitches: TDictionary<string, Boolean>;
  const AIncludeMode, ABaseDir: string;
  ANearSearch: Boolean;
  const ASearchPaths: TArray<string>;
  ADepth: Integer;
  ASites: TList<TPPIncludeSite>;
  const ACtx: TPPRunCtx;
  var AOut: TBytes;
  var AOutPos: Integer);
var
  Bytes : TBytes            ; // working copy of ABytes with a leading UTF-8 BOM blanked
  Src   : string           ;
  Chunks: TArray<TPPChunk>  ;
  C     : TPPChunk          ;
  Stack : TArray<TIfState>  ;
  RegOpen   : TArray<Integer>; // 149 EX2: open branch rows (indices into ACtx.Regions), innermost last
  NextRegion: Integer        ; // 149 EX2: Region number of the next opening directive
  Regs      : TList<TPPRegion>; // 1.69 PP-INC: where this level's branches go (nil = not tracked)
  OwnRegs   : Boolean        ; // 1.69 PP-INC: Regs is this level's own list (an entered include)

  // 149 EX2 (F6): branches are recorded for the top-level file, when wanted; 1.69 PP-INC: and
  // for an entered include when the run collects include regions (Regs set at entry).
  function TrackRegions: Boolean;
  begin
    Result:= Regs <> nil;
  end;

  // 149 EX2: close the innermost open branch at the directive on 1-based ALine.
  procedure CloseBranch(ALine: Integer);
  var
    R: TPPRegion;
  begin
    if Length(RegOpen) = 0 then Exit;
    R:= Regs[RegOpen[High(RegOpen)]];
    R.EndLine:= ALine;
    Regs[RegOpen[High(RegOpen)]]:= R;
    SetLength(RegOpen, Length(RegOpen) - 1);
  end;

  // 149 EX2: record the branch AChunk opens. AIsFirst = an IFDEF-family
  // directive (a new region); otherwise an ELSE / ELSEIF of the innermost one.
  procedure OpenBranch(const AChunk: TPPChunk; AIsFirst, AActive: Boolean);
  var
    R   : TPPRegion;
    Prev: TPPRegion;
  begin
    R:= Default(TPPRegion);
    if AIsFirst then
    begin
      R.Region := NextRegion;
      Inc(NextRegion);
      R.Parent := if Length(RegOpen) > 0 then Regs[RegOpen[High(RegOpen)]].Region else -1;
      R.Nesting:= Length(RegOpen);
    end
    else
    begin
      if Length(RegOpen) = 0 then Exit; // stray ELSE / ELSEIF: no region to extend
      Prev:= Regs[RegOpen[High(RegOpen)]];
      CloseBranch(AChunk.Line + 1);
      R.Region := Prev.Region;
      R.Branch := Prev.Branch + 1;
      R.Parent := Prev.Parent;
      R.Nesting:= Prev.Nesting;
    end;
    R.Directive:= AChunk.Dir;
    R.Condition:= Trim(AChunk.Args);
    R.StartLine:= AChunk.Line + 1;
    R.Active   := AActive;
    RegOpen:= RegOpen + [Regs.Add(R)];
  end;

  // Every stack frame Active? (preprocess.js effectivelyActive: stack.every).
  function EffectivelyActive: Boolean;
  var
    K: Integer;
  begin
    for K:= 0 to High(Stack) do
      if not Stack[K].Active then Exit(False);
    Result:= True;
  end;

  // A line end: LF, and a CR no LF follows.
  function IsLineEnd(AAt: Integer): Boolean;
  begin
    Result:= (Bytes[AAt] = LF_BYTE) or ((Bytes[AAt] = CR_BYTE) and ((AAt = High(Bytes)) or (Bytes[AAt + 1] <> LF_BYTE)));
  end;

  // Append the input bytes [AStart, AEnd) blanked: a space each, line ends kept
  // (LF, and a CR no LF follows) so every later line keeps its number.
  procedure EmitBlanked(AStart, AEnd: Integer);
  var
    K: Integer;
  begin
    for K:= AStart to AEnd - 1 do
    begin
      AOut[AOutPos]:= if IsLineEnd(K) then Bytes[K] else SPACE_BYTE;
      Inc(AOutPos);
    end;
  end;

  // 2.13: adds the declarations an IF names to the level's list, with their places in the file. AFound holds places in
  // AChunk.Args, the directive's text behind its word, trimmed.
  procedure NoteIfNames(const AChunk: TPPChunk; const AFound: TArray<TPPFoundName>);
  begin
    if (ACtx.IfNames = nil) or (Length(AFound) = 0) then Exit;
    var First: Integer:= AChunk.SrcStart + (if Bytes[AChunk.SrcStart] = Ord('(') then Length(STAR_DIRECTIVE_OPEN) else Length(DIRECTIVE_OPEN))
      + Length(AChunk.Dir);
    while (First < AChunk.SrcEnd) and (Bytes[First] <= SPACE_BYTE) do Inc(First);
    for var One: TPPFoundName in AFound do
    begin
      var Dot: Integer:= LastDelimiter('.', One.Name);
      var At: Integer:= First + TEncoding.UTF8.GetByteCount(Copy(AChunk.Args, 1, One.At + Dot - 1));
      var Row: TPPIfName:= Default(TPPIfName);
      Row.Name    := Copy(One.Name, Dot + 1, MaxInt);
      Row.UnitName:= Copy(One.Name, 1, Dot - 1);
      Row.Line    := 1;
      var LineStart: Integer:= 0;
      for var K: Integer:= 0 to At - 1 do
        if IsLineEnd(K) then
        begin
          Inc(Row.Line);
          LineStart:= K + 1;
        end;
      Row.Col:= TEncoding.UTF8.GetCharCount(Bytes, LineStart, At - LineStart) + 1;
      ACtx.IfNames.Add(Row);
    end;
  end;

  // Lane INC3: evaluate an IF / ELSEIF expression against the run's symbol
  // table; an unresolved name (top-level file only) is recorded for the
  // pp-unresolved-if hint, and the trace line written when one is wanted.
  function EvalIf(const AChunk: TPPChunk): Boolean;
  var
    Unres: TArray<string>;
    Assum: TArray<string>;
    U    : TPPUnresolvedIf;
    K    : Integer;
  begin
    var Found: TArray<TPPFoundName>;
    Result:= EvalPPExprScoped(AChunk.Args, ADefines, ANumeric, ACtx.Lookup, Unres, Assum, Found);
    NoteIfNames(AChunk, Found);
    if ((Length(Unres) > 0) or (Length(Assum) > 0)) and (ADepth = 0) then
    begin
      U:= Default(TPPUnresolvedIf);
      U.Line:= AChunk.Line + 1;
      K:= AChunk.SrcStart;
      while (K > 0) and (Bytes[K - 1] <> LF_BYTE) do
        Dec(K);
      U.Col  := AChunk.SrcStart - K + 1;
      U.Expr := AChunk.Args;
      U.Assumed:= Length(Unres) = 0; // an unresolved name decided the directive: say that one
      U.Names  := if U.Assumed then Assum else Unres;
      ACtx.Unresolved.Add(U);
    end;
    if PPTracePath <> '' then
    begin
      var Bare: TArray<string>;
      var BareResult: Boolean:= EvalPPExprScoped(AChunk.Args, ADefines, ANumeric, nil, Bare);
      PPTraceAppend(Format('%s'#9'%d'#9'%s'#9'%s'#9'%s'#9'%s',
        [ABaseDir, AChunk.Line + 1, BoolToStr(Result, True), BoolToStr(BareResult, True),
         string.Join(',', Unres), AChunk.Args.Replace(#9, ' ').Replace(#13, ' ').Replace(#10, ' ')]));
    end;
  end;

  // Emit the chunk's ORIGINAL input bytes [AStart, AEnd). If effectively active,
  // copy them verbatim; else blank them (EmitBlanked). Byte-level -> byte-exact.
  procedure BlankifyOrEmit(AStart, AEnd: Integer);
  var
    K: Integer;
  begin
    if not EffectivelyActive then
    begin
      EmitBlanked(AStart, AEnd);
      Exit;
    end;
    for K:= AStart to AEnd - 1 do
    begin
      // Copy from the BOM-blanked working buffer (Bytes), not ABytes, so a
      // leading UTF-8 BOM that was replaced with spaces below does not survive.
      AOut[AOutPos]:= Bytes[K];
      Inc(AOutPos);
    end;
  end;

  // A directive is ALWAYS blanked, regardless of active state -- directive text
  // never survives into the resolved output; the line ends inside it do.
  procedure BlankifyDirective(AStart, AEnd: Integer);
  begin
    EmitBlanked(AStart, AEnd);
  end;

  // 'defines-only' handling for an ACTIVE {$I name}: resolve, read, recurse the
  // SAME dictionaries so the child's defines mutate the parent, discard the
  // child's output. The {$I} directive itself is blanked by the caller.
  procedure ApplyIncludeDefines(const AName: string; const AChunk: TPPChunk);
  var
    Resolved : string ;
    SubBytes : TBytes ;
    SubOut   : TBytes ;
    SubPos   : Integer;
    Site     : TPPIncludeSite;
    SiteIdx  : Integer;
    K        : Integer;
  begin
    Resolved:= ResolveInclude(AName, ABaseDir, ANearSearch, ASearchPaths);
    if ACtx.Probes <> nil then
    begin
      var Probe: TPPIncludeProbe;
      Probe.Name   := AName;
      Probe.BaseDir:= ABaseDir;
      Probe.Path   := Resolved;
      ACtx.Probes.Add(Probe);
    end;
    if Resolved = '' then Exit; // unresolved -> nothing to apply (blank only)
    // 1.67 COND-EXT: the recursion below notes this include's directives (and scans its
    // inactive includes), so a later inactive directive naming it need not read it again.
    if ACtx.IncSeen <> nil then ACtx.IncSeen.AddOrSetValue(LowerCase(Resolved), True);
    SubBytes:= IncludeBytesUtf8(TSourceFile.ReadAllBytes(Resolved), Resolved); // 1.69 COND-EXT-ENC
    SetLength(SubOut, Length(SubBytes)); // throwaway (child text is discarded)
    SubPos:= 0;
    // N-06: reserve the site BEFORE recursing so a nested site lands after its
    // parent (source order); its Resolved bytes are filled in once SubOut is done.
    SiteIdx:= -1;
    if ASites <> nil then
    begin
      Site:= Default(TPPIncludeSite);
      Site.HostLine:= AChunk.Line + 1;
      K:= AChunk.SrcStart;
      while (K > 0) and (Bytes[K - 1] <> LF_BYTE) do
        Dec(K);
      Site.HostCol:= AChunk.SrcStart - K + 1;
      Site.Depth  := ADepth;
      Site.Path   := Resolved;
      Site.Section:= ACtx.Scanner.OpenSection;
      SiteIdx:= ASites.Add(Site);
    end;
    // Recurse with the SAME ADefines/ANumeric instances (NOT copies) so the
    // child's {$DEFINE}/{$UNDEF} are visible to the parent's later {$IFDEF}. The
    // child's BaseDir is the resolved include's own directory, and NearSearch is
    // threaded through so a nested {$I} resolves nearest-first from there too.
    // 1.69 PP-INC: the child level learns which include it walks (a copy: the lists are shared).
    var SubCtx: TPPRunCtx:= ACtx;
    SubCtx.IncPath := Resolved;
    SubCtx.IncEntry:= if ACtx.Probes <> nil then ACtx.Probes.Count - 1 else -1;
    SubCtx.IfNames:= if SiteIdx >= 0 then TList<TPPIfName>.Create else nil; // 2.13
    try
      PreprocessInto(
        SubBytes, ADefines, ANumeric, ASwitches, AIncludeMode,
        TPath.GetDirectoryName(Resolved), ANearSearch, ASearchPaths, ADepth + 1, ASites, SubCtx, SubOut, SubPos);
      if SiteIdx >= 0 then
      begin
        Site:= ASites[SiteIdx];
        Site.Resolved:= SubOut;
        Site.IfNames := SubCtx.IfNames.ToArray;
        if (Site.Section <> '') and not BeginsWithDeclaration(SubOut) then Site.Section:= '';
        ASites[SiteIdx]:= Site;
      end;
    finally
      SubCtx.IfNames.Free;
    end;
  end;

begin
  // v1.2.1 port change #3: a decoded UTF-8 BOM (the 3 bytes EF BB BF) at the
  // START of the input is encoding metadata, not source -- blank it
  // offset-preservingly so it never survives into the resolved text (mirrors
  // preprocess.js:57 input.charCodeAt(0)===0xFEFF -> ' '+slice, adapted to the
  // BYTE model: the JS blanks one decoded U+FEFF char to one space; the UTF-8
  // BOM is three bytes, and the offset-identity invariant requires blanking all
  // three to three spaces). Applies at EVERY recursion entry (so a defines-only
  // include body's own BOM is neutralized before it is scanned), never shifts
  // offsets, and leaves a BOM-less input untouched (identity copy). We make a
  // WORKING COPY (Bytes) because ABytes is const; all copying/blanking below
  // reads from Bytes, so the blanked BOM propagates through the lexer AND the
  // byte-copy path.
  Bytes:= ABytes;
  if (Length(Bytes) >= 3) and (Bytes[0] = $EF) and (Bytes[1] = $BB) and (Bytes[2] = $BF) then
  begin
    Bytes:= Copy(ABytes); // detach from ABytes before mutating (avoid aliasing)
    Bytes[0]:= 32;
    Bytes[1]:= 32;
    Bytes[2]:= 32;
  end;

  // Rebuild a string for the lexer (it re-encodes to UTF-8 internally, so the
  // byte offsets it returns index back into Bytes identically). We keep Bytes
  // as the authoritative byte source for all copying/blanking below.
  Src:= TEncoding.UTF8.GetString(Bytes);
  Chunks:= LexDirectives(Src);

  // 1.69 PP-INC: the top level records into ACtx.Regions as before; an entered include into a
  // list of its own, handed to ACtx.IncRegions (keyed by path + entry) when the level ends.
  OwnRegs:= (ADepth > 0) and (ACtx.IncRegions <> nil) and (ACtx.IncPath <> '');
  Regs:= if ADepth = 0 then ACtx.Regions else nil;
  if OwnRegs then Regs:= TList<TPPRegion>.Create;
  try

  // The base frame: active, branch taken, no outer-false (preprocess.js:50).
  SetLength(Stack, 1);
  Stack[0].Active       := True;
  Stack[0].TakenBranch  := True;
  Stack[0].AnyOuterFalse:= False;
  NextRegion:= 0;

  for C in Chunks do
  begin
    if C.Kind = ckText then
    begin
      // Lane INC2: a passthrough directive may be a compiler switch ({$R-}).
      var Body: string:= '';
      if (Length(C.Value) > DIRECTIVE_FRAME_LEN) and C.Value.StartsWith(DIRECTIVE_OPEN) then
        Body:= Copy(C.Value, Length(DIRECTIVE_OPEN) + 1, Length(C.Value) - DIRECTIVE_FRAME_LEN)
      else if (Length(C.Value) > STAR_DIRECTIVE_FRAME_LEN) and C.Value.StartsWith(STAR_DIRECTIVE_OPEN) then
        Body:= Copy(C.Value, Length(STAR_DIRECTIVE_OPEN) + 1, Length(C.Value) - STAR_DIRECTIVE_FRAME_LEN);
      if (Body <> '') and EffectivelyActive then
      begin
        ApplySwitchText(Body, ASwitches);
        ACtx.Scanner.NoteDirective(Body); // 2.13: SCOPEDENUMS decides what an enumeration declares
      end;
      // Lane INC3: only ACTIVE text declares anything an IF can see.
      if EffectivelyActive then ACtx.Scanner.Feed(C.Value);
      BlankifyOrEmit(C.SrcStart, C.SrcEnd);
      Continue;
    end;

    // Directive.
    // 1.67 COND-EXT: every directive feeds the conditional header, active or not.
    if ACtx.Conds <> nil then NoteConditional(ACtx.Conds, C, ADepth = 0);
    if (C.Dir = 'define') or (C.Dir = 'undef') then
    begin
      if EffectivelyActive then
      begin
        var Name: string:= FirstArgLower(C.Args);
        if Name <> '' then
        begin
          if C.Dir = 'define' then ADefines.AddOrSetValue(Name, True)
          else ADefines.Remove(Name);
        end;
      end;
      BlankifyDirective(C.SrcStart, C.SrcEnd);
      Continue;
    end;

    if (C.Dir = 'ifdef') or (C.Dir = 'ifndef') or (C.Dir = 'if') or (C.Dir = 'ifopt') then
    begin
      var OuterInactive: Boolean:= not EffectivelyActive;
      // Lane INC3: dcc never evaluates an IF inside an inactive branch, and its
      // outcome cannot matter there (Active needs not OuterInactive; the ELSE
      // stays off through AnyOuterFalse) -- so neither do we.
      var Cond: Boolean:= if C.Dir = 'ifdef' then ADefines.ContainsKey(LowerCase(C.Args))
        else if C.Dir = 'ifndef' then not ADefines.ContainsKey(LowerCase(C.Args))
        else if C.Dir = 'if' then (not OuterInactive) and EvalIf(C)
        else EvalIfOpt(C.Args, ASwitches); // lane INC2
      SetLength(Stack, Length(Stack) + 1);
      Stack[High(Stack)].Active       := Cond and (not OuterInactive);
      Stack[High(Stack)].TakenBranch  := Cond;
      Stack[High(Stack)].AnyOuterFalse:= OuterInactive;
      if TrackRegions then OpenBranch(C, True, Stack[High(Stack)].Active);
      BlankifyDirective(C.SrcStart, C.SrcEnd);
      Continue;
    end;

    if C.Dir = 'else' then
    begin
      // Mutate the TOP frame in place (a record in a dynamic array is a value
      // type; index the array directly so the write persists).
      Stack[High(Stack)].Active     := (not Stack[High(Stack)].TakenBranch)
                                       and (not Stack[High(Stack)].AnyOuterFalse);
      Stack[High(Stack)].TakenBranch:= True;
      if TrackRegions then OpenBranch(C, False, Stack[High(Stack)].Active);
      BlankifyDirective(C.SrcStart, C.SrcEnd);
      Continue;
    end;

    if C.Dir = 'elseif' then
    begin
      if Stack[High(Stack)].TakenBranch then
        Stack[High(Stack)].Active:= False
      else
      begin
        var Cond2: Boolean:= (not Stack[High(Stack)].AnyOuterFalse) and EvalIf(C);
        Stack[High(Stack)].Active:= Cond2 and (not Stack[High(Stack)].AnyOuterFalse);
        if Cond2 then Stack[High(Stack)].TakenBranch:= True;
      end;
      if TrackRegions then OpenBranch(C, False, Stack[High(Stack)].Active);
      BlankifyDirective(C.SrcStart, C.SrcEnd);
      Continue;
    end;

    if (C.Dir = 'endif') or (C.Dir = 'ifend') then
    begin
      if TrackRegions then CloseBranch(C.Line + 1);
      if Length(Stack) > 1 then SetLength(Stack, Length(Stack) - 1);
      BlankifyDirective(C.SrcStart, C.SrcEnd);
      Continue;
    end;

    // Lane INC2: {$I+} / {$I-} is the IOCHECKS switch, not an include.
    if (C.Dir = 'i') and (C.Args <> '') and CharInSet(C.Args[1], ['+', '-']) then
    begin
      if EffectivelyActive then ApplySwitchText('I' + C.Args, ASwitches);
      BlankifyDirective(C.SrcStart, C.SrcEnd);
      Continue;
    end;

    if (C.Dir = 'i') or (C.Dir = 'include') then
    begin
      // {$I}/{$INCLUDE} (preprocess.js:149-186, minus 'expand'). ALWAYS blank
      // the directive (no body splice). In 'defines-only', when the directive
      // is effectively active and within depth, also apply the .inc's defines
      // to the shared parent table.
      if EffectivelyActive
        and (ADepth < MAX_INCLUDE_DEPTH)
        and (AIncludeMode = 'defines-only') then
        ApplyIncludeDefines(StripQuotes(C.Args), C)
      else if (ACtx.Conds <> nil) and (AIncludeMode = 'defines-only') then
        ScanIncludeConditionals(StripQuotes(C.Args), ABaseDir, ANearSearch, ASearchPaths, ADepth + 1, ACtx); // 1.67 COND-EXT
      BlankifyDirective(C.SrcStart, C.SrcEnd);
      Continue;
    end;

    // Any other directive is blanked (the lexer routes unknown directives to
    // text chunks, so this is a guard).
    BlankifyDirective(C.SrcStart, C.SrcEnd);
  end;
  // 149 EX2: a region never closed ends on the file's last line.
  if TrackRegions and (Length(RegOpen) > 0) then
  begin
    var LastLine: Integer:= 1;
    for var B: Byte in Bytes do
      if B = LF_BYTE then Inc(LastLine);
    while Length(RegOpen) > 0 do CloseBranch(LastLine);
  end;
  if OwnRegs then
    for var R: TPPRegion in Regs do
    begin
      var IR: TPPIncludeRegion;
      IR.Path  := ACtx.IncPath;
      IR.Entry := ACtx.IncEntry;
      IR.Region:= R;
      ACtx.IncRegions.Add(IR);
    end;
  finally
    if OwnRegs then Regs.Free;
  end;
end;

// N-06: the shared body of both TPPOptions overloads; ASites may be nil (no
// site collection -- the original behavior).
function PreprocessWithSites(const AUtf8: TBytes; const AOptions: TPPOptions;
  ASites: TList<TPPIncludeSite>; var AReport: TPPReport): TBytes;
var
  Ctx    : TPPRunCtx;
  Src    : IPPUnitSource;
  Lookup : TPPNameLookup;
  Defines: TDictionary<string, Boolean>;
  Numeric: TDictionary<string, Integer>;
  Switches: TDictionary<string, Boolean>;
  D      : string           ;
  P      : TPair<string, Integer>;
  S      : TPair<string, Boolean>;
  OutPos : Integer          ;
begin
  SetLength(Result, Length(AUtf8));
  OutPos:= 0;

  Defines:= TDictionary<string, Boolean>.Create;
  Numeric:= TDictionary<string, Integer>.Create;
  Switches:= TDictionary<string, Boolean>.Create;
  Ctx:= Default(TPPRunCtx);
  Ctx.Scanner   := TPPDeclScanner.Create;
  Ctx.Unresolved:= TList<TPPUnresolvedIf>.Create;
  Ctx.Regions   := TList<TPPRegion>.Create; // 149 EX2
  Ctx.Probes    := TList<TPPIncludeProbe>.Create; // INCR18
  Ctx.IfNames   := TList<TPPIfName>.Create; // 2.13
  if AOptions.CollectConditionals then // 1.67 COND-EXT
  begin
    Ctx.Conds  := TDictionary<string, Integer>.Create;
    Ctx.IncSeen:= TDictionary<string, Boolean>.Create;
    Ctx.Scanned:= TList<string>.Create; // 1.69 COND-SEL-INACT
  end;
  if AOptions.CollectIncludeRegions then Ctx.IncRegions:= TList<TPPIncludeRegion>.Create; // 1.69 PP-INC
  Ctx.IncEntry:= -1;
  Src:= PPUnitSource;
  try
    { Lane INC3: an IF name resolves in the constants declared earlier in the
      active text, then in the uses-clause units (last listed first, as dcc
      searches them), then in System. A dotted name asks its unit directly. }
    Lookup:=
      function(const AName: string; out AValue: TPPValue): TPPNameKind
      var
        D: TPPDecl;
        P: Integer;
        U: TArray<string>;
      begin
        AValue:= Default(TPPValue);
        P:= LastDelimiter('.', AName);
        if P > 0 then
        begin
          var Before: string:= Copy(AName, 1, P - 1);
          var Dot: Integer:= LastDelimiter('.', Before);
          { 2.13: Name.Member with a declared name that is no unit: dcc asks for the name only, Declared(TEnum.NoSuchValue) holds too }
          if (Dot = 0) and Ctx.Scanner.TryGet(Before, D) then Exit(pnkDeclared);
          if Src = nil then Exit(LibraryMissKind(Src, Numeric));
          Result:= Src.LookupInUnit(Before, Copy(AName, P + 1, MaxInt), AValue);
          if Result not in [pnkUnknown, pnkNoEvidence] then Exit;
          var Miss: TPPNameKind:= LibraryMissKind(if Result = pnkNoEvidence then IPPUnitSource(nil) else Src, Numeric);
          if Result = pnkUnknown then Exit(Miss); { Before is a unit, and it answered }
          if Dot = 0 then
          begin
            for var UnitName: string in Ctx.Scanner.UsedUnits + ['System'] do
              if Src.LookupInUnit(UnitName, Before, AValue) not in [pnkUnknown, pnkNoEvidence] then
              begin
                AValue:= Default(TPPValue);
                Exit(pnkDeclared);
              end;
            Exit(Miss);
          end;
          { Unit.TEnum.Value: here the member counts. One that nobody listed (a class member) is not known. }
          Result:= Src.LookupInUnit(Copy(Before, 1, Dot - 1), Copy(AName, Dot + 1, MaxInt), AValue);
          if Result in [pnkUnknown, pnkNoEvidence] then
            Result:= if Src.LookupInUnit(Copy(Before, 1, Dot - 1), Copy(Before, Dot + 1, MaxInt), AValue) in [pnkUnknown, pnkNoEvidence] then Miss
              else pnkNoEvidence;
          Exit;
        end;
        if Ctx.Scanner.TryGet(AName, D) then
        begin
          if D.IsTypedConst then Exit(pnkTypedConst);
          if not (D.IsTrueConst and D.HasValue) then Exit(pnkDeclared);
          AValue:= D.Value;
          Exit(pnkConst);
        end;
        if Src = nil then Exit(LibraryMissKind(Src, Numeric));
        U:= Ctx.Scanner.UsedUnits;
        { 2.3 DECLFIX23: a miss proves absence only when every unit searched could answer; one
          unit nobody could ask (pnkNoEvidence) keeps the no-evidence answer for the whole name. }
        var Unasked: Boolean:= False;
        for var I: Integer:= High(U) downto 0 do
        begin
          Result:= Src.LookupInUnit(U[I], AName, AValue);
          Unasked:= Unasked or (Result = pnkNoEvidence);
          if Result not in [pnkUnknown, pnkNoEvidence] then Exit;
        end;
        Result:= Src.LookupInUnit('System', AName, AValue);
        Unasked:= Unasked or (Result = pnkNoEvidence);
        if Result not in [pnkUnknown, pnkNoEvidence] then Exit;
        Result:= LibraryMissKind(if Unasked then IPPUnitSource(nil) else Src, Numeric);
      end;
    Ctx.Lookup:= Lookup;
    Ctx.Scanner.OnEvalConst:=
      function(const AExpr: string; out AValue: TPPValue): Boolean
      begin
        Result:= TryEvalPPConst(AExpr, Defines, Numeric, Lookup, AValue);
      end;
    // Seed the live defines set from the profile ONCE (already lowercased); the
    // recursion then SHARES these instances (never re-seeds per include).
    for D in AOptions.Profile.Defines do
      if D <> '' then Defines.AddOrSetValue(LowerCase(D), True);
    for P in AOptions.Profile.NumericDefines do
      Numeric.AddOrSetValue(LowerCase(P.Key), P.Value);
    for S in AOptions.Profile.Switches do // lane INC2: {$IFOPT} states, later wins
      Switches.AddOrSetValue(LowerCase(S.Key), S.Value);

    { P1 (extractor 1.19.0-alpha): a Delphi 12+ multi-line string literal is
      neutralised BEFORE the directive lexer sees it -- unconditionally, unlike
      the opt-in tolerance pass below, because it is valid source both layers
      mis-read (see NeutralizeMultilineStrings). Same length, every LF kept, so
      the offset-identity invariant is untouched; a file without such a literal
      is passed through as the very same array. }
    PreprocessInto(
      NeutralizeMultilineStrings(AUtf8), Defines, Numeric, Switches, AOptions.IncludeMode, AOptions.BaseDir,
      AOptions.NearSearch, AOptions.SearchPaths, 0, ASites, Ctx, Result, OutPos);
    AReport.Unresolved:= Ctx.Unresolved.ToArray;
    AReport.Exported  := Ctx.Scanner.ExportedDecls;
    AReport.UsedUnits := Ctx.Scanner.UsedUnits;
    AReport.Regions   := Ctx.Regions.ToArray; // 149 EX2
    AReport.Probes    := Ctx.Probes.ToArray;  // INCR18
    AReport.IfNames   := Ctx.IfNames.ToArray; // 2.13
    if Ctx.Conds <> nil then AReport.Conditionals:= ConditionalsOf(Ctx.Conds); // 1.67 COND-EXT
    if Ctx.Scanned <> nil then AReport.ScannedIncludes:= Ctx.Scanned.ToArray;   // 1.69 COND-SEL-INACT
    if Ctx.IncRegions <> nil then AReport.IncludeRegions:= Ctx.IncRegions.ToArray; // 1.69 PP-INC
  finally
    Ctx.IncRegions.Free; // 1.69 PP-INC (nil when not collected)
    Ctx.Scanned.Free;    // 1.69 COND-SEL-INACT (nil when not collected)
    // The two closures share one frame that holds Lookup: clear every
    // reference or the frame keeps itself alive.
    Ctx.Scanner.OnEvalConst:= nil;
    Ctx.Lookup:= nil;
    Lookup:= nil;
    Ctx.Unresolved.Free;
    Ctx.Regions.Free; // 149 EX2
    Ctx.Probes.Free;  // INCR18
    Ctx.IfNames.Free; // 2.13
    Ctx.IncSeen.Free; // 1.67 COND-EXT (nil when not collected)
    Ctx.Conds.Free;
    Ctx.Scanner.Free;
    Switches.Free;
    Numeric.Free;
    Defines.Free;
  end;

  // v1.2.1 port change #5: the OPT-IN dcc-tolerance pass runs over the fully
  // resolved TOP-LEVEL buffer only (never inside include recursion -- includes
  // contribute defines, not text). ApplyTolerances REPLACES one whitespace
  // byte per fixed line with ';', so Length(Result) is untouched and the
  // offset-identity invariant survives by construction.
  if AOptions.Tolerances then
    ApplyTolerances(Result);
  RewriteUnknownForms(Result, AUtf8); { 2.10: always, these forms are legal }
  BlankHeadJunk(Result, AUtf8);       { 2.14: always, the unit behind the text is good }
end;

function Preprocess(const AUtf8: TBytes; const AOptions: TPPOptions): TBytes; overload;
var
  Report: TPPReport;
begin
  Report:= Default(TPPReport);
  Result:= PreprocessWithSites(AUtf8, AOptions, nil, Report);
end;

function PreprocessReport(const AUtf8: TBytes; const AOptions: TPPOptions;
  out AReport: TPPReport): TBytes;
var
  Sites: TList<TPPIncludeSite>;
begin
  AReport:= Default(TPPReport);
  Sites:= TList<TPPIncludeSite>.Create;
  try
    Result:= PreprocessWithSites(AUtf8, AOptions, Sites, AReport);
    AReport.Sites:= Sites.ToArray;
    AReport.ActiveFp:= PPActiveCodeFingerprint(Result, AReport.Sites); // 1.67 COND-EXT
  finally
    Sites.Free;
  end;
end;

function PPActiveCodeFingerprint(const AOutput: TBytes; const ASites: TArray<TPPIncludeSite>): string;
var
  H   : THashSHA1;
  Site: TPPIncludeSite;
  Path: TBytes;
  Norm: TBytes;
begin
  H:= THashSHA1.Create;
  // 2.3 G3IFDEF: an inactive branch is blanked byte for byte to spaces with only LF kept,
  // so hash every other control byte (CR, tab, ...) AS a space: an empty branch then
  // hashes the same taken or not. Same length, so token boundaries are unchanged.
  Norm:= Copy(AOutput);
  for var K: Integer:= 0 to High(Norm) do
    if (Norm[K] < SPACE_BYTE) and (Norm[K] <> LF_BYTE) then Norm[K]:= SPACE_BYTE;
  if Length(Norm) > 0 then H.Update(Norm, Length(Norm));
  for Site in ASites do
  begin
    Path:= TEncoding.UTF8.GetBytes(LowerCase(Site.Path));
    if Length(Path) > 0 then H.Update(Path, Length(Path));
    if Length(Site.Resolved) > 0 then H.Update(Site.Resolved, Length(Site.Resolved));
  end;
  Result:= Copy(LowerCase(H.HashAsString), 1, PP_ACTIVE_FP_LEN);
end;

function Preprocess(const AUtf8: TBytes; const AOptions: TPPOptions;
  out ASites: TArray<TPPIncludeSite>): TBytes; overload;
var
  Sites: TList<TPPIncludeSite>;
begin
  Sites:= TList<TPPIncludeSite>.Create;
  try
    var Report: TPPReport:= Default(TPPReport);
    Result:= PreprocessWithSites(AUtf8, AOptions, Sites, Report);
    ASites:= Sites.ToArray;
  finally
    Sites.Free;
  end;
end;

function Preprocess(const AUtf8: TBytes; const AProfile: TDefineProfile): TBytes; overload;
var
  Opts: TPPOptions;
begin
  // Delegate to the include-aware overload with includes OFF and no base dir,
  // so the output is byte-identical to the pre-Task-6 behavior (includes were
  // blanked, their defines ignored). NearSearch is irrelevant in 'off' mode (no
  // include is ever resolved), but set it explicitly rather than rely on the
  // Boolean zero-init.
  Opts:= TPPOptionsDefault;
  Opts.Profile    := AProfile;
  Opts.IncludeMode:= 'off';
  Opts.BaseDir    := '';
  Result:= Preprocess(AUtf8, Opts);
end;

function PPTracePath: string;
begin
  Result:= GTracePath;
end;

procedure PPTraceAppend(const ALine: string);
begin
  if GTracePath = '' then Exit;
  TMonitor.Enter(GTraceLock);
  try
    TFile.AppendAllText(GTracePath, ALine + #13#10);
  finally
    TMonitor.Exit(GTraceLock);
  end;
end;

// PP_TRACE_ENV: '' = off; 1 / true / yes = flag -> the file under %TEMP% (+ one
// stderr NOTE); anything else = the trace file path itself.
function ResolveTracePath: string;
var
  Raw: string;
begin
  Raw:= GetEnvironmentVariable(PP_TRACE_ENV);
  if Raw = '' then Exit('');
  if SameText(Raw, '1') or SameText(Raw, 'true') or SameText(Raw, 'yes') then
  begin
    Result:= TPath.Combine(TPath.GetTempPath, PP_TRACE_FILE);
    try
      Writeln(ErrOutput, 'NOTE: ' + PP_TRACE_ENV + '=' + Raw + ' is a flag; tracing to ' + Result);
    except
      on EInOutError do ; // no console (IDE / service): the NOTE is best-effort  // dl:ok empty-on-handler@59cd
    end;
  end
  else
    Result:= Raw;
end;

initialization
  GTracePath:= ResolveTracePath;
  GTraceLock:= TObject.Create;
finalization
  FreeAndNil(GFolderNames);
  GTraceLock.Free;
  // Release the process-lifetime subdir cache (v1.2.1 port change #2). Lazily
  // created in SubdirsOf; may be nil if the widened search was never used.
  GSubdirCache.Free;

end.
