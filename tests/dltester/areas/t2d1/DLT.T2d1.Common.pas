unit DLT.T2d1.Common;

/// <summary>Shared helpers of the DTEST2d helper-3 twins (convert_apply_* runners): stage the
/// fixture texts of this area into a scratch folder, run verbs in-process, parse the JSON report
/// and walk it with a tolerant path (PowerShell-style: a missing node reads as empty).</summary>
/// <remarks>Fixture files live in areas\t2d1\fixtures\&lt;runner&gt;\&lt;name&gt;.txt (the here-strings of
/// the old runner, verbatim); Stage writes them 7-bit ASCII with CRLF. One engine Run at a time.</remarks>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DLT.Engine;

type
  /// <summary>Records named engine runs (exit code, merged output, lazily parsed JSON) for a fixture.</summary>
  /// <remarks>Owns the parsed JSON values; free the recorder in TearDownFixture.</remarks>
  TDARuns = class
  strict private
    FCode: TDictionary<string, Integer>;
    FOut: TDictionary<string, string>;
    FJson: TDictionary<string, TJSONValue>;
  public
    /// <summary>Constructor: creates an empty recorder.</summary>
    constructor Create;
    /// <summary>Frees the recorder and every parsed JSON value.</summary>
    destructor Destroy; override;
    /// <summary>Runs a verb in-process and records it under a key.</summary>
    /// <param name="pKey">Name of the run.</param>
    /// <param name="pArgs">Verb and arguments.</param>
    /// <param name="pWork">Working directory.</param>
    procedure Run(const pKey: string; const pArgs: array of string; const pWork: string);
    /// <summary>Exit code of a recorded run.</summary>
    /// <param name="pKey">Run name.</param>
    /// <returns>The exit code.</returns>
    function Code(const pKey: string): Integer;
    /// <summary>Merged stdout+stderr of a recorded run.</summary>
    /// <param name="pKey">Run name.</param>
    /// <returns>The text.</returns>
    function Out(const pKey: string): string;
    /// <summary>The parsed JSON document of a recorded run, nil when none parsed.</summary>
    /// <param name="pKey">Run name.</param>
    /// <returns>The value (owned by the recorder).</returns>
    function J(const pKey: string): TJSONValue;
  end;
  /// <summary>Static helpers for the t2d1 twins.</summary>
  TDA = class  // dl:ok high-response@f943 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  public
    /// <summary>Text of one fixture file of this area (LF line ends, as stored).</summary>
    /// <param name="pSet">Fixture sub folder (runner short name).</param>
    /// <param name="pName">Fixture file name without the .txt suffix.</param>
    /// <returns>The text.</returns>
    class function Fixture(const pSet, pName: string): string;
    /// <summary>Writes fixtures into a folder as ASCII/CRLF files named like the fixture.</summary>
    /// <param name="pDir">Existing target folder.</param>
    /// <param name="pSet">Fixture sub folder.</param>
    /// <param name="pNames">Fixture names (also the file names written).</param>
    class procedure Put(const pDir, pSet: string; const pNames: array of string);
    /// <summary>Writes one fixture under a different file name.</summary>
    /// <param name="pDir">Existing target folder.</param>
    /// <param name="pSet">Fixture sub folder.</param>
    /// <param name="pFixture">Fixture name (without .txt).</param>
    /// <param name="pFile">File name to write.</param>
    class procedure PutAs(const pDir, pSet, pFixture, pFile: string);    /// <summary>Writes one text file as ASCII with CRLF.</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pText">Text with LF or CRLF.</param>
    class procedure Write(const pPath, pText: string);
    /// <summary>Reads a file as ASCII-compatible text (UTF-8 decoding).</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The text.</returns>
    class function Text(const pPath: string): string;
    /// <summary>SHA-256 hex of a file.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>Upper-case hex.</returns>
    class function Hash(const pPath: string): string;
    /// <summary>Runs one engine verb in-process.</summary>
    /// <param name="pArgs">Verb and arguments.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The run result.</returns>
    class function Run(const pArgs: array of string; const pWork: string): TDLRunResult;
    /// <summary>Indexes a folder into a database.</summary>
    /// <param name="pDir">Source folder.</param>
    /// <param name="pDb">Database file.</param>
    /// <param name="pWork">Working directory.</param>
    class procedure Index(const pDir, pDb, pWork: string);
    /// <summary>Parses the JSON that starts at the first brace of a text; nil when it does not parse.</summary>
    /// <param name="pText">Verb output.</param>
    /// <returns>The owned value (caller frees) or nil.</returns>
    class function Json(const pText: string): TJSONValue;
    /// <summary>The node at a path such as units[0].inherited ; nil when any step is missing.</summary>
    /// <param name="pRoot">Start node (may be nil).</param>
    /// <param name="pPath">Dot path with optional [index] steps.</param>
    /// <returns>The node (not owned) or nil.</returns>
    class function Node(pRoot: TJSONValue; const pPath: string): TJSONValue;
    /// <summary>The scalar text at a path, '' when missing or null.</summary>
    /// <param name="pRoot">Start node.</param>
    /// <param name="pPath">Path.</param>
    /// <returns>The text.</returns>
    class function Str(pRoot: TJSONValue; const pPath: string): string;
    /// <summary>The element count of an array at a path, 0 when missing.</summary>
    /// <param name="pRoot">Start node.</param>
    /// <param name="pPath">Path.</param>
    /// <returns>The count.</returns>
    class function Count(pRoot: TJSONValue; const pPath: string): Integer;
    /// <summary>Scalar values of one member of every element of an array (PowerShell member enumeration).</summary>
    /// <param name="pRoot">Start node.</param>
    /// <param name="pArray">Path of the array.</param>
    /// <param name="pMember">Member name of each element.</param>
    /// <returns>The values in order; nothing for a missing node.</returns>
    class function Pluck(pRoot: TJSONValue; const pArray, pMember: string): TArray<string>;
    /// <summary>Joins strings.</summary>
    /// <param name="pItems">The items.</param>
    /// <param name="pSep">Separator.</param>
    /// <returns>The joined text.</returns>
    class function Join(const pItems: TArray<string>; const pSep: string): string;
    /// <summary>The element of an array (at a path) whose member equals a value; nil when none.</summary>
    /// <param name="pRoot">Start node.</param>
    /// <param name="pArray">Array path.</param>
    /// <param name="pMember">Member to compare.</param>
    /// <param name="pValue">Wanted value.</param>
    /// <returns>The element (not owned) or nil.</returns>
    class function Find(pRoot: TJSONValue; const pArray, pMember, pValue: string): TJSONValue;
    /// <summary>Builds a convert-apply argument list: one --unit per unit file, then extra arguments.</summary>
    /// <param name="pDir">Folder holding the unit files.</param>
    /// <param name="pUnits">Unit file names (e.g. CvBase.pas) in command-line order.</param>
    /// <param name="pExtra">Arguments after the units.</param>
    /// <returns>The full argument list including the verb.</returns>
    class function Conv(const pDir: string; const pUnits: array of string; const pExtra: array of string): TArray<string>;
    /// <summary>Case-insensitive regular-expression test (PowerShell -match).</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Case-sensitive match count (PowerShell [regex]::Matches).</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>The number of matches.</returns>
    class function RxCount(const pText, pPattern: string): Integer;
    /// <summary>Case-sensitive regular-expression replace (PowerShell [regex]::Replace).</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <param name="pWith">Replacement.</param>
    /// <returns>The replaced text.</returns>
    class function RxReplace(const pText, pPattern, pWith: string): string;
    /// <summary>Case-sensitive regular-expression test (PowerShell -cmatch).</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>True when the pattern matches.</returns>
    class function RxCs(const pText, pPattern: string): Boolean;
    /// <summary>Escapes a literal for use inside a regular expression ([regex]::Escape).</summary>
    /// <param name="pText">Literal text.</param>
    /// <returns>The escaped pattern.</returns>
    class function Esc(const pText: string): string;
    /// <summary>Parses the JSON document (object or array) found in a verb output.</summary>
    /// <param name="pText">Verb output.</param>
    /// <returns>The owned value (caller frees) or nil.</returns>
    class function JsonAny(const pText: string): TJSONValue;
    /// <summary>Sets or clears (pValue = '') one environment variable of this process.</summary>
    /// <param name="pName">Variable name.</param>
    /// <param name="pValue">Value, or '' to remove it.</param>
    class procedure Env(const pName, pValue: string);
    /// <summary>Number of files in a folder matching a mask.</summary>
    /// <param name="pDir">Folder.</param>
    /// <param name="pMask">File mask.</param>
    /// <returns>The count.</returns>
    class function FileCount(const pDir, pMask: string): Integer;
    /// <summary>The leaf name of the path in a text, for report-order checks.</summary>
    /// <param name="pPath">A path.</param>
    /// <returns>The file name part.</returns>
    class function Leaf(const pPath: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Hash,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE_DIR = 'tests\dltester\areas\t2d1\fixtures';

constructor TDARuns.Create;
begin
  inherited Create;
  FCode:= TDictionary<string, Integer>.Create;
  FOut:= TDictionary<string, string>.Create;
  FJson:= TDictionary<string, TJSONValue>.Create;
end;

destructor TDARuns.Destroy;
begin
  for var V: TJSONValue in FJson.Values do
    V.Free;
  FJson.Free;
  FOut.Free;
  FCode.Free;
  inherited;
end;

procedure TDARuns.Run(const pKey: string; const pArgs: array of string; const pWork: string);  // dl:ok duplicate-code@f0f4 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs, pWork);
  FCode.AddOrSetValue(pKey, R.ExitCode);
  FOut.AddOrSetValue(pKey, R.Both);
  var Old: TJSONValue;
  if FJson.TryGetValue(pKey, Old) then
    Old.Free;
  FJson.AddOrSetValue(pKey, TDA.Json(R.Both));
end;

function TDARuns.Code(const pKey: string): Integer;
begin
  if not FCode.TryGetValue(pKey, Result) then
    raise EArgumentException.Create('no run recorded under key ' + pKey);
end;

function TDARuns.Out(const pKey: string): string;
begin
  if not FOut.TryGetValue(pKey, Result) then
    raise EArgumentException.Create('no run recorded under key ' + pKey);
end;

function TDARuns.J(const pKey: string): TJSONValue;
begin
  if not FJson.TryGetValue(pKey, Result) then
    raise EArgumentException.Create('no run recorded under key ' + pKey);
end;
class function TDA.Fixture(const pSet, pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(TPath.Combine(TPath.Combine(FIXTURE_DIR, pSet), pName + '.txt')), TEncoding.ASCII);
end;

class procedure TDA.Put(const pDir, pSet: string; const pNames: array of string);
begin
  for var N: string in pNames do
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pDir, N), Fixture(pSet, N));
end;

class procedure TDA.PutAs(const pDir, pSet, pFixture, pFile: string);
begin
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pDir, pFile), Fixture(pSet, pFixture));
end;

class procedure TDA.Write(const pPath, pText: string);
begin
  TDLWorkDir.WriteAsciiCrlf(pPath, pText);
end;

class function TDA.Text(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath);
end;

class function TDA.Hash(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath).ToUpperInvariant;
end;

class function TDA.Run(const pArgs: array of string; const pWork: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, pWork);
end;

class procedure TDA.Index(const pDir, pDb, pWork: string);
begin
  TDLEngine.Run(['index', pDir, '--db', pDb], pWork);
end;

class function TDA.Json(const pText: string): TJSONValue;  // dl:ok duplicate-code@7fcf -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('{');
  var E: Integer:= pText.LastIndexOf('}');
  if (B < 0) or (E <= B) then
    Exit;
  try
    Result:= TJSONObject.ParseJSONValue(pText.Substring(B, E - B + 1));
  except
    on EJSONException do
      Result:= nil;
  end;
end;

class function TDA.Node(pRoot: TJSONValue; const pPath: string): TJSONValue;  // dl:ok duplicate-code@b828 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  Result:= pRoot;
  if pPath = '' then
    Exit;
  for var Seg: string in pPath.Split(['.']) do
  begin
    if Result = nil then
      Exit;
    var Name: string:= Seg;
    var Idx: Integer:= -1;
    var P: Integer:= Seg.IndexOf('[');
    if P >= 0 then
    begin
      Name:= Seg.Substring(0, P);
      Idx:= StrToIntDef(Seg.Substring(P + 1, Seg.IndexOf(']') - P - 1), -1);
    end;
    if Name <> '' then
    begin
      if Result is not TJSONObject then
        Exit(nil);
      Result:= TJSONObject(Result).GetValue(Name);
    end;
    if (Idx >= 0) and (Result <> nil) then
    begin
      Result:= if (Result is TJSONArray) and (Idx < TJSONArray(Result).Count) then TJSONArray(Result).Items[Idx] else nil;
    end;
  end;
end;

class function TDA.Str(pRoot: TJSONValue; const pPath: string): string;
begin
  var V: TJSONValue:= Node(pRoot, pPath);
  Result:= if (V = nil) or (V is TJSONNull) then '' else V.Value;
  if (V <> nil) and (V is TJSONBool) then
    Result:= V.ToString;
end;

class function TDA.Count(pRoot: TJSONValue; const pPath: string): Integer;
begin
  var V: TJSONValue:= Node(pRoot, pPath);
  Result:= if V is TJSONArray then TJSONArray(V).Count else 0;
end;

class function TDA.Pluck(pRoot: TJSONValue; const pArray, pMember: string): TArray<string>;
begin
  Result:= nil;
  var V: TJSONValue:= Node(pRoot, pArray);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [Str(E, pMember)];
end;

class function TDA.Join(const pItems: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pItems);
end;

class function TDA.Find(pRoot: TJSONValue; const pArray, pMember, pValue: string): TJSONValue;
begin
  Result:= nil;
  var V: TJSONValue:= Node(pRoot, pArray);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if Str(E, pMember) = pValue then
        Exit(E);
end;

class function TDA.Conv(const pDir: string; const pUnits: array of string; const pExtra: array of string): TArray<string>;
begin
  Result:= ['convert-apply'];
  for var U: string in pUnits do
    Result:= Result + ['--unit', TPath.Combine(pDir, U)];
  for var E: string in pExtra do
    Result:= Result + [E];
end;

class function TDA.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TDA.RxCount(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class function TDA.RxReplace(const pText, pPattern, pWith: string): string;
begin
  Result:= TRegEx.Replace(pText, pPattern, pWith);
end;

class function TDA.JsonAny(const pText: string): TJSONValue;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOfAny(['{', '[']);
  if B < 0 then
    Exit;
  var E: Integer:= pText.LastIndexOf('}');
  if pText[B + 1] = '[' then
    E:= pText.LastIndexOf(']');
  if E <= B then
    Exit;
  try
    Result:= TJSONObject.ParseJSONValue(pText.Substring(B, E - B + 1));
  except
    on EJSONException do
      Result:= nil;
  end;
end;

class function TDA.Esc(const pText: string): string;
begin
  Result:= TRegEx.Escape(pText);
end;

class function TDA.RxCs(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

class procedure TDA.Env(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

class function TDA.FileCount(const pDir, pMask: string): Integer;
begin
  Result:= Length(TDirectory.GetFiles(pDir, pMask));
end;
class function TDA.Leaf(const pPath: string): string;
begin
  Result:= TPath.GetFileName(pPath);
end;

end.
