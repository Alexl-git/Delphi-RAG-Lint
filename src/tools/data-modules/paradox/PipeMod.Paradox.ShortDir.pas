unit PipeMod.Paradox.ShortDir;

/// <summary>The short work folders of the Paradox module: the BDE takes no folder name longer than 126 characters, so
/// a job with a deep temp folder works in dlpdx-xxxxxxxx under the local application data.</summary>
/// <remarks>No BDE unit here, so that the rules can be tested without the BDE.</remarks>

interface

const
  /// <summary>Longest folder name the BDE takes for its net file (measured: 126 opens, 127 fails with 'Directory is
  /// controlled by other .NET file'); the private folder takes more, but one rule keeps both.</summary>
  BDE_DIR_MAX = 126;
  /// <summary>Folder for the private files of a session, below the work folder.</summary>
  PRIVATE_SUBDIR = 'bde-private';

/// <summary>A new folder name for the BDE's own files when the temp folder of the job is too deep for it.</summary>
/// <returns>A path under the local application data, else under ProgramData; the folder is not created.</returns>
function ShortBdeDir: string;

/// <summary>Deletes the short work folders that killed modules left behind.</summary>
/// <param name="pRoot">The folder that holds them; '' or a folder that does not exist does nothing.</param>
/// <returns>The number of folders deleted.</returns>
/// <remarks>Only folders named dlpdx-, last written more than a day ago, that can be renamed: Windows refuses to rename a
/// folder with an open file in it, so the folder of a running session stays as it is. Never raises for a folder it
/// cannot delete; the next open tries again.</remarks>
function SweepShortBdeDirs(const pRoot: string): Integer;

implementation

uses
  System.SysUtils, System.IOUtils;

const
  SHORT_PREFIX = 'dlpdx-';
  SHORT_TAG_LEN = 8;
  { a folder already claimed by a sweep; it keeps the prefix, so that a sweep that was interrupted is finished later }
  SWEPT_SUFFIX = '.old';
  KEEP_DAYS = 1;

function ShortBdeDir: string;
begin
  var VName: string := SHORT_PREFIX + Copy(TGUID.NewGuid.ToString, 2, SHORT_TAG_LEN);
  Result := TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), VName);
  if (GetEnvironmentVariable('LOCALAPPDATA') = '') or (Length(TPath.Combine(Result, PRIVATE_SUBDIR)) > BDE_DIR_MAX) then
    Result := TPath.Combine(GetEnvironmentVariable('ProgramData'), VName);
end;

{ RenameFile, not TDirectory.Move: a move falls back to copying file by file }
function TryDrop(const pDir: string): Boolean;
begin
  var VSwept: string := if pDir.EndsWith(SWEPT_SUFFIX) then pDir else pDir + SWEPT_SUFFIX;
  if (VSwept <> pDir) and not RenameFile(pDir, VSwept) then
    Exit(False);
  try
    TDirectory.Delete(VSwept, True);
    Result := True;
  except
    on E: EInOutError do
      Result := False; { a file is held after all; it stays under its .old name for the next sweep }
  end;
end;

function SweepShortBdeDirs(const pRoot: string): Integer;
begin
  Result := 0;
  if (pRoot = '') or not TDirectory.Exists(pRoot) then
    Exit;
  for var VDir: string in TDirectory.GetDirectories(pRoot, SHORT_PREFIX + '*') do
    if (TDirectory.GetLastWriteTime(VDir) < Now - KEEP_DAYS) and TryDrop(VDir) then
      Inc(Result);
end;

end.