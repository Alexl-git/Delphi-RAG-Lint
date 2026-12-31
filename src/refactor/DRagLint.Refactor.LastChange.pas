unit DRagLint.Refactor.LastChange;

{ drag-lint 2.12, lane FMT312: the last change of a file, shared by the commands that rewrite source (format-method, lint --fix). Each write
  keeps the old bytes and a journal below %LOCALAPPDATA%, so nothing lies beside the source, and undo-change takes the newest one back. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.DfmWrite;

type
  /// <summary>A change that can be taken back.</summary>
  TKeptChange = record
    /// <summary>The file that remembers it.</summary>
    Journal: string;
    /// <summary>The old content of each file of the change, in the order of the outputs.</summary>
    Backups: TArray<string>;
  end;

  /// <summary>There is nothing to take back, or a file of the change was changed since. Nothing was written.</summary>
  ELastChange = class(Exception);

/// <summary>Keeps what is needed to take a change back.</summary>
/// <param name="pOutputs">The files with their old and new bytes; one change, also when it has several files.</param>
/// <returns>The backups; a backup never replaces an older one.</returns>
/// <remarks>May be called before the write: ForgetChange takes it off again when the write fails.</remarks>
function RememberChange(const pOutputs: TArray<TDfmwOutput>): TKeptChange;

/// <summary>Drops a remembered change that was not written. Its backups stay.</summary>
/// <param name="pChange">What RememberChange gave.</param>
procedure ForgetChange(const pChange: TKeptChange);

/// <summary>Reads files that another routine is about to rewrite.</summary>
/// <param name="pFiles">The files; one that is not there or named twice is left out.</param>
/// <returns>Their old bytes, for RememberWhatChanged.</returns>
function FilesBefore(const pFiles: TArray<string>): TArray<TDfmwOutput>;

/// <summary>Remembers as one change every file that has other bytes now; none when none has.</summary>
/// <param name="pBefore">The answer of FilesBefore.</param>
procedure RememberWhatChanged(const pBefore: TArray<TDfmwOutput>);

/// <summary>RememberWhatChanged for a change that is written already: a store that cannot be written costs the undo, not the
/// change, so the reason is a note on stderr.</summary>
/// <param name="pBefore">The answer of FilesBefore.</param>
procedure KeepForUndo(const pBefore: TArray<TDfmwOutput>);

/// <summary>Takes the last change of a file back; called again, the one before it.</summary>
/// <param name="pFileName">The file.</param>
/// <param name="pBackup">The backup whose bytes the file has again.</param>
/// <returns>Every file of the change; all of them have their old bytes.</returns>
/// <exception cref="ELastChange">There is no change to take back, or a file of it was changed since. Nothing was written.</exception>
function TakeBackLastChange(const pFileName: string; out pBackup: string): TArray<string>;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Hash,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Core.BackupFile,
  DRagLint.Core.ContextDefaults,
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  DRagLint.Refactor.UndoJournal;

const
  STORE_FOLDER = 'last-change';
  { another store, for tests: a test must not fill the one of the user }
  STORE_ENV = 'DRAGLINT_LAST_CHANGE_DIR';
  SCHEMA = 'last-change/1';
  JOURNAL_EXTENSION = '.json';
  { sorts by time; the process id keeps two programs apart }
  JOURNAL_NAME = 'yyyymmdd-hhnnsszzz';
  FILE_ID_LENGTH = 12;

function StoreFolder: string;
begin
  Result:= System.SysUtils.GetEnvironmentVariable(STORE_ENV);
  if Result = '' then
    Result:= TPath.Combine(DragLintLocalDataDir, STORE_FOLDER);
end;

{ One folder per file. The name of the backup is made by KeepBackup, as beside a source: File.pas.bak, File.pas.2.bak. }
function KeepOldBytes(const pOutput: TDfmwOutput): string;
begin
  var FileName:= if pOutput.WasFile = '' then pOutput.FileName else pOutput.WasFile;
  var Id:= THashSHA2.GetHashString(ExpandFileName(FileName).ToLower).Substring(0, FILE_ID_LENGTH);
  var Folder:= TPath.Combine(StoreFolder, ExtractFileName(FileName) + '-' + Id);
  CreateFolderIfMissing(Folder);
  Result:= KeepBackup(TPath.Combine(Folder, ExtractFileName(FileName)), pOutput.OldBytes);
end;

{ Never the name of an older journal, also with two changes in one millisecond. }
function NewJournal: string;
begin
  var Stem:= TPath.Combine(StoreFolder, FormatDateTime(JOURNAL_NAME, Now) + Format('-%.10u-', [GetCurrentProcessId]));
  var Number:= 0;
  repeat
    Result:= Stem + Number.ToString + JOURNAL_EXTENSION;
    Inc(Number);
  until not TFile.Exists(Result);
end;

function RememberChange(const pOutputs: TArray<TDfmwOutput>): TKeptChange;
begin
  Result:= Default(TKeptChange);
  for var Output in pOutputs do
    Result.Backups:= Result.Backups + [KeepOldBytes(Output)];
  Result.Journal:= NewJournal;
  WriteUndoJournal(Result.Journal, SCHEMA, pOutputs, Result.Backups);
end;

procedure ForgetChange(const pChange: TKeptChange);
begin
  TFile.Delete(pChange.Journal);
end;

function FilesBefore(const pFiles: TArray<string>): TArray<TDfmwOutput>;
begin
  Result:= nil;
  var Seen:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  try
    for var FileName in pFiles do
    begin
      if not TFile.Exists(FileName) or not Seen.TryAdd(ExpandFileName(FileName), True) then
        Continue;
      var Output:= Default(TDfmwOutput);
      Output.FileName:= ExpandFileName(FileName);
      Output.OldBytes:= TSourceFile.ReadAllBytes(FileName);
      Result:= Result + [Output];
    end;
  finally
    Seen.Free;
  end;
end;

function SameBytes(const pLeft, pRight: TBytes): Boolean;
begin
  Result:= (Length(pLeft) = Length(pRight)) and ((pLeft = nil) or CompareMem(@pLeft[0], @pRight[0], Length(pLeft)));
end;

procedure RememberWhatChanged(const pBefore: TArray<TDfmwOutput>);
begin
  var Changed: TArray<TDfmwOutput>:= nil;
  for var Output in pBefore do
  begin
    var Now:= Output;
    Now.NewBytes:= TSourceFile.ReadAllBytes(Output.FileName);
    if not SameBytes(Now.OldBytes, Now.NewBytes) then
      Changed:= Changed + [Now];
  end;
  if Changed <> nil then
    RememberChange(Changed);
end;

procedure KeepForUndo(const pBefore: TArray<TDfmwOutput>);
begin
  try
    RememberWhatChanged(pBefore);
  except
    on E: Exception do
      Writeln(ErrOutput, 'drag-lint: note: undo-change will not know this change: ', E.Message);
  end;
end;

{ The newest journal that names the file; '' = none. }
function JournalOf(const pFileName: string; out pBackup: string): string;
begin
  Result:= '';
  var Journals: TArray<string>:= if TDirectory.Exists(StoreFolder) then TDirectory.GetFiles(StoreFolder, '*' + JOURNAL_EXTENSION) else nil;
  TArray.Sort<string>(Journals, TIStringComparer.Ordinal);
  for var I:= High(Journals) downto 0 do
  begin
    pBackup:= BackupInJournal(Journals[I], pFileName);
    if pBackup <> '' then
      Exit(Journals[I]);
  end;
end;

function TakeBackLastChange(const pFileName: string; out pBackup: string): TArray<string>;
begin
  var Journal:= JournalOf(ExpandFileName(pFileName), pBackup);
  if Journal = '' then
    raise ELastChange.CreateFmt('there is no change of %s to take back', [pFileName]);
  try
    Result:= UndoFromJournal(Journal, SCHEMA, ubNone);
  except
    on E: Exception do
      Exception.RaiseOuterException(ELastChange.Create(E.Message));
  end;
end;

end.
