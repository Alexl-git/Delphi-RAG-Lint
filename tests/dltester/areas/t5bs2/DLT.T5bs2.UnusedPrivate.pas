unit DLT.T5bs2.UnusedPrivate;

/// <summary>Twin of run_unused_private.ps1: unused-private-member fires for the unused private method and field but not for a public method or property accessors / backing field; unused-unit-in-uses fires for helper and helper2 but not for producer.</summary>
/// <remarks>The runner prints ONE verdict built from 9 named flags; the twin has one test per flag (same names). The engine is SPAWNED (TT3.Go). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_private.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2UnusedPrivateTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per named flag of the runner's verdict.</summary>
    /// <param name="pId">Flag name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnusedPrivateCheck(const pId: string);
  end;

implementation

uses
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

procedure TDLT5bs2UnusedPrivateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2unusedpriv');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\unused-private', 'src', True);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var F: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db]);
    var Priv: TArray<TTwinFind>:= TT5.OfRule(F, 'unused-private-member');
    var UsesF: TArray<TTwinFind>:= TT5.OfRule(F, 'unused-unit-in-uses');
    FRec.Add('hasUnusedMethod', TT5.CountLike(Priv, '*UnusedPrivateMethod*') > 0);
    FRec.Add('hasUnusedField', TT5.CountLike(Priv, '*FUnusedField*') > 0);
    FRec.Add('noPublicFP', TT5.CountLike(Priv, '*UsedPublicMethod*') = 0);
    FRec.Add('hasUnusedHelper', TT5.CountLike(UsesF, '*''helper''*') > 0);
    FRec.Add('hasUnusedHelper2', TT5.CountLike(UsesF, '*''helper2''*') > 0);
    FRec.Add('noProducerFP', TT5.CountLike(UsesF, '*''producer''*') = 0);
    FRec.Add('noGetCountFP', TT5.CountLike(Priv, '*GetCount*') = 0);
    FRec.Add('noSetCountFP', TT5.CountLike(Priv, '*SetCount*') = 0);
    FRec.Add('noFCountFP', TT5.CountLike(Priv, '*FCount*') = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2UnusedPrivateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2UnusedPrivateTest.T1UnusedPrivateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedPrivateCheck', ['hasUnusedMethod', 'hasUnusedField', 'noPublicFP', 'hasUnusedHelper', 'hasUnusedHelper2', 'noProducerFP', 'noGetCountFP', 'noSetCountFP', 'noFCountFP']);
  TDUnitX.RegisterTestFixture(TDLT5bs2UnusedPrivateTest);

end.
