unit DRagLint.Preprocess.Types;

// Shared records for the in-process Delphi port of the tree-sitter-delphi13
// preprocessor. Chunk shapes mirror lexer.js; TDefineProfile is the active
// define set the resolver (Task 6) derives from a .dproj or platform built-ins.
// NOTE: directive literals like '{$' are STRING constants; never write a bare
// brace inside a // comment-free zone... comments here use // exclusively.

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  /// <summary>A lexed chunk: plain text or a recognized compiler directive.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Preprocess.Types.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPChunkKind = (ckText, ckDirective);

  /// <summary>One chunk from the directive lexer. Value is set for ckText;
  /// Dir (lowercased keyword) + Args for ckDirective. SrcStart/SrcEnd are byte
  /// offsets into the input; Line is 0-based (matches lexer.js lineAt).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Preprocess.Lexer.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpPpLex (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Core.Indexer.BuildPpDirectiveRows (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Lint.IfdefUndefined.ScanSource (DRagLint.Lint.IfdefUndefined.pas) ?, [drag-lint]DRagLint.Preprocess.IsIncludeDirective (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.Lexer.LexDirectives (DRagLint.Preprocess.Lexer.pas), [drag-lint]DRagLint.Preprocess.Lexer.LexDirectives.EmitDirective (DRagLint.Preprocess.Lexer.pas), [drag-lint]DRagLint.Preprocess.Lexer.LexDirectives.FlushText (DRagLint.Preprocess.Lexer.pas), [drag-lint]DRagLint.Preprocess.NoteConditional (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.PreprocessInto (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.PreprocessInto.ApplyIncludeDefines (DRagLint.Preprocess.pas) ?,
  /// [drag-lint]DRagLint.Preprocess.PreprocessInto.EvalIf (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.PreprocessInto.OpenBranch (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.ScanIncludeConditionals (DRagLint.Preprocess.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Lint.IfdefUndefined, [drag-lint]DRagLint.Preprocess, [drag-lint]DRagLint.Preprocess.Lexer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPChunk = record
    Kind    : TPPChunkKind;
    Value   : string ;
    Dir     : string ;
    Args    : string ;
    SrcStart: Integer;
    SrcEnd  : Integer;
    Line    : Integer;
  end;

  /// <summary>The active define profile for one preprocess run. Defines are
  /// lowercased symbol names; NumericDefines maps a lowercased name to an
  /// integer (for {$IF CompilerVersion >= 37} style checks).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.LintRun.pas) ?, [drag-lint]declaration (DRagLint.Core.Indexer.pas) ?, [drag-lint,drag-lint-config]declaration (DRagLint.Core.Interfaces.pas), [drag-lint]declaration (DRagLint.Diagnostics.ParseCache.pas) ?, [drag-lint]declaration (DRagLint.Index.Closure.pas) ?, [drag-lint]declaration (DRagLint.Index.PPUnitSource.pas) ?, [drag-lint]declaration (DRagLint.Preprocess.pas) ?, [drag-lint]declaration (DRagLint.Preprocess.Profile.pas) ?, [drag-lint,drag-lint-config]declaration (DRagLint.Preprocess.Types.pas), [drag-lint]declaration (DRagLint.Project.CondSelect.pas) ?, [drag-lint]declaration (DRagLint.Project.DefineProfile.pas) ?, [drag-lint]declaration (DRagLint.V290.UsesReach.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ProjectSectionFiles (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.LintRun.BuildProjectFileScope (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.InstallFileProfileResolver (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ResolveIndexProfile (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoPpProfile (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.PpProfileValueLines (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.ScmFind.SetUpDefines (DRagLint.CLI.ScmFind.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ProfileForFile (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.SetPreprocess (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Diagnostics.ParseCache.TAstParseCache.ProfileFor (DRagLint.Diagnostics.ParseCache.pas) ?, [drag-lint]DRagLint.Diagnostics.ParseCache.TAstParseCache.SetPreprocess (DRagLint.Diagnostics.ParseCache.pas) ?, [drag-lint]DRagLint.Diagnostics.ParseCache.TAstParseCache.SetProfileResolver (DRagLint.Diagnostics.ParseCache.pas) ?,
  /// [drag-lint]DRagLint.Index.Closure.TClosureResolver.Create (DRagLint.Index.Closure.pas), [drag-lint]DRagLint.Index.Closure.TClosureResolver.SetPreprocess (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.Index.PPUnitSource.InstallPPUnitSource (DRagLint.Index.PPUnitSource.pas) ?, [drag-lint]DRagLint.Index.PPUnitSource.TPPUnitSourceResolver.Create (DRagLint.Index.PPUnitSource.pas) ?, [drag-lint]DRagLint.Preprocess.Preprocess/2 (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.Profile.BuiltinsProfile (DRagLint.Preprocess.Profile.pas) ?, [drag-lint]DRagLint.Preprocess.Profile.ProfileFromDproj (DRagLint.Preprocess.Profile.pas) ?, [drag-lint]DRagLint.Project.CondSelect.ActiveFpOf (DRagLint.Project.CondSelect.pas) ?, [drag-lint]DRagLint.Project.CondSelect.CompareCandidate (DRagLint.Project.CondSelect.pas) ?, [drag-lint]DRagLint.Project.CondSelect.CondProfileDelta (DRagLint.Project.CondSelect.pas) ?,
  /// [drag-lint]DRagLint.Project.CondSelect.EffectiveNumerics (DRagLint.Project.CondSelect.pas) ?, [drag-lint]DRagLint.Project.CondSelect.EffectiveSwitches (DRagLint.Project.CondSelect.pas) ?, [drag-lint]DRagLint.Project.CondSelect.ProfileWithBaseSymbol (DRagLint.Project.CondSelect.pas) ?, [drag-lint]DRagLint.Project.CondSelect.SelectCopies (DRagLint.Project.CondSelect.pas) ?, [drag-lint]DRagLint.Project.DefineProfile.DigestOf (DRagLint.Project.DefineProfile.pas) ?, [drag-lint]DRagLint.Project.DefineProfile.TProjectProfileCache.Configure (DRagLint.Project.DefineProfile.pas) ?, [drag-lint]DRagLint.Project.DefineProfile.TProjectProfileCache.ProfileForFile (DRagLint.Project.DefineProfile.pas) ?, [drag-lint]DRagLint.V290.UsesReach.TUsesReach.ActiveNames (DRagLint.V290.UsesReach.pas) ?, [drag-lint]DRagLint.V290.UsesReach.TUsesReach.LoadProfiles (DRagLint.V290.UsesReach.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.ScmFind, [drag-lint]DRagLint.Core.Indexer, [drag-lint,drag-lint-config]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Diagnostics.ParseCache, [drag-lint]DRagLint.Index.Closure, [drag-lint]DRagLint.Index.PPUnitSource, [drag-lint]DRagLint.Preprocess, [drag-lint]DRagLint.Preprocess.Profile, [drag-lint,drag-lint-config]DRagLint.Preprocess.Types, [drag-lint]DRagLint.Project.CondSelect, [drag-lint]DRagLint.Project.DefineProfile, [drag-lint]DRagLint.V290.UsesReach</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDefineProfile = record
    Defines       : TArray<string>;
    /// <summary>Lowercased name -> integer for {$IF NAME op N}; a later pair for
    /// the same name wins (lane INC2: a valued DCC_Define such as DEBUG2=3, and the
    /// compiler's CompilerVersion / RTLVersion).</summary>
    NumericDefines: TArray<TPair<string, Integer>>;
    /// <summary>Lane INC2: compiler switch states for {$IFOPT X+}: a lowercased
    /// switch letter -> True for '+'; a later pair for the same letter wins. Empty
    /// = every {$IFOPT} is False (the pre-INC2 behaviour).</summary>
    Switches      : TArray<TPair<string, Boolean>>;
  end;

  /// <summary>PP-Task-6: options carrier for a Preprocess run that handles
  /// includes. Profile is the active define profile (as above). IncludeMode is
  /// the {$I}/{$INCLUDE} handling strategy: 'off' blanks the directive and
  /// ignores its defines; 'defines-only' reads the .inc, applies its
  /// {$DEFINE}/{$UNDEF} to the PARENT's live defines set, then blanks the
  /// directive (NO body splice -- offsets stay 1:1). The 'expand' body-splice
  /// mode of preprocess.js is deliberately NOT ported (it breaks the
  /// offset-identity invariant). BaseDir is the directory a relative include
  /// name resolves against; '' disables resolution (every include blanks).
  /// NearSearch (v1.2.1 port change #2) widens {$I} resolution beyond BaseDir:
  /// when True (the default via TPPOptionsDefault), the resolver also tries
  /// BaseDir's immediate subdirs, then up to 3 parent levels each with their
  /// immediate subdirs, nearest first (real layouts: EurekaLog Source\Common\,
  /// AsyncPro PrnDrv\Win9xME\ -> source\). When False, resolution is strict
  /// BaseDir-only (the pre-#2 behavior). A default-initialized TPPOptions has
  /// NearSearch=False (Boolean zero), so callers that want the widened search
  /// must set it True -- use TPPOptionsDefault to get the JS-matching default.</summary>
  /// Tolerances (v1.2.1 port change #5) opts into the dcc-tolerance pass
  /// (DRagLint.Preprocess.Tolerance): after the chunk walk, constructs that
  /// dcc32 accepts with a missing ';' (final routine-directive group;
  /// array[..]-of-T last record field) get the ';' by REPLACING one adjacent
  /// whitespace byte -- offset-identity preserved trivially. Default False
  /// (opt-in, matching preprocess.js options.tolerances).
  /// SearchPaths (lane INC) are absolute directories a relative include name is
  /// tried in AFTER BaseDir and BEFORE the NearSearch widening -- the build's
  /// own search path, as dcc resolves an include. Empty (the default) keeps the
  /// BaseDir + NearSearch behaviour unchanged.
  /// CollectConditionals (1.67 COND-EXT) asks a PreprocessReport run for the
  /// file's conditional header (TPPReport.Conditionals): every define symbol the
  /// file and every include it reaches test, define or undefine, active and
  /// inactive branches alike -- an include in an inactive branch is read for its
  /// directives only. False (the default) collects nothing and reads no extra
  /// file; the output bytes never depend on it.
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Preprocess.pas) ?, [drag-lint,drag-lint-config]declaration (DRagLint.Preprocess.Types.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoPreprocessFile (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.ExtractParse (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.HostIncContexts (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess (DRagLint.Diagnostics.ParseCache.pas) ?, [drag-lint]DRagLint.Diagnostics.ParseCache.TAstParseCache.HostIncludeSites (DRagLint.Diagnostics.ParseCache.pas) ?, [drag-lint]DRagLint.Diagnostics.ParseCache.TAstParseCache.UnresolvedIfs (DRagLint.Diagnostics.ParseCache.pas) ?, [drag-lint]DRagLint.Index.Closure.TClosureResolver.TryPreprocessWithSites (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.Index.PPUnitSource.TPPUnitSourceResolver.Scan (DRagLint.Index.PPUnitSource.pas) ?,
  /// [drag-lint]DRagLint.Preprocess.Preprocess/2 (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.Preprocess/3 (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.PreprocessReport (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.PreprocessWithSites (DRagLint.Preprocess.pas) ?, [drag-lint,drag-lint-config]DRagLint.Preprocess.Types.TPPOptionsDefault (DRagLint.Preprocess.Types.pas), [drag-lint]DRagLint.Project.CondSelect.ActiveFpOf (DRagLint.Project.CondSelect.pas) ?, [drag-lint]DRagLint.V290.UsesReach.TUsesReach.ActiveNames (DRagLint.V290.UsesReach.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Diagnostics.ParseCache, [drag-lint]DRagLint.Index.Closure, [drag-lint]DRagLint.Index.PPUnitSource, [drag-lint]DRagLint.Preprocess, [drag-lint,drag-lint-config]DRagLint.Preprocess.Types, [drag-lint]DRagLint.Project.CondSelect, [drag-lint]DRagLint.V290.UsesReach</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPOptions = record
    Profile    : TDefineProfile;
    IncludeMode: string        ;
    BaseDir    : string        ;
    NearSearch : Boolean       ;
    Tolerances : Boolean       ;
    SearchPaths: TArray<string>;
    CollectConditionals: Boolean; // 1.67 COND-EXT: fill TPPReport.Conditionals
    CollectIncludeRegions: Boolean; // 1.69 PP-INC: fill TPPReport.IncludeRegions (off = no change)
  end;

  /// <summary>2.13: a declaration named in the expression of an IF or ELSEIF that a run evaluated: a constant, or any
  /// symbol in Declared(..). A name that is only a define is none.</summary>
  /// <remarks>The parser never sees it, because the run blanks every directive; the indexer writes it as a reference.</remarks>
  TPPIfName = record
    /// <summary>The name as written, without the unit.</summary>
    Name    : string ;
    /// <summary>The unit written in front of it ('uK' of uK.LEVEL), or ''.</summary>
    UnitName: string ;
    /// <summary>1-based line of the name in the file that holds the directive.</summary>
    Line    : Integer;
    /// <summary>1-based character column of the name.</summary>
    Col     : Integer;
  end;

  /// <summary>N-06: one ACTIVE, RESOLVED {$I}/{$INCLUDE} site met by a
  /// 'defines-only' preprocess run. HostLine/HostCol are the 1-based line and
  /// column of the directive's opening brace in the file that contains it (the
  /// top-level file at Depth 0, the including .inc at Depth 1+). Path is the
  /// absolute resolved include path. Resolved holds the include's preprocessed
  /// bytes exactly as the recursion produced them -- under the host's live
  /// defines at that point -- so a consumer parses those, never re-preprocesses.</summary>
  /// <remarks>
  /// Unresolved, inactive and over-depth includes produce no site.
  /// Sites are recorded in source order (a nested site follows its parent).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Indexer.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ParseCache.pas) ?, [drag-lint]declaration (DRagLint.Index.Closure.pas) ?, [drag-lint]declaration (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]declaration (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.CLI.LintRun.InstallLintIncludeContexts (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoPreprocessFile (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Core.Indexer.IncludePatchSpots (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.HostIncContexts (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.RememberIncludeSites (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess (DRagLint.Diagnostics.ParseCache.pas) ?, [drag-lint]DRagLint.Diagnostics.ParseCache.TAstParseCache.HostIncludeSites (DRagLint.Diagnostics.ParseCache.pas) ?,
  /// [drag-lint]DRagLint.Index.Closure.TClosureResolver.Resolve.ScanIncludes (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.Index.Closure.TClosureResolver.TryPreprocessWithSites (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.ApplyIncludeScopedEnums (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.BuildFileIncludeRows (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.ComposeBytes (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.ComposeIncludeText (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.DropIncludePlaceholders (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.ExtractIncludeUses/4 (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.ExtractIncludeUses/5 (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.IncludeEffect (DRagLint.Index.IncludeUses.pas) ?,
  /// [drag-lint]DRagLint.Index.IncludeUses.MarkBodyExprIncludes (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.MarkUsesListIncludes (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Preprocess.PPActiveCodeFingerprint (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.Preprocess/3 (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.PreprocessInto (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.PreprocessInto.ApplyIncludeDefines (DRagLint.Preprocess.pas), [drag-lint]DRagLint.Preprocess.PreprocessReport (DRagLint.Preprocess.pas) ?, [drag-lint]DRagLint.Preprocess.PreprocessWithSites (DRagLint.Preprocess.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Diagnostics.ParseCache, [drag-lint]DRagLint.Index.Closure, [drag-lint]DRagLint.Index.IncludeUses, [drag-lint]DRagLint.Preprocess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPIncludeSite = record
    HostLine: Integer;
    HostCol : Integer;
    Depth   : Integer;
    Path    : string ;
    Resolved: TBytes ;
    /// <summary>2.13: the declarations the IFs of this include's own text name, under this host.</summary>
    IfNames : TArray<TPPIfName>;
    /// <summary>2.16: the word of the declaration section the host has open at the directive (type, const, var, resourcestring) when
    /// the include begins with a declaration and no such word of its own (`type`, then an include with `TX = class`); else ''.</summary>
    Section : string;
  end;

  /// <summary>INCR18: one ACTIVE {$I} / {$INCLUDE} directive a 'defines-only'
  /// run tried to resolve, whether a file answered or not.</summary>
  /// <remarks>
  /// Name is the include name as written (quotes stripped), BaseDir the folder
  /// it was resolved from (the top-level file's folder at depth 0, the including
  /// file's folder below), Path the absolute file that answered or '' when none
  /// did. Probes come in the order the run met them, nested ones after their
  /// parent; inactive and over-depth directives are not probed. Together with
  /// the top-level bytes they name everything the run read from disk, so a
  /// caller that keeps a result between runs can tell when it went stale:
  /// PPResolveInclude answers another Path, or a Path's content changed.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Indexer.pas), declaration (DRagLint.Index.Closure.pas), DRagLint.Core.Indexer.InactiveIncludes (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.RememberIncludeSites (DRagLint.Core.Indexer.pas), DRagLint.Index.Closure.TClosureResolver.StampDeps (DRagLint.Index.Closure.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Index.Closure, DRagLint.Preprocess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPIncludeProbe = record
    Name   : string;
    BaseDir: string;
    Path   : string;
  end;

const
  /// <summary>2.13: an entry of a host's recorded include list for an include that was FOUND: the mark, then the key of the search
  /// path (empty = none), the folder it was asked from, the name as written and the file that answered, with a star between them. The
  /// host is stale once the same question has another answer (a nearer file of that name). It starts with the mark of an include that
  /// was not found, so a reader of files that exist passes it by.</summary>
  FOUND_INCLUDE_MARK = '?+';
  /// <summary>Between the parts of a FOUND_INCLUDE_MARK entry; no Windows file name holds it.</summary>
  FOUND_INCLUDE_SEP = '*';
  /// <summary>schema_meta key prefix of one search path for includes (folders with a semicolon between them); the rest of the key is
  /// the first part of the entries that were found with it.</summary>
  INCLUDE_SEARCH_META_KEY = 'include_search:';

/// <summary>Returns a TPPOptions initialized to the JS-oracle defaults:
/// IncludeMode 'off', empty BaseDir, and NearSearch True (matching
/// preprocess.js's options.nearSearch !== false default). Use this instead of
/// Default(TPPOptions) when constructing options so the widened include search
/// is on unless a caller explicitly opts out.</summary>
/// <returns><!-- drag-lint:auto -->TPPOptions -- Observed: Default(TPPOptions).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.TIndexer.ExtractParse (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.HostIncContexts (DRagLint.Core.Indexer.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.HostIncludeSites (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.UnresolvedIfs (DRagLint.Diagnostics.ParseCache.pas)</para>
/// <para>Calls: Default</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TPPOptionsDefault: TPPOptions;

/// <summary>Replaces every CR that is NOT followed by LF with LF, so a
/// tree-sitter parse numbers its rows the way an editor does.</summary>
/// <param name="ASource">UTF-8 source bytes. NOT modified.</param>
/// <returns>The input unchanged when it holds no lone CR (the 99.5% case),
/// otherwise a normalised COPY of it.</returns>
/// <remarks>
/// Pure, and byte-for-byte LENGTH PRESERVING, so every stored offset
/// stays valid. Idempotent, so applying it at more than one stage is harmless.
/// <para>Lives HERE, in the extractor hash surface, and not beside either of its
/// callers: the indexer half must be inside that surface so a change to it trips
/// DLT.T4fs1.ExtractorVersionGuard, and this unit is a leaf (it uses nothing but the
/// RTL) so both callers can reach it without a cycle. It is deliberately NOT in
/// DRagLint.Parser.Delphi13, because DRagLint.Diagnostics.ParseCache avoids
/// importing that unit on purpose -- see the duplicate-global note beside its
/// own tree_sitter_delphi13 declaration.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.ParseCache.TAstParseCache.ApplyPreprocess (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.HostIncludeSites (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.UnresolvedIfs (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Index.CallResolver.TCallResolver.WithStatementsOf (DRagLint.Index.CallResolver.pas), DRagLint.LSP.Feature.FoldingRange.TLspFoldingRangeFeature.Handle (DRagLint.LSP.Feature.FoldingRange.pas)</para>
/// <para>Calls: Copy</para>
/// <para>Returns: Copy(ASource, 0, Length(ASource))</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 27 lines (full implementation)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NormalizeLoneCR(const ASource: TBytes): TBytes;

implementation

function TPPOptionsDefault: TPPOptions;
begin
  Result := Default(TPPOptions);
  Result.IncludeMode := 'off';
  Result.NearSearch  := True;
  // v1.2.1 #5: the dcc-tolerance pass is OPT-IN (JS default: tolerances off).
  Result.Tolerances  := False;
  Result.CollectConditionals:= False; // 1.67 COND-EXT: opt-in (the indexer asks for host files)
end;

{ WHY THIS EXISTS. Delphi accepts CR, LF and CRLF as line terminators, and so do
  .NET, VS Code and the RAD Studio IDE. tree-sitter counts rows by LF ONLY, so a
  lone CR does not advance its row counter and EVERY line the engine reports
  after that byte is one lower than any editor shows.

  Measured (session 58): C:\Projects\DataCopy\Tests\Test.UsageWiring.pas holds
  exactly one bare CR, at byte 11642 -- `implementation<CR><CR><LF>` -- and from
  there on the engine reported line N for the editor's line N+1.

  WHY IT IS WORSE THAN A COSMETIC OFFSET. `allow --fix-line N` writes the review
  marker to the line the user read off the report, so it lands one line off --
  the same data-damage shape DataCopy reported in
  INBOX-drag-lint-allow-corrupts-the-source-it-annotates. Gutter icons and the
  Problems panel point at the wrong line, and review-marker-stale then hashes the
  wrong line, so a marker in such a file can never verify.

  RARE, AND DELIBERATELY STILL FIXED. A scan of all 34 indexes on this machine
  (11,370 distinct indexed files) found 58 files with a lone CR, of which only 7
  are code and 6 of those are vendored or third-party. That is why this rode the
  extractor batch rather than justifying a ~5 h reindex by itself -- not because
  it was tolerable where it occurs, which is silent and data-damaging.

  ONE KNOWN EDGE, stated rather than hidden: inside a Delphi 12+ multi-line
  string literal a lone CR is CONTENT, and this rewrites it to LF, changing the
  literal by that one byte. Accepted, because the editor already displays such a
  CR as a line break -- so LF is the interpretation the author sees -- and
  because the alternative is every line number in the file being wrong.

  .dfm AND .sql ARE DELIBERATELY NOT NORMALISED. The same scan found the .dfm
  half to be the larger count (51 of 58) and the smaller problem: findings are
  not reported against .dfm lines, so a shifted row there points nothing
  anywhere. Left alone on purpose, so the asymmetry is a decision on record. }
function NormalizeLoneCR(const ASource: TBytes): TBytes;
var
  i    : Integer;
  Found: Boolean;
begin
  { SCAN FIRST, and return the input untouched when there is nothing to do. Two
    reasons, and the first is CORRECTNESS, not speed:

    * a TBytes assignment SHARES the reference -- Delphi dynamic arrays are
      reference-counted but NOT copy-on-write -- so `Result := ASource` followed
      by `Result[i] := 10` would write straight through into the CALLER's buffer,
      which is a `const` parameter. `Copy` is what makes the copy real;
    * 58 files in 11,370 hold a lone CR (0.51%), so 99.5% of parses would
      otherwise pay a full memcpy of the source for nothing. }
  Found:= False;
  for i:= 0 to High(ASource) do
    if (ASource[i] = 13) and ((i = High(ASource)) or (ASource[i + 1] <> 10)) then
    begin
      Found:= True;
      Break;
    end;
  if not Found then Exit(ASource);

  Result:= Copy(ASource, 0, Length(ASource));
  for i:= 0 to High(Result) do
    if (Result[i] = 13) and ((i = High(Result)) or (Result[i + 1] <> 10)) then
      Result[i]:= 10;
end;

end.
