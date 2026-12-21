unit DRagLint.Refactor.Preview;

// ---------------------------------------------------------------------------
// refactor-preview/1 -- the ONE preview contract every refactor verb prints for `--preview-json` (2.1 row F01).
//
// Document (one JSON object on stdout):
//   { "schema":    "refactor-preview/1",
//     "verb":      "<verb as typed, e.g. rename>",
//     "target":    "<what the verb acts on: qname, unit, file:line ...>",
//     "refused":   { "code": "<named refusal>", "reason": "<one sentence>" },   -- ONLY when refused
//     "files":     [ { "path": "<absolute path>",
//                      "encoding": "ansi | utf8 | utf8-bom | utf16-bom",
//                      "line_break": "crlf | lf",
//                      "hunks": [ { "old_start": n, "old_lines": n, "new_start": n, "new_lines": n,
//                                   "text": "<unified hunk body: lines prefixed ' ' / '-' / '+', joined by \n>" } ] } ],
//     "apply_cmd": "<the exact command line that applies this preview>" }
//
// Rules (the consumers -- IDE dialog F02, MCP tools F13 -- rely on every one):
//  * The preview is computed from the SAME bytes --apply would write (TTextEditApplier.ApplyInMemory for TTextEdit
//    verbs, the one rewritten file for the VerbShape verbs). Hunks applied to the file's current text, joined with
//    line_break and encoded with encoding, give exactly those bytes.
//  * Refused => "refused" present, "files" = [] (never a partial preview), exit code 2. Not refused => no "refused"
//    key, exit 0. A plan that edits nothing is not refused: files = [].
//  * Lines: a file's text is split at CRLF / LF / CR; a text ending in a line break has one final EMPTY line (so a
//    change of the final line break is visible and exact). Line numbers are 1-based. A hunk with old_lines = 0
//    inserts AFTER old line old_start (0 = at the top); likewise new_start for new_lines = 0 (GNU unified rule).
//  * Context: PREVIEW_CONTEXT_LINES (3) around each change; hunks closer than 2 * context are merged.
//  * The preview writes nothing: no file, no .bak, no scratch, no index row.
// ---------------------------------------------------------------------------

interface

uses
  System.SysUtils,
  DRagLint.Refactor.TextEdit;

const
  /// <summary>The schema id of the preview document.</summary>
  REFACTOR_PREVIEW_SCHEMA = 'refactor-preview/1';
  /// <summary>Unchanged lines shown around each change in a hunk.</summary>
  PREVIEW_CONTEXT_LINES = 3;
  /// <summary>Refusal code: an edit's anchor no longer matches the file on disk (reindex and re-run).</summary>
  PREVIEW_REFUSE_STALE_FILE = 'stale-file';
  /// <summary>Refusal code: the new text holds characters the file's encoding (ansi) cannot store.</summary>
  PREVIEW_REFUSE_ENCODING_MISFIT = 'encoding-misfit';
  /// <summary>Refusal code: the plan's edits overlap (an engine defect); apply would refuse the file whole.</summary>
  PREVIEW_REFUSE_OVERLAP = 'overlapping-edits';
  /// <summary>Refusal code: an edit targets a file that does not exist.</summary>
  PREVIEW_REFUSE_MISSING_FILE = 'missing-file';
  /// <summary>Exit code of a preview that is not refused.</summary>
  PREVIEW_EXIT_OK = 0;
  /// <summary>Exit code of a refused preview (the refactor verbs' refusal code).</summary>
  PREVIEW_EXIT_REFUSED = 2;

type
  /// <summary>One unified-diff hunk of a previewed file.</summary>
  /// <remarks>
  /// Text holds the hunk body: one line per old/new line, prefixed ' ' (context), '-' (removed) or '+' (added),
  /// joined by #10, no trailing #10. OldLines = count of ' ' and '-' lines; NewLines = count of ' ' and '+' lines.
  /// A count of 0 makes its start the line AFTER which the hunk sits (0 = top of file).
  /// </remarks>
  TPreviewHunk = record
    /// <summary>1-based first old line (see remarks for OldLines = 0).</summary>
    OldStart: Integer;
    /// <summary>Old lines the hunk spans.</summary>
    OldLines: Integer;
    /// <summary>1-based first new line (see remarks for NewLines = 0).</summary>
    NewStart: Integer;
    /// <summary>New lines the hunk spans.</summary>
    NewLines: Integer;
    /// <summary>The prefixed hunk body, lines joined by #10.</summary>
    Text: string;
  end;

  /// <summary>One file a refactoring would change.</summary>
  TPreviewFile = record
    /// <summary>The file's path as the plan names it (absolute for every wired verb).</summary>
    Path: string;
    /// <summary>ansi | utf8 | utf8-bom | utf16-bom (TextFileEncodingName); the written bytes keep it.</summary>
    Encoding: string;
    /// <summary>crlf | lf -- the line break the written file uses between all lines.</summary>
    LineBreak: string;
    /// <summary>The changes, top to bottom, never overlapping.</summary>
    Hunks: TArray<TPreviewHunk>;
  end;

  /// <summary>Why a preview (and therefore its apply) is refused.</summary>
  TPreviewRefusal = record
    /// <summary>A named code: one of the PREVIEW_REFUSE_* constants or the verb's own refusal code.</summary>
    Code: string;
    /// <summary>One human sentence.</summary>
    Reason: string;
  end;

  /// <summary>A whole refactor-preview/1 document.</summary>
  /// <remarks>
  /// Invariant: IsRefused implies Files = nil. Build one with Make, add files through the Preview* functions, refuse
  /// with Refuse (which drops any file already added). Value type, no ownership; not thread-safe per instance.
  /// </remarks>
  TRefactorPreview = record
    /// <summary>The verb as typed (rename, safe-delete, extract-method ...).</summary>
    Verb: string;
    /// <summary>What the verb acts on, as the verb names it.</summary>
    Target: string;
    /// <summary>The exact command line that applies this preview (PreviewApplyCmd).</summary>
    ApplyCmd: string;
    /// <summary>True when the refactoring is refused; Refusal then says why.</summary>
    IsRefused: Boolean;
    /// <summary>The refusal; empty unless IsRefused.</summary>
    Refusal: TPreviewRefusal;
    /// <summary>The files that would change; nil when refused or when nothing changes.</summary>
    Files: TArray<TPreviewFile>;
    /// <summary>An empty, not refused preview.</summary>
    /// <param name="pVerb">The verb.</param>
    /// <param name="pTarget">The target.</param>
    /// <param name="pApplyCmd">The apply command line.</param>
    /// <returns>The preview with no files.</returns>
    class function Make(const pVerb, pTarget, pApplyCmd: string): TRefactorPreview; static;
    /// <summary>Marks the preview refused and drops every file (never a partial preview).</summary>
    /// <param name="pCode">The named refusal code.</param>
    /// <param name="pReason">One sentence.</param>
    /// <remarks>A second call keeps the FIRST refusal.</remarks>
    procedure Refuse(const pCode, pReason: string);
    /// <summary>The document as refactor-preview/1 JSON (pretty, 2-space indent).</summary>
    /// <returns>The JSON text.</returns>
    function ToJson: string;
    /// <summary>The process exit code the verb returns with this preview.</summary>
    /// <returns>PREVIEW_EXIT_REFUSED when refused, else PREVIEW_EXIT_OK.</returns>
    function ExitCode: Integer;
  end;

/// <summary>Splits a text into preview lines (the contract's line rule).</summary>
/// <param name="pText">The decoded text.</param>
/// <returns>Lines without breaks; a text ending in a break gets one final empty line; '' gives one empty line.</returns>
/// <remarks>Pure. Breaks are CRLF, LF or a lone CR.</remarks>
function SplitPreviewLines(const pText: string): TArray<string>;

/// <summary>The unified hunks that turn pOld into pNew.</summary>
/// <param name="pOld">The current text.</param>
/// <param name="pNew">The text the apply would write (decoded).</param>
/// <param name="pContext">Context lines around each change.</param>
/// <returns>Hunks top to bottom; nil when the line lists are equal.</returns>
/// <remarks>Pure. Line diff by Myers' O(ND) algorithm over SplitPreviewLines of both texts.</remarks>
function DiffToHunks(const pOld, pNew: string; pContext: Integer = PREVIEW_CONTEXT_LINES): TArray<TPreviewHunk>;

/// <summary>Applies hunks to a text: the inverse of DiffToHunks, used by consumers and the byte-equal check.</summary>
/// <param name="pOld">The current text.</param>
/// <param name="pHunks">Hunks from a preview of that text.</param>
/// <param name="pLineBreak">The file's line_break: 'crlf' or 'lf'.</param>
/// <param name="pNew">Out: the new text, lines joined by pLineBreak.</param>
/// <returns>False when a context or removed line does not match pOld (the preview is stale); pNew is then ''.</returns>
/// <remarks>Pure.</remarks>
function TryApplyPreviewHunks(const pOld: string; const pHunks: TArray<TPreviewHunk>; const pLineBreak: string;
  out pNew: string): Boolean;

/// <summary>The preview of a TTextEdit plan: the edits applied in memory exactly as TTextEditApplier.Apply would.</summary>
/// <param name="pPreview">The document to fill (from TRefactorPreview.Make).</param>
/// <param name="pEdits">The whole plan, every file's edits.</param>
/// <remarks>
/// Reads the target files, writes nothing. Refuses (PREVIEW_REFUSE_*) on: overlapping deletes, any edit the stale-anchor
/// / span guards would skip, a missing target file, an ansi file that cannot hold the new text. Files the plan leaves
/// byte-identical are not listed.
/// </remarks>
procedure PreviewAddEdits(var pPreview: TRefactorPreview; const pEdits: TArray<TTextEdit>);

/// <summary>The preview of one rewritten file (the VerbShape verbs: lazy-init, extract-interface ...).</summary>
/// <param name="pPreview">The document to fill.</param>
/// <param name="pPath">The existing file the apply would rewrite.</param>
/// <param name="pNewBytes">Its full new content, already encoded, exactly as the apply would write it.</param>
/// <remarks>Reads pPath, writes nothing. A missing file refuses with PREVIEW_REFUSE_MISSING_FILE.</remarks>
procedure PreviewAddRewrite(var pPreview: TRefactorPreview; const pPath: string; const pNewBytes: TBytes);

/// <summary>The apply command line of a preview: the given arguments with --preview-json replaced by --apply.</summary>
/// <param name="pExe">The engine path (argv[0]).</param>
/// <param name="pArgs">The arguments as typed (argv[1..]).</param>
/// <returns>One command line; an argument holding a space or quote is double-quoted (inner quotes doubled as \").</returns>
/// <remarks>Pure. --plan / --dry-run are dropped; --apply is not added twice.</remarks>
function PreviewApplyCmd(const pExe: string; const pArgs: TArray<string>): string;

/// <summary>PreviewApplyCmd over this process's own command line.</summary>
/// <returns>The apply command line.</returns>
function PreviewApplyCmdOfProcess: string;

/// <summary>Prints the preview JSON to stdout.</summary>
/// <param name="pPreview">The finished document.</param>
/// <returns>pPreview.ExitCode.</returns>
/// <remarks>Not thread-safe (stdout).</remarks>
function EmitPreview(const pPreview: TRefactorPreview): Integer;

implementation

{ CONTRACT COMMIT: bodies follow in the implementation commit. }

class function TRefactorPreview.Make(const pVerb, pTarget, pApplyCmd: string): TRefactorPreview;
begin
  Result:= Default(TRefactorPreview);
  Result.Verb    := pVerb;
  Result.Target  := pTarget;
  Result.ApplyCmd:= pApplyCmd;
end;

procedure TRefactorPreview.Refuse(const pCode, pReason: string);
begin
  if IsRefused then Exit;
  IsRefused     := True;
  Refusal.Code  := pCode;
  Refusal.Reason:= pReason;
  Files         := nil;
end;

function TRefactorPreview.ToJson: string;
begin
  raise ENotImplemented.Create('refactor-preview/1: ToJson');
end;

function TRefactorPreview.ExitCode: Integer;
begin
  Result:= if IsRefused then PREVIEW_EXIT_REFUSED else PREVIEW_EXIT_OK;
end;

function SplitPreviewLines(const pText: string): TArray<string>;
begin
  raise ENotImplemented.Create('refactor-preview/1: SplitPreviewLines');
end;

function DiffToHunks(const pOld, pNew: string; pContext: Integer): TArray<TPreviewHunk>;
begin
  raise ENotImplemented.Create('refactor-preview/1: DiffToHunks');
end;

function TryApplyPreviewHunks(const pOld: string; const pHunks: TArray<TPreviewHunk>; const pLineBreak: string;
  out pNew: string): Boolean;
begin
  raise ENotImplemented.Create('refactor-preview/1: TryApplyPreviewHunks');
end;

procedure PreviewAddEdits(var pPreview: TRefactorPreview; const pEdits: TArray<TTextEdit>);
begin
  raise ENotImplemented.Create('refactor-preview/1: PreviewAddEdits');
end;

procedure PreviewAddRewrite(var pPreview: TRefactorPreview; const pPath: string; const pNewBytes: TBytes);
begin
  raise ENotImplemented.Create('refactor-preview/1: PreviewAddRewrite');
end;

function PreviewApplyCmd(const pExe: string; const pArgs: TArray<string>): string;
begin
  raise ENotImplemented.Create('refactor-preview/1: PreviewApplyCmd');
end;

function PreviewApplyCmdOfProcess: string;
begin
  raise ENotImplemented.Create('refactor-preview/1: PreviewApplyCmdOfProcess');
end;

function EmitPreview(const pPreview: TRefactorPreview): Integer;
begin
  raise ENotImplemented.Create('refactor-preview/1: EmitPreview');
end;

end.
