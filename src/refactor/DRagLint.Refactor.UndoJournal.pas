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
/// <returns>The files.</returns>
/// <exception cref="EUndoJournal">There is no such run, a backup is missing, or a file was changed since.</exception>
/// <exception cref="EDfmWriteError">A file is held by another program.</exception>
function UndoFromJournal(const pJournal, pSchema: string; pBackup: TUndoBackup = ubBeside): TArray<string>;

/// <summary>The backup of one file in a journal.</summary>
/// <param name="pJournal">The file WriteUndoJournal wrote.</param>
/// <param name="pFileName">The full path of the file, in any case.</param>
/// <returns>The path of the backup; '' when the journal does not name the file, or cannot be read.</returns>
function BackupInJournal(const pJournal, pFileName: string): string;

implementation

uses
  System.Hash,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile;

const
  JSON_INDENT = 2;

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
      Files.AddElement(TJSONObject.Create.AddPair('file', pOutputs[I].FileName).AddPair('backup', pBackups[I]).AddPair('sha256', HashOf(pOutputs[I].NewBytes)));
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
        if SameText(Item.GetValue<string>('file', ''), pFileName) then
          Exit(Item.GetValue<string>('backup', ''));
  finally
    Root.Free;
  end;
end;

function UndoFromJournal(const pJournal, pSchema: string; pBackup: TUndoBackup): TArray<string>;
begin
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
      Outputs:= Outputs + [Output];
      Kept:= Kept + [Backup];
      Result:= Result + [Output.FileName];
    end;
  finally
    Root.Free;
  end;
  if pBackup = ubBeside then
    WriteOutputs(Outputs)
  else
    ReplaceOutputs(Outputs, Kept);
  TFile.Delete(pJournal);
end;

end.
