unit DLT.T2i1.Expr;

/// <summary>The six EXPR rules of 1.54 (duplicate-logical-operand, contradictory-condition, boolean-comparison-precedence, function-name-reads-itself, warnings-off-not-restored, homoglyph-identifier) fire on exactly the "// FIRE rule" lines of tests\fixtures\v154\EXPR plus a homoglyph unit written by the test (UTF-8 and a code-page copy); `rules --json` lists them; the tree rules need no index.</summary>
/// <remarks>Twin of tests\autotest\run_v154_EXPR.ps1. The per-line "fires" checks of the runner are folded into one check per rule, so 6 x 3 + 6 + 1 = 25 tests stand for the runner's Check lines. The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v154_EXPR.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1ExprTest = class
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
    procedure I1ExprCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2i1.Common;

const
  Rules: array[0..5] of string = ('duplicate-logical-operand', 'contradictory-condition', 'boolean-comparison-precedence',
    'function-name-reads-itself', 'warnings-off-not-restored', 'homoglyph-identifier');
  CyrillicO = Char($043E);
  CyrillicI = Char($0418);
  CyrillicM = Char($043C);
  CyrillicYa = Char($044F);
  GreekAlpha = Char($03B1);
  CodePageCyrillic = 1251;
  ContradictoryInLone = 5;

procedure TDLT2i1ExprTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2iexpr');
  try
    Fx.CopyFixture('tests\fixtures\v154\EXPR', 'src');
    var Src: string:= Fx.P('src');
    // the homoglyph fixture: Cyrillic o and Greek alpha inside Latin names, a whole Cyrillic word
    var Imya: string:= CyrillicI + CyrillicM + CyrillicYa;
    var Lines: TArray<string>:= ['unit Homo;', '', 'interface', '', 'implementation', '', 'procedure P;', 'var',
      '  C' + CyrillicO + 'unter: Integer; // FIRE homoglyph-identifier',
      '  ' + GreekAlpha + 'lpha: Integer; // FIRE homoglyph-identifier',
      '  Counter: Integer;',
      '  ' + Imya + ': Integer;',
      '  Edit_' + Imya + ': Integer;',
      'begin',
      '  Name := ''C' + CyrillicO + 'unter'';',
      '  // C' + CyrillicO + 'unter in a comment',
      '  Exit;', 'end;', '', 'end.'];
    TT2i.WriteUtf8(TPath.Combine(Src, 'Homo.pas'), string.Join(#13#10, Lines) + #13#10, False);
    // the same text in the Cyrillic code page: bytes >= $80 are letters of that page, not look-alikes
    var CpLines: TArray<string>:= ['unit HomoAnsi;', '', 'interface', '', 'implementation', '', 'procedure P;', 'var',
      '  C' + CyrillicO + 'unter: Integer;', 'begin', '  Exit;', 'end;', '', 'end.'];
    var CpEnc: TEncoding:= TEncoding.GetEncoding(CodePageCyrillic);
    try
      TFile.WriteAllText(TPath.Combine(Src, 'HomoAnsi.pas'), string.Join(#13#10, CpLines) + #13#10, CpEnc);
    finally
      CpEnc.Free;
    end;
    var Db: string:= Fx.P('p.sqlite');
    var Cfg: string:= Fx.P('cfg.json');
    Fx.Put('cfg.json', '{}');
    Fx.Index(Src, Db);
    for var Rule: string in Rules do
    begin
      var Want: TArray<string>:= TT2i.Wanted(Src, Rule);
      var Got: TArray<string>:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--rule', Rule]);
      FRec.Add(Rule + ':n', Length(Want) > 0, Rule + ' has no firing controls');
      var Missed: TArray<string>:= TT2i.Minus(Want, Got);
      FRec.Add(Rule + ':fires', Length(Missed) = 0, 'does not fire: ' + TT2i.Join(Missed));
      var Extra: TArray<string>:= TT2i.Minus(Got, Want);
      FRec.Add(Rule + ':silent', Length(Extra) = 0, Rule + ' fires elsewhere: ' + TT2i.Join(Extra));
    end;
    var RulesTxt: string:= TT2i.Eng(Fx, ['rules', '--json']).StdOut;
    for var Rule: string in Rules do
      FRec.Add('cat:' + Rule, RulesTxt.Contains('"' + Rule + '"'), 'rules does not list ' + Rule);
    var OtherDb: string:= TT2i.LoneDb(Fx, 'other', 'other.sqlite');
    var One: TArray<string>:= TT2i.Found(Fx, ['lint', TPath.Combine(Src, 'LogicCases.pas'), '--db', OtherDb, '--config', Cfg, '--rule', 'contradictory-condition']);
    FRec.Add('lone', Length(One) = ContradictoryInLone, 'the tree rules need the index: ' + TT2i.Join(One));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2i1ExprTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1ExprTest.I1ExprCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function ExprIds: TArray<string>;
begin
  Result:= nil;
  for var Rule: string in Rules do
    Result:= Result + [Rule + ':n', Rule + ':fires', Rule + ':silent'];
  for var Rule: string in Rules do
    Result:= Result + ['cat:' + Rule];
  Result:= Result + ['lone'];
end;

initialization
  TC4Registry.Add('I1ExprCheck', ExprIds);
  TDUnitX.RegisterTestFixture(TDLT2i1ExprTest);

end.
