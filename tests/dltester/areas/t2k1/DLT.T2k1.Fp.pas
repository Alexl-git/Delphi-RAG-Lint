unit DLT.T2k1.Fp;

/// <summary>Twins of the 1.56 false-positive runners run_v156_FPINJ, FP2, FPPR, FP1 and G32: a fixture is indexed into a private DB, lint-all runs one rule, and the findings are compared with the expectations of the runner (silent cases plus positive controls that must still fire).</summary>
/// <remarks>Same expectations as the runners. The engine runs in-process (TDLEngine), one call at a time, stdout only (the runners discard stderr). Scratch folders come from TC4Fx. Category t2k1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FPINJ.ps1 twin: unused-private-member is silent on DI-injected members.</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1FpinjTest = class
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
    procedure K1FpinjCheck(const pId: string);
  end;

  /// <summary>run_v156_FP2.ps1 twin: duplicate-global-decl ignores a type alias that re-exports the other unit's type.</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1Fp2Test = class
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
    procedure K1Fp2Check(const pId: string);
  end;

  /// <summary>run_v156_FPPR.ps1 twin: unused-unit-in-uses keeps a unit used through an attribute or an inline expansion.</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1FpprTest = class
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
    procedure K1FpprCheck(const pId: string);
  end;

  /// <summary>run_v156_FP1.ps1 twin: field-could-be-local and ambiguous-unit-reference against FIRE markers, plus the rule catalog.</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1Fp1Test = class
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
    procedure K1Fp1Check(const pId: string);
  end;

  /// <summary>run_v156_G32.ps1 twin: math-single-overload against FIRE markers, default OFF, and the rule catalog.</summary>
  [TestFixture]
  [Category('t2k1')]
  TDLT2k1G32Test = class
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
    procedure K1G32Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.RegularExpressions,
  DLT.TwinKit;

const
  InjNotReported: array[0..3] of string = ('FInjBare', 'FInjQual', 'FInjNamed', 'SetDep');
  InjReported: array[0..1] of string = ('FWeakUnused', 'FPlainUnused');
  Fp1Rules: array[0..1] of string = ('field-could-be-local', 'ambiguous-unit-reference');

/// <summary>The symbol_name and message of every finding of a lint --json answer, joined with "|" (the runner's $txt).</summary>
function HitText(const pStdOut: string): string;
begin
  Result:= '';
  var B: Integer:= pStdOut.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pStdOut.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        Result:= Result + '|' + C4Str(V, 'symbol_name') + '|' + C4Str(V, 'message');
  finally
    J.Free;
  end;
end;

/// <summary>Whether the word occurs as a whole word in the text (PowerShell -match "\bWord\b").</summary>
function HasWord(const pText, pWord: string): Boolean;
begin
  Result:= C4Rx(pText, '\b' + pWord + '\b');
end;

/// <summary>True when the rule id is listed in `rules --json` output as a quoted string.</summary>
function Listed(const pRulesJson, pRule: string): Boolean;
begin
  Result:= pRulesJson.Contains('"' + pRule + '"');
end;

procedure TDLT2k1FpinjTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kfpinj');
  try
    Fx.CopyFixture('tests\fixtures\v156-fpinj', 'src');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Txt: string:= HitText(TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.Db, '--rule', 'unused-private-member', '--json']).StdOut);
    for var N: string in InjNotReported do
      FRec.Add('I1-' + N, not HasWord(Txt, N), 'the injected member is reported: ' + Txt);
    for var N: string in InjReported do
      FRec.Add('P1-' + N, HasWord(Txt, N), 'positive control not reported: ' + Txt);
    FRec.Add('P2-FUsed', not HasWord(Txt, 'FUsed'), 'a used field is reported: ' + Txt);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1FpinjTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1FpinjTest.K1FpinjCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2k1Fp2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kfp2');
  try
    Fx.Put('src\uFp2A.pas', 'unit uFp2A;'#10'interface'#10'uses uFp2B;'#10'type'#10'  TAlias = uFp2B.TAlias;'#10'  TReal  = array [1..2] of Integer;'#10'  TNear  = uFp2C.TNear;'#10'implementation'#10'end.'#10);
    Fx.Put('src\uFp2B.pas', 'unit uFp2B;'#10'interface'#10'type'#10'  TAlias = (aOne, aTwo);'#10'  TReal  = array [1..9] of Integer;'#10'  TNear  = (nOne, nTwo);'#10'implementation'#10'end.'#10);
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db, '--quiet']);
    FRec.Add('index', FileExists(Fx.Db), 'the scratch index was not built');
    var All: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--quiet', '--library-db', 'none']);
    var M: array[0..2] of string;
    var Names: TArray<string>:= ['TAlias', 'TReal', 'TNear'];
    for var K: Integer:= 0 to High(Names) do
      for var F: TTwinFind in All do
        if (F.Rule = 'duplicate-global-decl') and C4Rx(F.Msg, '^' + Names[K] + '\b') then
          M[K]:= M[K] + (if M[K] = '' then '' else ' | ') + F.Msg;
    FRec.Add('real', (M[1] <> '') and M[1].Contains('DECLARATIONS DIFFER'), 'TReal must fire and say DIFFER: ' + M[1]);
    FRec.Add('near', M[2] <> '', 'TNear (alias to a unit that is not the other site) must still fire');
    FRec.Add('alias', M[0] = '', 'TAlias (re-export of the other unit declaration) must not fire: ' + M[0]);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1Fp2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1Fp2Test.K1Fp2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2k1FpprTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kfppr');
  try
    Fx.CopyFixture('tests\fixtures\v156\FPPR', 'src');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db, '--quiet']);
    var Keys: TArray<string>:= nil;
    for var F: TTwinFind in TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--quiet', '--library-db', 'none', '--rule', 'unused-unit-in-uses']) do
      if F.Rule = 'unused-unit-in-uses' then
      begin
        var Mt: TMatch:= TRegEx.Match(F.Msg, '^Unit ''([^'']+)''');
        Keys:= Keys + [ChangeFileExt(F.FileName, '') + '|' + (if Mt.Success then Mt.Groups[1].Value else '?')];
      end;
    var Shape: string:= TTwinKit.Join(Keys);
    var Readable: Boolean:= Length(Keys) > 0;
    for var K: string in Keys do
      if K.StartsWith('|') or K.EndsWith('|?') then
        Readable:= False;
    FRec.Add('keys', Readable, 'the JSON carries no readable file + message: ' + Shape);
    FRec.Add('dead', TTwinKit.Has(Keys, 'uFpprCallPlain|uFpprDead'), 'positive control (a really unused unit) is silent: ' + Shape);
    FRec.Add('other', TTwinKit.Has(Keys, 'uFpprCallPlain|uFpprOther'), 'positive control (reached only by a non-inline routine) is silent: ' + Shape);
    FRec.Add('short', not TTwinKit.Has(Keys, 'uFpprShort|Spring.Container.Common'), '[Inject] must keep the unit: ' + Shape);
    FRec.Add('qual', not TTwinKit.Has(Keys, 'uFpprQual|Spring.Container.Common'), '[Spring.Container.Common.Inject] must keep the unit: ' + Shape);
    FRec.Add('body', not TTwinKit.Has(Keys, 'uFpprCallBody|uFpprLeaf'), 'the inline body reaches uFpprLeaf: ' + Shape);
    FRec.Add('inherited', not TTwinKit.Has(Keys, 'uFpprCallInherited|uFpprBase'), 'the inline default accessor reaches uFpprBase: ' + Shape);
    FRec.Add('exactly-two', Length(Keys) = 2, 'exactly the two controls must remain: ' + Shape);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1FpprTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1FpprTest.K1FpprCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2k1Fp1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kfp1');
  try
    Fx.CopyFixture('tests\fixtures\v156\FP1', 'src');
    Fx.Put('cfg.json', '{}');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    for var R: string in Fp1Rules do
      TTwinKit.CompareFire(FRec, Fx, R, Fx.Db, Fx.P('cfg.json'), Fx.P('src'), R);
    var Cat: string:= TTwinKit.Eng(Fx, ['rules', '--json']).StdOut;
    for var R: string in Fp1Rules do
      FRec.Add('catalog ' + R, Listed(Cat, R), 'rules --json does not list ' + R);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1Fp1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1Fp1Test.K1Fp1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

const
  /// <summary>FIRE lines of the G32 fixture (25, 26, 51): the runner prints one check per line, so does the twin.</summary>
  G32_FIRE_LINES = 3;

procedure TDLT2k1G32Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2kg32');
  try
    Fx.CopyFixture('tests\fixtures\v156\G32', 'src');
    Fx.Put('cfg.json', '{}');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), 'math-single-overload');
    var Got: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg.json'), '--rule', 'math-single-overload']));
    FRec.Add('rule controls', Length(Want) > 0, 'the fixture has no FIRE lines for math-single-overload');
    for var I: Integer:= 1 to G32_FIRE_LINES do
      FRec.Add('fires #' + IntToStr(I), (Length(Want) >= I) and TTwinKit.Has(Got, Want[I - 1]), 'FIRE line ' + IntToStr(I) + ' not reported (want ' + TTwinKit.Join(Want) + ' got ' + TTwinKit.Join(Got) + ')');
    FRec.Add('rule silent', Length(TTwinKit.Minus(Got, Want)) = 0, 'false findings: ' + TTwinKit.Join(TTwinKit.Minus(Got, Want)));
    var Leak: TArray<string>:= nil;
    for var K: string in TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg.json')])) do
      if K.Contains('math-single-overload') then
        Leak:= Leak + [K];
    FRec.Add('default-off', Length(Leak) = 0, 'the rule fires without --rule: ' + TTwinKit.Join(Leak));
    FRec.Add('catalog', Listed(TTwinKit.Eng(Fx, ['rules', '--json']).StdOut, 'math-single-overload'), 'rules --json does not list math-single-overload');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2k1G32Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2k1G32Test.K1G32Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v156_G32.ps1 was retired (1.71 POSCTLRETIRE).
// positive-control: math-single-overload

initialization
  TC4Registry.Add('K1FpinjCheck', ['I1-FInjBare', 'I1-FInjQual', 'I1-FInjNamed', 'I1-SetDep', 'P1-FWeakUnused', 'P1-FPlainUnused', 'P2-FUsed']);
  TC4Registry.Add('K1Fp2Check', ['index', 'real', 'near', 'alias']);
  TC4Registry.Add('K1FpprCheck', ['keys', 'dead', 'other', 'short', 'qual', 'body', 'inherited', 'exactly-two']);
  TC4Registry.Add('K1Fp1Check', ['field-could-be-local controls', 'field-could-be-local fires', 'field-could-be-local silent', 'ambiguous-unit-reference controls', 'ambiguous-unit-reference fires', 'ambiguous-unit-reference silent', 'catalog field-could-be-local', 'catalog ambiguous-unit-reference']);
  TC4Registry.Add('K1G32Check', ['rule controls', 'fires #1', 'fires #2', 'fires #3', 'rule silent', 'default-off', 'catalog']);
  TDUnitX.RegisterTestFixture(TDLT2k1FpinjTest);
  TDUnitX.RegisterTestFixture(TDLT2k1Fp2Test);
  TDUnitX.RegisterTestFixture(TDLT2k1FpprTest);
  TDUnitX.RegisterTestFixture(TDLT2k1Fp1Test);
  TDUnitX.RegisterTestFixture(TDLT2k1G32Test);

end.
