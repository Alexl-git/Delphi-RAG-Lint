unit DRagLint.Core.BackupFile;

/// <summary>The backup copy that a verb leaves beside a file it rewrites. It never writes over an older copy: that one can be the only
/// copy the user has of an earlier state.</summary>
/// <remarks>The first copy of `Unit1.pas` is `Unit1.pas.bak`, the next ones are `Unit1.pas.2.bak`, `Unit1.pas.3.bak` and so on; the
/// highest number is the newest. The names end in `.bak`, so a filter for backup files (`*.bak`) still finds all of them.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>A file that a verb must change cannot be written: it is write-protected, or another program holds it. Path names the
  /// file, the message says why.</summary>
  /// <remarks>The command line turns an unhandled one into error[write-protected] and exit 2 instead of FATAL.</remarks>
  EWriteProtected = class(EInOutError);

/// <summary>Why an existing file cannot be written now.</summary>
/// <param name="APath">The file.</param>
/// <returns>One sentence that names the file and what to do; '' when it can be written or is not there.</returns>
/// <remarks>Opens the file for writing and closes it again; nothing in it changes.</remarks>
function WriteObstacle(const APath: string): string;

/// <summary>Raises when one of the files cannot be written. Call it before the first write and before the first backup, so that a
/// change of several files is written whole or not at all.</summary>
/// <param name="APaths">Every file the change writes; one that is not there yet is no obstacle.</param>
/// <exception cref="EWriteProtected">A file cannot be written; the message says that nothing was written.</exception>
procedure RequireWritable(const APaths: TArray<string>);

/// <summary>The file a failed write was about, for an error that the RTL raised.</summary>
/// <param name="AError">The exception.</param>
/// <param name="AReason">The sentence of WriteObstacle.</param>
/// <returns>The file when it is there and cannot be written; '' for every other error.</returns>
function FailedWriteOf(const AError: Exception; out AReason: string): string;

/// <summary>The newest backup of a file.</summary>
/// <param name="APath">The file.</param>
/// <returns>The path of the backup with the highest number; '' when there is none.</returns>
function NewestBackup(const APath: string): string;

/// <summary>Keeps the old bytes of a file beside it.</summary>
/// <param name="APath">The file that is about to be rewritten.</param>
/// <param name="AOldBytes">Its bytes before that.</param>
/// <returns>The path of the backup.</returns>
/// <exception cref="EFCreateError">Raised when the backup cannot be written; the caller has then written nothing yet.</exception>
/// <remarks>When the newest backup already holds these bytes it is used again. In a console program a line on stderr names the backup
/// when it is not the plain `.bak`.</remarks>
function KeepBackup(const APath: string; const AOldBytes: TBytes): string;

/// <summary>Keeps a copy of a file as it is on disk now; else as KeepBackup.</summary>
/// <param name="APath">The file; it must exist.</param>
/// <returns>The path of the backup.</returns>
function KeepBackupOf(const APath: string): string;

implementation

uses
  System.Classes,
  System.IOUtils,
  DRagLint.Core.Encoding;

const
  BACKUP_EXTENSION = '.bak';
  SECOND_BACKUP    = 2;

function WriteObstacle(const APath: string): string;
begin
  Result:= '';
  if not TFile.Exists(APath) then Exit;
  if TFileAttribute.faReadOnly in TFile.GetAttributes(APath) then
    Exit(Format('cannot write %s: the file is write-protected (read-only). Take the protection off and run again.', [APath]));
  try
    TFileStream.Create(APath, fmOpenReadWrite or fmShareDenyNone).Free;
  except
    on E: EFOpenError do
      Result:= Format('cannot write %s: %s. Close the program that holds the file, or ask for the right to change it, and run again.',
        [APath, SystemReason(E.Message).TrimRight(['.'])]);
  end;
end;

procedure RequireWritable(const APaths: TArray<string>);
begin
  for var Path: string in APaths do
  begin
    var Reason: string:= WriteObstacle(Path);
    if Reason <> '' then raise EWriteProtected.Create(Reason + ' Nothing was written.', Path);
  end;
end;

function FailedWriteOf(const AError: Exception; out AReason: string): string;
begin
  Result := '';
  AReason:= '';
  if not ((AError is EInOutError) or (AError is EFCreateError)) then Exit;
  { the RTL: Cannot create file "X". <reason of the system> }
  var Parts: TArray<string>:= AError.Message.Split(['"']);
  if Length(Parts) < 2 then Exit;
  AReason:= WriteObstacle(Parts[1]);
  if AReason <> '' then Result:= Parts[1];
end;

function BackupName(const APath: string; ANumber: Integer): string;
begin
  Result:= APath + (if ANumber < SECOND_BACKUP then '' else '.' + IntToStr(ANumber)) + BACKUP_EXTENSION;
end;

{ The highest number of a backup of the file; 0 when there is none. A gap (the user deleted one) is not filled. }
function NewestNumber(const APath: string): Integer;
begin
  Result:= if TFile.Exists(APath + BACKUP_EXTENSION) then 1 else 0;
  var Folder: string:= ExtractFilePath(ExpandFileName(APath));
  var Stem: string:= ExtractFileName(APath) + '.';
  if not TDirectory.Exists(Folder) then Exit;
  for var Found: string in TDirectory.GetFiles(Folder, Stem + '*' + BACKUP_EXTENSION) do
  begin
    var Middle: string:= ExtractFileName(Found).Substring(Stem.Length);
    var Number: Integer;
    if TryStrToInt(ChangeFileExt(Middle, ''), Number) and (Number > Result) and SameText(BackupName(APath, Number), APath + '.' + Middle) then
      Result:= Number;
  end;
end;

function NewestBackup(const APath: string): string;
begin
  var Number: Integer:= NewestNumber(APath);
  Result:= if Number = 0 then '' else BackupName(APath, Number);
end;

function SameBytes(const ALeft, ARight: TBytes): Boolean;
begin
  Result:= (Length(ALeft) = Length(ARight)) and ((ALeft = nil) or CompareMem(@ALeft[0], @ARight[0], Length(ALeft)));
end;

function KeepBackup(const APath: string; const AOldBytes: TBytes): string;
begin
  var Number: Integer:= NewestNumber(APath);
  var Kept: Boolean:= (Number > 0) and SameBytes(TSourceFile.ReadAllBytes(BackupName(APath, Number)), AOldBytes);
  if not Kept then Inc(Number);
  Result:= BackupName(APath, Number);
  if not Kept then TFile.WriteAllBytes(Result, AOldBytes);
  if IsConsole and (Number >= SECOND_BACKUP) then
    Writeln(ErrOutput, Format('drag-lint: note: the backup of %s is %s; the older backups are kept', [ExtractFileName(APath), ExtractFileName(Result)]));
end;

function KeepBackupOf(const APath: string): string;
begin
  Result:= KeepBackup(APath, TSourceFile.ReadAllBytes(APath));
end;

end.
