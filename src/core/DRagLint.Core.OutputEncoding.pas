unit DRagLint.Core.OutputEncoding;

{ The engine's stdout / stderr encoding (owner ruling 2026-10-26,
  docs\INBOX-engine-output-ansi-and-nonansi-input-lossy.md).

  Before this unit, Output and ErrOutput used the RTL default: the ANSI code
  page for a file or a pipe. A character outside it became `?`, and one inside
  it (e9 for U+00E9 on cp1252) reached a UTF-8 reader -- the LSP, which reads
  `lint --json` as UTF-8 -- as an invalid byte.

  Now both Text files are switched to CP_UTF8 at start-up, so the RTL hands
  this unit's write routine the exact UTF-8 of everything written, and the
  routine re-encodes the bytes for the selected mode:

    ascii (default)  7-bit ASCII; every non-ASCII UTF-16 code unit becomes
                     \uXXXX, lower-case hex (a non-BMP character is its
                     surrogate pair). Inside --json that IS the JSON escape, so
                     a JSON reader recovers the exact text. ASCII text passes
                     through byte for byte, so every existing reader of an
                     all-ASCII run sees the bytes it always saw.
    utf8             UTF-8, no BOM (the RTL's own write routine, untouched).
    utf16            UTF-16LE, no BOM.

  Writers that go to the std handles directly (WriteFile on GetStdHandle) are
  not Text files and do not pass through here; they call EncodeForOutput. }

interface

uses
  System.SysUtils,
  System.IOUtils
  ;

type
  /// <summary>The byte encoding the engine writes to stdout and stderr.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.OutputEncoding.pas), [drag-lint]DRagLint.CLI.LoadConfigDefaults (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.ParseArgs (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.OutputEncoding.CurrentOutputEncoding (DRagLint.Core.OutputEncoding.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.OutputEncoding.InstallOutputEncoding (DRagLint.Core.OutputEncoding.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.OutputEncoding.OutputEncodingName (DRagLint.Core.OutputEncoding.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.OutputEncoding.OutputEncodingOnCommandLine (DRagLint.Core.OutputEncoding.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.OutputEncoding.TryParseOutputEncoding (DRagLint.Core.OutputEncoding.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOutputEncoding = (oeAscii, oeUtf8, oeUtf16);

  /// <summary>Receives one piece of a document; pieces arrive in document order.</summary>
  /// <param name="pPiece">The next characters; any length, '' allowed.</param>
  TTextEmit = reference to procedure(const pPiece: string);

  /// <summary>Produces a whole document piece by piece, so it is never one string.</summary>
  /// <param name="pEmit">Called once per piece.</param>
  /// <remarks>
  /// Must be repeatable: a writer may run it twice (count, then write) and both runs must emit the same
  /// text.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.JsonRowsSource (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.WithLineEnd (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.WriteStdoutDocument/1 (DRagLint.CLI.Common.pas), DRagLint.CLI.Convert.DoConvertScaffold (DRagLint.CLI.Convert.pas) (+15 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTextSource = reference to procedure(const pEmit: TTextEmit);

const
  /// <summary>The command-line switch that selects the output encoding.</summary>
  OUTPUT_ENCODING_SWITCH = '--output-encoding';
  /// <summary>The .drag-lint.json defaults-file key that selects it.</summary>
  OUTPUT_ENCODING_CONFIG_KEY = 'outputEncoding';
  /// <summary>The accepted values, as the help text and the errors spell them.</summary>
  OUTPUT_ENCODING_VALUES = 'ascii|utf8|utf16';
  /// <summary>The most characters a document writer converts and writes at once.</summary>
  TEXT_BLOCK_CHARS = 1 shl 20;
  /// <summary>Test hook: an environment variable with the longest piece (in characters) a document source may emit.
  /// A test sets it low to stand in for the string limit of the RTL, so "this verb builds its whole answer as one
  /// string" shows without gigabytes. Not set, or not a positive number = no check.</summary>
  TEXT_PIECE_LIMIT_ENV = 'DRAGLINT_TEST_MAX_PIECE_CHARS';

/// <summary>Runs pSource and hands its text to pSink in blocks of at most pBlockChars characters.</summary>
/// <param name="pSource">The document; run once.</param>
/// <param name="pSink">Receives the blocks in order, never an empty one.</param>
/// <param name="pBlockChars">Block size, at least 2.</param>
/// <exception cref="EInvalidOpException">A piece is longer than TEXT_PIECE_LIMIT_ENV allows (tests only).</exception>
/// <remarks>
/// Why blocks: the RTL's string helpers count in 32 bits -- concatenation overflows past 2^30 characters,
/// TStringBuilder past 2^31; a document has no such limit. A surrogate pair is never split between two blocks, so each block converts to
/// UTF-8 on its own. Pinned by DLTester area v169sqlcrash.
/// </remarks>
procedure EmitInBlocks(const pSource: TTextSource; const pSink: TTextEmit; pBlockChars: Integer = TEXT_BLOCK_CHARS);

/// <summary>Parses an --output-encoding value.</summary>
/// <param name="pText">ascii, utf8 or utf16; case-insensitive, `utf-8` and
/// `utf-16` accepted as spellings of the same two.</param>
/// <param name="pEncoding">The parsed mode; oeAscii when the text is not one of
/// them.</param>
/// <returns>True when pText names a mode.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LoadConfigDefaults (DRagLint.CLI.pas), DRagLint.CLI.ParseArgs (DRagLint.CLI.pas), DRagLint.Core.OutputEncoding.OutputEncodingOnCommandLine (DRagLint.Core.OutputEncoding.pas)</para>
/// <para>Calls: System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: pEncoding (out)</para>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TryParseOutputEncoding(const pText: string; out pEncoding: TOutputEncoding): Boolean;

/// <summary>The canonical name of a mode (ascii, utf8, utf16).</summary>
/// <param name="pEncoding">The mode.</param>
/// <returns>The name --output-encoding accepts for it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas)</para>
/// <para>Returns: 'utf8'; 'utf16'; 'ascii'</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OutputEncodingName(pEncoding: TOutputEncoding): string;

/// <summary>pText as the bytes the current output mode writes.</summary>
/// <param name="pText">The text to write.</param>
/// <returns>Escaped ASCII, UTF-8 or UTF-16LE bytes; never a BOM.</returns>
/// <remarks>
/// For writers that bypass Output / ErrOutput and write the std
/// handles directly. Thread-safe: it only reads the current mode.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.ControlChannel.StderrLine (DRagLint.Core.ControlChannel.pas), DRagLint.Core.OutputEncoding.ReencodingTextOut (DRagLint.Core.OutputEncoding.pas), DRagLint.Core.OutputEncoding.WriteOutputFile/2 (DRagLint.Core.OutputEncoding.pas)</para>
/// <para>Calls: DRagLint.Core.OutputEncoding.CountLost, DRagLint.Core.OutputEncoding.EscapeNonAscii, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUnicode, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: TEncoding.UTF8.GetBytes(pText); TEncoding.Unicode.GetBytes(pText); TEncoding.ASCII.GetBytes(EscapeNonAscii(pText))</para>
/// <seealso cref="DRagLint.Core.OutputEncoding.CountLost"/>
/// <seealso cref="DRagLint.Core.OutputEncoding.EscapeNonAscii"/>
/// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUnicode"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EncodeForOutput(const pText: string): TBytes;

/// <summary>Selects the encoding of Output and ErrOutput from now on.</summary>
/// <param name="pEncoding">The mode to use.</param>
/// <remarks>
/// Flushes both files first, so bytes already buffered are written in
/// the mode they were written under. Call from the main thread, before any
/// worker thread writes to Output or ErrOutput. Idempotent.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LoadConfigDefaults (DRagLint.CLI.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Core.OutputEncoding.EnsureOpen, DRagLint.Core.OutputEncoding.InstallOn, Flush, TTextRec</para>
/// <seealso cref="DRagLint.Core.OutputEncoding.EnsureOpen"/>
/// <seealso cref="DRagLint.Core.OutputEncoding.InstallOn"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InstallOutputEncoding(pEncoding: TOutputEncoding);

type
  /// <summary>Raised by a write to stdout when nobody reads the pipe any more.</summary>
  /// <remarks>No Exception on purpose: a verb that turns every Exception into an error of its own lets this one through, and the command ends.</remarks>
  TClosedPipe = class
  end;

  /// <summary>What a write to a closed stdout pipe does.</summary>
  /// <remarks>cpaError: the I/O error of the RTL, the start value; for lsp and serve, whose stdout is the connection. cpaStop: TClosedPipe in the main
  /// thread, the I/O error in another. cpaDrop: nothing.</remarks>
  TClosedPipeAction = (cpaError, cpaStop, cpaDrop);

/// <summary>Sets what a write to a closed stdout pipe does from now on.</summary>
/// <param name="pAction">The action.</param>
procedure SetClosedPipeAction(pAction: TClosedPipeAction);

/// <summary>Whether a Windows error code says that nobody reads the pipe any more.</summary>
/// <param name="pCode">The code.</param>
/// <returns>True for ERROR_BROKEN_PIPE and ERROR_NO_DATA.</returns>
function IsClosedPipeError(pCode: Integer): Boolean;

/// <summary>The mode InstallOutputEncoding last selected (oeAscii before any
/// call).</summary>
/// <returns>The current mode.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas)</para>
/// <para>Returns: GEncoding</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CurrentOutputEncoding: TOutputEncoding;

/// <summary>Reads --output-encoding from the raw command line (ParamStr), for
/// the decisions made before ParseArgs runs.</summary>
/// <param name="pEncoding">The mode named on the command line, when found and
/// valid.</param>
/// <param name="pValue">The text after the switch ('' when it is the last
/// argument).</param>
/// <returns>True when the switch is present (valid or not).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Core.OutputEncoding.TryParseOutputEncoding, ParamCount, ParamStr, System.SysUtils.SameText/2</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: pEncoding (out), pValue (out)</para>
/// <seealso cref="DRagLint.Core.OutputEncoding.TryParseOutputEncoding"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OutputEncodingOnCommandLine(out pEncoding: TOutputEncoding; out pValue: string): Boolean;

/// <summary>Writes a file a verb produces (--output, a report) in the current
/// output mode, so the file obeys --output-encoding exactly as stdout does.</summary>
/// <param name="pPath">Target file; created or truncated.</param>
/// <param name="pText">The text to write.</param>
/// <remarks>
/// ascii: non-ASCII becomes \uXXXX and is counted as lost output; utf8:
/// UTF-8 without BOM; utf16: UTF-16LE without BOM. When the text is a JSON object
/// and characters were lost so far in this run, a "lossy_output":N member is added
/// as its first member.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoButterfly (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoReverseCallTree.EmitRendering (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.Export.DoExportEnums (DRagLint.CLI.Export.pas), DRagLint.CLI.Export.DoExportObsidian (DRagLint.CLI.Export.pas), DRagLint.CLI.Graph.WriteGraphify (DRagLint.CLI.Graph.pas) (+16 more)</para>
/// <para>Calls: DRagLint.Core.OutputEncoding.WriteOutputFile/2, pEmit</para>
/// <para>Overload 1 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Core.OutputEncoding.WriteOutputFile"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure WriteOutputFile(const pPath, pText: string); overload;

/// <summary>WriteOutputFile for a document of any size: same bytes, written block by block.</summary>
/// <param name="pPath">Target file; created or truncated.</param>
/// <param name="pSource">The document. In ascii mode it runs twice (the lost characters are counted first).</param>
/// <exception cref="EInOutError">The file cannot be created.</exception>
/// <remarks>
/// When the source or a write fails, the partial file is deleted and the exception is re-raised: a
/// truncated file is never left behind to pass as a complete answer.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Convert.DoConvertScaffold (DRagLint.CLI.Convert.pas), DRagLint.CLI.Graph.DoGraph (DRagLint.CLI.Graph.pas), DRagLint.CLI.LintRun.EmitFindingsPieces (DRagLint.CLI.LintRun.pas), DRagLint.CLI.Sql.DoSql (DRagLint.CLI.Sql.pas), DRagLint.Core.OutputEncoding.WriteOutputFile/2 (DRagLint.Core.OutputEncoding.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.DirWalk.CreateFolderOf, DRagLint.Core.OutputEncoding.EmitInBlocks, DRagLint.Core.OutputEncoding.EncodeForOutput, DRagLint.Core.OutputEncoding.LossyMember, System.Classes.TStream.WriteBuffer/2, System.SysUtils.DeleteFile</para>
/// <para>Overload 2 of 2</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Touches: file system</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Core.DirWalk.CreateFolderOf"/>
/// <seealso cref="DRagLint.Core.OutputEncoding.EmitInBlocks"/>
/// <seealso cref="DRagLint.Core.OutputEncoding.EncodeForOutput"/>
/// <seealso cref="DRagLint.Core.OutputEncoding.LossyMember"/>
/// <seealso cref="System.Classes.TStream.WriteBuffer"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure WriteOutputFile(const pPath: string; const pSource: TTextSource); overload;

/// <summary>WriteOutputFile for a STABLE path that concurrent runs may share (the default lint-all report
/// in %TEMP%\drag-lint\reports\&lt;db&gt;\): the text is written to a file unique to this run (process id + tick),
/// then moved over pPath, so two runs never open the same file and a reader never sees a half-written one.</summary>
/// <param name="pPath">Stable target file; replaced when it exists. Its folder is created when missing.</param>
/// <param name="pText">The document.</param>
/// <exception cref="EInOutError">The file cannot be written or moved into place.</exception>
/// <remarks>
/// The move is retried briefly (a reader or a peer replacing the same file holds it for an instant);
/// this run's temp file is always removed, a peer's is never touched.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Core.DirWalk.CreateFolderIfMissing, DRagLint.Core.OutputEncoding.WriteOutputFile/2, GetCurrentProcessId, GetLastError, GetTickCount64, MoveFileEx, PChar, Sleep, System.SysUtils.DeleteFile, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExtractFilePath, System.SysUtils.Format/2</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.DirWalk.CreateFolderIfMissing"/>
/// <seealso cref="DRagLint.Core.OutputEncoding.WriteOutputFile"/>
/// <seealso cref="System.SysUtils.DeleteFile"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure WriteSharedOutputFile(const pPath, pText: string);

/// <summary>Writes a generated Pascal or form file: 7-bit ASCII (no BOM) while the text fits. With a character above 127 the
/// file is UTF-8 with a byte order mark, the form every Delphi since 2005 reads the same on every machine; one line on stderr
/// then names the file, how many lines are affected and the first of them (2.10; such a character became a '?' before).</summary>
/// <param name="pPath">Target file; replaced when it exists. Its folder is created when missing.</param>
/// <param name="pText">The text of the file.</param>
/// <exception cref="EInOutError">The file cannot be written.</exception>
procedure WriteGeneratedSource(const pPath, pText: string);

/// <summary>The bytes of a generated script or plan file (SQL, JSON, report): UTF-8 without a byte order mark, which isql does not
/// read. A text in 7-bit ASCII gives the same bytes as ASCII.</summary>
/// <param name="pText">The text of the file.</param>
/// <returns>The bytes.</returns>
function ScriptBytes(const pText: string): TBytes;

/// <summary>The comment a generated SQL script begins with when it is not 7-bit ASCII: how isql reads it.</summary>
/// <param name="pText">The text of the script.</param>
/// <returns>One comment line with its line end; '' for a 7-bit ASCII text.</returns>
function ScriptCharsetLine(const pText: string): string;

/// <summary>The text of a script or plan file, the other way of ScriptBytes.</summary>
/// <param name="pBytes">The bytes; a byte order mark an editor has added does not count.</param>
/// <returns>The text; a byte sequence that is no UTF-8 gives U+FFFD, so the text differs from the one that was written.</returns>
function TextOfScript(const pBytes: TBytes): string;

/// <summary>True when a text has a character above 127.</summary>
/// <param name="pText">The text.</param>
/// <returns>False for 7-bit ASCII.</returns>
function HasWideCharacter(const pText: string): Boolean;

implementation

uses
  DRagLint.Core.DirWalk,
  Winapi.Windows,
  System.Classes,
  System.SyncObjs
  ;

const
  ASCII_LIMIT       = $80;
  ESCAPE_PREFIX     = '\u';     { + 4 lower-case hex digits }
  MAX_UTF8_SEQ      = 4;
  UTF8_CONT_MASK    = $C0;   { 10xxxxxx: a continuation byte }
  UTF8_CONT_BITS    = $80;
  { the smallest lead byte of a 2-, 3- and 4-byte sequence }
  UTF8_LEAD_MIN: array[2..MAX_UTF8_SEQ] of Byte = ($C0, $E0, $F0);

var
  GEncoding: TOutputEncoding = oeAscii;
  GInstalled: Boolean = False;
  GLossy: Integer = 0;
  { An incomplete UTF-8 sequence left at the end of one buffer flush, kept for
    the next: the RTL flushes a full buffer wherever it happens to end. Index 0
    is Output, 1 is ErrOutput. }
  GCarry: array[0..1] of array[0..MAX_UTF8_SEQ - 1] of Byte;
  GCarryLen: array[0..1] of Integer;

function TryParseOutputEncoding(const pText: string; out pEncoding: TOutputEncoding): Boolean;
var
  T: string;
begin
  T:= LowerCase(Trim(pText));
  Result:= True;
  if T = 'ascii' then pEncoding:= oeAscii
  else if (T = 'utf8') or (T = 'utf-8') then pEncoding:= oeUtf8
  else if (T = 'utf16') or (T = 'utf-16') then pEncoding:= oeUtf16
  else
  begin
    pEncoding:= oeAscii;
    Result:= False;
  end;
end;

function OutputEncodingName(pEncoding: TOutputEncoding): string;
begin
  case pEncoding of
    oeUtf8 : Result:= 'utf8';
    oeUtf16: Result:= 'utf16';
  else
    Result:= 'ascii';
  end;
end;

/// <summary>Escapes every non-ASCII UTF-16 code unit of pText as \uXXXX
/// (lower-case hex); ASCII is returned unchanged.</summary>
/// <param name="pText">Any text.</param>
/// <returns>Pure 7-bit ASCII text; equal to pText when pText is ASCII.</returns>
/// <exception cref="ERangeError"><!-- drag-lint:auto exc -->via System.SysUtils.TStringBuilder.Create</exception>
/// <remarks>
/// Deterministic. Exactly reversible inside JSON (a literal backslash
/// there is already `\\`); in plain text it is reversible unless the original
/// itself held a backslash, `u` and four hex digits.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.OutputEncoding.EncodeForOutput (DRagLint.Core.OutputEncoding.pas)</para>
/// <para>Calls: System.SysUtils.IntToHex/2, System.SysUtils.LowerCase/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/1, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <seealso cref="System.SysUtils.IntToHex"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EscapeNonAscii(const pText: string): string;
const
  ESCAPE_HEX_DIGITS = 4;
var
  SB: TStringBuilder;
  C: Char;
begin
  SB:= TStringBuilder.Create(Length(pText));
  try
    for C in pText do
      if Ord(C) < ASCII_LIMIT then SB.Append(C)
      else SB.Append(ESCAPE_PREFIX).Append(LowerCase(IntToHex(Ord(C), ESCAPE_HEX_DIGITS)));
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure CountLost(const pText: string);
var
  C: Char;
begin
  for C in pText do
    if Ord(C) >= ASCII_LIMIT then TInterlocked.Increment(GLossy);
end;

function EncodeForOutput(const pText: string): TBytes;
begin
  case GEncoding of
    oeUtf8 : Result:= TEncoding.UTF8.GetBytes(pText);
    oeUtf16: Result:= TEncoding.Unicode.GetBytes(pText);
  else
  begin
    Result:= TEncoding.ASCII.GetBytes(EscapeNonAscii(pText));
    CountLost(pText);
  end;
  end;
end;

{ How many bytes at the END of pSrc[0..pLen-1] are an INCOMPLETE UTF-8
  sequence (0..3): the RTL flushes a full buffer wherever it happens to end. }
function IncompleteTail(const pSrc: TBytes; pLen: Integer): Integer;
var
  I, K, Need: Integer;
begin
  Result:= 0;
  I:= pLen - 1;
  while (I >= 0) and (pLen - I <= MAX_UTF8_SEQ) do
  begin
    if (pSrc[I] and UTF8_CONT_MASK) <> UTF8_CONT_BITS then
    begin
      { a lead byte (or ASCII): how long a sequence does it start? }
      Need:= 1;
      for K:= Low(UTF8_LEAD_MIN) to High(UTF8_LEAD_MIN) do
        if pSrc[I] >= UTF8_LEAD_MIN[K] then Need:= K;
      if pLen - I < Need then Result:= pLen - I;
      Exit;
    end;
    Dec(I);
  end;
end;

function IsAsciiOnly(pSrc: PByte; pLen: Cardinal): Boolean;
var
  I: Cardinal;
begin
  Result:= True;
  if pLen = 0 then Exit;
  for I:= 0 to pLen - 1 do
    if pSrc[I] >= ASCII_LIMIT then Exit(False);
end;

var
  GClosedPipeAction: TClosedPipeAction = cpaError;

procedure SetClosedPipeAction(pAction: TClosedPipeAction);
begin
  GClosedPipeAction:= pAction;
end;

function IsClosedPipeError(pCode: Integer): Boolean;
begin
  Result:= (pCode = ERROR_BROKEN_PIPE) or (pCode = ERROR_NO_DATA);
end;

function WriteAllRaw(pHandle: THandle; pSrc: PByte; pLen: Cardinal): Integer;
var
  Done, Written: DWORD;
begin
  Result:= 0;
  Done:= 0;
  while Done < pLen do
  begin
    if not WriteFile(pHandle, pSrc[Done], pLen - Done, Written, nil) then Exit(GetLastError);
    if Written = 0 then Exit(ERROR_WRITE_FAULT);
    Inc(Done, Written);
  end;
end;

var
  { The RTL's own write routine for a std stream, captured on first install;
    the utf8 mode restores it. }
  TextOutOriginal: Pointer = nil;

{ The InOutFunc of Output / ErrOutput in the ascii and utf16 modes: the RTL
  filled t.BufPtr with UTF-8 (CodePage = CP_UTF8); decode the complete
  sequences, re-encode them with EncodeForOutput and keep an incomplete tail
  for the next flush. A malformed byte decodes to U+FFFD. }
function ReencodingTextOut(var t: TTextRec): Integer;
var
  Slot, Total, Keep: Integer;
  Src, Dst: TBytes;
begin
  Result:= 0;
  Slot:= if @t = @ErrOutput then 1 else 0;
  Total:= GCarryLen[Slot] + Integer(t.BufPos);
  if Total = 0 then Exit;
  { The common case -- ascii mode, nothing carried, an all-ASCII buffer -- is
    written as it stands, exactly as the RTL's own routine would. }
  if (GEncoding = oeAscii) and (GCarryLen[Slot] = 0) and IsAsciiOnly(PByte(t.BufPtr), t.BufPos) then
  begin
    Result:= WriteAllRaw(t.Handle, PByte(t.BufPtr), t.BufPos);
    t.BufPos:= 0;
    Exit;
  end;
  SetLength(Src, Total);
  if GCarryLen[Slot] > 0 then Move(GCarry[Slot][0], Src[0], GCarryLen[Slot]);
  if t.BufPos > 0 then Move(t.BufPtr^, Src[GCarryLen[Slot]], t.BufPos);
  t.BufPos:= 0;
  Keep:= IncompleteTail(Src, Total);
  GCarryLen[Slot]:= Keep;
  if Keep > 0 then Move(Src[Total - Keep], GCarry[Slot][0], Keep);
  if Total = Keep then Exit;
  Dst:= EncodeForOutput(TEncoding.UTF8.GetString(Src, 0, Total - Keep));
  if Length(Dst) > 0 then Result:= WriteAllRaw(t.Handle, @Dst[0], Length(Dst));
end;

{ The InOutFunc of stdout: what the mode needs, and a write to a pipe nobody reads ends the command. Main thread only: a pool thread hands on nothing but an
  Exception, and gets the I/O error. }
function StdTextOut(var t: TTextRec): Integer;
type
  TTextOut = function(var pText: TTextRec): Integer;
begin
  Result:= if GEncoding = oeUtf8 then TTextOut(TextOutOriginal)(t) else ReencodingTextOut(t);
  if not IsClosedPipeError(Result) then Exit;
  t.BufPos:= 0;
  if GClosedPipeAction = cpaDrop then Result:= 0
  else if (GClosedPipeAction = cpaStop) and (GetCurrentThreadId = MainThreadID) then raise TClosedPipe.Create;
end;

{ Opens a std Text file the way the RTL's first write would, so the InOutFunc
  set below is not overwritten by that lazy open later. }
procedure EnsureOpen(var pText: Text);
begin
  if TTextRec(pText).Mode <> fmOutput then
  begin
    TTextRec(pText).Flags:= tfCRLF * Byte(DefaultTextLineBreakStyle);
    Rewrite(pText);
  end;
end;

const
  { One std-stream buffer: a Writeln up to this many bytes reaches the handle in ONE
    write. With the RTL's 128-byte TTextRec buffer a longer line went out in pieces,
    and `index --all --jobs N` children -- which share the parent's stdout -- tore each
    other's lines mid-line (1.39.0 battery: run_index_file_failure_exit A2 found a stage
    line spliced into a section summary). Paired with the per-statement flush in InstallOn. }
  STD_TEXT_BUF_BYTES = 16384;

var
  GStdBuf: array[0..1, 0..STD_TEXT_BUF_BYTES - 1] of Byte;

procedure InstallOn(var pText: Text);
begin
  EnsureOpen(pText);
  Flush(pText);
  { Only a std stream: a Text redirected to a file (AssignFile(Output, 'NUL'))
    keeps its own routine. }
  if TTextRec(pText).Name[0] <> #0 then Exit;
  { Flushed just above, so the buffer is empty and may be swapped. }
  SetTextBuf(pText, GStdBuf[if @pText = @ErrOutput then 1 else 0], STD_TEXT_BUF_BYTES);
  SetTextCodePage(pText, CP_UTF8);
  if @pText = @Output then TTextRec(pText).InOutFunc:= @StdTextOut
  else if GEncoding = oeUtf8 then TTextRec(pText).InOutFunc:= TextOutOriginal
  else TTextRec(pText).InOutFunc:= @ReencodingTextOut;
  { Flush at the end of every Write / Writeln statement, as the RTL does only for a
    CONSOLE (FlushFunc is a no-op for a pipe or file): with the larger buffer above a
    line would otherwise sit unwritten until 16 KB had gathered. }
  TTextRec(pText).FlushFunc:= TTextRec(pText).InOutFunc;
end;

procedure InstallOutputEncoding(pEncoding: TOutputEncoding);
begin
  if GInstalled then
  begin
    Flush(Output);
    Flush(ErrOutput);
  end
  else
  begin
    EnsureOpen(Output);
    EnsureOpen(ErrOutput);
    TextOutOriginal:= TTextRec(Output).InOutFunc;
  end;
  GEncoding:= pEncoding;
  GInstalled:= True;
  InstallOn(Output);
  InstallOn(ErrOutput);
end;

function CurrentOutputEncoding: TOutputEncoding;
begin
  Result:= GEncoding;
end;

function OutputEncodingOnCommandLine(out pEncoding: TOutputEncoding; out pValue: string): Boolean;
var
  I: Integer;
begin
  pEncoding:= oeAscii;
  pValue:= '';
  Result:= False;
  for I:= 1 to ParamCount do
    if SameText(ParamStr(I), OUTPUT_ENCODING_SWITCH) then
    begin
      Result:= True;
      if I < ParamCount then pValue:= ParamStr(I + 1);
      TryParseOutputEncoding(pValue, pEncoding);
    end;
end;


/// <summary>How many non-ASCII characters this run wrote as \uXXXX escapes
/// (ascii mode only).</summary>
/// <returns>The count; 0 when nothing was lost or the mode is not ascii.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.OutputEncoding.WarnLossyOnce (DRagLint.Core.OutputEncoding.pas)</para>
/// <para>Returns: if GEncoding = oeAscii then GLossy</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LossyOutputCount: Integer;
begin
  Result:= if GEncoding = oeAscii then GLossy else 0;
end;

/// <summary>The one-line warning text for pCount lost characters.</summary>
/// <param name="pCount">Characters escaped in this run, greater than 0.</param>
/// <returns>Pure ASCII text naming the count, the --output-encoding switch and
/// the outputEncoding key of .drag-lint.json.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.OutputEncoding.WarnLossyOnce (DRagLint.Core.OutputEncoding.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LossyOutputWarning(pCount: Integer): string;
begin
  Result:= Format('drag-lint: warning: %d non-ASCII character(s) were written as \uXXXX escapes ' +
    '(output encoding ascii). To write them as-is: add --output-encoding utf8 (or utf16) to the ' +
    'command line, or set "outputEncoding": "utf8" in drag-lint.json / .drag-lint.json.', [pCount]);
end;

const
  HIGH_SURROGATE_FIRST = #$D800;
  HIGH_SURROGATE_LAST  = #$DBFF;

type
  { Collects pieces into one block and hands every full block to the sink. }
  TTextBlocks = class
  strict private
    FSink: TTextEmit;
    FBlock: TCharArray;
    FUsed: Integer;
    FMaxPiece: Integer;
    procedure Flush(pLast: Boolean);
  public
    constructor Create(const pSink: TTextEmit; pBlockChars: Integer);
    procedure Add(const pPiece: string);
    procedure Finish;
  end;

constructor TTextBlocks.Create(const pSink: TTextEmit; pBlockChars: Integer);
begin
  inherited Create;
  { no Assert: the compiler would put the path of this file into the program }
  if pBlockChars <= 1 then raise EAssertionFailed.Create('a block must hold a surrogate pair');
  FSink:= pSink;
  SetLength(FBlock, pBlockChars);
  FMaxPiece:= StrToIntDef(System.SysUtils.GetEnvironmentVariable(TEXT_PIECE_LIMIT_ENV), 0);
end;

procedure TTextBlocks.Flush(pLast: Boolean);
var
  Text: string;
  Kept: Char;
  Holds: Boolean;
begin
  if FUsed = 0 then Exit;
  Kept:= FBlock[FUsed - 1];
  Holds:= not pLast and (Kept >= HIGH_SURROGATE_FIRST) and (Kept <= HIGH_SURROGATE_LAST);
  if Holds then Dec(FUsed);
  SetString(Text, PChar(@FBlock[0]), FUsed);
  FUsed:= 0;
  if Holds then
  begin
    FBlock[0]:= Kept;
    FUsed:= 1;
  end;
  FSink(Text);
end;

procedure TTextBlocks.Add(const pPiece: string);
var
  Done, Part: Integer;
begin
  if (FMaxPiece > 0) and (Length(pPiece) > FMaxPiece) then
    raise EInvalidOpException.CreateFmt('a document piece of %d characters is over the limit of %d', [Length(pPiece), FMaxPiece]);
  Done:= 0;
  while Done < Length(pPiece) do
  begin
    Part:= Length(pPiece) - Done;
    if Part > Length(FBlock) - FUsed then Part:= Length(FBlock) - FUsed;
    Move(pPiece[Done + 1], FBlock[FUsed], Part * SizeOf(Char));
    Inc(Done, Part);
    Inc(FUsed, Part);
    if FUsed = Length(FBlock) then Flush({pLast=}False);
  end;
end;

procedure TTextBlocks.Finish;
begin
  Flush({pLast=}True);
end;

procedure EmitInBlocks(const pSource: TTextSource; const pSink: TTextEmit; pBlockChars: Integer);
var
  Blocks: TTextBlocks;
begin
  Blocks:= TTextBlocks.Create(pSink, pBlockChars);
  try
    pSource(procedure(const pPiece: string)
      begin
        Blocks.Add(pPiece);
      end);
    Blocks.Finish;
  finally
    Blocks.Free;
  end;
end;

procedure WriteOutputFile(const pPath, pText: string);
var
  Text: string;
begin
  Text:= pText;
  WriteOutputFile(pPath, procedure(const pEmit: TTextEmit)
    begin
      pEmit(Text);
    end);
end;

{ The first member a JSON object report gets when characters were lost: how many. '' when nothing was lost or the
  document is not a non-empty JSON object. Ascii mode only. }
function LossyMember(const pSource: TTextSource): string;
var
  Pending: Integer;
  Head: string;
begin
  Pending:= 0;
  Head:= '';
  EmitInBlocks(pSource, procedure(const pBlock: string)
    begin
      if Head = '' then Head:= Copy(pBlock, 1, 2);
      for var C in pBlock do
        if Ord(C) >= ASCII_LIMIT then Inc(Pending);
    end);
  Result:= if (GLossy + Pending > 0) and (Length(Head) > 1) and (Head[1] = '{') and (Head[2] <> '}')
           then '"lossy_output":' + IntToStr(GLossy + Pending) + ','
           else '';
end;

procedure WriteOutputFile(const pPath: string; const pSource: TTextSource);
var
  Member: string;
  Stream: TFileStream;
begin
  Member:= if GEncoding = oeAscii then LossyMember(pSource) else '';
  CreateFolderOf(pPath);
  Stream:= TFile.Create(pPath);
  try
    try
      EmitInBlocks(pSource, procedure(const pBlock: string)
        var
          Bytes: TBytes;
        begin
          Bytes:= EncodeForOutput(if Member = '' then pBlock else '{' + Member + Copy(pBlock, 2, MaxInt));
          Member:= '';
          Stream.WriteBuffer(Bytes, Length(Bytes));
        end);
    finally
      Stream.Free;
    end;
  except
    System.SysUtils.DeleteFile(pPath); { never leave a truncated document behind }
    raise;
  end;
end;

function HasWideCharacter(const pText: string): Boolean;
begin
  Result:= False;
  for var C: Char in pText do
    if Ord(C) >= ASCII_LIMIT then
      Exit(True);
end;

function ScriptBytes(const pText: string): TBytes;
begin
  Result:= TEncoding.UTF8.GetBytes(pText);
end;

function ScriptCharsetLine(const pText: string): string;
begin
  Result:= if HasWideCharacter(pText) then
    '-- This file is UTF-8 without a byte order mark: run it with isql -ch UTF8.'#13#10
  else
    '';
end;

function TextOfScript(const pBytes: TBytes): string;
var
  Lenient: TEncoding;
begin
  { TEncoding.UTF8 gives '' for the whole text at the first wrong byte }
  Lenient:= TMBCSEncoding.Create(CP_UTF8, 0, 0);
  try
    Result:= Lenient.GetString(pBytes);
  finally
    Lenient.Free;
  end;
  if Result.StartsWith(#$FEFF) then
    Delete(Result, 1, 1);
end;

procedure WriteGeneratedSource(const pPath, pText: string);
var
  First, Count: Integer;
begin
  First:= 0;
  Count:= 0;
  var Lines: TArray<string>:= pText.Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    for var C: Char in Lines[I] do
      if Ord(C) >= ASCII_LIMIT then
      begin
        Inc(Count);
        if First = 0 then First:= I + 1;
        Break;
      end;
  CreateFolderOf(pPath);
  var Mark: TBytes:= nil;
  if Count > 0 then
    Mark:= TEncoding.UTF8.GetPreamble;
  TFile.WriteAllBytes(pPath, Mark + TEncoding.UTF8.GetBytes(pText));
  if Count > 0 then
    Writeln(ErrOutput, Format('note: %s: %d line(s) hold a character above 127, the first is line %d; the file is UTF-8 with a byte order mark',
      [pPath, Count, First]));
end;

procedure WriteSharedOutputFile(const pPath, pText: string);
const
  MOVE_TRIES = 50;
  MOVE_WAIT_MS = 20;
var
  Folder, Temp: string;
  Moved: Boolean;
  Tries: Integer;
begin
  Folder:= ExtractFilePath(pPath);
  if (Folder <> '') and not TDirectory.Exists(Folder) then
  try
    CreateFolderIfMissing(Folder);
  except
    if not TDirectory.Exists(Folder) then raise; { a peer made it first: fine }
  end;
  Temp:= Format('%s.%d.%d.tmp', [pPath, GetCurrentProcessId, GetTickCount64]);
  try
    WriteOutputFile(Temp, pText);
    Moved:= False;
    Tries:= 0;
    while not Moved do
    begin
      Moved:= MoveFileEx(PChar(Temp), PChar(pPath), MOVEFILE_REPLACE_EXISTING);
      Inc(Tries);
      if not Moved then
      begin
        if Tries >= MOVE_TRIES then
          raise EInOutError.CreateFmt('cannot replace %s (error %d)', [pPath, GetLastError]);
        Sleep(MOVE_WAIT_MS);
      end;
    end;
  finally
    System.SysUtils.DeleteFile(Temp); { no-op once moved }
  end;
end;
procedure WarnLossyOnce;
var
  N: Integer;
begin
  N:= LossyOutputCount;
  if N <= 0 then Exit;
  try
    Writeln(ErrOutput, LossyOutputWarning(N));
    Flush(ErrOutput);
  except
    { stderr closed: nothing left to warn on }
  end;
end;

initialization
finalization
  WarnLossyOnce;

end.