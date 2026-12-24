unit DRagLint.Core.DirWalk;

{ drag-lint 2.4 (LINTCFGCWD24): the one parent step of an upward folder walk. Hand-written walks did
  ExtractFilePath(ExcludeTrailingPathDelimiter(Dir)), which turns 'C:\' into 'C:' (':' is a delimiter);
  'C:' + a name is DRIVE-RELATIVE, i.e. a file in the current folder of drive C:, so a walk that reached
  the root answered with the CWD's drag-lint-lint.json / header template / _D-RAG folder. }

interface

/// <summary>The parent folder of pDir for an upward walk, or '' when pDir is a root.</summary>
/// <param name="pDir">An absolute folder, with or without a trailing delimiter.</param>
/// <returns>The parent WITH a trailing delimiter; '' when pDir is a drive root ('C:\' or 'C:'), a UNC
/// share root ('\\server\share'), '' or a folder with no parent part.</returns>
/// <remarks>Never answers a bare drive ('C:') or a share-less '\\server\', so 'parent + name' is never a
/// drive-relative or CWD-relative path. Pure string function; no file system access; thread-safe.</remarks>
function ParentDirOrEmpty(const pDir: string): string;

/// <summary>Creates pDir with its missing parents; a folder that another thread or process creates at the same moment is no error.</summary>
/// <param name="pDir">The folder, with or without a trailing delimiter; '' = nothing to do.</param>
/// <exception cref="EInOutError">The folder does not exist after the attempts; the message names it and the Windows error.</exception>
/// <remarks>TDirectory.CreateDirectory asks first and creates then, so the slower of two parallel sections of `index --all`
/// died with 'Cannot create a file when that file already exists'. Thread-safe.</remarks>
procedure CreateFolderIfMissing(const pDir: string);

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils;

function ParentDirOrEmpty(const pDir: string): string;
begin
  Result:= '';
  if pDir = '' then Exit;
  var Dir: string:= IncludeTrailingPathDelimiter(pDir);
  var Root: string:= ExtractFileDrive(Dir);
  if (Root <> '') and SameText(IncludeTrailingPathDelimiter(Root), Dir) then Exit;
  var Up: string:= ExtractFilePath(ExcludeTrailingPathDelimiter(Dir));
  if (Up = '') or SameText(IncludeTrailingPathDelimiter(Up), Dir) then Exit;
  Result:= IncludeTrailingPathDelimiter(Up);
end;

procedure CreateFolderIfMissing(const pDir: string);
const
  TRIES    = 5;  { a parent of the folder can be created by somebody else too, level by level }
  RETRY_MS = 10;
begin
  if pDir = '' then Exit;
  var Err: Cardinal:= 0;
  for var I: Integer:= 1 to TRIES do
  begin
    if ForceDirectories(pDir) then Exit;
    Err:= GetLastError;
    if TDirectory.Exists(pDir) then Exit;
    Sleep(RETRY_MS);
  end;
  raise EInOutError.CreateFmt('cannot create the folder %s: %s', [pDir, SysErrorMessage(Err)]);
end;

end.
