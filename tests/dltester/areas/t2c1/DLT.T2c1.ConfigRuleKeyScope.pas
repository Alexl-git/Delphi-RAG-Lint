unit DLT.T2c1.ConfigRuleKeyScope;

/// <summary>A "rule" key in .drag-lint.json must not silently narrow a run, and must not narrow a whole-project
/// run at all: `lint` honours it AND announces it on stderr; `lint-all` ignores it AND says so; an explicit
/// --rule wins with no note.</summary>
/// <remarks>Twin of tests\autotest\run_config_rule_key_scope.ps1 (10 checks -> 10 tests, same expectations).
/// The fixture carries two findings of different rules so narrowed and not-narrowed differ, and the config
/// file is proven FOUND (its note appears) before its lack of effect is asserted. Every verb runs in-process
/// with the scratch folder as the current directory. Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_config_rule_key_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cConfigRuleKeyTest = class
  strict private
    FWork: string;
    FBase: string;
    FLintAllOut: string;
    FLintAllErr: string;
    FLintOut: string;
    FLintErr: string;
    FExplicitOut: string;
    FExplicitErr: string;
  public
    /// <summary>Stages the project, indexes it, then lints with and without the config file.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: without config, lint reports unused-local.</summary>
    [Test] procedure ControlBaseReportsUnusedLocal;
    /// <summary>Control: without config, lint reports bare-except.</summary>
    [Test] procedure ControlBaseReportsBareExcept;
    /// <summary>The config file was FOUND: its ignoring note is on stderr of lint-all.</summary>
    [Test] procedure LintAllNamesIgnoredKey;
    /// <summary>lint-all still reports bare-except (NOT narrowed).</summary>
    [Test] procedure LintAllNotNarrowedBareExcept;
    /// <summary>lint-all still reports unused-local.</summary>
    [Test] procedure LintAllStillReportsUnusedLocal;
    /// <summary>lint is narrowed to unused-local.</summary>
    [Test] procedure LintNarrowedToConfiguredRule;
    /// <summary>lint says so on stderr, naming the config file.</summary>
    [Test] procedure LintAnnouncesNarrowing;
    /// <summary>--rule bare-except reports bare-except.</summary>
    [Test] procedure ExplicitRuleWins;
    /// <summary>--rule bare-except does not report unused-local.</summary>
    [Test] procedure ExplicitRuleDropsOthers;
    /// <summary>--rule prints no rule-key note.</summary>
    [Test] procedure ExplicitRuleIsSilentAboutKey;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2c1.Common,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLT2cConfigRuleKeyTest.SetupFixture;
begin
  var Src: string;
  FWork:= TT2c.Stage('cfgrulekey', ['App.dpr.txt', 'U1.pas.txt'], Src);
  TDirectory.CreateDirectory(TPath.Combine(FWork, '_D-RAG'));
  var Dpr: string:= TPath.Combine(FWork, 'App.dpr');
  var U1: string:= TPath.Combine(FWork, 'U1.pas');
  TFile.Copy(TPath.Combine(Src, 'App.dpr'), Dpr);
  TFile.Copy(TPath.Combine(Src, 'U1.pas'), U1);
  var Db: string:= TPath.Combine(FWork, '_D-RAG\App.sqlite');
  var Ix: TDLRunResult:= TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
  Assert.AreEqual(0, Ix.ExitCode, 'fixture index exit code: ' + Ix.Both);
  FBase:= TDLEngine.Run(['lint', U1], FWork).Both;
  TFile.WriteAllText(TPath.Combine(FWork, '.drag-lint.json'), '{ "rule": "unused-local" }', TEncoding.ASCII);
  var La: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', Db, '--output', TPath.Combine(FWork, 'rep.txt')], FWork);
  FLintAllOut:= La.StdOut;
  FLintAllErr:= La.StdErr;
  var L1: TDLRunResult:= TDLEngine.Run(['lint', U1], FWork);
  FLintOut:= L1.StdOut;
  FLintErr:= L1.StdErr;
  var L2: TDLRunResult:= TDLEngine.Run(['lint', U1, '--rule', 'bare-except'], FWork);
  FExplicitOut:= L2.StdOut;
  FExplicitErr:= L2.StdErr;
end;

procedure TDLT2cConfigRuleKeyTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cConfigRuleKeyTest.ControlBaseReportsUnusedLocal;
begin
  Assert.IsTrue(FBase.Contains('unused-local:'), 'without config, lint reports unused-local');
end;

procedure TDLT2cConfigRuleKeyTest.ControlBaseReportsBareExcept;
begin
  Assert.IsTrue(FBase.Contains('bare-except:'), 'without config, lint reports bare-except');
end;

procedure TDLT2cConfigRuleKeyTest.LintAllNamesIgnoredKey;
begin
  Assert.IsTrue(FLintAllErr.Contains('ignoring "rule": "unused-local"'),
    'the config file was FOUND (its note is on stderr); if this fails the rest proves nothing. stderr: ' + FLintAllErr);
end;

procedure TDLT2cConfigRuleKeyTest.LintAllNotNarrowedBareExcept;
begin
  Assert.IsTrue(FLintAllOut.Contains('bare-except:'), 'lint-all still reports bare-except (RED = the defaults file narrowed a whole-project run)');
end;

procedure TDLT2cConfigRuleKeyTest.LintAllStillReportsUnusedLocal;
begin
  Assert.IsTrue(FLintAllOut.Contains('unused-local:'), 'lint-all still reports unused-local');
end;

procedure TDLT2cConfigRuleKeyTest.LintNarrowedToConfiguredRule;
begin
  Assert.IsTrue(FLintOut.Contains('unused-local:'), 'lint reports unused-local');
  Assert.IsFalse(FLintOut.Contains('bare-except:'), 'lint is narrowed: no bare-except');
end;

procedure TDLT2cConfigRuleKeyTest.LintAnnouncesNarrowing;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLintErr, 'narrowed to rule "unused-local" by the "rule" key in .*\.drag-lint\.json'),
    'lint says so on stderr, naming the file (RED = narrowed in silence). stderr: ' + FLintErr);
end;

procedure TDLT2cConfigRuleKeyTest.ExplicitRuleWins;
begin
  Assert.IsTrue(FExplicitOut.Contains('bare-except:'), '--rule bare-except reports bare-except');
end;

procedure TDLT2cConfigRuleKeyTest.ExplicitRuleDropsOthers;
begin
  Assert.IsFalse(FExplicitOut.Contains('unused-local:'), '--rule bare-except does not report unused-local');
end;

procedure TDLT2cConfigRuleKeyTest.ExplicitRuleIsSilentAboutKey;
begin
  Assert.IsFalse(TRegEx.IsMatch(FExplicitErr, '"rule" key|ignoring "rule"'), '--rule prints no rule-key note. stderr: ' + FExplicitErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cConfigRuleKeyTest);

end.
