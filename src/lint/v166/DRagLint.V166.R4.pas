unit DRagLint.V166.R4;

{ Wave v166 (1.66.0-alpha) lane R4 -- the six per-file rule-reserve rules C6-C11 of PLAN-RULES-165 section C. Each reads ONE
  unit (its parse tree, or its source with comments and strings blanked): no index, no library, no extractor fact. Called
  only by DRagLint.V151.Dispatch (the ONE provider mechanism; the lane line, the .dpr / .dproj entries and the registry
  rows are listed in the lane report).

    nested-try-depth             C6  a try nested more than MAX_TRY_DEPTH (3) deep inside other try statements of the
                                     same unit (the 4th level reports; deeper ones do not repeat)
    unused-label                 C7  a label declared in a `label` section and never the target of a goto
    negated-condition-with-else  C8  `if not X then A else B` whose condition is one plain negation: swap the branches
    rsa-key-too-short            C9  an RSA key generated with a literal size below 2048 bits (RSA_generate_key,
                                     GenerateRSAKeyPair, EVP_PKEY_CTX_set_rsa_keygen_bits, BCryptGenerateKeyPair for
                                     BCRYPT_RSA, an RSAKeyBits / RSAKeySize assignment, a
                                     LockBox / TMS KeySize := aks1024 / KeyLength := kl1024 enum value -- 1.69 SONAR-4)
    fixed-cipher-iv              C10 a constant initialisation vector handed to a block-cipher call: `.Init(Key, Bits, IV)` /
                                     `.SetIV(IV)` / `.IV` (`.InitVector`, `.InitializationVector`) `:= IV` where IV is a string literal, BytesOf(literal) or a name
                                     declared in a const section of the unit, or an all-zero FillChar(IV, .., 0) (1.69 SONAR-4) (a unit that mentions a cipher only)
    cookie-without-secure        C11 a routine that adds a response cookie (Cookies.Add, TIdCookie.Create)
                                     and never sets Secure or HttpOnly (names the missing flag) }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a try nested deeper than the allowed depth.</summary>
  RULE_NESTED_TRY_DEPTH = 'nested-try-depth';
  /// <summary>Rule id: a declared label no goto jumps to.</summary>
  RULE_UNUSED_LABEL = 'unused-label';
  /// <summary>Rule id: `if not X then A else B` -- a negated condition with an else branch.</summary>
  RULE_NEGATED_CONDITION_WITH_ELSE = 'negated-condition-with-else';
  /// <summary>Rule id: an RSA key generated with a literal size below 2048 bits.</summary>
  RULE_RSA_KEY_TOO_SHORT = 'rsa-key-too-short';
  /// <summary>Rule id: a constant initialisation vector passed to a block-cipher call.</summary>
  RULE_FIXED_CIPHER_IV = 'fixed-cipher-iv';
  /// <summary>Rule id: a response cookie added in a routine that never sets Secure or HttpOnly.</summary>
  RULE_COOKIE_WITHOUT_SECURE = 'cookie-without-secure';
  /// <summary>Deepest try nesting that is not reported (the Nth nested try is fine, the N+1th reports).</summary>
  MAX_TRY_DEPTH = 3;

type
  /// <summary>The six rule-reserve checks of lane R4 over one unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V166.R4.IfCondition (DRagLint.V166.R4.pas), DRagLint.V166.R4.ThenIsInherited (DRagLint.V166.R4.pas), DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas)</para>
  /// <para>Used in units: DRagLint.V166.R4</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TR4Checks = class
  public
    /// <summary>Blanks every comment and string literal of AText with spaces (line breaks and offsets are kept).</summary>
    /// <param name="AText">Unit source.</param>
    /// <returns>Text of the same length where comment and string bodies are spaces.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.R4.IfCondition (DRagLint.V166.R4.pas), DRagLint.V166.R4.TR4Checks.CookieWithoutSecure (DRagLint.V166.R4.pas), DRagLint.V166.R4.TR4Checks.FixedCipherIv (DRagLint.V166.R4.pas), DRagLint.V166.R4.TR4Checks.RsaKeyTooShort (DRagLint.V166.R4.pas), DRagLint.V166.R4.TR4Checks.UnusedLabels (DRagLint.V166.R4.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.Core.TextBlocks.HideTextBlocks, System.SysUtils.CharInSet/2, System.SysUtils.TStringHelper.Create/1, System.SysUtils.TStringHelper.ToCharArray/0</para>
    /// <para>Returns: string.Create(LChars)</para>
    /// <para>Complexity: 30 (cyclomatic, outer body), 57 lines (full implementation)</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.TextBlocks.HideTextBlocks"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Create"/>
    /// <seealso cref="System.SysUtils.TStringHelper.ToCharArray"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.CookieWithoutSecure"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Strip(const AText: string): string; static;
    /// <summary>C7: labels declared and never the target of a goto.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="AText">Unit source.</param>
    /// <param name="AWhole">The same source with the conditional branches this build leaves out: a goto there counts too.</param>
    /// <returns>One finding per unused label, at its declaration; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Escape, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Core.DelphiName.TNameRegEx.Matches/3, DRagLint.V166.R4.MakeFinding, DRagLint.V166.R4.TLineIndex.Create, DRagLint.V166.R4.TLineIndex.Locate, DRagLint.V166.R4.TR4Checks.Strip, System.SysUtils.Format/2, System.SysUtils.Trim, System.SysUtils.TrimLeft</para>
    /// <para>Returns: nil</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Escape"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Matches"/>
    /// <seealso cref="DRagLint.V166.R4.MakeFinding"/>
    /// <seealso cref="DRagLint.V166.R4.TLineIndex.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function UnusedLabels(const AFile, AText, AWhole: string): TArray<TLintFinding>; static;
    /// <summary>C9: RSA keys generated with a literal size below 2048 bits.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="AText">Unit source.</param>
    /// <returns>One finding per short key size; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Core.DelphiName.TNameRegEx.Matches/3, DRagLint.V166.R4.TLineIndex.Create, DRagLint.V166.R4.TR4Checks.RsaKeyTooShort.Report, DRagLint.V166.R4.TR4Checks.RsaKeyTooShort.ShortSize, DRagLint.V166.R4.TR4Checks.Strip, Format, MakeFinding, System.SysUtils.TryStrToInt</para>
    /// <para>Returns: nil</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Matches"/>
    /// <seealso cref="DRagLint.V166.R4.TLineIndex.Create"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.RsaKeyTooShort.Report"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.RsaKeyTooShort.ShortSize"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RsaKeyTooShort(const AFile, AText: string): TArray<TLintFinding>; static;
    /// <summary>C10: a constant IV handed to a cipher call.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="AText">Unit source.</param>
    /// <returns>One finding per fixed IV argument; nil when the unit mentions no cipher or none is found.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Core.DelphiName.TNameRegEx.Matches/3, DRagLint.V166.R4.CloseParen, DRagLint.V166.R4.SplitArgs, DRagLint.V166.R4.TLineIndex.Create, DRagLint.V166.R4.TR4Checks.FixedCipherIv.IsConstantIv, DRagLint.V166.R4.TR4Checks.FixedCipherIv.Report, DRagLint.V166.R4.TR4Checks.Strip, MakeFinding (+6 more)</para>
    /// <para>Returns: nil</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Matches"/>
    /// <seealso cref="DRagLint.V166.R4.CloseParen"/>
    /// <seealso cref="DRagLint.V166.R4.SplitArgs"/>
    /// <seealso cref="DRagLint.V166.R4.TLineIndex.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FixedCipherIv(const AFile, AText: string): TArray<TLintFinding>; static;
    /// <summary>C11: routines that add a cookie and never set Secure / HttpOnly.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="AText">Unit source.</param>
    /// <returns>One finding per cookie-adding routine missing a flag; nil when none.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.Core.DelphiName.TNameRegEx.Matches/3, DRagLint.V166.R4.MakeFinding, DRagLint.V166.R4.TLineIndex.Create, DRagLint.V166.R4.TLineIndex.Locate, DRagLint.V166.R4.TR4Checks.Strip, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.StrUtils.EndsText, System.StrUtils.IfThen, System.StrUtils.StartsText, System.SysUtils.Format/2, System.SysUtils.TrimRight</para>
    /// <para>Returns: nil</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Matches"/>
    /// <seealso cref="DRagLint.V166.R4.MakeFinding"/>
    /// <seealso cref="DRagLint.V166.R4.TLineIndex.Create"/>
    /// <seealso cref="DRagLint.V166.R4.TLineIndex.Locate"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CookieWithoutSecure(const AFile, AText: string): TArray<TLintFinding>; static;
    /// <summary>C6: try statements nested deeper than MAX_TRY_DEPTH.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per try at depth MAX_TRY_DEPTH + 1; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas)</para>
    /// <para>Calls: CmpFinding, DRagLint.V166.R4.TR4Checks.NestedTry.Walk, Format, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.NestedTry.Walk"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.CookieWithoutSecure"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.FixedCipherIv"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NestedTry(const AFile: string; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>C8: if-else statements whose condition is one plain negation.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8, preprocessed: directives blanked).</param>
    /// <param name="ARawSrc">The same file as on disk, offsets identical to ASrc (directives kept); nil = use ASrc.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per standalone `if not X then .. else ..` -- not a link of an else-if chain, not the
    /// `if not (X is T) then inherited ..` Assign idiom, not an if header that follows a conditional-compilation
    /// directive (one variant of a preprocessor pair); nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas)</para>
    /// <para>Calls: CmpFinding, CmpText, DRagLint.V166.R4.TR4Checks.NegatedWithElse.Walk, IfCondition, IfHeaderIsVariant, IsElseIfLink, IsSingleNegation, NotIsOnTheLeftOnly, StartsText, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, ThenIsInherited, Trim</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.NegatedWithElse.Walk"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.CookieWithoutSecure"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.FixedCipherIv"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NegatedWithElse(const AFile: string; const ASrc, ARawSrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v166 lane R4; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV166R4Rules = class
  public
    /// <summary>Declares the six rule ids (C6 and C8 OFF; C7, C9, C10, C11 per the lane report).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the rules this run enabled.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V166.R4.TR4Checks.CookieWithoutSecure, DRagLint.V166.R4.TR4Checks.FixedCipherIv, DRagLint.V166.R4.TR4Checks.NegatedWithElse, DRagLint.V166.R4.TR4Checks.NestedTry, DRagLint.V166.R4.TR4Checks.RsaKeyTooShort, DRagLint.V166.R4.TR4Checks.UnusedLabels, DRagLint.V166.R4.TV166R4Rules.CheckFile.Enabled, SameText, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8, TreeSitter.TTSTree.RootNode</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 27 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.CookieWithoutSecure"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.FixedCipherIv"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.NegatedWithElse"/>
    /// <seealso cref="DRagLint.V166.R4.TR4Checks.NestedTry"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.Catalog"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.Catalog"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.Catalog"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.R4.TV166R4Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Analysis.Cfg,
  DRagLint.Core.Encoding,
  DRagLint.Core.TextBlocks
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.StrUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  SEV_WARNING = 'warning';
  SEV_HINT = 'hint';
  N_TRY = 'try';
  N_IF_ELSE = 'ifElse';
  MIN_RSA_BITS = 2048;
  LOWEST_RSA_BITS = 256;
  BITS_STEP = 8;
  IV_ARG_POSITION = 3;
  { goto, and the jumps of an asm block (2.8 PREC28-B) }
  RX_JUMP = '(?i)\b(?:goto|j\w{1,4}|loop\w{0,2}|call)\s+(?:(?:short|near|far)\s+)?';
  { 2.12: a branch of an ARM or PowerPC assembler block: bne LEnd, ble cr0, LEnd, cbz x0, LEnd }
  RX_BRANCH = '(?im)^\s*(?:b[a-z.]{0,4}|cbn?z)\s+(?:\w+\s*,\s*)?';
  RX_LABEL_SECTION = '(?im)^[ \t]*label\s+([^;]+);';
  RX_RSA_CALL = '(?i)\b(\w*rsa\w*)\s*\(([^()]*)\)';
  RX_RSA_ASSIGN = '(?i)\b(?:\w*rsa\w*|[aflp]?rsa\w*\s*\.\s*\w*?)(?:bit|size|len)\w*\s*:=\s*(\d+)';
  RX_BCRYPT_GEN = '(?i)\bBCryptGenerateKeyPair\s*\(\s*[^,()]+,\s*[^,()]+,\s*(\d+)';
  RX_CIPHER_CONTEXT = '(?i)dcp|cipher|\baes|lockbox|\bcbc|\bgcm|crypt';
  RX_IV_CALL = '(?i)\.\s*(Init|SetIV|InitIV)\s*\(';
  RX_IV_ASSIGN = '(?i)\.\s*(?:IV|InitVector|InitializationVector)\s*:=\s*([^;]+);';
  RX_IV_ZERO_FILL = '(?i)\bFillChar\s*\(\s*[alfp]?(?:iv|ivec|ivector|initvector)\s*,[^;]*,\s*(?:0|\+)\s*\)';
  RX_RSA_ENUM_SIZE = '(?i)\.\s*(?:KeySize|KeyLength)\s*:=\s*(?:aks|kl)(\d+)\b';
  RX_CONST_SECTION = '(?is)\bconst\b((?:\s*\w+\s*(?::[^=;]+?)?=[^;]*;)+)';
  RX_CONST_NAME = '(?m)(\w+)\s*(?::[^=;]+?)?=';
  RX_ROUTINE_HEADER = '(?im)^[ \t]*(?:class\s+)?(?:procedure|function|constructor|destructor)\b';
  RX_COOKIE_ADD = '(?i)\bCookies\s*\.\s*(?:Add\b(?!\s*\(\s*[^\s)])|Add(?!Client)\w+)|\bTIdCookie\s*\.\s*Create\b|\bTIdServerCookie\s*\.\s*Create\b|\bTCookie\s*\.\s*Create\b';
  RX_IF_NOT = '(?is)^if\s+not\b';
  RX_BEGIN_END_BLOCK = '(?is)^begin\b(.*)\bend$';
  RX_LONE_INHERITED = '(?is)^inherited\b[^;]*$';
  RX_VARIANT_DIRECTIVE = '(?i)^\{\$(ELSE|ELSEIF|IFDEF|IFNDEF|IF|IFOPT)\b';
  BYTE_TAB = 9;
  BYTE_LF = 10;
  BYTE_CR = 13;
  BYTE_SPACE = 32;
  KEYWORD_THEN = 'then';
  AFTER_IF = 3;  // first character after "if" (1-based)

type
  TLineIndex = class
  strict private
    FStarts: TList<Integer>;
  public
    constructor Create(const AText: string);
    destructor Destroy; override;
    procedure Locate(AOffset: Integer; out ALine, ACol: Integer);
  end;

constructor TLineIndex.Create(const AText: string);
begin
  inherited Create;
  FStarts := TList<Integer>.Create;
  FStarts.Add(1);
  for var I := 1 to Length(AText) do
    if AText[I] = #10 then FStarts.Add(I + 1);
end;

destructor TLineIndex.Destroy;
begin
  FStarts.Free;
  inherited;
end;

procedure TLineIndex.Locate(AOffset: Integer; out ALine, ACol: Integer);
var
  LFound: Integer;
begin
  if not FStarts.BinarySearch(AOffset, LFound) then LFound := LFound - 1;
  ALine := LFound + 1;
  ACol := AOffset - FStarts[LFound] + 1;
end;

function MakeFinding(const ARule, ASeverity, AFile, AMessage: string; ALine, ACol: Integer): TLintFinding;
begin
  Result := Default(TLintFinding);
  Result.RuleId := ARule;
  Result.Severity := ASeverity;
  Result.FilePath := AFile;
  Result.StartLine := ALine;
  Result.EndLine := ALine;
  Result.StartCol := ACol;
  Result.EndCol := ACol;
  Result.Message := AMessage;
end;

{ The closing parenthesis of the call whose `(` ends just before AFrom (1-based), 0 when unbalanced. }
function CloseParen(const AText: string; AFrom: Integer): Integer;
begin
  var LDepth := 1;
  for var I := AFrom to Length(AText) do
    case AText[I] of
      '(': Inc(LDepth);
      ')':
        begin
          Dec(LDepth);
          if LDepth = 0 then Exit(I);
        end;
    end;
  Result := 0;
end;

{ Splits AText[AFrom..ATo] at top-level commas; returns [start, length] offset pairs of each argument. }
function SplitArgs(const AText: string; AFrom, ATo: Integer): TArray<TArray<Integer>>;
begin
  Result := nil;
  var LDepth := 0;
  var LStart := AFrom;
  for var I := AFrom to ATo do
    case AText[I] of
      '(', '[': Inc(LDepth);
      ')', ']': Dec(LDepth);
      ',':
        if LDepth = 0 then
        begin
          Result := Result + [[LStart, I - LStart]];
          LStart := I + 1;
        end;
    end;
  Result := Result + [[LStart, ATo - LStart + 1]];
end;

class function TR4Checks.Strip(const AText: string): string;
begin
  var LChars: TArray<Char>:= HideTextBlocks(AText).ToCharArray;
  var I := 0;
  var LLen := Length(LChars);
  while I < LLen do
  begin
    var LEnd := -1;
    var LKeepQuote := False;
    if (LChars[I] = '/') and (I + 1 < LLen) and (LChars[I + 1] = '/') then
    begin
      LEnd := I;
      while (LEnd < LLen) and (LChars[LEnd] <> #10) do Inc(LEnd);
    end
    else if LChars[I] = '{' then
    begin
      LEnd := I;
      while (LEnd < LLen) and (LChars[LEnd] <> '}') do Inc(LEnd);
      Inc(LEnd);
    end
    else if (LChars[I] = '(') and (I + 1 < LLen) and (LChars[I + 1] = '*') then
    begin
      LEnd := I + 2;
      while (LEnd + 1 < LLen) and not ((LChars[LEnd] = '*') and (LChars[LEnd + 1] = ')')) do Inc(LEnd);
      LEnd := LEnd + 2;
    end
    else if LChars[I] = '''' then
    begin
      LEnd := I + 1;
      LKeepQuote := True;
      while LEnd < LLen do
      begin
        if LChars[LEnd] = '''' then
        begin
          if (LEnd + 1 < LLen) and (LChars[LEnd + 1] = '''') then Inc(LEnd, 2) else Break;
        end
        else if LChars[LEnd] = #10 then Break
        else Inc(LEnd);
      end;
      if (LEnd < LLen) and (LChars[LEnd] = '''') then Inc(LEnd);
    end;
    if LEnd < 0 then
      Inc(I)
    else
    begin
      if LEnd > LLen then LEnd := LLen;
      for var J := I to LEnd - 1 do
        if not CharInSet(LChars[J], [#10, #13]) then LChars[J] := ' ';
      if LKeepQuote and (LEnd - I >= 2) then
      begin
        LChars[I] := '''';
        LChars[LEnd - 1] := '''';
      end;
      I := LEnd;
    end;
  end;
  Result := string.Create(LChars);
end;

class function TR4Checks.UnusedLabels(const AFile, AText, AWhole: string): TArray<TLintFinding>;
begin
  Result := nil;
  var LStripped := Strip(AText);
  var LJumps := Strip(AWhole); { 2.12: with the conditional branches that this build leaves out }
  var LIdx := TLineIndex.Create(AText);
  try
    for var LSection: TMatch in TRegEx.Matches(LStripped, RX_LABEL_SECTION) do
    begin
      var LList := LSection.Groups[1];
      var LOffset := 0;
      for var LName: string in LList.Value.Split([',']) do
      begin
        var LTrimmed := Trim(LName);
        var LLead := Length(LName) - Length(TrimLeft(LName));
        if (LTrimmed <> '') and not TRegEx.IsMatch(LJumps, RX_JUMP + TRegEx.Escape(LTrimmed) + '\b')
          and not TRegEx.IsMatch(LJumps, RX_BRANCH + TRegEx.Escape(LTrimmed) + '\b') then
        begin
          var LLine, LCol: Integer;
          LIdx.Locate(LList.Index + LOffset + LLead, LLine, LCol);
          Result := Result + [MakeFinding(RULE_UNUSED_LABEL, SEV_HINT, AFile,
            Format('Label %s is declared but no goto jumps to it: remove the label', [LTrimmed]), LLine, LCol)];
        end;
        LOffset := LOffset + Length(LName) + 1;
      end;
    end;
  finally
    LIdx.Free;
  end;
end;

class function TR4Checks.RsaKeyTooShort(const AFile, AText: string): TArray<TLintFinding>;
var
  LIdx: TLineIndex;
  LStripped: string;

  procedure Report(AOffset, ABits: Integer; const AWhat: string);
  begin
    var LLine, LCol: Integer;
    LIdx.Locate(AOffset, LLine, LCol);
    Result := Result + [MakeFinding(RULE_RSA_KEY_TOO_SHORT, SEV_WARNING, AFile,
      Format('%s asks for an RSA key of %d bits: below %d bits an RSA key can be factored. Use at least %2:d', [AWhat, ABits, MIN_RSA_BITS]), LLine, LCol)];
  end;

  function ShortSize(const ADigits: string; out ABits: Integer): Boolean;
  begin
    Result := TryStrToInt(ADigits, ABits) and (ABits >= LOWEST_RSA_BITS) and (ABits < MIN_RSA_BITS) and (ABits mod BITS_STEP = 0);
  end;

begin
  Result := nil;
  LStripped := Strip(AText);
  if not TRegEx.IsMatch(LStripped, '(?i)rsa') then Exit;
  LIdx := TLineIndex.Create(AText);
  try
    for var LCall: TMatch in TRegEx.Matches(LStripped, RX_RSA_CALL) do
      for var LNum: TMatch in TRegEx.Matches(LCall.Groups[2].Value, '(?<![\w.])\d+(?![\w.])') do
      begin
        var LBits: Integer;
        if ShortSize(LNum.Value, LBits) then
        begin
          Report(LCall.Index, LBits, LCall.Groups[1].Value);
          Break;
        end;
      end;
    for var LAssign: TMatch in TRegEx.Matches(LStripped, RX_RSA_ASSIGN) do
    begin
      var LBits: Integer;
      if ShortSize(LAssign.Groups[1].Value, LBits) then Report(LAssign.Index, LBits, 'The key size assignment');
    end;
    for var LEnum: TMatch in TRegEx.Matches(LStripped, RX_RSA_ENUM_SIZE) do  { 1.69 SONAR-4: LockBox aks1024 / TMS kl1024 }
    begin
      var LBits: Integer;
      if TryStrToInt(LEnum.Groups[1].Value, LBits) and (LBits < MIN_RSA_BITS) then Report(LEnum.Index, LBits, 'The key size enum value');
    end;
    if TRegEx.IsMatch(LStripped, '(?i)BCRYPT_RSA') then
      for var LGen: TMatch in TRegEx.Matches(LStripped, RX_BCRYPT_GEN) do
      begin
        var LBits: Integer;
        if ShortSize(LGen.Groups[1].Value, LBits) then Report(LGen.Index, LBits, 'BCryptGenerateKeyPair');
      end;
  finally
    LIdx.Free;
  end;
end;

class function TR4Checks.FixedCipherIv(const AFile, AText: string): TArray<TLintFinding>;
var
  LStripped: string;
  LConsts: TDictionary<string, Boolean>;
  LIdx: TLineIndex;

  { True when the argument at [AFrom, AFrom + ALen) of the ORIGINAL text is a constant IV. }
  function IsConstantIv(AFrom, ALen: Integer): Boolean;
  begin
    var LArg := Trim(Copy(AText, AFrom, ALen));
    if LArg = '' then Exit(False);
    if (LArg[1] = '''') or TRegEx.IsMatch(LArg, '(?i)^(?:BytesOf|AnsiBytesOf|RawByteString|TEncoding\.\w+\.GetBytes)\s*\(\s*''') then Exit(True);
    var LName := TrimLeft(TRegEx.Replace(LArg, '^@', ''));
    Result := TRegEx.IsMatch(LName, '^\w+$') and LConsts.ContainsKey(LowerCase(LName));
  end;

  procedure Report(AOffset: Integer);
  begin
    var LLine, LCol: Integer;
    LIdx.Locate(AOffset, LLine, LCol);
    Result := Result + [MakeFinding(RULE_FIXED_CIPHER_IV, SEV_WARNING, AFile,
      'The initialisation vector is a constant (literal or const): with the same key every message starts with the same IV, ' +
      'which breaks CBC / CTR / GCM. Generate a random IV per message and send it with the ciphertext', LLine, LCol)];
  end;

begin
  Result := nil;
  LStripped := Strip(AText);
  if not TRegEx.IsMatch(LStripped, RX_CIPHER_CONTEXT) then Exit;
  LConsts := TDictionary<string, Boolean>.Create;
  LIdx := TLineIndex.Create(AText);
  try
    for var LSection: TMatch in TRegEx.Matches(LStripped, RX_CONST_SECTION) do
      for var LName: TMatch in TRegEx.Matches(LSection.Groups[1].Value, RX_CONST_NAME) do
        LConsts.AddOrSetValue(LowerCase(LName.Groups[1].Value), True);
    for var LCall: TMatch in TRegEx.Matches(LStripped, RX_IV_CALL) do
    begin
      var LOpen := LCall.Index + LCall.Length;
      var LClose := CloseParen(LStripped, LOpen);
      if LClose = 0 then Continue;
      var LArgs := SplitArgs(LStripped, LOpen, LClose - 1);
      var LWanted := if SameText(LCall.Groups[1].Value, 'Init') then IV_ARG_POSITION else 1;
      if (Length(LArgs) = LWanted) and IsConstantIv(LArgs[LWanted - 1][0], LArgs[LWanted - 1][1]) then Report(LCall.Index);
    end;
    for var LAssign: TMatch in TRegEx.Matches(LStripped, RX_IV_ASSIGN) do
      if IsConstantIv(LAssign.Groups[1].Index, LAssign.Groups[1].Length) then Report(LAssign.Index);
    for var LZero: TMatch in TRegEx.Matches(LStripped, RX_IV_ZERO_FILL) do  { 1.69 SONAR-4: an all-zero IV }
      Report(LZero.Index);
  finally
    LIdx.Free;
    LConsts.Free;
  end;
end;

class function TR4Checks.CookieWithoutSecure(const AFile, AText: string): TArray<TLintFinding>;
begin
  Result := nil;
  var LStripped := Strip(AText);
  var LHeaders := TRegEx.Matches(LStripped, RX_ROUTINE_HEADER);
  var LReported := TDictionary<Integer, Boolean>.Create;
  var LIdx := TLineIndex.Create(AText);
  try
    var LOwnClass := TRegEx.IsMatch(LStripped, '(?i)\bTCookie\s*=\s*class\b');
    for var LAdd: TMatch in TRegEx.Matches(LStripped, RX_COOKIE_ADD) do
    begin
      { 2.8: LOwnClass: the unit declares TCookie itself (rich text); constructor TIdCookie.Create adds nothing }
      if LOwnClass and StartsText('TCookie', LAdd.Value) then Continue;
      if EndsText('constructor', TrimRight(Copy(LStripped, 1, LAdd.Index - 1))) then Continue;
      var LFrom := 1;
      var LTo := Length(LStripped) + 1;
      for var LHead: TMatch in LHeaders do
        if LHead.Index <= LAdd.Index then
          LFrom := LHead.Index
        else
        begin
          LTo := LHead.Index;
          Break;
        end;
      if LReported.ContainsKey(LFrom) then Continue;
      LReported.Add(LFrom, True);
      var LBody := Copy(AText, LFrom, LTo - LFrom);
      var LMissing := '';
      if not TRegEx.IsMatch(LBody, '(?i)secure') then LMissing := 'Secure';
      if not TRegEx.IsMatch(LBody, '(?i)http_?only') then LMissing := LMissing + IfThen(LMissing = '', '', ' and ') + 'HttpOnly';
      if LMissing = '' then Continue;
      var LLine, LCol: Integer;
      LIdx.Locate(LAdd.Index, LLine, LCol);
      Result := Result + [MakeFinding(RULE_COOKIE_WITHOUT_SECURE, SEV_WARNING, AFile,
        Format('This routine adds a cookie but never sets %s: without it the cookie travels over plain HTTP / is readable by ' +
          'page scripts. Set Cookie.Secure := True and Cookie.HttpOnly := True', [LMissing]), LLine, LCol)];
    end;
  finally
    LReported.Free;
    LIdx.Free;
  end;
end;

function HasFinally(const ATry: TTSNode): Boolean;
begin
  Result := False;
  for var I := 0 to ATry.ChildCount - 1 do Result := Result or (ATry.Child(I).NodeType = 'kFinally');
end;

{ True when a statement takes something at most: no branch, no loop, no try in it. }
function IsPlainStatement(const N: TTSNode): Boolean;
const
  STRUCTURES: array[0..9] of string = ('if', 'ifElse', 'while', 'repeat', 'for', 'foreach', 'case', 'with', N_TRY, 'block');
begin
  if MatchStr(N.NodeType, STRUCTURES) then Exit(False);
  Result := True;
  for var I := 0 to N.NamedChildCount - 1 do Result := Result and IsPlainStatement(N.NamedChild(I));
end;

{ 2.17, resources in a row: B := TB.Create; try .. finally B.Free; end as all that stands between try and finally of ATry, with one more statement at
  most (B.Name := ..). Returns that inner try, a null node for every other shape. }
function NextInRow(const ATry: TTSNode): TTSNode;
const
  MAX_BEFORE = 2;
begin
  Result := Default(TTSNode);
  var LBody := ATry.ChildByField('try');
  if LBody.IsNull or not HasFinally(ATry) then Exit;
  var LBefore := 0;
  for var I := 0 to LBody.NamedChildCount - 1 do
  begin
    var LStatement := LBody.NamedChild(I);
    if LStatement.NodeType = 'comment' then Continue;
    if not Result.IsNull then Exit(Default(TTSNode)); { something behind the inner try }
    if (LBefore > 0) and (LBefore <= MAX_BEFORE) and (LStatement.NodeType = N_TRY) then Result := LStatement
    else if not IsPlainStatement(LStatement) then Exit;
    Inc(LBefore);
  end;
end;

class function TR4Checks.NestedTry(const AFile: string; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;

  { ANext: the try that goes on with the resources in a row; it counts with those before it, whatever their number. AReported: a try around this one
    has the finding. }
  procedure Walk(const N, ANext: TTSNode; ADepth: Integer; AReported: Boolean);
  begin
    if N.IsNull then Exit;
    var LDepth := ADepth;
    var LNext := ANext;
    var LReported := AReported;
    if N.NodeType = N_TRY then
    begin
      Inc(LDepth);
      var LInRow := (LDepth = 1) or ((not ANext.IsNull) and (ANext.StartByte = N.StartByte));
      LNext := if LInRow then NextInRow(N) else Default(TTSNode);
      if (LDepth > MAX_TRY_DEPTH) and not LReported and not (LInRow and HasFinally(N)) then
      begin
        LOut.Add(CmpFinding(AFile, RULE_NESTED_TRY_DEPTH, SEV_HINT,
          Format('This try is nested %d levels deep (limit %d): move the inner levels into their own routines', [LDepth, MAX_TRY_DEPTH]), N, N));
        LReported := True;
      end;
    end;
    for var I := 0 to N.NamedChildCount - 1 do
      Walk(N.NamedChild(I), LNext, LDepth, LReported);
  end;

begin
  LOut := TList<TLintFinding>.Create;
  try
    Walk(ARoot, Default(TTSNode), 0, False);
    Result := LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

function IsIdentChar(C: Char): Boolean;
begin
  Result := IsNameChar(C);
end;

{ The condition text of an `if` statement: from after `if` up to the first top-level `then`; '' when none. }
function IfCondition(const AStmt: string): string;
begin
  Result := '';
  var LDepth := 0;
  var LStripped := TR4Checks.Strip(AStmt);
  for var I := AFTER_IF to Length(LStripped) do
  begin
    case LStripped[I] of
      '(', '[': Inc(LDepth);
      ')', ']': Dec(LDepth);
    end;
    if (LDepth = 0) and (I + Length(KEYWORD_THEN) <= Length(LStripped)) and SameText(Copy(LStripped, I, Length(KEYWORD_THEN)), KEYWORD_THEN)
      and not IsIdentChar(LStripped[I - 1]) and not IsIdentChar(LStripped[I + Length(KEYWORD_THEN)]) then
      Exit(Trim(Copy(LStripped, AFTER_IF, I - AFTER_IF)));
  end;
end;

{ True when ACond is `not X` with no and / or / xor at the top level (a single negation). }
function IsSingleNegation(const ACond: string): Boolean;
begin
  Result := False;
  if not TRegEx.IsMatch(ACond, '(?is)^not\b') then Exit;
  var LDepth := 0;
  var LFlat := TStringBuilder.Create;
  try
    for var C in ACond do
    begin
      case C of
        '(', '[': Inc(LDepth);
        ')', ']': Dec(LDepth);
      end;
      LFlat.Append(if LDepth = 0 then C else ' ');
    end;
    Result := not TRegEx.IsMatch(LFlat.ToString, '(?i)\b(?:and|or|xor)\b');
  finally
    LFlat.Free;
  end;
end;

{ 2.12: True when a comparison or another binary operator is what the condition of AIf comes to:
ot A = B compares (not A) with B, the
  not covers the left operand only. }
function NotIsOnTheLeftOnly(const AIf: TTSNode): Boolean;
begin
  Result := AIf.ChildByField('condition').NodeType = 'exprBinary';
end;

{ FP-F3 (1.67): True when AIf is a link of an else-if chain -- the else branch of an enclosing if-else. The final else
  of such a chain is the success path of a guard chain, not a branch to swap (MEASURE-ON: 8 NOISE). }
function IsElseIfLink(const AIf: TTSNode): Boolean;
begin
  var LParent := AIf.Parent;
  if LParent.IsNull or (LParent.NodeType <> N_IF_ELSE) then Exit(False);
  var LElse := OwnElse(LParent);
  Result := (not LElse.IsNull) and (LElse.StartByte = AIf.StartByte) and (LElse.EndByte = AIf.EndByte);
end;

{ FP-F3 (1.67): True when the then branch of AIf is one inherited call, bare or in begin..end -- the VCL Assign /
  AssignTo idiom `if not (X is T) then inherited .. else ..` that hands on what the class does not copy itself
  (MEASURE-ON: 21 NOISE). Comments and strings are blanked before the test. }
function ThenIsInherited(const ASrc: TBytes; const AIf: TTSNode): Boolean;
begin
  var LThen := Trim(TR4Checks.Strip(CmpText(ASrc, AIf.ChildByField('then'))));
  var LBlock := TRegEx.Match(LThen, RX_BEGIN_END_BLOCK);
  if LBlock.Success then LThen := Trim(LBlock.Groups[1].Value);
  if LThen.EndsWith(';') then LThen := Trim(Copy(LThen, 1, Length(LThen) - 1));
  Result := TRegEx.IsMatch(LThen, RX_LONE_INHERITED);
end;

// FP-F3 (1.67): True when only blanks separate the `if` of AIf from a preceding conditional-compilation directive
// ($ELSE, $ELSEIF, $IFDEF, $IFNDEF, $IF, $IFOPT): the header is one variant of a preprocessor pair
// (`$IFDEF BIG_ENDIAN: if X then / $ELSE: if not X then / $ENDIF`), and swapping the branches would break the pair
// (re-sample: 7 NOISE).
function IfHeaderIsVariant(const ASrc: TBytes; const AIf: TTSNode): Boolean;
begin
  Result := False;
  var LEnd := Integer(AIf.StartByte) - 1;
  if LEnd >= Length(ASrc) then Exit;
  while (LEnd >= 0) and (ASrc[LEnd] in [BYTE_TAB, BYTE_LF, BYTE_CR, BYTE_SPACE]) do Dec(LEnd);
  if (LEnd < 0) or (ASrc[LEnd] <> Ord('}')) then Exit;
  var LStart := LEnd;
  while (LStart >= 0) and (ASrc[LStart] <> Ord('{')) do Dec(LStart);
  if LStart < 0 then Exit;
  Result := TRegEx.IsMatch(TEncoding.UTF8.GetString(ASrc, LStart, LEnd - LStart + 1), RX_VARIANT_DIRECTIVE);
end;

class function TR4Checks.NegatedWithElse(const AFile: string; const ASrc, ARawSrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;

  procedure Walk(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if (N.NodeType = N_IF_ELSE) and not IsElseOfCase(N) then
    begin
      var LText := CmpText(ASrc, N);
      if TRegEx.IsMatch(LText, RX_IF_NOT) and IsSingleNegation(IfCondition(LText))
        and (N.NamedChildCount > 0) and not StartsText('if', Trim(CmpText(ASrc, N.NamedChild(N.NamedChildCount - 1))))
        and not NotIsOnTheLeftOnly(N) and not IsElseIfLink(N) and not ThenIsInherited(ASrc, N)
        and not IfHeaderIsVariant(if ARawSrc <> nil then ARawSrc else ASrc, N) then
        LOut.Add(CmpFinding(AFile, RULE_NEGATED_CONDITION_WITH_ELSE, SEV_HINT,
          'Negated condition with an else branch: write the positive condition and swap the branches', N, N));
    end;
    for var I := 0 to N.NamedChildCount - 1 do
      Walk(N.NamedChild(I));
  end;

begin
  LOut := TList<TLintFinding>.Create;
  try
    Walk(ARoot);
    Result := LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

class procedure TV166R4Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_NESTED_TRY_DEPTH, 'complexity', SEV_HINT, 'A try statement nested more than three deep inside ' +
    'other try statements: the 4th level reports (deeper ones do not repeat). Move the inner levels into their own routines', True));
  ADecls.Add(V151Rule(RULE_UNUSED_LABEL, 'dead-code', SEV_HINT, 'A label declared in a `label` section that no goto of the ' +
    'unit jumps to', True));
  ADecls.Add(V151Rule(RULE_NEGATED_CONDITION_WITH_ELSE, 'refactoring', SEV_HINT, '`if not X then A else B` where the condition is one ' +
    'plain negation (no and / or / xor) and the else branch is not another if: write the positive condition and swap the branches', False)); { OFF since 2.12, profile style }
  ADecls.Add(V151Rule(RULE_RSA_KEY_TOO_SHORT, 'security', SEV_WARNING, 'An RSA key generated with a literal size below 2048 ' +
    'bits: RSA_generate_key / RSA_generate_key_ex, EVP_PKEY_CTX_set_rsa_keygen_bits, Generate*RSA*Key* calls, BCryptGenerateKeyPair ' +
    'in a unit that names BCRYPT_RSA, or an RSA...Bits / Size / Length assignment (CWE-326)', True));
  ADecls.Add(V151Rule(RULE_FIXED_CIPHER_IV, 'security', SEV_WARNING, 'A constant initialisation vector (string literal, BytesOf of ' +
    'a literal or a name from a const section of the unit) passed to Cipher.Init(Key, Bits, IV), SetIV / InitIV or assigned to ' +
    '.IV, in a unit that mentions a cipher (CWE-329)', True));
  ADecls.Add(V151Rule(RULE_COOKIE_WITHOUT_SECURE, 'security', SEV_WARNING, 'A routine that adds a response cookie (Cookies.Add, ' +
    'TIdCookie.Create) and never mentions Secure or HttpOnly: the missing flag(s) are named (CWE-614 / CWE-1004)', True));
end;

class function TV166R4Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result := (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result := nil;
  var LTry := Enabled(RULE_NESTED_TRY_DEPTH);
  var LLabel := Enabled(RULE_UNUSED_LABEL);
  var LNeg := Enabled(RULE_NEGATED_CONDITION_WITH_ELSE);
  var LRsa := Enabled(RULE_RSA_KEY_TOO_SHORT);
  var LIv := Enabled(RULE_FIXED_CIPHER_IV);
  var LCookie := Enabled(RULE_COOKIE_WITHOUT_SECURE);
  var LAnyTree := LTry or LNeg;
  var LAnyText := LLabel or LRsa or LIv or LCookie;
  if not (LAnyTree or LAnyText) then Exit;
  var LParsed: TParsedFile := TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LText := TEncoding.UTF8.GetString(LParsed.Src);
  if LTry then Result := Result + TR4Checks.NestedTry(ACtx.Path, LParsed.Tree.RootNode);
  if LNeg then Result := Result + TR4Checks.NegatedWithElse(ACtx.Path, LParsed.Src, LParsed.RawSrc, LParsed.Tree.RootNode);
  if LLabel then Result := Result + TR4Checks.UnusedLabels(ACtx.Path, LText, TEncoding.UTF8.GetString(LParsed.RawSrc));
  if LRsa then Result := Result + TR4Checks.RsaKeyTooShort(ACtx.Path, LText);
  if LIv then Result := Result + TR4Checks.FixedCipherIv(ACtx.Path, LText);
  if LCookie then Result := Result + TR4Checks.CookieWithoutSecure(ACtx.Path, LText);
end;

class function TV166R4Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@4bff -- REVIEWED 2026-12-03 v166 R4: fixed TV151 frame hook signature; the lane has no check here
begin
  Result := nil;
end;

class function TV166R4Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@b777 -- REVIEWED 2026-12-03 v166 R4: fixed TV151 frame hook signature; the lane has no check here
begin
  Result := nil;
end;

class function TV166R4Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@6270 -- REVIEWED 2026-12-03 v166 R4: fixed TV151 frame hook signature; the lane has no check here
begin
  Result := nil;
end;

end.
