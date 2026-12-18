unit DLT.T4bs6.Rcg1Rules;

/// <summary>Twin of run_v167_RCG1_rules.ps1 (DTEST4B slice 6, 1.68): RC-G1 (PLAN-RULES-167 P2.1): seven rules (class-too-large, routine-nesting-depth, ctor-dtor-name, dpr-declares-routine ON by default since 1.67; grouped-declaration, legacy-object-type, type-alias-not-distinct OFF) -- FIRE lines report and nothing else, plain lint ON / OFF, near rules silent on every FIRE line, a library root stays silent, the rules --json catalog rows.</summary>
/// <remarks>Same 88 checks as the runner (one test per Check line); the case table and the per-rule logic live in DLT.T4bs6.Rcg. Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category t4bs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_RCG1_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs6')]
  TDLT4bs6Rcg1RulesTest = class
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
    procedure T1Rcg1RulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T4bs6.Rcg;

procedure TDLT4bs6Rcg1RulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs6rcg1');
  try
    var Cases: TArray<TRcgCase>:= [
      TT6Rcg.Mk('class-too-large', 'tests\fixtures\v167\rcg1\ClassSize.pas', 'tests\fixtures\v167\rcg1\ClassSize.config.json', 'complexity', 'info', 2, True,
        ['god-class', 'method-too-long', 'unit-too-large', 'too-many-children', 'high-response'], '{ "thresholds": { "class-too-large": 60 } }',
        '{ "enabled": ["class-too-large", "god-class", "method-too-long", "unit-too-large", "too-many-children", "high-response"], "thresholds": { "class-too-large": 60 } }'),
      TT6Rcg.Mk('routine-nesting-depth', 'tests\fixtures\v167\rcg1\Nesting.pas', 'tests\fixtures\v167\rcg1\Nesting.config.json', 'complexity', 'info', 2, True,
        ['deep-nesting', 'address-of-nested-routine'], '', '{ "enabled": ["routine-nesting-depth", "deep-nesting", "address-of-nested-routine"] }'),
      TT6Rcg.Mk('ctor-dtor-name', 'tests\lint\ctor-dtor-name.pas', '', 'naming', 'info', 0, True, ['method-pascalcase'], '', ''),
      TT6Rcg.Mk('grouped-declaration', 'tests\lint\grouped-declaration.pas', '', 'structure', 'hint', 0, False, [], '', ''),
      TT6Rcg.Mk('legacy-object-type', 'tests\lint\legacy-object-type.pas', '', 'modernize', 'hint', 0, False, [], '', ''),
      TT6Rcg.Mk('type-alias-not-distinct', 'tests\lint\type-alias-not-distinct.pas', '', 'structure', 'hint', 0, False, [], '', ''),
      TT6Rcg.Mk('dpr-declares-routine', 'tests\lint\dpr-declares-routine.dpr', '', 'structure', 'hint', 0, True, ['empty-procedure-body', 'mutable-global-variable-NOTHERE'], '', '')];
    TT6Rcg.Cases(FRec, Fx, Cases, False, False);
    // a library root stays silent for dpr-declares-routine (near-miss, G1.3)
    var LibCfg: string:= TT6Rcg.Cfg(Fx, 'lib.json', '{ "enabled": ["dpr-declares-routine"] }');
    var Lib: TArray<Integer>:= TT6Rcg.LinesOf(TT6Rcg.Findings(Fx, TDLPaths.Repo('tests\lint\dpr-declares-routine-library.dpr'), LibCfg), 'dpr-declares-routine');
    FRec.Add('library root exporting a routine: dpr-declares-routine silent', Length(Lib) = 0, '(got ' + IntToStr(Length(Lib)) + ')');
    TT6Rcg.Catalog(FRec, Fx, Cases, False);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs6Rcg1RulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs6Rcg1RulesTest.T1Rcg1RulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: class-too-large
// positive-control: routine-nesting-depth

initialization
  TC4Registry.Add('T1Rcg1RulesCheck', [
    'fires ClassSize L6',
    'fires ClassSize L26',
    'fires ClassSize L84',
    'fires ClassSize L98',
    'class-too-large silent elsewhere in ClassSize (4 FIRE line(s))',
    'class-too-large has firing controls (4 >= 2)',
    'class-too-large ON by default (1.67 DEFAULTS167): a plain lint reports exactly the FIRE lines',
    'class-too-large plain lint at the shipped threshold reports 0 (the fixture is below it)',
    'overlap class-too-large L6: near rules silent (others: none)',
    'overlap class-too-large L26: near rules silent (others: none)',
    'overlap class-too-large L84: near rules silent (others: none)',
    'overlap class-too-large L98: near rules silent (others: none)',
    'fires Nesting L19',
    'fires Nesting L32',
    'routine-nesting-depth silent elsewhere in Nesting (2 FIRE line(s))',
    'routine-nesting-depth has firing controls (2 >= 2)',
    'routine-nesting-depth ON by default (1.67 DEFAULTS167): a plain lint reports exactly the FIRE lines',
    'overlap routine-nesting-depth L19: near rules silent (others: none)',
    'overlap routine-nesting-depth L32: near rules silent (others: none)',
    'fires ctor-dtor-name L8',
    'fires ctor-dtor-name L9',
    'fires ctor-dtor-name L16',
    'fires ctor-dtor-name L17',
    'ctor-dtor-name silent elsewhere in ctor-dtor-name (4 FIRE line(s))',
    'near-miss ctor-dtor-name L10 silent',
    'near-miss ctor-dtor-name L11 silent',
    'near-miss ctor-dtor-name L12 silent',
    'near-miss ctor-dtor-name L21 silent',
    'near-miss ctor-dtor-name L22 silent',
    'near-miss ctor-dtor-name L27 silent',
    'near-miss ctor-dtor-name L31 silent',
    'ctor-dtor-name has firing controls (4 >= 1)',
    'ctor-dtor-name ON by default (1.67 DEFAULTS167): a plain lint reports exactly the FIRE lines',
    'overlap ctor-dtor-name L8: near rules silent (others: none)',
    'overlap ctor-dtor-name L9: near rules silent (others: none)',
    'overlap ctor-dtor-name L16: near rules silent (others: none)',
    'overlap ctor-dtor-name L17: near rules silent (others: destructor-without-override)',
    'fires grouped-declaration L8',
    'fires grouped-declaration L12',
    'fires grouped-declaration L17',
    'fires grouped-declaration L19',
    'grouped-declaration silent elsewhere in grouped-declaration (4 FIRE line(s))',
    'near-miss grouped-declaration L9 silent',
    'near-miss grouped-declaration L13 silent',
    'near-miss grouped-declaration L20 silent',
    'near-miss grouped-declaration L28 silent',
    'near-miss grouped-declaration L30 silent',
    'grouped-declaration has firing controls (4 >= 1)',
    'grouped-declaration OFF by default: a plain lint reports 0',
    'overlap grouped-declaration L8: near rules silent (others: none)',
    'overlap grouped-declaration L12: near rules silent (others: none)',
    'overlap grouped-declaration L17: near rules silent (others: none)',
    'overlap grouped-declaration L19: near rules silent (others: none)',
    'fires legacy-object-type L6',
    'legacy-object-type silent elsewhere in legacy-object-type (1 FIRE line(s))',
    'near-miss legacy-object-type L10 silent',
    'near-miss legacy-object-type L14 silent',
    'near-miss legacy-object-type L15 silent',
    'legacy-object-type has firing controls (1 >= 1)',
    'legacy-object-type OFF by default: a plain lint reports 0',
    'overlap legacy-object-type L6: near rules silent (others: none)',
    'fires type-alias-not-distinct L12',
    'fires type-alias-not-distinct L13',
    'type-alias-not-distinct silent elsewhere in type-alias-not-distinct (2 FIRE line(s))',
    'near-miss type-alias-not-distinct L14 silent',
    'near-miss type-alias-not-distinct L15 silent',
    'near-miss type-alias-not-distinct L16 silent',
    'near-miss type-alias-not-distinct L17 silent',
    'near-miss type-alias-not-distinct L18 silent',
    'near-miss type-alias-not-distinct L19 silent',
    'type-alias-not-distinct has firing controls (2 >= 1)',
    'type-alias-not-distinct OFF by default: a plain lint reports 0',
    'overlap type-alias-not-distinct L12: near rules silent (others: none)',
    'overlap type-alias-not-distinct L13: near rules silent (others: none)',
    'fires dpr-declares-routine L8',
    'dpr-declares-routine silent elsewhere in dpr-declares-routine (1 FIRE line(s))',
    'near-miss dpr-declares-routine L9 silent',
    'dpr-declares-routine has firing controls (1 >= 1)',
    'dpr-declares-routine ON by default (1.67 DEFAULTS167): a plain lint reports exactly the FIRE lines',
    'overlap dpr-declares-routine L8: near rules silent (others: none)',
    'library root exporting a routine: dpr-declares-routine silent',
    'rules lists class-too-large (complexity, info, enabled=true)',
    'rules lists routine-nesting-depth (complexity, info, enabled=true)',
    'rules lists ctor-dtor-name (naming, info, enabled=true)',
    'rules lists grouped-declaration (structure, hint, enabled=false)',
    'rules lists legacy-object-type (modernize, hint, enabled=false)',
    'rules lists type-alias-not-distinct (structure, hint, enabled=false)',
    'rules lists dpr-declares-routine (structure, hint, enabled=true)']);
  TDUnitX.RegisterTestFixture(TDLT4bs6Rcg1RulesTest);

end.