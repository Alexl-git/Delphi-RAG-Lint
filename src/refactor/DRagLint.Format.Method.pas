unit DRagLint.Format.Method;

{ drag-lint 2.12, lane FMT312: formats one method of a unit. The work is done by YADF2.exe, a program of its own under the MPL-2.0 that lies
  in the folder yadf2 beside the engine; this unit is its client (docs\PROTOCOL.md there), turns its refusals into plain words, writes
  the unit and takes a write back. No source of YADF2 is part of drag-lint. }

interface

uses
  System.SysUtils;

type
  /// <summary>The formatter is missing, broken or refuses the command line, or the unit cannot be written. Nothing was written.</summary>
  EFormatMethod = class(Exception);

  /// <summary>What the formatter answered.</summary>
  TMethodFormatKind = (
    /// <summary>The method gets another text.</summary>
    mfChange,
    /// <summary>The method has this form already.</summary>
    mfSame,
    /// <summary>The method was not formatted; Reason and Message say why.</summary>
    mfRefused);

  /// <summary>One question to the formatter.</summary>
  TMethodFormatRequest = record
    /// <summary>The unit; it is only read.</summary>
    FileName: string;
    /// <summary>The name the unit really has, when FileName is a copy of an editor buffer: the search for yadf.ini starts there. '' = FileName.</summary>
    RealName: string;
    /// <summary>1-based line inside the method; 0 = by name or by range.</summary>
    Line: Integer;
    /// <summary>Name of the method (TFoo.Bar, TFoo.Bar#2), used when Line is 0.</summary>
    QName: string;
    /// <summary>First and last line of a selection (12-20), used when Line is 0 and QName is ''.</summary>
    Range: string;
    /// <summary>An options file that wins over every other one; '' = none.</summary>
    IniFile: string;
    /// <summary>True: no yadf.ini of the user counts, only the options that come with drag-lint.</summary>
    OwnOptionsOnly: Boolean;
    /// <summary>YADF2.exe; '' = the one beside the engine.</summary>
    Formatter: string;
  end;

  /// <summary>The answer. Offsets count bytes from 0, lines from 1; both belong to the unit as it was read.</summary>
  TMethodFormatAnswer = record
    Kind: TMethodFormatKind;
    /// <summary>The unit that was read.</summary>
    FileName: string;
    /// <summary>First byte of the method, and the first byte behind it. 0 for a refusal, like the two lines.</summary>
    StartByte: Integer;
    EndByte: Integer;
    LineStart: Integer;
    LineEnd: Integer;
    /// <summary>The method as it is, and as it would be; the same text for mfSame.</summary>
    Before: string;
    After: string;
    /// <summary>The whole unit before and after, byte for byte; NewBytes only for mfChange.</summary>
    OldBytes: TBytes;
    NewBytes: TBytes;
    /// <summary>The short name of a refusal (not-found, parse-error-in-range); '' otherwise.</summary>
    Reason: string;
    /// <summary>The refusal in plain words: what is wrong and what helps.</summary>
    Message: string;
  end;

/// <summary>The formatter that comes with the engine.</summary>
/// <returns>The path `yadf2\YADF2.exe` in the folder of this program; the file need not exist.</returns>
function BundledMethodFormatter: string;

/// <summary>Asks how a method would look. Writes nothing.</summary>
/// <param name="pRequest">The unit and the method.</param>
/// <returns>The new text, that nothing changes, or a refusal.</returns>
/// <exception cref="EFormatMethod">There is no formatter, it did not answer as agreed, or an options file cannot be read.</exception>
function AskMethodFormat(const pRequest: TMethodFormatRequest): TMethodFormatAnswer;

/// <summary>A refusal in plain words.</summary>
/// <param name="pReason">The id of the protocol.</param>
/// <param name="pDetail">The text of the formatter; it follows in brackets.</param>
/// <returns>What is wrong and what the user can do. An unknown id gives the text of the formatter.</returns>
function RefusalInWords(const pReason, pDetail: string): string;

/// <summary>The folder that keeps the backups when the user names none.</summary>
/// <returns>`%LOCALAPPDATA%\drag-lint\format-method`; need not exist.</returns>
function DefaultBackupFolder: string;

/// <summary>Writes the new text into the unit.</summary>
/// <param name="pAnswer">An mfChange.</param>
/// <param name="pBackupFolder">The folder of the backups.</param>
/// <returns>The backup: the whole unit as it was. Its name is new every time.</returns>
/// <exception cref="EFormatMethod">The unit was changed since the question, or cannot be written; it has its old bytes.</exception>
function ApplyMethodFormat(const pAnswer: TMethodFormatAnswer; const pBackupFolder: string): string;

/// <summary>Takes the last write to a unit back; called again, the one before it.</summary>
/// <param name="pFileName">The unit.</param>
/// <param name="pBackupFolder">The folder ApplyMethodFormat was given.</param>
/// <returns>The backup whose bytes the unit has again.</returns>
/// <exception cref="EFormatMethod">There is nothing to take back, or the unit was changed since. Nothing was written.</exception>
function UndoMethodFormat(const pFileName, pBackupFolder: string): string;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Hash,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Core.ContextDefaults,
  DRagLint.Core.Encoding,
  DRagLint.Core.JobObject,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.Refactor.UndoJournal;

type
  TWords = record
    Reason: string;
    Text: string;
  end;

const
  FORMATTER_FOLDER = 'yadf2';
  FORMATTER_FILE = 'YADF2.exe';
  DEFAULTS_FILE = 'method-defaults.ini';
  BACKUP_FOLDER = 'format-method';
  SCHEMA = 'format-method-undo/1';
  JOURNAL_EXTENSION = '.json';
  RUN_NAME = '%.6d';
  UNIT_ID_LENGTH = 12;
  LINE_FEED = 10;
  TIMEOUT_MS = 180000; { 20,000 lines take about 20 s on a machine that is busy with other work }
  WAIT_AFTER_ANSWER_MS = 5000;
  PIPE_BUFFER = 65536;
  EXIT_ANSWER_MAX = 1;
  EXIT_NO_GRAMMAR = 4;

  WORDS: array[0..12] of TWords = (
    (Reason: 'not-found'; Text: 'There is no method with a body here. Put the cursor between the header of a method and its last end; a declaration in a class, the space between two methods and the main block of a program cannot be formatted.'),
    (Reason: 'ambiguous-qname'; Text: 'Several methods have this name. Choose one by a line inside it.'),
    (Reason: 'ambiguous-ifdef-range'; Text: 'This method is written several times in different $IFDEF branches. Choose one by a line inside it.'),
    (Reason: 'range-spans-routines'; Text: 'The lines belong to more than one method. Choose lines of one method.'),
    (Reason: 'range-crosses-conditional'; Text: 'The method begins in one $IFDEF branch and ends in another, so there is no single text to format.'),
    (Reason: 'parse-error-in-range'; Text: 'The method has a syntax error, or a form of code the formatter cannot read. Compile the unit; when it compiles, this method has to stay as it is.'),
    (Reason: 'range-not-on-token-boundary'; Text: 'The begin or the end of the method was not found exactly, so nothing was changed.'),
    (Reason: 'lexer-tree-disagree'; Text: 'Two readings of the method do not agree, so nothing was changed.'),
    (Reason: 'guard-tokens'; Text: 'The new text would not have had exactly the same code and comments, or the formatter cannot handle this unit. Nothing was changed.'),
    (Reason: 'guard-region'; Text: 'The change would have reached code outside the method. Nothing was changed.'),
    (Reason: 'guard-errors'; Text: 'The unit would have had more syntax errors than before. Nothing was changed.'),
    (Reason: 'guard-idempotence'; Text: 'Formatting this method twice would give two different texts, so the result is not certain. Nothing was changed.'),
    (Reason: 'encoding'; Text: 'The characters of this unit cannot be read and written back without a loss (a damaged character, or UTF-16). Save the unit as ANSI or UTF-8 first.'));

function BundledMethodFormatter: string;
begin
  Result:= TPath.Combine(TPath.Combine(ExtractFilePath(ParamStr(0)), FORMATTER_FOLDER), FORMATTER_FILE);
end;

function DefaultBackupFolder: string;
begin
  Result:= TPath.Combine(DragLintLocalDataDir, BACKUP_FOLDER);
end;

function RefusalInWords(const pReason, pDetail: string): string;
begin
  for var Entry in WORDS do
    if Entry.Reason = pReason then
      Exit(Entry.Text + if pDetail = '' then '' else ' (' + pDetail + ')');
  Result:= pDetail;
end;

{ ---------- the program ---------- }

{ Reads a pipe to its end on a thread of its own, so that neither a full pipe nor a formatter that hangs stops this program. }
type
  TPipeReader = class(TThread)
  strict private
    FPipe: THandle;
    FData: TBytesStream;
  protected
    procedure Execute; override;
  public
    constructor Create(pPipe: THandle);
    destructor Destroy; override;
    function Bytes: TBytes;
  end;

constructor TPipeReader.Create(pPipe: THandle);
begin
  FPipe:= pPipe;
  FData:= TBytesStream.Create;
  inherited Create(False);
end;

destructor TPipeReader.Destroy;
begin
  inherited; { waits for the end }
  FData.Free;
end;

procedure TPipeReader.Execute;
begin
  var Buffer: TBytes;
  SetLength(Buffer, PIPE_BUFFER);
  var Got: DWORD:= 0;
  while ReadFile(FPipe, Buffer[0], PIPE_BUFFER, Got, nil) and (Got > 0) do
    FData.WriteBuffer(Buffer[0], Got);
end;

function TPipeReader.Bytes: TBytes;
begin
  WaitFor;
  Result:= Copy(FData.Bytes, 0, FData.Size);
end;

procedure MakePipe(out pRead, pWrite: THandle);
begin
  var Security:= Default(TSecurityAttributes);
  Security.nLength:= SizeOf(Security);
  Security.bInheritHandle:= True;
  if not CreatePipe(pRead, pWrite, @Security, 0) then
    RaiseLastOSError;
  SetHandleInformation(pRead, HANDLE_FLAG_INHERIT, 0);
end;

{ Runs the formatter; the answer is bytes, because the text of the method has the encoding of the unit. }
function RunFormatter(const pExe, pArguments: string; out pAnswer: TBytes; out pErrors: string): Integer;
var
  AnswerRead, AnswerWrite, ErrorRead, ErrorWrite: THandle;
  Process: TProcessInformation;
  ExitCode: DWORD;
begin
  MakePipe(AnswerRead, AnswerWrite);
  MakePipe(ErrorRead, ErrorWrite);
  var Startup:= Default(TStartupInfo);
  Startup.cb:= SizeOf(Startup);
  Startup.dwFlags:= STARTF_USESTDHANDLES;
  Startup.hStdOutput:= AnswerWrite;
  Startup.hStdError:= ErrorWrite;
  var Command:= '"' + pExe + '" ' + pArguments;
  UniqueString(Command);
  var Started:= CreateProcessOwnHandles(nil, PChar(Command), CREATE_NO_WINDOW, Startup, Process);
  var Error:= GetLastError;
  CloseHandle(AnswerWrite);
  CloseHandle(ErrorWrite);
  try
    if not Started then
      raise EFormatMethod.CreateFmt('%s could not be started: %s', [pExe, SysErrorMessage(Error)]);
    AssignToDragLintJob(Process.hProcess);
    var Answer:= TPipeReader.Create(AnswerRead);
    var Errors:= TPipeReader.Create(ErrorRead);
    try
      if WaitForSingleObject(Process.hProcess, TIMEOUT_MS) <> WAIT_OBJECT_0 then
      begin
        TerminateProcess(Process.hProcess, 1);
        WaitForSingleObject(Process.hProcess, WAIT_AFTER_ANSWER_MS);
        raise EFormatMethod.CreateFmt('the formatter did not answer within %d seconds and was ended', [TIMEOUT_MS div MSecsPerSec]);
      end;
      pAnswer:= Answer.Bytes;
      pErrors:= Trim(TEncoding.ASCII.GetString(Errors.Bytes));
      Result:= if GetExitCodeProcess(Process.hProcess, ExitCode) then Integer(ExitCode) else -1;
    finally
      Errors.Free;
      Answer.Free;
      CloseHandle(Process.hThread);
      CloseHandle(Process.hProcess);
    end;
  finally
    CloseHandle(AnswerRead);
    CloseHandle(ErrorRead);
  end;
end;

function Quoted(const pValue: string): string;
begin
  if pValue.Contains('"') then
    raise EFormatMethod.Create('a quote is not allowed in ' + pValue);
  Result:= '"' + pValue + '"';
end;

function ArgumentsOf(const pRequest: TMethodFormatRequest; const pDefaults: string): string;
begin
  Result:= 'format --in ' + Quoted(pRequest.FileName);
  if pRequest.RealName <> '' then
    Result:= Result + ' --file-name ' + Quoted(pRequest.RealName);
  Result:= Result + if pRequest.Line > 0 then ' --line ' + pRequest.Line.ToString
    else if pRequest.QName <> '' then ' --qname ' + Quoted(pRequest.QName)
    else ' --range ' + Quoted(pRequest.Range);
  if pRequest.IniFile <> '' then
    Result:= Result + ' --ini ' + Quoted(pRequest.IniFile)
  else if TFile.Exists(pDefaults) then
    Result:= Result + (if pRequest.OwnOptionsOnly then ' --ini ' else ' --default-ini ') + Quoted(pDefaults)
  else if pRequest.OwnOptionsOnly then
    Result:= Result + ' --no-ini';
end;

{ ---------- the answer ---------- }

function TextOf(const pUnit: TBytes; const pBytes: TBytes): string;
begin
  var Bom:= 0;
  Result:= TSourceFile.EncodingOf(pUnit, Bom).GetString(pBytes);
end;

function NumberAt(const pParts: TArray<string>; pIndex: Integer): Integer;
begin
  if (pIndex > High(pParts)) or not TryStrToInt(pParts[pIndex], Result) then
    raise EFormatMethod.Create('the formatter gave an answer that cannot be read: ' + string.Join(' ', pParts));
end;

{ EDIT start end first-line last-line length + the new bytes; NOCHANGE start end first-line last-line; DECLINE reason text. }
procedure ReadAnswer(const pBytes: TBytes; var pAnswer: TMethodFormatAnswer);
const
  WORD_EDIT = 'EDIT';
  WORD_SAME = 'NOCHANGE';
  WORD_REFUSED = 'DECLINE';
  AT_START = 1;
  AT_END = 2;
  AT_FIRST_LINE = 3;
  AT_LAST_LINE = 4;
  AT_LENGTH = 5;
begin
  var LineLength:= TArray.IndexOf<Byte>(pBytes, LINE_FEED);
  if LineLength < 0 then
    raise EFormatMethod.Create('the formatter gave no answer');
  var Line:= TEncoding.ASCII.GetString(pBytes, 0, LineLength);
  var Parts:= Line.Split([' ']);
  if Parts[0] = WORD_REFUSED then
  begin
    pAnswer.Kind:= mfRefused;
    pAnswer.Reason:= if Length(Parts) > 1 then Parts[1] else '';
    pAnswer.Message:= RefusalInWords(pAnswer.Reason, Line.Substring(Length(WORD_REFUSED) + Length(pAnswer.Reason) + 2));
    Exit;
  end;
  if (Parts[0] <> WORD_EDIT) and (Parts[0] <> WORD_SAME) then
    raise EFormatMethod.Create('the formatter gave an answer that cannot be read: ' + Line);
  pAnswer.StartByte:= NumberAt(Parts, AT_START);
  pAnswer.EndByte:= NumberAt(Parts, AT_END);
  pAnswer.LineStart:= NumberAt(Parts, AT_FIRST_LINE);
  pAnswer.LineEnd:= NumberAt(Parts, AT_LAST_LINE);
  if (pAnswer.StartByte < 0) or (pAnswer.EndByte < pAnswer.StartByte) or (pAnswer.EndByte > Length(pAnswer.OldBytes)) then
    raise EFormatMethod.Create('the unit was changed while it was formatted; try again');
  pAnswer.Before:= TextOf(pAnswer.OldBytes, Copy(pAnswer.OldBytes, pAnswer.StartByte, pAnswer.EndByte - pAnswer.StartByte));
  pAnswer.After:= pAnswer.Before;
  pAnswer.Kind:= mfSame;
  if Parts[0] = WORD_SAME then
    Exit;
  pAnswer.Kind:= mfChange;
  var NewText:= Copy(pBytes, LineLength + 1, MaxInt);
  if Length(NewText) <> NumberAt(Parts, AT_LENGTH) then
    raise EFormatMethod.Create('the answer of the formatter was cut off');
  pAnswer.After:= TextOf(pAnswer.OldBytes, NewText);
  pAnswer.NewBytes:= Copy(pAnswer.OldBytes, 0, pAnswer.StartByte) + NewText + Copy(pAnswer.OldBytes, pAnswer.EndByte, MaxInt);
end;

function SameBytes(const pLeft, pRight: TBytes): Boolean;
begin
  Result:= (Length(pLeft) = Length(pRight)) and ((pLeft = nil) or CompareMem(@pLeft[0], @pRight[0], Length(pLeft)));
end;

function AskMethodFormat(const pRequest: TMethodFormatRequest): TMethodFormatAnswer;
var
  Answer: TBytes;
  Errors: string;
begin
  Result:= Default(TMethodFormatAnswer);
  Result.FileName:= pRequest.FileName;
  var Exe:= if pRequest.Formatter <> '' then pRequest.Formatter else BundledMethodFormatter;
  if not TFile.Exists(Exe) then
    raise EFormatMethod.CreateFmt('the formatter for methods is not there: %s. It comes with drag-lint; install drag-lint again or copy the folder %s beside drag-lint.exe.', [Exe, FORMATTER_FOLDER]);
  Result.OldBytes:= TSourceFile.ReadAllBytes(pRequest.FileName);
  var ExitCode:= RunFormatter(Exe, ArgumentsOf(pRequest, TPath.Combine(ExtractFilePath(Exe), DEFAULTS_FILE)), Answer, Errors);
  if ExitCode = EXIT_NO_GRAMMAR then
    raise EFormatMethod.CreateFmt('the folder %s is not complete: %s', [ExtractFilePath(Exe), Errors]);
  if (ExitCode < 0) or (ExitCode > EXIT_ANSWER_MAX) then
    raise EFormatMethod.CreateFmt('the formatter failed (exit %d): %s', [ExitCode, Errors]);
  if not SameBytes(Result.OldBytes, TSourceFile.ReadAllBytes(pRequest.FileName)) then
    raise EFormatMethod.Create('the unit was changed while it was formatted; try again');
  ReadAnswer(Answer, Result);
end;

{ ---------- write and take back ---------- }

{ One folder per unit: the runs of a unit are numbered in it. }
function RunsOf(const pFileName, pBackupFolder: string): string;
begin
  var Id:= THashSHA2.GetHashString(ExpandFileName(pFileName).ToLower).Substring(0, UNIT_ID_LENGTH);
  Result:= TPath.Combine(pBackupFolder, ExtractFileName(pFileName) + '-' + Id);
end;

{ The numbers of the runs that can be taken back; the newest is the last. }
function JournalsIn(const pFolder: string): TArray<string>;
begin
  Result:= if TDirectory.Exists(pFolder) then TDirectory.GetFiles(pFolder, '*' + JOURNAL_EXTENSION) else nil;
  TArray.Sort<string>(Result, TIStringComparer.Ordinal);
end;

{ Creates the backup under a number no file has; CREATE_NEW never opens an existing one. }
function NewBackup(const pFolder, pUnitName: string; const pBytes: TBytes): string;
begin
  TDirectory.CreateDirectory(pFolder);
  var Number:= Length(TDirectory.GetFiles(pFolder, '*-' + pUnitName));
  repeat
    Inc(Number);
    Result:= TPath.Combine(pFolder, Format(RUN_NAME, [Number]) + '-' + pUnitName);
  until not TFile.Exists(Result);
  var Handle:= CreateFile(PChar(Result), GENERIC_WRITE, 0, nil, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0);
  if Handle = INVALID_HANDLE_VALUE then
    raise EFormatMethod.CreateFmt('the backup %s cannot be written: %s', [Result, SysErrorMessage(GetLastError)]);
  var Stream:= THandleStream.Create(Handle);
  try
    if pBytes <> nil then
      Stream.WriteBuffer(pBytes[0], Length(pBytes));
  finally
    Stream.Free;
    CloseHandle(Handle);
  end;
end;

function JournalOf(const pBackup: string): string;
begin
  Result:= TPath.Combine(ExtractFilePath(pBackup), ExtractFileName(pBackup).Split(['-'])[0] + JOURNAL_EXTENSION);
end;

function ApplyMethodFormat(const pAnswer: TMethodFormatAnswer; const pBackupFolder: string): string;
begin
  var Output: TDfmwOutput;
  Output.FileName:= pAnswer.FileName;
  Output.OldBytes:= pAnswer.OldBytes;
  Output.NewBytes:= pAnswer.NewBytes;
  try
    Result:= NewBackup(RunsOf(pAnswer.FileName, pBackupFolder), ExtractFileName(pAnswer.FileName), pAnswer.OldBytes);
    { the journal first: a write without one could not be taken back }
    WriteUndoJournal(JournalOf(Result), SCHEMA, [Output], [Result]);
    try
      ReplaceOutputs([Output], [Result]);
    except
      TFile.Delete(JournalOf(Result));
      raise;
    end;
  except
    on E: EFormatMethod do
      raise;
    on E: Exception do
      Exception.RaiseOuterException(EFormatMethod.Create('nothing was written: ' + E.Message));
  end;
end;

function UndoMethodFormat(const pFileName, pBackupFolder: string): string;
begin
  var Journals:= JournalsIn(RunsOf(pFileName, pBackupFolder));
  if Journals = nil then
    raise EFormatMethod.CreateFmt('there is no formatting of %s to take back', [pFileName]);
  var Journal:= Journals[High(Journals)];
  try
    UndoFromJournal(Journal, SCHEMA, ubNone);
  except
    on E: Exception do
      Exception.RaiseOuterException(EFormatMethod.Create(E.Message));
  end;
  Result:= TPath.ChangeExtension(Journal, '') + '-' + ExtractFileName(pFileName);
end;

end.
