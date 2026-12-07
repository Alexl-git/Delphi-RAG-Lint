unit DLT.T4as1.Common;

/// <summary>Shared helpers of the t4as1 twins (DTEST4A slice 1, 1.68): every engine call of these twins is a SPAWNED engine (TDLProcess, DLTESTER_ENGINE_EXE), because the runners they replace call the exe as a process and their assertions depend on fresh-process state (lint findings, rule loading, DRAGLINT_* environment, index stats).</summary>
/// <remarks>Two engines: Exe is the engine exactly as the runner gets it with -Exe (the machine manifest beside it applies); HermeticExe is a copy of that engine WITHOUT its drag-lint.json, the equivalent of the runners' Get-HermeticEngine. Scratch folders come from TC4Fx and TDLWorkDir (deleted at the end of the fixture / run).</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Static helpers shared by the t4as1 twins.</summary>
  TT4 = class
  public
    /// <summary>The engine exe the runner would get as -Exe.</summary>
    /// <returns>The full path.</returns>
    /// <exception cref="EFileNotFoundException">No engine found (DLTESTER_ENGINE_EXE unset and no tree build): the test fails, it never passes vacuously.</exception>
    class function Exe: string;
    /// <summary>An engine copy without drag-lint.json (the runners' Get-HermeticEngine), made once per process under the run root.</summary>
    /// <returns>The full path of the copy's drag-lint.exe.</returns>
    /// <exception cref="EFileNotFoundException">No engine found.</exception>
    class function HermeticExe: string;
    /// <summary>Spawns the engine in the scratch folder of a fixture (or its Cwd) and waits.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pHermetic">True to use HermeticExe.</param>
    /// <param name="pTimeoutMs">Hard limit; the whole job is killed at expiry.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    class function Go(pFx: TC4Fx; const pArgs: array of string; pHermetic: Boolean = False; pTimeoutMs: Cardinal = 180000): TDLProcResult;  // dl:ok default-parameter@8272, large-magic-number@8272 -- REVIEWED 2026-12-06 DTEST4A: shared test helper with defaulted flags, called only from test code in this slice; no overload split is worth it; REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    /// <summary>Spawns the engine with DRAGLINT_PROFILE=1 (set for this call only) and merges stdout and stderr as the runners' 2&gt;&amp;1 does.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <returns>stdout followed by stderr.</returns>
    class function Profiled(pFx: TC4Fx; const pArgs: array of string): string;
    /// <summary>Spawns `lint &lt;args&gt; --json` and parses stdout (stderr is discarded, as the runners' 2&gt;$null does).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The lint / lint-all arguments without --json.</param>
    /// <param name="pHermetic">True to use HermeticExe.</param>
    /// <returns>The findings.</returns>
    class function Finds(pFx: TC4Fx; const pArgs: array of string; pHermetic: Boolean = False): TArray<TTwinFind>;  // dl:ok default-parameter@708d -- REVIEWED 2026-12-06 DTEST4A: shared test helper with defaulted flags, called only from test code in this slice; no overload split is worth it
    /// <summary>Start lines of the findings of one rule.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pRule">The rule id.</param>
    /// <returns>The lines in finding order.</returns>
    class function LinesOf(const pAll: TArray<TTwinFind>; const pRule: string): TArray<Integer>;
    /// <summary>Whether a line number is in a list.</summary>
    /// <param name="pLines">The list.</param>
    /// <param name="pLine">The line.</param>
    /// <returns>True when present.</returns>
    class function Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
    /// <summary>The lines as 'a,b,c' (the runners' "lines=" detail).</summary>
    /// <param name="pLines">The list.</param>
    /// <returns>The joined text.</returns>
    class function Show(const pLines: TArray<Integer>): string;
    /// <summary>Spawns `sql --db --query --json` and maps the positional rows onto the column names (JSON null becomes an empty cell).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The rows; empty when the output is not JSON.</returns>
    class function Sql(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
    /// <summary>Reads a fixture of this area (tests\dltester\areas\t4as1\fixtures) as ASCII text.</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text.</returns>
    class function Fix(const pName: string): string;
    /// <summary>Writes a fixture of this area into a scratch folder under a name.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFixName">Fixture file name.</param>
    /// <param name="pTarget">Relative target name in the scratch folder.</param>
    class procedure PutFix(pFx: TC4Fx; const pFixName, pTarget: string);
    /// <summary>1-based line of the first line of a fixture text holding a needle.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pNeedle">The needle.</param>
    /// <returns>The line; raises when absent (the runners' "needle not found").</returns>
    class function LineOfText(const pText, pNeedle: string): Integer;
    /// <summary>Joins source lines with CRLF and a closing CRLF (the runners' Write-Ascii of a here-string).</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The text.</returns>
    class function Ln(const pLines: array of string): string;
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.WorkDir;

var
  GHermetic: string;

class function TT4.Exe: string;
begin
  Result:= TDLPaths.EngineExe;
  if Result = '' then
    raise EFileNotFoundException.Create('no engine exe: set DLTESTER_ENGINE_EXE');
end;

class function TT4.HermeticExe: string;  // dl:ok duplicate-code@e727 -- REVIEWED 2026-12-06 DTEST4A: this area Common deliberately mirrors areas\t3s1 Common (same spawned-engine helpers, own fixtures path); the twin is in another area, so no shared unit across areas
begin
  if (GHermetic <> '') and TFile.Exists(GHermetic) then
    Exit(GHermetic);
  var Src: string:= Exe;
  var Dir: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(Src));
  var Dest: string:= TDLWorkDir.New('t3hermetic');
  for var F: string in TDirectory.GetFiles(Dir) do
  begin
    var N: string:= ExtractFileName(F);
    if SameText(N, 'drag-lint.exe') or SameText(ExtractFileExt(N), '.dll') or SameText(ExtractFileExt(N), '.castlib') then
      TFile.Copy(F, TPath.Combine(Dest, N), True);
  end;
  var RulesSrc: string:= TPath.Combine(Dir, 'rules');
  if TDirectory.Exists(RulesSrc) then
    for var F: string in TDirectory.GetFiles(RulesSrc, '*', TSearchOption.soAllDirectories) do
    begin
      var Rel: string:= F.Substring(RulesSrc.Length + 1);
      var Dst: string:= TPath.Combine(TPath.Combine(Dest, 'rules'), Rel);
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  GHermetic:= TPath.Combine(Dest, 'drag-lint.exe');
  Result:= GHermetic;
end;

class function TT4.Go(pFx: TC4Fx; const pArgs: array of string; pHermetic: Boolean; pTimeoutMs: Cardinal): TDLProcResult;
begin
  var Cwd: string:= (if pFx.Cwd = '' then pFx.Work else pFx.Cwd);
  Result:= TDLProcess.Run((if pHermetic then HermeticExe else Exe), pArgs, Cwd, pTimeoutMs);
end;

class function TT4.Profiled(pFx: TC4Fx; const pArgs: array of string): string;
begin
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    Result:= Go(pFx, pArgs).Both;
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
end;

class function TT4.Finds(pFx: TC4Fx; const pArgs: array of string; pHermetic: Boolean): TArray<TTwinFind>;
begin
  var A: TArray<string>:= nil;
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--json'];
  Result:= TTwinKit.FindsOf(Go(pFx, A, pHermetic).StdOut);
end;

class function TT4.LinesOf(const pAll: TArray<TTwinFind>; const pRule: string): TArray<Integer>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F.Line];
end;

class function TT4.Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

class function TT4.Show(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

class function TT4.Sql(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;  // dl:ok duplicate-code@d8e3 -- REVIEWED 2026-12-06 DTEST4A: this area Common deliberately mirrors areas\t3s1 Common (same spawned-engine helpers, own fixtures path); the twin is in another area, so no shared unit across areas
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var Txt: string:= Go(pFx, ['sql', '--db', pDb, '--query', pQuery, '--json']).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J = nil then
      Exit;
    var Cs: TJSONValue:= J.FindValue('columns');
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [C4Str(C, 'name')];
    var Rs: TJSONValue:= J.FindValue('rows');
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if R is TJSONArray then
          for var V: TJSONValue in TJSONArray(R) do
            Row:= Row + [(if V is TJSONNull then '' else V.Value)];
        Result.Rows:= Result.Rows + [Row];
      end;
  finally
    J.Free;
  end;
end;

class function TT4.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4as1\fixtures\' + pName), TEncoding.ASCII);
end;

class procedure TT4.PutFix(pFx: TC4Fx; const pFixName, pTarget: string);
begin
  pFx.Put(pTarget, Fix(pFixName));
end;

class function TT4.LineOfText(const pText, pNeedle: string): Integer;
begin
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= pText;
    for var I: Integer:= 0 to Ls.Count - 1 do
      if Ls[I].Contains(pNeedle) then
        Exit(I + 1);
  finally
    Ls.Free;
  end;
  raise EArgumentException.Create('needle not found: ' + pNeedle);
end;

class function TT4.Ln(const pLines: array of string): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    for var S: string in pLines do
      B.Append(S).Append(#13#10);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

end.
