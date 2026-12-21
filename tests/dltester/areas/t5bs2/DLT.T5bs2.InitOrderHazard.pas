unit DLT.T5bs2.InitOrderHazard;
// positive-control: init-order-hazard

/// <summary>Twin of run_init_order_hazard.ps1: the init-order-hazard project rule: the computed .dpr order decides (RUN 1..4).</summary>
/// <remarks>One test per Check of the runner. The engine is SPAWNED (TT3.Go); the fixtures stay in the runner folder (read via TDLPaths.Repo). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_init_order_hazard.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2InitOrderHazardTest = class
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
    procedure T1InitOrderHazardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

procedure TDLT5bs2InitOrderHazardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2initorderhazard');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\init-order-hazard', 'a', True);
    var DbA: string:= Fx.P('a.sqlite');
    TT3.Go(Fx, ['index', Fx.P('a'), '--db', DbA]);
    var All: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', DbA, '--rule', 'init-order-hazard']);
    var Hits: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in All do
      if F.Rule = 'init-order-hazard' then
        Hits:= Hits + [F];
    var Second: string:= Fx.P('a\uIohSecond.pas');
    var Lines: TArray<Integer>:= TT5.RuleLines(Hits, 'init-order-hazard', 'uIohSecond.pas');
    var Want: TArray<Integer>:= TT5.Sorted([TT5.LineOf(Second, 'TRIGGER-CALL'), TT5.LineOf(Second, 'TRIGGER-DIRECT'), TT5.LineOf(Second, 'TRIGGER-NEW')]);
    FRec.Add('RUN 1 exactly the TRIGGER lines fire in uIohSecond', TT5.Show(Lines) = TT5.Show(Want), 'got [' + TT5.Show(Lines) + '] want [' + TT5.Show(Want) + ']');
    FRec.Add('RUN 1 uIohFirst reads uIohSecond safely (CONTROL-SAFE)', Length(TT5.RuleLines(Hits, 'init-order-hazard', 'uIohFirst.pas')) = 0);
    var Named: Integer:= 0;
    for var F: TTwinFind in Hits do
      if F.Msg.Contains('GFirst') and F.Msg.Contains('fxIoh.dpr') then
        Inc(Named);
    FRec.Add('RUN 1 the message names the program and the variable', Named = 1, IntToStr(Named));
    var Off: Integer:= Length(TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', DbA]), 'init-order-hazard'));
    FRec.Add('RUN 2 plain lint-all: the rule ships ON', (Off = Length(Hits)) and (Length(Hits) > 0), IntToStr(Off) + ' finding(s)');

    TT5.CopySrc(Fx, 'tests\lint-project\init-order-hazard', 'b', True);
    var DprB: string:= Fx.P('b\fxIoh.dpr');
    var T: string:= TFile.ReadAllText(DprB, TEncoding.ASCII);
    T:= T.Replace('  uIohFirst in ''uIohFirst.pas'',' + #13#10 + '  uIohSecond in ''uIohSecond.pas'',', '  uIohSecond in ''uIohSecond.pas'',' + #13#10 + '  uIohFirst in ''uIohFirst.pas'',');
    TFile.WriteAllText(DprB, T, TEncoding.ASCII);
    var DbB: string:= Fx.P('b.sqlite');
    TT3.Go(Fx, ['index', Fx.P('b'), '--db', DbB]);
    var Flip: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', DbB, '--rule', 'init-order-hazard']);
    FRec.Add('RUN 3 the other .dpr order: uIohSecond is silent', Length(TT5.RuleLines(Flip, 'init-order-hazard', 'uIohSecond.pas')) = 0, IntToStr(Length(Flip)) + ' total');
    var OnFirst: Integer:= 0;
    for var F: TTwinFind in Flip do
      if (F.Rule = 'init-order-hazard') and SameText(F.FileName, 'uIohFirst.pas') and F.Msg.Contains('GSecond') then
        Inc(OnFirst);
    FRec.Add('RUN 3 the other .dpr order: uIohFirst now fires on GSecond', OnFirst = 1, IntToStr(OnFirst));

    TT5.CopySrc(Fx, 'tests\lint-project\init-order-hazard', 'c');
    var DbC: string:= Fx.P('c.sqlite');
    TT3.Go(Fx, ['index', Fx.P('c'), '--db', DbC]);
    var None: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['lint-all', '--db', DbC, '--rule', 'init-order-hazard']), 'init-order-hazard');
    FRec.Add('RUN 4 no .dpr: no order, no finding', Length(None) = 0, IntToStr(Length(None)) + ' finding(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2InitOrderHazardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2InitOrderHazardTest.T1InitOrderHazardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InitOrderHazardCheck', ['RUN 1 exactly the TRIGGER lines fire in uIohSecond', 'RUN 1 uIohFirst reads uIohSecond safely (CONTROL-SAFE)', 'RUN 1 the message names the program and the variable', 'RUN 2 plain lint-all: the rule ships ON', 'RUN 3 the other .dpr order: uIohSecond is silent', 'RUN 3 the other .dpr order: uIohFirst now fires on GSecond', 'RUN 4 no .dpr: no order, no finding']);
  TDUnitX.RegisterTestFixture(TDLT5bs2InitOrderHazardTest);

end.
