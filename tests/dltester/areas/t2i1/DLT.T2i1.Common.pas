unit DLT.T2i1.Common;

/// <summary>Shared helpers of the t2i1 twins (DTEST2i): the "file:line rule" finding sets of the v154 fixture runners, the "// FIRE rule" markers of their fixtures, and small list helpers.</summary>
/// <remarks>Scratch folders come from TC4Fx (DLT.T2c4.Common). Every engine call runs in-process through TDLEngine, one at a time; stdout and stderr stay apart (the runners discard stderr with 2&gt;$null).</remarks>

interface

uses
  System.SysUtils,
  DLT.Engine,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers for the t2i1 twins.</summary>
  TT2i = class  // dl:ok high-response@e072 -- REVIEWED 2026-12-03 DTEST2i: a static helper class: one method per runner idiom, no state
  public
    /// <summary>Runs one engine verb in-process with the scratch folder (or pCwd) as working directory; stdout and stderr apart.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">The verb and its arguments.</param>
    /// <param name="pCwd">Working directory; empty means the scratch folder.</param>
    /// <returns>The run result.</returns>
    class function Eng(pFx: TC4Fx; const pArgs: array of string; const pCwd: string = ''): TDLRunResult;
    /// <summary>Runs a lint verb with --json and reduces the JSON array of its stdout to "file:line rule" texts.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">The verb and its arguments (without --json).</param>
    /// <returns>One text per finding, in output order; empty when no array was printed.</returns>
    class function Found(pFx: TC4Fx; const pArgs: array of string): TArray<string>;
    /// <summary>Reduces the JSON array in a text (from its first [) to "file:line rule" texts.</summary>
    /// <param name="pText">Engine stdout.</param>
    /// <returns>One text per finding.</returns>
    class function FoundOf(const pText: string): TArray<string>;
    /// <summary>Number of findings of one rule in the JSON array of an engine output.</summary>
    /// <param name="pText">Engine stdout.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The count (0 for an empty text).</returns>
    class function Hits(const pText, pRule: string): Integer;
    /// <summary>Every fixture line that carries the marker "// FIRE pRule" as "file:line rule", files in name order.</summary>
    /// <param name="pDir">Folder of the fixture sources.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The wanted findings.</returns>
    class function Wanted(const pDir, pRule: string): TArray<string>;
    /// <summary>Case-insensitive membership (PowerShell -contains).</summary>
    /// <param name="pList">The list.</param>
    /// <param name="pItem">The item.</param>
    /// <returns>True when present.</returns>
    class function Has(const pList: TArray<string>; const pItem: string): Boolean;
    /// <summary>Items of pA that are not in pB (case-insensitive).</summary>
    /// <param name="pA">First list.</param>
    /// <param name="pB">Second list.</param>
    /// <returns>The difference.</returns>
    class function Minus(const pA, pB: TArray<string>): TArray<string>;
    /// <summary>Joins a list.</summary>
    /// <param name="pList">The list.</param>
    /// <param name="pSep">Separator.</param>
    /// <returns>The joined text.</returns>
    class function Join(const pList: TArray<string>; const pSep: string = ', '): string;
    /// <summary>Sorted copy (ordinal, case-insensitive).</summary>
    /// <param name="pList">The list.</param>
    /// <returns>The sorted copy.</returns>
    class function Sorted(const pList: TArray<string>): TArray<string>;
    /// <summary>Sorted copy without duplicates.</summary>
    /// <param name="pList">The list.</param>
    /// <returns>The unique items.</returns>
    class function Uniq(const pList: TArray<string>): TArray<string>;
    /// <summary>Items that occur more than once (each once).</summary>
    /// <param name="pList">The list.</param>
    /// <returns>The duplicated items.</returns>
    class function Dups(const pList: TArray<string>): TArray<string>;
    /// <summary>Items that end in " pRule" (PowerShell -like '* rule').</summary>
    /// <param name="pList">The "file:line rule" texts.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The items of that rule.</returns>
    class function OfRule(const pList: TArray<string>; const pRule: string): TArray<string>;
    /// <summary>Items that start with a prefix (PowerShell -like 'prefix*').</summary>
    /// <param name="pList">The list.</param>
    /// <param name="pPrefix">The prefix.</param>
    /// <returns>The matching items.</returns>
    class function WithPrefix(const pList: TArray<string>; const pPrefix: string): TArray<string>;
    /// <summary>Text with CRLF turned into LF (the runners join output lines with LF).</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The LF text.</returns>
    class function Lf(const pText: string): string;
    /// <summary>Writes text as UTF-8 with or without a byte-order mark (the text may hold non-ASCII characters built from code points).</summary>
    /// <param name="pPath">File path; the folder must exist.</param>
    /// <param name="pText">The text.</param>
    /// <param name="pBom">True writes the BOM.</param>
    class procedure WriteUtf8(const pPath, pText: string; pBom: Boolean);
    /// <summary>The first capture group of the first match (case-insensitive).</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern with one group.</param>
    /// <returns>The group text; empty when nothing matches.</returns>
    class function RegexGroup(const pText, pPattern: string): string;
    /// <summary>The DRAGLINT_TEST_BDS_REGISTRY fixture: one Studio 37.0 with one library search path for Win32 and Win64.</summary>
    /// <param name="pSearchPath">The library search path.</param>
    /// <returns>The JSON text.</returns>
    class function RegistryJson(const pSearchPath: string): string;
    /// <summary>Sets (or, with an empty value, removes) an environment variable of this process.</summary>
    /// <param name="pName">Variable name.</param>
    /// <param name="pValue">Value; empty removes it.</param>
    class procedure SetEnv(const pName, pValue: string);
    /// <summary>Writes the empty-unit file "Lone.pas" into a folder and indexes it into a DB: an index that knows no other file.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pFolder">Folder name inside the scratch folder.</param>
    /// <param name="pDbName">DB file name inside the scratch folder.</param>
    /// <returns>The DB path.</returns>
    class function LoneDb(pFx: TC4Fx; const pFolder, pDbName: string): string;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows;

const
  Latin1CodePage = 28591;

class function TT2i.Eng(pFx: TC4Fx; const pArgs: array of string; const pCwd: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, (if pCwd = '' then pFx.Work else pCwd));
end;

class function TT2i.Found(pFx: TC4Fx; const pArgs: array of string): TArray<string>;
begin
  var A: TArray<string>:= nil;
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--json'];
  Result:= FoundOf(Eng(pFx, A).StdOut);
end;

class function TT2i.FoundOf(const pText: string): TArray<string>;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
      begin
        var R: string:= C4Str(V, 'rule_id');
        if R = '' then
          R:= C4Str(V, 'rule');
        var P: string:= C4Str(V, 'file_path');
        if P = '' then
          P:= C4Str(V, 'path');
        if P = '' then
          P:= C4Str(V, 'file');
        Result:= Result + [TPath.GetFileName(P) + ':' + IntToStr(C4Int(V, 'start_line')) + ' ' + R];
      end;
  finally
    J.Free;
  end;
end;

class function TT2i.Hits(const pText, pRule: string): Integer;
begin
  Result:= Length(OfRule(FoundOf(pText), pRule));
end;

class function TT2i.Wanted(const pDir, pRule: string): TArray<string>;
begin
  Result:= nil;
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*.pas');
  TArray.Sort<string>(Files);
  var Rx: TRegEx:= TRegEx.Create('// FIRE ' + TRegEx.Escape(pRule) + '\b', [roIgnoreCase]);
  var Enc: TEncoding:= TEncoding.GetEncoding(Latin1CodePage);
  try
    for var F: string in Files do
    begin
      var Lines: TArray<string>:= TFile.ReadAllLines(F, Enc);
      for var N: Integer:= 0 to High(Lines) do
        if Rx.IsMatch(Lines[N]) then
          Result:= Result + [TPath.GetFileName(F) + ':' + IntToStr(N + 1) + ' ' + pRule];
    end;
  finally
    Enc.Free;
  end;
end;

class function TT2i.Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

class function TT2i.Minus(const pA, pB: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in pA do
    if not Has(pB, S) then
      Result:= Result + [S];
end;

class function TT2i.Join(const pList: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pList);
end;

class function TT2i.Sorted(const pList: TArray<string>): TArray<string>;
begin
  Result:= Copy(pList);
  TArray.Sort<string>(Result, TIStringComparer.Ordinal);
end;

class function TT2i.Uniq(const pList: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in Sorted(pList) do
    if (Length(Result) = 0) or not SameText(Result[High(Result)], S) then
      Result:= Result + [S];
end;

class function TT2i.Dups(const pList: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var Sl: TArray<string>:= Sorted(pList);
  for var N: Integer:= 1 to High(Sl) do
    if SameText(Sl[N], Sl[N - 1]) and not Has(Result, Sl[N]) then
      Result:= Result + [Sl[N]];
end;

class function TT2i.OfRule(const pList: TArray<string>; const pRule: string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pList do
    if S.EndsWith(' ' + pRule, True) then
      Result:= Result + [S];
end;

class function TT2i.WithPrefix(const pList: TArray<string>; const pPrefix: string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pList do
    if S.StartsWith(pPrefix, True) then
      Result:= Result + [S];
end;

class function TT2i.Lf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
end;

class procedure TT2i.WriteUtf8(const pPath, pText: string; pBom: Boolean);
begin
  var Enc: TUTF8Encoding:= TUTF8Encoding.Create(pBom);
  try
    TFile.WriteAllText(pPath, pText, Enc);
  finally
    Enc.Free;
  end;
end;

class function TT2i.RegexGroup(const pText, pPattern: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, pPattern, [roIgnoreCase]);
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

class function TT2i.RegistryJson(const pSearchPath: string): string;
begin
  var Lib: string:= '{"Search Path":"' + pSearchPath.Replace('\', '\\') + '","Browsing Path":""}';
  Result:= '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + Lib + ',"Win64":' + Lib + '},"Environment Variables":{}}}';
end;

class procedure TT2i.SetEnv(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

class function TT2i.LoneDb(pFx: TC4Fx; const pFolder, pDbName: string): string;
begin
  pFx.Put(pFolder + '\Lone.pas', 'unit Lone;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  Result:= pFx.P(pDbName);
  pFx.Index(pFx.P(pFolder), Result);
end;

end.
