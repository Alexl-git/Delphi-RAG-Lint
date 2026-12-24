unit DLT.T4cs6.V166Rce1;

/// <summary>Twin of run_v166_RCE1.ps1 (1.66 lane RC-E, first unit): the coded rules hardcoded-crypto-key, raise-in-except-without-inner (ON by default since 1.67) and regex-redos-literal (OFF by default) on tests\fixtures\v166\rce1. A fixture line that must report carries "// FIRE rule": each rule fires on every FIRE line when named, stays silent elsewhere, is silent in a plain lint-all unless ON by default (then it fires on exactly its FIRE lines), is listed by `rules --json` with its category, severity and default_enabled; createprocess-unquoted-path, dropped in 1.66, is listed as an OFF rule since 2.6 and draws nothing in the plain run.</summary>
/// <remarks>The runner's Check count (27 on the shipped fixture) = the test count, 1:1; the per-FIRE-line check ids are built from the fixture at registration. The shared run lives in TT4cs6.RceRun. The engine is spawned. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_RCE1.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6V166Rce1Test = class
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
    procedure T4cs6Rce1_Check(const pId: string);
  end;

implementation

// positive-control: hardcoded-crypto-key
// positive-control: raise-in-except-without-inner
// positive-control: regex-redos-literal

uses
  DLT.T4cs6.Common;

const
  FIXTURE = 'tests\fixtures\v166\rce1';

function Rules: TArray<TRceRule>;
begin
  Result:= [TRceRule.Make('hardcoded-crypto-key', 'security', 'warning', False),
    TRceRule.Make('raise-in-except-without-inner', 'bug-patterns', 'hint', True),
    TRceRule.Make('regex-redos-literal', 'security', 'warning', False)];
end;

procedure TDLT4cs6V166Rce1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT4cs6.RceRun(FRec, 't4cs6rce1', FIXTURE, Rules, True);
end;

procedure TDLT4cs6V166Rce1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6V166Rce1Test.T4cs6Rce1_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: hardcoded-crypto-key
// positive-control: raise-in-except-without-inner
// positive-control: regex-redos-literal

initialization
  TC4Registry.Add('T4cs6Rce1_Check', TT4cs6.RceIds(FIXTURE, Rules, True));  // dl:ok heavy-initialization@85b1 -- REVIEWED 2026-12-07 LINT168: DUnitX fixture registration: the initialization section reads the runner fixture once to build the expected-result registry, this is test code that only the DLTester1 runner links
  TDUnitX.RegisterTestFixture(TDLT4cs6V166Rce1Test);

end.
