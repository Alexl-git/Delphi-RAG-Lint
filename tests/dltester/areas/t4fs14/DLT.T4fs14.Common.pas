unit DLT.T4fs14.Common;

/// <summary>Shared helpers of the t4fs14 twins (DTEST4F slice 14, helper h3, 1.68/1.69): PowerShell-style regex match, the runners' sql-json read and index helpers, ASCII fixture writing.</summary>
/// <remarks>Built on DLT.T3s1.Common (TT3: spawned private engine) and DLT.T4ds1.Common (TT4: hand SQLite writer for scratch DBs). Every --db goes through TT4fDb.Guard. Scratch folders come from TC4Fx. Category t4fs14.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers shared by the t4fs14 twins.</summary>
  TT14 = class
  public
    /// <summary>PowerShell -match: a case-INSENSITIVE regex search (.NET and PCRE agree on the patterns the runners use).</summary>
    /// <param name="pText">The text searched.</param>
    /// <param name="pPattern">The regex.</param>
    /// <returns>True when the pattern matches anywhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Spawns `sql --query --db --json` and returns STDOUT only (the runners drop stderr with 2&gt;$null).</summary>
    /// <param name="pFx">Scratch folder (the cwd).</param>
    /// <param name="pDb">Scratch DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The JSON text.</returns>
    class function Sql(pFx: TC4Fx; const pDb, pQuery: string): string;
    /// <summary>Spawns `index &lt;pRoot&gt; --db &lt;pDb&gt;` plus extra arguments and returns the merged output (the runners' 2&gt;&amp;1).</summary>
    /// <param name="pFx">Scratch folder (the cwd).</param>
    /// <param name="pRoot">Index root (absolute or relative to the cwd).</param>
    /// <param name="pDb">Scratch DB.</param>
    /// <param name="pExtra">Extra arguments (e.g. --quiet).</param>
    /// <returns>The process result.</returns>
    class function Idx(pFx: TC4Fx; const pRoot, pDb: string; const pExtra: array of string): TDLProcResult;
    /// <summary>The number of per-file progress lines (" -&gt; N symbols") of an index output: the files parsed by that run.</summary>
    /// <param name="pOut">The index output.</param>
    /// <returns>The count.</returns>
    class function Parsed(const pOut: string): Integer;
  end;

implementation

uses
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common;

class function TT14.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT14.Sql(pFx: TC4Fx; const pDb, pQuery: string): string;
begin
  Result:= TT3.Go(pFx, ['sql', '--query', pQuery, '--db', TT4fDb.Guard(pDb), '--json']).StdOut;
end;

class function TT14.Idx(pFx: TC4Fx; const pRoot, pDb: string; const pExtra: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= ['index', pRoot, '--db', TT4fDb.Guard(pDb)];
  for var A: string in pExtra do Args:= Args + [A];
  Result:= TT3.Go(pFx, Args);
end;

class function TT14.Parsed(const pOut: string): Integer;
begin
  Result:= 0;
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, ' -> \d+ symbols', [roIgnoreCase]) then Inc(Result);
end;

end.
