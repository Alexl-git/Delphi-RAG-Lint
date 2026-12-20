unit DLT.T3s3.DiProject;

/// <summary>Twin of run_v164_di_project.ps1. 1.64 lane D1 (PLAN-RULES-165 B1-B4): the four project-wide Spring4D container rules di-resolve-unregistered, di-duplicate-registration, di-registration-unreachable (warnings) and di-impl-not-implementing (error), all ON by default, on tests\fixtures\v164\di-project: main\ (every trigger and the near misses), noreg\ (resolves, no registration: silent) and nodpr\ (no program: unreachable / unregistered silent, a same-routine duplicate still fires); each case is indexed into its own DB, every `// FIRE rule` line fires, nothing else does, a plain lint-all reports exactly the FIRE lines, and `rules --json` lists the four rules.</summary>
/// <remarks>Same 35 checks as the runner (per case: indexed, per-FIRE-line fires, 4 x silent elsewhere, plain lint-all = 14 + 6 + 7, then 4 firing-control checks and 4 catalog rows -> 35 tests). The runner's per-line "fires" check is registered per FIRE line of the fixture as it stands; the "silent elsewhere" tests also fail when the FIRE lines of that case differ from the registered ones. Each case is copied into a scratch folder and indexed; every lint-all / rules call is a SPAWNED engine. Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v164_di_project.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3DiProjectTest = class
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
    procedure T1DiProjectCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T3s3.Common,
  DLT.TwinKit,
  System.IOUtils;

const
  Cases: array[0..2] of string = ('main', 'noreg', 'nodpr');
  Rules: array[0..3] of string = ('di-resolve-unregistered', 'di-duplicate-registration', 'di-registration-unreachable', 'di-impl-not-implementing');
  Severity: array[0..3] of string = ('warning', 'warning', 'warning', 'error');
  /// <summary>The FIRE keys of each case and rule as registered (the runner's per-line checks).</summary>
  Registered: array[0..2, 0..3] of string = (
    ('DIUse.pas:34 di-resolve-unregistered|DIUse.pas:35 di-resolve-unregistered', 'DIConfig.pas:44 di-duplicate-registration|DIConfig.pas:53 di-duplicate-registration',
     'DIConfigDead.pas:17 di-registration-unreachable|DIConfigDead.pas:28 di-registration-unreachable', 'DIConfig.pas:58 di-impl-not-implementing|DIConfig.pas:59 di-impl-not-implementing'),
    ('', '', '', ''),
    ('', 'NoDprCfg.pas:30 di-duplicate-registration', '', ''));

/// <summary>The registered FIRE keys of one case and rule.</summary>
function RegOf(pCase, pRule: Integer): TArray<string>;
begin
  Result:= nil;
  if Registered[pCase, pRule] <> '' then
    Result:= Registered[pCase, pRule].Split(['|']);
end;

procedure TDLT3s3DiProjectTest.SetupFixture;
begin
  // positive-control: di-resolve-unregistered
  // positive-control: di-duplicate-registration
  // positive-control: di-registration-unreachable
  // positive-control: di-impl-not-implementing
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3diproject');
  try
    var Controls: array[0..3] of Integer;
    for var R: Integer:= 0 to High(Rules) do
      Controls[R]:= 0;
    for var C: Integer:= 0 to High(Cases) do
    begin
      var Src: string:= Fx.P(Cases[C]);
      Fx.CopyFixture('tests\fixtures\v164\di-project\' + Cases[C], Cases[C]);
      Fx.Put(Cases[C] + '-cfg.json', '{}');
      var Cfg: string:= Fx.P(Cases[C] + '-cfg.json');
      var Db: string:= Fx.P(Cases[C] + '.sqlite');
      TT3.Go(Fx, ['index', Src, '--db', Db]);
      FRec.Add(Cases[C] + ' indexed', TFile.Exists(Db), '');
      var WantAll: TArray<string>:= nil;
      for var R: Integer:= 0 to High(Rules) do
      begin
        var Want: TArray<string>:= TT3s3.Wanted(Src, Rules[R]);
        WantAll:= WantAll + Want;
        Controls[R]:= Controls[R] + Length(Want);
        var Got: TArray<string>:= TT3s3.Found(Fx, ['--db', Db, '--config', Cfg, '--rule', Rules[R]]);
        var Reg: TArray<string>:= RegOf(C, R);
        for var W: string in Reg do
          FRec.Add('fires ' + W, TTwinKit.Has(Got, W), '(got: ' + TTwinKit.Join(Got) + ')');
        var Extra: TArray<string>:= TTwinKit.Minus(Got, Want);
        FRec.Add(Cases[C] + ' ' + Rules[R] + ' silent elsewhere (' + IntToStr(Length(Want)) + ' FIRE line(s))', (Length(Extra) = 0) and (TTwinKit.Join(Want) = TTwinKit.Join(Reg)),
          'extra: ' + TTwinKit.Join(Extra) + '; want=' + TTwinKit.Join(Want) + ' registered=' + TTwinKit.Join(Reg));
      end;
      // ON by default: a plain lint-all reports exactly the FIRE lines of the four rules.
      var Plain: TArray<string>:= nil;
      for var K: string in TT3s3.Found(Fx, ['--db', Db, '--config', Cfg]) do
        for var R: string in Rules do
          if K.EndsWith(' ' + R, True) then
            Plain:= Plain + [K];
      var Miss: TArray<string>:= TTwinKit.Minus(WantAll, Plain);
      var More: TArray<string>:= TTwinKit.Minus(Plain, WantAll);
      FRec.Add(Cases[C] + ' plain lint-all (ON by default) reports exactly the FIRE lines', (Length(Miss) = 0) and (Length(More) = 0),
        '(missing: ' + TTwinKit.Join(Miss) + '; extra: ' + TTwinKit.Join(More) + ')');
    end;
    for var R: Integer:= 0 to High(Rules) do
      FRec.Add(Rules[R] + ' has firing controls (positive control)', Controls[R] > 0, '(' + IntToStr(Controls[R]) + ')');
    // THE CATALOG
    for var R: Integer:= 0 to High(Rules) do
    begin
      var N: Integer;
      var Cat, Sev, Enabled, Raw: string;
      TT3s3.CatalogRow(Fx, Rules[R], N, Cat, Sev, Enabled, Raw);
      FRec.Add('rules lists ' + Rules[R] + ' (dependency-injection, ' + Severity[R] + ', ON)', (N = 1) and (Cat = 'dependency-injection') and (Sev = Severity[R]) and SameText(Enabled, 'true'), '(' + Raw + ')');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3DiProjectTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3DiProjectTest.T1DiProjectCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: di-resolve-unregistered
// positive-control: di-duplicate-registration
// positive-control: di-registration-unreachable
// positive-control: di-impl-not-implementing

initialization
  TC4Registry.Add('T1DiProjectCheck', ['main indexed', 'fires DIUse.pas:34 di-resolve-unregistered', 'fires DIUse.pas:35 di-resolve-unregistered',
    'main di-resolve-unregistered silent elsewhere (2 FIRE line(s))', 'fires DIConfig.pas:44 di-duplicate-registration',
    'fires DIConfig.pas:53 di-duplicate-registration', 'main di-duplicate-registration silent elsewhere (2 FIRE line(s))',
    'fires DIConfigDead.pas:17 di-registration-unreachable', 'fires DIConfigDead.pas:28 di-registration-unreachable',
    'main di-registration-unreachable silent elsewhere (2 FIRE line(s))', 'fires DIConfig.pas:58 di-impl-not-implementing',
    'fires DIConfig.pas:59 di-impl-not-implementing', 'main di-impl-not-implementing silent elsewhere (2 FIRE line(s))',
    'main plain lint-all (ON by default) reports exactly the FIRE lines', 'noreg indexed',
    'noreg di-resolve-unregistered silent elsewhere (0 FIRE line(s))', 'noreg di-duplicate-registration silent elsewhere (0 FIRE line(s))',
    'noreg di-registration-unreachable silent elsewhere (0 FIRE line(s))', 'noreg di-impl-not-implementing silent elsewhere (0 FIRE line(s))',
    'noreg plain lint-all (ON by default) reports exactly the FIRE lines', 'nodpr indexed',
    'nodpr di-resolve-unregistered silent elsewhere (0 FIRE line(s))', 'fires NoDprCfg.pas:30 di-duplicate-registration',
    'nodpr di-duplicate-registration silent elsewhere (1 FIRE line(s))', 'nodpr di-registration-unreachable silent elsewhere (0 FIRE line(s))',
    'nodpr di-impl-not-implementing silent elsewhere (0 FIRE line(s))', 'nodpr plain lint-all (ON by default) reports exactly the FIRE lines',
    'di-resolve-unregistered has firing controls (positive control)', 'di-duplicate-registration has firing controls (positive control)',
    'di-registration-unreachable has firing controls (positive control)', 'di-impl-not-implementing has firing controls (positive control)',
    'rules lists di-resolve-unregistered (dependency-injection, warning, ON)',
    'rules lists di-duplicate-registration (dependency-injection, warning, ON)',
    'rules lists di-registration-unreachable (dependency-injection, warning, ON)',
    'rules lists di-impl-not-implementing (dependency-injection, error, ON)']);
  TDUnitX.RegisterTestFixture(TDLT3s3DiProjectTest);

end.