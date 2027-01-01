unit DLT.WorkDir;

/// <summary>Per-test scratch folders under ONE per-run root, so the battery's
/// TEMP-growth guard is structural (PLAN-DTEST 3.3 DLTest.WorkDir).</summary>
/// <remarks>Root = &lt;DLT.Temp run root&gt;\work (since DTEST-HYG, 1.66; was
/// %TEMP%\dltester-&lt;pid&gt;): the run end deletes it with the run root, so a folder a
/// fixture forgets to Drop never outlives the run. The folders of a failed test or fixture stay
/// (DLT.Temp). Thread-safe.</remarks>

interface

type
  /// <summary>Scratch-folder factory and file helpers for tests.</summary>
  TDLWorkDir = class
  public
    /// <summary>Creates a fresh, empty folder for one test.</summary>
    /// <param name="pTag">A short readable name (fixture / test); made unique by a GUID suffix.</param>
    /// <returns>The absolute path; the folder exists.</returns>
    class function New(const pTag: string): string;
    /// <summary>Gives back a folder made by New. Inside a test or a fixture it is deleted when that ends green and stays when it is
    /// red, so the files of a failed test can be read; a caller that needs it gone at once calls TDLTemp.DeleteTree. Elsewhere it is removed now; a folder it cannot remove is REPORTED, never raised:
    /// TDLTemp.Run.NoteUndeleted names it and what is left in it (ErrOutput at once, and the current
    /// test's results line via DLT.RunLogger).</summary>
    /// <param name="pDir">The folder; '' or a missing folder is ignored.</param>
    /// <remarks>Few attempts (the run end deletes the root again). What keeps a folder:
    /// a process cwd inside it or a file another process holds (measured 2026-12-04, Windows 11
    /// build 26300: an open handle of THIS Delphi process did not stop the delete).</remarks>
    class procedure Drop(const pDir: string);
    /// <summary>The per-run folder all New folders sit under: &lt;DLT.Temp run root&gt;\work.</summary>
    /// <returns>The absolute path (created on first use, with the DLT.Temp run).</returns>
    class function Root: string;
    /// <summary>Writes a source fixture: 7-bit ASCII, every line ending normalised to CRLF.</summary>
    /// <param name="pPath">Target file; its folder must exist.</param>
    /// <param name="pText">Text with LF or CRLF line ends.</param>
    /// <exception cref="EEncodingError">pText holds a non-ASCII character.</exception>
    class procedure WriteAsciiCrlf(const pPath, pText: string);
    /// <summary>Copies one file into a folder, keeping its name.</summary>
    /// <param name="pSource">The file.</param>
    /// <param name="pDestDir">An existing folder.</param>
    /// <returns>The path of the copy.</returns>
    class function CopyInto(const pSource, pDestDir: string): string;
    /// <summary>Reads a whole file as UTF-8 while another process may still hold it open for writing.</summary>
    /// <param name="pPath">The file; a missing file reads as ''.</param>
    /// <returns>The decoded text.</returns>
    /// <remarks>Opens with share-deny-none: a killed child's straggler handle does not block the read.</remarks>
    class function ReadShared(const pPath: string): string;
    /// <summary>8 hex characters from a new GUID, for unique scratch and capture names.</summary>
    /// <returns>The tag.</returns>
    class function UniqueTag: string;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.Temp;

const
  GUID_TAG_START = 1; { after the opening brace of TGUID.ToString }
  GUID_TAG_LEN = 8;
  MAX_ASCII = $7F;

class function TDLWorkDir.Root: string;
begin
  Result:= TPath.Combine(TDLTemp.Run.Root, 'work');
  TDirectory.CreateDirectory(Result);
end;

class function TDLWorkDir.New(const pTag: string): string;
begin
  Result:= TPath.Combine(Root, pTag + '-' + UniqueTag);
  TDirectory.CreateDirectory(Result);
  TDLTemp.Run.NoteMade(Result);
end;

class procedure TDLWorkDir.Drop(const pDir: string);
begin
  if (pDir = '') or not TDirectory.Exists(pDir) or TDLTemp.Run.DropLater(pDir) then Exit;
  { Report what cannot be deleted (results line + ErrOutput), never fail the test; the run end retries. }
  if not TDLTemp.DeleteTree(pDir, 1) then
    TDLTemp.Run.NoteUndeleted(pDir + ' -- left: ' + TDLTemp.Remnant(pDir));
end;

class procedure TDLWorkDir.WriteAsciiCrlf(const pPath, pText: string);
var
  Norm: string;
begin
  Norm:= pText.Replace(#13#10, #10).Replace(#10, #13#10);
  for var C: Char in Norm do
    if Ord(C) > MAX_ASCII then raise EEncodingError.Create('DLT.WorkDir: non-ASCII character in a fixture for ' + pPath);
  TFile.WriteAllText(pPath, Norm, TEncoding.ASCII);
end;

class function TDLWorkDir.CopyInto(const pSource, pDestDir: string): string;
begin
  Result:= TPath.Combine(pDestDir, ExtractFileName(pSource));
  TFile.Copy(pSource, Result, True);
end;

class function TDLWorkDir.UniqueTag: string;
begin
  Result:= TGUID.NewGuid.ToString.Substring(GUID_TAG_START, GUID_TAG_LEN);
end;

class function TDLWorkDir.ReadShared(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then Exit('');
  var S: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    var B: TBytes;
    SetLength(B, S.Size);
    if Length(B) > 0 then S.ReadBuffer(B[0], Length(B));
    Result:= TEncoding.UTF8.GetString(B);
  finally
    S.Free;
  end;
end;

end.
