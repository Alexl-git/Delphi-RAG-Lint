unit DRagLint.Core.BackupFile;

/// <summary>The backup copy that a verb leaves beside a file it rewrites. It never writes over an older copy: that one can be the only
/// copy the user has of an earlier state.</summary>
/// <remarks>The first copy of `Unit1.pas` is `Unit1.pas.bak`, the next ones are `Unit1.pas.2.bak`, `Unit1.pas.3.bak` and so on; the
/// highest number is the newest. The names end in `.bak`, so a filter for backup files (`*.bak`) still finds all of them.</remarks>

interface

uses
  System.SysUtils;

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
  System.IOUtils,
  DRagLint.Core.Encoding;

const
  BACKUP_EXTENSION = '.bak';
  SECOND_BACKUP    = 2;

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
