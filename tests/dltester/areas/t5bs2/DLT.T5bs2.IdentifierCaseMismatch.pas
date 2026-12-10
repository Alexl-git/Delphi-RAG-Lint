unit DLT.T5bs2.IdentifierCaseMismatch;

/// <summary>Twin of run_identifier_case_mismatch_refs.ps1: the store half of identifier-case-mismatch: RUN 1 fires exactly on the TRIGGER lines, RUN 2 (plain lint-all) shows the rule ships OFF.</summary>
/// <remarks>One test per Check of the runner. The engine is SPAWNED (TT3.Go); the fixtures stay in the runner folder (read via TDLPaths.Repo). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_identifier_case_mismatch_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2IdentifierCaseMismatchTest = class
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
    procedure T1IdentifierCaseMismatchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

procedure TDLT5bs2IdentifierCaseMismatchTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2identifiercasemismatch');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\identifier-case-mismatch', 'src');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Use: string:= Fx.P('src\uIcmUse.pas');
    var Hits: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', Fx.Db, '--rule', 'identifier-case-mismatch']), 'identifier-case-mismatch');
    var Want: TArray<Integer>:= TT5.Sorted([TT5.LineOf(Use, 'TRIGGER-LOWER'), TT5.LineOf(Use, 'TRIGGER-UPPER'), TT5.LineOf(Use, 'TRIGGER-PROPERTY'), TT5.LineOf(Use, 'TRIGGER-FUNCTION')]);
    FRec.Add('RUN 1 exactly the TRIGGER lines fire', TT5.Show(Hits) = TT5.Show(Want), 'got [' + TT5.Show(Hits) + '] want [' + TT5.Show(Want) + ']');
    var Off: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', Fx.Db]), 'identifier-case-mismatch');
    FRec.Add('RUN 2 plain lint-all: the rule ships OFF', Length(Off) = 0, IntToStr(Length(Off)) + ' finding(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2IdentifierCaseMismatchTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2IdentifierCaseMismatchTest.T1IdentifierCaseMismatchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IdentifierCaseMismatchCheck', ['RUN 1 exactly the TRIGGER lines fire', 'RUN 2 plain lint-all: the rule ships OFF']);
  TDUnitX.RegisterTestFixture(TDLT5bs2IdentifierCaseMismatchTest);

end.
