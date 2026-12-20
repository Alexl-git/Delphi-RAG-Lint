unit DLT.T4cs6.V166Rce2;

/// <summary>Twin of run_v166_RCE2.ps1 (1.66 lane RC-E, second unit): the coded rules double-checked-locking, stream-position-not-reset, task-captures-modified-local, oncalcfields-sets-datafield and onchange-assigns-own-control (all OFF by default) on tests\fixtures\v166\rce2 (the two form rules read the .dfm beside the unit). A fixture line that must report carries "// FIRE rule": each rule fires on every FIRE line when named, stays silent elsewhere, is silent in a plain lint-all, and is listed by `rules --json` with its category, severity and default_enabled=false.</summary>
/// <remarks>The runner's Check count (31 on the shipped fixture) = the test count, 1:1; the per-FIRE-line check ids are built from the fixture at registration. The shared run lives in TT4cs6.RceRun. The engine is spawned. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_RCE2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6V166Rce2Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4cs6Rce2_Check(const pId: string);
  end;

implementation

// positive-control: double-checked-locking
// positive-control: stream-position-not-reset
// positive-control: task-captures-modified-local
// positive-control: oncalcfields-sets-datafield
// positive-control: onchange-assigns-own-control

uses
  DLT.T4cs6.Common;

const
  FIXTURE = 'tests\fixtures\v166\rce2';

function Rules: TArray<TRceRule>;
begin
  Result:= [TRceRule.Make('double-checked-locking', 'bug-patterns', 'warning', False),
    TRceRule.Make('stream-position-not-reset', 'bug-patterns', 'warning', False),
    TRceRule.Make('task-captures-modified-local', 'bug-patterns', 'warning', False),
    TRceRule.Make('oncalcfields-sets-datafield', 'firedac', 'warning', False),
    TRceRule.Make('onchange-assigns-own-control', 'bug-patterns', 'warning', False)];
end;

procedure TDLT4cs6V166Rce2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT4cs6.RceRun(FRec, 't4cs6rce2', FIXTURE, Rules, False);
end;

procedure TDLT4cs6V166Rce2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6V166Rce2Test.T4cs6Rce2_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: double-checked-locking
// positive-control: stream-position-not-reset
// positive-control: task-captures-modified-local
// positive-control: oncalcfields-sets-datafield
// positive-control: onchange-assigns-own-control

initialization
  TC4Registry.Add('T4cs6Rce2_Check', TT4cs6.RceIds(FIXTURE, Rules, False));  // dl:ok heavy-initialization@e38d -- REVIEWED 2026-12-07 LINT168: DUnitX fixture registration: the initialization section reads the runner fixture once to build the expected-result registry, this is test code that only the DLTester1 runner links
  TDUnitX.RegisterTestFixture(TDLT4cs6V166Rce2Test);

end.
