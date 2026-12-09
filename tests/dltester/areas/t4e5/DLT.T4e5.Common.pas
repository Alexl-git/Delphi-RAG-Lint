unit DLT.T4e5.Common;

/// <summary>Shared helpers of the t4e5 twins (DTEST4E sub-slice 5: runners the compiler-blocker scan flagged by mistake -- dcc / msbuild only in comments, in fixture .dproj XML or in build scripts read as text).</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go, DLTESTER_ENGINE_EXE) with `--db` on a scratch folder; the helpers only write and read the scratch folder of a TC4Fx. A twin that needs its own drag-lint.json uses PrivateEngine: a copy of the engine beside a manifest that names scratch paths only.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.T2c4.Common,
  DLT.TwinKit;

const
  /// <summary>Hard limit of one engine child in the t4e5 twins: 3 minutes (the limit TT3.Go uses).</summary>
  T4E5_CHILD_TIMEOUT_MS = 180000;

type
  /// <summary>Static helpers shared by the t4e5 twins.</summary>
  TT5 = class  // dl:ok high-response@28e7 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: static helper/fixture classes call many engine entry points by design
  public
    /// <summary>Runs the engine with the scratch folder as its cwd and returns stdout + stderr (the runners' `2>&1 | Out-String`).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>The combined output.</returns>
    /// <param name="pHermetic">True runs the engine with a hermetic environment (no inherited tool locations).</param>
    class function Both(pFx: TC4Fx; const pArgs: array of string; pHermetic: Boolean = False): string;  // dl:ok default-parameter@f143 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the default is the runner common case
    /// <summary>Runs the engine and returns its exit code only.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>The exit code.</returns>
    /// <param name="pHermetic">True runs the engine with a hermetic environment (no inherited tool locations).</param>
    class function Code(pFx: TC4Fx; const pArgs: array of string; pHermetic: Boolean = False): Integer;  // dl:ok default-parameter@99f3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the default is the runner common case
    /// <summary>A stable fingerprint of every file directly in a folder: 'name=sha256' lines in name order (the runners' Get-FileHash listing).</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>The listing.</returns>
    class function Hashes(const pDir: string): string;
    /// <summary>Parses the JSON that starts at the first '{' (or the first '[' when pArray) of a text, the way the runners cut a banner off a JSON answer.</summary>
    /// <param name="pText">Engine output.</param>
    /// <param name="pArray">True to look for an array start.</param>
    /// <returns>The parsed value, owned by the caller; nil when there is none or it does not parse.</returns>
    class function Json(const pText: string; pArray: Boolean = False): TJSONValue;  // dl:ok default-parameter@f0a8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the default is the runner common case
    /// <summary>The elements of a JSON array member that is an object holding a string member with the given value.</summary>
    /// <param name="pJ">Parsed document (may be nil).</param>
    /// <param name="pArrayKey">Array member name.</param>
    /// <param name="pKey">String member of each element.</param>
    /// <param name="pValue">Wanted value (case-insensitive, like -eq).</param>
    /// <returns>How many elements match.</returns>
    class function CountWith(pJ: TJSONValue; const pArrayKey, pKey, pValue: string): Integer;
    /// <summary>The values of one string member of every element of a JSON array member.</summary>
    /// <param name="pJ">Parsed document (may be nil).</param>
    /// <param name="pArrayKey">Array member name.</param>
    /// <param name="pKey">String member of each element.</param>
    /// <returns>The values in order.</returns>
    class function Values(pJ: TJSONValue; const pArrayKey, pKey: string): TArray<string>;
    /// <summary>The text from the first match of a start pattern up to (not including) the first following match of a stop pattern or the end, the runners' `(?s)START.*?(?=STOP|\z)` slice.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pStart">Start pattern (case-insensitive).</param>
    /// <param name="pStop">Stop pattern (case-insensitive); empty means the end of the text.</param>
    /// <returns>The slice; empty when the start does not match.</returns>
    class function Slice(const pText, pStart, pStop: string): string;
    /// <summary>True when a list holds an item (PowerShell -contains: case-insensitive).</summary>
    /// <param name="pList">The list.</param>
    /// <param name="pItem">The item.</param>
    /// <returns>True when present.</returns>
    class function Has(const pList: TArray<string>; const pItem: string): Boolean;
    /// <summary>Copies the engine (exe, dlls, castlib, rules) into a folder of the scratch fixture, so the copy can be given its own drag-lint.json. The shared hermetic engine of TT3 must never get one.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pSub">Sub folder of the scratch fixture for the copy.</param>
    /// <returns>Full path of the copied drag-lint.exe.</returns>
    class function PrivateEngine(pFx: TC4Fx; const pSub: string): string;
    /// <summary>Runs one exe (the private engine) in a folder and returns stdout + stderr.</summary>
    /// <param name="pExe">Full path of the exe.</param>
    /// <param name="pCwd">Working folder.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <returns>The combined output.</returns>
    class function OutOf(const pExe, pCwd: string; const pArgs: array of string): string;
    /// <summary>A minimal .dproj with a MainSource and optional extra PropertyGroup / ItemGroup content (the runners' hand-written fixtures).</summary>
    /// <param name="pMain">MainSource file name; empty for none.</param>
    /// <param name="pProps">Extra elements inside the first PropertyGroup.</param>
    /// <param name="pRefs">Extra elements inside the ItemGroup.</param>
    /// <returns>The XML text.</returns>
    class function Dproj(const pMain, pProps, pRefs: string): string;
    /// <summary>Joins lines with LF and a closing LF (TC4Fx.Put turns them into CRLF), the runners' multi-line `a`nb`n strings.</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The text.</returns>
    class function L(const pLines: array of string): string;
    /// <summary>Writes the smallest legal unit (unit X; interface implementation end.) into the scratch fixture.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pName">Unit name; also the file name without .pas.</param>
    /// <param name="pSub">Optional sub folder of the scratch fixture.</param>
    class procedure Stub(pFx: TC4Fx; const pName: string; const pSub: string = '');  // dl:ok default-parameter@fed4 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the default is the runner common case
    /// <summary>The compact JSON text of one member (a PowerShell ConvertTo-Json -Compress of the member), empty when absent.</summary>
    /// <param name="pJ">Parsed document (may be nil).</param>
    /// <param name="pKey">Member name.</param>
    /// <returns>The text.</returns>
    class function MemberText(pJ: TJSONValue; const pKey: string): string;
    /// <summary>One string member of the first element of a JSON array member whose own string member has a given value.</summary>
    /// <param name="pJ">Parsed document (may be nil).</param>
    /// <param name="pArrayKey">Array member name.</param>
    /// <param name="pMatchKey">Member to compare.</param>
    /// <param name="pMatchValue">Wanted value (case-insensitive).</param>
    /// <param name="pWantKey">Member to return.</param>
    /// <returns>The value; empty when no element matches.</returns>
    class function Field(pJ: TJSONValue; const pArrayKey, pMatchKey, pMatchValue, pWantKey: string): string;
    /// <summary>Copies files (top folder only) of a repo folder into a scratch folder, the runners' Get-ChildItem -Filter | Copy-Item.</summary>
    /// <param name="pRepoRel">Repo-relative source folder.</param>
    /// <param name="pDest">Absolute destination folder (created).</param>
    /// <param name="pMasks">File masks.</param>
    class procedure CopyMasks(const pRepoRel, pDest: string; const pMasks: array of string);
    /// <summary>The 1-based number of the first line of a text that matches a pattern, 0 when none.</summary>
    /// <param name="pText">The source text.</param>
    /// <param name="pPattern">Pattern (case-insensitive).</param>
    /// <returns>The line number.</returns>
    class function LineOf(const pText, pPattern: string): Integer;
    /// <summary>Runs `sql --db pDb --query pQuery --json --limit 0` (stdout only, the runners discard stderr) and maps the positional rows onto the column names.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Index DB path (scratch only).</param>
    /// <param name="pQuery">SELECT text.</param>
    /// <returns>The rows; empty when the answer has no JSON.</returns>
    class function Sql(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

class function TT5.Both(pFx: TC4Fx; const pArgs: array of string; pHermetic: Boolean): string;
begin
  Result:= TT3.Go(pFx, pArgs, pHermetic).Both;
end;

class function TT5.Code(pFx: TC4Fx; const pArgs: array of string; pHermetic: Boolean): Integer;
begin
  Result:= TT3.Go(pFx, pArgs, pHermetic).ExitCode;
end;

class function TT5.Hashes(const pDir: string): string;  // dl:ok duplicate-code@d30e -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir) do
      Names.Add(ExtractFileName(F));
    Names.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(pA, pB);
      end));
    var Sb: TStringBuilder:= TStringBuilder.Create;
    try
      for var N: string in Names do
        Sb.Append(N).Append('=').Append(THashSHA2.GetHashStringFromFile(TPath.Combine(pDir, N))).Append(#10);
      Result:= Sb.ToString;
    finally
      Sb.Free;
    end;
  finally
    Names.Free;
  end;
end;

class function TT5.Json(const pText: string; pArray: Boolean): TJSONValue;
begin
  Result:= nil;
  var P: Integer:= Pos((if pArray then '[' else '{'), pText);
  if P < 1 then
    Exit;
  Result:= TJSONObject.ParseJSONValue(Copy(pText, P, MaxInt));
end;

class function TT5.CountWith(pJ: TJSONValue; const pArrayKey, pKey, pValue: string): Integer;
begin
  Result:= 0;
  for var V: string in Values(pJ, pArrayKey, pKey) do
    if SameText(V, pValue) then
      Inc(Result);
end;

class function TT5.Values(pJ: TJSONValue; const pArrayKey, pKey: string): TArray<string>;  // dl:ok duplicate-code@b63f -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= nil;
  if pJ = nil then
    Exit;
  var A: TJSONValue:= pJ.FindValue(pArrayKey);
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
    begin
      var S: string:= '';
      if E is TJSONObject then
        TJSONObject(E).TryGetValue<string>(pKey, S);
      Result:= Result + [S];
    end;
end;

class function TT5.Slice(const pText, pStart, pStop: string): string;  // dl:ok duplicate-code@d92f -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= '';
  var M: TMatch:= TRegEx.Match(pText, pStart, [roIgnoreCase]);
  if not M.Success then
    Exit;
  var Rest: string:= Copy(pText, M.Index, MaxInt);
  var Cut: Integer:= Length(Rest);
  if pStop <> '' then
  begin
    var S: TMatch:= TRegEx.Match(Copy(Rest, M.Length + 1, MaxInt), pStop, [roIgnoreCase]);
    if S.Success then
      Cut:= M.Length + S.Index - 1;
  end;
  Result:= Copy(Rest, 1, Cut);
end;

class function TT5.Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

class function TT5.PrivateEngine(pFx: TC4Fx; const pSub: string): string;  // dl:ok duplicate-code@7a1e -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Dir: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(TT3.Exe));
  var Dest: string:= pFx.P(pSub);
  TDirectory.CreateDirectory(Dest);
  for var F: string in TDirectory.GetFiles(Dir) do
  begin
    var N: string:= ExtractFileName(F);
    if SameText(N, 'drag-lint.exe') or SameText(ExtractFileExt(N), '.dll') or SameText(ExtractFileExt(N), '.castlib') then
      TFile.Copy(F, TPath.Combine(Dest, N), True);
  end;
  var RulesSrc: string:= TPath.Combine(Dir, 'rules');
  if TDirectory.Exists(RulesSrc) then
    for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(Dest, 'rules'), F.Substring(RulesSrc.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  Result:= TPath.Combine(Dest, 'drag-lint.exe');
end;

class function TT5.OutOf(const pExe, pCwd: string; const pArgs: array of string): string;
begin
  Result:= TDLProcess.Run(pExe, pArgs, pCwd, T4E5_CHILD_TIMEOUT_MS).Both;
end;

class function TT5.Dproj(const pMain, pProps, pRefs: string): string;
begin
  var Props: string:= (if pMain <> '' then '<MainSource>' + pMain + '</MainSource>' else '') + pProps;
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + (if Props <> '' then '<PropertyGroup>' + Props + '</PropertyGroup>' else '') +
    '<ItemGroup>' + pRefs + '</ItemGroup></Project>' + #10;
end;

class function TT5.L(const pLines: array of string): string;
begin
  Result:= '';
  for var S: string in pLines do
    Result:= Result + S + #10;
end;

class procedure TT5.Stub(pFx: TC4Fx; const pName: string; const pSub: string);
begin
  pFx.Put((if pSub = '' then '' else pSub + '\') + pName + '.pas', L(['unit ' + pName + ';', 'interface', 'implementation', 'end.']));
end;

class function TT5.MemberText(pJ: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pJ <> nil then
  begin
    var M: TJSONValue:= pJ.FindValue(pKey);
    if M <> nil then
      Result:= M.ToJSON;
  end;
end;

class function TT5.Field(pJ: TJSONValue; const pArrayKey, pMatchKey, pMatchValue, pWantKey: string): string;
begin
  Result:= '';
  if pJ = nil then
    Exit;
  var A: TJSONValue:= pJ.FindValue(pArrayKey);
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(C4Str(E, pMatchKey), pMatchValue) then
        Exit(C4Str(E, pWantKey));
end;

class procedure TT5.CopyMasks(const pRepoRel, pDest: string; const pMasks: array of string);
begin
  TDirectory.CreateDirectory(pDest);
  var Src: string:= TDLPaths.Repo(pRepoRel);
  for var Mask: string in pMasks do
    for var F: string in TDirectory.GetFiles(Src, Mask) do
      TFile.Copy(F, TPath.Combine(pDest, ExtractFileName(F)), True);
end;

class function TT5.LineOf(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var K: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[K], pPattern, [roIgnoreCase]) then
      Exit(K + 1);
end;

class function TT5.Sql(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--query', pQuery, '--json', '--limit', '0']).StdOut;
  var J: TJSONValue:= Json(Txt);
  if J = nil then
    Exit;
  try
    for var C: TJSONValue in TJSONArray(J.FindValue('columns')) do
      Result.Cols:= Result.Cols + [C4Str(C, 'name')];
    for var R: TJSONValue in TJSONArray(J.FindValue('rows')) do
    begin
      var Row: TArray<string>:= nil;
      for var V: TJSONValue in TJSONArray(R) do
        Row:= Row + [(if V is TJSONNull then '' else V.Value)];
      Result.Rows:= Result.Rows + [Row];
    end;
  finally
    J.Free;
  end;
end;

end.