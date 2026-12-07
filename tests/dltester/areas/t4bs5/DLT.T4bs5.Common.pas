unit DLT.T4bs5.Common;

/// <summary>Shared helpers of the t4bs5 twins (DTEST4B slice 5, 1.68): a pwsh child runner for script-subject checks and repo text readers. Engine calls go through TT3 (DLT.T3s1.Common, spawned engines); regex / path helpers come from DLT.T4bs4.Common.</summary>
/// <remarks>Scratch folders come from TC4Fx (deleted at the end of the fixture). Fixtures of this area live in tests\dltester\areas\t4bs5\fixtures as *.txt.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,  // dl:ok uses-global-census@d915 -- REVIEWED 2026-12-07 DTEST4B: DLT_DEFAULT_TIMEOUT_MS is the shared child timeout default; the one constant is all this helper needs
  DLT.TwinKit,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers shared by the t4bs5 twins.</summary>
  TT5 = class
  public
    /// <summary>Runs a repo script in a pwsh child (-NoProfile -File).</summary>
    /// <param name="pFx">The scratch folder (the child's cwd).</param>
    /// <param name="pScriptRel">Repo-relative script path.</param>
    /// <param name="pArgs">Arguments after the script path.</param>
    /// <param name="pTimeoutMs">Child timeout.</param>
    /// <returns>Exit code and output.</returns>
    class function Pwsh(pFx: TC4Fx; const pScriptRel: string; const pArgs: array of string; pTimeoutMs: Cardinal = DLT_DEFAULT_TIMEOUT_MS): TDLProcResult;  // dl:ok default-parameter@3e23 -- REVIEWED 2026-12-06 DTEST4B: test helper, one caller family, the default is the shared child timeout
    /// <summary>Runs a pwsh child on an absolute script path.</summary>
    /// <param name="pFx">The scratch folder (the child's cwd).</param>
    /// <param name="pScript">Absolute script path.</param>
    /// <param name="pArgs">Arguments after the script path.</param>
    /// <param name="pTimeoutMs">Child timeout.</param>
    /// <returns>Exit code and output.</returns>
    class function PwshAbs(pFx: TC4Fx; const pScript: string; const pArgs: array of string; pTimeoutMs: Cardinal = DLT_DEFAULT_TIMEOUT_MS): TDLProcResult;  // dl:ok default-parameter@2f03 -- REVIEWED 2026-12-06 DTEST4B: test helper, one caller family, the default is the shared child timeout
    /// <summary>Reads a repo-relative text file (ASCII / UTF-8).</summary>
    /// <param name="pRel">Repo-relative path.</param>
    /// <returns>The text.</returns>
    class function Text(const pRel: string): string;
    /// <summary>Reads a fixture of this area (tests\dltester\areas\t4bs5\fixtures) as ASCII text.</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text; a missing fixture raises (the test fails, never passes vacuously).</returns>
    class function Fix(const pName: string): string;
    /// <summary>Copies a fixture into the scratch folder with CRLF line ends.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFixName">File name inside fixtures.</param>
    /// <param name="pTarget">File name in the scratch folder.</param>
    class procedure PutFix(pFx: TC4Fx; const pFixName, pTarget: string);
    /// <summary>sql --json --limit 0 through a spawned engine, rows as text cells.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>Column names and rows (NULL is an empty cell).</returns>
    class function SqlAll(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
    /// <summary>Records the [PASS] / [FAIL] lines of a runner's output as checks (id = the line text after the verdict, trimmed to its first token group Hn).</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pOut">The runner output.</param>
    /// <param name="pIdPattern">Regex whose match of the line text (after the verdict) is the check id.</param>
    class procedure RecordChecks(pRec: TC4Rec; const pOut, pIdPattern: string);
    /// <summary>Runs a runner script in a pwsh child (-Exe = the lane engine) with DRAGLINT_DOT pointing at the machine's Graphviz dot.exe, and records each PASS / FAIL line as a check (id = text before the first double space).</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <param name="pScriptRel">Repo-relative runner script.</param>
    /// <remarks>DRAGLINT_DOT is set for the child only and cleared again, also on exceptions.</remarks>
    class procedure RunDotScript(pRec: TC4Rec; const pTag, pScriptRel: string);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common;

class function TT5.Pwsh(pFx: TC4Fx; const pScriptRel: string; const pArgs: array of string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  Result:= PwshAbs(pFx, TDLPaths.Repo(pScriptRel), pArgs, pTimeoutMs);
end;

class function TT5.PwshAbs(pFx: TC4Fx; const pScript: string; const pArgs: array of string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  var A: TArray<string>:= ['-NoProfile', '-File', pScript];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TDLProcess.Run('pwsh.exe', A, pFx.Work, pTimeoutMs);
end;

class function TT5.Text(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRel));
end;

class function TT5.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4bs5\fixtures\' + pName), TEncoding.ASCII);
end;

class procedure TT5.PutFix(pFx: TC4Fx; const pFixName, pTarget: string);
begin
  pFx.Put(pTarget, Fix(pFixName).Replace(#13#10, #10).Replace(#10, #13#10));
end;

class function TT5.SqlAll(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;  // dl:ok duplicate-code@d060 -- REVIEWED 2026-12-07 DTEST4B: duplicate is in another area (t3s9 Common); areas stay independent
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--db', pDb, '--query', pQuery, '--json', '--limit', '0']).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    var Cs: TJSONValue:= (if J = nil then nil else J.FindValue('columns'));
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [C.GetValue<string>('name', '')];
    var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rows'));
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

class procedure TT5.RecordChecks(pRec: TC4Rec; const pOut, pIdPattern: string);
begin
  for var L: string in pOut.Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L.TrimRight([#13]), '^\s*\[?(PASS|FAIL)\]?\s+(.*)$');
    if M.Success then
    begin
      var Id: TMatch:= TRegEx.Match(M.Groups[2].Value, pIdPattern);
      pRec.Add((if Id.Success then Id.Value else M.Groups[2].Value), M.Groups[1].Value = 'PASS', L);
    end;
  end;
end;

class procedure TT5.RunDotScript(pRec: TC4Rec; const pTag, pScriptRel: string);
begin
  var Fx: TC4Fx:= TC4Fx.Create(pTag);
  try
    var DotExe: string:= 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe';  // dl:ok hardcoded-absolute-path@7498 -- REVIEWED 2026-12-07 DTEST4B: the machine Graphviz install the dot runners need (not on PATH here); the twin only passes it to the child as DRAGLINT_DOT
    SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotExe));
    try
      var R: TDLProcResult:= Pwsh(Fx, pScriptRel, ['-Exe', TT3.Exe]);
      RecordChecks(pRec, R.Both, '^.*?(?=\s{2,}|$)');
    finally
      SetEnvironmentVariable('DRAGLINT_DOT', nil);
    end;
  finally
    Fx.Free;
  end;
end;

end.
