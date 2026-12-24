unit DLT.T2a4.CodeAfterExitRule;

/// <summary>`code-after-exit` reports a statement that follows an UNCONDITIONAL Exit in the same block, and does
/// not report one that follows a CONDITIONAL exit (each MUST-fire has a must-NOT-fire twin).</summary>
/// <remarks>Twin of tests\autotest\run_code_after_exit_rule.ps1 (3 checks -> 3 tests, same expectations). Category t2a4.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_code_after_exit_rule.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4CodeAfterExitRuleTest = class
  strict private
    FWork: string;
    FLnDead: Integer;
    FLnLive: Integer;
    FFired: TList<Integer>;
  public
    /// <summary>Writes the fixture, lints it once and collects the firing lines.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The two fixture statements were located.</summary>
    [Test] procedure FixtureLocated;
    /// <summary>A statement after an unconditional Exit MUST fire.</summary>
    [Test] procedure AfterUnconditionalExitFires;
    /// <summary>A statement after a CONDITIONAL Exit must NOT fire.</summary>
    [Test] procedure AfterConditionalExitSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a4.Common;

procedure TDLT2a4CodeAfterExitRuleTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('afterexit');
  var Pas: string:= TPath.Combine(FWork, 'AfterExit.pas');
  TT2a.Put(Pas, ['unit AfterExit;', '', 'interface', '', 'procedure Dead;', 'procedure Live(const AFlag: Boolean);', '',
    'implementation', '', 'procedure Dead;', 'begin', '  Exit;', '  Writeln(''dead'');', 'end;', '',
    'procedure Live(const AFlag: Boolean);', 'begin', '  if AFlag then', '    Exit;', '  Writeln(''live'');', 'end;', '', 'end.']);
  FLnDead:= -1;
  FLnLive:= -1;
  var Lines: TArray<string>:= TFile.ReadAllLines(Pas);
  for var I: Integer:= 0 to High(Lines) do
  begin
    if Lines[I].Trim = 'Writeln(''dead'');' then FLnDead:= I + 1;
    if Lines[I].Trim = 'Writeln(''live'');' then FLnLive:= I + 1;
  end;
  FFired:= TList<Integer>.Create;
  for var L: string in TDLEngine.Run(['lint', Pas], FWork).OutLines do
  begin
    var M: TMatch:= TRegEx.Match(L, ':(\d+):\d+\s+\[\w+\]\s+code-after-exit:');
    if M.Success then FFired.Add(StrToInt(M.Groups[1].Value));
  end;
end;

procedure TDLT2a4CodeAfterExitRuleTest.TearDownFixture;
begin
  FFired.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4CodeAfterExitRuleTest.FixtureLocated;
begin
  Assert.IsTrue((FLnDead > 0) and (FLnLive > 0), Format('dead=%d live=%d', [FLnDead, FLnLive]));
end;

procedure TDLT2a4CodeAfterExitRuleTest.AfterUnconditionalExitFires;
begin
  Assert.IsTrue(FFired.Contains(FLnDead), Format('line %d MUST fire (fired %d lines)', [FLnDead, FFired.Count]));
end;

procedure TDLT2a4CodeAfterExitRuleTest.AfterConditionalExitSilent;
begin
  Assert.IsTrue(FFired.Contains(FLnDead), 'control: the rule fires on the unconditional exit in this run, so the silence below is real');
  Assert.IsFalse(FFired.Contains(FLnLive), Format('line %d must NOT fire', [FLnLive]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4CodeAfterExitRuleTest);

end.
