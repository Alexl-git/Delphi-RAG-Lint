unit DRagLint.Refactor.UndoJournal;

{ drag-lint 2.11, lane STYLE311: the file with which a command takes its last run back. Taken out of DRagLint.Refactor.FormRealignApply, so that
  form-realign and form-colours share it. The journal names every written file, its backup and the hash of what was written.
  2.20 (UNDO320): the paths are full ones, so in a copied or moved folder they are carried over to the files beside the journal; what that
  cannot do is refused, and nothing is written then. }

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
    /// <summary>Nothing: the caller keeps its own copies, and the journal lies in a store of the user and not beside the files. Its full
    /// paths are right wherever the store is.</summary>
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
/// <param name="pDryRun">True = all checks, but nothing is written.</param>
/// <returns>The files; one that a rename of its unit moved has its old path again.</returns>
/// <exception cref="EUndoJournal">There is no such run, a backup is missing or not the one of the run, a file was changed since, a new file has
/// the old name, or the journal was copied here and the run also changed a file outside of its folder.</exception>
/// <exception cref="EDfmWriteError">A file is held by another program.</exception>
/// <remarks>In a copied or moved folder the files and backups of THIS folder are used; a note on stderr names the first one. Nothing is
/// written outside of the folder of the journal then (the folder above, when it lies in _D-RAG).</remarks>
function UndoFromJournal(const pJournal, pSchema: string; pBackup: TUndoBackup = ubBeside; pDryRun: Boolean = False): TArray<string>;

/// <summary>The backup of one file in a journal.</summary>
/// <param name="pJournal">The file WriteUndoJournal wrote.</param>
/// <param name="pFileName">The full path of the file, in any case; of a file that was renamed, the new or the old one.</param>
/// <returns>The path of the backup; '' when the journal does not name the file, or cannot be read.</returns>
function BackupInJournal(const pJournal, pFileName: string): string;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.BackupFile,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile;

const
  JSON_INDENT = 2;
  { the path of a file before the run, when the run gave it another name }
  KEY_WAS = 'was';
  { 2.20: the path of the journal itself, and the hash of a backup }
  KEY_JOURNAL = 'journal';
  KEY_BACKUP_SHA = 'backup_sha256';
  KEY_SHA = 'sha256';
  INDEX_FOLDER = '_D-RAG';
  FORM_MARK = '.dfm.'; { Form1.dfm.setup-like-undo.json: the journal of one form }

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
    Root.AddPair('schema', pSchema).AddPair(KEY_JOURNAL, ExpandFileName(pJournal)).AddPair('files', Files);
    for var I:= 0 to High(pOutputs) do
    begin
      var Entry:= TJSONObject.Create.AddPair('file', pOutputs[I].FileName).AddPair('backup', pBackups[I]).AddPair(KEY_SHA, Sha256OfBytes(pOutputs[I].NewBytes))
        .AddPair(KEY_BACKUP_SHA, Sha256OfBytes(pOutputs[I].OldBytes));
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

type
  { Where the files of a journal are now. }
  TUndoPlace = record
  strict private
    FFrom, FTo: string; // both '' = the recorded paths are right
  public
    procedure Find(const pJournal: string; pRoot: TJSONValue; pFiles: TJSONArray);
    function Here(const pPath: string): string;
  end;

{ The folder whose files belong to a journal: its own, or the one above an index folder. }
function HomeOf(const pJournal: string): string;
begin
  Result:= ExtractFileDir(ExpandFileName(pJournal));
  if SameText(ExtractFileName(Result), INDEX_FOLDER) then
    Result:= ExtractFileDir(Result);
end;

{ The journal of one form, written before 2.20: the form or its unit stands in it, and lay beside it. '' = it is not in it. }
function FolderOfForm(const pForm: string; pFiles: TJSONArray): string;
begin
  Result:= '';
  for var Item in pFiles do
  begin
    var Path:= Item.GetValue<string>('file', '');
    if SameText(ChangeFileExt(ExtractFileName(Path), ''), ChangeFileExt(pForm, '')) then
      Exit(ExtractFileDir(ExpandFileName(Path)));
  end;
end;

procedure TUndoPlace.Find(const pJournal: string; pRoot: TJSONValue; pFiles: TJSONArray);
begin
  FFrom:= '';
  FTo:= '';
  var Home:= HomeOf(pJournal);
  var WrittenAs:= pRoot.GetValue<string>(KEY_JOURNAL, '');
  var Name:= ExtractFileName(pJournal);
  var FormEnd:= Name.ToLower.IndexOf(FORM_MARK);
  if FormEnd > 0 then
  begin
    var Form:= Name.Substring(0, FormEnd + FORM_MARK.Length - 1);
    var Before:= if WrittenAs = '' then FolderOfForm(Form, pFiles) else if SameText(ExtractFileName(WrittenAs), Name) then ExtractFileDir(WrittenAs) else '';
    if Before = '' then
      raise EUndoJournal.CreateFmt('%s was written for another form, not for %s; nothing was written', [pJournal, Form]);
    if SameText(Before, Home) or SameFile(TPath.Combine(Before, Form), TPath.Combine(Home, Form)) then
      Exit;
    FFrom:= Before;
  end
  else
  begin
    var Files: TArray<TRecordedFile>:= nil;
    for var Item in pFiles do
    begin
      var One: TRecordedFile;
      One.Path:= Item.GetValue<string>('file', '');
      One.Sha256:= Item.GetValue<string>(KEY_SHA, '');
      Files:= Files + [One];
    end;
    if RecordInPlace(pJournal, WrittenAs, Home, Files, FFrom) then
      Exit;
    if FFrom = '' then
      raise EUndoJournal.CreateFmt('%s is a copy: the files it names are not in this folder, the first is %s. Take the run back in the folder where it ' +
        'was made; nothing was written', [pJournal, pFiles[0].GetValue<string>('file', '')]);
  end;
  FTo:= Home;
  if IsConsole then
    Writeln(ErrOutput, Format('drag-lint: note: the undo file was written in %s and lies in %s now: the files of this folder are meant, nothing is written in the other', [FFrom, FTo]));
end;

{ The path of a recorded file now. }
function TUndoPlace.Here(const pPath: string): string;
begin
  if (FTo = '') or (pPath = '') then
    Exit(pPath);
  Result:= MovedPath(pPath, FFrom, FTo);
  if Result = '' then
    raise EUndoJournal.CreateFmt('the run also changed %s, outside of %s, and this is a copy of that folder. A part of a run is not taken back: undo it in the ' +
      'folder where it was made, or copy the backups beside the files by hand; nothing was written', [pPath, FFrom]);
end;

function UndoFromJournal(const pJournal, pSchema: string; pBackup: TUndoBackup; pDryRun: Boolean): TArray<string>;
begin
  var Place:= Default(TUndoPlace);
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
    if (pBackup <> ubNone) and (Files.Count > 0) then
      Place.Find(pJournal, Root, Files);
    for var Item in Files do
    begin
      var Output: TDfmwOutput;
      Output.FileName:= Place.Here(Item.GetValue<string>('file', ''));
      var Backup:= Place.Here(Item.GetValue<string>('backup', ''));
      if not TFile.Exists(Output.FileName) or not TFile.Exists(Backup) then
        raise EUndoJournal.CreateFmt('%s or its backup %s is not there any more', [Output.FileName, Backup]);
      Output.OldBytes:= TSourceFile.ReadAllBytes(Output.FileName);
      if not SameText(Sha256OfBytes(Output.OldBytes), Item.GetValue<string>(KEY_SHA, '')) then
        raise EUndoJournal.CreateFmt('%s was changed after the run; its old content is in %s', [Output.FileName, Backup]);
      Output.NewBytes:= TSourceFile.ReadAllBytes(Backup);
      if not SameText(Item.GetValue<string>(KEY_BACKUP_SHA, Sha256OfBytes(Output.NewBytes)), Sha256OfBytes(Output.NewBytes)) then
        raise EUndoJournal.CreateFmt('the backup %s does not hold the content from before the run any more; nothing was written', [Backup]);
      Output.WasFile:= Place.Here(Item.GetValue<string>(KEY_WAS, ''));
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
  if pDryRun then
    Exit;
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
