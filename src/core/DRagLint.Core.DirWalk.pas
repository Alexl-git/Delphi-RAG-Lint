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

/// <summary>Makes the folder a file is about to be written to; every verb with an output file calls it.</summary>
/// <param name="pFile">The file, absolute or relative to the current folder (`_D-RAG\x.sqlite`, `out.txt`).</param>
/// <exception cref="EInOutError">The folder cannot be made; the message names it.</exception>
procedure CreateFolderOf(const pFile: string);

/// <summary>CreateFolderIfMissing that reports instead of raising: the replacement of ForceDirectories.</summary>
/// <param name="pDir">The folder, with or without a trailing delimiter; '' = nothing to do.</param>
/// <returns>True when the folder exists now; False when it cannot be made, with GetLastError set to the reason.</returns>
/// <remarks>ForceDirectories answers False when another process makes a level between its look and its creation,
/// and then does not create the levels below it. Thread-safe.</remarks>
function TryCreateFolder(const pDir: string): Boolean;

/// <summary>The path in the spelling the path routines of Delphi know: every `/` becomes `\`.</summary>
/// <param name="pPath">A path as the user typed it (`_D-RAG/App.sqlite`); it need not exist.</param>
/// <returns>The path, otherwise unchanged.</returns>
/// <remarks>Windows opens a file by either spelling, but ExtractFilePath, ExtractFileName and a comparison of two paths
/// know `\` only: the folder of `_D-RAG/App.sqlite` came out empty and was not made.</remarks>
function NativePath(const pPath: string): string;

/// <summary>A word of the command line that can be a path: in the spelling of NativePath when a file or a folder has that name.</summary>
/// <param name="pWord">The word as the user typed it.</param>
/// <returns>NativePath of it when something is there; else the word unchanged, as a command can take a text or a name in that place.</returns>
function NativeIfPath(const pWord: string): string;

/// <summary>Whether a file is Pascal source by its extension: .pas, .dpr, .dpk, .inc, .pp or .lpr, in any letter case.</summary>
/// <param name="pFile">The file; it need not exist.</param>
/// <returns>False for every other file, a form file among them.</returns>
function IsPascalSource(const pFile: string): Boolean;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.SysUtils;

function IsPascalSource(const pFile: string): Boolean;
begin
  Result:= MatchText(ExtractFileExt(pFile), ['.pas', '.dpr', '.dpk', '.inc', '.pp', '.lpr']);
end;

function NativePath(const pPath: string): string;
begin
  Result:= pPath.Replace('/', PathDelim);
end;

function NativeIfPath(const pWord: string): string;
begin
  Result:= if pWord.Contains('/') and (TFile.Exists(pWord) or TDirectory.Exists(pWord)) then NativePath(pWord) else pWord;
end;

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

function TryCreateFolder(const pDir: string): Boolean;
const
  MIN_TRIES = 5;
  RETRY_MS  = 10;
begin
  if pDir = '' then Exit(True);
  { ForceDirectories walks up to the parent of a relative path, which is an empty name in the end, and raises on it }
  var Full: string:= ExpandFileName(pDir);
  { a failed try means somebody else made a level meanwhile, so one try per level is enough }
  var Tries: Integer:= Max(MIN_TRIES, Length(Full.Split([PathDelim])));
  var Err: Cardinal:= 0;
  while Tries > 0 do
  begin
    Dec(Tries);
    if ForceDirectories(Full) then Exit(True);
    Err:= GetLastError;
    if TDirectory.Exists(Full) then Exit(True);
    Sleep(RETRY_MS);
  end;
  SetLastError(Err);
  Result:= False;
end;

procedure CreateFolderIfMissing(const pDir: string);
begin
  if not TryCreateFolder(pDir) then
    raise EInOutError.CreateFmt('cannot create the folder %s: %s', [pDir, SysErrorMessage(GetLastError)]);
end;

procedure CreateFolderOf(const pFile: string);
begin
  CreateFolderIfMissing(ExtractFilePath(ExpandFileName(pFile)));
end;

end.
