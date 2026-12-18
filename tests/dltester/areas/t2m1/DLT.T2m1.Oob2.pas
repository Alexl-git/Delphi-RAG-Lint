unit DLT.T2m1.Oob2;

/// <summary>Twin of run_v156_OOB2.ps1: dunitx-attribute-hygiene (needs the index, ON) and variant-in-loop (OFF by default) against FIRE markers of tests\fixtures\v156\OOB2.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_OOB2.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Oob2Test = class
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
    procedure M1Oob2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T2m1.Fire;

const
  HygieneFires = 6;
  VariantFires = 4;

// positive-control: dunitx-attribute-hygiene
// positive-control: variant-in-loop
procedure TDLT2m1Oob2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT2mFire.Run(FRec, 't2moob2', 'tests\fixtures\v156\OOB2', ['dunitx-attribute-hygiene', 'variant-in-loop'], ['dunitx-attribute-hygiene'], ['variant-in-loop'], 3, True, True, True, True, [HygieneFires, VariantFires]);
end;

procedure TDLT2m1Oob2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Oob2Test.M1Oob2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids of the fixture, in the order the runner prints its checks (one fires id per FIRE line).</summary>
function M1Oob2CheckIds: TArray<string>;
begin
  Result:= ['dunitx-attribute-hygiene controls'];
  Result:= Result + TTwinKit.FireIds('dunitx-attribute-hygiene fires', HygieneFires) + ['dunitx-attribute-hygiene silent', 'dunitx-attribute-hygiene once', 'variant-in-loop controls'] + TTwinKit.FireIds('variant-in-loop fires', VariantFires) + ['variant-in-loop silent', 'variant-in-loop once', 'dunitx-attribute-hygiene no index', 'variant-in-loop no index', 'dunitx-attribute-hygiene default', 'variant-in-loop default', 'variant-in-loop enable'];
end;

initialization
  TC4Registry.Add('M1Oob2Check', M1Oob2CheckIds);
  TDUnitX.RegisterTestFixture(TDLT2m1Oob2Test);

end.