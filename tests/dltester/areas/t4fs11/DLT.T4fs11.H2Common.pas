unit DLT.T4fs11.H2Common;

/// <summary>Small shared helpers of the t4fs11 helper-2 twins: PowerShell-shaped text and JSON helpers (split into lines, case-insensitive -match, first-brace JSON, @(x).Count) and a private engine copy that may carry its own drag-lint.json.</summary>
/// <remarks>No state; every function is pure except NewEngine, which copies files into a folder the caller owns. Category t4fs11.</remarks>

interface

uses
  System.SysUtils,
  System.JSON;

type
  /// <summary>PowerShell-shaped helpers used by the helper-2 twins.</summary>
  TH2 = class
  public
    /// <summary>Splits text into lines like PowerShell's -split on a line feed (a trailing CR is dropped from each line).</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The lines (an empty text gives one empty line, as -split does).</returns>
    class function Lines(const pText: string): TArray<string>;
    /// <summary>PowerShell -match: a case-insensitive regular-expression search.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Match(const pText, pPattern: string): Boolean;
    /// <summary>PowerShell -cmatch: a case-sensitive regular-expression search.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function CMatch(const pText, pPattern: string): Boolean;
    /// <summary>How many lines of pText match pPattern (case-insensitive), the shape of @(... | Where-Object { $_ -match p }).Count.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>The count.</returns>
    class function CountLines(const pText, pPattern: string): Integer;
    /// <summary>The matching lines of pText joined with pSep (case-insensitive).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <param name="pSep">Separator between matching lines.</param>
    /// <returns>The joined lines.</returns>
    class function PickLines(const pText, pPattern, pSep: string): string;
    /// <summary>The runner's Json helper: parses the text between the first '{' and the last '}'.</summary>
    /// <param name="pText">Engine output.</param>
    /// <returns>The parsed value or nil; the caller owns it.</returns>
    class function JsonOf(const pText: string): TJSONValue;
    /// <summary>PowerShell @(x).Count over a JSON member: array length; an object or scalar counts 1; absent counts 0.</summary>
    /// <param name="pJ">Parent object (may be nil).</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The count.</returns>
    class function Cnt(pJ: TJSONValue; const pKey: string): Integer;
    /// <summary>A JSON member as text ('' when absent or null).</summary>
    /// <param name="pJ">Parent object (may be nil).</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The text.</returns>
    class function Str(pJ: TJSONValue; const pKey: string): string;
    /// <summary>Copies the engine exe, its DLLs, castlib files and rules folder into pDir and optionally writes a drag-lint.json there.</summary>
    /// <param name="pSrcExe">The engine exe to copy.</param>
    /// <param name="pDir">Destination folder (created).</param>
    /// <param name="pManifest">Manifest JSON text; '' writes none.</param>
    /// <returns>The path of the copied drag-lint.exe.</returns>
    class function NewEngine(const pSrcExe, pDir, pManifest: string): string;
    /// <summary>True when a platform library DB exists to copy: the runners' legacy name library-Win64.sqlite, else the current library-Win64-D13.sqlite.</summary>
    /// <returns>True when a source exists.</returns>
    class function LibAvailable: Boolean;
    /// <summary>One scratch copy per process of the platform library DB; the real file is only copied, never given to an engine.</summary>
    /// <returns>The path of the copy.</returns>
    /// <exception cref="EInOutError">Raised when the disk cannot hold the copy.</exception>
    class function LibPath: string;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir;

const
  LibLegacy = 'C:\Projects\.drag-lint\library-Win64.sqlite';  // dl:ok hardcoded-absolute-path@4d0f -- REVIEWED 2026-12-09 DTEST4F: the runners' -LibDb default; only copied into the run root, never given to an engine
  LibCurrent = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@cb9a -- REVIEWED 2026-12-09 DTEST4F: the current name of the same library; only copied into the run root, never given to an engine
  LibMargin = 1_073_741_824;

var
  GLibCopy: string;

function LibSource: string;
begin
  Result:= (if TFile.Exists(LibLegacy) then LibLegacy else if TFile.Exists(LibCurrent) then LibCurrent else '');
end;

class function TH2.Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Split([#10]);
  for var I: Integer:= 0 to High(Result) do
    if (Result[I] <> '') and (Result[I][Result[I].Length] = #13) then
      Result[I]:= Result[I].Substring(0, Result[I].Length - 1);
end;

class function TH2.Match(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TH2.CMatch(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TH2.CountLines(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in Lines(pText) do
    if Match(L, pPattern) then
      Inc(Result);
end;

class function TH2.PickLines(const pText, pPattern, pSep: string): string;
begin
  Result:= '';
  var First: Boolean:= True;
  for var L: string in Lines(pText) do
    if Match(L, pPattern) then
    begin
      Result:= Result + (if First then '' else pSep) + L;
      First:= False;
    end;
end;

class function TH2.JsonOf(const pText: string): TJSONValue;
begin
  Result:= nil;
  var A: Integer:= pText.IndexOf('{');
  var B: Integer:= pText.LastIndexOf('}');
  if (A < 0) or (B <= A) then
    Exit;
  Result:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1));
end;

class function TH2.Cnt(pJ: TJSONValue; const pKey: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  if (V = nil) or (V is TJSONNull) then
    Exit;
  Result:= (if V is TJSONArray then TJSONArray(V).Count else 1);
end;

class function TH2.Str(pJ: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  if (V <> nil) and (V is not TJSONNull) then
    Result:= (if V is TJSONString then TJSONString(V).Value else V.ToString);
end;

class function TH2.NewEngine(const pSrcExe, pDir, pManifest: string): string;
begin
  TDirectory.CreateDirectory(pDir);
  var SrcDir: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(pSrcExe));
  Result:= TPath.Combine(pDir, 'drag-lint.exe');
  TFile.Copy(pSrcExe, Result, True);
  for var F: string in TDirectory.GetFiles(SrcDir) do
  begin
    var Ext: string:= ExtractFileExt(F);
    if SameText(Ext, '.dll') or SameText(Ext, '.castlib') then
      TFile.Copy(F, TPath.Combine(pDir, ExtractFileName(F)), True);
  end;
  var RulesSrc: string:= TPath.Combine(SrcDir, 'rules');
  if TDirectory.Exists(RulesSrc) then
    for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(pDir, 'rules'), F.Substring(RulesSrc.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  if pManifest <> '' then
    TFile.WriteAllText(TPath.Combine(pDir, 'drag-lint.json'), pManifest, TEncoding.ASCII);
end;

class function TH2.LibAvailable: Boolean;
begin
  Result:= LibSource <> '';
end;

class function TH2.LibPath: string;
begin
  if (GLibCopy <> '') and TFile.Exists(GLibCopy) then
    Exit(GLibCopy);
  var Src: string:= LibSource;
  var Dir: string:= TDLWorkDir.New('t4fs11-library');
  var Free: Int64:= DiskFree(Ord(UpCase(Dir[1])) - Ord('A') + 1);
  if Free < TFile.GetSize(Src) + LibMargin then
    raise EInOutError.CreateFmt('t4fs11: not enough free disk for the library copy in %s', [Dir]);
  GLibCopy:= TPath.Combine(Dir, 'library-Win64.sqlite');
  TFile.Copy(Src, GLibCopy, False);
  Result:= GLibCopy;
end;

end.
