unit DLT.WorkDir;

/// <summary>Per-test scratch folders under ONE per-run root, so the battery's
/// TEMP-growth guard is structural (PLAN-DTEST 3.3 DLTest.WorkDir).</summary>
/// <remarks>Root = %TEMP%\dltester-&lt;pid&gt;; removed at unit finalization unless
/// DL_KEEP_WORKDIR=1 (the same switch the PowerShell runners honour). Thread-safe.</remarks>

interface

type
  /// <summary>Scratch-folder factory and file helpers for tests.</summary>
  TDLWorkDir = class
  public
    /// <summary>Creates a fresh, empty folder for one test.</summary>
    /// <param name="pTag">A short readable name (fixture / test); made unique by a GUID suffix.</param>
    /// <returns>The absolute path; the folder exists.</returns>
    class function New(const pTag: string): string;
    /// <summary>Removes a folder made by New (best effort: a file a straggler holds stays).</summary>
    /// <param name="pDir">The folder; '' is ignored.</param>
    class procedure Drop(const pDir: string);
    /// <summary>The per-run root all New folders sit under.</summary>
    /// <returns>The absolute root path (created on first use).</returns>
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
  System.IOUtils;

const
  GUID_TAG_START = 1; { after the opening brace of TGUID.ToString }
  GUID_TAG_LEN = 8;
  MAX_ASCII = $7F;

var
  GRoot: string;
  GLock: TObject;

class function TDLWorkDir.Root: string;
begin
  TMonitor.Enter(GLock);
  try
    if GRoot = '' then
    begin
      GRoot:= TPath.Combine(TPath.GetTempPath, Format('dltester-%d', [GetCurrentProcessId]));
      TDirectory.CreateDirectory(GRoot);
    end;
    Result:= GRoot;
  finally
    TMonitor.Exit(GLock);
  end;
end;

class function TDLWorkDir.New(const pTag: string): string;
begin
  Result:= TPath.Combine(Root, pTag + '-' + UniqueTag);
  TDirectory.CreateDirectory(Result);
end;

class procedure TDLWorkDir.Drop(const pDir: string);
begin
  if (pDir = '') or not TDirectory.Exists(pDir) then Exit;
  if GetEnvironmentVariable('DL_KEEP_WORKDIR') = '1' then Exit;
  try
    TDirectory.Delete(pDir, True);
  except
    { A straggler holds a file: say so (the run-root sweep at exit retries), never fail the test. }
    on E: EInOutError do Writeln(ErrOutput, 'DLT.WorkDir: kept ', pDir, ' -- ', E.Message);
  end;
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
  TFile.Copy(pSource, Result, True);  // dl:ok taint-path-traversal@6735 -- REVIEWED 2026-12-02 DTEST0: test harness: DLTESTER_REPO / DLTESTER_ENGINE_EXE are set by the operator who runs the tests; trusting them is the point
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

initialization
  GLock:= TObject.Create;

finalization
  if GRoot <> '' then TDLWorkDir.Drop(GRoot);
  GLock.Free;

end.
