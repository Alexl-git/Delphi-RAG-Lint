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
//                      "created": true,                                      -- ONLY for a file the apply CREATES (2.2 D07)
//                      "encoding": "ansi | utf8 | utf8-bom | utf16-bom | binary-dfm",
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
//  * 2.2 D07 (additive; the schema id stays refactor-preview/1, consumers ignore keys they do not know):
//    - A file the apply CREATES carries "created": true and exactly one hunk: old_start 0, old_lines 0, new_start 1,
//      every line '+'. Its old text is NO lines (not one empty line): TryApplyPreviewHunks(.., pCreated = True). The
//      path must not exist: a preview naming an existing path as created is refused file-exists. A file that is not
//      created has no "created" key (every pre-2.2 document is unchanged).
//  * 2.13 (additive): a file that gets another name (rename of a unit) carries "moved_to": "<new absolute path>"; "path" is the present name and the
//    hunks are the changes of its content (none = the content stays).
//    - A binary .dfm (old or new bytes start with $FF or 'TPF0') has encoding "binary-dfm": its hunks diff the TEXT
//      form (ObjectBinaryToText / ObjectResourceToText); the written bytes are that text converted back
//      (ObjectTextToResource when the bytes start with $FF, else ObjectTextToBinary). line_break is that of the text.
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
  /// <summary>Refused: the verb's --apply builds a project (compile gate) and the command named none (--project missing).</summary>
  PREVIEW_REFUSE_NO_PROJECT = 'no-project';
  /// <summary>Refusal code: the new text holds characters the file's encoding (ansi) cannot store.</summary>
  PREVIEW_REFUSE_ENCODING_MISFIT = 'encoding-misfit';
  /// <summary>Refusal code: the plan's edits overlap (an engine defect); apply would refuse the file whole.</summary>
  PREVIEW_REFUSE_OVERLAP = 'overlapping-edits';
  /// <summary>Refusal code: an edit targets a file that does not exist.</summary>
  PREVIEW_REFUSE_MISSING_FILE = 'missing-file';
  /// <summary>Refusal code (2.2 D07): a file the plan would CREATE exists already.</summary>
  PREVIEW_REFUSE_FILE_EXISTS = 'file-exists';
  /// <summary>The encoding name of a binary .dfm (2.2 D07): its hunks show the text form.</summary>
  PREVIEW_ENCODING_BINARY_DFM = 'binary-dfm';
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
    /// <summary>2.2 D07: True = the apply CREATES the file (JSON "created": true; one all-'+' hunk from line 0).</summary>
    Created: Boolean;
    /// <summary>2.13: the path the apply gives the file; '' = it keeps its name (JSON "moved_to").</summary>
    MovedTo: string;
    /// <summary>ansi | utf8 | utf8-bom | utf16-bom (TextFileEncodingName), or binary-dfm; the written bytes keep it.</summary>
    Encoding: string;
    /// <summary>crlf | lf -- the line break the written file uses between all lines.</summary>
    LineBreak: string;
    /// <summary>The changes, top to bottom, never overlapping.</summary>
    Hunks: TArray<TPreviewHunk>;
  end;

  /// <summary>2.4 PREVIEWJSON24: one fix the preview does NOT contain, with its tier (JSON notes row).</summary>
  TPreviewNote = record
    /// <summary>The file of the finding.</summary>
    FilePath: string;
    /// <summary>1-based line of the finding.</summary>
    Line: Integer;
    /// <summary>The rule id.</summary>
    Rule: string;
    /// <summary>possible (a safety net could not prove the fix) or suggestion (the rule only says what to do).</summary>
    FixTier: string;
    /// <summary>The possible_reason code; '' for a suggestion.</summary>
    Reason: string;
    /// <summary>The suggestion text; '' for a possible fix.</summary>
    Suggestion: string;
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
    /// <summary>2.4 PREVIEWJSON24: the fixes left out of Files, one per possible / suggestion finding (JSON notes, written only
    /// when not empty and not refused); nil for every verb that has no tiers.</summary>
    Notes: TArray<TPreviewNote>;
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
/// <param name="pCreated">2.2 D07: the file's "created" flag. True = the old text is NO lines (pOld is ignored), so
/// the '+' lines alone, joined by pLineBreak, are the new text.</param>
/// <returns>False when a context or removed line does not match pOld (the preview is stale); pNew is then ''.</returns>
/// <remarks>Pure.</remarks>
function TryApplyPreviewHunks(const pOld: string; const pHunks: TArray<TPreviewHunk>; const pLineBreak: string;
  out pNew: string; pCreated: Boolean = False): Boolean;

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
/// <remarks>Reads pPath, writes nothing. A missing file refuses with PREVIEW_REFUSE_MISSING_FILE. A binary .dfm (old
/// or new bytes) is listed as PREVIEW_ENCODING_BINARY_DFM with hunks over its text form (2.2 D07).</remarks>
procedure PreviewAddRewrite(var pPreview: TRefactorPreview; const pPath: string; const pNewBytes: TBytes);

/// <summary>The preview of a file the apply CREATES (2.2 D07): Created = True, one hunk (old 0,0; every line '+').</summary>
/// <param name="pPreview">The document to fill.</param>
/// <param name="pPath">The file the apply would create; it must not exist.</param>
/// <param name="pNewBytes">Its full content, already encoded, exactly as the apply (CompileGate NewFiles) writes it.</param>
/// <remarks>Reads nothing but the path's existence, writes nothing. An existing path refuses with
/// PREVIEW_REFUSE_FILE_EXISTS (files = []); a second create of the same path refuses likewise. Encoding and line break
/// are read from the bytes (a binary .dfm: binary-dfm, hunk over the text form). Empty bytes: one hunk of one '+' line.</remarks>
procedure PreviewAddCreate(var pPreview: TRefactorPreview; const pPath: string; const pNewBytes: TBytes);

/// <summary>2.13: the preview of a file that the apply writes under another name and takes away under the present one.</summary>
/// <param name="pPreview">The document to fill.</param>
/// <param name="pPath">The present path; it must exist.</param>
/// <param name="pNewPath">The path it gets.</param>
/// <param name="pNewBytes">Its content there, already encoded.</param>
/// <remarks>Writes nothing. The file is listed also when only its name changes. A new path that exists is refused with PREVIEW_REFUSE_FILE_EXISTS,
/// except when it is the same name in other upper and lower case.</remarks>
procedure PreviewAddMove(var pPreview: TRefactorPreview; const pPath, pNewPath: string; const pNewBytes: TBytes);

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

/// <summary>Prints the refused preview of a verb whose --apply needs --project when the typed command named none, so the
/// document's apply_cmd never points at an --apply that refuses (2.1 F01B).</summary>
/// <param name="pVerb">The verb.</param>
/// <param name="pTarget">What it acts on.</param>
/// <returns>PREVIEW_EXIT_REFUSED.</returns>
/// <remarks>Code PREVIEW_REFUSE_NO_PROJECT. Not thread-safe (stdout).</remarks>
function EmitNoProjectPreview(const pVerb, pTarget: string): Integer;

/// <summary>Whether a form file is binary.</summary>
/// <param name="pPath">The file; only a .dfm can be.</param>
/// <param name="pBytes">Its content.</param>
/// <returns>True for the resource format and for a bare TPF0 stream.</returns>
function IsBinaryDfmBytes(const pPath: string; const pBytes: TBytes): Boolean;

/// <summary>The text form of a binary .dfm (resource format or bare TPF0 stream).</summary>
/// <param name="pBytes">The content of the file, not empty; its first byte tells the format.</param>
/// <param name="pPath">The file: its ANSI strings are read in the page declared for it.</param>
/// <returns>The form as text.</returns>
/// <exception cref="EReadError">The stream is damaged.</exception>
function DfmBinaryText(const pBytes: TBytes; const pPath: string): string;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.FormText,
  DRagLint.Core.JsonFile, { JsonDocText }
  System.Classes, System.JSON, System.IOUtils, System.Math, System.Generics.Collections;

const
  LB_CRLF = 'crlf';
  LB_LF = 'lf';
  JSON_INDENT = 2;
  OP_EQUAL = ' ';
  OP_DELETE = '-';
  OP_INSERT = '+';

type
  /// <summary>One line of an edit script: the op and the line's text.</summary>
  TDiffOp = record
    Op: Char;
    Text: string;
  end;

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
  var J: TJSONObject:= TJSONObject.Create;
  try
    J.AddPair('schema', REFACTOR_PREVIEW_SCHEMA);
    J.AddPair('verb', Verb);
    J.AddPair('target', Target);
    if IsRefused then
    begin
      var R: TJSONObject:= TJSONObject.Create;
      J.AddPair('refused', R);
      R.AddPair('code', Refusal.Code);
      R.AddPair('reason', Refusal.Reason);
    end;
    var FA: TJSONArray:= TJSONArray.Create;
    J.AddPair('files', FA);
    for var F: TPreviewFile in Files do
    begin
      var FO: TJSONObject:= TJSONObject.Create;
      FA.AddElement(FO);
      FO.AddPair('path', F.Path);
      if F.Created then FO.AddPair('created', TJSONTrue.Create);
      if F.MovedTo <> '' then FO.AddPair('moved_to', F.MovedTo);
      FO.AddPair('encoding', F.Encoding);
      FO.AddPair('line_break', F.LineBreak);
      var HA: TJSONArray:= TJSONArray.Create;
      FO.AddPair('hunks', HA);
      for var H: TPreviewHunk in F.Hunks do
      begin
        var HO: TJSONObject:= TJSONObject.Create;
        HA.AddElement(HO);
        HO.AddPair('old_start', TJSONNumber.Create(H.OldStart));
        HO.AddPair('old_lines', TJSONNumber.Create(H.OldLines));
        HO.AddPair('new_start', TJSONNumber.Create(H.NewStart));
        HO.AddPair('new_lines', TJSONNumber.Create(H.NewLines));
        HO.AddPair('text', H.Text);
      end;
    end;
    if (Length(Notes) > 0) and not IsRefused then
    begin
      var NA: TJSONArray:= TJSONArray.Create;
      J.AddPair('notes', NA);
      for var N: TPreviewNote in Notes do
      begin
        var NO: TJSONObject:= TJSONObject.Create;
        NA.AddElement(NO);
        NO.AddPair('file', N.FilePath);
        NO.AddPair('line', TJSONNumber.Create(N.Line));
        NO.AddPair('rule', N.Rule);
        NO.AddPair('fix_tier', N.FixTier);
        if N.Reason <> '' then NO.AddPair('possible_reason', N.Reason);
        if N.Suggestion <> '' then NO.AddPair('suggestion', N.Suggestion);
      end;
    end;
    J.AddPair('apply_cmd', ApplyCmd);
    Result:= JsonDocText(J, JSON_INDENT);
  finally
    J.Free;
  end;
end;

function TRefactorPreview.ExitCode: Integer;
begin
  Result:= if IsRefused then PREVIEW_EXIT_REFUSED else PREVIEW_EXIT_OK;
end;

/// <summary>Splits a text into preview lines (the contract's line rule).</summary>
/// <param name="pText">The decoded text.</param>
/// <returns>Lines without breaks; a text ending in a break gets one final empty line; '' gives one empty line.</returns>
/// <remarks>Pure. Breaks are CRLF, LF or a lone CR.</remarks>
function SplitPreviewLines(const pText: string): TArray<string>;
var
  Start: Integer;
  I    : Integer;
begin
  Result:= nil;
  Start:= 1;
  I:= 1;
  while I <= Length(pText) do
  begin
    if (pText[I] = #13) or (pText[I] = #10) then
    begin
      Result:= Result + [Copy(pText, Start, I - Start)];
      if (pText[I] = #13) and (I < Length(pText)) and (pText[I + 1] = #10) then Inc(I);
      Start:= I + 1;
    end;
    Inc(I);
  end;
  Result:= Result + [Copy(pText, Start, MaxInt)];
end;

/// <summary>Myers' O(ND) shortest edit script from A to B, as one op per line.</summary>
function DiffOps(const A, B: TArray<string>): TArray<TDiffOp>;
var
  N, M, MaxD, Off, D, K, X, Y: Integer;
  V    : TArray<Integer>;
  Trace: TList<TArray<Integer>>;
  Rev  : TList<TDiffOp>;
  Op   : TDiffOp;
begin
  N:= Length(A);
  M:= Length(B);
  MaxD:= N + M;
  Off:= MaxD + 1;
  SetLength(V, Off + Off + 1);
  Trace:= TList<TArray<Integer>>.Create;
  Rev:= TList<TDiffOp>.Create;
  try
    D:= 0;
    var Found: Boolean:= False;
    while not Found do
    begin
      Trace.Add(Copy(V));
      K:= -D;
      while K <= D do
      begin
        X:= if (K = -D) or ((K <> D) and (V[Off + K - 1] < V[Off + K + 1])) then V[Off + K + 1] else V[Off + K - 1] + 1;  // dl:ok index-possibly-out-of-range@c975 -- Myers bounds: X, Y stay in [0, N] x [0, M] on every path (V holds reached x per diagonal); A[X] / B[Y] are read only under X < N and Y < M
        Y:= X - K;  // dl:ok index-possibly-out-of-range@da37 -- Myers bounds: X, Y stay in [0, N] x [0, M] on every path (V holds reached x per diagonal); A[X] / B[Y] are read only under X < N and Y < M
        while (X < N) and (Y < M) and (A[X] = B[Y]) do
        begin
          Inc(X);
          Inc(Y);
        end;
        V[Off + K]:= X;
        if (X >= N) and (Y >= M) then
        begin
          Found:= True;
          Break;
        end;
        Inc(K, 2);
      end;
      if not Found then Inc(D);
    end;
    { backtrack: Trace[D] is V before step D }
    X:= N;
    Y:= M;
    while D >= 0 do
    begin
      V:= Trace[D];
      K:= X - Y;
      var PrevK: Integer:= if (K = -D) or ((K <> D) and (V[Off + K - 1] < V[Off + K + 1])) then K + 1 else K - 1;
      var PrevX: Integer:= V[Off + PrevK];
      var PrevY: Integer:= PrevX - PrevK;
      if D = 0 then
      begin
        PrevX:= 0;
        PrevY:= 0;
      end;
      while (X > PrevX) and (Y > PrevY) do
      begin
        Dec(X);  // dl:ok index-possibly-out-of-range@7025 -- backtrack: the diagonal loop runs only while X > PrevX >= 0 and Y > PrevY >= 0, so A[X] after Dec is in range
        Dec(Y);
        Op.Op:= OP_EQUAL;
        Op.Text:= A[X];
        Rev.Add(Op);
      end;
      if D > 0 then
      begin
        if X = PrevX then
        begin
          Dec(Y);  // dl:ok index-possibly-out-of-range@5287 -- backtrack insert step: Y > PrevY >= 0 before Dec, B[Y] is in range
          Op.Op:= OP_INSERT;
          Op.Text:= B[Y];
        end
        else
        begin
          Dec(X);  // dl:ok index-possibly-out-of-range@7025 -- backtrack delete step: X > PrevX >= 0 before Dec, A[X] is in range
          Op.Op:= OP_DELETE;
          Op.Text:= A[X];
        end;
        Rev.Add(Op);
      end;
      Dec(D);
    end;
    Rev.Reverse;
    Result:= Rev.ToArray;
  finally
    Rev.Free;
    Trace.Free;
  end;
end;

function DiffToHunks(const pOld, pNew: string; pContext: Integer): TArray<TPreviewHunk>;
var
  Ops   : TArray<TDiffOp>;
  OldNo : TArray<Integer>;  // old lines consumed before op I
  NewNo : TArray<Integer>;
  I, J, First, Last, Next: Integer;
  H     : TPreviewHunk;
  SB    : TStringBuilder;
begin
  Result:= nil;
  if pOld = pNew then Exit;
  Ops:= DiffOps(SplitPreviewLines(pOld), SplitPreviewLines(pNew));
  SetLength(OldNo, Length(Ops) + 1);
  SetLength(NewNo, Length(Ops) + 1);
  for I:= 0 to High(Ops) do
  begin
    OldNo[I + 1]:= OldNo[I] + Ord(Ops[I].Op <> OP_INSERT);
    NewNo[I + 1]:= NewNo[I] + Ord(Ops[I].Op <> OP_DELETE);
  end;
  I:= 0;  // dl:ok index-possibly-out-of-range@e7d2 -- the while guard I <= High(Ops) precedes every Ops[I]
  while I <= High(Ops) do
  begin
    if Ops[I].Op = OP_EQUAL then
    begin
      Inc(I);
      Continue;
    end;
    { a change run starts at I; extend while the next change is within 2 * context }
    First:= I;
    Last := I;
    J:= I + 1;
    while J <= High(Ops) do
    begin
      if Ops[J].Op <> OP_EQUAL then Last:= J
      else if J - Last > 2 * pContext then Break;
      Inc(J);
    end;
    First:= Max(First - pContext, 0);  // dl:ok index-possibly-out-of-range@d47c -- First is clamped to [0, High(Ops)] and OldNo / NewNo have Length(Ops) + 1 entries
    Next:= Min(Last + pContext, High(Ops));
    H:= Default(TPreviewHunk);
    H.OldLines:= OldNo[Next + 1] - OldNo[First];
    H.NewLines:= NewNo[Next + 1] - NewNo[First];
    H.OldStart:= if H.OldLines = 0 then OldNo[First] else OldNo[First] + 1;
    H.NewStart:= if H.NewLines = 0 then NewNo[First] else NewNo[First] + 1;
    SB:= TStringBuilder.Create;
    try
      for J:= First to Next do
      begin
        if J > First then SB.Append(#10);
        SB.Append(Ops[J].Op).Append(Ops[J].Text);
      end;
      H.Text:= SB.ToString;
    finally
      SB.Free;
    end;
    Result:= Result + [H];
    I:= Next + 1;
  end;
end;

function TryApplyPreviewHunks(const pOld: string; const pHunks: TArray<TPreviewHunk>; const pLineBreak: string;
  out pNew: string; pCreated: Boolean): Boolean;
var
  OldLines: TArray<string>;
  Outp    : TList<string>;
  Pos     : Integer;  // old lines consumed (0-based next index)
begin
  pNew:= '';
  Result:= False;
  OldLines:= nil;
  if not pCreated then OldLines:= SplitPreviewLines(pOld);
  Outp:= TList<string>.Create;
  try
    Pos:= 0;
    for var H: TPreviewHunk in pHunks do
    begin
      var At: Integer:= if H.OldLines = 0 then H.OldStart else H.OldStart - 1;
      if (At < Pos) or (At > Length(OldLines)) then Exit;
      while Pos < At do
      begin
        Outp.Add(OldLines[Pos]);
        Inc(Pos);
      end;
      for var L: string in H.Text.Split([#10]) do
      begin
        if L = '' then Exit;
        var Body: string:= Copy(L, 2, MaxInt);
        case L[1] of
          OP_EQUAL, OP_DELETE:
            begin
              if (Pos >= Length(OldLines)) or (OldLines[Pos] <> Body) then Exit;
              if L[1] = OP_EQUAL then Outp.Add(Body);
              Inc(Pos);
            end;
          OP_INSERT: Outp.Add(Body);
        else
          Exit;
        end;
      end;
    end;
    while Pos < Length(OldLines) do
    begin
      Outp.Add(OldLines[Pos]);
      Inc(Pos);
    end;
    pNew:= string.Join(if SameText(pLineBreak, LB_LF) then #10 else #13#10, Outp.ToArray);
    Result:= True;
  finally
    Outp.Free;
  end;
end;

/// <summary>crlf | lf of a text as the writer joins it (TTextFileFormat.LineBreakOf).</summary>
function LineBreakName(const pText: string): string;
begin
  Result:= if TTextFileFormat.LineBreakOf(pText) = #10 then LB_LF else LB_CRLF;
end;

/// <summary>Appends one file's hunks to the preview, unless the text is unchanged.</summary>
procedure AddFile(var pPreview: TRefactorPreview; const pPath, pEncoding, pOld, pNew: string);
begin
  var F: TPreviewFile:= Default(TPreviewFile);
  F.Hunks:= DiffToHunks(pOld, pNew);
  if F.Hunks = nil then Exit;
  F.Path     := pPath;
  F.Encoding := pEncoding;
  F.LineBreak:= LineBreakName(pNew);
  pPreview.Files:= pPreview.Files + [F];
end;

procedure PreviewAddEdits(var pPreview: TRefactorPreview; const pEdits: TArray<TTextEdit>);
var
  Skipped: Integer;
  Results: TArray<TTextEditFileResult>;
begin
  if pPreview.IsRefused then Exit;
  var Overlap: string:= TTextEditApplier.RefusalOf(pEdits);
  if Overlap <> '' then
  begin
    pPreview.Refuse(PREVIEW_REFUSE_OVERLAP, Overlap);
    Exit;
  end;
  Results:= TTextEditApplier.ApplyInMemory(pEdits, True, Skipped);
  for var R: TTextEditFileResult in Results do
    if not R.Exists then
    begin
      pPreview.Refuse(PREVIEW_REFUSE_MISSING_FILE, Format('the plan edits %s, which does not exist', [R.Path]));
      Exit;
    end;
  for var R: TTextEditFileResult in Results do
    if R.Refused <> '' then
    begin
      pPreview.Refuse(PREVIEW_REFUSE_ENCODING_MISFIT, Format('%s is %s: %s', [R.Path, TextFileEncodingName(R.Fmt), R.Refused]));
      Exit;
    end;
  if Skipped > 0 then
  begin
    pPreview.Refuse(PREVIEW_REFUSE_STALE_FILE, Format('%d edit(s) no longer match the file(s) on disk -- reindex and re-run',
      [Skipped]));
    Exit;
  end;
  for var R: TTextEditFileResult in Results do
  begin
    if R.Applied = 0 then Continue;
    if Length(UnfitCodePoints(R.Fmt, [R.NewText])) > 0 then
    begin
      pPreview.Refuse(PREVIEW_REFUSE_ENCODING_MISFIT, Format('%s is %s and cannot hold the new text', [R.Path,
        TextFileEncodingName(R.Fmt)]));
      Exit;
    end;
    AddFile(pPreview, R.Path, TextFileEncodingName(R.Fmt), R.OldText, R.NewText);
  end;
end;

/// <summary>True for the bytes of a binary .dfm: a .dfm path whose bytes start with the resource header ($FF $0A) or
/// the 'TPF0' signature (the extension keeps a UTF-16 BOM, $FF $FE, of any other file out).</summary>
function IsBinaryDfmBytes(const pPath: string; const pBytes: TBytes): Boolean;
const
  RES_FIRST = $FF;
  RES_SECOND = $0A;
  SIG_LEN = 4;
begin
  if not SameText(ExtractFileExt(pPath), '.dfm') then Exit(False);
  if (Length(pBytes) >= 2) and (pBytes[0] = RES_FIRST) and (pBytes[1] = RES_SECOND) then Exit(True);
  Result:= (Length(pBytes) >= SIG_LEN) and (TEncoding.ASCII.GetString(pBytes, 0, SIG_LEN) = 'TPF0');
end;

function DfmBinaryText(const pBytes: TBytes; const pPath: string): string;
const
  RES_FIRST = $FF;  // the resource header's first byte
begin
  var InS:= TBytesStream.Create(FormInItsPage(pBytes, pPath));
  var OutS:= TBytesStream.Create;
  try
    if pBytes[0] = RES_FIRST then ObjectResourceToText(InS, OutS) else ObjectBinaryToText(InS, OutS);
    Result:= TEncoding.UTF8.GetString(OutS.Bytes, 0, OutS.Size);
  finally
    OutS.Free;
    InS.Free;
  end;
end;

/// <summary>The bytes as preview text and the encoding name the preview shows for them.</summary>
function PreviewTextOf(const pPath: string; const pBytes: TBytes; out pEncoding: string): string;
begin
  if IsBinaryDfmBytes(pPath, pBytes) then
  begin
    pEncoding:= PREVIEW_ENCODING_BINARY_DFM;
    Exit(DfmBinaryText(pBytes, pPath));
  end;
  pEncoding:= TextFileEncodingName(TTextFileFormat.Decode(pBytes, Result, pPath));
end;

procedure PreviewAddRewrite(var pPreview: TRefactorPreview; const pPath: string; const pNewBytes: TBytes);
var
  OldEnc, NewEnc: string;
begin
  if pPreview.IsRefused then Exit;
  if not TFile.Exists(pPath) then
  begin
    pPreview.Refuse(PREVIEW_REFUSE_MISSING_FILE, Format('%s does not exist', [pPath]));
    Exit;
  end;
  var OldText:= PreviewTextOf(pPath, TSourceFile.ReadAllBytes(pPath), OldEnc);
  var NewText:= PreviewTextOf(pPath, pNewBytes, NewEnc);
  AddFile(pPreview, pPath, if NewEnc = PREVIEW_ENCODING_BINARY_DFM then NewEnc else OldEnc, OldText, NewText);
end;

procedure PreviewAddCreate(var pPreview: TRefactorPreview; const pPath: string; const pNewBytes: TBytes);
var
  Enc: string;
begin
  if pPreview.IsRefused then Exit;
  var Twice: Boolean:= False;
  for var Prior: TPreviewFile in pPreview.Files do
    if SameText(ExpandFileName(Prior.Path), ExpandFileName(pPath)) then Twice:= True;
  if Twice or TFile.Exists(pPath) or TDirectory.Exists(pPath) then
  begin
    pPreview.Refuse(PREVIEW_REFUSE_FILE_EXISTS, Format('the plan creates %s, which %s', [pPath,
      if Twice then 'it also names as another file' else 'exists already']));
    Exit;
  end;
  var Text:= PreviewTextOf(pPath, pNewBytes, Enc);
  var Lines:= SplitPreviewLines(Text);
  var H: TPreviewHunk:= Default(TPreviewHunk);
  H.NewStart:= 1;
  H.NewLines:= Length(Lines);
  H.Text    := OP_INSERT + string.Join(#10 + OP_INSERT, Lines);
  var F: TPreviewFile:= Default(TPreviewFile);
  F.Path     := pPath;
  F.Created  := True;
  F.Encoding := Enc;
  F.LineBreak:= LineBreakName(Text);
  F.Hunks    := [H];
  pPreview.Files:= pPreview.Files + [F];
end;

procedure PreviewAddMove(var pPreview: TRefactorPreview; const pPath, pNewPath: string; const pNewBytes: TBytes);
var
  Encoding_: string;
begin
  if pPreview.IsRefused then Exit;
  if not SameText(pPath, pNewPath) and (TFile.Exists(pNewPath) or TDirectory.Exists(pNewPath)) then
  begin
    pPreview.Refuse(PREVIEW_REFUSE_FILE_EXISTS, Format('%s would get the name %s, which exists already', [pPath, pNewPath]));
    Exit;
  end;
  var Before:= Length(pPreview.Files);
  PreviewAddRewrite(pPreview, pPath, pNewBytes);
  if pPreview.IsRefused then Exit;
  if Length(pPreview.Files) = Before then
  begin
    var Entry:= Default(TPreviewFile);
    Entry.Path:= pPath;
    Entry.LineBreak:= LineBreakName(PreviewTextOf(pPath, pNewBytes, Encoding_));
    Entry.Encoding:= Encoding_;
    pPreview.Files:= pPreview.Files + [Entry];
  end;
  pPreview.Files[High(pPreview.Files)].MovedTo:= pNewPath;
end;

/// <summary>One argument as a command-line token.</summary>
function QuoteArg(const pArg: string): string;
begin
  if (pArg <> '') and (pArg.IndexOfAny([' ', #9, '"']) < 0) then Exit(pArg);
  Result:= '"' + pArg.Replace('"', '\"') + '"';
end;

function PreviewApplyCmd(const pExe: string; const pArgs: TArray<string>): string;
var
  HasApply: Boolean;
  Parts   : TList<string>;
begin
  HasApply:= False;
  for var A: string in pArgs do
    if A = '--apply' then HasApply:= True;
  Parts:= TList<string>.Create;
  try
    Parts.Add(QuoteArg(pExe));
    for var A: string in pArgs do
    begin
      if (A = '--plan') or (A = '--dry-run') then Continue;
      if A <> '--preview-json' then Parts.Add(QuoteArg(A))
      else if not HasApply then
      begin
        Parts.Add('--apply');
        HasApply:= True;
      end;
    end;
    Result:= string.Join(' ', Parts.ToArray);
  finally
    Parts.Free;
  end;
end;

function PreviewApplyCmdOfProcess: string;
var
  Args: TArray<string>;
begin
  Args:= nil;
  for var I: Integer:= 1 to ParamCount do Args:= Args + [ParamStr(I)];
  Result:= PreviewApplyCmd(ParamStr(0), Args);
end;

function EmitPreview(const pPreview: TRefactorPreview): Integer;
begin
  Writeln(pPreview.ToJson);
  Result:= pPreview.ExitCode;
end;

function EmitNoProjectPreview(const pVerb, pTarget: string): Integer;
begin
  var P: TRefactorPreview:= TRefactorPreview.Make(pVerb, pTarget, PreviewApplyCmdOfProcess);
  P.Refuse(PREVIEW_REFUSE_NO_PROJECT, pVerb + ' --apply builds a project through the compile gate: name it with --project <X.dproj> and ask again');
  Result:= EmitPreview(P);
end;

end.
