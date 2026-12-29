unit DLT.Ported.RuleLoadParallel;

/// <summary>Per-PROCESS cost of loading the .scm rules: the compile is spread over cores,
/// a broken or duplicate rule is reported without a crash, a single-file lint fits the IDE
/// budget, and the after-checkers phase stays cheap.</summary>
/// <remarks>Twin of tests\autotest\run_rule_load_parallel.ps1 (9 checks -> 9 tests, same
/// expectations and thresholds). PROCESS route on purpose: the contract is the cost of a
/// fresh drag-lint.exe, which an in-process run (warm, shared queries) cannot measure. The
/// engine is TDLPaths.EngineExe (DLTESTER_ENGINE_EXE first); none found = every test
/// fails, as the runner's FATAL exit 2 did. Category ported.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_rule_load_parallel.ps1 twin.</summary>
  [TestFixture]
  [Category('ported')]
  TDLRuleLoadParallelTest = class
  strict private
    FExe       : string;
    FBestRatio : Double;
    FBestLine  : string;
    FRules     : Integer;
    FBestTotal : Double;
    FBroken    : string;
    FSampled   : Integer;
    FAfter     : TArray<Double>;
    procedure NeedExe;
  public
    /// <summary>Runs every child process once: 3 profiled lints, one broken-rules lint, 20 sampled lints.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>rule-load profile line present.</summary>
    [Test] procedure ProfileLinePresent;
    /// <summary>rule-load names &gt;= 50 rules (positive control).</summary>
    [Test] procedure NamesAtLeast50Rules;
    /// <summary>rule compile runs in parallel (wall &lt;= 0.6 x cpu-sum); passes as SKIP below 4 CPUs.</summary>
    [Test] procedure CompileRunsInParallel;
    /// <summary>broken .scm reported as RULE-LOAD-FAIL.</summary>
    [Test] procedure BrokenScmReported;
    /// <summary>duplicate .scm reported as RULE-DUPLICATE-ID.</summary>
    [Test] procedure DuplicateReported;
    /// <summary>no crash after a failed rule load.</summary>
    [Test] procedure NoCrashAfterFailedLoad;
    /// <summary>single-file lint inside the IDE 8 s budget.</summary>
    [Test] procedure SingleFileLintInsideIdeBudget;
    /// <summary>after-checkers profile line on every sampled fixture (positive control).</summary>
    [Test] procedure AfterCheckersLineOnEverySample;
    /// <summary>after-checkers median &lt;= 0.04 s per file.</summary>
    [Test] procedure AfterCheckersMedianWithinBudget;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  PROFILE_RUNS = 3;
  SAMPLE_SIZE = 20;
  MIN_RULES = 50;
  MIN_CORES = 4;
  MAX_RATIO = 0.6;
  IDE_BUDGET_S = 8.0;
  AFTER_BUDGET_S = 0.04;
  MS_PER_S = 1000.0;
  RULE_LOAD_RX = '(?m)^\[rule-load\] (\d+) rules compiled: wall ([\d.]+) s, cpu-sum ([\d.]+) s';
  AFTER_RX = '\[lint-phase\] after-checkers\s+([\d.]+) s';

function Num(const pText: string): Double;
begin
  Result:= StrToFloat(pText, TFormatSettings.Invariant);
end;

procedure TDLRuleLoadParallelTest.NeedExe;
begin
  if FExe = '' then Assert.Fail('FATAL: engine exe not found (set DLTESTER_ENGINE_EXE or build src\cli)');
end;

{ A run whose time is judged: started at the idle priority of a battery on a full machine it would show how busy the machine is. }
function Timed(const pExe: string; const pArgs: TArray<string>): TDLProcResult;
begin
  var Ran: TDLProcResult;
  TDLProcess.AtNormalPriority(procedure begin Ran:= TDLProcess.Run(pExe, pArgs); end);
  Result:= Ran;
end;

procedure TDLRuleLoadParallelTest.SetupFixture;
begin
  FExe:= TDLPaths.EngineExe;
  FBestRatio:= -1;
  FBestTotal:= MaxDouble;
  if FExe = '' then Exit;
  var RulesDir: string:= TDLPaths.Repo('rules');
  var Fixture: string:= TDLPaths.Repo('tests\lint\assert-call.pas');
  { 2.12 compiles only the rules that can match the file: a large unit needs most of them, the small fixture about twenty }
  var LargeUnit: string:= TDLPaths.Repo('src\lint\DRagLint.Lint.Linter.pas');
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    for var I: Integer:= 1 to PROFILE_RUNS do
    begin
      var R: TDLProcResult:= Timed(FExe, ['lint', LargeUnit, '--json', '--rules-dir', RulesDir]);
      FBestTotal:= Min(FBestTotal, R.ElapsedMs / MS_PER_S);
      var M: TMatch:= TRegEx.Match(R.Both, RULE_LOAD_RX);
      if M.Success then
      begin
        var C: Double:= Num(M.Groups[3].Value);
        var Ratio: Double:= if C > 0 then Num(M.Groups[2].Value) / C else 1.0;
        if (FBestRatio < 0) or (Ratio < FBestRatio) then
        begin
          FBestRatio:= Ratio;
          FBestLine:= M.Value;
          FRules:= StrToInt(M.Groups[1].Value);
        end;
      end;
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
  { A query that does not compile and a duplicate id: reported, in order, no crash. }
  var Bad: string:= TDLWorkDir.New('ruleload-bad');
  try
    TDirectory.CreateDirectory(TPath.Combine(Bad, 'sub'));
    for var F: string in TDirectory.GetFiles(RulesDir, 'bare-except.*') do
    begin
      TDLWorkDir.CopyInto(F, Bad);
      TDLWorkDir.CopyInto(F, TPath.Combine(Bad, 'sub'));
    end;
    TFile.WriteAllText(TPath.Combine(Bad, 'zz-broken.scm'), '((exprCall (nosuchnode)) @warn'#13#10, TEncoding.ASCII);
    FBroken:= TDLProcess.Run(FExe, ['lint', Fixture, '--rules-dir', Bad]).Both;
  finally
    TDLWorkDir.Drop(Bad);
  end;
  { [after-checkers] budget over the first 20 lint fixtures by name. }
  var Sample: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('tests\lint'), '*.pas');
  { Sort-Object Name in the runner = culture word sort, the order AnsiCompareText gives. }
  TArray.Sort<string>(Sample, TComparer<string>.Construct(
    function(const pA, pB: string): Integer begin Result:= AnsiCompareText(ExtractFileName(pA), ExtractFileName(pB)); end));
  if Length(Sample) > SAMPLE_SIZE then SetLength(Sample, SAMPLE_SIZE);
  FSampled:= Length(Sample);
  FAfter:= nil;
  var AfterRx: TRegEx:= TRegEx.Create(AFTER_RX);
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    for var Fx: string in Sample do
    begin
      var M: TMatch:= AfterRx.Match(Timed(FExe, ['lint', Fx, '--rules-dir', RulesDir]).Both);
      if M.Success then FAfter:= FAfter + [Num(M.Groups[1].Value)];
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
end;

procedure TDLRuleLoadParallelTest.ProfileLinePresent;
begin
  NeedExe;
  Assert.IsTrue(FBestRatio >= 0, 'no [rule-load] line in 3 runs');
end;

procedure TDLRuleLoadParallelTest.NamesAtLeast50Rules;
begin
  NeedExe;
  Assert.IsTrue(FRules >= MIN_RULES, Format('rules=%d', [FRules]));
end;

procedure TDLRuleLoadParallelTest.CompileRunsInParallel;
begin
  NeedExe;
  if CPUCount < MIN_CORES then Assert.Pass(Format('SKIP parallel ratio: only %d logical CPUs', [CPUCount]));
  Assert.IsTrue(InRange(FBestRatio, 0, MAX_RATIO), Format('ratio=%.2f cores=%d line=%s', [FBestRatio, CPUCount, FBestLine], TFormatSettings.Invariant));
end;

procedure TDLRuleLoadParallelTest.BrokenScmReported;
begin
  NeedExe;
  Assert.IsTrue(TRegEx.IsMatch(FBroken, 'RULE-LOAD-FAIL .*zz-broken\.scm: tree-sitter query compile failed'), FBroken);
end;

procedure TDLRuleLoadParallelTest.DuplicateReported;
begin
  NeedExe;
  Assert.Contains(FBroken, 'RULE-DUPLICATE-ID bare-except', 'output');
end;

procedure TDLRuleLoadParallelTest.NoCrashAfterFailedLoad;
begin
  NeedExe;
  Assert.DoesNotContain(FBroken, 'FATAL', 'output');
  Assert.IsTrue(TRegEx.IsMatch(FBroken, '\d+ finding\(s\)'), 'the run reached its summary: ' + FBroken);
end;

procedure TDLRuleLoadParallelTest.SingleFileLintInsideIdeBudget;
begin
  NeedExe;
  Assert.IsTrue(FBestTotal < IDE_BUDGET_S, Format('best=%.2f s', [FBestTotal], TFormatSettings.Invariant));
end;

procedure TDLRuleLoadParallelTest.AfterCheckersLineOnEverySample;
begin
  NeedExe;
  Assert.AreEqual(SAMPLE_SIZE, FSampled, 'fixtures sampled');
  Assert.AreEqual(FSampled, Integer(Length(FAfter)), 'after-checkers lines');
end;

procedure TDLRuleLoadParallelTest.AfterCheckersMedianWithinBudget;
begin
  NeedExe;
  Assert.IsTrue(Length(FAfter) > 0, 'positive control: lines were read');
  var S: TArray<Double>:= Copy(FAfter);
  TArray.Sort<Double>(S);
  var Med: Double:= S[(Length(S) - 1) div 2];
  Assert.IsTrue(Med <= AFTER_BUDGET_S, Format('median=%.3f s max=%.3f s', [Med, S[High(S)]], TFormatSettings.Invariant));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLRuleLoadParallelTest);

end.
