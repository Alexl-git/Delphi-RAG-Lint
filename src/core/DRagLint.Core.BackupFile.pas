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

  /// <summary>A write failed after the change had begun, for example because the disk is full. Path names the file, the message says
  /// why and in which state the files are now.</summary>
  /// <remarks>The command line turns an unhandled one into error[write-failed].</remarks>
  EWriteStopped = class(EInOutError)
  public
    /// <summary>True when every file of the change has its old bytes again.</summary>
    Restored: Boolean;
  end;

type
  /// <summary>A file as an undo file or a run record names it.</summary>
  TRecordedFile = record
    /// <summary>The full path it had.</summary>
    Path: string;
    /// <summary>The SHA-256 of its content after the run, in hex; '' = not recorded.</summary>
    Sha256: string;
  end;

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

/// <summary>Compares the bytes of two files or texts.</summary>
/// <param name="ALeft">The one.</param>
/// <param name="ARight">The other.</param>
/// <returns>True for the same length and the same bytes.</returns>
function SameBytes(const ALeft, ARight: TBytes): Boolean;

/// <summary>Do two paths lead to one file? Also when one is a short name, a mapped drive or goes through a junction.</summary>
/// <param name="ALeft">The one path.</param>
/// <param name="ARight">The other.</param>
/// <returns>True for the same path in any case, and for two existing paths of one file on the disk; False when one is not there.</returns>
function SameFile(const ALeft, ARight: string): Boolean;

/// <summary>The SHA-256 of some bytes.</summary>
/// <param name="ABytes">The bytes.</param>
/// <returns>64 hex digits in lower case.</returns>
function Sha256OfBytes(const ABytes: TBytes): string;

/// <summary>Where the folder was in which an undo file or a run record was written. It holds full paths, so in a copied or moved folder they
/// lead to other files than the ones beside it.</summary>
/// <param name="ARecord">The record as it lies on the disk now.</param>
/// <param name="AWrittenAs">The path it was written under, as it says itself (from 2.20); '' = an older one that does not say it.</param>
/// <param name="AHome">The folder whose files belong to the record now.</param>
/// <param name="AFiles">The files it names.</param>
/// <param name="AHomeBefore">The folder that was the home when it was written; '' = it cannot be told.</param>
/// <returns>True = the record lies where it was written: its paths are right.</returns>
/// <remarks>For an older record the files decide: all of them below AHome is the place where it was written; a file with the recorded content
/// at the same place below AHome shows a copy. Else the time of the record itself tells: a copied file was made after it was written last.</remarks>
function RecordInPlace(const ARecord, AWrittenAs, AHome: string; const AFiles: TArray<TRecordedFile>; out AHomeBefore: string): Boolean;

/// <summary>The same file below another folder.</summary>
/// <param name="APath">A full path.</param>
/// <param name="AFrom">The folder it was below.</param>
/// <param name="ATo">The folder that takes its place.</param>
/// <returns>The new path; '' when APath is not below AFrom.</returns>
function MovedPath(const APath, AFrom, ATo: string): string;

/// <summary>A file below a folder that has the same place as a recorded one: the longest end of its path that is there.</summary>
/// <param name="AFile">The recorded file.</param>
/// <param name="AHome">The folder.</param>
/// <returns>Its path; '' = none, or only one with other content than recorded.</returns>
function CounterpartOf(const AFile: TRecordedFile; const AHome: string): string;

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
function KeepBackup(const APath: string; const AOldBytes: TBytes): string; overload;

/// <summary>As the other KeepBackup, and says whether the file is new.</summary>
/// <param name="APath">The file that is about to be rewritten.</param>
/// <param name="AOldBytes">Its bytes before that.</param>
/// <param name="AIsNew">False when an older backup already holds these bytes.</param>
/// <returns>The path of the backup.</returns>
/// <exception cref="EFCreateError">Raised when the backup cannot be written; half a backup is deleted.</exception>
function KeepBackup(const APath: string; const AOldBytes: TBytes; out AIsNew: Boolean): string; overload;

/// <summary>Keeps a copy of a file as it is on disk now; else as KeepBackup.</summary>
/// <param name="APath">The file; it must exist.</param>
/// <returns>The path of the backup.</returns>
function KeepBackupOf(const APath: string): string;

implementation

uses
  System.Classes,
  System.Hash,
  System.IOUtils,
  DRagLint.Core.DirWalk,
  Winapi.Windows,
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

{ The highest number of a backup of the file; 0 when there is none. A gap (the user deleted one) is not filled.
  APath in the spelling of NativePath: the name of `./a.pas` would be the whole text, which is no search pattern. }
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
  var Native: string:= NativePath(APath);
  var Number: Integer:= NewestNumber(Native);
  Result:= if Number = 0 then '' else BackupName(Native, Number);
end;

function SameBytes(const ALeft, ARight: TBytes): Boolean;
begin
  Result:= (Length(ALeft) = Length(ARight)) and ((ALeft = nil) or CompareMem(@ALeft[0], @ARight[0], Length(ALeft)));
end;

{ The identity of a file on its disk. False = the file is not there or does not tell. }
function TryFileIdentity(const APath: string; out AInfo: TByHandleFileInformation): Boolean;
begin
  AInfo:= Default(TByHandleFileInformation);
  var Handle: THandle:= CreateFile(PChar(APath), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0);
  Result:= Handle <> INVALID_HANDLE_VALUE;
  if Result then
    try
      Result:= GetFileInformationByHandle(Handle, AInfo);
    finally
      CloseHandle(Handle);
    end;
end;

function SameFile(const ALeft, ARight: string): Boolean;
begin
  if (ALeft = '') or (ARight = '') then Exit(False);
  if SameText(ExpandFileName(ALeft), ExpandFileName(ARight)) then Exit(True);
  var Left : TByHandleFileInformation;
  var Right: TByHandleFileInformation;
  Result:= TryFileIdentity(ALeft, Left) and TryFileIdentity(ARight, Right) and (Left.dwVolumeSerialNumber = Right.dwVolumeSerialNumber) and
    (Left.nFileIndexHigh = Right.nFileIndexHigh) and (Left.nFileIndexLow = Right.nFileIndexLow);
end;

function Sha256OfBytes(const ABytes: TBytes): string;
begin
  var Hash: THashSHA2:= THashSHA2.Create;
  Hash.Update(ABytes);
  Result:= Hash.HashAsString.ToLower;
end;

function MovedPath(const APath, AFrom, ATo: string): string;
begin
  var Full : string:= ExpandFileName(APath);
  var Above: string:= IncludeTrailingPathDelimiter(ExpandFileName(AFrom));
  Result:= if Full.StartsWith(Above, True) then IncludeTrailingPathDelimiter(ATo) + Full.Substring(Above.Length) else '';
end;

function CounterpartOf(const AFile: TRecordedFile; const AHome: string): string;
begin
  var Rest: string:= ExpandFileName(AFile.Path).Substring(ExtractFileDrive(AFile.Path).Length).TrimLeft(['\']);
  while Rest <> '' do
  begin
    Result:= TPath.Combine(AHome, Rest);
    if TFile.Exists(Result) and not SameFile(Result, AFile.Path) and
      ((AFile.Sha256 = '') or SameText(Sha256OfBytes(TSourceFile.ReadAllBytes(Result)), AFile.Sha256)) then
      Exit;
    var Cut: Integer:= Rest.IndexOf('\');
    Rest:= if Cut < 0 then '' else Rest.Substring(Cut + 1);
  end;
  Result:= '';
end;

function RecordInPlace(const ARecord, AWrittenAs, AHome: string; const AFiles: TArray<TRecordedFile>; out AHomeBefore: string): Boolean;
begin
  AHomeBefore:= '';
  if AWrittenAs <> '' then
  begin
    Result:= SameFile(AWrittenAs, ARecord);
    { the same way down from the home to the record, before and now }
    var Down: string:= MovedPath(ARecord, AHome, '');
    if not Result and (Down <> '') and AWrittenAs.EndsWith(Down, True) then AHomeBefore:= ExcludeTrailingPathDelimiter(AWrittenAs.Substring(0, AWrittenAs.Length - Down.Length));
    Exit;
  end;
  var AllBelow: Boolean:= True;
  for var Item: TRecordedFile in AFiles do
    if MovedPath(Item.Path, AHome, AHome) = '' then
    begin
      AllBelow:= False;
      var Here: string:= CounterpartOf(Item, AHome);
      if Here <> '' then
      begin
        var Way: string:= MovedPath(Here, AHome, '');
        AHomeBefore:= ExcludeTrailingPathDelimiter(ExpandFileName(Item.Path).Substring(0, ExpandFileName(Item.Path).Length - Way.Length));
        Exit(False);
      end;
    end;
  Result:= AllBelow or (TFile.GetCreationTimeUtc(ARecord) <= TFile.GetLastWriteTimeUtc(ARecord));
end;

function KeepBackup(const APath: string; const AOldBytes: TBytes): string;
begin
  var IsNew: Boolean;
  Result:= KeepBackup(APath, AOldBytes, IsNew);
end;

function KeepBackup(const APath: string; const AOldBytes: TBytes; out AIsNew: Boolean): string;
begin
  var Native: string:= NativePath(APath);
  var Number: Integer:= NewestNumber(Native);
  AIsNew:= (Number = 0) or not SameBytes(TSourceFile.ReadAllBytes(BackupName(Native, Number)), AOldBytes);
  if AIsNew then Inc(Number);
  Result:= BackupName(Native, Number);
  if AIsNew then
    try
      TFile.WriteAllBytes(Result, AOldBytes);
    except
      if TFile.Exists(Result) then TFile.Delete(Result); { a full disk leaves half of it, which would pass for a backup }
      raise;
    end;
  if IsConsole and (Number >= SECOND_BACKUP) then
    Writeln(ErrOutput, Format('drag-lint: note: the backup of %s is %s; the older backups are kept', [ExtractFileName(Native), ExtractFileName(Result)]));
end;

function KeepBackupOf(const APath: string): string;
begin
  Result:= KeepBackup(APath, TSourceFile.ReadAllBytes(APath));
end;

end.
