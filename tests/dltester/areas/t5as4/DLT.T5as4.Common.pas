unit DLT.T5as4.Common;

/// <summary>Helpers shared by the t5as4 twins: spawned engine calls, `sql --json` and `rules --json` readers.</summary>
/// <remarks>The engine is spawned (TDLProcess, DLTESTER_ENGINE_EXE through TDLPaths.EngineExe) because rule loading is fresh-process state. Static helpers; no state.</remarks>

interface

uses
  System.JSON,
  DLT.Json,
  DLT.Process;

type
  /// <summary>Static `rules --json` readers for the catalog twins.</summary>
  TT4 = class
  public
    /// <summary>Runs the engine in a spawned process (fresh-process state: index, resolve caches, --library-db, lint, fix).</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <param name="pWork">Working directory of the child.</param>
    /// <returns>Exit code and captured output (Both = the runner 2>&1).</returns>
    /// <exception cref="EInvalidOpException">No engine is configured.</exception>
    class function Spawn(const pArgs: array of string; const pWork: string): TDLProcResult;
    /// <summary>Runs `sql --json --limit 5000 --query pQuery --db pDb` in a spawned engine and parses it.</summary>
    /// <param name="pDb">Database path.</param>
    /// <param name="pWork">Working directory.</param>
    /// <param name="pQuery">The SQL text.</param>
    /// <returns>The parsed result; Parsed = False when the output holds no JSON object.</returns>
    class function Sql(const pDb, pWork, pQuery: string): TDLSqlResult;
    /// <summary>Runs `rules --json [--rules-dir pRulesDir]` in a spawned engine and parses the object.</summary>
    /// <param name="pRulesDir">Rules folder, or '' for the engine's own.</param>
    /// <returns>The parsed root object; the caller owns and frees it.</returns>
    /// <exception cref="EInvalidOpException">No engine is configured, or the output holds no JSON object.</exception>
    class function RulesJson(const pRulesDir: string): TJSONObject;
    /// <summary>The rule object whose id is pId.</summary>
    /// <param name="pRoot">The `rules --json` root.</param>
    /// <param name="pId">Rule id.</param>
    /// <returns>The rule object (owned by pRoot), or nil when absent.</returns>
    class function RuleOf(pRoot: TJSONObject; const pId: string): TJSONObject;
    /// <summary>PowerShell `$rule.key -eq $want` for a boolean field.</summary>
    /// <param name="pRule">The rule object; nil gives False.</param>
    /// <param name="pKey">Field name.</param>
    /// <param name="pWant">The boolean to compare with.</param>
    /// <returns>True when the field exists as a JSON boolean equal to pWant.</returns>
    class function FlagIs(pRule: TJSONObject; const pKey: string; pWant: Boolean): Boolean;
    /// <summary>The string value of a field.</summary>
    /// <param name="pRule">The rule object; nil gives ''.</param>
    /// <param name="pKey">Field name.</param>
    /// <returns>The value, or '' when absent.</returns>
    class function Str(pRule: TJSONObject; const pKey: string): string;
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.WorkDir;

class function TT4.Spawn(const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EInvalidOpException.Create('no engine exe (DLTESTER_ENGINE_EXE)');
  Result:= TDLProcess.Run(Exe, pArgs, pWork);
end;

class function TT4.Sql(const pDb, pWork, pQuery: string): TDLSqlResult;
begin
  var Raw: string:= Spawn(['sql', '--db', pDb, '--json', '--limit', '5000', '--query', pQuery], pWork).StdOut;
  var B: Integer:= Raw.IndexOf('{');
  if B < 0 then
    Exit(Default(TDLSqlResult));
  Result:= TDLJson.Sql(Raw.Substring(B));
end;

class function TT4.RulesJson(const pRulesDir: string): TJSONObject;
begin
  var Work: string:= TDLWorkDir.New('t5rules');
  var R: TDLProcResult:=
    (if pRulesDir = '' then Spawn(['rules', '--json'], Work)
     else Spawn(['rules', '--json', '--rules-dir', pRulesDir], Work));
  var B: Integer:= R.StdOut.IndexOf('{');
  if B < 0 then
    raise EInvalidOpException.Create('rules --json printed no JSON object');
  Result:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B)) as TJSONObject;
  if Result = nil then
    raise EInvalidOpException.Create('rules --json output is not a JSON object');
end;

class function TT4.RuleOf(pRoot: TJSONObject; const pId: string): TJSONObject;
begin
  Result:= nil;
  var Arr: TJSONArray:= pRoot.GetValue('rules') as TJSONArray;
  if Arr = nil then
    Exit;
  for var V: TJSONValue in Arr do
    if (V is TJSONObject) and (V.GetValue<string>('id', '') = pId) then
      Exit(TJSONObject(V));
end;

class function TT4.FlagIs(pRule: TJSONObject; const pKey: string; pWant: Boolean): Boolean;
begin
  Result:= False;
  if pRule = nil then
    Exit;
  var V: TJSONValue:= pRule.GetValue(pKey);
  if V is TJSONBool then
    Result:= TJSONBool(V).AsBoolean = pWant;
end;

class function TT4.Str(pRule: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if pRule <> nil then
    Result:= pRule.GetValue<string>(pKey, '');
end;

end.
