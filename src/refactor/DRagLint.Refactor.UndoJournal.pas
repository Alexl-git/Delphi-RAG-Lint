unit DRagLint.Refactor.UndoJournal;

{ drag-lint 2.11, lane STYLE311: the file with which a command takes its last run back. Taken out of DRagLint.Refactor.FormRealignApply, so that
  form-realign and form-colours share it. The journal names every written file, its backup and the hash of what was written. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.DfmWrite;

type
  /// <summary>The run cannot be taken back; the message names the file and the reason. Nothing was written.</summary>
  EUndoJournal = class(Exception);

  /// <summary>What UndoFromJournal keeps of the content it takes away.</summary>
  TUndoBackup = (
    /// <summary>A backup beside each file.</summary>
    ubBeside,
    /// <summary>Nothing: the caller keeps its own copies.</summary>
    ubNone);

/// <summary>The outputs that put the old bytes back.</summary>
/// <param name="pOutputs">What was written.</param>
/// <returns>The same files with old and new changed over.</returns>
function ReversedOutputs(const pOutputs: TArray<TDfmwOutput>): TArray<TDfmwOutput>;

/// <summary>Remembers a run.</summary>
/// <param name="pJournal">The file to write; an older one is replaced.</param>
/// <param name="pSchema">The name of the format, one per command.</param>
/// <param name="pOutputs">What was written.</param>
/// <param name="pBackups">The backup of each, in the same order.</param>
procedure WriteUndoJournal(const pJournal, pSchema: string; const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);

/// <summary>Gives the files of the run their old bytes, all or none, and removes the journal.</summary>
/// <param name="pJournal">The file WriteUndoJournal wrote.</param>
/// <param name="pSchema">The name of the format.</param>
/// <param name="pBackup">What is kept of the content that goes.</param>
/// <returns>The files; one that a rename of its unit moved has its old path again.</returns>
/// <exception cref="EUndoJournal">There is no such run, a backup is missing, a file was changed since, or a new file has the old name.</exception>
/// <exception cref="EDfmWriteError">A file is held by another program.</exception>
function UndoFromJournal(const pJournal, pSchema: string; pBackup: TUndoBackup = ubBeside): TArray<string>;

/// <summary>The backup of one file in a journal.</summary>
/// <param name="pJournal">The file WriteUndoJournal wrote.</param>
/// <param name="pFileName">The full path of the file, in any case; of a file that was renamed, the new or the old one.</param>
/// <returns>The path of the backup; '' when the journal does not name the file, or cannot be read.</returns>
function BackupInJournal(const pJournal, pFileName: string): string;

implementation

uses
  System.Classes,
  System.Hash,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile;

const
  JSON_INDENT = 2;
  { the path of a file before the run, when the run gave it another name }
  KEY_WAS = 'was';

function HashOf(const pBytes: TBytes): string;
begin
  var Hash:= THashSHA2.Create;
  Hash.Update(pBytes);
  Result:= Hash.HashAsString;
end;

function ReversedOutputs(const pOutputs: TArray<TDfmwOutput>): TArray<TDfmwOutput>;
begin
  Result:= nil;
  for var Output in pOutputs do
  begin
    var Back:= Output;
    Back.OldBytes:= Output.NewBytes;
    Back.NewBytes:= Output.OldBytes;
    Result:= Result + [Back];
  end;
end;

procedure WriteUndoJournal(const pJournal, pSchema: string; const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);
begin
  var Root:= TJSONObject.Create;
  try
    var Files:= TJSONArray.Create;
    Root.AddPair('schema', pSchema).AddPair('files', Files);
    for var I:= 0 to High(pOutputs) do
    begin
      var Entry:= TJSONObject.Create.AddPair('file', pOutputs[I].FileName).AddPair('backup', pBackups[I]).AddPair('sha256', HashOf(pOutputs[I].NewBytes));
      Files.AddElement(Entry);
      if pOutputs[I].WasFile <> '' then
        Entry.AddPair(KEY_WAS, pOutputs[I].WasFile);
    end;
    TFile.WriteAllBytes(pJournal, TEncoding.UTF8.GetBytes(JsonDocText(Root, JSON_INDENT)));
  finally
    Root.Free;
  end;
end;

function BackupInJournal(const pJournal, pFileName: string): string;
begin
  Result:= '';
  var Root:= TJSONObject.ParseJSONValue(TFile.ReadAllBytes(pJournal), 0);
  try
    var Files: TJSONArray;
    if (Root is TJSONObject) and Root.TryGetValue<TJSONArray>('files', Files) then
      for var Item in Files do
        if SameText(Item.GetValue<string>('file', ''), pFileName) or SameText(Item.GetValue<string>(KEY_WAS, ''), pFileName) then
          Exit(Item.GetValue<string>('backup', ''));
  finally
    Root.Free;
  end;
end;

type
  { A file of the run that has another name than before. }
  TMovedBack = record
    NewPath, OldPath: string;
    OldBytes: TBytes;
  end;

{ Raises when a renamed file cannot go back; nothing is written yet. }
procedure CheckMove(const pMoved: TMovedBack);
begin
  if TFile.Exists(pMoved.OldPath) or TDirectory.Exists(pMoved.OldPath) then
    raise EUndoJournal.CreateFmt('%s cannot have its old name again: %s exists', [pMoved.NewPath, pMoved.OldPath]);
  try
    TFileStream.Create(pMoved.NewPath, fmOpenReadWrite or fmShareExclusive).Free;
  except
    on E: EStreamError do
      Exception.RaiseOuterException(EUndoJournal.CreateFmt('%s cannot be taken away: %s', [pMoved.NewPath, E.Message]));
  end;
end;

{ Writes the renamed files under their old names, then the others; a failure takes the first ones away again. The files under the new names go last. }
procedure MoveBack(const pMoved: TArray<TMovedBack>; const pReplaceOthers: TProc);
begin
  for var Moved in pMoved do
    CheckMove(Moved);
  var Made: TArray<string>:= nil;
  try
    for var Moved in pMoved do
    begin
      Made:= Made + [Moved.OldPath];
      TFile.WriteAllBytes(Moved.OldPath, Moved.OldBytes);
    end;
    pReplaceOthers();
  except
    for var Path in Made do
      System.SysUtils.DeleteFile(Path);
    raise;
  end;
  for var Moved in pMoved do
    TFile.Delete(Moved.NewPath);
end;

function UndoFromJournal(const pJournal, pSchema: string; pBackup: TUndoBackup): TArray<string>;
begin
  var MovedFiles: TArray<TMovedBack>:= nil;
  var Kept: TArray<string>:= nil;
  Result:= nil;
  if not TFile.Exists(pJournal) then
    raise EUndoJournal.Create('there is no run to take back: ' + pJournal + ' does not exist');
  var Outputs: TArray<TDfmwOutput>:= nil;
  var Root:= TJSONObject.ParseJSONValue(TFile.ReadAllBytes(pJournal), 0);
  try
    var Files: TJSONArray;
    if (Root is not TJSONObject) or (Root.GetValue<string>('schema', '') <> pSchema) or not Root.TryGetValue<TJSONArray>('files', Files) then
      raise EUndoJournal.Create(pJournal + ' is damaged');
    for var Item in Files do
    begin
      var Output: TDfmwOutput;
      Output.FileName:= Item.GetValue<string>('file', '');
      var Backup:= Item.GetValue<string>('backup', '');
      if not TFile.Exists(Output.FileName) or not TFile.Exists(Backup) then
        raise EUndoJournal.CreateFmt('%s or its backup %s is not there any more', [Output.FileName, Backup]);
      Output.OldBytes:= TSourceFile.ReadAllBytes(Output.FileName);
      if HashOf(Output.OldBytes) <> Item.GetValue<string>('sha256', '') then
        raise EUndoJournal.CreateFmt('%s was changed after the run; its old content is in %s', [Output.FileName, Backup]);
      Output.NewBytes:= TSourceFile.ReadAllBytes(Backup);
      Output.WasFile:= Item.GetValue<string>(KEY_WAS, '');
      if (Output.WasFile <> '') and not SameText(Output.WasFile, Output.FileName) then
      begin
        var Moved: TMovedBack;
        Moved.NewPath:= Output.FileName;
        Moved.OldPath:= Output.WasFile;
        Moved.OldBytes:= Output.NewBytes;
        MovedFiles:= MovedFiles + [Moved];
        Result:= Result + [Moved.OldPath];
        Continue;
      end;
      Outputs:= Outputs + [Output];
      Kept:= Kept + [Backup];
      Result:= Result + [Output.FileName];
    end;
  finally
    Root.Free;
  end;
  MoveBack(MovedFiles,
    procedure
    begin
      if pBackup = ubBeside then
        WriteOutputs(Outputs)
      else
        ReplaceOutputs(Outputs, Kept);
    end);
  for var Output in Outputs do { only upper and lower case of the name had changed }
    if (Output.WasFile <> '') and not RenameFile(Output.FileName, Output.WasFile) then
      raise EUndoJournal.CreateFmt('%s has its old content again, but not its old name: %s', [Output.FileName, SysErrorMessage(GetLastError)]);
  TFile.Delete(pJournal);
end;

end.
