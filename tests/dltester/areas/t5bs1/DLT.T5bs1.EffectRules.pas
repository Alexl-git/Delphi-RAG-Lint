unit DLT.T5bs1.EffectRules;

/// <summary>Twin of tests\lint-project\effect-rules\run_effect_rules.ps1: the store-backed effect rules side-effect-in-short-circuit (OFF by default), property-getter-with-effect, ui-access-in-thread-transitive and effect-free-in-loop-invariant (ON by default): per rule exactly its TRIGGER lines fire (bare and enabled), none of its CONTROL lines, and the message carries the witness.</summary>
/// <remarks>The runner prints ONE verdict (no Check lines); the twin splits it into 5 tests: the SC-OFF / non-vacuity gate and one per rule (all of that rule's conditions). Fixtures *.pas are copied to a scratch folder (the runner indexed its own folder). Spawned engine; two lint-all runs. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_effect_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1EffectRulesTest = class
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
    procedure T1EffectRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  PREFIXES: array[0..3] of string = ('SC', 'PG', 'UT', 'LI');
  RULE_IDS: array[0..3] of string = ('side-effect-in-short-circuit', 'property-getter-with-effect', 'ui-access-in-thread-transitive', 'effect-free-in-loop-invariant');
  ID_GATE = 'side-effect-in-short-circuit OFF by default and run 1 is real';

/// <summary>"file|line" keys of every line of the staged *.pas files matching a pattern (file name lower-case).</summary>
function Marks(pFx: TC4Fx; const pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(pFx.P('src'), '*.pas') do
    for var L: Integer in TT5.Marks(TFile.ReadAllText(F, TEncoding.ASCII), pPattern) do
      Result:= Result + [ExtractFileName(F).ToLower + '|' + IntToStr(L)];
end;

/// <summary>"file|line" keys of the findings of one rule.</summary>
function Keys(const pAll: TArray<TTwinFind>; const pRule: string): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F.FileName.ToLower + '|' + IntToStr(F.Line)];
end;

procedure TDLT5bs1EffectRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1effect');
  try
    TT5.Stage(Fx, 'tests\lint-project\effect-rules', 'src');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var F0: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.Db]);
    var Off: Integer:= Length(TT5.OfRule(F0, RULE_IDS[0]));
    FRec.Add(ID_GATE, (Off = 0) and (Length(F0) > 0), 'off=' + IntToStr(Off) + ' total=' + IntToStr(Length(F0)));
    var F: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.Db, '--enable', string.Join(',', RULE_IDS)]);
    for var I: Integer:= 0 to High(PREFIXES) do
    begin
      var P: string:= PREFIXES[I];
      var Id: string:= RULE_IDS[I];
      var A: TArray<TTwinFind>:= TT5.OfRule(F, Id);
      var Got: TArray<string>:= Keys(F, Id);
      var Trig: TArray<string>:= Marks(Fx, P + '-TRIGGER-\d+');
      var Ctl: TArray<string>:= Marks(Fx, P + '-CONTROL-\d+');
      var Miss: Integer:= 0;
      var Hit: Integer:= 0;
      var Xtra: Integer:= 0;
      for var T: string in Trig do
        if not TTwinKit.Has(Got, T) then
          Inc(Miss);
      for var C: string in Ctl do
        if TTwinKit.Has(Got, C) then
          Inc(Hit);
      for var G: string in Got do
        if not TTwinKit.Has(Trig, G) then
          Inc(Xtra);
      var MsgOk: Boolean:= True;
      for var X: TTwinFind in A do
        case I of
          0: MsgOk:= MsgOk and TT5.Like(X.Msg, '*effect_summary*');  // dl:ok case-magic-numbers@685e -- REVIEWED 2026-12-07 DTEST5B: case label copied from the old runner check
          1: MsgOk:= MsgOk and TT5.Like(X.Msg, '*Get*');  // dl:ok case-magic-numbers@cabc -- REVIEWED 2026-12-07 DTEST5B: case label copied from the old runner check
          2: MsgOk:= MsgOk and TT5.Like(X.Msg, '*->*') and TT5.Like(X.Msg, '*ShowText*');  // dl:ok case-magic-numbers@a28e -- REVIEWED 2026-12-07 DTEST5B: case label copied from the old runner check
        else
          MsgOk:= MsgOk and TT5.Like(X.Msg, '*effect-free*') and TT5.Like(X.Msg, '*before the loop*');
        end;
      var B: TArray<string>:= Keys(F0, Id);
      var BareOk: Boolean:= True;
      if I = 0 then
        BareOk:= Length(B) = 0
      else
      begin
        for var T: string in Trig do
          if not TTwinKit.Has(B, T) then
            BareOk:= False;
        for var X: string in B do
          if not TTwinKit.Has(Trig, X) then
            BareOk:= False;
      end;
      FRec.Add(Id, BareOk and (Length(Trig) > 0) and (Length(Ctl) > 0) and (Miss = 0) and (Hit = 0) and (Xtra = 0) and MsgOk,  // dl:ok boolean-expression-complexity@997e -- REVIEWED 2026-12-07 DTEST5B: verbatim runner gate condition
        Format('triggers=%d controls=%d missing=%d controlsHit=%d extra=%d msg=%s bare=%s', [Length(Trig), Length(Ctl), Miss, Hit, Xtra, BoolToStr(MsgOk, True), BoolToStr(BareOk, True)]));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1EffectRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1EffectRulesTest.T1EffectRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EffectRulesCheck', [ID_GATE, RULE_IDS[0], RULE_IDS[1], RULE_IDS[2], RULE_IDS[3]]);
  TDUnitX.RegisterTestFixture(TDLT5bs1EffectRulesTest);

end.
