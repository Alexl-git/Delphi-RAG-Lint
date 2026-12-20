unit DLT.T3s3.D2DiAst;

/// <summary>Twin of run_v164_D2_di_ast.ps1. 1.64 lane D2 (PLAN-RULES-165 B5-B7): the per-file Spring4D DI rules di-resolve-in-loop (hint, ON), di-service-locator (hint, OFF) and di-registration-error-swallowed (warning, ON) on tests\fixtures\v164\di-ast: every `// FIRE rule` line fires, nothing else does, the ON / OFF defaults hold in a plain lint-all, `--enable` brings the OFF rule back, and `rules --json` lists all three in dependency-injection.</summary>
/// <remarks>Same 28 checks as the runner (3 rules x controls / per-FIRE-line fires / silent elsewhere = 21, defaults 4, catalog 3 -> 28 tests; 1.67 FP-F4 added the 4 DiLocatorExempt.pas FIRE lines). The runner's per-line "fires" check is registered per FIRE line of the fixture as it stands; the "firing controls" tests also fail when the fixture's FIRE lines differ from the registered ones. The fixture folder is copied into a scratch folder and indexed; every lint-all / rules call is a SPAWNED engine. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v164_D2_di_ast.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3D2DiAstTest = class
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
    procedure T1D2DiAstCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T3s3.Common,
  DLT.TwinKit;

const
  Rules: array[0..2] of string = ('di-resolve-in-loop', 'di-service-locator', 'di-registration-error-swallowed');
  /// <summary>The FIRE keys of the fixture as registered (the runner's per-line checks).</summary>
  Registered: array[0..2] of string = ('DiLoop.pas:26 di-resolve-in-loop|DiLoop.pas:30 di-resolve-in-loop|DiLoop.pas:34 di-resolve-in-loop|DiLoop.pas:37 di-resolve-in-loop|DiLoop.pas:38 di-resolve-in-loop',
    'DiLocator.pas:19 di-service-locator|DiLocator.pas:25 di-service-locator|DiLocatorExempt.pas:76 di-service-locator|DiLocatorExempt.pas:82 di-service-locator|' +
      'DiLocatorExempt.pas:89 di-service-locator|DiLocatorExempt.pas:91 di-service-locator',  { 1.67 FP-F4 (067d897c6): DiLocatorExempt.pas, 4 FIRE lines }
    'DiSwallow.pas:13 di-registration-error-swallowed|DiSwallow.pas:37 di-registration-error-swallowed|DiSwallow.pas:42 di-registration-error-swallowed|DiSwallow.pas:46 di-registration-error-swallowed');
  Severity: array[0..2] of string = ('hint', 'hint', 'warning');
  OnByDefault: array[0..2] of Boolean = (True, False, True);

/// <summary>The keys of a list that belong to one rule.</summary>
function OfRule(const pKeys: TArray<string>; const pRule: string): TArray<string>;
begin
  Result:= nil;
  for var K: string in pKeys do
    if K.EndsWith(' ' + pRule, True) then
      Result:= Result + [K];
end;

/// <summary>The runner's Compare-Rule: the rule has FIRE lines, fires on each, and is silent elsewhere.</summary>
procedure CompareRule(pRec: TC4Rec; pFx: TC4Fx; const pDb, pCfg: string; pRule: Integer);
begin
  var Want: TArray<string>:= TT3s3.Wanted(pFx.P('src'), Rules[pRule]);
  var Got: TArray<string>:= TT3s3.Found(pFx, ['--db', pDb, '--config', pCfg, '--rule', Rules[pRule]]);  // dl:ok duplicate-code@38a7 -- REVIEWED 2026-12-05 DTEST3: each twin unit is one self-contained fixture transcribed check for check from its runner, and a lane edits only its own area folder (tests\dltester\README.md, Slicing); the repeated lines are the runners own scratch / index / lint sequence
  var Reg: TArray<string>:= Registered[pRule].Split(['|']);
  pRec.Add(Rules[pRule] + ' has firing controls', (Length(Want) > 0) and (TTwinKit.Join(Want) = TTwinKit.Join(Reg)), 'want=' + TTwinKit.Join(Want) + ' registered=' + TTwinKit.Join(Reg));
  for var W: string in Reg do
    pRec.Add('fires ' + W, TTwinKit.Has(Got, W), 'got=' + TTwinKit.Join(Got));
  var Extra: TArray<string>:= TTwinKit.Minus(Got, Want);
  pRec.Add(Rules[pRule] + ' is silent elsewhere (controls included)', Length(Extra) = 0, TTwinKit.Join(Extra));
end;

procedure TDLT3s3D2DiAstTest.SetupFixture;  // dl:ok duplicate-code@c16e -- REVIEWED 2026-12-05 DTEST3: each twin unit is one self-contained fixture transcribed check for check from its runner, and a lane edits only its own area folder (tests\dltester\README.md, Slicing); the repeated lines are the runners own scratch / index / lint sequence
begin
  // positive-control: di-resolve-in-loop
  // positive-control: di-service-locator
  // positive-control: di-registration-error-swallowed
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3d2diast');
  try
    Fx.CopyFixture('tests\fixtures\v164\di-ast', 'src');
    Fx.Put('cfg.json', '{}');
    var Cfg: string:= Fx.P('cfg.json');
    var Db: string:= Fx.P('p.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    for var R: Integer:= 0 to High(Rules) do
      CompareRule(FRec, Fx, Db, Cfg, R);
    // DEFAULTS
    var All: TArray<string>:= TT3s3.Found(Fx, ['--db', Db, '--config', Cfg]);
    var Leak: TArray<string>:= OfRule(All, 'di-service-locator');
    FRec.Add('di-service-locator is silent without --rule / --enable (the plain run did report other rules)', (Length(Leak) = 0) and (Length(All) > 0),
      '(' + IntToStr(Length(All)) + ' findings) ' + TTwinKit.Join(Leak));
    for var R: string in ['di-resolve-in-loop', 'di-registration-error-swallowed'] do
    begin
      var Want: TArray<string>:= TT3s3.Wanted(Fx.P('src'), R);
      var Got: TArray<string>:= OfRule(All, R);
      FRec.Add(R + ' reports its FIRE lines in a plain lint-all (ON by default)', (Length(Want) > 0) and (Length(Got) = Length(Want)),
        Format('(want %d, got %d)', [Length(Want), Length(Got)]));
    end;
    var En: TArray<string>:= TT3s3.Found(Fx, ['--db', Db, '--config', Cfg, '--enable', 'di-service-locator']);
    var WantEn: TArray<string>:= TT3s3.Wanted(Fx.P('src'), 'di-service-locator');
    var GotEn: TArray<string>:= OfRule(En, 'di-service-locator');
    FRec.Add('--enable di-service-locator reports exactly its FIRE lines', (Length(WantEn) > 0) and (Length(GotEn) = Length(WantEn)), Format('(want %d, got %d)', [Length(WantEn), Length(GotEn)]));
    // THE CATALOG
    for var R: Integer:= 0 to High(Rules) do
    begin
      var N: Integer;
      var Cat, Sev, Enabled, Raw: string;
      TT3s3.CatalogRow(Fx, Rules[R], N, Cat, Sev, Enabled, Raw);
      FRec.Add('rules lists ' + Rules[R] + ' in dependency-injection, ' + Severity[R] + ', default enabled = ' + (if OnByDefault[R] then 'True' else 'False'),
        (N = 1) and (Cat = 'dependency-injection') and (Sev = Severity[R]) and SameText(Enabled, (if OnByDefault[R] then 'true' else 'false')), '(' + Raw + ')');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3D2DiAstTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3D2DiAstTest.T1D2DiAstCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: di-resolve-in-loop
// positive-control: di-service-locator
// positive-control: di-registration-error-swallowed

initialization
  TC4Registry.Add('T1D2DiAstCheck', ['di-resolve-in-loop has firing controls', 'fires DiLoop.pas:26 di-resolve-in-loop',
    'fires DiLoop.pas:30 di-resolve-in-loop', 'fires DiLoop.pas:34 di-resolve-in-loop', 'fires DiLoop.pas:37 di-resolve-in-loop',
    'fires DiLoop.pas:38 di-resolve-in-loop', 'di-resolve-in-loop is silent elsewhere (controls included)', 'di-service-locator has firing controls',
    'fires DiLocator.pas:19 di-service-locator', 'fires DiLocator.pas:25 di-service-locator',
    'fires DiLocatorExempt.pas:76 di-service-locator', 'fires DiLocatorExempt.pas:82 di-service-locator',
    'fires DiLocatorExempt.pas:89 di-service-locator', 'fires DiLocatorExempt.pas:91 di-service-locator',
    'di-service-locator is silent elsewhere (controls included)', 'di-registration-error-swallowed has firing controls',
    'fires DiSwallow.pas:13 di-registration-error-swallowed', 'fires DiSwallow.pas:37 di-registration-error-swallowed',
    'fires DiSwallow.pas:42 di-registration-error-swallowed', 'fires DiSwallow.pas:46 di-registration-error-swallowed',
    'di-registration-error-swallowed is silent elsewhere (controls included)',
    'di-service-locator is silent without --rule / --enable (the plain run did report other rules)',
    'di-resolve-in-loop reports its FIRE lines in a plain lint-all (ON by default)',
    'di-registration-error-swallowed reports its FIRE lines in a plain lint-all (ON by default)',
    '--enable di-service-locator reports exactly its FIRE lines',
    'rules lists di-resolve-in-loop in dependency-injection, hint, default enabled = True',
    'rules lists di-service-locator in dependency-injection, hint, default enabled = False',
    'rules lists di-registration-error-swallowed in dependency-injection, warning, default enabled = True']);
  TDUnitX.RegisterTestFixture(TDLT3s3D2DiAstTest);

end.