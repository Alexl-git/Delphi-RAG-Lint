unit DLT.Fix.RespectsConfig;

/// <summary>`lint --fix` honours the local drag-lint-lint.json: a disabled rule is neither reported nor fixed, an
/// enabled one still is.</summary>
/// <remarks>Twin of tests\autofix\run_fix_respects_config.ps1 (4 checks -> 4 tests, same expectations).
/// Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Fix.Common;

type
  /// <summary>run_fix_respects_config.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixRespectsConfigTest = class
  strict private
    FWork: string;
    FRows: TFixRows;
    FLines: TArray<string>;
  public
    /// <summary>Fixes gating.pas next to a drag-lint-lint.json that disables three rules.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>disabled self-assignment NOT in fix output.</summary>
    [Test] procedure DisabledRuleNotReported;
    /// <summary>enabled redundant-not-not IS in fix output.</summary>
    [Test] procedure EnabledRuleReported;
    /// <summary>self-assignment line 12 UNCHANGED (X := X;).</summary>
    [Test] procedure DisabledRuleLineUnchanged;
    /// <summary>redundant-not-not line 14 FIXED (B := Flag;).</summary>
    [Test] procedure EnabledRuleLineFixed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

procedure TDLFixRespectsConfigTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixconfig');
  var Target: string:= TDLWorkDir.CopyInto(TFX.Fixture('tests\autofix\fixtures\gating\gating.pas'), FWork);
  TFile.WriteAllText(TPath.Combine(FWork, 'drag-lint-lint.json'),
    '{ "disabled": ["self-assignment", "write-only-local", "overwrite-before-read"] }', TEncoding.ASCII);
  FRows:= TFix.Rows(TDLEngine.Run(['lint', '--file', Target, '--fix', '--json', '--apply', '--no-compile-gate'], FWork).StdOut);
  FLines:= TFile.ReadAllLines(Target);
end;

procedure TDLFixRespectsConfigTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixRespectsConfigTest.DisabledRuleNotReported;
begin
  Assert.IsTrue(FRows.Parsed, 'positive control: the fix output is a JSON array');
  Assert.IsTrue(FRows.CountOf('redundant-not-not') > 0, 'positive control: an enabled rule of the same run still reports: ' + FRows.Summary);
  Assert.AreEqual(0, FRows.CountOf('self-assignment'), 'self-assignment rows: ' + FRows.Summary);
end;

procedure TDLFixRespectsConfigTest.EnabledRuleReported;
begin
  Assert.IsTrue(FRows.CountOf('redundant-not-not') > 0, 'redundant-not-not rows: ' + FRows.Summary);
end;

procedure TDLFixRespectsConfigTest.DisabledRuleLineUnchanged;
begin
  Assert.IsTrue((Length(FLines) > 11) and (FLines[11].Trim = 'X := X;'), 'line 12 must stay X := X;');  // dl:ok magic-literal@f739 -- REVIEWED 2026-12-03 DTEST1b: fixture line number / expected count of the old runner check
end;

procedure TDLFixRespectsConfigTest.EnabledRuleLineFixed;
begin
  Assert.IsTrue((Length(FLines) > 13) and (FLines[13].Trim = 'B := Flag;'), 'line 14 must be B := Flag;');  // dl:ok magic-literal@5b9e -- REVIEWED 2026-12-03 DTEST1b: fixture line number / expected count of the old runner check
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixRespectsConfigTest);

end.
