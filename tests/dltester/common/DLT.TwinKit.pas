unit DLT.TwinKit;

/// <summary>Shared helpers of the DTEST2j..2m twins (areas t2j1, t2k1, t2l1, t2m1, t2n1; folded from five per-area Common copies at INT-166): findings of a lint verb as records, rows of `sql --json` mapped onto their column names, marker lines of fixtures, small list helpers.</summary>
/// <remarks>Every engine call runs in-process through TDLEngine, one at a time; only stdout is read (the runners discard stderr with 2&gt;$null). Scratch folders come from TC4Fx (DLT.T2c4.Common).</remarks>

interface

uses
  System.SysUtils,
  DLT.Engine,
  DLT.T2c4.Common;

type
  /// <summary>Raised when a version-control child tool fails or is missing in a twin.</summary>
  ETwinKitTool = class(Exception);

  /// <summary>One finding of a lint verb run with --json.</summary>
  TTwinFind = record
    /// <summary>Rule id.</summary>
    Rule: string;
    /// <summary>File name without folder.</summary>
    FileName: string;
    /// <summary>1-based start line.</summary>
    Line: Integer;
    /// <summary>Severity text.</summary>
    Severity: string;
    /// <summary>Message text.</summary>
    Msg: string;
    /// <summary>"file:line rule" key.</summary>
    /// <returns>The key text.</returns>
    function Key: string;
  end;

  /// <summary>Rows of a `sql --json` answer; rows are positional arrays, mapped here onto columns[].name.</summary>
  TTwinRows = record
    /// <summary>Column names.</summary>
    Cols: TArray<string>;
    /// <summary>Row values as text, one array per row.</summary>
    Rows: TArray<TArray<string>>;
    /// <summary>Number of rows.</summary>
    /// <returns>The row count.</returns>
    function Count: Integer;
    /// <summary>One cell by row index and column name.</summary>
    /// <param name="pRow">0-based row.</param>
    /// <param name="pCol">Column name.</param>
    /// <returns>The cell text; empty for a missing column or a null.</returns>
    function Cell(pRow: Integer; const pCol: string): string;
    /// <summary>Number of rows whose cells equal all the given name/value pairs.</summary>
    /// <param name="pPairs">Alternating column name and wanted value.</param>
    /// <returns>The count.</returns>
    function CountWhere(const pPairs: array of string): Integer;
    /// <summary>The row numbers whose cells equal all the given name/value pairs (case-insensitive, like PowerShell -eq).</summary>
    /// <param name="pPairs">Alternating column name and wanted value.</param>
    /// <returns>The 0-based row numbers.</returns>
    function Idx(const pPairs: array of string): TArray<Integer>;
    /// <summary>Whether at least one row equals all the name/value pairs.</summary>
    /// <param name="pPairs">Alternating column name and wanted value.</param>
    /// <returns>True when a row matches.</returns>
    function Has(const pPairs: array of string): Boolean;
    /// <summary>The row numbers of one routine: the column equals the name or ends in "." + name.</summary>
    /// <param name="pCol">Column holding the routine name.</param>
    /// <param name="pName">Routine name.</param>
    /// <returns>The 0-based row numbers.</returns>
    function OfRoutine(const pCol, pName: string): TArray<Integer>;
  end;

  /// <summary>Static helpers for the t2j1, t2k1, t2l1, t2m1 and t2n1 twins.</summary>
  TTwinKit = class  // dl:ok high-response@7b01 -- REVIEWED 2026-12-03 DTEST2k: static helper class shared by the t2j1/t2k1/t2l1/t2m1 twins (one copy since INT-166)
  public
    /// <summary>Runs one engine verb in-process; the scratch folder is the working directory.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Verb and arguments.</param>
    /// <returns>The run result (stdout and stderr apart).</returns>
    class function Eng(pFx: TC4Fx; const pArgs: array of string): TDLRunResult;
    /// <summary>Runs a lint verb with --json and reads the findings from the JSON array of its stdout.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Verb and arguments (without --json).</param>
    /// <returns>The findings in output order; empty when no array was printed.</returns>
    class function Lint(pFx: TC4Fx; const pArgs: array of string): TArray<TTwinFind>;
    /// <summary>Reads the findings of an engine stdout (from its first [); the lint-all note rows library-rules-not-run and shared-unit-checks-withheld are not findings and are skipped.</summary>
    /// <param name="pText">Engine stdout.</param>
    /// <returns>The findings.</returns>
    class function FindsOf(const pText: string): TArray<TTwinFind>;
    /// <summary>Runs `sql --db pDb --json --query pQuery` and maps the positional rows onto the column names.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Index DB path.</param>
    /// <param name="pQuery">SELECT text.</param>
    /// <param name="pLimit">Value of --limit; empty leaves the default.</param>
    /// <returns>The rows; empty when the answer is not JSON.</returns>
    class function Sql(pFx: TC4Fx; const pDb, pQuery: string; const pLimit: string = ''): TTwinRows;
    /// <summary>1-based line of the first line holding "{ pMarker }".</summary>
    /// <param name="pLines">Fixture lines.</param>
    /// <param name="pMarker">Marker text between the braces.</param>
    /// <returns>The line; 0 when the marker is missing.</returns>
    class function LineOf(const pLines: TArray<string>; const pMarker: string): Integer;
    /// <summary>Findings of one rule at one line.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pLine">1-based line.</param>
    /// <returns>The matching findings.</returns>
    class function At(const pAll: TArray<TTwinFind>; const pRule: string; pLine: Integer): TArray<TTwinFind>;
    /// <summary>Findings whose rule starts with a prefix.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pPrefix">Rule prefix.</param>
    /// <returns>The matching findings.</returns>
    class function RulePrefix(const pAll: TArray<TTwinFind>; const pPrefix: string): TArray<TTwinFind>;
    /// <summary>The "file:line rule" keys of findings.</summary>
    /// <param name="pAll">The findings.</param>
    /// <returns>One key per finding, in order.</returns>
    class function Keys(const pAll: TArray<TTwinFind>): TArray<string>;
    /// <summary>Every fixture line that carries the marker "// FIRE pRule" as "file:line rule", files in name order.</summary>
    /// <param name="pDir">Folder of the fixture sources.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The wanted keys.</returns>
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
    /// <summary>Items that occur more than once (each once).</summary>
    /// <param name="pList">The list.</param>
    /// <returns>The duplicated items.</returns>
    class function Dups(const pList: TArray<string>): TArray<string>;
    /// <summary>Joins a list with a comma.</summary>
    /// <param name="pList">The list.</param>
    /// <returns>The joined text.</returns>
    class function Join(const pList: TArray<string>): string;
    /// <summary>The check ids of FireEach: pPrefix + ' ' + 1 .. pCount (the runner prints one "fires" check per FIRE line, so the twin registers one id per line).</summary>
    /// <param name="pPrefix">Id prefix, for example 'fresh fires'.</param>
    /// <param name="pCount">Number of FIRE lines of the fixture for the rule.</param>
    /// <returns>The ids, in the order the runner prints its checks.</returns>
    class function FireIds(const pPrefix: string; pCount: Integer): TArray<string>;
    /// <summary>Records one "fires" check per FIRE line (ids of FireIds): check N passes when the Nth wanted line was reported; the last check also covers every wanted line after it, so a fixture that gains a FIRE line stays checked.</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pPrefix">Id prefix, as given to FireIds.</param>
    /// <param name="pCount">Number of ids, as given to FireIds.</param>
    /// <param name="pWant">The wanted keys of the rule (file:line rule).</param>
    /// <param name="pMissed">The wanted keys the engine did not report.</param>
    class procedure FireEach(pRec: TC4Rec; const pPrefix: string; pCount: Integer; const pWant, pMissed: TArray<string>);
    /// <summary>Records the checks of one FIRE-marker comparison: the fixture has FIRE lines (check '<pId> controls'), every FIRE line fires (one check per line, id 'fires <file>:<line> <rule>', as the runners print one), and nothing else fires (check '<pId> silent'); lint-all --rule over a private index.</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pId">Check id prefix.</param>
    /// <param name="pDb">Index DB path.</param>
    /// <param name="pCfg">Config file path; empty for none.</param>
    /// <param name="pSrc">Folder of the fixture sources (markers "// FIRE rule").</param>
    /// <param name="pRule">Rule id.</param>
    class procedure CompareFire(pRec: TC4Rec; pFx: TC4Fx; const pId, pDb, pCfg, pSrc, pRule: string);
    /// <summary>Copies one repo file into a sub folder of the scratch folder.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pRepoRel">Repo-relative file path.</param>
    /// <param name="pSub">Sub folder of the scratch folder (created).</param>
    class procedure CopyOne(pFx: TC4Fx; const pRepoRel, pSub: string);
    /// <summary>Runs a version-control tool (git, hg) in a folder; a non-zero exit stops the twin (the scratch history must be exact).</summary>
    /// <param name="pDir">Working folder.</param>
    /// <param name="pTool">Tool name on PATH.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <returns>The trimmed stdout and stderr.</returns>
    /// <exception cref="ETwinKitTool">Raised when the tool is not on PATH or exits non-zero.</exception>
    class function Tool(const pDir, pTool: string; const pArgs: array of string): string;
    /// <summary>SHA-256 of a file as hex text.</summary>
    /// <param name="pPath">File path.</param>
    /// <returns>The hex hash.</returns>
    class function HashOf(const pPath: string): string;
    /// <summary>Clears the read-only attribute of every file below a folder (git object files), so the scratch folder can be dropped.</summary>
    /// <param name="pDir">Folder.</param>
    class procedure Unlock(const pDir: string);
  end;

implementation

uses
  System.JSON,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  System.Hash,
  DLT.Paths,
  DLT.Process;

const
  Latin1CodePage = 28591;

function TTwinFind.Key: string;
begin
  Result:= FileName + ':' + IntToStr(Line) + ' ' + Rule;
end;

function TTwinRows.Count: Integer;
begin
  Result:= Length(Rows);
end;

function TTwinRows.Cell(pRow: Integer; const pCol: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(Cols) do
    if SameText(Cols[I], pCol) and (pRow >= 0) and (pRow <= High(Rows)) and (I <= High(Rows[pRow])) then
      Exit(Rows[pRow][I]);
end;

function TTwinRows.Idx(const pPairs: array of string): TArray<Integer>;
begin
  Result:= nil;
  for var R: Integer:= 0 to High(Rows) do
  begin
    var Ok: Boolean:= True;
    var K: Integer:= 0;
    while K < High(pPairs) do
    begin
      if not SameText(Cell(R, pPairs[K]), pPairs[K + 1]) then
        Ok:= False;
      Inc(K, 2);
    end;
    if Ok then
      Result:= Result + [R];
  end;
end;

function TTwinRows.Has(const pPairs: array of string): Boolean;
begin
  Result:= Length(Idx(pPairs)) > 0;
end;

function TTwinRows.OfRoutine(const pCol, pName: string): TArray<Integer>;
begin
  Result:= nil;
  for var R: Integer:= 0 to High(Rows) do
    if SameText(Cell(R, pCol), pName) or Cell(R, pCol).EndsWith('.' + pName, True) then
      Result:= Result + [R];
end;

function TTwinRows.CountWhere(const pPairs: array of string): Integer;
begin
  Result:= 0;
  for var R: Integer:= 0 to High(Rows) do
  begin
    var Ok: Boolean:= True;
    var K: Integer:= 0;
    while K < High(pPairs) do
    begin
      if Cell(R, pPairs[K]) <> pPairs[K + 1] then
        Ok:= False;
      Inc(K, 2);
    end;
    if Ok then
      Inc(Result);
  end;
end;

class function TTwinKit.Eng(pFx: TC4Fx; const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, pFx.Work);
end;

class function TTwinKit.Lint(pFx: TC4Fx; const pArgs: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= nil;
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--json'];
  Result:= FindsOf(Eng(pFx, A).StdOut);
end;

class function TTwinKit.FindsOf(const pText: string): TArray<TTwinFind>;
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
        var F: TTwinFind;
        F.Rule:= C4Str(V, 'rule_id');
        if F.Rule = '' then
          F.Rule:= C4Str(V, 'rule');
        if (F.Rule = 'library-rules-not-run') or (F.Rule = 'shared-unit-checks-withheld') then  // run-level note rows of lint-all, not findings
          Continue;
        var P: string:= C4Str(V, 'file_path');
        if P = '' then
          P:= C4Str(V, 'path');
        if P = '' then
          P:= C4Str(V, 'file');
        F.FileName:= ExtractFileName(P.Replace('/', '\'));
        F.Line:= C4Int(V, 'start_line');
        F.Severity:= C4Str(V, 'severity');
        F.Msg:= C4Str(V, 'message');
        Result:= Result + [F];
      end;
  finally
    J.Free;
  end;
end;

class function TTwinKit.Sql(pFx: TC4Fx; const pDb, pQuery: string; const pLimit: string): TTwinRows;
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var Txt: string:= (if pLimit = '' then Eng(pFx, ['sql', '--db', pDb, '--json', '--query', pQuery]).StdOut else Eng(pFx, ['sql', '--db', pDb, '--json', '--query', pQuery, '--limit', pLimit]).StdOut);
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J = nil then
      Exit;
    var Cs: TJSONValue:= J.GetValue<TJSONValue>('columns', nil);
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [C4Str(C, 'name')];
    var Rs: TJSONValue:= J.GetValue<TJSONValue>('rows', nil);
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if R is TJSONArray then
          for var V: TJSONValue in TJSONArray(R) do
            Row:= Row + [(if (V is TJSONNull) then '' else V.Value)];
        Result.Rows:= Result.Rows + [Row];
      end;
  finally
    J.Free;
  end;
end;

class function TTwinKit.LineOf(const pLines: TArray<string>; const pMarker: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains('{ ' + pMarker + ' }') then
      Exit(I + 1);
end;

class function TTwinKit.At(const pAll: TArray<TTwinFind>; const pRule: string; pLine: Integer): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and (F.Line = pLine) then
      Result:= Result + [F];
end;

class function TTwinKit.RulePrefix(const pAll: TArray<TTwinFind>; const pPrefix: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule.StartsWith(pPrefix) then
      Result:= Result + [F];
end;

class function TTwinKit.Keys(const pAll: TArray<TTwinFind>): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    Result:= Result + [F.Key];
end;

class function TTwinKit.Wanted(const pDir, pRule: string): TArray<string>;  // dl:ok duplicate-code@5ccc -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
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

class function TTwinKit.Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

class function TTwinKit.Minus(const pA, pB: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in pA do
    if not Has(pB, S) then
      Result:= Result + [S];
end;

class function TTwinKit.Dups(const pList: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var N: Integer:= 0 to High(pList) do
    for var M: Integer:= 0 to N - 1 do
      if SameText(pList[N], pList[M]) and not Has(Result, pList[N]) then
        Result:= Result + [pList[N]];
end;

class function TTwinKit.Join(const pList: TArray<string>): string;
begin
  Result:= string.Join(', ', pList);
end;

class function TTwinKit.FireIds(const pPrefix: string; pCount: Integer): TArray<string>;
begin
  SetLength(Result, pCount);
  for var N: Integer:= 1 to pCount do
    Result[N - 1]:= pPrefix + ' ' + IntToStr(N);
end;

class procedure TTwinKit.FireEach(pRec: TC4Rec; const pPrefix: string; pCount: Integer; const pWant, pMissed: TArray<string>);
begin
  for var N: Integer:= 1 to pCount do
  begin
    var Ok: Boolean:= Length(pWant) >= N;
    var Last: Integer:= N;
    if N = pCount then
      Last:= Length(pWant);
    for var K: Integer:= N to Last do
      Ok:= Ok and not Has(pMissed, pWant[K - 1]);
    pRec.Add(pPrefix + ' ' + IntToStr(N), Ok, 'not reported: ' + Join(pMissed));
  end;
end;

class procedure TTwinKit.CompareFire(pRec: TC4Rec; pFx: TC4Fx; const pId, pDb, pCfg, pSrc, pRule: string);
begin
  var Want: TArray<string>:= Wanted(pSrc, pRule);
  var Args: TArray<string>:= ['lint-all', '--db', pDb];
  if pCfg <> '' then
    Args:= Args + ['--config', pCfg];
  var Got: TArray<string>:= Keys(Lint(pFx, Args + ['--rule', pRule]));
  pRec.Add(pId + ' controls', Length(Want) > 0, 'the fixture has no FIRE lines for ' + pRule);
  for var W: string in Want do
    pRec.Add('fires ' + W, Has(Got, W), 'not reported: ' + W + ' got: ' + Join(Got));
  var Extra: TArray<string>:= Minus(Got, Want);
  pRec.Add(pId + ' silent', Length(Extra) = 0, 'false findings: ' + Join(Extra));
end;

class procedure TTwinKit.CopyOne(pFx: TC4Fx; const pRepoRel, pSub: string);
begin
  TDirectory.CreateDirectory(pFx.P(pSub));
  TFile.Copy(TDLPaths.Repo(pRepoRel), TPath.Combine(pFx.P(pSub), ExtractFileName(pRepoRel)), True);
end;

class function TTwinKit.Tool(const pDir, pTool: string; const pArgs: array of string): string;
begin
  var Exe: string:= FileSearch(pTool + '.exe', GetEnvironmentVariable('PATH'));
  if Exe = '' then
    raise ETwinKitTool.Create(pTool + ' is not on PATH (a missing tool is a failure, not a skip)');
  var R: TDLProcResult:= TDLProcess.Run(Exe, pArgs, pDir);
  if R.ExitCode <> 0 then
    raise ETwinKitTool.Create(pTool + ' ' + string.Join(' ', pArgs) + ' failed in ' + pDir + ': ' + R.Both);
  Result:= R.Both.Trim;
end;

class function TTwinKit.HashOf(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath);
end;

class procedure TTwinKit.Unlock(const pDir: string);
begin
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    TFile.SetAttributes(F, []);
end;

end.
