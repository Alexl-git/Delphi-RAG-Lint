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

implementation

uses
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

end.
