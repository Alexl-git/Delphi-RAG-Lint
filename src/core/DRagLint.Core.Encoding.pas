unit DRagLint.Core.Encoding;

{ v0.86 (Task 3): transcode source bytes to valid UTF-8 at every byte-ingest
  boundary. The whole text pipeline downstream assumes UTF-8 -- tree-sitter is
  fed TSInputEncodingUTF8 and ~30 slice helpers call TEncoding.UTF8.GetString.
  A VALID CP1252 file whose bytes are not valid UTF-8 (e.g. 0xAE '(R)' / 0xA9
  '(C)' in a copyright resourcestring -- the SOFTWID.PAS class) threw
  EEncodingError during literal extraction, so the file was SKIPPED at index and
  errored at lint. Applying EnsureUtf8Bytes once at each ingest site means the
  bytes flowing into every downstream UTF8.GetString are already valid UTF-8, so
  no downstream site needs changing. }

interface

uses
  System.SysUtils
  , System.Classes
  , DRagLint.Core.SourcePages
  ;

/// <summary>Returns ABytes as valid UTF-8 for the parse/slice pipeline.</summary>
/// <param name="ABytes">Raw file bytes exactly as read from disk. Empty is valid.</param>
/// <param name="APath">The file the bytes come from: TSourcePage decides its code page. Empty for text that is no file of a
/// project (the output of a program, a settings file): Windows-1252 then stands for what is not UTF-8.</param>
/// <returns>Bytes guaranteed to be valid UTF-8 (never with a BOM):
/// <list type="bullet">
/// <item>UTF-8 BOM (EF BB BF): the BOM is stripped; the remainder is returned unchanged.</item>
/// <item>UTF-16 LE BOM (FF FE) / BE BOM (FE FF): transcoded to UTF-8.</item>
/// <item>Already-valid UTF-8 (no BOM): returned unchanged (identity passthrough).</item>
/// <item>Anything else: read in the code page TSourcePage gives (Windows-1252 when nothing names one) and transcoded to UTF-8.</item>
/// </list></returns>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
/// <remarks>
/// Validation is a strict, explicit UTF-8 continuation-byte scan -- no
/// exception-driven control flow. The content sha256 / file-identity checks in
/// TIndexer.IndexFile stay computed over the RAW file bytes, NOT this result, so
/// the up-to-date/incremental-skip contract is unchanged for pure-ASCII files
/// (ASCII is valid UTF-8, so this returns the input unchanged). Pure function;
/// thread-safe (no shared state; the CP1252 encoding it allocates is freed).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.LintTree.RunLintTree (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.LintTree.ValidateAndResolve (DRagLint.Analysis.LintTree.pas), DRagLint.Charts.Process.Decode (DRagLint.Charts.Process.pas), DRagLint.CLI.LintRun.ApplyLineMarkers.LineIsPreprocessorInactive (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.MarkedRuleIds (DRagLint.CLI.LintRun.pas) (+56 more)</para>
/// <para>Calls: DRagLint.Core.Encoding.IsValidUtf8, Move, System.SysUtils.TEncoding.GetBigEndianUnicode, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetEncoding/1, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUnicode, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Complexity: 15 (cyclomatic, outer body), 54 lines (full implementation)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Encoding.IsValidUtf8"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBigEndianUnicode"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <seealso cref="System.SysUtils.TEncoding.GetEncoding"/>
/// <seealso cref="System.SysUtils.TEncoding.GetString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EnsureUtf8Bytes(const ABytes: TBytes; const APath: string = ''): TBytes;

/// <summary>True when every byte of ABytes belongs to a well-formed UTF-8
/// sequence (RFC 3629: no overlong forms, no surrogates, max U+10FFFF).</summary>
/// <param name="ABytes">Raw bytes, without a BOM. Empty and pure ASCII are valid.</param>
/// <returns>True for valid UTF-8; False at the first malformed sequence.</returns>
/// <remarks>
/// Pure; thread-safe. Exposed (W5-D, 2026-10-25) so the text-edit
/// writer (TTextFileFormat.Decode) tells a BOM-less UTF-8 file from an ANSI
/// one by the SAME rule the indexer uses in EnsureUtf8Bytes.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Encoding.EnsureUtf8Bytes (DRagLint.Core.Encoding.pas), DRagLint.Core.Encoding.TSourceFile.DecodeText (DRagLint.Core.Encoding.pas), DRagLint.Core.Encoding.TSourceFile.EncodingOf (DRagLint.Core.Encoding.pas), DRagLint.Preprocess.IncludeBytesUtf8 (DRagLint.Preprocess.pas)</para>
/// <para>Calls: Cardinal, System.Math.InRange/3</para>
/// <para>Returns: True; False</para>
/// <para>Complexity: 18 (cyclomatic, outer body), 64 lines (full implementation)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.Math.InRange"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsValidUtf8(const ABytes: TBytes): Boolean;

/// <summary>The 0-based CHARACTER column of a position in a UTF-8 buffer: the number of UTF-16 code units
/// (the unit a Delphi string indexes) from the start of the line up to the position.</summary>
/// <param name="ASource">The UTF-8 bytes the parser parsed (EnsureUtf8Bytes' result).</param>
/// <param name="AByteOffset">The position's byte offset in ASource (a tree-sitter node's StartByte / EndByte).</param>
/// <param name="AByteColumn">The position's byte column in its line (the node's StartPoint / EndPoint column).</param>
/// <returns>AByteColumn when the line prefix is pure ASCII; fewer when it holds a multi-byte character
/// (two for a character outside the BMP, which is a surrogate pair in a string); AByteColumn when the
/// two arguments disagree with ASource (no line start inside the buffer).</returns>
/// <remarks>
/// 1.52 EXTGAPS2: tree-sitter reports BYTE columns, every index column (refs, symbols, uses,
/// literals, data_flows, with scopes) is a CHARACTER column -- the column a reader of the source line
/// counts. Pure; thread-safe. Pinned by tests\autotest\run_extgaps2_extraction.ps1.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.IncludePatchSpots (DRagLint.Core.Indexer.pas), DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol (DRagLint.Diagnostics.ParseCache.pas), DRagLint.Doc.Facts.CatchSpansOf.AddTry (DRagLint.Doc.Facts.pas), DRagLint.Doc.SymbolFacts.HarvestJoinedSqlTexts.AddOperand (DRagLint.Doc.SymbolFacts.pas), DRagLint.Doc.SymbolFacts.HarvestNameRefArgs.Visit (DRagLint.Doc.SymbolFacts.pas) (+44 more)</para>
/// <para>Calls: Cardinal, Integer</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function Utf8ByteColToCharCol(const ASource: TBytes; AByteOffset, AByteColumn: Cardinal): Integer;

/// <summary>The inverse of Utf8ByteColToCharCol for code that keeps byte offsets: the 1-based BYTE column of
/// the 1-based CHARACTER column ACharCol on the line that starts at byte ALineStart.</summary>
/// <param name="ASource">UTF-8 bytes.</param>
/// <param name="ALineStart">Byte offset of the line's first byte in ASource.</param>
/// <param name="ACharCol">1-based character (UTF-16 unit) column, an index column.</param>
/// <returns>ACharCol on a pure-ASCII prefix; larger past a multi-byte character. Past the line end (LF) or the
/// buffer the remaining columns count one byte each.</returns>
/// <remarks>
/// 1.52 EXTGAPS2. Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.ParseCache.TAstParseCache.ByteCol (DRagLint.Diagnostics.ParseCache.pas), DRagLint.LSP.Server.ByteCol0Of (DRagLint.LSP.Server.pas), DRagLint.Refactor.Unwith.LoadRowsOf (DRagLint.Refactor.Unwith.pas)</para>
/// <para>Returns: I - ALineStart + 1 + (ACharCol - 1 - Units)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function Utf8CharColToByteCol(const ASource: TBytes; ALineStart, ACharCol: Integer): Integer;

/// <summary>The lines of a source file decoded the way the indexer decodes it (EnsureUtf8Bytes): a
/// UTF-8 / UTF-16 BOM is honoured and dropped, BOM-less valid UTF-8 is UTF-8, anything else is
/// Windows-1252.</summary>
/// <param name="APath">The source file; it must exist.</param>
/// <returns>One string per line, CR / LF / CRLF breaks removed, no trailing empty line for a final
/// line break (the TFile.ReadAllLines shape).</returns>
/// <remarks>
/// TFile.ReadAllBytes' own exceptions (file missing / unreadable) propagate unchanged. GitHub #16 (1.52): TFile.ReadAllLines(APath, TEncoding.ANSI) kept a UTF-8 BOM as the
/// text (three ANSI characters) and decoded every UTF-8 character as two ANSI ones, so context printed
/// mojibake for a unit saved as UTF-8. 2.7: a .dfm / .fmx in binary form gives its text, whose lines the index names. Thread-safe. Pinned by tests\autotest\run_v152_GH16.ps1.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ReadFileLines (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.DocExamples.TExampleRun.Check (DRagLint.CLI.DocExamples.pas), DRagLint.Core.DeclText.TDeclTextReader.LinesOf (DRagLint.Core.DeclText.pas), DRagLint.Core.Encoding.FingerprintLines (DRagLint.Core.Encoding.pas), DRagLint.Core.Encoding.TSourceFile.ReadAllLines/1 (DRagLint.Core.Encoding.pas) (+46 more)</para>
/// <para>Calls: DRagLint.Core.Encoding.SourceBytesAsParsed, System.Classes.TStringList.Create/0, System.Classes.TStrings.SetTextStr, System.Classes.TStrings.ToStringArray, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: Lines.ToStringArray</para>
/// <seealso cref="DRagLint.Core.Encoding.SourceBytesAsParsed"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <seealso cref="System.Classes.TStrings.ToStringArray"/>
/// <seealso cref="System.SysUtils.TEncoding.GetString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadSourceFileLines(const APath: string): TArray<string>;

/// <summary>The whole text of a source file decoded as ReadSourceFileLines decodes it (BOM honoured
/// and dropped, BOM-less valid UTF-8 as UTF-8, else Windows-1252); line breaks are kept as in the file.</summary>
/// <param name="APath">The source file; it must exist.</param>
/// <returns>The decoded text, without a BOM.</returns>
/// <remarks>
/// TFile.ReadAllBytes' own exceptions (file missing / unreadable) propagate unchanged. GitHub #16 follow-up (1.52): replaces TFile.ReadAllText(APath, TEncoding.ANSI) in the
/// read-only source readers. Thread-safe. The decoder it shares with ReadSourceFileLines is pinned by tests\autotest\run_v152_GH16.ps1.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.MarkerLinesOf (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.ApplyLineMarkers.LinesOf (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.BuildExceptionRewriteEdits (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DeriveSharedPeers (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoBenchContext (DRagLint.CLI.OtherVerbs.pas) (+46 more)</para>
/// <para>Calls: DRagLint.Core.Encoding.SourceBytesAsParsed, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: TEncoding.UTF8.GetString(SourceBytesAsParsed(APath))</para>
/// <seealso cref="DRagLint.Core.Encoding.SourceBytesAsParsed"/>
/// <seealso cref="System.SysUtils.TEncoding.GetString"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadSourceFileText(const APath: string): string;

const
  /// <summary>Inside a [] of a regular expression: the characters that can start a name of the source, letters outside ASCII included.</summary>
  RE_NAME_START = 'A-Za-z_\x{80}-\x{9F}\x{A1}-\x{FEFE}\x{FF00}-\x{10FFFF}';
  /// <summary>Inside a [] of a regular expression: the characters of a name.</summary>
  RE_NAME_CHAR = RE_NAME_START + '0-9';

/// <summary>Whether a character outside ASCII can stand in a name of the source.</summary>
/// <param name="AChar">The character.</param>
/// <returns>False for ASCII, for a hard space and for a BOM; True for all others: the compiler decides which are letters.</returns>
/// <remarks>Thread-safe.</remarks>
function IsNameCharOutsideAscii(AChar: Char): Boolean; inline;

/// <summary>Whether a character can start a name of the source.</summary>
/// <param name="AChar">The character.</param>
/// <returns>True for a letter of ASCII, an underscore and every character of IsNameCharOutsideAscii.</returns>
/// <remarks>Thread-safe.</remarks>
function IsNameStart(AChar: Char): Boolean;

/// <summary>Whether a character can stand inside a name of the source.</summary>
/// <param name="AChar">The character.</param>
/// <returns>True for a digit and for every character of IsNameStart.</returns>
/// <remarks>Thread-safe.</remarks>
function IsNameChar(AChar: Char): Boolean;

/// <summary>Whether a byte of a source in UTF-8 belongs to a name.</summary>
/// <param name="AByte">The byte.</param>
/// <returns>True for a letter, a digit and an underscore of ASCII and for every byte of a character outside ASCII.</returns>
/// <remarks>Thread-safe.</remarks>
function IsNameByte(AByte: Byte): Boolean;

/// <summary>A regular expression whose word classes know every name of the source. The \w and \b of TRegEx know ASCII only.</summary>
/// <param name="APattern">The pattern. Its \w, \b, A-Za-z_ and A-Za-z0-9_ are replaced; a name inside it must be escaped or plain.</param>
/// <returns>The pattern with RE_NAME_START and RE_NAME_CHAR in their places.</returns>
/// <remarks>Thread-safe.</remarks>
function NamePattern(const APattern: string): string;

/// <summary>Whether two names are one to the compiler: capital and small letters are the same, outside ASCII too.</summary>
/// <param name="AName">A name.</param>
/// <param name="AOther">The other one.</param>
/// <returns>True for equal names. SameText and the index fold ASCII letters only.</returns>
/// <remarks>Thread-safe.</remarks>
function IsSameName(const AName, AOther: string): Boolean;

/// <summary>The text whose lines and columns are those the index stores: a column of the index counts characters, so a
/// letter outside ASCII must be one character.</summary>
/// <param name="ABytes">The bytes of the file.</param>
/// <param name="AAnsiText">The same bytes read as ANSI; a caller has them for the stamp of the file.</param>
/// <param name="APath">The file the bytes come from.</param>
/// <returns>AAnsiText when every byte is ASCII; else the bytes decoded by their BOM, as UTF-8 when valid, or as ANSI.</returns>
/// <remarks>Thread-safe.</remarks>
function ParsedText(const ABytes: TBytes; const AAnsiText, APath: string): string;

type
  /// <summary>Who asks for the code page of a source file.</summary>
  /// <remarks>spfIndex = the index and all that reads as it does; spfEdit = the writers and all that shows what they would write.
  /// The two differ only in the page of a file that nothing decides: Windows-1252, and the page of this PC.</remarks>
  TSourcePageFamily = (spfIndex, spfEdit);

  /// <summary>What decided the code page of a file.</summary>
  TSourcePageOrigin = DRagLint.Core.SourcePages.TSourcePageOrigin;

  /// <summary>2.13: the code page of a source file. The only place that decides it; every reader and writer of a source asks here.</summary>
  /// <remarks>The order, the first that answers wins: a byte order mark; no byte above 127; source.codePageFiles; valid UTF-8; the CODEPAGE
  /// directive of Free Pascal; source.codePage or --codepage; DCC_CodePage of the .dproj; --codepage of the .cfg; Windows-1252. A declared page
  /// 65001 does not count for bytes that are no UTF-8. Readers and writers use the same declared page (2.14); what a writer must refuse says TSourceWrite.
  /// No other unit names TEncoding.ANSI, TEncoding.Default or a page number for a source file; DLTester area v313codepage
  /// checks that. Thread-safe. The encodings it hands out are shared: never free one.</remarks>
  TSourcePage = record
  public
    /// <summary>The page of the bytes: 0 for pure ASCII, 65001, 1200, 1201 or an ANSI page.</summary>
    CodePage: Integer;
    /// <summary>The page in which new text of the file is written: CodePage, or for pure ASCII the page a letter would get, the declared one first.</summary>
    TextPage: Integer;
    /// <summary>What decided CodePage.</summary>
    Origin: TSourcePageOrigin;
    /// <summary>The bytes of the mark at the start; 0 without one.</summary>
    BomSize: Integer;
    /// <summary>The encoding of a page number.</summary>
    /// <param name="pCodePage">The number, one that Windows knows.</param>
    /// <returns>A shared encoding; the standard one of the RTL for UTF-8, UTF-16 and the page of this PC. Never freed by the caller.</returns>
    /// <exception cref="EEncodingError">Windows does not know the page.</exception>
    class function Shared(pCodePage: Integer): TEncoding; static;
    /// <summary>Decides the code page of a file.</summary>
    /// <param name="pPath">The file; empty for text that belongs to no file.</param>
    /// <param name="pBytes">Its raw bytes; may be empty.</param>
    /// <param name="pFamily">Who asks.</param>
    /// <returns>The answer; its Encoding decodes the bytes behind the mark.</returns>
    class function OfFile(const pPath: string; const pBytes: TBytes; pFamily: TSourcePageFamily): TSourcePage; static;
    /// <summary>The page of a file that nothing decides.</summary>
    /// <param name="pFamily">Who asks.</param>
    /// <returns>A shared encoding; never freed by the caller.</returns>
    class function Fallback(pFamily: TSourcePageFamily): TEncoding; static;
    /// <summary>The encoding of TextPage.</summary>
    /// <returns>A shared encoding; the standard one of the RTL for UTF-8, UTF-16 and the page of this PC. Never freed by the caller.</returns>
    function Encoding: TEncoding;
    /// <summary>Decodes a file without a mark. Never fails: a byte that is none of the page becomes U+FFFD.</summary>
    /// <param name="pBytes">All bytes of the file.</param>
    /// <param name="pFirstBad">The offset of the first such byte; -1 = every byte is one of the page.</param>
    /// <returns>The text.</returns>
    /// <remarks>In a page of one byte a letter every byte is taken as Windows takes it, so nothing is ever bad there.</remarks>
    function Text(const pBytes: TBytes; out pFirstBad: Integer): string;
    /// <summary>The page in which the index reads a file that nothing decides.</summary>
    /// <returns>1252.</returns>
    class function PageOfNothing: Integer; static;
    /// <summary>The page the index had for a file before pages were declared and stored: by the bytes, else Windows-1252.</summary>
    /// <param name="pBytes">The raw bytes.</param>
    /// <returns>CodePage as OfFile gives it when nothing is declared.</returns>
    class function PageBefore213(const pBytes: TBytes): Integer; static;
    /// <summary>Why a writer must leave a file alone: its page is declared, and bytes of it are none of that page or do not come back.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pBytes">Its raw bytes.</param>
    /// <returns>A sentence in plain ASCII with the line, the byte, the page and who declared it; '' = it may be written.</returns>
    /// <remarks>A binary form has no page as a whole: its strings are looked at by the writer of the form.</remarks>
    class function WriteRefusal(const pPath: string; const pBytes: TBytes): string; static;
    /// <summary>The first byte that the text of a file does not give back when it is written.</summary>
    /// <param name="pBytes">All bytes of the file.</param>
    /// <returns>Its offset; -1 = every byte comes back.</returns>
    function FirstLost(const pBytes: TBytes): Integer;
    /// <summary>The line a byte stands in.</summary>
    /// <param name="pBytes">The bytes.</param>
    /// <param name="pOffset">The offset, from 0.</param>
    /// <returns>The line, from 1, for a page with ASCII bytes for ASCII letters.</returns>
    class function LineOfByte(const pBytes: TBytes; pOffset: Integer): Integer; static;
    /// <summary>True for a page that a source file may be declared in.</summary>
    /// <param name="pCodePage">The number.</param>
    /// <returns>True for the ANSI, OEM, ISO 8859 and KOI8-R pages, the four of East Asia and UTF-8, and for any other of one byte a letter
    /// that gives every byte back. False for a page with shift states (ISO-2022, UTF-7), for UTF-16 and for one Windows does not know.</returns>
    class function IsAccepted(pCodePage: Integer): Boolean; static;
    /// <summary>The ANSI code page of this PC.</summary>
    /// <returns>TEncoding.ANSI, or the page a test put in its place (SetMachinePage). Never freed by the caller.</returns>
    class function Machine: TEncoding; static;
    /// <summary>For tests: answers as a PC with another ANSI code page would.</summary>
    /// <param name="pCodePage">The page; 0 = that of this PC again.</param>
    /// <remarks>Process-wide.</remarks>
    class procedure SetMachinePage(pCodePage: Integer); static;
    /// <summary>The bytes as text in the page of this PC, whatever the file is: for a search after ASCII words.</summary>
    /// <param name="pBytes">The bytes, of a file or of a parsed source.</param>
    /// <returns>The text. Letters outside ASCII may be wrong: never show it and never write it.</returns>
    class function ByteText(const pBytes: TBytes): string; overload; static;
    /// <summary>ByteText of a part of the bytes.</summary>
    /// <param name="pBytes">The bytes.</param>
    /// <param name="pStart">The first byte, from 0.</param>
    /// <param name="pCount">How many bytes.</param>
    /// <returns>The text of the part.</returns>
    class function ByteText(const pBytes: TBytes; pStart, pCount: Integer): string; overload; static;
    /// <summary>The text of an editor of RAD Studio, which hands it out as UTF-8 whatever the file is.</summary>
    /// <param name="pBytes">What the reader of the editor gave.</param>
    /// <returns>The text; bytes that are no UTF-8 (Delphi 7 and older) are read in the page of this PC.</returns>
    class function EditorText(const pBytes: TBytes): string; static;
    /// <summary>Is the text of an editor the one that is on disk?</summary>
    /// <param name="pText">EditorText of the editor.</param>
    /// <param name="pDisk">The bytes of the file.</param>
    /// <param name="pPath">The file.</param>
    /// <returns>True when nothing is unsaved: the IDE read the file in the page of this PC, or by its mark, or in the page of the project.</returns>
    class function IsSaved(const pText: string; const pDisk: TBytes; const pPath: string): Boolean; static;
    /// <summary>The bytes of an unsaved text for a program that is to read it in place of the file.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>ASCII, or UTF-8 with a mark: no declared page changes how it is read.</returns>
    class function ForAnotherProgram(const pText: string): TBytes; static;
    /// <summary>The stamp of a file: what the index stores as its hash.</summary>
    /// <param name="pBytes">The raw bytes of the file.</param>
    /// <returns>SHA-256 over ByteText. It depends on the page of this PC and is kept so: another stamp would parse every index again.</returns>
    class function Stamp(const pBytes: TBytes): string; static;
  end;

  /// <summary>2.7 LOCK27: an existing file could not be read (another program holds it, no access), also after the
  /// short retry of TSourceFile. Path names the file; the message says "cannot read" and gives the system's reason.</summary>
  /// <remarks>An EInOutError, so every handler written for TFile's read errors still answers. The command line turns an
  /// unhandled one into error[unreadable-file] and exit 2 instead of FATAL.</remarks>
  ESourceUnreadable = class(EInOutError);

  /// <summary>2.10: a source that was read and is nested too deep to be analysed. Path names the file.</summary>
  ESourceTooDeep = class(ESourceUnreadable);

  /// <summary>A change that was not written: a file of it cannot hold the new text, or would lose characters. Nothing of the
  /// change is on disk.</summary>
  /// <remarks>The command line turns an unhandled one into "REFUSED (not-written)" and exit 2 instead of FATAL.</remarks>
  ETextNotWritten = class(EEncodingError);

  /// <summary>Why a text cannot be written in an encoding: names the first character that the encoding does not have.</summary>
  /// <param name="pText">The text to write.</param>
  /// <param name="pEncoding">The encoding of the file; must not be nil.</param>
  /// <returns>A sentence in plain ASCII with the code point, its line in pText and the code page; '' when every character
  /// can be written and read back.</returns>
  /// <remarks>The writers refuse with it. None of them changes the encoding of a file by itself.</remarks>
  TUnfitText = record
    class function Reason(const pText: string; pEncoding: TEncoding): string; static;
  end;

  /// <summary>2.14: the one check of every writer of source text.</summary>
  /// <remarks>Because the old text gives all its bytes back and one letter is always the same bytes, a text that passes here is written with the
  /// old bytes outside the changed place.</remarks>
  TSourceWrite = record
    /// <summary>Why a text must not be written into a file.</summary>
    /// <param name="pPath">The file; '' for text that belongs to none.</param>
    /// <param name="pOld">The bytes the file has now; nil for a new or empty one.</param>
    /// <param name="pText">The whole new text.</param>
    /// <param name="pEncoding">The encoding it is to be written in.</param>
    /// <returns>A sentence in plain ASCII, with the line of the letter or byte it is about; '' = write it.</returns>
    /// <remarks>Refused: a file whose declared page does not fit its bytes; a letter the page does not have; an encoding other than the declared one;
    /// and a new letter in a file whose page nobody declared while its bytes look like another one: it would be written in the wrong page.</remarks>
    class function Refusal(const pPath: string; const pOld: TBytes; const pText: string; pEncoding: TEncoding): string; static;
    /// <summary>For a file another program wrote: did a letter outside ASCII change, come or go?</summary>
    /// <param name="pOld">The bytes before.</param>
    /// <param name="pNew">The bytes after.</param>
    /// <param name="pPath">The file.</param>
    /// <returns>What happened, with the line of the new file; '' when the same letters stand in the same order, as the same bytes or, in a file that
    /// is UTF-8 or UTF-16 now, as the same characters.</returns>
    class function LettersChanged(const pOld, pNew: TBytes; const pPath: string): string; static;
  end;

  /// <summary>2.7 LOCK27: a settings file of the run exists and could not be read. The run must stop: other settings
  /// would give another answer than the one the user configured.</summary>
  ESettingsUnreadable = class(ESourceUnreadable);

  /// <summary>2.7 LOCK27: the shared reader. The methods decode exactly as the TFile method of the same name; what they add
  /// is for a file that exists and cannot be opened: a short retry, the report to OnUnreadableSource, one clear error.</summary>
  /// <remarks>Thread-safe. A missing file raises what TFile raises, at once and unreported. All retries of one command, or
  /// of one request of a server (ForgetUnreadable starts it), together wait 3 seconds at most, so many locked files cannot
  /// stall a run. A process that sets no hook (the IDE plugin, the tools) has them back after 10 seconds without a wait.</remarks>
  TSourceFile = class
  strict private
    class procedure Attempt(const pPath: string; const pRead: TProc; pSettings: Boolean = False); static;
  public
    /// <summary>TFile.ReadAllBytes with retry and report.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The raw bytes.</returns>
    /// <exception cref="ESourceUnreadable">The file exists and cannot be read; reported first when a hook is set.</exception>
    class function ReadAllBytes(const pPath: string): TBytes; static;
    /// <summary>TFile.ReadAllText with retry and report.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The decoded text (BOM, else UTF-8 when valid, else ANSI).</returns>
    /// <exception cref="ESourceUnreadable">The file exists and cannot be read; reported first when a hook is set.</exception>
    class function ReadAllText(const pPath: string): string; overload; static;
    /// <summary>TFile.ReadAllText with retry and report.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pEncoding">The encoding of a file without BOM.</param>
    /// <returns>The decoded text.</returns>
    /// <exception cref="ESourceUnreadable">The file exists and cannot be read; reported first when a hook is set.</exception>
    class function ReadAllText(const pPath: string; const pEncoding: TEncoding): string; overload; static;
    /// <summary>TFile.ReadAllLines with retry and report.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The lines, decoded as ReadAllText decodes them.</returns>
    /// <exception cref="ESourceUnreadable">The file exists and cannot be read; reported first when a hook is set.</exception>
    class function ReadAllLines(const pPath: string): TArray<string>; overload; static;
    /// <summary>TFile.ReadAllLines with retry and report.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pEncoding">The encoding of a file without BOM.</param>
    /// <returns>The lines.</returns>
    /// <exception cref="ESourceUnreadable">The file exists and cannot be read; reported first when a hook is set.</exception>
    class function ReadAllLines(const pPath: string; const pEncoding: TEncoding): TArray<string>; overload; static;
    /// <summary>The text of a file the user owns and writes with an editor of his choice (project, settings, list): BOM
    /// honoured, BOM-less valid UTF-8 as UTF-8, else Windows-1252.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The text, without a BOM.</returns>
    /// <exception cref="ESourceUnreadable">The file exists and cannot be read; reported first when a hook is set.</exception>
    class function ReadUserText(const pPath: string): string; static;
    /// <summary>ReadUserText, split into lines.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The lines.</returns>
    /// <exception cref="ESourceUnreadable">The file exists and cannot be read; reported first when a hook is set.</exception>
    class function ReadUserLines(const pPath: string): TArray<string>; static;
    /// <summary>The text of a settings file of the run, decoded as ReadUserText decodes.</summary>
    /// <param name="pPath">The settings file.</param>
    /// <returns>The text.</returns>
    /// <exception cref="ESettingsUnreadable">The file exists and cannot be read. Never skipped and never reported as a
    /// source file, whatever the hook.</exception>
    class function ReadSettings(const pPath: string): string; static;
    /// <summary>ReadAllText for a walk that may go on without the file.</summary>
    /// <param name="pPath">An existing file.</param>
    /// <returns>The text; '' for an unreadable (reported) file in a command that skips such files.</returns>
    /// <exception cref="ESourceUnreadable">The file is unreadable and the command does not skip (index).</exception>
    class function TextOrSkip(const pPath: string): string; static;
    /// <summary>The encoding a source file is stored in: its BOM, else UTF-8 when a high byte is there and the bytes are valid UTF-8,
    /// else the system code page. The one rule of every reader and writer of source text, so a column counts the same characters in all.</summary>
    /// <param name="pBytes">The raw bytes of the file; may be empty.</param>
    /// <param name="pBomSize">Out: the bytes the BOM takes; 0 without one.</param>
    /// <param name="pPath">The file the bytes come from; empty for text that belongs to no file.</param>
    /// <returns>A shared encoding (TSourcePage, spfEdit); never freed by the caller.</returns>
    class function EncodingOf(const pBytes: TBytes; out pBomSize: Integer; const pPath: string = ''): TEncoding; static;
    /// <summary>The text of a source file's bytes, decoded by EncodingOf, without the BOM.</summary>
    /// <param name="pBytes">The raw bytes of the file; may be empty.</param>
    /// <param name="pPath">The file the bytes come from; empty for text that belongs to no file.</param>
    /// <returns>The text; '' for no bytes.</returns>
    class function DecodeText(const pBytes: TBytes; const pPath: string = ''): string; static;
    /// <summary>The lines of a file, decoded by DecodeText, with the retry and the report of ReadAllBytes.</summary>
    /// <param name="pLines">Filled with the lines; the caller owns it.</param>
    /// <param name="pPath">An existing file.</param>
    /// <exception cref="ESourceUnreadable">The file exists and stayed unreadable.</exception>
    class procedure LoadLines(const pLines: TStrings; const pPath: string); static;
    /// <summary>Was this file reported unreadable since the last ForgetUnreadable?</summary>
    /// <param name="pPath">The path, compared without case.</param>
    /// <returns>True when a read of it failed while a hook was set. A rule that concludes from the absence of something
    /// in that file must then stay silent.</returns>
    class function WasUnreadable(const pPath: string): Boolean; static;
    /// <summary>Hands a file the caller had to leave out to OnUnreadableSource.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pReason">Why.</param>
    /// <returns>False when no hook is set; the caller then reports it itself.</returns>
    class function Report(const pPath, pReason: string): Boolean; static;
    /// <summary>Forgets the reported files and gives the retries back: a new command, or a new request of a server, starts.</summary>
    class procedure ForgetUnreadable; static;
  end;

var
  /// <summary>2.6 LOCKENABLE26: called with the path and the reason when a source file that exists cannot be opened
  /// (locked, no access). The command line sets it for the length of a verb (2.7: every verb, not only lint).</summary>
  /// <remarks>nil (the default) = nothing is reported. Process-wide; set and cleared by the calling thread, called from
  /// any thread that reads.</remarks>
  OnUnreadableSource: TProc<string, string>; // dl:ok mutable-global-variable@0f5a -- REVIEWED 2026-12-24 LOCKENABLE26: one lint run at a time sets and clears it

  /// <summary>2.7 LOCK27: True while a verb runs that skips an unreadable file and goes on (lint, usages, todos ..):
  /// ReadSourceFileText / ReadSourceFileLines / TryReadSourceBytes then answer "nothing" for it.</summary>
  /// <remarks>False (the default): they raise, so a verb that plans edits never takes an unreadable file for an empty
  /// one. Meaningless without OnUnreadableSource.</remarks>
  SkipUnreadableSource: Boolean; // dl:ok mutable-global-variable@ba9b -- REVIEWED 2026-12-24 LOCK27: set and cleared with OnUnreadableSource, around one command

const
  /// <summary>How the reason of a file begins that was read only in part, a form with a damaged line for example.</summary>
  PARTLY_READ = 'only partly read: ';

/// <summary>What the system said in the message of a failed open.</summary>
/// <param name="pMessage">The RTL's message: 'Cannot create file "X". reason', for a read too.</param>
/// <returns>The reason on one line; the whole message when it has another form.</returns>
function SystemReason(const pMessage: string): string;

/// <summary>The lines of a source file for a fingerprint: read as UTF-8, and as ReadSourceFileLines when it is no valid UTF-8.</summary>
/// <param name="APath">The source file; it must exist.</param>
/// <returns>The lines.</returns>
/// <remarks>Until 2.8.0 baselines were read as UTF-8 only. A file for which that worked keeps its lines, and with them its fingerprints;
/// the second way is for the files that ended the run with EEncodingError. ESourceUnreadable comes out as from TSourceFile. Thread-safe.</remarks>
function FingerprintLines(const APath: string): TArray<string>;

/// <summary>TSourceFile.ReadAllBytes for a caller that can do without the file.</summary>
/// <param name="APath">The file to read.</param>
/// <param name="ABytes">Receives the bytes; nil when the result is False.</param>
/// <returns>False when the file could not be read, the hook took the report and SkipUnreadableSource is set.</returns>
/// <exception cref="EInOutError">The read failed and this verb does not skip.</exception>
function TryReadSourceBytes(const APath: string; out ABytes: TBytes): Boolean;

/// <summary>For a reader that opens the file itself (LoadFromFile): may it? Reports an unreadable file.</summary>
/// <param name="APath">An existing file.</param>
/// <returns>False only when this verb skips (SkipUnreadableSource) and the file cannot be opened; it has then been reported.</returns>
/// <remarks>A probe: a lock taken after it is not covered.</remarks>
function CanReadSource(const APath: string): Boolean;
implementation

uses
  System.Math,
  System.SyncObjs,
  System.IOUtils,
  System.StrUtils,
  System.Character,
  System.Hash,
  System.Generics.Collections,
  Winapi.Windows,
  DRagLint.Core.PageHint,
  DRagLint.Core.FormText;  // dl:ok circular-uses@71fd -- binary form files are turned into text by FormText, which reads its files through this unit; the use stays in the implementation

const
  CP_ANSI_LATIN = 1252; { Windows-1252, the ANSI fallback for bytes that are not valid UTF-8 }
  CP_UTF16      = 1200;
  CP_UTF16_BE   = 1201;
  MAX_ASCII_BYTE = $7F;

{ Strict UTF-8 validation: an explicit continuation-byte walk with the RFC 3629
  bounds (max U+10FFFF, no overlong forms, no surrogate code points D800..DFFF).
  Returns True iff every byte belongs to a well-formed UTF-8 sequence. No
  exceptions are used for control flow. }
function IsValidUtf8(const ABytes: TBytes): Boolean;
var
  I, N   : Integer;
  B0     : Byte   ;
  Extra  : Integer;  { number of continuation bytes expected after the lead byte }
  CP     : Cardinal;
  MinCP  : Cardinal; { smallest code point legal for this sequence length (overlong guard) }
  J, Cont: Integer;
begin
  Result:= True;
  N:= Length(ABytes);
  I:= 0;
  while I < N do
  begin
    B0:= ABytes[I];
    if B0 < $80 then
    begin
      { 0xxxxxxx -- ASCII }
      Inc(I);
      Continue;
    end
    else if InRange(B0, $C2, $DF) then  // dl:ok magic-literal@d2bc -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: UTF-8 lead-byte and surrogate bounds fixed by RFC 3629; the comment on the next line names the sequence length, a named constant per bound would only restate it
    begin
      { 110xxxxx -- 2-byte sequence. C0/C1 are always overlong -> excluded above. }
      Extra := 1;
      CP    := B0 and $1F;
      MinCP := $80;
    end
    else if InRange(B0, $E0, $EF) then  // dl:ok magic-literal@15e8 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: UTF-8 lead-byte and surrogate bounds fixed by RFC 3629; the comment on the next line names the sequence length, a named constant per bound would only restate it
    begin
      { 1110xxxx -- 3-byte sequence. }
      Extra := 2;
      CP    := B0 and $0F;
      MinCP := $800;
    end
    else if InRange(B0, $F0, $F4) then  // dl:ok magic-literal@0301 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: UTF-8 lead-byte and surrogate bounds fixed by RFC 3629; the comment on the next line names the sequence length, a named constant per bound would only restate it
    begin
      { 11110xxx -- 4-byte sequence. F5..F7 would exceed U+10FFFF. }
      Extra := 3;
      CP    := B0 and $07;
      MinCP := $10000;
    end
    else
    begin
      { 80..BF stray continuation, or C0/C1/F5..FF: not a legal lead byte. }
      Exit(False);
    end;

    { Consume the expected continuation bytes (each must be 10xxxxxx). }
    if I + Extra >= N then Exit(False);
    for J:= 1 to Extra do
    begin
      Cont:= ABytes[I + J];
      if (Cont and $C0) <> $80 then Exit(False);
      CP:= (CP shl 6) or Cardinal(Cont and $3F);
    end;

    { Reject overlong encodings, surrogates, and out-of-range code points. }
    if CP < MinCP then Exit(False);
    if InRange(CP, $D800, $DFFF) then Exit(False);  // dl:ok magic-literal@3ec7 -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: UTF-8 lead-byte and surrogate bounds fixed by RFC 3629; the comment on the next line names the sequence length, a named constant per bound would only restate it
    if CP > $10FFFF then Exit(False);

    Inc(I, Extra + 1);
  end;
end;

{ Is it a form whose letters can stand there as numbers of bytes? }
function IsOldForm(const APath: string): Boolean;
begin
  Result:= (APath <> '') and MatchText(ExtractFileExt(APath), ['.dfm', '.fmx']) and TSourcePages.DeclaredFor(APath).OldForms;
end;

function EnsureUtf8Bytes(const ABytes: TBytes; const APath: string): TBytes;
var
  N     : Integer   ;
  S     : string    ;
begin
  N:= Length(ABytes);
  if N = 0 then Exit(nil);

  { UTF-8 BOM (EF BB BF): strip it; the remainder is already UTF-8. }
  if (N >= 3) and (ABytes[0] = $EF) and (ABytes[1] = $BB) and (ABytes[2] = $BF) then
  begin
    SetLength(Result, N - 3);
    if N - 3 > 0 then Move(ABytes[3], Result[0], N - 3);
    { A BOM file can still carry a stray ANSI byte (B07): fall back to CP1252 for the remainder. }
    if not IsValidUtf8(Result) then Result:= TEncoding.UTF8.GetBytes(TSourcePage.Fallback(spfIndex).GetString(Result));
    Exit;
  end;

  { UTF-16 LE BOM (FF FE) -> decode as UTF-16LE, re-encode UTF-8. }
  if (N >= 2) and (ABytes[0] = $FF) and (ABytes[1] = $FE) then
  begin
    S:= TEncoding.Unicode.GetString(ABytes);           { GetString does NOT skip the BOM: U+FEFF stays in S and re-encodes as EF BB BF }
    Exit(TEncoding.UTF8.GetBytes(S));
  end;

  { UTF-16 BE BOM (FE FF) -> decode as UTF-16BE, re-encode UTF-8. }
  if (N >= 2) and (ABytes[0] = $FE) and (ABytes[1] = $FF) then
  begin
    S:= TEncoding.BigEndianUnicode.GetString(ABytes);  { GetString does NOT skip the BOM: U+FEFF stays in S and re-encodes as EF BB BF }
    Exit(TEncoding.UTF8.GetBytes(S));
  end;

  { No BOM: bytes that are UTF-8 pass unchanged (ASCII is UTF-8 too), the others are ANSI in the page of the file. }
  var Page: TSourcePage:= TSourcePage.OfFile(APath, ABytes, spfIndex);
  if Page.Origin in [spoAscii, spoUtf8] then Exit(ABytes);
  var Source: TBytes:= if IsOldForm(APath) then CodesToCharacters(ABytes, Page.Encoding) else ABytes;
  var FirstBad: Integer;
  Result:= TEncoding.UTF8.GetBytes(Page.Text(Source, FirstBad));
end;

function Utf8ByteColToCharCol(const ASource: TBytes; AByteOffset, AByteColumn: Cardinal): Integer;
const
  UTF8_CONT_FIRST = $80; { 10xxxxxx: a continuation byte, no character of its own }
  UTF8_LEAD2_FIRST = $C0; { 110xxxxx / 1110xxxx: a BMP character, one UTF-16 unit }
  UTF8_LEAD4_FIRST = $F0; { 11110xxx: outside the BMP, a surrogate pair }
begin
  Result:= Integer(AByteColumn);
  if (AByteColumn = 0) or (AByteColumn > AByteOffset) or (AByteOffset > Cardinal(Length(ASource))) then Exit;
  Result:= 0;
  for var I: Integer:= Integer(AByteOffset - AByteColumn) to Integer(AByteOffset) - 1 do
  begin
    var B: Byte:= ASource[I];
    if B < UTF8_CONT_FIRST then Inc(Result)
    else if B >= UTF8_LEAD4_FIRST then Inc(Result, 2)
    else if B >= UTF8_LEAD2_FIRST then Inc(Result);
  end;
end;

function Utf8CharColToByteCol(const ASource: TBytes; ALineStart, ACharCol: Integer): Integer;
const
  LF = 10;
  UTF8_CONT_FIRST = $80;
  UTF8_LEAD2_FIRST = $C0;
  UTF8_LEAD4_FIRST = $F0;
begin
  if ALineStart < 0 then Exit(ACharCol);
  var Units: Integer:= 0;
  var I: Integer:= ALineStart;
  while (Units < ACharCol - 1) and (I < Length(ASource)) and (ASource[I] <> LF) do
  begin
    var B: Byte:= ASource[I];
    if B >= UTF8_LEAD4_FIRST then Inc(Units, 2) else Inc(Units);
    Inc(I);
    while (I < Length(ASource)) and (ASource[I] >= UTF8_CONT_FIRST) and (ASource[I] < UTF8_LEAD2_FIRST) do Inc(I);
  end;
  Result:= I - ALineStart + 1 + (ACharCol - 1 - Units);
end;

{ The bytes of APath as the indexer parses them: UTF-8, and of a binary form file its text, whose lines the index names. }
function SourceBytesAsParsed(const APath: string): TBytes;
begin
  TryReadSourceBytes(APath, Result);
  var Text: TBytes;
  var Error: string;
  if IsBinaryForm(Result) and MatchText(ExtractFileExt(APath), ['.dfm', '.fmx']) and BinaryFormToText(Result, Text, Error, APath) then Result:= Text;
  Result:= EnsureUtf8Bytes(Result, APath);
end;

function ReadSourceFileLines(const APath: string): TArray<string>;
var
  Lines: TStringList;
begin
  Lines:= TStringList.Create;
  try
    Lines.Text:= TEncoding.UTF8.GetString(SourceBytesAsParsed(APath));
    Result:= Lines.ToStringArray;
  finally
    Lines.Free;
  end; // try
end; // function

function IsNameCharOutsideAscii(AChar: Char): Boolean;
begin
  Result:= (AChar > #127) and (AChar <> #$00A0) and (AChar <> #$FEFF);
end;

function IsNameStart(AChar: Char): Boolean;
begin
  Result:= CharInSet(AChar, ['A'..'Z', 'a'..'z', '_']) or IsNameCharOutsideAscii(AChar);
end;

function IsNameChar(AChar: Char): Boolean;
begin
  Result:= CharInSet(AChar, ['0'..'9']) or IsNameStart(AChar);
end;

function IsNameByte(AByte: Byte): Boolean;
const
  FIRST_OUTSIDE_ASCII = $80;
begin
  Result:= (AByte >= FIRST_OUTSIDE_ASCII) or IsNameChar(Chr(AByte));
end;

function IsSameName(const AName, AOther: string): Boolean;
begin
  Result:= SameText(AName, AOther) or (AName.ToLowerInvariant = AOther.ToLowerInvariant);
end;

function NamePattern(const APattern: string): string;
const
  ESCAPE = '\';
  WORD_EDGE = '(?:(?<=[' + RE_NAME_CHAR + '])(?![' + RE_NAME_CHAR + '])|(?<![' + RE_NAME_CHAR + '])(?=[' + RE_NAME_CHAR + ']))';
begin
  Result:= '';
  var LText: string:= APattern.Replace('A-Za-z0-9_', '\w').Replace('A-Za-z_', RE_NAME_START);
  var LInSet: Boolean:= False;
  var I: Integer:= 1;
  while I <= Length(LText) do
  begin
    var LPart: string:= LText[I];
    if (LPart = ESCAPE) and (I < Length(LText)) then LPart:= Copy(LText, I, 2)
    else if LPart = '[' then LInSet:= True
    else if LPart = ']' then LInSet:= False;
    Inc(I, Length(LPart));
    if LPart = '\w' then LPart:= if LInSet then RE_NAME_CHAR else '[' + RE_NAME_CHAR + ']'
    else if LPart = '\b' then LPart:= WORD_EDGE;
    Result:= Result + LPart;  // dl:ok concat-in-loop@362c -- REVIEWED 2026-12-27 TAILS300: a pattern of a few dozen characters
  end;
end;

{ True for a byte that is no ASCII letter: only then a code page matters. }
function HasHighByte(const ABytes: TBytes): Boolean;
begin
  for var B: Byte in ABytes do
    if B > MAX_ASCII_BYTE then Exit(True);
  Result:= False;
end;

function ParsedText(const ABytes: TBytes; const AAnsiText, APath: string): string;
begin
  Result:= if HasHighByte(ABytes) then TSourceFile.DecodeText(ABytes, APath) else AAnsiText;
end;

function ReadSourceFileText(const APath: string): string;
begin
  Result:= TEncoding.UTF8.GetString(SourceBytesAsParsed(APath));
end; // function

const
  RETRY_TRIES    = 5;    { reads of one locked file, a source file }
  SETTINGS_TRIES = 11;   { and of a settings file: without it there is no run }
  RETRY_WAIT_MS  = 100;
  RETRY_BUDGET   = 30;   { waits of one command or one request of a server: 3 s }
  BUDGET_REST_MS = 10_000; { a process without commands has the budget back after so long }

var
  GLock      : TCriticalSection;
  GUnreadable: TArray<string>; // the paths reported since ForgetUnreadable
  GWaits     : Integer;        // waits spent, of RETRY_BUDGET; under GLock like the next one
  GLastWait  : UInt64;         // tick of the last wait
  GPages     : TObjectDictionary<Integer, TEncoding>; // the encodings TSourcePage made, by page; under GLock
  GMachine   : Integer;        // the page a test set in place of that of this PC; 0 = none

class function TSourcePage.Shared(pCodePage: Integer): TEncoding;
begin
  case pCodePage of
    CP_UTF8: Exit(TEncoding.UTF8);
    CP_UTF16: Exit(TEncoding.Unicode);
    CP_UTF16_BE: Exit(TEncoding.BigEndianUnicode);
  end;
  if Cardinal(pCodePage) = TEncoding.ANSI.CodePage then Exit(TEncoding.ANSI);
  GLock.Enter;
  try
    if not GPages.TryGetValue(pCodePage, Result) then
    begin
      Result:= TEncoding.GetEncoding(pCodePage);
      GPages.Add(pCodePage, Result);
    end;
  finally
    GLock.Leave;
  end;
end;

class function TSourcePage.Machine: TEncoding;
begin
  Result:= if GMachine = 0 then TEncoding.ANSI else Shared(GMachine);
end;

class procedure TSourcePage.SetMachinePage(pCodePage: Integer);
begin
  GMachine:= pCodePage;
end;

class function TSourcePage.Fallback(pFamily: TSourcePageFamily): TEncoding;
begin
  Result:= if pFamily = spfIndex then Shared(CP_ANSI_LATIN) else Machine;
end;

{ The CODEPAGE directive of Free Pascal before the first line that is not ASCII; 0 = none. UTF8 counts as none: these bytes are no UTF-8. }
function DirectivePage(const pBytes: TBytes): Integer;
const
  HEAD_BYTES = 4096; { the directive stands above the unit's first section }
  WORD_START: array[0..1] of string = ('{$codepage ', '(*$codepage ');
  WINDOWS_PREFIX = 'cp';
begin
  Result:= 0;
  var Size: Integer:= 0;
  while (Size < Length(pBytes)) and (Size < HEAD_BYTES) and (pBytes[Size] <= MAX_ASCII_BYTE) do Inc(Size);
  var Head: string:= TEncoding.ASCII.GetString(pBytes, 0, Size).ToLower;
  for var Start: string in WORD_START do
  begin
    var At: Integer:= Head.IndexOf(Start);
    if At < 0 then Continue;
    var Name: string:= Head.Substring(At + Start.Length).TrimLeft;
    if Name.StartsWith(WINDOWS_PREFIX) then Name:= Name.Substring(WINDOWS_PREFIX.Length);
    var Digits: Integer:= 0;
    while (Digits < Name.Length) and CharInSet(Name.Chars[Digits], ['0'..'9']) do Inc(Digits);
    Result:= StrToIntDef(Name.Substring(0, Digits), 0);
    if (Result = CP_UTF8) or not TSourcePage.IsAccepted(Result) then Result:= 0;
    Exit;
  end;
end;

class function TSourcePage.OfFile(const pPath: string; const pBytes: TBytes; pFamily: TSourcePageFamily): TSourcePage;

  function Answer(var pResult: TSourcePage; pPage, pTextPage: Integer; pOrigin: TSourcePageOrigin): TSourcePage;
  begin
    pResult.CodePage:= pPage;
    pResult.TextPage:= pTextPage;
    pResult.Origin  := pOrigin;
    Result:= pResult;
  end;

begin
  var Marked: TEncoding:= nil; { nil = look for a mark }
  Result.BomSize:= TEncoding.GetBufferEncoding(pBytes, Marked, TEncoding.ASCII);
  if Result.BomSize > 0 then Exit(Answer(Result, Marked.CodePage, Marked.CodePage, spoBom));
  var Undecided: Integer:= Fallback(pFamily).CodePage;
  var Declared: TDeclaredPage:= TSourcePages.DeclaredFor(pPath);
  if not HasHighByte(pBytes) then
  begin
    { a form of Delphi 2007 or older has its letters as numbers of bytes: they are read in the page like the bytes themselves }
    if (Declared.Page <> 0) and (Declared.Page <> CP_UTF8) and IsOldForm(pPath) and HasByteCodes(pBytes) then
      Exit(Answer(Result, Declared.Page, Declared.Page, Declared.Origin));
    Exit(Answer(Result, 0, if Declared.Page = 0 then Undecided else Declared.Page, spoAscii));
  end;
  if (Declared.Origin = spoFileSetting) and (Declared.Page <> CP_UTF8) then Exit(Answer(Result, Declared.Page, Declared.Page, spoFileSetting));
  if IsValidUtf8(pBytes) then Exit(Answer(Result, CP_UTF8, CP_UTF8, spoUtf8));
  var Directive: Integer:= DirectivePage(pBytes);
  if Directive <> 0 then Exit(Answer(Result, Directive, Directive, spoDirective));
  if (Declared.Page = 0) or (Declared.Page = CP_UTF8) then
  begin
    Declared.Page  := Undecided;
    Declared.Origin:= spoDefault;
  end;
  Result:= Answer(Result, Declared.Page, Declared.Page, Declared.Origin);
end;

class function TSourcePage.EditorText(const pBytes: TBytes): string;
begin
  Result:= if IsValidUtf8(pBytes) then TEncoding.UTF8.GetString(pBytes) else ByteText(pBytes);
end;

class function TSourcePage.IsSaved(const pText: string; const pDisk: TBytes; const pPath: string): Boolean;
begin
  Result:= (pText = TSourceFile.DecodeText(pDisk, pPath)) or (pText = ByteText(pDisk));
end;

class function TSourcePage.ForAnotherProgram(const pText: string): TBytes;
begin
  Result:= TEncoding.UTF8.GetBytes(pText);
  if HasHighByte(Result) then Result:= TEncoding.UTF8.GetPreamble + Result;
end;

class function TSourcePage.PageOfNothing: Integer;
begin
  Result:= CP_ANSI_LATIN;
end;

class function TSourcePage.PageBefore213(const pBytes: TBytes): Integer;
begin
  var Marked: TEncoding:= nil;
  if TEncoding.GetBufferEncoding(pBytes, Marked, TEncoding.ASCII) > 0 then Result:= Marked.CodePage
  else if not HasHighByte(pBytes) then Result:= 0
  else Result:= if IsValidUtf8(pBytes) then CP_UTF8 else CP_ANSI_LATIN;
end;

{ A page with two bytes for some letters. }
function HasPairs(pCodePage: Integer): Boolean;
begin
  var Info: TCPInfo;
  Result:= GetCPInfo(pCodePage, Info) and (Info.MaxCharSize > 1) and (pCodePage <> CP_UTF8);
end;

{ Decodes a part strictly; '' when a byte of it is none of the page. }
function StrictText(pCodePage: Integer; const pBytes: TBytes; pStart, pCount: Integer): string;
begin
  Result:= '';
  if pCount = 0 then Exit;
  var Size: Integer:= MultiByteToWideChar(pCodePage, MB_ERR_INVALID_CHARS, @pBytes[pStart], pCount, nil, 0);
  if Size = 0 then Exit;
  SetLength(Result, Size);
  MultiByteToWideChar(pCodePage, MB_ERR_INVALID_CHARS, @pBytes[pStart], pCount, PChar(Result), Size);
end;

function TSourcePage.Text(const pBytes: TBytes; out pFirstBad: Integer): string;
const
  REPLACEMENT = #$FFFD;
  PAIR = 2;
begin
  pFirstBad:= -1;
  if not HasPairs(TextPage) then Exit(Encoding.GetString(pBytes));
  Result:= StrictText(TextPage, pBytes, 0, Length(pBytes));
  if (Result <> '') or (pBytes = nil) then Exit;
  var Part: TStringBuilder:= TStringBuilder.Create(Length(pBytes));
  try
    var I: Integer:= 0;
    while I < Length(pBytes) do
    begin
      var Count: Integer:= if IsDBCSLeadByteEx(TextPage, pBytes[I]) then PAIR else 1;
      var Letter: string:= if I + Count <= Length(pBytes) then StrictText(TextPage, pBytes, I, Count) else '';
      if Letter = '' then
      begin
        if pFirstBad < 0 then pFirstBad:= I;
        Letter:= REPLACEMENT;
        Count := 1; { the byte behind a wrong first one may be a quote or a line end: it is read again }
      end;
      Part.Append(Letter);
      Inc(I, Count);
    end;
    Result:= Part.ToString;
  finally
    Part.Free;
  end;
end;

{ What a refusal says about a page. }
function DeclaredText(const pPath: string; const pPage: TSourcePage): string;
begin
  var Origin: TSourcePageOrigin:= if pPage.Origin = spoAscii then TSourcePages.DeclaredFor(pPath).Origin else pPage.Origin;
  Result:= Format('%s is in code page %d (%s)', [ExtractFileName(pPath), pPage.TextPage, Origin.Place]);
end;

class function TSourcePage.LineOfByte(const pBytes: TBytes; pOffset: Integer): Integer;
const
  LF = 10;
begin
  Result:= 1;
  for var I: Integer:= 0 to Min(pOffset, Length(pBytes)) - 1 do
    if pBytes[I] = LF then Inc(Result);
end;

function TSourcePage.FirstLost(const pBytes: TBytes): Integer;
begin
  var Written: string:= Text(pBytes, Result);
  if Result >= 0 then Exit;
  var Back: TBytes:= Encoding.GetBytes(Written);
  for var I: Integer:= 0 to High(pBytes) do
    if (I > High(Back)) or (Back[I] <> pBytes[I]) then Exit(I);
  Result:= if Length(Back) > Length(pBytes) then Length(pBytes) else -1;
end;

class function TSourcePage.WriteRefusal(const pPath: string; const pBytes: TBytes): string;
begin
  Result:= '';
  if (pPath = '') or not HasHighByte(pBytes) or IsBinaryForm(pBytes) then Exit;
  var Page: TSourcePage:= OfFile(pPath, pBytes, spfEdit);
  if not Page.Origin.IsDeclared then Exit;
  var Lost: Integer:= Page.FirstLost(pBytes);
  if Lost >= 0 then
    Result:= Format('%s, and the byte $%.2x in line %d is none of that page or has two spellings there: writing the file would lose it. Nothing is written',
      [DeclaredText(pPath, Page), pBytes[Min(Lost, High(pBytes))], LineOfByte(pBytes, Lost)]);
end;

{ The first letter outside ASCII of pText that pKnown does not have; 0 = none. }
function FirstNewLetter(const pText, pKnown: string): Integer;
begin
  for var I: Integer:= 1 to Length(pText) do
    if (pText[I] > #127) and not pKnown.Contains(pText[I]) then Exit(I);
  Result:= 0;
end;

{ The bytes above 127 of a file. }
function HighBytes(const pBytes: TBytes): TBytes;
begin
  SetLength(Result, Length(pBytes));
  var Count: Integer:= 0;
  for var B: Byte in pBytes do
    if B > MAX_ASCII_BYTE then
    begin
      Result[Count]:= B;
      Inc(Count);
    end;
  SetLength(Result, Count);
end;

{ The characters above 127 of a text. }
function HighLetters(const pText: string): string;
begin
  SetLength(Result, Length(pText));
  var Count: Integer:= 0;
  for var Letter: Char in pText do
    if Letter > #127 then
    begin
      Inc(Count);
      Result[Count]:= Letter;
    end;
  SetLength(Result, Count);
end;

class function TSourceWrite.LettersChanged(const pOld, pNew: TBytes; const pPath: string): string;
begin
  Result:= '';
  var Before: TBytes:= HighBytes(pOld);
  var After: TBytes:= HighBytes(pNew);
  if (Length(Before) = Length(After)) and ((Before = nil) or CompareMem(@Before[0], @After[0], Length(Before))) then Exit;
  var NewText: string:= TSourceFile.DecodeText(pNew, pPath);
  var NewLetters: string:= HighLetters(NewText);
  var OldLetters: string:= HighLetters(TSourceFile.DecodeText(pOld, pPath));
  if (NewLetters = OldLetters) and (TSourcePage.OfFile(pPath, pNew, spfEdit).Origin in [spoBom, spoUtf8]) then Exit;
  var Same: Integer:= 0; { letters from the start that did not change }
  while (Same < Min(Length(NewLetters), Length(OldLetters))) and (NewLetters[Same + 1] = OldLetters[Same + 1]) do Inc(Same);
  var Line: Integer:= 1;
  for var Letter: Char in NewText do
  begin
    if Letter = #10 then Inc(Line);
    if Letter > #127 then Dec(Same);
    if Same < 0 then Break;
  end;
  Result:= Format('letters outside ASCII were changed (line %d)', [Line]);
end;

class function TSourceWrite.Refusal(const pPath: string; const pOld: TBytes; const pText: string; pEncoding: TEncoding): string;
const
  WRONG_PAGE = '%s, and the new text would be written in code page %d. Nothing is written';
  GUESSED = 'nobody says in which code page %s is, its bytes look like %s, and the new text holds the character U+%.4x (line %d): it would be written ' +
    'in code page %d. Name the page first: drag-lint settings set source.codePage %s';
begin
  Result:= TSourcePage.WriteRefusal(pPath, pOld);
  if (Result <> '') or (FirstNewLetter(pText, '') = 0) then Exit;
  var IsUnicode: Boolean:= (pEncoding.CodePage = CP_UTF8) or (pEncoding.CodePage = CP_UTF16) or (pEncoding.CodePage = CP_UTF16_BE);
  if not IsUnicode and (pPath <> '') then
  begin
    var Page: TSourcePage:= TSourcePage.OfFile(pPath, pOld, spfEdit);
    if (Page.TextPage <> Integer(pEncoding.CodePage)) and (Page.Origin.IsDeclared or (TSourcePages.DeclaredFor(pPath).Page <> 0)) then
      Exit(Format(WRONG_PAGE, [DeclaredText(pPath, Page), pEncoding.CodePage]));
    var Hint: Integer:= if Page.Origin = spoDefault then PageHint(pOld) else HINT_NONE;
    if (Hint <> HINT_NONE) and (Hint <> Page.TextPage) then
    begin
      var At: Integer:= FirstNewLetter(pText, TSourceFile.DecodeText(pOld, pPath));
      if At > 0 then
        Exit(Format(GUESSED, [ExtractFileName(pPath), if Hint = HINT_UNKNOWN then 'no Western text' else Hint.ToString, Ord(pText[At]),
          1 + pText.Substring(0, At - 1).CountChar(#10), Page.TextPage, if Hint = HINT_UNKNOWN then '<number>' else Hint.ToString]));
    end;
  end;
  Result:= TUnfitText.Reason(pText, pEncoding);
end;

class function TSourcePage.IsAccepted(pCodePage: Integer): Boolean;
const
  KNOWN: array[0..29] of Integer = (437, 850, 866, 874, 932, 936, 949, 950, 1250, 1251, 1252, 1253, 1254, 1255, 1256, 1257, 1258, 20866,
    28591, 28592, 28593, 28594, 28595, 28596, 28597, 28598, 28599, 28603, 28605, 65001);
  BYTE_VALUES = 256;
begin
  var Info: TCPInfo;
  if (pCodePage <= 0) or not GetCPInfo(pCodePage, Info) then Exit(False);
  for var Page: Integer in KNOWN do
    if Page = pCodePage then Exit(True);
  if (Info.MaxCharSize <> 1) then Exit(False);
  var All: TBytes;
  SetLength(All, BYTE_VALUES);
  for var I: Integer:= 0 to High(All) do All[I]:= Byte(I);
  try
    var Page: TEncoding:= Shared(pCodePage);
    var Back: TBytes:= Page.GetBytes(Page.GetString(All));
    Result:= (Length(Back) = BYTE_VALUES) and CompareMem(@All[0], @Back[0], BYTE_VALUES);
    for var I: Integer:= 0 to MAX_ASCII_BYTE do
      if Page.GetString(All, I, 1) <> Char(I) then Exit(False); { EBCDIC }
  except
    on EEncodingError do Result:= False;
  end;
end;
function TSourcePage.Encoding: TEncoding;
begin
  Result:= Shared(TextPage);
end;

class function TSourcePage.ByteText(const pBytes: TBytes): string;
begin
  Result:= Machine.GetString(pBytes);
end;

class function TSourcePage.ByteText(const pBytes: TBytes; pStart, pCount: Integer): string;
begin
  Result:= Machine.GetString(pBytes, pStart, pCount);
end;

class function TSourcePage.Stamp(const pBytes: TBytes): string;
begin
  Result:= THashSHA2.GetHashString(ByteText(pBytes));
end;

{ One retry wait; False when the budget is spent. }
function WaitForRetry: Boolean;
begin
  GLock.Enter;
  try
    if not Assigned(OnUnreadableSource) and (TThread.GetTickCount64 - GLastWait > BUDGET_REST_MS) then GWaits:= 0;
    Result:= GWaits < RETRY_BUDGET;
    if Result then
    begin
      Inc(GWaits);
      GLastWait:= TThread.GetTickCount64;
    end;
  finally
    GLock.Leave;
  end;
  if Result then Sleep(RETRY_WAIT_MS);
end;

{ The RTL says 'Cannot create file "X". <system reason>' for a failed READ, and EInOutError adds '[X]' on a line of its
  own: the system's reason only. }
function SystemReason(const pMessage: string): string;
begin
  var Quoted: Integer:= pMessage.IndexOf('". ');
  Result:= if Quoted > 0 then pMessage.Substring(Quoted + Length('". ')) else pMessage;
  var PathLine: Integer:= Result.IndexOf(#13#10'[');
  if PathLine > 0 then Result:= Result.Substring(0, PathLine);
  Result:= Result.Replace(#13, ' ').Replace(#10, ' ').Trim;
end;

class procedure TSourceFile.Attempt(const pPath: string; const pRead: TProc; pSettings: Boolean);  // dl:ok boolean-flag-parameter@1b90 -- REVIEWED 2026-12-24 LOCK27: private; the flag chooses the number of tries and the exception class of one loop
begin
  var Left: Integer:= if pSettings then SETTINGS_TRIES else if WasUnreadable(pPath) then 1 else RETRY_TRIES;
  var Reason: string:= '';
  while Left > 0 do
  begin
    try
      pRead();
      Exit;
    except
      on E: EInOutError do
      begin
        if not FileExists(pPath) then raise;
        Reason:= E.Message;
      end;
      on E: EStreamError do { opened, but a range of it is locked }
      begin
        if not FileExists(pPath) then raise;
        Reason:= E.Message;
      end;
    end;
    Dec(Left);
    if (Left > 0) and not WaitForRetry then Break;
  end;
  Reason:= SystemReason(Reason);
  if pSettings then
    raise ESettingsUnreadable.Create(Format('cannot read the settings file %s: %s', [pPath, Reason]), pPath);
  Report(pPath, 'cannot read it: ' + Reason);  // dl:ok function-result-ignored@44c0 -- REVIEWED 2026-12-24 LOCK27: the read error is raised in the next line whether or not a hook took the report
  raise ESourceUnreadable.Create(Format('cannot read %s: %s', [pPath, Reason]), pPath);
end;

class function TSourceFile.ReadAllBytes(const pPath: string): TBytes;
begin
  var Read: TBytes;
  Attempt(pPath, procedure begin Read:= TFile.ReadAllBytes(pPath); end);
  Result:= Read;
end;

class function TSourceFile.ReadAllText(const pPath: string): string;
begin
  var Read: string;
  Attempt(pPath, procedure begin Read:= DecodeText(TFile.ReadAllBytes(pPath), pPath); end);  // the path is a source file the project index recorded, read only  // dl:ok taint-path-traversal@adc4 -- REVIEWED 2026-12-29 CODEPAGE313: the reader of every file; which files a run may read is decided by its callers
  Result:= Read;
end;

class function TSourceFile.ReadAllText(const pPath: string; const pEncoding: TEncoding): string;
begin
  var Read: string;
  Attempt(pPath, procedure begin Read:= TFile.ReadAllText(pPath, pEncoding); end);
  Result:= Read;
end;

class function TSourceFile.ReadAllLines(const pPath: string): TArray<string>;
begin
  var Read: TArray<string>;
  Attempt(pPath, procedure
    begin
      try
        Read:= TArray<string>(TFile.ReadAllLines(pPath));
      except
        on E: EEncodingError do { a stray byte behind a UTF-8 mark; not in the overload below: the index stores what its callers find }
          Read:= ReadSourceFileLines(pPath);
      end;
    end);
  Result:= Read;
end;

class function TSourceFile.ReadAllLines(const pPath: string; const pEncoding: TEncoding): TArray<string>;
begin
  var Read: TArray<string>;
  Attempt(pPath, procedure begin Read:= TArray<string>(TFile.ReadAllLines(pPath, pEncoding)); end);
  Result:= Read;
end;

class function TSourceFile.ReadSettings(const pPath: string): string;
begin
  var Read: string;
  Attempt(pPath, procedure begin Read:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(TFile.ReadAllBytes(pPath))); end, True);
  Result:= Read;
end;

class function TSourceFile.ReadUserText(const pPath: string): string;
begin
  Result:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(ReadAllBytes(pPath)));
end;

class function TSourceFile.ReadUserLines(const pPath: string): TArray<string>;
begin
  var Lines:= TStringList.Create;
  try
    Lines.Text:= ReadUserText(pPath);
    Result:= Lines.ToStringArray;
  finally
    Lines.Free;
  end;
end;

class function TSourceFile.TextOrSkip(const pPath: string): string;
begin
  try
    Result:= ReadAllText(pPath);
  except
    on ESourceUnreadable do
      if SkipUnreadableSource then Result:= '' else raise;
  end;
end;

class procedure TSourceFile.LoadLines(const pLines: TStrings; const pPath: string);
begin
  var Stream: TBytesStream:= TBytesStream.Create; { a stream, so a missing file raises what LoadFromFile raises }
  try
    Attempt(pPath, procedure begin Stream.LoadFromFile(pPath); end);
    pLines.Text:= DecodeText(Copy(Stream.Bytes, 0, Stream.Size), pPath);
  finally
    Stream.Free;
  end;
end;

class function TSourceFile.EncodingOf(const pBytes: TBytes; out pBomSize: Integer; const pPath: string): TEncoding;
begin
  var Page: TSourcePage:= TSourcePage.OfFile(pPath, pBytes, spfEdit);
  pBomSize:= Page.BomSize;
  Result  := Page.Encoding;
end;

class function TSourceFile.DecodeText(const pBytes: TBytes; const pPath: string): string;
begin
  var Page: TSourcePage:= TSourcePage.OfFile(pPath, pBytes, spfEdit);
  var Bom: Integer:= Page.BomSize;
  var Enc: TEncoding:= Page.Encoding;
  if Length(pBytes) = Bom then Exit('');
  if HasPairs(Page.TextPage) then
  begin
    var FirstBad: Integer;
    Exit(Page.Text(pBytes, FirstBad)); { as the index reads it: a broken pair is U+FFFD, no other letter }
  end;
  if (Enc <> TEncoding.UTF8) or IsValidUtf8(pBytes) then Exit(Enc.GetString(pBytes, Bom, Length(pBytes) - Bom));
  { a stray byte behind a UTF-8 mark: TEncoding.UTF8 raises, this one reads it as U+FFFD }
  var Lenient: TEncoding:= TMBCSEncoding.Create(CP_UTF8, 0, 0);
  try
    Result:= Lenient.GetString(pBytes, Bom, Length(pBytes) - Bom);
  finally
    Lenient.Free;
  end;
end;

class function TUnfitText.Reason(const pText: string; pEncoding: TEncoding): string;
begin
  if pEncoding.GetString(pEncoding.GetBytes(pText)) = pText then Exit('');
  var Line: Integer:= 1;
  var I: Integer:= 1;
  while I <= Length(pText) do
  begin
    if pText[I] = #10 then Inc(Line);
    var Count: Integer:= if pText[I].IsHighSurrogate and (I < Length(pText)) and pText[I + 1].IsLowSurrogate then 2 else 1;
    var Part: string:= Copy(pText, I, Count);
    if pEncoding.GetString(pEncoding.GetBytes(Part)) <> Part then
      Exit(Format('the new text holds the character U+%.4x (line %d), which the encoding of the file (code page %d) does not have; ' +
        'write it another way, or change the file to UTF-8 in its editor first', [if Count > 1 then Char.ConvertToUtf32(pText, I - 1) else Ord(pText[I]), Line, pEncoding.CodePage]));
    Inc(I, Count);
  end;
  Result:= 'the new text cannot be written in the encoding of the file';
end;

class function TSourceFile.WasUnreadable(const pPath: string): Boolean;
begin
  Result:= False;
  GLock.Enter;
  try
    for var Known: string in GUnreadable do
      if SameText(Known, pPath) then Exit(True);
  finally
    GLock.Leave;
  end;
end;

class function TSourceFile.Report(const pPath, pReason: string): Boolean;
begin
  Result:= Assigned(OnUnreadableSource);
  if not Result then Exit;
  GLock.Enter; { the hook writes one stderr line and one row: one thread at a time }
  try
    if not WasUnreadable(pPath) then GUnreadable:= GUnreadable + [pPath];
    OnUnreadableSource(pPath, pReason);
  finally
    GLock.Leave;
  end;
end;

class procedure TSourceFile.ForgetUnreadable;
begin
  GLock.Enter;
  try
    GUnreadable:= nil;
    GWaits:= 0;
  finally
    GLock.Leave;
  end;
end;

function FingerprintLines(const APath: string): TArray<string>;
begin
  try
    Result:= TSourceFile.ReadAllLines(APath, TEncoding.UTF8);
  except
    on EEncodingError do Result:= ReadSourceFileLines(APath);
  end;
end;

function TryReadSourceBytes(const APath: string; out ABytes: TBytes): Boolean;
begin
  ABytes:= nil;
  try
    ABytes:= TSourceFile.ReadAllBytes(APath);
    Result:= True;
  except
    on E: EInOutError do
    begin
      if not (SkipUnreadableSource and Assigned(OnUnreadableSource)) then raise;
      if E is not ESourceUnreadable then TSourceFile.Report(APath, E.Message); { it vanished since the caller saw it }
      Result:= False;
    end;
  end;
end;

function CanReadSource(const APath: string): Boolean;
begin
  Result:= True;
  if not (SkipUnreadableSource and Assigned(OnUnreadableSource)) then Exit;
  if TSourceFile.WasUnreadable(APath) then Exit(False);
  var Left: Integer:= RETRY_TRIES;
  while True do
  begin
    try
      TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite).Free;
      Exit;
    except
      on E: EStreamError do
      begin
        Dec(Left);
        if (Left > 0) and FileExists(APath) and WaitForRetry then Continue;
        TSourceFile.Report(APath, 'cannot read it: ' + SystemReason(E.Message));
        Exit(False);
      end;
    end;
  end;
end;

initialization
  GLock := TCriticalSection.Create;
  GPages:= TObjectDictionary<Integer, TEncoding>.Create([doOwnsValues]);

finalization
  FreeAndNil(GPages);
  FreeAndNil(GLock);

end.
