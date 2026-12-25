unit DRagLint.CLI.JsonGuard;

{ 2.8 JSON28: under --json (also --preview-json, --format json|sarif) stdout is exactly one JSON document, whatever the verb
  does. The one place that holds it: stdout is kept in a temporary file until the command ends.
    * it is one document           -> written as it is;
    * lines for a person around it -> the lines go to stderr, the document to stdout;
    * no document, exit 0 or 1     -> drag-lint/not-found/1 when the verb said on stderr why it has no answer (the
      answer of "nothing found"), else drag-lint/cli-result/1 with the lines in "lines";
    * no document, exit 2 and up   -> drag-lint/cli-error/1 (a usage error, a refusal, a fatal).
  The two fallback documents are a safety net for errors: a verb that answers must write its own document, and the test
  (area v280json28) fails an answering run that got one of them. }

interface

/// <summary>Starts holding stdout when the command line asks for a JSON answer.</summary>
/// <remarks>Reads ParamStr. Does nothing for lsp and serve (their stdout is the transport) and for --help. Call after
/// InstallOutputEncoding and before anything is written; EndJsonGuard must follow in every case.</remarks>
procedure BeginJsonGuard;

/// <summary>Writes the held stdout as one JSON document and gives stdout back.</summary>
/// <param name="pCode">The command's exit code.</param>
/// <returns>pCode, or 3 when stdout was closed by its reader.</returns>
/// <remarks>Harmless without BeginJsonGuard. Call after EndReadWatch, which writes into the held stdout.</remarks>
function EndJsonGuard(pCode: Integer): Integer;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DRagLint.Core.CliError;

const
  HELD_BUFFER   = 65536;
  EXIT_REFUSED  = 2;
  EXIT_FATAL    = 3;
  SCHEMA_ERROR  = 'drag-lint/cli-error/1';
  SCHEMA_RESULT = 'drag-lint/cli-result/1';
  SCHEMA_NOT_FOUND = 'drag-lint/not-found/1';

var
  GHeldFile  : string;   // '' = stdout is not held
  GHeldBuffer: TBytes;
  GRealOutput: TTextRec;
  GRealHandle: THandle;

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

procedure BeginJsonGuard;
begin
  ClearLastCliError;
  if (GHeldFile <> '') or not WantsJson then Exit;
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
  for var Line: string in pText.Split([#10]) do
    if Line.Trim <> '' then Writeln(ErrOutput, Line.TrimRight);
end;

function FallbackDocument(const pText: string; pCode: Integer): string;
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  try
    var Failed: Boolean:= (pCode <> 0) and (pCode <> 1);
    { exit 0 / 1 with a message a verb wrote instead of an answer: "nothing found" }
    var NotFound: Boolean:= not Failed and (LastCliErrorMessage <> '') and (LastCliErrorReason = '');
    Doc.AddPair('schema', if Failed then SCHEMA_ERROR else if NotFound then SCHEMA_NOT_FOUND else SCHEMA_RESULT);
    if NotFound then Doc.AddPair('message', LastCliErrorMessage);
    Doc.AddPair('command', ParamStr(1));
    Doc.AddPair('exit_code', TJSONNumber.Create(pCode));
    if Failed then
    begin
      Doc.AddPair('error', if LastCliErrorReason <> '' then LastCliErrorReason else if pCode = EXIT_REFUSED then 'refused' else 'failed');
      Doc.AddPair('message', if LastCliErrorMessage <> '' then LastCliErrorMessage
        else 'The command gave no answer; stderr and "lines" say why.');
    end;
    var Lines: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('lines', Lines);
    for var Line: string in pText.Split([#10]) do
      if Line.Trim <> '' then Lines.Add(Line.TrimRight);
    Result:= Doc.ToJSON;
  finally
    Doc.Free;
  end;
end;

function EndJsonGuard(pCode: Integer): Integer;
begin
  Result:= pCode;
  if GHeldFile = '' then Exit;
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
    else
      Writeln(FallbackDocument(Text, pCode));
    Flush(Output);
  except
    on E: EInOutError do
    begin
      Writeln(ErrOutput, 'FATAL: EInOutError: ', E.Message, ' (stdout was closed by its reader before the run ended)');
      Result:= EXIT_FATAL;
    end;
  end;
end;

initialization

finalization
  { A Halt inside a command (a stood-down index run) skips Run's finally block. }
  EndJsonGuard(System.ExitCode);

end.
