unit DLT.T4fs19.LintConcurrent;

/// <summary>Twin of run_v167_lint_tests_concurrent.ps1 (1.67 lane TAILS167, row R8): tests\lint\run_lint_tests.ps1 stages the repo rules into a PRIVATE per-run folder and passes `--rules-dir` to every `lint` call, so two copies of it (a battery runner and a lane running the same suite) never write the same files of &lt;exe-dir&gt;\rules. The guard copies the engine into a private folder with an aged rules folder (a sentinel file added, the empty-* rule files removed = the positive control), runs `run_lint_tests.ps1 -Exe &lt;copy&gt; -Filter empty-*` once serially and then TWICE at the same time, and asserts that every concurrent run gives the serial run's exit code and summary line, that N &gt; 0, that &lt;copy&gt;\rules is byte-for-byte untouched and that no staging folder is left in TEMP.</summary>
/// <remarks>Twin of run_v167_lint_tests_concurrent.ps1, 12 checks 1:1 (the per-run a / b checks expanded; their ids carry the serial exit code 0 as the runner prints it). The twin spawns the same PowerShell script (tests\lint\run_lint_tests.ps1, a runner of the repo, not a harness script) with the same arguments from the repo root: once, then two at the same time on two threads. The snapshot compares the file set, size, SHA-256 and the 100 ns LastWriteTimeUtc of every file under the engine copy's rules folder. The runner looks for the staging folders `run_lint_tests-&lt;pid&gt;-*` of the PIDs it started in the shared TEMP; the twin cannot read its children's PIDs, so it runs them with TEMP / TMP pointing at a private folder (restored afterwards) and asserts that folder holds no `run_lint_tests-*` directory: the same condition, without another process's folder in the way. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_lint_tests_concurrent.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19LintConcurrentTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One case per Check of the runner.</summary>
    /// <param name="pId">The runner's Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    [Ignore('2026-12-21 INT21: tests\lint\run_lint_tests.ps1 was retired by v210 PSF14 (ec220353e) into its DLTester twin; no second PS copy can race on <exe-dir>\rules any more. Retire this area or re-point it at the twin.')]
    procedure T1S19LintConcurrentCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.DateUtils,
  System.Hash,
  System.Math,
  System.Threading,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  TIMEOUT_SEC = 900;

type
  /// <summary>One run of run_lint_tests.ps1 and what the runner reads of it.</summary>
  TLintRun = record
    Finished: Boolean;
    Code: Integer;
    Summary: string;
  end;

/// <summary>The runner's Get-RulesSnapshot: relative path -> 'size|ticks|sha256' of every file under pDir.</summary>
function Snapshot(const pDir: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
  begin
    var Data: TWin32FileAttributeData;
    var Ticks: Int64:= 0;
    if GetFileAttributesEx(PChar(F), GetFileExInfoStandard, @Data) then
      Ticks:= (Int64(Data.ftLastWriteTime.dwHighDateTime) shl 32) or Data.ftLastWriteTime.dwLowDateTime;  // dl:ok magic-literal@e159 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    var Hash: THashSHA2:= THashSHA2.Create(SHA256);
    Hash.Update(TFile.ReadAllBytes(F));
    Result.Add(F.Substring(Length(pDir)).TrimLeft(['\']), IntToStr(TFile.GetSize(F)) + '|' + IntToStr(Ticks) + '|' + Hash.HashAsString);
  end;
end;

/// <summary>The runner's Compare-Snapshot: removed / changed / added keys.</summary>
function Differences(pBefore, pAfter: TDictionary<string, string>): TArray<string>;
begin
  Result:= nil;
  for var K: string in pBefore.Keys do
  begin
    var V: string;
    if not pAfter.TryGetValue(K, V) then
      Result:= Result + ['removed ' + K]
    else if V <> pBefore[K] then
      Result:= Result + ['changed ' + K];
  end;
  for var K: string in pAfter.Keys do
    if not pBefore.ContainsKey(K) then
      Result:= Result + ['added ' + K];
end;

function FirstOf(const pItems: TArray<string>; pCount: Integer): string;
begin
  var Parts: TArray<string>:= nil;
  for var I: Integer:= 0 to Min(pCount, Length(pItems)) - 1 do
    Parts:= Parts + [pItems[I]];
  Result:= string.Join('; ', Parts);
end;

/// <summary>Start-LintRun + Wait-LintRun + Get-SummaryLine: run_lint_tests.ps1 -Exe pEngExe -Filter empty-* in the repo root, bounded.</summary>
function LintRun(const pPwsh, pRunner, pEngExe: string): TLintRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(pPwsh, ['-NoProfile', '-File', pRunner, '-Exe', pEngExe, '-Filter', 'empty-*'], TDLPaths.Repo(''), TIMEOUT_SEC * 1000);  // dl:ok magic-literal@09b2 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
  Result.Finished:= not R.TimedOut;
  Result.Code:= (if Result.Finished then R.ExitCode else -1);
  Result.Summary:= '';
  for var M: TMatch in TRegEx.Matches(R.StdOut, '^lint-tests: \d+ pass / \d+ fail / \d+ total\s*$', [roMultiLine]) do
    Result.Summary:= M.Value.Trim;
end;

procedure TDLT4fs19LintConcurrentTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-lintconc');
  var TempVars: TArray<string>:= ['TEMP', 'TMP'];  // the two variables GetTempPath honours; saved and restored around the child runs, never used to build a path
  var Saved: TArray<string>:= [GetEnvironmentVariable(TempVars[0]), GetEnvironmentVariable(TempVars[1])];
  var PrivTmp: string:= Fx.P('tmp');
  TDirectory.CreateDirectory(PrivTmp);
  try
    var ExeSrc: string:= TT3.Exe;
    var SrcDir: string:= TPath.GetDirectoryName(ExeSrc);
    var Runner: string:= TDLPaths.Repo('tests\lint\run_lint_tests.ps1');
    var Pwsh: string:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
    var Eng: string:= Fx.P('engine');
    TDirectory.CreateDirectory(Eng);
    TFile.Copy(ExeSrc, TPath.Combine(Eng, TPath.GetFileName(ExeSrc)));
    for var F: string in TDirectory.GetFiles(SrcDir) do
      if TRegEx.IsMatch(TPath.GetFileName(F), '\.(dll|castlib)$', [roIgnoreCase]) then
        TFile.Copy(F, TPath.Combine(Eng, TPath.GetFileName(F)));
    var RulesCopy: string:= TPath.Combine(Eng, 'rules');
    if TDirectory.Exists(TPath.Combine(SrcDir, 'rules')) then
      TDirectory.Copy(TPath.Combine(SrcDir, 'rules'), RulesCopy)
    else
      TDirectory.CreateDirectory(RulesCopy);
    // Positive control: the copy has no empty-* rule at all -- only the private staging can supply them.
    for var F: string in TDirectory.GetFiles(RulesCopy, '*', TSearchOption.soAllDirectories) do
      if TPath.GetFileName(F).StartsWith('empty-', True) and MatchText(TPath.GetExtension(F), ['.scm', '.json']) then
        TFile.Delete(F);
    TFile.WriteAllText(TPath.Combine(RulesCopy, 'zz-sentinel-v167.txt'), 'sentinel', TEncoding.ASCII);
    var Old: TDateTime:= EncodeDateTime(2020, 1, 1, 0, 0, 0, 0);
    for var F: string in TDirectory.GetFiles(RulesCopy, '*', TSearchOption.soAllDirectories) do
      TFile.SetLastWriteTimeUtc(F, Old);
    var Before: TDictionary<string, string>:= Snapshot(RulesCopy);
    try
      var HasEmpty: Boolean:= False;
      for var K: string in Before.Keys do
        if K.StartsWith('empty-', True) then
          HasEmpty:= True;
      FRec.Add('setup: the engine copy has a rules folder with a sentinel and no empty-* rule', Before.ContainsKey('zz-sentinel-v167.txt') and not HasEmpty);
      var EngExe: string:= TPath.Combine(Eng, TPath.GetFileName(ExeSrc));

      SetEnvironmentVariable('TEMP', PChar(PrivTmp));
      SetEnvironmentVariable('TMP', PChar(PrivTmp));

      // --- serial reference run ---
      var S: TLintRun:= LintRun(Pwsh, Runner, EngExe);
      FRec.Add('serial run finished within the bound', S.Finished, 'timeout ' + IntToStr(TIMEOUT_SEC) + 's');
      FRec.Add('serial run printed a lint-tests summary line', S.Summary <> '', 'no "lint-tests: N pass / M fail / T total" line');
      var Mn: TMatch:= TRegEx.Match(S.Summary, 'lint-tests: (\d+) pass', [roIgnoreCase]);
      var SerialN: Integer:= (if Mn.Success then StrToInt(Mn.Groups[1].Value) else 0);
      FRec.Add('positive control: the serial run passed at least one fixture (N > 0)', SerialN > 0, 'line: ' + S.Summary);
      var After: TDictionary<string, string>:= Snapshot(RulesCopy);
      var D1: TArray<string>;
      try
        D1:= Differences(Before, After);
      finally
        After.Free;
      end;
      FRec.Add('serial run left <engine>\rules untouched', Length(D1) = 0, FirstOf(D1, 5));  // dl:ok magic-literal@6fbc -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check

      // --- two concurrent runs ---
      var RunA: TLintRun;
      var RunB: TLintRun;
      var TaskA: ITask:= TTask.Run(
        procedure
        begin
          RunA:= LintRun(Pwsh, Runner, EngExe);
        end);
      var TaskB: ITask:= TTask.Run(
        procedure
        begin
          RunB:= LintRun(Pwsh, Runner, EngExe);
        end);
      TaskA.Wait;
      TaskB.Wait;
      FRec.Add('both concurrent runs finished within the bound', RunA.Finished and RunB.Finished, 'timeout ' + IntToStr(TIMEOUT_SEC) + 's (a=' + BoolToStr(RunA.Finished, True) + ' b=' + BoolToStr(RunB.Finished, True) + ')');
      var Runs: TArray<TLintRun>;
      Runs:= [RunA, RunB];
      var Names: TArray<string>:= ['a', 'b'];
      for var I: Integer:= 0 to 1 do
      begin
        FRec.Add('concurrent run ' + Names[I] + ' exits with the serial run''s code (' + IntToStr(S.Code) + ')', Runs[I].Code = S.Code, 'exit=' + IntToStr(Runs[I].Code));
        FRec.Add('concurrent run ' + Names[I] + ' prints the serial run''s summary line', (Runs[I].Summary <> '') and SameText(Runs[I].Summary, S.Summary), 'line=''' + Runs[I].Summary + ''' serial=''' + S.Summary + '''');
      end;
      After:= Snapshot(RulesCopy);
      var D2: TArray<string>;
      try
        D2:= Differences(Before, After);
      finally
        After.Free;
      end;
      FRec.Add('after the concurrent runs <engine>\rules is byte-for-byte untouched (file set, size, SHA-256, LastWriteTimeUtc)', Length(D2) = 0,
        IntToStr(Length(D2)) + ' difference(s): ' + FirstOf(D2, 5));  // dl:ok magic-literal@73b3 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check

      var Left: TArray<string>:= TDirectory.GetDirectories(PrivTmp, 'run_lint_tests-*');
      FRec.Add('no private staging folder of these runs is left in TEMP', Length(Left) = 0, string.Join(', ', Left));
    finally
      Before.Free;
    end;
  finally
    for var I: Integer:= 0 to 1 do
      SetEnvironmentVariable(PChar(TempVars[I]), PChar(Saved[I]));
    Fx.Free;
  end;
end;

procedure TDLT4fs19LintConcurrentTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19LintConcurrentTest.T1S19LintConcurrentCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19LintConcurrentCheck', ['setup: the engine copy has a rules folder with a sentinel and no empty-* rule',
    'serial run finished within the bound', 'serial run printed a lint-tests summary line',
    'positive control: the serial run passed at least one fixture (N > 0)', 'serial run left <engine>\rules untouched',
    'both concurrent runs finished within the bound',
    'concurrent run a exits with the serial run''s code (0)', 'concurrent run a prints the serial run''s summary line',
    'concurrent run b exits with the serial run''s code (0)', 'concurrent run b prints the serial run''s summary line',
    'after the concurrent runs <engine>\rules is byte-for-byte untouched (file set, size, SHA-256, LastWriteTimeUtc)',
    'no private staging folder of these runs is left in TEMP']);
  TDUnitX.RegisterTestFixture(TDLT4fs19LintConcurrentTest);

end.
