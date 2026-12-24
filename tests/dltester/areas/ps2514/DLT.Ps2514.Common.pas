unit DLT.Ps2514.Common;

/// <summary>Shared helpers of the PS25-14 twins: ONE SPAWNED engine call per verb (never the in-process host), so a twin and its runner meet the same engine exe, and the runner's `sql --json` row reading.</summary>
/// <remarks>The engine is TDLPaths.EngineExe (DLTESTER_ENGINE_EXE). Every call runs in the fixture folder (TC4Fx.Work), as the runners' Push-Location did. Category ps2514.</remarks>

interface

uses
  DLT.Process,
  DLT.T2c4.Common;

const
  /// <summary>Default hard limit of one engine call (milliseconds).</summary>
  ENG_TIMEOUT_MS = 240000;

/// <summary>Runs the engine once as a child process.</summary>
/// <param name="pFx">Fixture folder; its Work folder is the child's cwd.</param>
/// <param name="pArgs">Verb and flags.</param>
/// <param name="pTimeoutMs">Hard limit.</param>
/// <returns>Exit code and output; Both is the 2&gt;&amp;1 capture.</returns>
/// <exception cref="EOSError">The engine could not be started.</exception>
function Eng(pFx: TC4Fx; const pArgs: array of string; pTimeoutMs: Cardinal = ENG_TIMEOUT_MS): TDLProcResult;

/// <summary>The runner's Sql helper: `sql --json --limit 1000 --query` and the rows as strings (NULL = '').</summary>
/// <param name="pFx">Fixture folder.</param>
/// <param name="pDb">Index DB.</param>
/// <param name="pQuery">SELECT text.</param>
/// <returns>One string array per row, in the SELECT's column order; empty when the call printed no JSON.</returns>
function SqlRows(pFx: TC4Fx; const pDb, pQuery: string): TArray<TArray<string>>;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Paths;

function Eng(pFx: TC4Fx; const pArgs: array of string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pFx.Work, pTimeoutMs);
end;

function SqlRows(pFx: TC4Fx; const pDb, pQuery: string): TArray<TArray<string>>;
begin
  Result:= nil;
  var Txt: string:= Eng(pFx, ['sql', '--db', pDb, '--json', '--limit', '1000', '--query', pQuery]).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rows'));
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if R is TJSONArray then
          for var V: TJSONValue in TJSONArray(R) do
            Row:= Row + [(if V is TJSONNull then '' else V.Value)];
        Result:= Result + [Row];
      end;
  finally
    J.Free;
  end;
end;

end.
