unit DRagLint.CLI.JsonGuard;

{ 2.8 JSON28: under --json (also --preview-json, --format json|sarif) an answering run's stdout is exactly one JSON
  document, whatever the verb does. The one place that holds it: stdout is kept in a temporary file until the command ends.
    * it is one document           -> written as it is;
    * lines for a person around it -> the lines go to stderr, the document to stdout;
    * the answer went to --output  -> stdout stays EMPTY, the lines ("written to ..") go to stderr;
    * no document, exit 0 or 1     -> drag-lint/not-found/1 when the verb said on stderr why it has no answer (the
      answer of "nothing found"), else drag-lint/cli-result/1 with the lines in "lines";
    * no document, exit 2 and up   -> a usage error, a refusal, a fatal: the lines go to stderr and stdout stays EMPTY,
      as in 2.7. A verb that writes its own document with such an exit code keeps it (the rows above);
    * the same under --apply (2.12), exit 1 or 2: the change was refused, and the caller must read that in the answer --
      drag-lint/apply-result/1 with "applied": false and the reason, from the lines the verb said (DRagLint.CLI.ApplyResult).
  cli-result is a safety net: a verb that answers must write its own document, and the test (area v280json28) fails an
  answering run that got it. }

interface

/// <summary>Starts holding stdout when the command line asks for a JSON answer.</summary>
/// <remarks>Reads ParamStr. Does nothing for lsp and serve (their stdout is the transport) and for --help. Call after
/// InstallOutputEncoding and before anything is written; EndJsonGuard must follow in every case.</remarks>
procedure BeginJsonGuard;

/// <summary>What the run said on stderr so far, for a verb whose own document names the reason of a refused change.</summary>
/// <returns>The lines; none unless the command line has --apply and asks for JSON.</returns>
function SaidOnStdErr: TArray<string>;

/// <summary>Writes the held stdout -- one JSON document, or nothing for a refused run without --apply -- and gives stdout back.</summary>
/// <param name="pCode">The command's exit code.</param>
/// <returns>pCode, or 3 when stdout does not take the answer.</returns>
/// <remarks>Harmless without BeginJsonGuard. Call after EndReadWatch, which writes into the held stdout.</remarks>
function EndJsonGuard(pCode: Integer): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DRagLint.Core.CliError,
  DRagLint.CLI.ApplyResult;

const
  HELD_BUFFER   = 65536;
  EXIT_FATAL    = 3;
  SCHEMA_RESULT = 'drag-lint/cli-result/1';
  SCHEMA_NOT_FOUND = 'drag-lint/not-found/1';

var
  GHeldFile  : string;   // '' = stdout is not held
  GHeldBuffer: TBytes;
  GRealOutput: TTextRec;
  GRealHandle: THandle;
  GStarted   : TDateTime;
  GApplies   : Boolean;  // --apply: a refused change gets a document
  GSaid      : TBytes;   // stderr of an --apply run, UTF-8
  GStdErrOut : Pointer;  // the InOutFunc of ErrOutput; nil = stderr is not listened to

function WantsJson: Boolean;
begin
  if MatchText(ParamStr(1), ['lsp', 'serve', 'help']) then Exit(False);
  Result:= False;
  for var I:= 1 to ParamCount do
  begin
    var Arg: string:= ParamStr(I);
    if MatchText(Arg, ['--help', '-h']) then Exit(False);
    if MatchText(Arg, ['--json', '--preview-json']) then Result:= True;
    if SameText(Arg, '--format') and MatchText(ParamStr(I + 1), ['json', 'sarif']) then Result:= True;
  end;
end;

function OnCommandLine(const pSwitch: string): Boolean;
begin
  for var I:= 1 to ParamCount do
    if SameText(ParamStr(I), pSwitch) then Exit(True);
  Result:= False;
end;

{ The InOutFunc of ErrOutput in an --apply run: keeps the text, then writes it as before. The text is UTF-8 here
  (DRagLint.Core.OutputEncoding re-encodes behind this call). Main thread only, as the refusal of a verb is. }
function ListeningOut(var t: TTextRec): Integer;
type
  TTextOut = function(var pText: TTextRec): Integer;
begin
  if (t.BufPos > 0) and (GetCurrentThreadId = MainThreadID) then
  begin
    var Old:= Length(GSaid);
    SetLength(GSaid, Old + Integer(t.BufPos));
    Move(t.BufPtr^, GSaid[Old], t.BufPos);
  end;
  Result:= TTextOut(GStdErrOut)(t);
end;

procedure ListenToStdErr;
begin
  GSaid:= nil;
  Flush(ErrOutput);
  GStdErrOut:= TTextRec(ErrOutput).InOutFunc;
  TTextRec(ErrOutput).InOutFunc:= @ListeningOut;
  TTextRec(ErrOutput).FlushFunc:= @ListeningOut;
end;

procedure StopListening;
begin
  if GStdErrOut = nil then Exit;
  Flush(ErrOutput);
  if TTextRec(ErrOutput).InOutFunc = @ListeningOut then
  begin
    TTextRec(ErrOutput).InOutFunc:= GStdErrOut;
    TTextRec(ErrOutput).FlushFunc:= GStdErrOut;
  end;
  GStdErrOut:= nil;
end;

function FilledLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var Line: string in pText.Split([#10]) do
    if Line.Trim <> '' then Result:= Result + [Line.TrimRight];
end;

function SaidOnStdErr: TArray<string>;
begin
  Result:= FilledLines(TEncoding.UTF8.GetString(GSaid));
end;

procedure BeginJsonGuard;
begin
  ClearLastCliError;
  if (GHeldFile <> '') or not WantsJson then Exit;
  GStarted:= Now;
  GHeldFile:= TPath.GetTempFileName;
  Flush(Output);
  Move(TTextRec(Output), GRealOutput, SizeOf(TTextRec));
  AssignFile(Output, GHeldFile, CP_UTF8);
  SetLength(GHeldBuffer, HELD_BUFFER);
  SetTextBuf(Output, GHeldBuffer[0], HELD_BUFFER);
  Rewrite(Output);
  { some verbs (repo describe) and child processes write to the std handle, not to Output: point it at the same file }
  GRealHandle:= GetStdHandle(STD_OUTPUT_HANDLE);
  SetHandleInformation(TTextRec(Output).Handle, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT);
  SetStdHandle(STD_OUTPUT_HANDLE, TTextRec(Output).Handle);
  { --preview-json writes nothing, whatever else is typed: its refusal is a refactor-preview/1 of the verb }
  GApplies:= OnCommandLine('--apply') and not OnCommandLine('--preview-json');
  if GApplies then ListenToStdErr;
end;

{ The index just after the bracket that closes the one at pOpen, or -1. Brackets inside strings do not count. }
function ClosingAfter(const pText: string; pOpen: Integer): Integer;
begin
  var Depth: Integer:= 0;
  var InString: Boolean:= False;
  var I: Integer:= pOpen;
  while I < pText.Length do
  begin
    var C: Char:= pText.Chars[I];
    if InString then
    begin
      if C = '\' then Inc(I)
      else if C = '"' then InString:= False;
    end
    else if C = '"' then InString:= True
    else if (C = '{') or (C = '[') then Inc(Depth)
    else if (C = '}') or (C = ']') then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(I + 1);
    end;
    Inc(I);
  end;
  Result:= -1;
end;

function ParsesAsJson(const pText: string): Boolean;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  Result:= Doc <> nil;
  Doc.Free;
end;

{ True when only blanks stand between pFrom and the end of its line. }
function EndsItsLine(const pText: string; pFrom: Integer): Boolean;
begin
  var I: Integer:= pFrom;
  while (I < pText.Length) and CharInSet(pText.Chars[I], [' ', #9, #13]) do Inc(I);
  Result:= (I >= pText.Length) or (pText.Chars[I] = #10);
end;

{ Finds the one JSON document in a text that may have lines for a person around it: an object or array that opens a line
  and closes a line. A second one means there is no single answer: False. pStart is 0-based. }
function FindJsonDocument(const pText: string; out pStart, pLength: Integer): Boolean;
begin
  Result:= False;
  pStart:= 0;
  pLength:= 0;
  var LineStart: Integer:= 0;
  while LineStart < pText.Length do
  begin
    var I: Integer:= LineStart;
    while (I < pText.Length) and CharInSet(pText.Chars[I], [' ', #9, #13, #$FEFF]) do Inc(I);
    var Next: Integer:= -1;
    if (I < pText.Length) and ((pText.Chars[I] = '{') or (pText.Chars[I] = '[')) then
    begin
      var Stop: Integer:= ClosingAfter(pText, I);
      if (Stop > 0) and EndsItsLine(pText, Stop) and ParsesAsJson(pText.Substring(I, Stop - I)) then
      begin
        if Result then Exit(False); { a second document }
        Result:= True;
        pStart:= I;
        pLength:= Stop - I;
        Next:= Stop;
      end;
    end;
    if Next < 0 then Next:= LineStart;
    var Feed: Integer:= pText.IndexOf(#10, Next);
    if Feed < 0 then Break;
    LineStart:= Feed + 1;
  end;
end;

procedure WriteNotes(const pText: string);
begin
  for var Line: string in FilledLines(pText) do Writeln(ErrOutput, Line);
end;

function FallbackDocument(const pText: string; pCode: Integer): string;
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  try
    { exit 0 / 1 with a message a verb wrote instead of an answer: "nothing found" }
    var NotFound: Boolean:= (LastCliErrorMessage <> '') and (LastCliErrorReason = '');
    Doc.AddPair('schema', if NotFound then SCHEMA_NOT_FOUND else SCHEMA_RESULT);
    if NotFound then Doc.AddPair('message', LastCliErrorMessage);
    Doc.AddPair('command', ParamStr(1));
    if NotFound and GApplies then Doc.AddPair('applied', TJSONBool.Create(False));
    Doc.AddPair('exit_code', TJSONNumber.Create(pCode));
    var Lines: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('lines', Lines);
    for var Line: string in FilledLines(pText) do Lines.Add(Line);
    Result:= Doc.ToJSON;
  finally
    Doc.Free;
  end;
end;

{ An --apply run that ended with exit 1 or 2 and has no document: refused, whatever the verb. "Nothing found" (exit 1 and
  a message, no error) keeps its own document. }
function RefusedApply(pCode: Integer): Boolean;
const
  EXIT_NOTHING_FOUND = 1;
  EXIT_REFUSED       = 2;
begin
  Result:= GApplies and ((pCode = EXIT_REFUSED) or
    ((pCode = EXIT_NOTHING_FOUND) and ((LastCliErrorMessage = '') or (LastCliErrorReason <> ''))));
end;

function RefusalDocument(const pText: string; pCode: Integer): string;
begin
  var Lines:= FilledLines(pText) + SaidOnStdErr;
  var Refusal:= RefusalOfLines(Lines, pCode);
  if LastCliErrorReason <> '' then { said as one JSON object on stderr }
  begin
    Refusal.Code  := LastCliErrorReason;
    Refusal.Reason:= LastCliErrorMessage;
  end;
  Result:= RefusedJson(ParamStr(1), Refusal, Lines, pCode);
end;
{ True when this run wrote what --output (--out, --report) names: the answer is there, not on stdout. A file an earlier
  run left does not count. }
function AnswerWentToFile: Boolean;
const
  STAMP_SLACK = 2 / SecsPerDay; { file times are coarser than Now }
begin
  Result:= False;
  for var I:= 1 to ParamCount - 1 do
    if MatchText(ParamStr(I), ['--output', '--out', '--report']) then
    begin
      var Target: string:= ParamStr(I + 1);
      var Written: TDateTime;
      if TFile.Exists(Target) then Written:= TFile.GetLastWriteTime(Target)
      else if TDirectory.Exists(Target) then Written:= TDirectory.GetLastWriteTime(Target)
      else Continue;
      if Written >= GStarted - STAMP_SLACK then Exit(True);
    end;
end;

function EndJsonGuard(pCode: Integer): Integer;
begin
  Result:= pCode;
  if GHeldFile = '' then Exit;
  StopListening;
  SetStdHandle(STD_OUTPUT_HANDLE, GRealHandle);
  CloseFile(Output);
  Move(GRealOutput, TTextRec(Output), SizeOf(TTextRec));
  var Held: string:= GHeldFile;
  GHeldFile:= '';
  var Text: string:= TFile.ReadAllText(Held, TEncoding.UTF8);
  TFile.Delete(Held);
  try
    var Start, Len: Integer;
    if FindJsonDocument(Text, Start, Len) then
    begin
      var Before: string:= Text.Substring(0, Start);
      var After : string:= Text.Substring(Start + Len);
      { a clean answer goes out byte for byte: some documents promise their line end (repo describe: one LF) }
      if (Before.Trim = '') and (After.Trim = '') then Write(Text)
      else
      begin
        WriteNotes(Before);
        WriteNotes(After);
        Writeln(Text.Substring(Start, Len));
      end;
    end
    else if RefusedApply(pCode) then
    begin
      WriteNotes(Text);
      Writeln(RefusalDocument(Text, pCode));
    end
    else if (pCode in [0, 1]) and not AnswerWentToFile then Writeln(FallbackDocument(Text, pCode))
    else WriteNotes(Text); { a usage error or refusal without --apply, or the answer is in the --output file: stdout stays empty }
    Flush(Output);
  except
    on E: EInOutError do
    begin
      Writeln(ErrOutput, 'FATAL: EInOutError: ', E.Message, ' (the answer could not be written to stdout)');
      Result:= EXIT_FATAL;
    end;
  end;
end;

initialization

finalization
  { A Halt inside a command (a stood-down index run) skips Run's finally block. }
  EndJsonGuard(System.ExitCode);

end.
