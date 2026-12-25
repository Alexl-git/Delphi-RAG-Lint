unit DLT.T5as2.Common;

/// <summary>Shared helpers of the t5as2 twins (tests\autodoc run_doc_p3_* runners).</summary>

interface

uses
  DLT.Process;

type
  /// <summary>Static helpers for the t5as2 twins.</summary>
  T5S2 = class
  public
    /// <summary>Byte-for-byte comparison of two byte arrays.</summary>
    /// <param name="pA">First array.</param>
    /// <param name="pB">Second array.</param>
    /// <returns>True when both hold the same bytes (two empty arrays are equal).</returns>
    class function SameBytes(const pA, pB: TArray<Byte>): Boolean;
    /// <summary>Number of lines whose trimmed text equals a given text.</summary>
    /// <param name="pLines">File lines.</param>
    /// <param name="pText">Trimmed text to count.</param>
    /// <returns>The count.</returns>
    class function CountTrimmed(const pLines: TArray<string>; const pText: string): Integer;
    /// <summary>The body of a param tag of a doc block, as the runners read it: prefix and para tags dropped, lines joined by a blank, auto marks removed, white space collapsed.</summary>
    /// <param name="pBlock">Block text from TD2.BlockAbove.</param>
    /// <param name="pName">Parameter name.</param>
    /// <param name="pBody">Out: the body.</param>
    /// <returns>True when the tag is present.</returns>
    class function ParamBody(const pBlock, pName: string; out pBody: string): Boolean;
    /// <summary>Runs the lane engine as a fresh child process (for assertions on fresh-process state such as lint findings).</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>Exit code and output.</returns>
    class function Spawn(const pArgs: array of string; const pWork: string): TDLProcResult;
    /// <summary>Counts the rows of a `doc-drift --json` output (one JSON object per line) with a given kind and fixable flag.</summary>
    /// <param name="pOut">Raw stdout.</param>
    /// <param name="pKind">Kind such as ddValueButNoReturns; empty = any kind.</param>
    /// <param name="pFixable">Wanted fixable flag.</param>
    /// <param name="pAnyFixable">True = ignore the flag.</param>
    /// <returns>The row count.</returns>
    class function DriftCount(const pOut, pKind: string; pFixable, pAnyFixable: Boolean): Integer;
    /// <summary>The managed summary text of a doc block as the harvest runners read it: prefix and para tags dropped, lines joined by a blank, an auto or auto-sum mark skipped, white space collapsed.</summary>
    /// <param name="pBlock">Block text (TD2.BlockAtLine or BlockAbove).</param>
    /// <returns>The summary text; empty when there is no summary tag.</returns>
    class function SummaryOf(const pBlock: string): string;
    /// <summary>True when the summary tag of a block opens with the auto sum mark.</summary>
    /// <param name="pBlock">Block text.</param>
    /// <returns>Whether the summary is engine-owned.</returns>
    class function SummaryMarked(const pBlock: string): Boolean;
    /// <summary>How often a phrase occurs in a block after prefix and para tags are dropped and white space collapsed.</summary>
    /// <param name="pBlock">Block text.</param>
    /// <param name="pNeedle">Literal phrase.</param>
    /// <returns>The occurrence count.</returns>
    class function CountPhrase(const pBlock, pNeedle: string): Integer;
    /// <summary>The file name (leaf) of the first interface-section declaration of a name in an index.</summary>
    /// <param name="pDb">Index database.</param>
    /// <param name="pName">Symbol name.</param>
    /// <param name="pWork">Working directory.</param>
    /// <returns>The leaf file name; empty when none.</returns>
    class function DeclFile(const pDb, pName, pWork: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Json,
  DLT.Paths;

class function T5S2.SameBytes(const pA, pB: TArray<Byte>): Boolean;
begin
  Result:= Length(pA) = Length(pB);
  if Result and (Length(pA) > 0) then
    Result:= CompareMem(@pA[0], @pB[0], Length(pA));
end;

class function T5S2.CountTrimmed(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if L.Trim = pText then
      Inc(Result);
end;

class function T5S2.ParamBody(const pBlock, pName: string; out pBody: string): Boolean;
begin
  var Flat: string:= '';
  for var L: string in pBlock.Split([#10]) do
    Flat:= Flat + TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '') + ' ';
  var M: TMatch:= TRegEx.Match(Flat, '<param\s+name="' + TRegEx.Escape(pName) + '">([\s\S]*?)</param>');
  Result:= M.Success;
  pBody:= '';
  if Result then
    pBody:= TRegEx.Replace(TRegEx.Replace(M.Groups[1].Value, '<!--\s*drag-lint:auto[^>]*-->', ''), '\s+', ' ').Trim;
end;

class function T5S2.Spawn(const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork);
end;

class function T5S2.DriftCount(const pOut, pKind: string; pFixable, pAnyFixable: Boolean): Integer;  // dl:ok boolean-flag-parameter@c59a -- REVIEWED 2026-12-07 DTEST5A: helper mirrors the runner function signature
begin
  Result:= 0;
  for var Ln: string in DriftFindingLines(pOut) do
  begin
    var T: string:= Ln.Trim;
    if not T.StartsWith('{') then
      Continue;
    var V: TJSONValue:= TJSONObject.ParseJSONValue(T);
    try
      if V is TJSONObject then
      begin
        var K: string:= '';
        var F: Boolean:= False;
        TJSONObject(V).TryGetValue<string>('kind', K);
        TJSONObject(V).TryGetValue<Boolean>('fixable', F);
        if ((pKind = '') or (K = pKind)) and (pAnyFixable or (F = pFixable)) then
          Inc(Result);
      end;
    finally
      V.Free;
    end;
  end;
end;

function FlatOf(const pBlock: string): string;
begin
  Result:= '';
  for var L: string in pBlock.Split([#10]) do
    Result:= Result + TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '') + ' ';
end;

class function T5S2.SummaryOf(const pBlock: string): string;
begin
  var M: TMatch:= TRegEx.Match(FlatOf(pBlock), '<summary>(?:<!-- drag-lint:auto(?: sum)? -->)?\s*(.*?)\s*</summary>');
  Result:= '';
  if M.Success then
    Result:= TRegEx.Replace(M.Groups[1].Value, '\s+', ' ').Trim;
end;

class function T5S2.SummaryMarked(const pBlock: string): Boolean;
begin
  Result:= TRegEx.IsMatch(FlatOf(pBlock), '<summary>\s*<!-- drag-lint:auto sum -->');
end;

class function T5S2.CountPhrase(const pBlock, pNeedle: string): Integer;
begin
  Result:= TRegEx.Matches(TRegEx.Replace(FlatOf(pBlock), '\s+', ' '),TRegEx.Escape(pNeedle)).Count;
end;

class function T5S2.DeclFile(const pDb, pName, pWork: string): string;
begin
  Result:= '';
  var Raw: string:= Spawn(['query', '--name', pName, '--db', pDb, '--json'], pWork).StdOut;
  var B: Integer:= Raw.IndexOfAny(['[', '{']);
  if B < 0 then
    Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(B).Trim);
  if Root = nil then
    Exit;
  try
    var Arr: TJSONArray:= nil;
    if Root is TJSONArray then
      Arr:= TJSONArray(Root)
    else if Root is TJSONObject then
      Arr:= TJSONObject(Root).GetValue('results') as TJSONArray;
    if Arr = nil then
      Exit;
    for var E: TJSONValue in Arr do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('section', '') = 'interface') then
        Exit(TPath.GetFileName(TJSONObject(E).GetValue<string>('file', '')));
  finally
    Root.Free;
  end;
end;

end.
