unit DRagLint.FieldRepo.OrmFile;

{ 2.14 lane DATASVC314: how the ORM generator puts a unit on the disk. A path may have MAX_PLAIN_PATH characters; the temporary file and the
  backup beside the unit have longer names, so both go through the \\?\ form, which has no such limit. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.Schema;

const
  /// <summary>The longest path Delphi and most programs open without the \\?\ prefix.</summary>
  MAX_PLAIN_PATH = 259;

type
  /// <summary>A unit of the plan cannot be written because of its name.</summary>
  EOrmFileError = class(ERepoError);

/// <summary>Checks that a unit can be written and opened again.</summary>
/// <param name="pFileName">The unit; a relative path counts with the current folder in front.</param>
/// <exception cref="EOrmFileError">The full path has more than MAX_PLAIN_PATH characters; the message has the path and its length.</exception>
procedure CheckOrmFileName(const pFileName: string);

/// <summary>Replaces a file, or makes it. The bytes go into a new file beside it, then one rename replaces it: whatever fails, the old file is
/// complete and no temporary file stays.</summary>
/// <param name="pFileName">The unit. An existing file keeps the name the disk spells. A missing folder is made.</param>
/// <param name="pBytes">The new content.</param>
/// <exception cref="EOrmFileError">As CheckOrmFileName.</exception>
/// <exception cref="EOSError">Windows refused; the message has the path.</exception>
procedure WriteOrmFile(const pFileName: string; const pBytes: TBytes);

/// <summary>Copies a file to &lt;file&gt;.BCK&lt;n&gt; with the first free n.</summary>
/// <param name="pFileName">An existing file.</param>
/// <exception cref="EOSError">Windows refused; the message has the path.</exception>
procedure BackupOrmFile(const pFileName: string);

implementation

uses
  System.IOUtils,
  Winapi.Windows;

{ the full path in the form without a limit of length }
function UnlimitedPath(const pFileName: string): string;
const
  PREFIX = '\\?\';
  NETWORK = '\\';
begin
  Result:= ExpandFileName(pFileName);
  if Result.StartsWith(PREFIX) then
    Exit;
  Result:= if Result.StartsWith(NETWORK) then PREFIX + 'UNC\' + Result.Substring(NETWORK.Length) else PREFIX + Result;
end;

{ the text of the last Windows error, with the path it is about }
procedure RaiseFor(const pFileName: string);
begin
  var Code: Cardinal:= GetLastError;
  var Error: EOSError:= EOSError.CreateFmt('%s: %s', [ExpandFileName(pFileName), SysErrorMessage(Code)]);
  Error.ErrorCode:= Code;
  raise Error;
end;

procedure CheckOrmFileName(const pFileName: string);
begin
  var Full: string:= ExpandFileName(pFileName);
  if Full.Length > MAX_PLAIN_PATH then
    raise EOrmFileError.CreateFmt('%s: the path has %d characters, at most %d are possible: choose a shorter folder; nothing was written',
      [Full, Full.Length, MAX_PLAIN_PATH]);
end;

procedure MakeFolder(const pFolder: string);
begin
  if (pFolder = '') or DirectoryExists(pFolder) then
    Exit;
  var Parent: string:= ExtractFileDir(pFolder);
  if Parent <> pFolder then
    MakeFolder(Parent);
  if not CreateDirectory(PChar(UnlimitedPath(pFolder)), nil) and (GetLastError <> ERROR_ALREADY_EXISTS) then
    RaiseFor(pFolder);
end;

{ the path of an existing file with its name as the disk spells it (uOrders.pas for a plan that says uORDERS.PAS); pFileName itself when no
  such file exists }
function OnDiskName(const pFileName: string): string;
var
  Found: TSearchRec;
begin
  Result:= pFileName;
  if System.SysUtils.FindFirst(pFileName, faAnyFile, Found) <> 0 then
    Exit;
  try
    Result:= TPath.Combine(ExtractFilePath(pFileName), Found.Name);
  finally
    System.SysUtils.FindClose(Found);
  end;
end;

procedure WriteOrmFile(const pFileName: string; const pBytes: TBytes);
begin
  CheckOrmFileName(pFileName);
  MakeFolder(ExtractFileDir(ExpandFileName(pFileName)));
  var Target: string:= UnlimitedPath(OnDiskName(ExpandFileName(pFileName)));
  var Temporary: string:= Target + '.' + TGUID.NewGuid.ToString.Trim(['{', '}']) + '.tmp';
  try
    TFile.WriteAllBytes(Temporary, pBytes);
    if not MoveFileEx(PChar(Temporary), PChar(Target), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      RaiseFor(pFileName);
  except
    System.SysUtils.DeleteFile(Temporary);
    raise;
  end;
end;

procedure BackupOrmFile(const pFileName: string);
begin
  var Source: string:= UnlimitedPath(pFileName);
  var Number: Integer:= 1;
  while not CopyFile(PChar(Source), PChar(Source + Format('.BCK%d', [Number])), {bFailIfExists=}True) do
  begin
    if GetLastError <> ERROR_FILE_EXISTS then
      RaiseFor(pFileName);
    Inc(Number);
  end;
end;

end.