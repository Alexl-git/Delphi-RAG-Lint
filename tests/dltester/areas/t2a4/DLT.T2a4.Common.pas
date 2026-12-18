unit DLT.T2a4.Common;

/// <summary>Shared helpers of the "t2a4" twins (DTEST2a helper 4): JSON reading of verb output, regex line
/// counting, ASCII fixture writing.</summary>
/// <remarks>Every engine call still runs through TDLEngine / TDLProcess; this unit only reads results.</remarks>

interface

uses
  System.SysUtils,
  System.JSON;

type
  /// <summary>The compile closure printed by `index --project --dry-run`.</summary>
  TClosure = record
    /// <summary>Whole captured output (stdout then stderr).</summary>
    Raw: string;
    /// <summary>The N of the closure header line, -1 when the line is missing.</summary>
    Count: Integer;
    /// <summary>The listed files (the two-space-indented lines after the header).</summary>
    Files: TArray<string>;
    /// <summary>True when the dry run left a DB file behind (it must not).</summary>
    DbWritten: Boolean;
    /// <summary>Tells whether a path is listed (case-insensitive, full path).</summary>
    /// <param name="pPath">Absolute path.</param>
    /// <returns>True when listed.</returns>
    function Has(const pPath: string): Boolean;
    /// <summary>Counts the listed files with a given file name (case-insensitive).</summary>
    /// <param name="pLeaf">File name only.</param>
    /// <returns>The number of listed files.</returns>
    function LeafCount(const pLeaf: string): Integer;
    /// <summary>The listing as one line for an assertion message.</summary>
    /// <returns>Files joined by a bar.</returns>
    function Show: string;
  end;

  /// <summary>Static helpers for the t2a4 twins.</summary>
  TT2a = class
  public
    /// <summary>Runs `index --project` with --dry-run (no DB is written) and reads the closure listing.</summary>
    /// <param name="pWork">Scratch folder (also the working directory and home of the unused DB / library paths).</param>
    /// <param name="pDir">Folder holding the project file.</param>
    /// <param name="pFile">Project file name (.dproj or .dpr).</param>
    /// <returns>The parsed closure.</returns>
    class function Closure(const pWork, pDir, pFile: string): TClosure;
    /// <summary>Sets (or with '' clears) a process environment variable.</summary>
    /// <param name="pName">Variable name.</param>
    /// <param name="pValue">New value; '' removes it.</param>
    class procedure SetEnv(const pName, pValue: string);
    /// <summary>Parses the JSON document inside a verb's stdout (skips any text before the first bracket).</summary>
    /// <param name="pText">The captured stdout.</param>
    /// <returns>The parsed value (caller frees) or nil when the text holds no JSON.</returns>
    class function Parse(const pText: string): TJSONValue;
    /// <summary>Reads one member of a JSON object as text.</summary>
    /// <param name="pObj">The object; nil reads as '&lt;nil&gt;'.</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The string value, the lower-case literal for a bool/number, or '&lt;absent&gt;' when the member is missing.</returns>
    class function Str(const pObj: TJSONObject; const pKey: string): string;
    /// <summary>The first object of a parsed document that is an object or an array of objects.</summary>
    /// <param name="pRoot">Parsed value.</param>
    /// <returns>The object, or nil.</returns>
    class function FirstObject(const pRoot: TJSONValue): TJSONObject;
    /// <summary>Finds the object of an array of objects whose member equals a value.</summary>
    /// <param name="pRoot">Parsed value (array or single object).</param>
    /// <param name="pKey">Member name.</param>
    /// <param name="pValue">Wanted text.</param>
    /// <returns>The first match, or nil.</returns>
    class function Find(const pRoot: TJSONValue; const pKey, pValue: string): TJSONObject;
    /// <summary>Counts the lines of a text matching a regular expression.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">Regex (per line).</param>
    /// <returns>The number of matching lines.</returns>
    class function LinesMatching(const pText, pPattern: string): Integer;
    /// <summary>Tells whether any line of a text matches a regular expression.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">Regex (multi-line mode, ^ and $ match per line).</param>
    /// <returns>True on a match.</returns>
    class function Matches(const pText, pPattern: string): Boolean;
    /// <summary>Writes a file as 7-bit ASCII with CRLF line ends, replacing the caller's line breaks.</summary>
    /// <param name="pPath">Target file; its folder is created.</param>
    /// <param name="pLines">The lines.</param>
    class procedure Put(const pPath: string; const pLines: array of string);
    /// <summary>Joins lines with CRLF (final CRLF included).</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The text.</returns>
    class function Join(const pLines: array of string): string;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

function TClosure.Has(const pPath: string): Boolean;
begin
  Result:= False;
  for var F: string in Files do
    if SameText(F, pPath) then Exit(True);
end;

function TClosure.LeafCount(const pLeaf: string): Integer;
begin
  Result:= 0;
  for var F: string in Files do
    if SameText(TPath.GetFileName(F), pLeaf) then Inc(Result);
end;

function TClosure.Show: string;
begin
  Result:= '';
  for var F: string in Files do
    Result:= Result + (if Result = '' then '' else ' | ') + F;
end;

class function TT2a.Closure(const pWork, pDir, pFile: string): TClosure;
begin
  var Db: string:= TPath.Combine(pWork, 'dry-' + TDLWorkDir.UniqueTag + '.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(pDir, pFile), '--db', Db, '--library-db',
    'none', '--dry-run'], pWork);
  Result.Raw:= R.StdOut + R.StdErr;
  Result.Count:= -1;
  Result.Files:= nil;
  Result.DbWritten:= TFile.Exists(Db);
  var Lines: TArray<string>:= Result.Raw.Replace(#13#10, #10).Split([#10]);
  var Start: Integer:= -1;
  for var I: Integer:= 0 to High(Lines) do
  begin
    var M: TMatch:= TRegEx.Match(Lines[I], '^Compile closure: (\d+) file');
    if M.Success then
    begin
      Start:= I;
      Result.Count:= StrToInt(M.Groups[1].Value);
      Break;
    end;
  end;
  if Start >= 0 then
    for var J: Integer:= Start + 1 to High(Lines) do
    begin
      if not TRegEx.IsMatch(Lines[J], '^  \S') then Break;
      Result.Files:= Result.Files + [Lines[J].Trim];
    end;
end;

class procedure TT2a.SetEnv(const pName, pValue: string);
begin
  if pValue = '' then SetEnvironmentVariable(PChar(pName), nil) else SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

class function TT2a.Parse(const pText: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOfAny(['[', '{']);
  if B < 0 then Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

class function TT2a.Str(const pObj: TJSONObject; const pKey: string): string;
begin
  if pObj = nil then Exit('<nil>');
  var V: TJSONValue:= pObj.GetValue(pKey);
  if V = nil then Exit('<absent>');
  Result:= if V is TJSONString then V.Value else V.ToString.ToLower;
end;

class function TT2a.FirstObject(const pRoot: TJSONValue): TJSONObject;
begin
  Result:= nil;
  if pRoot is TJSONObject then Exit(TJSONObject(pRoot));
  if (pRoot is TJSONArray) and (TJSONArray(pRoot).Count > 0) and (TJSONArray(pRoot).Items[0] is TJSONObject) then
    Result:= TJSONObject(TJSONArray(pRoot).Items[0]);
end;

class function TT2a.Find(const pRoot: TJSONValue; const pKey, pValue: string): TJSONObject;
begin
  Result:= nil;
  if pRoot is TJSONObject then
  begin
    if Str(TJSONObject(pRoot), pKey) = pValue then Result:= TJSONObject(pRoot);
    Exit;
  end;
  if pRoot is TJSONArray then
    for var I: Integer:= 0 to TJSONArray(pRoot).Count - 1 do
      if (TJSONArray(pRoot).Items[I] is TJSONObject) and (Str(TJSONObject(TJSONArray(pRoot).Items[I]), pKey) = pValue) then
        Exit(TJSONObject(TJSONArray(pRoot).Items[I]));
end;

class function TT2a.LinesMatching(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, pPattern) then Inc(Result);
end;

class function TT2a.Matches(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roMultiLine]);
end;

class function TT2a.Join(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #13#10;
end;

class procedure TT2a.Put(const pPath: string; const pLines: array of string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TDLWorkDir.WriteAsciiCrlf(pPath, Join(pLines));
end;

end.
