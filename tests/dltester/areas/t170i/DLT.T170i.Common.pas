unit DLT.T170i.Common;

/// <summary>Shared helpers of the t170i twins (IDXTWINS, 1.70.1): spawned engine calls with an optional environment variable, an engine copy,
/// ASCII fixture writing that creates its folder, and the file list of a scratch index.</summary>
/// <remarks>Only the folders and DBs handed in are touched; no real project or library DB is opened. Category t170i.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process;

type
  /// <summary>Helpers of the t170i twins.</summary>
  TI17 = class
  public
    /// <summary>Spawns the engine and waits for it.</summary>
    /// <param name="pExe">The engine exe.</param>
    /// <param name="pArgs">The arguments.</param>
    /// <param name="pCwd">The working directory; empty keeps the tester's own.</param>
    /// <returns>Exit code and captured output.</returns>
    class function Eng(const pExe: string; const pArgs: array of string; const pCwd: string): TDLProcResult;
    /// <summary>Spawns the engine with one environment variable set for this call only.</summary>
    /// <param name="pExe">The engine exe.</param>
    /// <param name="pArgs">The arguments.</param>
    /// <param name="pCwd">The working directory.</param>
    /// <param name="pEnvName">The variable name.</param>
    /// <param name="pEnvValue">The value; empty clears it for the call.</param>
    /// <returns>Exit code and captured output.</returns>
    /// <remarks>The variable is restored to unset afterwards; the tester runs one test at a time.</remarks>
    class function EngEnv(const pExe: string; const pArgs: array of string; const pCwd, pEnvName, pEnvValue: string): TDLProcResult;
    /// <summary>Copies an engine (exe, every dll, the rules folder) into a folder.</summary>
    /// <param name="pSrcExe">The engine exe to copy.</param>
    /// <param name="pDestDir">The destination folder; created.</param>
    class procedure CopyEngine(const pSrcExe, pDestDir: string);
    /// <summary>Writes 7-bit ASCII text with CRLF line ends, creating the folder.</summary>
    /// <param name="pPath">The file.</param>
    /// <param name="pText">The text; LF or CRLF.</param>
    class procedure Put(const pPath, pText: string);
    /// <summary>Reads a fixture of this area (tests\dltester\areas\t170i\fixtures) as ASCII text, without its final line end (the runners' here-string has none).</summary>
    /// <param name="pName">The fixture file name.</param>
    /// <returns>The text.</returns>
    class function Fix(const pName: string): string;
    /// <summary>Writes a fixture of this area to a path (ASCII, CRLF), creating the folder.</summary>
    /// <param name="pPath">The target file.</param>
    /// <param name="pName">The fixture file name.</param>
    class procedure PutFix(const pPath, pName: string);
    /// <summary>The paths of the files table of a scratch index, sorted.</summary>
    /// <param name="pDb">The scratch DB; a missing DB or table gives an empty list.</param>
    /// <returns>The paths.</returns>
    class function DbFiles(const pDb: string): TArray<string>;
    /// <summary>Whether a path list holds a path ending in a backslash and the leaf (case-insensitive).</summary>
    /// <param name="pFiles">The paths.</param>
    /// <param name="pLeaf">The file name.</param>
    /// <returns>True when one path ends in \leaf.</returns>
    class function HasLeaf(const pFiles: TArray<string>; const pLeaf: string): Boolean;
    /// <summary>The leaf names of a path list joined by comma, for a detail text.</summary>
    /// <param name="pFiles">The paths.</param>
    /// <returns>The joined leaves.</returns>
    class function Leaves(const pFiles: TArray<string>): string;
    /// <summary>Splits a text into lines (CRLF or LF).</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The lines, empty ones kept.</returns>
    class function Lines(const pText: string): TArray<string>;
  end;

const
  CChildTimeoutMs = 600000;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T4fs8.Common;

class function TI17.Eng(const pExe: string; const pArgs: array of string; const pCwd: string): TDLProcResult;
begin
  Result:= TDLProcess.Run(pExe, pArgs, pCwd, CChildTimeoutMs);
end;

class function TI17.EngEnv(const pExe: string; const pArgs: array of string; const pCwd, pEnvName, pEnvValue: string): TDLProcResult;
begin
  SetEnvironmentVariable(PChar(pEnvName), (if pEnvValue = '' then nil else PChar(pEnvValue)));
  try
    Result:= Eng(pExe, pArgs, pCwd);
  finally
    SetEnvironmentVariable(PChar(pEnvName), nil);
  end;
end;

class procedure TI17.CopyEngine(const pSrcExe, pDestDir: string);
begin
  var Src: string:= ExtractFileDir(pSrcExe);
  TDirectory.CreateDirectory(pDestDir);
  TFile.Copy(pSrcExe, TPath.Combine(pDestDir, 'drag-lint.exe'), True);
  for var F: string in TDirectory.GetFiles(Src, '*.dll') do
    TFile.Copy(F, TPath.Combine(pDestDir, ExtractFileName(F)), True);
  var Rules: string:= TPath.Combine(Src, 'rules');
  if TDirectory.Exists(Rules) then
    for var F: string in TDirectory.GetFiles(Rules, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(pDestDir, 'rules'), F.Substring(Rules.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
end;

class procedure TI17.Put(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  TDLWorkDir.WriteAsciiCrlf(pPath, pText);
end;

class function TI17.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t170i\fixtures\' + pName), TEncoding.ASCII).TrimRight([#10, #13]);
end;

class procedure TI17.PutFix(const pPath, pName: string);
begin
  Put(pPath, Fix(pName));
end;

class function TI17.DbFiles(const pDb: string): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(pDb) then
    Exit;
  try
    var L: string:= TS8Sql.Scalar(pDb, 'select group_concat(path, char(10)) from (select path from files order by path)');
    if L <> '' then
      Result:= L.Split([#10]);
  except
    on E: Exception do
      Result:= nil;
  end;
end;

class function TI17.HasLeaf(const pFiles: TArray<string>; const pLeaf: string): Boolean;
begin
  Result:= False;
  for var F: string in pFiles do
    if F.EndsWith('\' + pLeaf, True) then
      Exit(True);
end;

class function TI17.Leaves(const pFiles: TArray<string>): string;
begin
  Result:= '';
  for var F: string in pFiles do
    Result:= Result + (if Result = '' then '' else ', ') + ExtractFileName(F);
end;

class function TI17.Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

end.
