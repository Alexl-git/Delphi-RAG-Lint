unit DLT.Doc2.Util;

/// <summary>Shared helpers of the doc2 twins (tests\autodoc runners): read the managed doc block
/// above a declaration, pick a labelled fact line out of it, run `document --unit --apply` in a
/// spawned engine, compare file bytes, check the ASCII/CRLF contract.</summary>
/// <remarks>All runs that touch the `document` verb go through TFX.Document (process route): the
/// in-process verb caches symbol ids across --db files (engine defect found by DTEST1a-2).</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.Json,
  DLT.Process;

const
  /// <summary>Fence line that opens the engine-owned part of a doc comment.</summary>
  AUTO_BEGIN = '<!-- drag-lint:auto BEGIN -->';
  /// <summary>First byte value that is not 7-bit ASCII.</summary>
  FIRST_NON_ASCII = 128;
  /// <summary>Line feed byte.</summary>
  BYTE_LF = 10;
  /// <summary>Carriage return byte.</summary>
  BYTE_CR = 13;

type
  /// <summary>Static helpers for the doc2 twins.</summary>
  TD2 = class  // dl:ok high-response@3bc6 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  public
    /// <summary>`document --unit pTarget --db pDb --apply` in a spawned engine.</summary>
    /// <param name="pTarget">Source file to document (edited in place).</param>
    /// <param name="pDb">Index database of that file.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The process result.</returns>
    class function Apply(const pTarget, pDb, pWork: string): TDLProcResult;
    /// <summary>The contiguous run of `///` lines directly above the FIRST line matching a regex.</summary>
    /// <param name="pLines">File lines.</param>
    /// <param name="pDeclPattern">Regex for the declaration line.</param>
    /// <returns>The block lines joined by LF with `para` tags removed; '' when the declaration or the block is absent.</returns>
    class function BlockAbove(const pLines: TArray<string>; const pDeclPattern: string): string;
    /// <summary>Same as BlockAbove but for a 1-based declaration line; skips ONE blank line between block and declaration.</summary>
    /// <param name="pLines">File lines.</param>
    /// <param name="pDeclLine1">1-based declaration line.</param>
    /// <returns>The block lines trimmed, joined by LF; '' when none.</returns>
    class function BlockAtLine(const pLines: TArray<string>; pDeclLine1: Integer): string;
    /// <summary>The first interface-section start line of a name in an index (query --name --json).</summary>
    /// <param name="pDb">Index database.</param>
    /// <param name="pName">Symbol name.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The 1-based start line; 0 when none.</returns>
    class function DeclLine(const pDb, pName, pWork: string): Integer;
    /// <summary>The value of a `Label: value` segment of a managed block (cut at the first run of three spaces).</summary>
    /// <param name="pBlock">Block text from BlockAbove.</param>
    /// <param name="pLabel">Label such as Reads.</param>
    /// <param name="pValue">Out: the value ('' when absent).</param>
    /// <returns>True when the label is present.</returns>
    class function Segment(const pBlock, pLabel: string; out pValue: string): Boolean;
    /// <summary>Segment value or the marker text absent (for AreEqual assertions).</summary>
    /// <param name="pBlock">Block text.</param>
    /// <param name="pLabel">Label such as Reads.</param>
    /// <returns>The segment value; the text &lt;absent&gt; when the label is missing.</returns>
    class function Seg(const pBlock, pLabel: string): string;
    /// <summary>The first block line (prefix and para tags stripped) matching a regex.</summary>
    /// <param name="pBlock">Block text.</param>
    /// <param name="pPattern">Regex applied to each cleaned line; group 1 is returned.</param>
    /// <returns>Group 1 of the first match, trimmed; '' when no line matches.</returns>
    class function FactLine(const pBlock, pPattern: string): string;
    /// <summary>Parses the JSON array inside a lint output that may carry text before and after it.</summary>
    /// <param name="pRaw">Raw stdout.</param>
    /// <returns>The findings; Parsed is False when no array was found.</returns>
    class function FindingsOf(const pRaw: string): TDLFindings;
    /// <summary>The raw rest of the first line `Label: ...` (to end of line), as Get-OwnsLine/Get-SqlLine.</summary>
    /// <param name="pBlock">Block text.</param>
    /// <param name="pLabel">Label including no colon.</param>
    /// <param name="pValue">Out: trimmed rest of the line.</param>
    /// <returns>True when the line is present.</returns>
    class function LabelLine(const pBlock, pLabel: string; out pValue: string): Boolean;
    /// <summary>Order-insensitive exact comparison of a comma list with an expected '|'-joined set.</summary>
    /// <param name="pActual">Comma-separated names.</param>
    /// <param name="pExpected">Names joined by '|'.</param>
    /// <returns>True when both hold the same names.</returns>
    class function SameNames(const pActual, pExpected: string): Boolean;
    /// <summary>MD5 hash of a file (hex).</summary>
    /// <param name="pPath">File path.</param>
    /// <returns>The hash text.</returns>
    class function Md5(const pPath: string): string;
    /// <summary>True when every byte of a file is below 128.</summary>
    /// <param name="pPath">File path.</param>
    /// <returns>The 7-bit flag.</returns>
    class function IsAscii(const pPath: string): Boolean;
    /// <summary>True when the file holds no LF that is not preceded by CR.</summary>
    /// <param name="pPath">File path.</param>
    /// <returns>The CRLF-throughout flag.</returns>
    class function IsCrlf(const pPath: string): Boolean;
    /// <summary>Writes an ASCII text file with CRLF line ends (LF input is converted).</summary>
    /// <param name="pPath">File path.</param>
    /// <param name="pText">Text.</param>
    class procedure Put(const pPath, pText: string);
    /// <summary>Replaces text in a file (ASCII, CRLF kept) with a regex.</summary>
    /// <param name="pPath">File path.</param>
    /// <param name="pPattern">Regex.</param>
    /// <param name="pReplacement">Replacement.</param>
    class procedure Edit(const pPath, pPattern, pReplacement: string);
    /// <summary>Whether a `/// line` equals a text after stripping the prefix and para tags.</summary>
    /// <param name="pBlock">Block text.</param>
    /// <param name="pText">Whole-line text to find.</param>
    /// <returns>True when some line equals pText.</returns>
    class function HasLine(const pBlock, pText: string): Boolean;
    /// <summary>Block with the `///` prefix and para tags stripped, LF-joined, as one line for messages.</summary>
    /// <param name="pBlock">Block text.</param>
    /// <returns>Flattened text.</returns>
    class function Flat(const pBlock: string): string;
    /// <summary>A regex group of the first match.</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pPattern">Regex.</param>
    /// <param name="pGroup">Group number.</param>
    /// <returns>The group value; a marker text when the regex does not match.</returns>
    class function Grp(const pText, pPattern: string; pGroup: Integer): string;
    /// <summary>One member of the JSON object found in a text (skips leading non-JSON lines).</summary>
    /// <param name="pText">Text holding a JSON object.</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The member as text (true/false/number/string); a marker text when missing or no JSON.</returns>
    class function Jval(const pText, pKey: string): string;
  end;

  /// <summary>Records named check outcomes of a long scenario run once in SetupFixture, so that
  /// each old Check line can be its own test (Passed / Detail by name).</summary>
  /// <remarks>A name that was never recorded reads as failed ("not recorded"), so a scenario that
  /// skips a step cannot pass vacuously.</remarks>
  TD2Rec = class
  strict private
    FOk: TDictionary<string, Boolean>;
    FDetail: TDictionary<string, string>;
  public
    /// <summary>Constructor: creates an empty recorder.</summary>
    constructor Create;
    /// <summary>Frees the recorder.</summary>
    destructor Destroy; override;
    /// <summary>Records one outcome; a second record of the same name overwrites the first.</summary>
    /// <param name="pName">Check key.</param>
    /// <param name="pOk">Outcome.</param>
    /// <param name="pDetail">Text shown when the test fails.</param>
    procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
    /// <summary>Whether a check was recorded and passed.</summary>
    /// <param name="pName">Check key.</param>
    /// <returns>False when failed or never recorded.</returns>
    function Passed(const pName: string): Boolean;
    /// <summary>The failure text of a check.</summary>
    /// <param name="pName">Check key.</param>
    /// <returns>The recorded detail, or a not-recorded marker.</returns>
    function Detail(const pName: string): string;
  end;
implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

constructor TD2Rec.Create;
begin
  inherited Create;
  FOk:= TDictionary<string, Boolean>.Create;
  FDetail:= TDictionary<string, string>.Create;
end;

destructor TD2Rec.Destroy;
begin
  FDetail.Free;
  FOk.Free;
  inherited Destroy;
end;

procedure TD2Rec.Check(const pName: string; pOk: Boolean; const pDetail: string);
begin
  FOk.AddOrSetValue(pName, pOk);
  FDetail.AddOrSetValue(pName, pDetail);
end;

function TD2Rec.Passed(const pName: string): Boolean;
begin
  if not FOk.TryGetValue(pName, Result) then
    Result:= False;
end;

function TD2Rec.Detail(const pName: string): string;
begin
  if not FDetail.TryGetValue(pName, Result) then
    Result:= 'check "' + pName + '" was never recorded';
end;
class function TD2.Grp(const pText, pPattern: string; pGroup: Integer): string;
begin
  var M: TMatch:= TRegEx.Match(pText, pPattern);
  Result:= if M.Success then M.Groups[pGroup].Value else '<no match>';
end;

class function TD2.Jval(const pText, pKey: string): string;
begin
  Result:= '<absent>';
  var B: Integer:= pText.IndexOf('{');
  if B < 0 then Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B).Trim);
  if Root = nil then Exit;
  try
    if Root is TJSONObject then
    begin
      var V: TJSONValue:= TJSONObject(Root).GetValue(pKey);
      if V <> nil then
        Result:= if V is TJSONString then TJSONString(V).Value else V.ToJSON;
    end;
  finally
    Root.Free;
  end;
end;
class function TD2.Apply(const pTarget, pDb, pWork: string): TDLProcResult;
begin
  Result:= TFX.Document(['document', '--unit', pTarget, '--db', pDb, '--apply'], pWork);
end;

class function TD2.BlockAbove(const pLines: TArray<string>; const pDeclPattern: string): string;
begin
  Result:= '';
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pDeclPattern, [roIgnoreCase]) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then Exit;
  var Acc: TStringList:= TStringList.Create;
  try
    var J: Integer:= Idx - 1;
    while (J >= 0) and pLines[J].TrimLeft.StartsWith('///') do
    begin
      Acc.Insert(0, pLines[J]);
      Dec(J);
    end;
    Result:= TRegEx.Replace(string.Join(#10, Acc.ToStringArray), '</?para>', '');
  finally
    Acc.Free;
  end;
end;

class function TD2.BlockAtLine(const pLines: TArray<string>; pDeclLine1: Integer): string;
begin
  Result:= '';
  var I: Integer:= pDeclLine1 - 2;
  if (I < 0) or (I > High(pLines)) then Exit;
  if pLines[I].Trim = '' then Dec(I);
  var Acc: TStringList:= TStringList.Create;
  try
    while (I >= 0) and pLines[I].TrimLeft.StartsWith('///') do
    begin
      Acc.Insert(0, pLines[I].Trim);
      Dec(I);
    end;
    Result:= string.Join(#10, Acc.ToStringArray);
  finally
    Acc.Free;
  end;
end;

class function TD2.DeclLine(const pDb, pName, pWork: string): Integer;
begin
  Result:= 0;
  var Raw: string:= TDLEngine.Run(['query', '--name', pName, '--db', pDb, '--json'], pWork).StdOut;
  var B: Integer:= Raw.IndexOfAny(['[', '{']);
  if B < 0 then Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(B).Trim);
  if Root = nil then Exit;
  try
    var Arr: TJSONArray:= nil;
    if Root is TJSONArray then
      Arr:= TJSONArray(Root)
    else if Root is TJSONObject then
      Arr:= TJSONObject(Root).GetValue('results') as TJSONArray;
    if Arr = nil then Exit;
    for var E: TJSONValue in Arr do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('section', '') = 'interface') then
        Exit(TJSONObject(E).GetValue<Integer>('start_line', 0));
  finally
    Root.Free;
  end;
end;

class function TD2.Segment(const pBlock, pLabel: string; out pValue: string): Boolean;
begin
  pValue:= '';
  var M: TMatch:= TRegEx.Match(pBlock, pLabel + ': ([^\r\n]*)');
  Result:= M.Success;
  if not Result then Exit;
  pValue:= M.Groups[1].Value;
  var P: Integer:= pValue.IndexOf('   ');
  if P >= 0 then pValue:= pValue.Substring(0, P);
end;

class function TD2.Seg(const pBlock, pLabel: string): string;
begin
  if not Segment(pBlock, pLabel, Result) then Result:= '<absent>';
end;

class function TD2.FactLine(const pBlock, pPattern: string): string;
begin
  Result:= '';
  for var L: string in pBlock.Split([#10]) do
  begin
    var Clean: string:= TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '');
    var M: TMatch:= TRegEx.Match(Clean, pPattern);
    if M.Success then Exit(M.Groups[1].Value.Trim);
  end;
end;

class function TD2.FindingsOf(const pRaw: string): TDLFindings;
begin
  Result:= Default(TDLFindings);
  var B: Integer:= pRaw.IndexOf('[');
  var E: Integer:= pRaw.LastIndexOf(']');
  if (B >= 0) and (E > B) then
    Result:= TDLJson.Findings(pRaw.Substring(B, E - B + 1));
end;

class function TD2.LabelLine(const pBlock, pLabel: string; out pValue: string): Boolean;
begin
  pValue:= '';
  var M: TMatch:= TRegEx.Match(pBlock, pLabel + ': ([^\r\n]*)');
  Result:= M.Success;
  if Result then pValue:= M.Groups[1].Value.Trim;
end;

class function TD2.SameNames(const pActual, pExpected: string): Boolean;
begin
  var A: TList<string>:= TList<string>.Create;
  var E: TList<string>:= TList<string>.Create;
  try
    for var S: string in TRegEx.Split(pActual, ',\s*') do
      if S.Trim <> '' then A.Add(S.Trim);
    for var S: string in pExpected.Split(['|']) do
      if S.Trim <> '' then E.Add(S.Trim);
    A.Sort;
    E.Sort;
    Result:= string.Join('|', A.ToArray) = string.Join('|', E.ToArray);
  finally
    E.Free;
    A.Free;
  end;
end;

class function TD2.Md5(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath);
end;

class function TD2.IsAscii(const pPath: string): Boolean;
begin
  Result:= True;
  for var B: Byte in TFile.ReadAllBytes(pPath) do
    if B >= FIRST_NON_ASCII then Exit(False);
end;

class function TD2.IsCrlf(const pPath: string): Boolean;
begin
  Result:= True;
  var Bytes: TBytes:= TFile.ReadAllBytes(pPath);
  for var I: Integer:= 0 to High(Bytes) do
    if (Bytes[I] = BYTE_LF) and ((I = 0) or (Bytes[I - 1] <> BYTE_CR)) then Exit(False);
end;

class procedure TD2.Put(const pPath, pText: string);
begin
  TDLWorkDir.WriteAsciiCrlf(pPath, pText);
end;

class procedure TD2.Edit(const pPath, pPattern, pReplacement: string);
begin
  var Txt: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  TFile.WriteAllText(pPath, TRegEx.Replace(Txt, pPattern, pReplacement), TEncoding.ASCII);
end;

class function TD2.HasLine(const pBlock, pText: string): Boolean;
begin
  Result:= False;
  for var L: string in pBlock.Split([#10]) do
    if TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '').Trim = pText then Exit(True);
end;

class function TD2.Flat(const pBlock: string): string;
begin
  Result:= pBlock.Replace(#10, ' | ');
end;

end.
