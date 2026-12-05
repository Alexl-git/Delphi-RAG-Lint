unit DLT.T2e2.Common;

/// <summary>Shared helpers of the DTEST2e-B twins (area t2e2): symbol lookups through `query --json`.</summary>
/// <remarks>Complements DLT.T2e1.Common (outcome table, engine wrappers). Category t2e2.</remarks>

interface

type
  /// <summary>Static query helpers for the t2e2 twins.</summary>
  TT2e2 = class
  public
    /// <summary>Runs `query --name pName --exact --db pDb --json` and returns the hit count and the first hit's field.</summary>
    /// <param name="pDb">Project DB.</param>
    /// <param name="pName">Exact symbol name.</param>
    /// <param name="pField">JSON field of the first hit to return (for example signature).</param>
    /// <param name="pHits">Number of hits returned.</param>
    /// <returns>The first hit's field text, '' when there is no hit.</returns>
    class function QueryField(const pDb, pName, pField: string; out pHits: Integer): string;
    /// <summary>Runs the text form of `sql --query` and returns only the data rows (header, rule and footer dropped).</summary>
    /// <param name="pDb">Project DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>Data rows joined by LF, no trailing blank line.</returns>
    class function SqlText(const pDb, pQuery: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T2e1.Common;

class function TT2e2.QueryField(const pDb, pName, pField: string; out pHits: Integer): string;
begin
  Result:= '';
  pHits:= 0;
  var Raw: string:= TT2e.Eng(['query', '--name', pName, '--exact', '--db', pDb, '--json']).StdOut;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(Raw.IndexOf('[')));
  try
    if V is TJSONArray then
      begin
        pHits:= TJSONArray(V).Count;
        if (pHits > 0) and (TJSONArray(V).Items[0] is TJSONObject) then
          TJSONArray(V).Items[0].TryGetValue<string>(pField, Result);
      end;
  finally
    V.Free;
  end;
end;

class function TT2e2.SqlText(const pDb, pQuery: string): string;
begin
  Result:= '';
  var N: Integer:= 0;
  for var L: string in TT2e.Eng(['sql', '--db', pDb, '--query', pQuery]).StdOut.Split([#10]) do
    begin
      Inc(N);
      var T: string:= L.TrimRight;
      if (N <= 2) or (T = '') or T.Contains('row(s) in') or T.StartsWith('(loaded') then
        Continue;
      if Result <> '' then
        Result:= Result + #10;  // dl:ok concat-in-loop@02e6 -- REVIEWED 2026-12-03 DTEST2e-B: two-iteration test accumulator
      Result:= Result + T;  // dl:ok concat-in-loop@76bd -- REVIEWED 2026-12-03 DTEST2e-B: two-iteration test accumulator
    end;
end;

end.
