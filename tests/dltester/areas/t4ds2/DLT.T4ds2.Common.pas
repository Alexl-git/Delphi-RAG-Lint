unit DLT.T4ds2.Common;

/// <summary>Shared helpers of the t4ds2 twins (DTEST4D slice 2, 1.69): JSON rows of a spawned `query ... --json`, a quiet index run and a null-safe field read, on top of DLT.T3s1.Common TT3 (every engine call is a SPAWNED engine).</summary>
/// <remarks>Reused by the generic_symbol_names, indexed_receiver_member_refs and grammar twins, which all index a few fixture units and read the verbs' JSON. Category t4ds2.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Static helpers shared by the t4ds2 twins.</summary>
  TT4s2 = class
  public
    /// <summary>Indexes a folder into a DB with the spawned engine (`index &lt;src&gt; --db &lt;db&gt; --quiet`).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pSrc">The folder to index.</param>
    /// <param name="pDb">The DB to create.</param>
    /// <returns>The engine exit code.</returns>
    class function Idx(pFx: TC4Fx; const pSrc, pDb: string): Integer;
    /// <summary>Spawns the engine and parses stdout from the first `[` or `{` as JSON.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The engine arguments (the caller adds --json).</param>
    /// <returns>The parsed value; nil when the output is not JSON. The caller frees it.</returns>
    class function Json(pFx: TC4Fx; const pArgs: array of string): TJSONValue;
    /// <summary>The row objects of a verb's JSON output: a bare array, or the array under pKey of an object.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The engine arguments (the caller adds --json).</param>
    /// <param name="pHolder">Receives the parsed JSON; the caller frees it.</param>
    /// <param name="pKey">Key of the array inside an object result; '' when the output is a bare array.</param>
    /// <returns>The rows as objects (owned by the returned holder); free the holder.</returns>
    class function Rows(pFx: TC4Fx; const pArgs: array of string; out pHolder: TJSONValue; const pKey: string): TArray<TJSONObject>; overload;
    /// <summary>The row objects of a verb's JSON output that is a bare array.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The engine arguments (the caller adds --json).</param>
    /// <param name="pHolder">Receives the parsed JSON; the caller frees it.</param>
    /// <returns>The rows as objects.</returns>
    class function Rows(pFx: TC4Fx; const pArgs: array of string; out pHolder: TJSONValue): TArray<TJSONObject>; overload;
    /// <summary>A field of a row as text: '' when absent or JSON null, `true`/`false` for booleans.</summary>
    /// <param name="pRow">The row object.</param>
    /// <param name="pKey">The field name.</param>
    /// <returns>The text.</returns>
    class function Fld(pRow: TJSONValue; const pKey: string): string;
    /// <summary>Writes a fixture of this area (tests\dltester\areas\t4ds2\fixtures, ASCII) into a scratch folder.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFixName">File name inside fixtures.</param>
    /// <param name="pTarget">Relative target name in the scratch folder.</param>
    class procedure PutFix(pFx: TC4Fx; const pFixName, pTarget: string);
    /// <summary>Writes a one-unit fixture the way the grammar runners' Write-Unit does: unit/interface/implementation skeleton, LF text (TC4Fx.Put makes it CRLF).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pSub">Sub folder of the scratch folder.</param>
    /// <param name="pName">Unit name (= file name).</param>
    /// <param name="pIntf">Interface section text.</param>
    /// <param name="pImpl">Implementation section text.</param>
    /// <param name="pGap">Text between the implementation and `end.` (the runners differ: two LF or one).</param>
    class procedure PutUnit(pFx: TC4Fx; const pSub, pName, pIntf, pImpl, pGap: string);
    /// <summary>The grammar runners' Build-Db: `index &lt;dir&gt; --db &lt;db&gt; --library-db none --rule-cache-warm off`, run in the folder.</summary>
    /// <param name="pFx">The scratch folder (its Cwd is set to pDir).</param>
    /// <param name="pDir">Folder to index.</param>
    /// <param name="pDb">The DB.</param>
    /// <returns>The engine exit code.</returns>
    class function BuildDb(pFx: TC4Fx; const pDir, pDb: string): Integer;
    /// <summary>The grammar runners' Get-ParseFindings: findings of the parser-error and syntax-error rules over a folder.</summary>
    /// <param name="pFx">The scratch folder (its Cwd is set to pDir).</param>
    /// <param name="pDir">Folder to lint.</param>
    /// <param name="pDb">The index DB.</param>
    /// <returns>The findings of those two rules.</returns>
    class function ParseHits(pFx: TC4Fx; const pDir, pDb: string): TArray<TTwinFind>;
    /// <summary>All symbols as (p = file path, n = name) rows (`sql --json`).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <returns>The rows.</returns>
    class function SymRows(pFx: TC4Fx; const pDb: string): TTwinRows;
    /// <summary>The names of the symbol rows whose file base name is pUnit.</summary>
    /// <param name="pRows">The SymRows rows.</param>
    /// <param name="pUnit">File base name without extension.</param>
    /// <returns>The names.</returns>
    class function NamesOf(const pRows: TTwinRows; const pUnit: string): TArray<string>;
    /// <summary>Whether a name list holds a name (case-sensitive, as the runners' -ceq).</summary>
    /// <param name="pNames">The list.</param>
    /// <param name="pName">The name.</param>
    /// <returns>True when present.</returns>
    class function HasName(const pNames: TArray<string>; const pName: string): Boolean;
    /// <summary>Concatenates an argument list and extra arguments.</summary>
    /// <param name="pA">The fixed arguments.</param>
    /// <param name="pB">The arguments appended.</param>
    /// <returns>The joined list.</returns>
    class function Cat(const pA: array of string; const pB: TArray<string>): TArray<string>;
    /// <summary>Reads a fixture file of this area (tests\dltester\areas\t4ds2\fixtures) as ASCII text.</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text.</returns>
    class function FixText(const pName: string): string;
    /// <summary>Makes an engine copy for a scenario that must change or stage files beside it: drag-lint.exe of the lane engine (TT3.Exe), every DLL beside it and rules\ (never a drag-lint.json).</summary>
    /// <param name="pDest">The folder to create.</param>
    /// <returns>The full path of the copy's drag-lint.exe.</returns>
    class function CopyEngine(const pDest: string): string;
  end;

implementation

uses
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common;

class function TT4s2.Idx(pFx: TC4Fx; const pSrc, pDb: string): Integer;
begin
  Result:= TT3.Go(pFx, ['index', pSrc, '--db', pDb, '--quiet']).ExitCode;
end;

class function TT4s2.Json(pFx: TC4Fx; const pArgs: array of string): TJSONValue;
begin
  var Txt: string:= TT3.Go(pFx, pArgs).StdOut;
  var B: Integer:= Txt.IndexOfAny(['[', '{']);
  Result:= nil;
  if B >= 0 then
    Result:= TJSONObject.ParseJSONValue(Txt.Substring(B));
end;

class function TT4s2.Rows(pFx: TC4Fx; const pArgs: array of string; out pHolder: TJSONValue; const pKey: string): TArray<TJSONObject>;
begin
  Result:= nil;
  pHolder:= Json(pFx, pArgs);
  var Arr: TJSONValue:= pHolder;
  if (pHolder <> nil) and (pKey <> '') then
    Arr:= pHolder.FindValue(pKey);
  if Arr is TJSONArray then
    for var V: TJSONValue in TJSONArray(Arr) do
      if V is TJSONObject then
        Result:= Result + [TJSONObject(V)];
end;

class function TT4s2.Rows(pFx: TC4Fx; const pArgs: array of string; out pHolder: TJSONValue): TArray<TJSONObject>;
begin
  Result:= Rows(pFx, pArgs, pHolder, '');
end;

class function TT4s2.Fld(pRow: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pRow = nil then
    Exit;
  var V: TJSONValue:= pRow.FindValue(pKey);
  if (V <> nil) and (V is not TJSONNull) then
    Result:= V.Value;
end;

class procedure TT4s2.PutFix(pFx: TC4Fx; const pFixName, pTarget: string);
begin
  pFx.Put(pTarget, TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4ds2\fixtures\' + pFixName), TEncoding.ASCII));
end;

class procedure TT4s2.PutUnit(pFx: TC4Fx; const pSub, pName, pIntf, pImpl, pGap: string);
begin
  pFx.Put(pSub + '\' + pName + '.pas', 'unit ' + pName + ';'#10#10'interface'#10#10 + pIntf + #10#10'implementation'#10#10 + pImpl + pGap + 'end.'#10);
end;

class function TT4s2.BuildDb(pFx: TC4Fx; const pDir, pDb: string): Integer;
begin
  pFx.Cwd:= pDir;
  Result:= TT3.Go(pFx, ['index', pDir, '--db', pDb, '--library-db', 'none', '--rule-cache-warm', 'off']).ExitCode;
end;

class function TT4s2.ParseHits(pFx: TC4Fx; const pDir, pDb: string): TArray<TTwinFind>;
begin
  Result:= nil;
  pFx.Cwd:= pDir;
  for var R: string in ['parser-error', 'syntax-error'] do
    for var F: TTwinFind in TT3.Finds(pFx, ['lint', pDir, '--db', pDb, '--rule', R]) do
      if (F.Rule = 'parser-error') or (F.Rule = 'syntax-error') then
        Result:= Result + [F];
end;

class function TT4s2.SymRows(pFx: TC4Fx; const pDb: string): TTwinRows;
begin
  Result:= TT3.Sql(pFx, pDb, 'SELECT f.path AS p, s.name AS n FROM symbols s JOIN files f ON f.id = s.file_id');
end;

class function TT4s2.NamesOf(const pRows: TTwinRows; const pUnit: string): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if SameText(TPath.GetFileNameWithoutExtension(pRows.Cell(I, 'p')), pUnit) then
      Result:= Result + [pRows.Cell(I, 'n')];
end;

class function TT4s2.HasName(const pNames: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in pNames do
    if N = pName then
      Exit(True);
end;

class function TT4s2.Cat(const pA: array of string; const pB: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in pA do
    Result:= Result + [S];
  Result:= Result + pB;
end;

class function TT4s2.FixText(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4ds2\fixtures\' + pName), TEncoding.ASCII);
end;

class function TT4s2.CopyEngine(const pDest: string): string;
begin
  var Src: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(TT3.Exe));
  TDirectory.CreateDirectory(pDest);
  TFile.Copy(TT3.Exe, TPath.Combine(pDest, 'drag-lint.exe'), True);
  for var F: string in TDirectory.GetFiles(Src, '*.dll') do
    TFile.Copy(F, TPath.Combine(pDest, ExtractFileName(F)), True);
  var Rules: string:= TPath.Combine(Src, 'rules');
  if TDirectory.Exists(Rules) then
    for var F: string in TDirectory.GetFiles(Rules, '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= TPath.Combine(TPath.Combine(pDest, 'rules'), F.Substring(Rules.Length + 1));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  Result:= TPath.Combine(pDest, 'drag-lint.exe');
end;

end.
