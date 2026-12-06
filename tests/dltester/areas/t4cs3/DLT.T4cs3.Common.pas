unit DLT.T4cs3.Common;

/// <summary>Shared helpers of the t4cs3 twins (DTEST4C slice 3, 1.69): the index / marker / lint-fixture runners all write a tiny fixture, spawn the hermetic lane engine and regex its text; this unit holds that engine call, the case-insensitive match the runners get from -match, the fixture reader and the finding-line extraction.</summary>
/// <remarks>Scratch folders come from TC4Fx (run root, hygiene rule); nothing here runs dcc or msbuild and no call touches a real or library database.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common;

const
  /// <summary>Hard limit of a merged-capture engine call: 10 minutes.</summary>
  MERGED_TIMEOUT_MS = 600000;

type
  /// <summary>Static helpers shared by the t4cs3 twins.</summary>
  TT4cs3 = class
  public
    /// <summary>PowerShell -match: a case-insensitive regex search.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern (inline (?m) / (?s) allowed).</param>
    /// <returns>True when the pattern is found.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Runs the hermetic lane engine (a copy without drag-lint.json) with the scratch folder as cwd.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code and captured output; Both is the shape of a 2&gt;&amp;1 capture.</returns>
    class function Eng(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
    /// <summary>Runs the hermetic engine through cmd.exe with "> log 2>&1", so stdout and stderr interleave in real time (the capture the runners use when line ORDER between the two streams matters).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Engine arguments (an argument with a space is quoted).</param>
    /// <param name="pExit">Receives the exit code.</param>
    /// <returns>The merged output text.</returns>
    class function EngMerged(pFx: TC4Fx; const pArgs: array of string; out pExit: Integer): string;
    /// <summary>Runs a given engine exe (a private copy) with the scratch folder as cwd.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pExe">Full path of the engine exe.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code and captured output.</returns>
    class function EngAt(pFx: TC4Fx; const pExe: string; const pArgs: array of string): TDLProcResult;
    /// <summary>Full path of the lane engine exe (DLTESTER_ENGINE_EXE).</summary>
    /// <returns>The path.</returns>
    class function EngineExePath: string;
    /// <summary>Reads a fixture text of this area (tests\dltester\areas\t4cs3\fixtures).</summary>
    /// <param name="pName">File name inside the fixtures folder.</param>
    /// <returns>The text.</returns>
    class function Fixture(const pName: string): string;
    /// <summary>A minimal unit with one empty procedure, the fixture of the index runners.</summary>
    /// <param name="pUnit">Unit name; the procedure is P + the name.</param>
    /// <returns>The source text (CRLF).</returns>
    class function TinyUnit(const pUnit: string): string;
    /// <summary>Line numbers of the findings of one rule in `lint` / `lint-all` text output (file:line:col [sev] rule).</summary>
    /// <param name="pText">The engine output.</param>
    /// <param name="pRule">Rule id (regex-safe).</param>
    /// <returns>The line numbers in output order.</returns>
    class function RuleLines(const pText, pRule: string): TArray<Integer>;
    /// <summary>Per routine, the finding rows of one rule that fall inside it: a routine owns the rows from its implementation header (the LAST line holding "procedure Name(const F: string);") up to the next routine in list order.</summary>
    /// <param name="pSrcFile">The linted fixture file.</param>
    /// <param name="pLintOut">Output of the lint call.</param>
    /// <param name="pNames">Routine names in file order.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>One comma list per routine; nil when the anchors collapse onto each other.</returns>
    class function RowsByRoutine(const pSrcFile, pLintOut: string; const pNames: array of string; const pRule: string): TArray<string>;
    /// <summary>True when the list holds the value.</summary>
    /// <param name="pList">Line numbers.</param>
    /// <param name="pLine">Wanted line.</param>
    /// <returns>True when present.</returns>
    class function Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
    /// <summary>Joins line numbers with commas.</summary>
    /// <param name="pList">Line numbers.</param>
    /// <returns>The joined text; '(none)' when empty.</returns>
    class function Show(const pList: TArray<Integer>): string;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.Classes,
  DLT.Paths,
  DLT.T3s1.Common;

class function TT4cs3.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4cs3.Eng(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TT3.Go(pFx, pArgs, True);
end;

class function TT4cs3.EngMerged(pFx: TC4Fx; const pArgs: array of string; out pExit: Integer): string;
begin
  var Stamp: string:= IntToStr(TThread.GetTickCount64);
  var Log: string:= pFx.P('merged-' + Stamp + '.log');
  var Cmd: string:= pFx.P('merged-' + Stamp + '.cmd');
  var Line: string:= '@"' + TT3.HermeticExe + '"';
  for var A: string in pArgs do
    Line:= Line + ' ' + (if A.Contains(' ') then '"' + A + '"' else A);
  TFile.WriteAllText(Cmd, Line + ' > "' + Log + '" 2>&1' + #13#10, TEncoding.ASCII);
  pExit:= TDLProcess.Run('cmd.exe', ['/c', Cmd], pFx.Work, MERGED_TIMEOUT_MS).ExitCode;
  Result:= (if TFile.Exists(Log) then TFile.ReadAllText(Log) else '');
end;

class function TT4cs3.EngAt(pFx: TC4Fx; const pExe: string; const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(pExe, pArgs, pFx.Work);
end;

class function TT4cs3.EngineExePath: string;
begin
  Result:= TT3.Exe;
end;

class function TT4cs3.Fixture(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4cs3\fixtures\' + pName));
end;

class function TT4cs3.TinyUnit(const pUnit: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#13#10#13#10'interface'#13#10#13#10'procedure P' + pUnit + ';'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure P' + pUnit + ';'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

class function TT4cs3.RuleLines(const pText, pRule: string): TArray<Integer>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pText, ':(\d+):\d+\s+\[\w+\]\s+' + pRule + '\b') do
    Result:= Result + [StrToInt(M.Groups[1].Value)];
end;

class function TT4cs3.RowsByRoutine(const pSrcFile, pLintOut: string; const pNames: array of string; const pRule: string): TArray<string>;
begin
  Result:= nil;
  var Src: TArray<string>:= TFile.ReadAllLines(pSrcFile);
  var Starts: TArray<Integer>;
  SetLength(Starts, Length(pNames));
  for var N: Integer:= 0 to High(pNames) do
  begin
    Starts[N]:= 0;
    for var L: Integer:= 0 to High(Src) do
      if Src[L].ToLower.Contains(('procedure ' + pNames[N] + '(const F: string);').ToLower) then
        Starts[N]:= L + 1;
    if Starts[N] = 0 then
      Exit;
    for var K: Integer:= 0 to N - 1 do
      if Starts[K] = Starts[N] then
        Exit;
  end;
  SetLength(Result, Length(pNames));
  for var Row: Integer in RuleLines(pLintOut, pRule) do
  begin
    var Best: Integer:= -1;
    for var N: Integer:= 0 to High(pNames) do
      if Row >= Starts[N] then
        Best:= N;
    if Best >= 0 then
      Result[Best]:= Result[Best] + (if Result[Best] = '' then '' else ',') + IntToStr(Row);
  end;
end;

class function TT4cs3.Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var N: Integer in pList do
    if N = pLine then
      Exit(True);
end;

class function TT4cs3.Show(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var N: Integer in pList do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
  if Result = '' then
    Result:= '(none)';
end;

end.
