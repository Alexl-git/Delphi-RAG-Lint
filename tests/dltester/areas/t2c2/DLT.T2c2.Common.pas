unit DLT.T2c2.Common;

/// <summary>Shared helpers of the DTEST2c helper-2 twins: a scratch fixture folder, ASCII fixture
/// writing, the `context` verb in-process, and the section / regex helpers the old runners
/// each re-implemented.</summary>
/// <remarks>Scratch folders come from TDLTemp.NewTestDir (deleted when the fixture ends). Every call
/// runs in-process through TDLEngine: one Run at a time. Output is normalised to LF so a regex
/// written against a PowerShell `n-joined bundle reads the same here.</remarks>

interface


uses
  System.JSON,
  DLT.Engine;

const
  /// <summary>Default length of TC2.Head.</summary>
  HEAD_LEN = 160;

type
  /// <summary>Static helpers for the t2c2 twins.</summary>
  TC2 = class
  public
    /// <summary>Makes a fixture-scoped scratch folder with a src subfolder.</summary>
    /// <param name="pFixture">Fixture name, used in the folder name.</param>
    /// <param name="pSrc">Out: the src folder.</param>
    /// <returns>The scratch folder (deleted when the fixture ends).</returns>
    class function NewDir(const pFixture: string; out pSrc: string): string;
    /// <summary>Writes a fixture file as 7-bit ASCII with CRLF line ends.</summary>
    /// <param name="pDir">Target folder.</param>
    /// <param name="pName">File name.</param>
    /// <param name="pText">Text; LF or CRLF.</param>
    /// <exception cref="EEncodingError">The text holds a non-ASCII character.</exception>
    class procedure Put(const pDir, pName, pText: string);
    /// <summary>Runs `index &lt;pSrc&gt; --db &lt;pDb&gt;` in-process.</summary>
    /// <param name="pSrc">Folder to index.</param>
    /// <param name="pDb">Database path to create.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <returns>The run result.</returns>
    class function Index(const pSrc, pDb, pWork: string): TDLRunResult;
    /// <summary>Runs `context --task &lt;pTask&gt; --db &lt;pDb&gt; --format &lt;pFormat&gt; ...` in-process.</summary>
    /// <param name="pDb">Index database.</param>
    /// <param name="pTask">The --task text (may hold spaces).</param>
    /// <param name="pExtra">Extra arguments after the format.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <param name="pFormat">markdown (default) or json.</param>
    /// <returns>The run result with StdOut and StdErr normalised to LF.</returns>
    class function Ctx(const pDb, pTask: string; const pExtra: array of string; const pWork: string;
      const pFormat: string = 'markdown'): TDLRunResult;
    /// <summary>Replaces CRLF with LF.</summary>
    /// <param name="pText">Any text.</param>
    /// <returns>The LF-only text.</returns>
    class function Lf(const pText: string): string;
    /// <summary>The body of a `## Head` section of a bundle, up to the next `## ` or the end.</summary>
    /// <param name="pText">The bundle (LF).</param>
    /// <param name="pHead">Heading text after `## `.</param>
    /// <param name="pLoose">True: the heading line may carry a suffix; False: the heading line is exactly pHead.</param>
    /// <returns>The section body; '' when the heading is absent.</returns>
    class function Section(const pText, pHead: string; pLoose: Boolean = True): string;
    /// <summary>Case-INSENSITIVE regex search, the semantics of a PowerShell -match.</summary>
    /// <param name="pText">Text to search.</param>
    /// <param name="pPattern">Regular expression.</param>
    /// <returns>True when it matches anywhere.</returns>
    class function Has(const pText, pPattern: string): Boolean;
    /// <summary>Case-SENSITIVE regex search, the semantics of a PowerShell -cmatch.</summary>
    /// <param name="pText">Text to search.</param>
    /// <param name="pPattern">Regular expression.</param>
    /// <returns>True when it matches anywhere.</returns>
    class function HasC(const pText, pPattern: string): Boolean;
    /// <summary>Squashes LF to ' / ' for an assertion message.</summary>
    /// <param name="pText">Any text.</param>
    /// <returns>The one-line text.</returns>
    class function Flat(const pText: string): string;
    /// <summary>The first pLen characters of a text, for an assertion message.</summary>
    /// <param name="pText">Any text.</param>
    /// <param name="pLen">Maximum length.</param>
    /// <returns>The prefix.</returns>
    class function Head(const pText: string; pLen: Integer = HEAD_LEN): string;
    /// <summary>A routine body of pLines assignment lines (begin ... end;), as the cap fixtures use.</summary>
    /// <param name="pLines">Number of `FX := FX + 1;` lines.</param>
    /// <param name="pExtra">Optional extra first statement (e.g. 'Helper;'); '' for none.</param>
    /// <returns>The body text (LF).</returns>
    class function Body(pLines: Integer; const pExtra: string): string;
    /// <summary>The implementation text of the cap fixtures: TBig (Helper 40 lines, Alpha and Beta 25 calling Helper, Bulky 100, Focus 100 calling Helper) and TSmall (One, Two).</summary>
    /// <returns>The routine bodies (LF), to follow the `implementation` keyword.</returns>
    class function CapImpl: string;
    /// <summary>Parses the JSON object that starts at the first '{' of a text.</summary>
    /// <param name="pText">Verb output.</param>
    /// <returns>The object, or nil when the text holds none. The caller frees it.</returns>
    class function Json(const pText: string): TJSONObject;
    /// <summary>Parses the JSON array that starts at the first [ of a text.</summary>
    /// <param name="pText">Verb output.</param>
    /// <returns>The array, or nil when the text holds none. The caller frees it.</returns>
    class function JsonArr(const pText: string): TJSONArray;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Temp,
  DLT.WorkDir;
const
  HELPER_LINES = 40;
  MID_LINES = 25;
  BIG_LINES = 100;


class function TC2.NewDir(const pFixture: string; out pSrc: string): string;
begin
  Result:= TDLTemp.NewTestDir(pFixture, 'fx');
  pSrc:= TPath.Combine(Result, 'src');
  TDirectory.CreateDirectory(pSrc);
end;

class procedure TC2.Put(const pDir, pName, pText: string);
begin
  TDirectory.CreateDirectory(pDir);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pDir, pName), pText);
end;

class function TC2.Index(const pSrc, pDb, pWork: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(['index', pSrc, '--db', pDb], pWork);
end;

class function TC2.Lf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
end;

class function TC2.Ctx(const pDb, pTask: string; const pExtra: array of string; const pWork: string;
  const pFormat: string): TDLRunResult;
begin
  var Args: TArray<string>:= ['context', '--task', pTask, '--db', pDb, '--format', pFormat];
  for var A: string in pExtra do
    Args:= Args + [A];
  Result:= TDLEngine.Run(Args, pWork);
  Result.StdOut:= Lf(Result.StdOut);
  Result.StdErr:= Lf(Result.StdErr);
end;

class function TC2.Section(const pText, pHead: string; pLoose: Boolean): string;
begin
  var Pat: string:= '(?s)## ' + TRegEx.Escape(pHead) + (if pLoose then '[^\n]*' else '') + '\n(.*?)(\n## |\z)';
  var M: TMatch:= TRegEx.Match(pText, Pat, [roIgnoreCase]);
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

class function TC2.Has(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TC2.HasC(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class function TC2.Flat(const pText: string): string;
begin
  Result:= pText.Replace(#10, ' / ');
end;

class function TC2.Head(const pText: string; pLen: Integer): string;
begin
  Result:= pText.Substring(0, Min(pLen, pText.Length));
end;

class function TC2.Body(pLines: Integer; const pExtra: string): string;
begin
  Result:= 'begin' + #10;
  if pExtra <> '' then
    Result:= Result + '  ' + pExtra + #10;
  for var I: Integer:= 1 to pLines do
    Result:= Result + '  FX := FX + 1;' + #10;
  Result:= Result + 'end;' + #10;
end;

class function TC2.CapImpl: string;
begin
  Result:= 'procedure TBig.Helper;' + #10 + Body(HELPER_LINES, '') + #10
    + 'procedure TBig.Alpha;' + #10 + Body(MID_LINES, 'Helper;') + #10
    + 'procedure TBig.Beta;' + #10 + Body(MID_LINES, 'Helper;') + #10
    + 'procedure TBig.Bulky;' + #10 + Body(BIG_LINES, '') + #10
    + 'procedure TBig.Focus;' + #10 + Body(BIG_LINES, 'Helper;') + #10
    + 'procedure TSmall.One;' + #10 + 'begin' + #10 + 'end;' + #10 + #10
    + 'procedure TSmall.Two;' + #10 + 'begin' + #10 + 'end;' + #10;
end;

class function TC2.Json(const pText: string): TJSONObject;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('{');
  if B < 0 then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  if V is TJSONObject then
    Result:= TJSONObject(V)
  else
    V.Free;
end;

class function TC2.JsonArr(const pText: string): TJSONArray;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('[');
  if B < 0 then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  if V is TJSONArray then
    Result:= TJSONArray(V)
  else
    V.Free;
end;

end.
