unit DLT.T4ds1b.ConvertApplyKit;

/// <summary>Shared helpers of the three run_convert_apply twins (DTEST4D slice 1b, 1.69): the fixture units of the runner (areas\t4ds1b\fixtures\convapply), the engine calls with PowerShell's output shapes (`2&gt;&amp;1` merged, `2&gt;$null` stdout only) and the PowerShell operators the runner's checks lean on.</summary>
/// <remarks>PowerShell's -match is CASE-INSENSITIVE and [regex]::Match is case-sensitive: Mt and Block keep that split. Raw output is stdout (+ stderr when merged) with CRLF turned into LF and the trailing line end dropped, which is what PowerShell's `-join "`n"` of the output lines gives. Scratch folders come from TC4Fx. Not thread-safe.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T2c4.Common;

const
  /// <summary>Length of the output snippet a failing check carries in its detail.</summary>
  RAW_SNIP = 300;
  /// <summary>Shorter snippet length used by the remainder phases.</summary>
  RAW_SNIP_SHORT = 200;

type
  /// <summary>One engine run: Raw output and exit code.</summary>
  TCARun = record
    /// <summary>The output as PowerShell would join it.</summary>
    Raw: string;
    /// <summary>The exit code.</summary>
    Code: Integer;
  end;

  /// <summary>The scratch world of one convert-apply twin: fixtures, rule books, the index DB and the engine calls.</summary>
  TCAEnv = class
  strict private
    FFx: TC4Fx;
    FDb: string;
    FOwn: TObjectList<TJSONValue>;
  public
    /// <summary>Opens the world on a scratch folder (the caller keeps owning pFx).</summary>
    /// <param name="pFx">The scratch folder.</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>Frees the parsed JSON documents.</summary>
    destructor Destroy; override;
    /// <summary>The index DB path.</summary>
    property Db: string read FDb;
    /// <summary>The scratch folder.</summary>
    property Fx: TC4Fx read FFx;
    /// <summary>Reads an area fixture as ASCII text.</summary>
    /// <param name="pName">File name below fixtures\convapply (without .txt).</param>
    /// <returns>The text.</returns>
    class function Fix(const pName: string): string;
    /// <summary>The runner's New-Fixture: OldEditUnit, NewEditUnit, OtherUnit, MyForm.pas and MyForm.dfm in a folder.</summary>
    /// <param name="pSub">Folder below the scratch root.</param>
    procedure NewFixture(const pSub: string);
    /// <summary>The runner's phase 9 fixture: OldEditUnit, NewEditUnit, PartUnit, PartForm.pas and PartForm.dfm.</summary>
    /// <param name="pSub">Folder below the scratch root.</param>
    procedure NewPartFixture(const pSub: string);
    /// <summary>Writes a rule book into the scratch root.</summary>
    /// <param name="pFile">File name in the scratch root (the runner's names, e.g. rules.txt).</param>
    /// <param name="pFixName">Fixture name.</param>
    /// <returns>The full path.</returns>
    function Book(const pFile, pFixName: string): string;
    /// <summary>`index &lt;folder&gt; --db Db`.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>Exit code and merged output.</returns>
    function IndexDir(const pDir: string): TCARun;
    /// <summary>`index &lt;scratch root&gt; --db Db` (the runner indexes every phase folder at once).</summary>
    /// <returns>Exit code and merged output.</returns>
    function IndexAll: TCARun;
    /// <summary>`convert-apply --unit &lt;unit&gt; --rules &lt;book&gt; --db Db [extra]` run in a phase folder.</summary>
    /// <param name="pDir">Working folder (full path).</param>
    /// <param name="pUnit">The unit file name.</param>
    /// <param name="pBook">The rule book path.</param>
    /// <param name="pExtra">Extra arguments.</param>
    /// <param name="pMerge">True for `2&gt;&amp;1`, False for `2&gt;$null`.</param>
    /// <returns>Raw output and exit code.</returns>
    function Apply(const pDir, pUnit, pBook: string; const pExtra: array of string; pMerge: Boolean): TCARun;
    /// <summary>Parses a --format json run as ConvertFrom-Json does.</summary>
    /// <param name="pRaw">The stdout text.</param>
    /// <returns>The document (owned by this world), or nil when it does not parse.</returns>
    function Doc(const pRaw: string): TJSONObject;
  end;

/// <summary>PowerShell's -match: case-insensitive regular expression.</summary>
/// <param name="pText">The text.</param>
/// <param name="pRx">The pattern.</param>
/// <returns>True when it matches.</returns>
function Mt(const pText, pRx: string): Boolean;

/// <summary>The body of a `Heading:` block of the report: [regex]::Match(raw, 'Heading:([\s\S]*?)(\r?\n\r?\n|\z)').</summary>
/// <param name="pRaw">The report text.</param>
/// <param name="pHeading">The heading without its colon (or a pattern such as (?m)^ReemitNotes).</param>
/// <returns>Group 1 or ''.</returns>
function Block(const pRaw, pHeading: string): string;

/// <summary>Number of matches of a case-sensitive pattern ([regex]::Matches(...).Count).</summary>
/// <param name="pText">The text.</param>
/// <param name="pRx">The pattern.</param>
/// <returns>The count.</returns>
function CountRx(const pText, pRx: string): Integer;

/// <summary>Whether two files hold the same bytes.</summary>
/// <param name="pA">First file.</param>
/// <param name="pB">Second file.</param>
/// <returns>True when equal.</returns>
function SameFile(const pA, pB: string): Boolean;

/// <summary>Whether a byte array equals a file's bytes.</summary>
/// <param name="pBytes">The bytes.</param>
/// <param name="pFile">The file.</param>
/// <returns>True when equal.</returns>
function SameAsFile(const pBytes: TBytes; const pFile: string): Boolean;

/// <summary>Bare line feeds (no CR before) and non-ASCII bytes in a file: the runner's Assert-AsciiCrlf counts.</summary>
/// <param name="pPath">The file.</param>
/// <param name="pBareLf">Bare LF count.</param>
/// <param name="pNonAscii">Bytes above 127.</param>
procedure AsciiCrlfCounts(const pPath: string; out pBareLf, pNonAscii: Integer);

/// <summary>An array of a document, or nil.</summary>
/// <param name="pObj">The document.</param>
/// <param name="pKey">The key.</param>
/// <returns>The array.</returns>
function JArr(pObj: TJSONValue; const pKey: string): TJSONArray;

/// <summary>Length of an array key (0 when absent), PowerShell's @($doc.key).Count for a present array.</summary>
/// <param name="pObj">The document.</param>
/// <param name="pKey">The key.</param>
/// <returns>The count.</returns>
function JCnt(pObj: TJSONValue; const pKey: string): Integer;

/// <summary>A string member ('' when absent or null; booleans read true / false).</summary>
/// <param name="pObj">The object.</param>
/// <param name="pKey">The key.</param>
/// <returns>The text.</returns>
function JStr(pObj: TJSONValue; const pKey: string): string;

/// <summary>An integer member (-1 when absent).</summary>
/// <param name="pObj">The object.</param>
/// <param name="pKey">The key.</param>
/// <returns>The value.</returns>
function JInt(pObj: TJSONValue; const pKey: string): Int64;

/// <summary>Whether an object has a key.</summary>
/// <param name="pObj">The object.</param>
/// <param name="pKey">The key.</param>
/// <returns>True when present.</returns>
function JHas(pObj: TJSONValue; const pKey: string): Boolean;

/// <summary>The items of a document whose kind equals a value.</summary>
/// <param name="pDoc">The document.</param>
/// <param name="pKind">The kind.</param>
/// <returns>The matching items.</returns>
function ItemsOfKind(pDoc: TJSONValue; const pKind: string): TArray<TJSONValue>;

/// <summary>The sum of the lengths of the six report arrays (converted, access_sites, creator_sites, todos, reemit_notes, warnings).</summary>
/// <param name="pDoc">The document.</param>
/// <returns>The sum.</returns>
function SixSum(pDoc: TJSONValue): Integer;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  FIX_DIR = 'tests\dltester\areas\t4ds1b\fixtures\convapply\';
  LF = 10;
  CR = 13;
  ASCII_MAX = 127;
  SIX: array[0..5] of string = ('converted', 'access_sites', 'creator_sites', 'todos', 'reemit_notes', 'warnings');

function Mt(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

function Block(const pRaw, pHeading: string): string;
begin
  var M: TMatch:= TRegEx.Match(pRaw, pHeading + ':([\s\S]*?)(\r?\n\r?\n|\z)');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

function CountRx(const pText, pRx: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pRx).Count;
end;

function SameAsFile(const pBytes: TBytes; const pFile: string): Boolean;
begin
  var B: TBytes:= TFile.ReadAllBytes(pFile);
  Result:= (Length(B) = Length(pBytes)) and ((Length(B) = 0) or CompareMem(@B[0], @pBytes[0], Length(B)));
end;

function SameFile(const pA, pB: string): Boolean;
begin
  Result:= SameAsFile(TFile.ReadAllBytes(pA), pB);
end;

procedure AsciiCrlfCounts(const pPath: string; out pBareLf, pNonAscii: Integer);
begin
  pBareLf:= 0;
  pNonAscii:= 0;
  var B: TBytes:= TFile.ReadAllBytes(pPath);
  for var I: Integer:= 0 to High(B) do
  begin
    if (B[I] = LF) and ((I = 0) or (B[I - 1] <> CR)) then
      Inc(pBareLf);
    if B[I] > ASCII_MAX then
      Inc(pNonAscii);
  end;
end;

function JArr(pObj: TJSONValue; const pKey: string): TJSONArray;
begin
  Result:= nil;
  if pObj is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
    if V is TJSONArray then
      Result:= TJSONArray(V);
  end;
end;

function JCnt(pObj: TJSONValue; const pKey: string): Integer;
begin
  var A: TJSONArray:= JArr(pObj, pKey);
  Result:= (if A = nil then 0 else A.Count);
end;

function JStr(pObj: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pObj is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
    if (V <> nil) and (V is not TJSONNull) then
      Result:= V.Value;
  end;
end;

function JInt(pObj: TJSONValue; const pKey: string): Int64;
begin
  Result:= -1;
  if pObj is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
    if V is TJSONNumber then
      Result:= TJSONNumber(V).AsInt64;
  end;
end;

function JHas(pObj: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pObj is TJSONObject) and (TJSONObject(pObj).GetValue(pKey) <> nil);
end;

function ItemsOfKind(pDoc: TJSONValue; const pKind: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var A: TJSONArray:= JArr(pDoc, 'items');
  if A <> nil then
    for var E: TJSONValue in A do
      if JStr(E, 'kind') = pKind then
        Result:= Result + [E];
end;

function SixSum(pDoc: TJSONValue): Integer;
begin
  Result:= 0;
  for var K: string in SIX do
    Inc(Result, JCnt(pDoc, K));
end;

function RawOf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
  while Result.EndsWith(#10) do
    Result:= Result.Substring(0, Result.Length - 1);
end;

constructor TCAEnv.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FDb:= pFx.P('convapply.sqlite');
  FOwn:= TObjectList<TJSONValue>.Create(True);
end;

destructor TCAEnv.Destroy;
begin
  FOwn.Free;
  inherited Destroy;
end;

class function TCAEnv.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(FIX_DIR + pName + '.txt'), TEncoding.ASCII);
end;

procedure TCAEnv.NewFixture(const pSub: string);
begin
  FFx.Put(pSub + '\OldEditUnit.pas', Fix('OldEditUnit.pas'));
  FFx.Put(pSub + '\NewEditUnit.pas', Fix('NewEditUnit.pas'));
  FFx.Put(pSub + '\OtherUnit.pas', Fix('OtherUnit.pas'));
  FFx.Put(pSub + '\MyForm.pas', Fix('MyForm.pas'));
  FFx.Put(pSub + '\MyForm.dfm', Fix('MyForm.dfm'));
end;

procedure TCAEnv.NewPartFixture(const pSub: string);
begin
  FFx.Put(pSub + '\OldEditUnit.pas', Fix('OldEditUnit.pas'));
  FFx.Put(pSub + '\NewEditUnit.pas', Fix('NewEditUnit.pas'));
  FFx.Put(pSub + '\PartUnit.pas', Fix('PartUnit.pas'));
  FFx.Put(pSub + '\PartForm.pas', Fix('PartForm.pas'));
  FFx.Put(pSub + '\PartForm.dfm', Fix('PartForm.dfm'));
end;

function TCAEnv.Book(const pFile, pFixName: string): string;
begin
  FFx.Put(pFile, Fix(pFixName));
  Result:= FFx.P(pFile);
end;

function TCAEnv.IndexDir(const pDir: string): TCARun;
begin
  FFx.Cwd:= '';
  var P: TDLProcResult:= TT3.Go(FFx, ['index', pDir, '--db', FDb]);
  Result.Raw:= RawOf(P.Both);
  Result.Code:= P.ExitCode;
end;

function TCAEnv.IndexAll: TCARun;
begin
  Result:= IndexDir(FFx.Work);
end;

function TCAEnv.Apply(const pDir, pUnit, pBook: string; const pExtra: array of string; pMerge: Boolean): TCARun;
begin
  var A: TArray<string>:= ['convert-apply', '--unit', pUnit, '--rules', pBook, '--db', FDb];
  for var S: string in pExtra do
    A:= A + [S];
  FFx.Cwd:= pDir;
  var P: TDLProcResult:= TT3.Go(FFx, A);
  Result.Raw:= RawOf(if pMerge then P.Both else P.StdOut);
  Result.Code:= P.ExitCode;
end;

function TCAEnv.Doc(const pRaw: string): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pRaw);
  if V = nil then
    Exit;
  FOwn.Add(V);
  if V is TJSONObject then
    Result:= TJSONObject(V);
end;

end.
