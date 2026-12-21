unit DLT.T5bs1.AssertSideEffect;
// positive-control: assert-with-side-effect

/// <summary>Twin of tests\lint-project\assert-side-effect\run_assert_side_effect.ps1: the assert-with-side-effect project rule is OFF by default and, enabled, fires on exactly the five TRIGGER lines (with callee and witness in the message) and on none of the nine CONTROL lines.</summary>
/// <remarks>10 checks -> 10 tests (the runner's c0, c0b, c1..c7 with c5b). Fixture uAssertFx.pas is copied into a scratch folder (the runner indexed its own folder and wrote the DB beside it); line numbers are read from the TRIGGER-n / CONTROL-n markers. Spawned engine; two lint-all runs. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_assert_side_effect.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1AssertSideEffectTest = class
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
    procedure T1AssertSideEffectCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'assert-with-side-effect';

procedure TDLT5bs1AssertSideEffectTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1asserteffect');
  try
    TT5.Stage(Fx, 'tests\lint-project\assert-side-effect', 'src');
    var Txt: string:= Fx.Text('src\uAssertFx.pas');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var T1: Integer:= TT5.OneLine(Txt, 'TRIGGER-1');
    var T2: Integer:= TT5.OneLine(Txt, 'TRIGGER-2');
    var T3: Integer:= TT5.OneLine(Txt, 'TRIGGER-3');
    var T4: Integer:= TT5.OneLine(Txt, 'TRIGGER-4');
    var T5: Integer:= TT5.OneLine(Txt, 'TRIGGER-5');
    var Controls: TArray<Integer>:= nil;
    for var N: Integer:= 1 to 9 do  // dl:ok magic-literal@d802 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
      Controls:= Controls + [TT5.OneLine(Txt, 'CONTROL-' + IntToStr(N))];
    var F0: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.Db]);
    var Off: Integer:= Length(TT5.OfRule(F0, RULE));
    var F: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.Db, '--enable', RULE]);
    var A: TArray<TTwinFind>:= TT5.OfRule(F, RULE);
    var Lines: TArray<Integer>:= TT5.LinesOf(F, RULE);
    FRec.Add('c0 OFF by default', Off = 0, 'off=' + IntToStr(Off));
    FRec.Add('c0b run 1 is real (findings overall)', Length(F0) > 0);
    FRec.Add('c1 exactly five findings', Length(A) = 5, 'count=' + IntToStr(Length(A)));  // dl:ok magic-literal@fbbf -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    FRec.Add('c2 Pop with p0', TT5.Has(Lines, T1) and TT5.Like(TT5.MsgAt(A, T1), '*Pop*') and TT5.Like(TT5.MsgAt(A, T1), '*p0*'), TT5.MsgAt(A, T1));
    FRec.Add('c3 Bump with s', TT5.Has(Lines, T2) and TT5.Like(TT5.MsgAt(A, T2), '*Bump*') and TT5.Like(TT5.MsgAt(A, T2), '*''s''*'), TT5.MsgAt(A, T2));
    FRec.Add('c4 NextId with g', TT5.Has(Lines, T3) and TT5.Like(TT5.MsgAt(A, T3), '*NextId*') and TT5.Like(TT5.MsgAt(A, T3), '*''g''*'), TT5.MsgAt(A, T3));
    FRec.Add('c5 wrapped message argument', TT5.Has(Lines, T4) and TT5.Like(TT5.MsgAt(A, T4), '*Pop*'), TT5.MsgAt(A, T4));
    FRec.Add('c5b parenless call', TT5.Has(Lines, T5) and TT5.Like(TT5.MsgAt(A, T5), '*NextId*') and TT5.Like(TT5.MsgAt(A, T5), '*''g''*'), TT5.MsgAt(A, T5));
    FRec.Add('c6 witness names GNext', TT5.Like(TT5.MsgAt(A, T3), '*GNext*'), TT5.MsgAt(A, T3));
    var Hit: Integer:= 0;
    for var C: Integer in Controls do
      if TT5.Has(Lines, C) then
        Inc(Hit);
    FRec.Add('c7 controls silent', Hit = 0, 'controls hit=' + IntToStr(Hit));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1AssertSideEffectTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1AssertSideEffectTest.T1AssertSideEffectCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1AssertSideEffectCheck', ['c0 OFF by default', 'c0b run 1 is real (findings overall)', 'c1 exactly five findings', 'c2 Pop with p0', 'c3 Bump with s',
    'c4 NextId with g', 'c5 wrapped message argument', 'c5b parenless call', 'c6 witness names GNext', 'c7 controls silent']);
  TDUnitX.RegisterTestFixture(TDLT5bs1AssertSideEffectTest);

end.
