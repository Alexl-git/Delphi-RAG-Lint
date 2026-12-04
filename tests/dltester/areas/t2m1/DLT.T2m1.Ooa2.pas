unit DLT.T2m1.Ooa2;

/// <summary>Twin of run_v156_OOA2.ps1: abstract-method-not-overridden and handler-type-never-raised against FIRE markers of tests\fixtures\v156\OOA2 (both need the index, both ON by default).</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_OOA2.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Ooa2Test = class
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
    procedure M1Ooa2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2m1.Common,
  DLT.T2m1.Fire;

procedure TDLT2m1Ooa2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT2mFire.Run(FRec, 't2mooa2', 'tests\fixtures\v156\OOA2', ['abstract-method-not-overridden', 'handler-type-never-raised'], ['abstract-method-not-overridden', 'handler-type-never-raised'], [], 2, False, True, True, True);
end;

procedure TDLT2m1Ooa2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Ooa2Test.M1Ooa2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1Ooa2Check', ['abstract-method-not-overridden controls', 'abstract-method-not-overridden fires', 'abstract-method-not-overridden silent', 'abstract-method-not-overridden once', 'handler-type-never-raised controls', 'handler-type-never-raised fires', 'handler-type-never-raised silent', 'handler-type-never-raised once', 'abstract-method-not-overridden no index', 'handler-type-never-raised no index', 'abstract-method-not-overridden default', 'handler-type-never-raised default']);
  TDUnitX.RegisterTestFixture(TDLT2m1Ooa2Test);

end.