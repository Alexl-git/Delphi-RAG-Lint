unit DLT.T2c1.ComplianceProfile;

/// <summary>The BUILT-IN compliance profiles (--profile cwe | cert | misra | cwe-top25): a profile enables the
/// rules labelled under that standard, disables every other rule and floors the selected rules' severity
/// at warning; a user-defined profile of the same name in a config file wins.</summary>
/// <remarks>Twin of tests\autotest\run_compliance_profile.ps1 (8 Asserts -> 8 tests, same expectations;
/// every call passes --rules-dir pointing at THIS tree's rules\). Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_compliance_profile.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cComplianceProfileTest = class
  strict private
    FWork: string;
    function CountOf(const pFile, pRule: string; const pExtra: array of string; pWarnUp: Boolean = False): Integer;
    function TotalOf(const pFile: string; const pExtra: array of string): Integer;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: type-name-prefix.pas has findings without a profile.</summary>
    [Test] procedure ControlUnlabelledFileHasFindings;
    /// <summary>--profile cwe on type-name-prefix.pas: 0 findings.</summary>
    [Test] procedure CweDropsUnlabelledRule;
    /// <summary>--profile cwe on hardcoded-credential.pas: at least one finding at warning or above.</summary>
    [Test] procedure CweKeepsLabelledRuleAtWarning;
    /// <summary>--profile cwe-top25 drops hardcoded-credential (CWE-798 is not in the 2025 Top 25).</summary>
    [Test] procedure Top25DropsCwe798;
    /// <summary>--profile cwe-top25 keeps sql-injection-concat (CWE-89).</summary>
    [Test] procedure Top25KeepsSqlInjection;
    /// <summary>--profile misra drops hardcoded-credential (no MISRA label).</summary>
    [Test] procedure MisraDropsHardcodedCredential;
    /// <summary>Override: a user profile named cwe disables hardcoded-credential.</summary>
    [Test] procedure UserProfileOverridesBuiltInDisable;
    /// <summary>Override: the built-in cwe set is NOT applied when the user defines cwe (type-name-prefix still reports).</summary>
    [Test] procedure UserProfileReplacesBuiltInSet;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T2c1.Common,
  DLT.WorkDir;

function TDLT2cComplianceProfileTest.CountOf(const pFile, pRule: string; const pExtra: array of string; pWarnUp: Boolean): Integer;
begin
  Result:= 0;
  var A: TJSONArray:= TT2c.LintJson(pFile, pExtra, FWork);
  try
    Assert.IsNotNull(A, 'lint --json of ' + pFile + ' parses');
    for var F: TJSONValue in A do
    begin
      var O: TJSONObject:= F as TJSONObject;
      var Sev: string:= O.GetValue<string>('severity');
      if (O.GetValue<string>('rule') = pRule) and (not pWarnUp or (Sev = 'warning') or (Sev = 'error')) then
        Inc(Result);
    end;
  finally
    A.Free;
  end;
end;

function TDLT2cComplianceProfileTest.TotalOf(const pFile: string; const pExtra: array of string): Integer;
begin
  var A: TJSONArray:= TT2c.LintJson(pFile, pExtra, FWork);
  try
    Assert.IsNotNull(A, 'lint --json of ' + pFile + ' parses');
    Result:= A.Count;
  finally
    A.Free;
  end;
end;

procedure TDLT2cComplianceProfileTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('compprofile');
end;

procedure TDLT2cComplianceProfileTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cComplianceProfileTest.ControlUnlabelledFileHasFindings;
begin
  Assert.IsTrue(TotalOf('type-name-prefix.pas', []) >= 1, 'type-name-prefix.pas has findings without a profile');
end;

procedure TDLT2cComplianceProfileTest.CweDropsUnlabelledRule;
begin
  Assert.IsTrue(TotalOf('type-name-prefix.pas', []) >= 1, 'control: without the profile the fixture reports findings, so the 0 below is the profile''s doing');
  Assert.AreEqual(0, TotalOf('type-name-prefix.pas', ['--profile', 'cwe']), '--profile cwe on type-name-prefix.pas findings');
end;

procedure TDLT2cComplianceProfileTest.CweKeepsLabelledRuleAtWarning;
begin
  Assert.IsTrue(CountOf('hardcoded-credential.pas', 'hardcoded-credential', ['--profile', 'cwe'], True) >= 1,
    '--profile cwe keeps >= 1 hardcoded-credential finding at >= warning');
end;

procedure TDLT2cComplianceProfileTest.Top25DropsCwe798;
begin
  Assert.IsTrue(CountOf('hardcoded-credential.pas', 'hardcoded-credential', []) >= 1, 'control: without the profile the rule fires, so the 0 below is the profile''s doing');
  Assert.AreEqual(0, CountOf('hardcoded-credential.pas', 'hardcoded-credential', ['--profile', 'cwe-top25']),
    'hardcoded-credential findings under cwe-top25');
end;

procedure TDLT2cComplianceProfileTest.Top25KeepsSqlInjection;
begin
  Assert.IsTrue(CountOf('sql-injection-concat.pas', 'sql-injection-concat', ['--profile', 'cwe-top25']) >= 1,
    'cwe-top25 keeps sql-injection-concat (CWE-89)');
end;

procedure TDLT2cComplianceProfileTest.MisraDropsHardcodedCredential;
begin
  Assert.IsTrue(CountOf('hardcoded-credential.pas', 'hardcoded-credential', []) >= 1, 'control: without the profile the rule fires, so the 0 below is the profile''s doing');
  Assert.AreEqual(0, CountOf('hardcoded-credential.pas', 'hardcoded-credential', ['--profile', 'misra']),
    'hardcoded-credential findings under misra');
end;

procedure TDLT2cComplianceProfileTest.UserProfileOverridesBuiltInDisable;
begin
  var Cfg: string:= TPath.Combine(FWork, 'drag-lint-lint.json');
  TFile.WriteAllText(Cfg, '{"profiles": {"cwe": {"disabled": ["hardcoded-credential"]}}}', TEncoding.ASCII);
  Assert.IsTrue(CountOf('hardcoded-credential.pas', 'hardcoded-credential', []) >= 1, 'control: without the profile the rule fires, so the 0 below is the profile''s doing');
  Assert.AreEqual(0, CountOf('hardcoded-credential.pas', 'hardcoded-credential', ['--config', Cfg, '--profile', 'cwe']),
    'user profile cwe disables hardcoded-credential');
end;

procedure TDLT2cComplianceProfileTest.UserProfileReplacesBuiltInSet;
begin
  var Cfg: string:= TPath.Combine(FWork, 'drag-lint-lint.json');
  TFile.WriteAllText(Cfg, '{"profiles": {"cwe": {"disabled": ["hardcoded-credential"]}}}', TEncoding.ASCII);
  Assert.IsTrue(TotalOf('type-name-prefix.pas', ['--config', Cfg, '--profile', 'cwe']) >= 1,
    'built-in set NOT applied: type-name-prefix still reports');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cComplianceProfileTest);

end.
