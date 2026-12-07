unit DLT.T4fs1.Common;

/// <summary>Shared helpers of the t4fs1 twins (DTEST4F slice 1, 1.68/1.69): fixture line lookup, a spawned `index`, and one scripted LSP
/// session against the private engine on a TC4Fx scratch DB.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLTESTER_ENGINE_EXE through DLT.T3s1.Common TT3); the --db of every session goes through
/// TT4fDb.Guard (DLT.T4f.Common). Scratch lives in the caller's TC4Fx folder. Category t4fs1.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.T2c4.Common,
  DLT.T4f.Common;

type
  /// <summary>Static helpers shared by the t4fs1 twins.</summary>
  TT4s1 = class
  public
    /// <summary>1-based number of the first line of pText that contains pNeedle (the runners' LineOf).</summary>
    /// <param name="pText">The fixture text (CRLF or LF).</param>
    /// <param name="pNeedle">The substring.</param>
    /// <returns>The line number, 0 when absent.</returns>
    class function LineOf(const pText, pNeedle: string): Integer;
    /// <summary>Spawns `index pPath --db pDb` (pDb = the fixture DB when empty) in the fixture folder.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pPath">The folder or file to index.</param>
    /// <param name="pDb">The DB, or '' for pFx.Db.</param>
    /// <returns>The exit code.</returns>
    class function Idx(pFx: TC4Fx; const pPath, pDb: string): Integer;
    /// <summary>A scripted LSP session on the fixture DB (initialize, initialized, pReqs, shutdown).</summary>
    /// <param name="pFx">The scratch folder; its DB must exist.</param>
    /// <param name="pReqs">The requests.</param>
    /// <returns>A new result; the caller frees it.</returns>
    class function Lsp(pFx: TC4Fx; const pReqs: array of TT4fLspReq): TT4fRpcResult;
    /// <summary>0-based number of the first line of pText that contains pNeedle (the runners' LineOf over ReadAllLines).</summary>
    /// <param name="pText">The fixture text.</param>
    /// <param name="pNeedle">The substring.</param>
    /// <returns>The 0-based line, -1 when absent.</returns>
    class function Line0(const pText, pNeedle: string): Integer;
    /// <summary>The text of the 0-based line pIdx.</summary>
    /// <param name="pText">The fixture text.</param>
    /// <param name="pIdx">0-based line.</param>
    /// <returns>The line without its terminator.</returns>
    class function LineAt(const pText: string; pIdx: Integer): string;
    /// <summary>The "items" array of a completion response.</summary>
    /// <param name="pR">The session result.</param>
    /// <param name="pId">The request id.</param>
    /// <returns>The array (owned by pR), nil when the request got no object result.</returns>
    class function ItemsOf(pR: TT4fRpcResult; pId: Integer): TJSONArray;
    /// <summary>The detail of the completion item with this label.</summary>
    /// <param name="pItems">The items (may be nil).</param>
    /// <param name="pLabel">The label.</param>
    /// <returns>The detail, '' when the item has none, '&lt;absent&gt;' when no item has the label.</returns>
    class function DetailIn(pItems: TJSONArray; const pLabel: string): string;
    /// <summary>The signature of the first const named pName in `query --name pName --db --json` (the runners' SigOf).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pName">The symbol name.</param>
    /// <param name="pKind">Wanted kind ('const').</param>
    /// <returns>The signature; '&lt;unparseable&gt;' / '&lt;absent&gt;' as the runners.</returns>
    class function SigOf(pFx: TC4Fx; const pName, pKind: string): string;
    /// <summary>Copies the engine under test (exe, *.dll, rules\) into pDestDir as drag-lint.exe with an OWN empty manifest, the runners' deployed / private engine copies.</summary>
    /// <param name="pDestDir">The folder to fill (created when absent); the caller owns and deletes it.</param>
    /// <returns>The full path of the copied drag-lint.exe.</returns>
    class function EngineCopy(const pDestDir: string): string;
    /// <summary>A member of a JSON object as the runners' `[string]$o.key`: '' when the object or the key is absent or the value is JSON null.</summary>
    /// <param name="pO">The object (may be nil).</param>
    /// <param name="pKey">The member name.</param>
    /// <returns>The text of the value.</returns>
    class function Str(pO: TJSONValue; const pKey: string): string;
    /// <summary>The elements of an array member of a JSON object (empty when the member is absent or not an array).</summary>
    /// <param name="pO">The object (may be nil).</param>
    /// <param name="pKey">The member name.</param>
    /// <returns>The elements (owned by pO).</returns>
    class function Arr(pO: TJSONValue; const pKey: string): TArray<TJSONValue>;
    /// <summary>The elements of the first array found in a CLI output text (first '[' to last ']'), or of a single object (one element).</summary>
    /// <param name="pText">The CLI output.</param>
    /// <param name="pKeep">Receives the parsed document; the caller frees it.</param>
    /// <returns>The elements; empty when nothing parses.</returns>
    class function Rows(const pText: string; out pKeep: TJSONValue): TArray<TJSONValue>;
  end;

implementation

uses
  System.IOUtils,
  DLT.T3s1.Common;

class function TT4s1.LineOf(const pText, pNeedle: string): Integer;
begin
  Result:= 0;
  var L: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(L) do
    if L[I].Contains(pNeedle) then
      Exit(I + 1);
end;

class function TT4s1.Idx(pFx: TC4Fx; const pPath, pDb: string): Integer;
begin
  Result:= TT3.Go(pFx, ['index', pPath, '--db', TT4fDb.Guard(if pDb = '' then pFx.Db else pDb)]).ExitCode;
end;

class function TT4s1.Lsp(pFx: TC4Fx; const pReqs: array of TT4fLspReq): TT4fRpcResult;
begin
  Result:= TT4fRpc.LspSession(TT3.Exe, pFx.Work, pFx.Db, pReqs, []);
end;

class function TT4s1.Line0(const pText, pNeedle: string): Integer;
begin
  Result:= LineOf(pText, pNeedle) - 1;
end;

class function TT4s1.LineAt(const pText: string; pIdx: Integer): string;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10])[pIdx];
end;

class function TT4s1.ItemsOf(pR: TT4fRpcResult; pId: Integer): TJSONArray;
begin
  Result:= nil;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is TJSONObject then
    Result:= TJSONObject(V).GetValue('items') as TJSONArray;
end;

class function TT4s1.DetailIn(pItems: TJSONArray; const pLabel: string): string;
begin
  Result:= '<absent>';
  if pItems <> nil then
    for var V: TJSONValue in pItems do
      if Str(V, 'label') = pLabel then
        Exit(Str(V, 'detail'));
end;

class function TT4s1.SigOf(pFx: TC4Fx; const pName, pKind: string): string;
begin
  var Txt: string:= '';
  for var L: string in TT3.Go(pFx, ['query', '--name', pName, '--db', pFx.Db, '--json']).StdOut.Replace(#13#10, #10).Split([#10]) do
    if not L.StartsWith('(loaded defaults') then
      Txt:= Txt + L + #10;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Trim);
  if J = nil then
    Exit('<unparseable>');
  try
    Result:= '<absent>';
    var Rows: TArray<TJSONValue>:= nil;
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        Rows:= Rows + [V]
    else
      Rows:= [J];
    for var V: TJSONValue in Rows do
      if (Str(V, 'kind') = pKind) and (Str(V, 'name') = pName) then
        Exit(Str(V, 'signature'));
  finally
    J.Free;
  end;
end;
class function TT4s1.EngineCopy(const pDestDir: string): string;
begin
  TDirectory.CreateDirectory(pDestDir);
  var Src: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(TT3.Exe));
  Result:= TPath.Combine(pDestDir, 'drag-lint.exe');
  TFile.Copy(TT3.Exe, Result, True);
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
  TFile.WriteAllText(TPath.Combine(pDestDir, 'drag-lint.json'), '{"indexes":{"outDir":"out","sections":[]}}'#13#10, TEncoding.ASCII);
end;
class function TT4s1.Str(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pO = nil then
    Exit;
  var V: TJSONValue:= pO.FindValue(pKey);
  if (V = nil) or (V is TJSONNull) then
    Exit;
  Result:= (if V is TJSONString then TJSONString(V).Value else V.ToString);
end;
class function TT4s1.Arr(pO: TJSONValue; const pKey: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var V: TJSONValue:= (if pO = nil then nil else pO.FindValue(pKey));
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [E];
end;

class function TT4s1.Rows(const pText: string; out pKeep: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  pKeep:= nil;
  var A: Integer:= pText.IndexOf('[');
  var B: Integer:= pText.LastIndexOf(']');
  var O: Integer:= pText.IndexOf('{');
  if (A >= 0) and (B > A) and ((O < 0) or (A < O)) then
    pKeep:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1))
  else if O >= 0 then
    pKeep:= TJSONObject.ParseJSONValue(pText.Substring(O, pText.LastIndexOf('}') - O + 1));
  if pKeep is TJSONArray then
    for var E: TJSONValue in TJSONArray(pKeep) do
      Result:= Result + [E]
  else if pKeep <> nil then
    Result:= [pKeep];
end;
end.
