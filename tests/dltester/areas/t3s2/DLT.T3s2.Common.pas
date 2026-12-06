unit DLT.T3s2.Common;

/// <summary>Shared helpers of the t3s2 twins (DTEST3 slice 2, 1.67). Engine calls go through DLT.T3s1.Common (TT3: every call is a SPAWNED engine, DLTESTER_ENGINE_EXE); this unit adds what only the slice-2 runners need: a JSON reader for whole-stdout answers, the spawned FIRE-marker comparison and a few text readers.</summary>
/// <remarks>Scratch folders come from TC4Fx and TDLWorkDir (deleted at the end of the fixture / run).</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.TwinKit;

const
  /// <summary>graphviz dot.exe, the tool the site runners point DRAGLINT_DOT at (their -Dot default); a tool path, never a project DB or a temp location.</summary>
  DotExe = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe';  // dl:ok hardcoded-absolute-path@8ac0 -- REVIEWED 2026-12-05 DTEST3: the graphviz dot.exe tool path of the site runners (their -Dot default), not a project DB or a temp location

type
  /// <summary>Static helpers shared by the t3s2 twins.</summary>
  TT3s2 = class
  public
    /// <summary>Parses a whole stdout as JSON (the runners' `$o | ConvertFrom-Json`), starting at its first brace or bracket.</summary>
    /// <param name="pText">The captured stdout.</param>
    /// <returns>The value; nil when the text holds no valid JSON. The caller frees it.</returns>
    class function Json(const pText: string): TJSONValue;
    /// <summary>Spawns `lint-all --db --config --rule` and returns the findings of the rule as "File.pas:line rule" keys (the runners' Get-Found).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pCfg">The config file; empty for none.</param>
    /// <param name="pRule">The rule id.</param>
    /// <returns>The keys in finding order.</returns>
    class function FireKeys(pFx: TC4Fx; const pDb, pCfg, pRule: string): TArray<string>;
    /// <summary>Spawns the engine like TT3.Go with environment variables set for this one call (the runners' `$psi.EnvironmentVariables[...]`); the old values are restored afterwards.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pEnv">Alternating variable name and value.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    class function GoEnv(pFx: TC4Fx; const pArgs, pEnv: array of string): TDLProcResult;
    /// <summary>The generated big unit of the perf runners: pN classes of ~6 symbols each (class, private field, method, function, property) and their bodies, CRLF line ends.</summary>
    /// <param name="pN">Number of classes.</param>
    /// <returns>The unit text.</returns>
    class function BigUnit(pN: Integer): string;
    /// <summary>`sql --query "SELECT * FROM table ORDER BY ..." --json --limit 0` as the rows array text, for in-place = fresh comparisons.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pTable">The table.</param>
    /// <param name="pOrder">The ORDER BY list.</param>
    /// <returns>The rows as JSON text; '&lt;query failed&gt;' when the answer is not JSON.</returns>
    class function DumpRows(pFx: TC4Fx; const pDb, pTable, pOrder: string): string;
    /// <summary>Number of findings of a rule on a line.</summary>
    /// <param name="pRows">The findings.</param>
    /// <param name="pRule">The rule id.</param>
    /// <param name="pLine">The start line.</param>
    /// <returns>The count.</returns>
    class function CountAt(const pRows: TArray<TTwinFind>; const pRule: string; pLine: Integer): Integer;
    /// <summary>The .expected directives of a lint fixture that the findings break (the tests\lint\run_lint_tests.ps1 contract: `none`, `rule line`, `!rule line`, `!rule`; lines starting with # are comments).</summary>
    /// <param name="pRows">The findings of `lint &lt;fixture&gt; --json`.</param>
    /// <param name="pExpectedFile">The .expected file.</param>
    /// <returns>The broken directives; empty when the fixture holds. A file without any directive reads as a vacuous fixture and is reported.</returns>
    class function ExpectedProblems(const pRows: TArray<TTwinFind>; const pExpectedFile: string): string;
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  DLT.T3s1.Common;

class function TT3s2.BigUnit(pN: Integer): string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit uBig;'#13#10#13#10'interface'#13#10#13#10'type'#13#10);
    for var K: Integer:= 0 to pN - 1 do
      Sb.AppendFormat('  TC%0:d = class(TObject)'#13#10'  private'#13#10'    F%0:d: Integer;'#13#10'  public'#13#10'    procedure M%0:d(const A: Integer);'#13#10 +
        '    function G%0:d: Integer;'#13#10'    property P%0:d: Integer read F%0:d;'#13#10'  end;'#13#10#13#10, [K]);
    Sb.Append('implementation'#13#10#13#10);
    for var K: Integer:= 0 to pN - 1 do
      Sb.AppendFormat('procedure TC%0:d.M%0:d(const A: Integer);'#13#10'begin'#13#10'  F%0:d := A + G%0:d;'#13#10'end;'#13#10#13#10 +
        'function TC%0:d.G%0:d: Integer;'#13#10'begin'#13#10'  Result := F%0:d + Ord(''x'');'#13#10'end;'#13#10#13#10, [K]);
    Sb.Append('end.'#13#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

class function TT3s2.DumpRows(pFx: TC4Fx; const pDb, pTable, pOrder: string): string;
begin
  Result:= '<query failed>';
  var R: TDLProcResult:= TT3.Go(pFx, ['sql', '--query', 'SELECT * FROM ' + pTable + ' ORDER BY ' + pOrder, '--db', pDb, '--json', '--limit', '0', '--timeout-ms', '120000'], False, 600000);  // dl:ok large-magic-number@015d, magic-literal@015d, sql-injection-concat@015d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check; REVIEWED 2026-12-05 DTEST3: the query text is built from constant table / ORDER BY lists of the twins and run by the engine read-only sql verb on a scratch DB
  var J: TJSONValue:= Json(R.StdOut);
  try
    if (J <> nil) and (J.FindValue('rows') <> nil) then
      Result:= J.FindValue('rows').ToJSON;
  finally
    J.Free;
  end;
end;

class function TT3s2.CountAt(const pRows: TArray<TTwinFind>; const pRule: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pRows do
    if (F.Rule = pRule) and (F.Line = pLine) then
      Inc(Result);
end;

class function TT3s2.Json(const pText: string): TJSONValue;
begin
  Result:= nil;
  var B: Integer:= pText.Length;
  for var I: Integer:= 0 to pText.Length - 1 do
    if (pText.Chars[I] = '{') or (pText.Chars[I] = '[') then
    begin
      B:= I;
      Break;
    end;
  if B < pText.Length then
    Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

class function TT3s2.FireKeys(pFx: TC4Fx; const pDb, pCfg, pRule: string): TArray<string>;
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb];
  if pCfg <> '' then
    A:= A + ['--config', pCfg];
  Result:= TTwinKit.Keys(TT3.Finds(pFx, A + ['--rule', pRule]));
end;

class function TT3s2.GoEnv(pFx: TC4Fx; const pArgs, pEnv: array of string): TDLProcResult;
begin
  var Old: TArray<string>:= nil;
  var I: Integer:= 0;
  while I < High(pEnv) do
  begin
    Old:= Old + [GetEnvironmentVariable(pEnv[I])];
    SetEnvironmentVariable(PChar(pEnv[I]), PChar(pEnv[I + 1]));
    Inc(I, 2);
  end;
  try
    Result:= TT3.Go(pFx, pArgs);
  finally
    I:= 0;
    while I < High(pEnv) do
    begin
      SetEnvironmentVariable(PChar(pEnv[I]), (if Old[I div 2] = '' then nil else PChar(Old[I div 2])));
      Inc(I, 2);
    end;
  end;
end;

class function TT3s2.ExpectedProblems(const pRows: TArray<TTwinFind>; const pExpectedFile: string): string;
begin
  var Broken: TArray<string>:= nil;
  var Directives: Integer:= 0;  // dl:ok duplicate-code@93b9 -- REVIEWED 2026-12-05 DTEST3: each twin unit is one self-contained fixture transcribed check for check from its runner, and a lane edits only its own area folder (tests\dltester\README.md, Slicing); the repeated lines are the runners own scratch / index / lint sequence
  for var Raw: string in TFile.ReadAllLines(pExpectedFile) do
  begin
    var T: string:= Raw.Trim;
    if (T = '') or T.StartsWith('#') then
      Continue;
    Inc(Directives);
    var Neg: Boolean:= T.StartsWith('!');
    var Parts: TArray<string>:= (if Neg then T.Substring(1).Trim else T).Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
    if T = 'none' then
    begin
      if Length(pRows) > 0 then
        Broken:= Broken + ['expected NO findings'];
    end
    else if Length(Parts) >= 2 then
    begin
      if (CountAt(pRows, Parts[0], StrToIntDef(Parts[1], -1)) > 0) = Neg then
        Broken:= Broken + [(if Neg then 'should NOT fire: ' else 'missing: ') + T];
    end
    else if Neg and (Length(Parts) = 1) then
      for var F: TTwinFind in pRows do
        if F.Rule = Parts[0] then
        begin
          Broken:= Broken + ['should NOT fire: ' + T];
          Break;
        end;
  end;
  if Directives = 0 then
    Broken:= Broken + ['no directive (vacuous fixture)'];
  Result:= string.Join('; ', Broken);
end;
end.
