unit DRagLint.CLI.Unreadable;

{ 2.7 LOCK27: what a command does about a file it could not read (another program holds it, no access). 2.6 LOCKENABLE26
  had this for lint / lint-all only, in DRagLint.CLI.StaleReindex.
  Two classes of verbs. A verb of SKIP_VERBS answers over many files: it goes on without the file, names it on stderr at
  once and in its --json document, and does not exit 0. Every other verb needs the files it reads (one routine, a plan of
  edits, a project's settings): the read error ends it with error[unreadable-file] and exit 2. A read that such a verb
  catches itself is named too, so no answer gets shorter in silence.
  A server (serve, lsp) has no end of a command: it brackets each request with BeginRequestWatch / EndRequestWatch. }

interface

uses
  System.SysUtils,
  System.JSON,
  DRagLint.CLI.Common;

const
  /// <summary>End of the stderr line that names a file a run went on without; no other line of the engine holds it.</summary>
  NOT_READ_LINE_END = ' -- this run did not read it';

/// <summary>Starts the watch over unreadable files for one command.</summary>
/// <param name="pArgs">The parsed command line.</param>
/// <remarks>Sets OnUnreadableSource / SkipUnreadableSource of DRagLint.Core.Encoding. For a reading verb with --json
/// (lint and lint-all write their rows themselves) stdout is held back until EndReadWatch, which must therefore
/// follow in every case: it also moves lines for a person (ERROR: .., Database not found ..) that stand before the
/// document to stderr. Does nothing for lsp and serve: their stdout is the transport.</remarks>
procedure BeginReadWatch(const pArgs: TArgs);

/// <summary>Ends the watch: writes held-back output (with the skipped files in the JSON document), clears the hook.</summary>
/// <param name="pCode">The command's exit code.</param>
/// <returns>pCode, or 2 instead of an "answered" code when a file was not read, or a lint verb's 0 when a rule failed or ran over its time budget. Unchanged for a command that wrote
/// something (--apply, index ..).</returns>
/// <remarks>Harmless without BeginReadWatch.</remarks>
function EndReadWatch(pCode: Integer): Integer;

/// <summary>Reports the read error that ended a command.</summary>
/// <param name="pError">The exception that reached the top of the command.</param>
/// <returns>True when it was an ESourceUnreadable, or an open error of a file that is still held, and the error line is written (one JSON object on stderr under
/// --json); the caller exits 2. False for any other exception.</returns>
function RefusedForUnreadable(const pError: Exception): Boolean;

/// <summary>Reports the write error that ended a command: a file it must change is write-protected or held by another program.</summary>
/// <param name="pError">The exception that reached the top of the command.</param>
/// <returns>True when it was an EWriteProtected, or a failed write of a file that still cannot be written, and the error line is
/// written (one JSON object on stderr under --json); the caller exits 2. False for any other exception.</returns>
/// <remarks>Says that nothing was written only for an EWriteProtected: it is raised before the first write.</remarks>
function RefusedForWriteProtection(const pError: Exception): Boolean;

/// <summary>Reports a change of several files that stopped at a failed write (EWriteStopped).</summary>
/// <param name="pError">The exception that reached the top of the command.</param>
/// <param name="pExit">The exit code: 2 when every file has its old text again, 3 when one has not; 0 for another exception.</param>
/// <returns>True when the error line is written (one JSON object on stderr under --json).</returns>
function StoppedByFailedWrite(const pError: Exception; out pExit: Integer): Boolean;

/// <summary>Starts the watch for one request of a server: every request has its own retries, and a file that was held during an earlier
/// one is read again.</summary>
/// <param name="pSkips">True: the request answers over many files and goes on without an unreadable one. False: it needs its files (a
/// plan of edits), the read raises ESourceUnreadable.</param>
/// <remarks>Call it on the thread that serves the requests; the reads may happen on any thread.</remarks>
procedure BeginRequestWatch(pSkips: Boolean);

/// <summary>Records the read error that ended a request, for EndRequestWatch.</summary>
/// <param name="pError">The exception.</param>
/// <returns>True when it was an ESourceUnreadable (a source or a settings file); False for any other, nothing is recorded.</returns>
function NoteRequestError(const pError: Exception): Boolean;

/// <summary>Takes the files the requests since the last call did not read.</summary>
/// <returns>One line per file, with its path and the reason; empty when every file was read.</returns>
function EndRequestWatch: TArray<string>;

/// <summary>Names the unread files in an answer.</summary>
/// <param name="pText">The answer. A JSON document gets the rows its command gets under --json: at the end of an array, member
/// unreadable_files of an object.</param>
/// <param name="pNote">Any other text stays as it is; the lines are added to this note.</param>
/// <returns>The answer; pText itself when every file was read.</returns>
function AnswerWithSkippedFiles(const pText: string; var pNote: string): string;

/// <summary>Leaves out a file that cannot be opened.</summary>
/// <param name="pPath">An existing file.</param>
/// <returns>True when it cannot be opened (named on stderr); False when it can be read.</returns>
function SkipUnreadable(const pPath: string): Boolean;

/// <summary>The part of the lint-all summary line about unread files.</summary>
/// <returns>' -- N file(s) not read (named on stderr)', or '' when every file was read.</returns>
function UnreadableSummarySuffix: string;

/// <summary>One notice row (rule unreadable-files) per file this command did not read.</summary>
/// <returns>New objects the caller owns; empty when every file was read.</returns>
function UnreadableNoteRows: TArray<TJSONObject>;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.SyncObjs,
  System.Generics.Collections,
  DRagLint.Core.BackupFile { EWriteProtected },
  DRagLint.Core.CliError,
  DRagLint.Core.Encoding,  // dl:ok uses-global-census@b0d0 -- REVIEWED 2026-12-24 LOCK27: the ids / hook variables of that unit are its interface
  DRagLint.Core.Notices,
  DRagLint.Lint.RuleGuard;

const
  EXIT_NOT_ANSWERED = 2;
  HELD_BUFFER       = 65536;
  { How the lines begin that verbs print on stdout for a person (about 200 places). }
  PROSE_STARTS: array[0..9] of string = ('ERROR', 'REFUSED', 'WARNING', 'NOTE', 'SKIP ', 'Database not found', 'Run "drag-lint', 'No ',
    'Available: ', 'unknown ');
  { They answer over many files and one of them may be missing from the answer. }
  SKIP_VERBS: array[0..7] of string = ('lint', 'lint-all', 'lint-project', 'query', 'usages', 'syntax-count', 'todos', 'metrics');
  { A listing only: with --apply or a sidecar the verb is another one (bookmarks-strip). }
  SKIP_LISTING = 'bookmarks';
  { They put UnreadableNoteRows into their JSON themselves (FinalizeAndOutput). }
  OWN_ROWS: array[0..2] of string = ('lint', 'lint-all', 'lint-project');
  { They write; their exit code says whether that worked. }
  WRITERS: array[0..9] of string = ('index', 'warm-rule-cache', 'refresh-findings', 'convert-apply', 'import-log',
    'import-coverage', 'import-tests', 'settings', 'repo', 'data');
  LINT_ALL_VERB = 'lint-all';
  LINT_VERBS: array[0..2] of string = ('lint', 'lint-all', 'lint-project');

var
  GListLock  : TCriticalSection; // guards GUnreadable: a server takes it on one thread while another reads
  GUnreadable: TArray<TPair<string, string>>; // path, message
  GSkips     : Boolean;  // the command is one of SKIP_VERBS
  GJson      : Boolean;
  GRefused   : Boolean;  // RefusedForUnreadable wrote the error line
  GKeepCode  : Boolean;  // a writer
  GTimeVerb  : string;   // the verb that names the rules that ran over their time at its end; '' = it does so itself
  GLint      : Boolean;  // exit 1 = findings, not "nothing found"
  GHeldFile  : string;   // the file stdout goes to, '' = not held
  GHeldBuffer: TBytes;   // its buffer; the default one of 128 bytes makes a write per 128 bytes
  GRealOutput: TTextRec;

function NoticeLine(const pMessage: string): string;
begin
  Result:= Format('drag-lint: notice: %s -- %s', [NOTICE_UNREADABLE_FILES, pMessage]);
end;

{ Records one file; a skipping verb names it at once, the others when they end (they may refuse instead). }
procedure NoteUnreadable(const pPath, pReason: string);
begin
  var Line: string:= Format('SKIP %s: %s', [pPath, pReason.Replace(#13, ' ').Replace(#10, ' ')]) + NOT_READ_LINE_END
    + if pReason.StartsWith(PARTLY_READ) then ' to its end' else '';
  GListLock.Enter;
  try
    for var Known: TPair<string, string> in GUnreadable do
      if SameText(Known.Key, pPath) then Exit;
    GUnreadable:= GUnreadable + [TPair<string, string>.Create(pPath, Line)];
  finally
    GListLock.Leave;
  end;
  if GSkips then Writeln(ErrOutput, NoticeLine(Line));
end;

procedure BeginRequestWatch(pSkips: Boolean);
begin
  TSourceFile.ForgetUnreadable;
  SkipUnreadableSource:= pSkips;
  if not Assigned(OnUnreadableSource) then { once: another thread may be reading }
    OnUnreadableSource:= procedure(pPath, pReason: string) begin NoteUnreadable(pPath, pReason); end;
end;

function NoteRequestError(const pError: Exception): Boolean;
begin
  Result:= pError is ESourceUnreadable;
  if Result then NoteUnreadable(EInOutError(pError).Path, SystemReason(pError.Message) + ' -- the request was not answered');
end;

function EndRequestWatch: TArray<string>;
begin
  Result:= nil;
  GListLock.Enter;
  try
    for var Skip: TPair<string, string> in GUnreadable do Result:= Result + [Skip.Value];
    GUnreadable:= nil;
  finally
    GListLock.Leave;
  end;
end;

function SkipUnreadable(const pPath: string): Boolean;
begin
  Result:= not CanReadSource(pPath);
end;

function UnreadableSummarySuffix: string;
begin
  Result:= if Length(GUnreadable) = 0 then '' else Format(' -- %d file(s) not read (named on stderr)', [Length(GUnreadable)]);
end;

function UnreadableNoteRows: TArray<TJSONObject>;
begin
  Result:= nil;
  for var Skip: TPair<string, string> in GUnreadable do
  begin
    var Row: TJSONObject:= TJSONObject.Create;
    Row.AddPair('rule', NOTICE_UNREADABLE_FILES);
    Row.AddPair('severity', 'warning');
    Row.AddPair('file_path', Skip.Key);
    for var Key: string in TArray<string>.Create('start_line', 'start_col', 'end_line', 'end_col') do Row.AddPair(Key, TJSONNumber.Create(0));
    Row.AddPair('message', Skip.Value);
    Result:= Result + [Row];
  end;
end;

{ Sends stdout to a temporary file until EndReadWatch. }
procedure HoldOutput;
begin
  GHeldFile:= TPath.GetTempFileName;
  Flush(Output);
  Move(TTextRec(Output), GRealOutput, SizeOf(TTextRec));
  AssignFile(Output, GHeldFile, CP_UTF8);
  SetLength(GHeldBuffer, HELD_BUFFER);
  SetTextBuf(Output, GHeldBuffer[0], HELD_BUFFER);
  Rewrite(Output);
end;

{ pText, a JSON document, with the skipped files in it: rows at the end of an array, a member of an object. Any other text
  comes back as it is. }
function WithSkippedFiles(const pText: string): string;
begin
  Result:= pText;
  var Doc: string:= pText.TrimRight;
  if Doc = '' then Exit;
  var Texts: TArray<string>:= nil;
  for var Row: TJSONObject in UnreadableNoteRows do
  try
    MarkNoticeRow(Row);
    Texts:= Texts + [Row.ToJSON];
  finally
    Row.Free;
  end;
  var Rows: string:= string.Join(',', Texts);
  var Closer: Char:= Doc[Length(Doc)];
  if Closer = '}' then Rows:= '"unreadable_files":[' + Rows + ']'
  else if Closer <> ']' then Exit;
  var Body: string:= Doc.Substring(0, Length(Doc) - 1).TrimRight;
  Result:= Body + IfThen(not CharInSet(Body[Length(Body)], ['[', '{']), ',') + Rows + Closer + sLineBreak;
end;

function AnswerWithSkippedFiles(const pText: string; var pNote: string): string;
begin
  Result:= pText;
  if Length(GUnreadable) = 0 then Exit;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  try
    if (Doc is TJSONObject) or (Doc is TJSONArray) then Exit(WithSkippedFiles(pText).TrimRight);
  finally
    Doc.Free;
  end;
  for var Skip: TPair<string, string> in GUnreadable do pNote:= (pNote + sLineBreak + Skip.Value).Trim;
end;

{ True when a line begins like one of PROSE_STARTS (exact case). }
function IsProse(const pLine: string): Boolean;
begin
  for var Start: string in PROSE_STARTS do
    if pLine.StartsWith(Start) then Exit(True);
  Result:= False;
end;

{ Under --json stdout is the document: the lines for a person before it go to stderr. }
function WithoutProse(const pText: string): string;
begin
  Result:= pText;
  while Result <> '' do
  begin
    var Stop: Integer:= Result.IndexOf(#10);
    var Line: string:= if Stop < 0 then Result else Result.Substring(0, Stop);
    if not IsProse(Line.Trim) then Exit;
    Writeln(ErrOutput, Line.TrimRight);
    Result:= if Stop < 0 then '' else Result.Substring(Stop + 1);
  end;
end;

{ Gives stdout back and writes what was held. }
procedure ReleaseOutput;
begin
  CloseFile(Output);
  Move(GRealOutput, TTextRec(Output), SizeOf(TTextRec));
  var Held: string:= GHeldFile;
  GHeldFile:= '';
  var Text: string:= TFile.ReadAllText(Held, TEncoding.UTF8);
  TFile.Delete(Held);
  if GRefused then Exit; { the beginning of an answer is no answer; stderr says why there is none }
  Text:= WithoutProse(Text);
  Write(if Length(GUnreadable) = 0 then Text else WithSkippedFiles(Text));
end;

procedure BeginReadWatch(const pArgs: TArgs);
begin
  GUnreadable:= nil;
  GRefused   := False;
  if MatchText(pArgs.Command, ['lsp', 'serve']) then Exit;
  GJson    := pArgs.AsJson or SameText(pArgs.Format, 'json') or CommandLineWantsJson; { metrics parses its own flags }
  GLint    := MatchText(pArgs.Command, LINT_VERBS);
  GTimeVerb:= if GLint and not pArgs.Quiet and not SameText(pArgs.Command, LINT_ALL_VERB) then pArgs.Command else '';
  GSkips   := MatchText(pArgs.Command, SKIP_VERBS) or SameText(pArgs.Command, SKIP_LISTING);
  GKeepCode:= pArgs.Apply or MatchText(pArgs.Command, WRITERS);
  TSourceFile.ForgetUnreadable;
  ForgetRuleSkips;
  SkipUnreadableSource:= GSkips;
  OnUnreadableSource:= procedure(pPath, pReason: string) begin NoteUnreadable(pPath, pReason); end;
  if GJson and not GKeepCode and (pArgs.Output = '') and not MatchText(pArgs.Command, OWN_ROWS) then HoldOutput;
end;

function EndReadWatch(pCode: Integer): Integer;
begin
  Result:= pCode;
  OnUnreadableSource  := nil;
  SkipUnreadableSource:= False;
  if GHeldFile <> '' then ReleaseOutput;
  var Missed: TArray<TPair<string, string>>:= GUnreadable;
  GUnreadable:= nil;
  TSourceFile.ForgetUnreadable;
  if (GLint or not GKeepCode) and (pCode = 0) and not GRefused and RuleFailed then Result:= EXIT_NOT_ANSWERED; { a rule that failed or ran over its time: incomplete, never clean }
  if (GTimeVerb <> '') and (RuleTimeSummaryLine <> '') then
    Writeln(ErrOutput, GTimeVerb, ': incomplete -- ', RuleTimeSummaryLine, '; raise rule_time_budget_ms in the lint config (0 = off) or run with --no-budget');
  if (Length(Missed) = 0) or GRefused then Exit;
  if not GKeepCode and (pCode <> EXIT_NOT_ANSWERED) and ((pCode = 0) or (GSkips and not GLint)) then Result:= EXIT_NOT_ANSWERED;
  if GSkips then Exit;
  for var Skip: TPair<string, string> in Missed do Writeln(ErrOutput, NoticeLine(Skip.Value));
end;

{ An error of a read that does not go through TSourceFile (the RTL says 'Cannot create file "X". ..' for every open): the
  file when it exists and cannot be opened now, else ''. }
function HeldFileOf(const pError: Exception; out pReason: string): string;
begin
  Result:= '';
  pReason:= '';
  if not ((pError is EInOutError) or (pError is EFOpenError)) then Exit;
  var FromName: string:= pError.Message.Substring(pError.Message.IndexOf('"') + 1); { X". reason }
  var Named: string:= FromName.Substring(0, FromName.IndexOf('"'));
  if not FileExists(Named) then Exit;
  try
    TFileStream.Create(Named, fmOpenRead or fmShareDenyNone).Free;
  except
    on EFOpenError do
    begin
      Result := Named;
      pReason:= SystemReason(pError.Message);
    end;
  end;
end;

function RefusedForWriteProtection(const pError: Exception): Boolean;
begin
  var Why: string;
  var Path: string;
  if pError is EWriteProtected then
  begin
    Path:= EInOutError(pError).Path;
    Why := pError.Message.Split([#13, #10])[0];
  end
  else
  begin
    { who cannot even read the file gets the message of RefusedForUnreadable }
    var Unused: string;
    if (pError is ESourceUnreadable) or (HeldFileOf(pError, Unused) <> '') then Exit(False);
    Path:= FailedWriteOf(pError, Why);
    Why := Why + ' The command stopped there; what it wrote before that is kept.';
  end;
  Result:= Path <> '';
  if not Result then Exit;
  GRefused:= True;
  WriteCliError(CLI_ERR_WRITE_PROTECTED, Why, GJson or CommandLineWantsJson, 'file', Path);
end;

function StoppedByFailedWrite(const pError: Exception; out pExit: Integer): Boolean;
const
  EXIT_REFUSED = 2;
  EXIT_BROKEN  = 3;
begin
  pExit := 0;
  Result:= pError is EWriteStopped;
  if not Result then Exit;
  var Stopped: EWriteStopped:= EWriteStopped(pError);
  pExit:= if Stopped.Restored then EXIT_REFUSED else EXIT_BROKEN;
  GRefused:= Stopped.Restored;
  WriteCliError(CLI_ERR_WRITE_FAILED, Stopped.Message.Split([#13, #10])[0], GJson or CommandLineWantsJson, 'file', Stopped.Path);
end;

function RefusedForUnreadable(const pError: Exception): Boolean;
begin
  var Why: string;
  var Path: string:= if pError is ESourceUnreadable then EInOutError(pError).Path else HeldFileOf(pError, Why);
  Result:= Path <> '';
  if not Result then Exit;
  if pError is ESourceUnreadable then Why:= pError.Message.Split([#13, #10])[0]
  else Why:= Format('cannot open %s: %s', [Path, Why]);
  GRefused:= True;
  var Settings: Boolean:= pError is ESettingsUnreadable;
  var Tail: string:= if GKeepCode then ' The command stopped there; what it wrote before that is kept.'
    else if Settings then ' Nothing was done: with other settings than yours the answer would be another one.'
    else ' This command needs the file.';
  WriteCliError(if Settings then CLI_ERR_UNREADABLE_SETTINGS else CLI_ERR_UNREADABLE_FILE,
    Why.TrimRight(['.']) + '.' + Tail + (if pError is ESourceTooDeep then '' else ' Close the program that holds the file and run again.'),
    GJson or CommandLineWantsJson, 'file', Path);
end;

initialization
  GListLock:= TCriticalSection.Create;

finalization
  FreeAndNil(GListLock);

end.
