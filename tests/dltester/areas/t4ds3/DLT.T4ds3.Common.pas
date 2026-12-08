unit DLT.T4ds3.Common;

/// <summary>Shared helpers of the t4ds3 twins (DTEST4D slice 3, 1.69): the lint false-positive runners (one source file, one rule, a few "is this line reported" checks) and the lint-note / rule-cache / store-parity runners. Every engine call is a spawned engine.</summary>
/// <remarks>Builds on DLT.T3s1.Common (TT3: spawned engine, hermetic copy) and DLT.T2c4.Common (TC4Fx scratch folder, TC4Rec recorder). Fixtures are the runners' here-strings as .txt files under areas\t4ds3\fixtures. No dcc, no real DB.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers shared by the t4ds3 twins.</summary>
  TT43 = class
  public
    /// <summary>Reads a fixture of this area (tests\dltester\areas\t4ds3\fixtures\&lt;pSub&gt;) as ASCII text.</summary>
    /// <param name="pSub">Path below fixtures.</param>
    /// <returns>The text.</returns>
    class function Fix(const pSub: string): string;
    /// <summary>Writes a fixture into the scratch folder, lints it with one rule and returns stdout only (the runners' `2&gt;$null`).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFixture">Fixture path below fixtures.</param>
    /// <param name="pUnit">File name of the unit in the scratch folder.</param>
    /// <param name="pExtra">Extra lint arguments (e.g. --rule X).</param>
    /// <returns>The engine stdout.</returns>
    class function LintStdout(pFx: TC4Fx; const pFixture, pUnit: string; const pExtra: array of string): string;
    /// <summary>Whether a text holds a finding of one unit at a line (the runners' `unit.pas:line:`).</summary>
    /// <param name="pOut">The engine output.</param>
    /// <param name="pUnit">File name.</param>
    /// <param name="pLine">The line.</param>
    /// <returns>True when `pUnit:pLine:` occurs.</returns>
    class function Hit(const pOut, pUnit: string; pLine: Integer): Boolean;
    /// <summary>How many findings of one unit fall on the given lines (regex alternation of the lines).</summary>
    /// <param name="pOut">The engine output.</param>
    /// <param name="pUnit">File name.</param>
    /// <param name="pLinesRx">Regex for the line numbers, e.g. 1[1-6].</param>
    /// <returns>The count.</returns>
    class function HitCount(const pOut, pUnit, pLinesRx: string): Integer;
    /// <summary>The "rules" array of an engine JSON answer (rules --json, --rule help --json): the ids of its objects or its plain strings.</summary>
    /// <param name="pText">The engine stdout.</param>
    /// <param name="pObjects">True when the entries are objects with an id member.</param>
    /// <returns>The ids; nil when the answer holds none.</returns>
    class function RulesList(const pText: string; pObjects: Boolean): TArray<string>;
    /// <summary>Case-insensitive regex match (PowerShell -match).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The .NET regex.</param>
    /// <returns>True when the pattern matches anywhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Spawns the engine with one environment variable set for this call only (the runners set $env: around a call).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pEnv">Variable name.</param>
    /// <param name="pValue">Variable value.</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    class function GoEnv(pFx: TC4Fx; const pEnv, pValue: string; const pArgs: array of string): TDLProcResult;
    /// <summary>Spawns the engine with several environment variables set for this call only (a value after = that is empty clears the variable); the previous values are restored.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pEnv">Variables as name=value pairs.</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    class function GoEnvs(pFx: TC4Fx; const pEnv: array of string; const pArgs: array of string): TDLProcResult;
    /// <summary>Runs the engine through cmd with ONE OS handle for both streams (`> log 2>&1`) or with stderr discarded (`> log 2>nul`), as the runners' RunMerged / RunStdout do.</summary>
    /// <param name="pFx">The scratch folder (the cwd).</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pMerge">True for 2>&amp;1 on the same handle, False for 2>nul.</param>
    /// <returns>The captured text.</returns>
    class function ViaCmd(pFx: TC4Fx; const pArgs: array of string; pMerge: Boolean): string;
    /// <summary>Opens a scratch folder, writes one fixture into it, lints it with the given extra arguments and frees the folder.</summary>
    /// <param name="pName">Scratch folder name.</param>
    /// <param name="pFixture">Fixture path below fixtures.</param>
    /// <param name="pUnit">File name the fixture is written as.</param>
    /// <param name="pExtra">Extra lint arguments.</param>
    /// <returns>The lint stdout.</returns>
    class function LintOnce(const pName, pFixture, pUnit: string; const pExtra: array of string): string;
    /// <summary>Indexes a folder into a scratch DB and records the "fixture indexed with no errors" sanity check.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDir">The folder to index.</param>
    /// <param name="pDb">The scratch DB path.</param>
    /// <param name="pRec">The recorder that receives the check.</param>
    class procedure IndexSane(pFx: TC4Fx; const pDir, pDb: string; pRec: TC4Rec);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common;

class function TT43.Fix(const pSub: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4ds3\fixtures\' + pSub), TEncoding.ASCII);
end;

class function TT43.LintStdout(pFx: TC4Fx; const pFixture, pUnit: string; const pExtra: array of string): string;
begin
  pFx.Put(pUnit, Fix(pFixture));
  var A: TArray<string>:= ['lint', pFx.P(pUnit)];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TT3.Go(pFx, A).StdOut;
end;

class function TT43.Hit(const pOut, pUnit: string; pLine: Integer): Boolean;
begin
  Result:= TRegEx.IsMatch(pOut, TRegEx.Escape(pUnit) + ':' + IntToStr(pLine) + ':', [roIgnoreCase]);
end;

class function TT43.HitCount(const pOut, pUnit, pLinesRx: string): Integer;
begin
  Result:= TRegEx.Matches(pOut, TRegEx.Escape(pUnit) + ':(' + pLinesRx + '):', [roIgnoreCase]).Count;
end;

class function TT43.RulesList(const pText: string; pObjects: Boolean): TArray<string>;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rules'));
    if Rs is TJSONArray then
      for var V: TJSONValue in TJSONArray(Rs) do
        Result:= Result + [(if pObjects then C4Str(V, 'id') else V.Value)];
  finally
    J.Free;
  end;
end;

class function TT43.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT43.GoEnv(pFx: TC4Fx; const pEnv, pValue: string; const pArgs: array of string): TDLProcResult;
begin
  Result:= GoEnvs(pFx, [pEnv + '=' + pValue], pArgs);
end;

class function TT43.GoEnvs(pFx: TC4Fx; const pEnv: array of string; const pArgs: array of string): TDLProcResult;
begin
  var Old: TArray<string>:= nil;
  for var E: string in pEnv do
  begin
    var Nm: string:= E.Substring(0, E.IndexOf('='));
    var Buf: array[0..32767] of Char;
    var N: Cardinal:= GetEnvironmentVariable(PChar(Nm), @Buf[0], Length(Buf));
    Old:= Old + [(if N > 0 then '1' + string(PChar(@Buf[0])) else '0')];
    var V: string:= E.Substring(E.IndexOf('=') + 1);
    SetEnvironmentVariable(PChar(Nm), (if V = '' then nil else PChar(V)));
  end;
  try
    Result:= TT3.Go(pFx, pArgs);
  finally
    for var I: Integer:= 0 to High(pEnv) do
    begin
      var Nm: string:= pEnv[I].Substring(0, pEnv[I].IndexOf('='));
      SetEnvironmentVariable(PChar(Nm), (if Old[I][1] = '1' then PChar(Old[I].Substring(1)) else nil));
    end;
  end;
end;

var
  GCmdSeq: Integer;

class function TT43.ViaCmd(pFx: TC4Fx; const pArgs: array of string; pMerge: Boolean): string;
begin
  Inc(GCmdSeq);
  var Line: string:= '"' + TT3.Exe + '"';
  for var A: string in pArgs do
    Line:= Line + ' "' + A + '"';
  var Log: string:= pFx.P('cmd-' + IntToStr(GCmdSeq) + '.log');
  var Bat: string:= pFx.P('cmd-' + IntToStr(GCmdSeq) + '.bat');
  pFx.Put(ExtractFileName(Bat), '@echo off' + #13#10 + Line + ' > "' + Log + '" ' + (if pMerge then '2>&1' else '2>nul') + #13#10);
  TDLProcess.Run('cmd.exe', ['/c', Bat], pFx.Work);
  Result:= (if TFile.Exists(Log) then TFile.ReadAllText(Log) else '');
end;

class function TT43.LintOnce(const pName, pFixture, pUnit: string; const pExtra: array of string): string;
begin
  var Fx: TC4Fx:= TC4Fx.Create(pName);
  try
    Result:= LintStdout(Fx, pFixture, pUnit, pExtra);
  finally
    Fx.Free;
  end;
end;

class procedure TT43.IndexSane(pFx: TC4Fx; const pDir, pDb: string; pRec: TC4Rec);
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['index', pDir, '--db', pDb]);
  pRec.Add('SANITY: fixture indexed with no errors', (R.ExitCode = 0) and not Rx(R.Both, '\b[1-9]\d* errors\b'), R.Both);
end;

end.
