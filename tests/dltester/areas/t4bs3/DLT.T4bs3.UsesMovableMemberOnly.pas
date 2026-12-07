unit DLT.T4bs3.UsesMovableMemberOnly;

/// <summary>Twin of run_uses_movable_member_only.ps1: uses-movable-to-implementation must not fire on a unit the file reaches ONLY through a member of one of its types (uA.pas:6 uK); unused-unit-in-uses owns that entry; positive controls uP.pas:6 and uQ.pas:6 still fire.</summary>
/// <remarks>Same 6 checks as the runner (one test per Check line). Fixture tests\lint-project\uses-movable-member-only is copied into the scratch folder and indexed there (fx.sqlite beside it). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_movable_member_only.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs3')]
  TDLT4bs3UsesMovableMemberOnlyTest = class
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
    procedure T1UsesMovableMemberOnlyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs3.Common;

procedure TDLT4bs3UsesMovableMemberOnlyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs3umo');
  try
    Fx.CopyFixture('tests\lint-project\uses-movable-member-only', 'fx');
    var Rule: string:= 'uses-movable-to-implementation';
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]).ExitCode = 0);
    var F: TArray<TT4bFind>:= TT4b.LintAll(Fx, Fx.Db, Rule);
    var U: TArray<TT4bFind>:= TT4b.LintAll(Fx, Fx.Db, 'unused-unit-in-uses');
    FRec.Add('member-only: uK on uA.pas:6 is NOT movable', Length(TT4b.AtLine(F, 'uA.pas', 6)) = 0);
    FRec.Add('member-only: unused-unit-in-uses owns uA.pas:6', Length(TT4b.AtLine(U, 'uA.pas', 6)) = 1);
    FRec.Add('positive: uK on uP.pas:6 is movable (TK named in the implementation)', Length(TT4b.AtLine(F, 'uP.pas', 6)) = 1);
    FRec.Add('positive: uH on uQ.pas:6 is movable (helper member needs the unit in scope)', Length(TT4b.AtLine(F, 'uQ.pas', 6)) = 1);
    FRec.Add('exactly two movable findings', Length(F) = 2, 'count=' + IntToStr(Length(F)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs3UsesMovableMemberOnlyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs3UsesMovableMemberOnlyTest.T1UsesMovableMemberOnlyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesMovableMemberOnlyCheck', ['index exits 0',
    'member-only: uK on uA.pas:6 is NOT movable',
    'member-only: unused-unit-in-uses owns uA.pas:6',
    'positive: uK on uP.pas:6 is movable (TK named in the implementation)',
    'positive: uH on uQ.pas:6 is movable (helper member needs the unit in scope)',
    'exactly two movable findings']);
  TDUnitX.RegisterTestFixture(TDLT4bs3UsesMovableMemberOnlyTest);

end.