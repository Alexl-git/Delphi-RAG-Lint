unit DLT.T5bs2.ManagedClass;

/// <summary>Twin of run_managed_class.ps1: an I-prefixed class is unmanaged: the store-backed check-ast finds used-before-assignment, the store-free heuristic does not.</summary>
/// <remarks>One test per Check of the runner. The engine is SPAWNED (TT3.Go); the fixtures stay in the runner folder (read via TDLPaths.Repo). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_managed_class.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2ManagedClassTest = class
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
    procedure T1ManagedClassCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

procedure TDLT5bs2ManagedClassTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2managedclass');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\managed-class', 'src');
    var Pas: string:= Fx.P('src\managedclass.pas');
    var NoStore: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint', Pas]), 'used-before-assignment');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var WithStore: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['check-ast', Pas, '--db', Fx.Db]), 'used-before-assignment');
    FRec.Add('store resolves I-prefixed class: precise used-before the heuristic missed', (Length(NoStore) = 0) and (Length(WithStore) >= 1),
      'store-free=' + IntToStr(Length(NoStore)) + ' store-backed=' + IntToStr(Length(WithStore)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2ManagedClassTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2ManagedClassTest.T1ManagedClassCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ManagedClassCheck', ['store resolves I-prefixed class: precise used-before the heuristic missed']);
  TDUnitX.RegisterTestFixture(TDLT5bs2ManagedClassTest);

end.
