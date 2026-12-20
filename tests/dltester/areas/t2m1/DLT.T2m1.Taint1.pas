unit DLT.T2m1.Taint1;

/// <summary>Twin of run_v156_TAINT1.ps1: taint-deserialization, taint-html-output and taint-log over tests\lint-project\taint156 with the fixture config: positives by rule and line, negatives, taint-log OFF by default, no-source control and the catalogue.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_TAINT1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Taint1Test = class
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
    procedure M1Taint1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.Generics.Collections;

type
  /// <summary>One expected positive finding.</summary>
  TPos = record
    /// <summary>Rule id.</summary>
    Rule: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>Severity text.</summary>
    Sev: string;
  end;

const
  Wants: array[0..4] of TPos = (
    (Rule: 'taint-deserialization'; Line: 21; Sev: 'error'),
    (Rule: 'taint-deserialization'; Line: 26; Sev: 'error'),
    (Rule: 'taint-html-output'; Line: 46; Sev: 'error'),
    (Rule: 'taint-html-output'; Line: 56; Sev: 'error'),
    (Rule: 'taint-log'; Line: 66; Sev: 'warning'));
  Negs: array[0..5] of Integer = (36, 41, 51, 61, 71, 76);
procedure TDLT2m1Taint1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mtaint1');
  try
    Fx.CopyFixture('tests\lint-project\taint156', 'fx');
    var Cfg: string:= Fx.P('fx\taint156.config.json');
    Fx.Put('nosrc.json', '{"taint":{"sources":[],"sinks":[{"id":"t156-deser","rule":"taint-deserialization","name":"ReadComponentText","kind":"call","args":[0]}]}}');
    TTwinKit.Eng(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]);
    var Common: TArray<string>:= ['lint-all', '--db', Fx.Db, '--quiet'];
    var All: TArray<TTwinFind>:= TTwinKit.RulePrefix(TTwinKit.Lint(Fx, Common + ['--config', Cfg, '--enable', 'taint-log']), 'taint-');
    for var P: TPos in Wants do
    begin
      var H: TArray<TTwinFind>:= TTwinKit.At(All, P.Rule, P.Line);
      FRec.Add('positive ' + P.Rule + ' ' + IntToStr(P.Line), Length(H) = 1, 'got ' + IntToStr(Length(H)));
      FRec.Add('severity ' + P.Rule + ' ' + IntToStr(P.Line), (Length(H) = 1) and (H[0].Severity = P.Sev), 'got ' + (if Length(H) = 1 then H[0].Severity else 'none'));
    end;
    for var Ln: Integer in Negs do
    begin
      var N: Integer:= 0;
      for var F: TTwinFind in All do
        if F.Line = Ln then
          Inc(N);
      FRec.Add('negative line ' + IntToStr(Ln), N = 0, 'a finding fired');
    end;
    FRec.Add('exactly the five positives', Length(All) = 5, 'got ' + IntToStr(Length(All)));  // dl:ok magic-literal@50fd -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    var Def: TArray<TTwinFind>:= TTwinKit.RulePrefix(TTwinKit.Lint(Fx, Common + ['--config', Cfg]), 'taint-');
    FRec.Add('taint-log is OFF by default', Length(TTwinKit.At(Def, 'taint-log', Wants[4].Line)) = 0, 'fired without --enable');
    FRec.Add('default run keeps the two ON rules', Length(Def) = 4, 'got ' + IntToStr(Length(Def)));  // dl:ok magic-literal@f3f1 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    var Ctl: TArray<TTwinFind>:= TTwinKit.RulePrefix(TTwinKit.Lint(Fx, Common + ['--config', Fx.P('nosrc.json')]), 'taint-');
    FRec.Add('positive control no sources', Length(Ctl) = 0, 'got ' + IntToStr(Length(Ctl)));
    var Cat: string:= TTwinKit.Eng(Fx, ['rules', '--json']).StdOut;
    FRec.Add('rule listed taint-deserialization', Cat.Contains('taint-deserialization'), 'missing');
    FRec.Add('rule listed taint-html-output', Cat.Contains('taint-html-output'), 'missing');
    FRec.Add('rule listed taint-log', Cat.Contains('taint-log'), 'missing');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1Taint1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Taint1Test.M1Taint1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v156_TAINT1.ps1 was retired (1.71 POSCTLRETIRE).
// positive-control: taint-deserialization
// positive-control: taint-html-output
// positive-control: taint-log

initialization
  TC4Registry.Add('M1Taint1Check', ['positive taint-deserialization 21', 'severity taint-deserialization 21', 'positive taint-deserialization 26', 'severity taint-deserialization 26', 'positive taint-html-output 46', 'severity taint-html-output 46', 'positive taint-html-output 56', 'severity taint-html-output 56', 'positive taint-log 66', 'severity taint-log 66', 'negative line 36', 'negative line 41', 'negative line 51', 'negative line 61', 'negative line 71', 'negative line 76', 'exactly the five positives', 'taint-log is OFF by default', 'default run keeps the two ON rules', 'positive control no sources', 'rule listed taint-deserialization', 'rule listed taint-html-output', 'rule listed taint-log']);
  TDUnitX.RegisterTestFixture(TDLT2m1Taint1Test);

end.