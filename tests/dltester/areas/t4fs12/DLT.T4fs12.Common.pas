unit DLT.T4fs12.Common;

/// <summary>Shared helpers of the t4fs12 twins (DTEST4F slice 12, 1.68/1.69): a private engine COPY with a manifest of its own beside it (the runners' "engine copy in TEMP with its OWN drag-lint.json"), one spawned engine call with the runners' merged text, and the runners' size+mtime stamp.</summary>
/// <remarks>Never touches a real DB: the stamp reads only file attributes (the runners' Get-Stamp), the engine copy lives in the caller's scratch folder. Category t4fs12.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process;

const
  /// <summary>The runners' Invoke-Engine timeout in milliseconds (180 s).</summary>
  DefaultTimeoutMs = 180000;
  /// <summary>Bits of a FILETIME / file size half.</summary>
  DwordBits = 32;

type
  /// <summary>Static helpers of the t4fs12 twins.</summary>
  TT4s12 = class
  public
    /// <summary>Copies the private engine (drag-lint.exe, every .dll and .castlib beside it, the rules folder) into pDir; it never copies a drag-lint.json.</summary>
    /// <param name="pDir">Target folder (created when missing).</param>
    /// <returns>Absolute path of the copy's drag-lint.exe.</returns>
    /// <exception cref="EFileNotFoundException">No engine exe (DLTESTER_ENGINE_EXE unset).</exception>
    class function EngineCopy(const pDir: string): string;
    /// <summary>Writes pText beside an engine copy as its drag-lint.json (ASCII, CRLF).</summary>
    /// <param name="pDir">The engine copy folder.</param>
    /// <param name="pText">The manifest text.</param>
    class procedure WriteManifest(const pDir, pText: string);
    /// <summary>Spawns an engine exe and returns the runners' Invoke-Engine text: stdout, a line feed, stderr.</summary>
    /// <param name="pExe">The engine exe.</param>
    /// <param name="pCwd">Working directory.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pTimeoutMs">Hard limit (the job is killed at expiry; the result is code -1, text TIMEOUT).</param>
    /// <returns>Exit code, stdout and stderr.</returns>
    class function Go(const pExe, pCwd: string; const pArgs: array of string; pTimeoutMs: Cardinal): TDLProcResult; overload;
    /// <summary>Go with the runners' Invoke-Engine timeout (DefaultTimeoutMs).</summary>
    /// <param name="pExe">The engine exe.</param>
    /// <param name="pCwd">Working directory.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <returns>Exit code, stdout and stderr.</returns>
    class function Go(const pExe, pCwd: string; const pArgs: array of string): TDLProcResult; overload;
    /// <summary>The runners' Get-Stamp: 'absent', else "size|last-write ticks (100 ns, UTC)" read from the file attributes only.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The stamp text.</returns>
    class function Stamp(const pPath: string): string;
    /// <summary>The runners' Test-SamePath: both non-empty, same full path ignoring case and a trailing backslash; a relative path is relative to pCwd.</summary>
    /// <param name="pA">First path.</param>
    /// <param name="pB">Second path.</param>
    /// <param name="pCwd">Folder a relative path belongs to.</param>
    /// <returns>True when they name the same path.</returns>
    class function SamePath(const pA, pB, pCwd: string): Boolean;
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths;

class function TT4s12.EngineCopy(const pDir: string): string;
begin
  var Src: string:= TDLPaths.EngineExe;
  if Src = '' then
    raise EFileNotFoundException.Create('no engine exe: set DLTESTER_ENGINE_EXE');
  var Dir: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(Src));
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(Dir) do
  begin
    var N: string:= ExtractFileName(F);
    if SameText(N, 'drag-lint.exe') or SameText(ExtractFileExt(N), '.dll') or SameText(ExtractFileExt(N), '.castlib') then
      TFile.Copy(F, TPath.Combine(pDir, N), True);
  end;
  var RulesSrc: string:= TPath.Combine(Dir, 'rules');
  if TDirectory.Exists(RulesSrc) then
    for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(pDir, 'rules'), F.Substring(RulesSrc.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  Result:= TPath.Combine(pDir, 'drag-lint.exe');
end;

class procedure TT4s12.WriteManifest(const pDir, pText: string);
begin
  TFile.WriteAllText(TPath.Combine(pDir, 'drag-lint.json'), pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

class function TT4s12.Go(const pExe, pCwd: string; const pArgs: array of string): TDLProcResult;
begin
  Result:= Go(pExe, pCwd, pArgs, DefaultTimeoutMs);
end;

class function TT4s12.Go(const pExe, pCwd: string; const pArgs: array of string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  Result:= TDLProcess.Run(pExe, pArgs, pCwd, pTimeoutMs);
  if Result.TimedOut then
  begin
    Result.ExitCode:= -1;
    Result.StdOut:= 'TIMEOUT';
    Result.StdErr:= '';
  end;
end;

class function TT4s12.Stamp(const pPath: string): string;
begin
  var D: TWin32FileAttributeData;
  if not GetFileAttributesEx(PChar(pPath), GetFileExInfoStandard, @D) then
    Exit('absent');
  var Size: Int64:= (Int64(D.nFileSizeHigh) shl DwordBits) or D.nFileSizeLow;
  var Ticks: Int64:= (Int64(D.ftLastWriteTime.dwHighDateTime) shl DwordBits) or D.ftLastWriteTime.dwLowDateTime;
  Result:= Size.ToString + '|' + Ticks.ToString;
end;

class function TT4s12.SamePath(const pA, pB, pCwd: string): Boolean;
begin
  if (pA = '') or (pB = '') then
    Exit(False);
  try
    var Fa: string:= TPath.GetFullPath(if TPath.IsPathRooted(pA) then pA else TPath.Combine(pCwd, pA));
    var Fb: string:= TPath.GetFullPath(if TPath.IsPathRooted(pB) then pB else TPath.Combine(pCwd, pB));
    Result:= SameText(Fa.TrimRight(['\']), Fb.TrimRight(['\']));
  except
    on Exception do
      Result:= False;
  end;
end;

end.
