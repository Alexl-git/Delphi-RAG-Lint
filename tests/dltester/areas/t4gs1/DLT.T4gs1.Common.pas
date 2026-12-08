unit DLT.T4gs1.Common;

/// <summary>Shared helpers of the t4g twins (DTEST4G, 1.68; copied from DLT.T4bs3.Common of DTEST4B slice 3): the runners' case-insensitive -match, raw finding JSON (column and end line, which TTwinFind does not carry) and fixture text of this area. Engine calls go through TT3 (DLT.T3s1.Common, spawned engines).</summary>
/// <remarks>Fixtures of this area live in tests\dltester\areas\t4gs1\fixtures as *.txt. Scratch folders come from TC4Fx (deleted at the end of the fixture).</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T2c4.Common;

type
  /// <summary>One finding of `lint-all --json` with the fields TTwinFind lacks.</summary>
  TT4gFind = record
    /// <summary>Full file path.</summary>
    FilePath: string;
    /// <summary>First line.</summary>
    StartLine: Integer;
    /// <summary>First column.</summary>
    StartCol: Integer;
    /// <summary>Last line.</summary>
    EndLine: Integer;
    /// <summary>Message text.</summary>
    Msg: string;
  end;

  /// <summary>One row of uses-audit --format json (the fields the twins read).</summary>
  TUsesAuditRow = record
    /// <summary>The audited unit name (JSON field unit).</summary>
    UnitName: string;
    /// <summary>Line of the uses entry.</summary>
    Line: Integer;
  end;

  /// <summary>One `sql` run: exit code, stderr text, stdout text and the JSON envelope fields the cap runner reads.</summary>
  TSqlRun = record
    /// <summary>Process exit code.</summary>
    Code: Integer;
    /// <summary>stderr text.</summary>
    Err: string;
    /// <summary>stdout text.</summary>
    Txt: string;
    /// <summary>True when the JSON envelope parsed.</summary>
    Parsed: Boolean;
    /// <summary>Number of rows in the envelope.</summary>
    Rows: Integer;
    /// <summary>The envelope's truncated flag.</summary>
    Truncated: Boolean;
    /// <summary>The envelope's row_limit (-1 when absent).</summary>
    RowLimit: Integer;
    /// <summary>The envelope's total_rows (-1 when absent).</summary>
    Total: Integer;
  end;

  /// <summary>The sql_reads and sql_writes text of one routine (symbol_facts).</summary>
  TFactPair = record
    /// <summary>symbol_facts.sql_reads.</summary>
    Reads: string;
    /// <summary>symbol_facts.sql_writes.</summary>
    Writes: string;
  end;

  /// <summary>Static helpers shared by the t4g twins.</summary>
  TT4g = class
  public
    /// <summary>PowerShell -match: a case-INSENSITIVE regular expression search.</summary>
    /// <param name="pText">The text searched.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Spawns `lint-all --db &lt;db&gt; --rule &lt;rule&gt; --json` and returns the findings with positions.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pRule">The rule id.</param>
    /// <returns>The findings of that rule (an unparsable output gives none).</returns>
    class function LintAll(pFx: TC4Fx; const pDb, pRule: string): TArray<TT4gFind>;
    /// <summary>Findings whose file name (no folder) is pName.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pName">File name, case-insensitive.</param>
    /// <returns>The matches.</returns>
    class function InFile(const pAll: TArray<TT4gFind>; const pName: string): TArray<TT4gFind>;
    /// <summary>Spawns uses-audit on a unit (json format) and parses the bare array.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFile">The unit audited.</param>
    /// <param name="pDb">The index DB.</param>
    /// <returns>The rows (unparsable output gives none).</returns>
    class function UsesAudit(pFx: TC4Fx; const pFile, pDb: string): TArray<TUsesAuditRow>;
    /// <summary>Parses the JSON envelope of a sql result (text from its first brace) into a TSqlRun.</summary>
    /// <param name="pText">The stdout text or the --output file text.</param>
    /// <returns>A run with Parsed set when the envelope parsed (Exit / Err / Out are left empty).</returns>
    class function ParseSql(const pText: string): TSqlRun;
    /// <summary>Spawns sql with the given arguments and parses its stdout envelope.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pExtra">Arguments after --db.</param>
    /// <returns>The run.</returns>
    class function RunSql(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TSqlRun;
    /// <summary>Findings in one file starting on one line.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pName">File name, case-insensitive.</param>
    /// <param name="pLine">Start line.</param>
    /// <returns>The matches.</returns>
    class function AtLine(const pAll: TArray<TT4gFind>; const pName: string; pLine: Integer): TArray<TT4gFind>;
    /// <summary>Reads symbol_facts of every method / procedure / function of an indexed scratch folder (sql_reads / sql_writes), keyed by routine name.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <returns>A new dictionary the caller frees (a repeated name keeps the last row, like the runners' hashtable).</returns>
    class function RoutineFacts(pFx: TC4Fx; const pDb: string): TDictionary<string, TFactPair>;
    /// <summary>Records the two checks "name sql_reads = 'x'" and "name sql_writes = 'y'" of the sql_dollar / sql_quoted runners.</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pFacts">The routine facts.</param>
    /// <param name="pName">The routine name.</param>
    /// <param name="pReads">Expected sql_reads.</param>
    /// <param name="pWrites">Expected sql_writes.</param>
    /// <param name="pExact">True = case-sensitive compare (-ceq), False = PowerShell -eq.</param>
    class procedure ExpectFact(pRec: TC4Rec; pFacts: TDictionary<string, TFactPair>; const pName, pReads, pWrites: string; pExact: Boolean);
    /// <summary>Parses stdout as one JSON value, like ConvertFrom-Json (no leading-brace search).</summary>
    /// <param name="pText">The stdout text.</param>
    /// <returns>The value (caller frees) or nil when it does not parse.</returns>
    class function AsJson(const pText: string): TJSONValue;
    /// <summary>Count of the non-null elements of a key's value (absent or null = 0, a scalar = 1), the runners' CountOf.</summary>
    /// <param name="pJ">The document (may be nil).</param>
    /// <param name="pKey">The key.</param>
    /// <returns>The count.</returns>
    class function CountOf(pJ: TJSONValue; const pKey: string): Integer;
    /// <summary>True when the object has the key at all (a null value counts).</summary>
    /// <param name="pJ">The document (may be nil).</param>
    /// <param name="pKey">The key.</param>
    /// <returns>Presence.</returns>
    class function HasKey(pJ: TJSONValue; const pKey: string): Boolean;
    /// <summary>True when the key holds a JSON boolean equal to pWant (PowerShell $o.key -eq $true / $false).</summary>
    /// <param name="pJ">The document (may be nil).</param>
    /// <param name="pKey">The key.</param>
    /// <param name="pWant">The wanted value.</param>
    /// <returns>True on a match; an absent key or a non-boolean is False.</returns>
    class function IsBool(pJ: TJSONValue; const pKey: string; pWant: Boolean): Boolean;
    /// <summary>The non-empty string elements of a key's array.</summary>
    /// <param name="pJ">The document (may be nil).</param>
    /// <param name="pKey">The key.</param>
    /// <returns>The strings.</returns>
    class function PathList(pJ: TJSONValue; const pKey: string): TArray<string>;
    /// <summary>Reads a fixture of this area as ASCII text.</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text.</returns>
    /// <remarks>A missing fixture raises: the test fails, never passes vacuously.</remarks>
    class function Fix(const pName: string): string;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

class function TT4g.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4g.LintAll(pFx: TC4Fx; const pDb, pRule: string): TArray<TT4gFind>;
begin
  Result:= nil;
  var Txt: string:= TT3.Go(pFx, ['lint-all', '--db', pDb, '--rule', pRule, '--json']).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J is not TJSONArray then
      Exit;
    for var E: TJSONValue in TJSONArray(J) do
      if E.GetValue<string>('rule', '') = pRule then
      begin
        var F: TT4gFind;
        F.FilePath:= E.GetValue<string>('file_path', '');
        F.StartLine:= E.GetValue<Integer>('start_line', -1);
        F.StartCol:= E.GetValue<Integer>('start_col', -1);
        F.EndLine:= E.GetValue<Integer>('end_line', -1);
        F.Msg:= E.GetValue<string>('message', '');
        Result:= Result + [F];
      end;
  finally
    J.Free;
  end;
end;

class function TT4g.InFile(const pAll: TArray<TT4gFind>; const pName: string): TArray<TT4gFind>;
begin
  Result:= nil;
  for var F: TT4gFind in pAll do
    if SameText(TPath.GetFileName(F.FilePath), pName) then
      Result:= Result + [F];
end;

class function TT4g.UsesAudit(pFx: TC4Fx; const pFile, pDb: string): TArray<TUsesAuditRow>;
begin
  Result:= nil;
  var Txt: string:= TT3.Go(pFx, ['uses-audit', pFile, '--db', pDb, '--format', 'json']).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J is not TJSONArray then
      Exit;
    for var E: TJSONValue in TJSONArray(J) do
    begin
      var R: TUsesAuditRow;
      R.UnitName:= E.GetValue<string>('unit', '');
      R.Line:= E.GetValue<Integer>('line', -1);
      Result:= Result + [R];
    end;
  finally
    J.Free;
  end;
end;

class function TT4g.ParseSql(const pText: string): TSqlRun;
begin
  Result:= Default(TSqlRun);
  Result.RowLimit:= -1;
  Result.Total:= -1;
  var B: Integer:= pText.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    if J is not TJSONObject then
      Exit;
    Result.Parsed:= True;
    var Rs: TJSONValue:= J.FindValue('rows');
    if Rs is TJSONArray then
      Result.Rows:= TJSONArray(Rs).Count;
    Result.Truncated:= J.GetValue<Boolean>('truncated', False);
    Result.RowLimit:= J.GetValue<Integer>('row_limit', -1);
    Result.Total:= J.GetValue<Integer>('total_rows', -1);
  finally
    J.Free;
  end;
end;

class function TT4g.RunSql(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TSqlRun;
begin
  var A: TArray<string>:= ['sql', '--db', pDb];
  for var S: string in pExtra do
    A:= A + [S];
  var R: TDLProcResult:= TT3.Go(pFx, A);
  Result:= ParseSql(R.StdOut);
  Result.Code:= R.ExitCode;
  Result.Err:= R.StdErr;
  Result.Txt:= R.StdOut;
end;

class function TT4g.AtLine(const pAll: TArray<TT4gFind>; const pName: string; pLine: Integer): TArray<TT4gFind>;
begin
  Result:= nil;
  for var F: TT4gFind in InFile(pAll, pName) do
    if F.StartLine = pLine then
      Result:= Result + [F];
end;

class function TT4g.RoutineFacts(pFx: TC4Fx; const pDb: string): TDictionary<string, TFactPair>;
begin
  Result:= TDictionary<string, TFactPair>.Create;
  var Q: TTwinRows:= TT3.Sql(pFx, pDb, 'select s.name, coalesce(f.sql_reads,''''), coalesce(f.sql_writes,'''') from symbol_facts f join symbols s on s.id = f.symbol_id where s.kind in (''method'',''procedure'',''function'')');
  for var I: Integer:= 0 to Length(Q.Rows) - 1 do
  begin
    var P: TFactPair;
    P.Reads:= Q.Rows[I][1];
    P.Writes:= Q.Rows[I][2];
    Result.AddOrSetValue(Q.Rows[I][0], P);
  end;
end;

class procedure TT4g.ExpectFact(pRec: TC4Rec; pFacts: TDictionary<string, TFactPair>; const pName, pReads, pWrites: string; pExact: Boolean);
begin
  var P: TFactPair;
  if not pFacts.TryGetValue(pName, P) then
    P:= Default(TFactPair);
  var Eq: TFunc<string, string, Boolean>:=
    function(pA, pB: string): Boolean
    begin
      Result:= (if pExact then pA = pB else SameText(pA, pB));
    end;
  pRec.Add(pName + ' sql_reads = ''' + pReads + '''', Eq(P.Reads, pReads), 'actual=''' + P.Reads + '''');
  pRec.Add(pName + ' sql_writes = ''' + pWrites + '''', Eq(P.Writes, pWrites), 'actual=''' + P.Writes + '''');
end;

class function TT4g.AsJson(const pText: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pText.Trim);
end;

class function TT4g.CountOf(pJ: TJSONValue; const pKey: string): Integer;
begin
  Result:= 0;
  if pJ is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pJ).GetValue(pKey);
  if (V = nil) or (V is TJSONNull) then
    Exit;
  if V is TJSONArray then
  begin
    for var E: TJSONValue in TJSONArray(V) do
      if E is not TJSONNull then
        Inc(Result);
  end
  else
    Result:= 1;
end;

class function TT4g.HasKey(pJ: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pJ is TJSONObject) and (TJSONObject(pJ).GetValue(pKey) <> nil);
end;

class function TT4g.IsBool(pJ: TJSONValue; const pKey: string; pWant: Boolean): Boolean;
begin
  Result:= False;
  if pJ is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pJ).GetValue(pKey);
  Result:= (V is TJSONBool) and (TJSONBool(V).AsBoolean = pWant);
end;

class function TT4g.PathList(pJ: TJSONValue; const pKey: string): TArray<string>;
begin
  Result:= nil;
  if pJ is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pJ).GetValue(pKey);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if (E is TJSONString) and (E.Value <> '') then
        Result:= Result + [E.Value];
end;

class function TT4g.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4gs1\fixtures\' + pName), TEncoding.ASCII);
end;

end.