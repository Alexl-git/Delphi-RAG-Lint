unit DLT.T170cf.V166R4Rules;

/// <summary>Twin of run_v166_R4_rules.ps1 (1.66 lane R4, PLAN-RULES-165 B12, B13, C6-C11): the eight rule-reserve rules di-per-thread-in-task, di-registered-never-resolved, nested-try-depth, unused-label, negated-condition-with-else, rsa-key-too-short, fixed-cipher-iv and cookie-without-secure on the four fixture folders of tests\fixtures\v166\r4 (thread, never, neverwild, file). Each folder is indexed into its own DB; a line that must report carries "// FIRE rule", every other line of every rule must stay silent; a rule that is OFF by default reports with --rule and is silent in a plain lint-all; the firing-control counts and the `rules --json` rows (category, severity, default_enabled) are checked as in the runner.</summary>
/// <remarks>The runner's Check count (one per FIRE line, per rule and per fixture) = the test count, 1:1; the per-FIRE-line ids are built from the fixture at registration. The engine is spawned (index, lint-all, rules); the scratch folders are TC4Fx run-root folders. Category t170cf.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_R4_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t170cf')]
  TDLT170cfV166R4RulesTest = class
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
    procedure T170cfR4_Check(const pId: string);
  end;

implementation

// positive-control: di-per-thread-in-task
// positive-control: di-registered-never-resolved
// positive-control: nested-try-depth
// positive-control: unused-label
// positive-control: negated-condition-with-else
// positive-control: rsa-key-too-short
// positive-control: fixed-cipher-iv
// positive-control: cookie-without-secure

uses
  System.SysUtils,
  System.JSON,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T4cs6.Common;

type
  /// <summary>One rule of the runner: id, catalog category, severity, ON by default, firing-control minimum.</summary>
  TR4Rule = record
    Id: string;
    Cat: string;
    Sev: string;
    On_: Boolean;
    Min: Integer;
  end;

const
  FIXTURE = 'tests\fixtures\v166\r4';
  CASES: array[0..3] of string = ('thread', 'never', 'neverwild', 'file');

function R(const pId, pCat, pSev: string; pOn: Boolean; pMin: Integer): TR4Rule;
begin
  Result.Id:= pId;
  Result.Cat:= pCat;
  Result.Sev:= pSev;
  Result.On_:= pOn;
  Result.Min:= pMin;
end;

function Rules: TArray<TR4Rule>;
begin
  Result:= [R('di-per-thread-in-task', 'dependency-injection', 'warning', True, 4),
    R('di-registered-never-resolved', 'dependency-injection', 'hint', False, 1),
    R('nested-try-depth', 'complexity', 'hint', True, 2),
    R('unused-label', 'dead-code', 'hint', True, 2),
    R('negated-condition-with-else', 'refactoring', 'hint', False, 3),
    R('rsa-key-too-short', 'security', 'warning', True, 5),
    R('fixed-cipher-iv', 'security', 'warning', True, 5),
    R('cookie-without-secure', 'security', 'warning', True, 3)];
end;

function BoolText(pValue: Boolean): string;
begin
  Result:= (if pValue then 'True' else 'False');
end;

function FireCount(const pRule: string): Integer;
begin
  Result:= 0;
  for var C: string in CASES do
    Result:= Result + Length(TTwinKit.Wanted(TDLPaths.Repo(FIXTURE + '\' + C), pRule));
end;

function IdSilent(const pCase, pRule: string; pWant: Integer): string;
begin
  Result:= pCase + ' ' + pRule + ' silent elsewhere (' + IntToStr(pWant) + ' FIRE line(s))';
end;

function IdPlain(const pCase: string; const pRule: TR4Rule): string;
begin
  Result:= (if pRule.On_ then pCase + ' plain lint-all (ON by default) reports exactly the ' + pRule.Id + ' FIRE lines'
    else pCase + ' plain lint-all keeps the OFF rule ' + pRule.Id + ' silent');
end;

function IdControl(const pRule: string): string;
begin
  Result:= pRule + ' has firing controls (positive control)';
end;

function IdCatalog(const pRule: TR4Rule): string;
begin
  Result:= 'rules lists ' + pRule.Id + ' (' + pRule.Cat + ', ' + pRule.Sev + ', enabled=' + BoolText(pRule.On_) + ')';
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var C: string in CASES do
  begin
    Result:= Result + [C + ' indexed'];
    for var X: TR4Rule in Rules do
    begin
      var Want: TArray<string>:= TTwinKit.Wanted(TDLPaths.Repo(FIXTURE + '\' + C), X.Id);
      for var W: string in Want do
        Result:= Result + ['fires ' + W];
      Result:= Result + [IdSilent(C, X.Id, Length(Want)), IdPlain(C, X)];
    end;
  end;
  for var X: TR4Rule in Rules do
    Result:= Result + [IdControl(X.Id)];
  for var X: TR4Rule in Rules do
    Result:= Result + [IdCatalog(X)];
end;

procedure TDLT170cfV166R4RulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170cfr4');
  try
    Fx.Put('cfg.json', '{}');
    var Cfg: string:= Fx.P('cfg.json');
    for var C: string in CASES do
    begin
      Fx.CopyFixture(FIXTURE + '\' + C, 'src_' + C);
      var Db: string:= Fx.P(C + '.sqlite');
      Fx.Run(['index', Fx.P('src_' + C), '--db', Db]);
      FRec.Add(C + ' indexed', FileExists(Db));
      TDLProcess.PlainDefaults:= True;  { a run without --enable }
      var Plain: TArray<string>:= TT4cs6.LintKeys(Fx, ['lint-all', '--db', Db, '--config', Cfg]);
      TDLProcess.PlainDefaults:= False;
      for var X: TR4Rule in Rules do
      begin
        var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src_' + C), X.Id);
        var Got: TArray<string>:= TT4cs6.LintKeys(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--rule', X.Id]);
        for var W: string in Want do
          FRec.Add('fires ' + W, TTwinKit.Has(Got, W), 'got: ' + TTwinKit.Join(Got));
        var Extra: TArray<string>:= TTwinKit.Minus(Got, Want);
        FRec.Add(IdSilent(C, X.Id, Length(Want)), Length(Extra) = 0, TTwinKit.Join(Extra));
        var Mine: TArray<string>:= nil;
        for var K: string in Plain do
          if K.EndsWith(' ' + X.Id, True) then
            Mine:= Mine + [K];
        if X.On_ then
        begin
          var Miss: TArray<string>:= TTwinKit.Minus(Want, Mine);
          var More: TArray<string>:= TTwinKit.Minus(Mine, Want);
          FRec.Add(IdPlain(C, X), (Length(Miss) = 0) and (Length(More) = 0), '(missing: ' + TTwinKit.Join(Miss) + '; extra: ' + TTwinKit.Join(More) + ')');
        end
        else
          FRec.Add(IdPlain(C, X), Length(Mine) = 0, TTwinKit.Join(Mine));
      end;
    end;
    for var X: TR4Rule in Rules do
      FRec.Add(IdControl(X.Id), FireCount(X.Id) >= X.Min, '(' + IntToStr(FireCount(X.Id)) + ', need ' + IntToStr(X.Min) + ')');
    var Cat: TJSONValue:= TT4cs6.Json(Fx.Run(['rules', '--json']).Out);
    try
      for var X: TR4Rule in Rules do
      begin
        var Row: TJSONObject:= TT4cs6.RuleRow(Cat, X.Id);
        FRec.Add(IdCatalog(X), (TT4cs6.RuleCount(Cat, X.Id) = 1) and (TT4cs6.Str(Row, 'category') = X.Cat) and (TT4cs6.Str(Row, 'default_severity') = X.Sev)
          and SameText(TT4cs6.Str(Row, 'default_enabled'), (if X.On_ then 'true' else 'false')), X.Id);
      end;
    finally
      Cat.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170cfV166R4RulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170cfV166R4RulesTest.T170cfR4_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170cfR4_Check', Ids);  // dl:ok heavy-initialization@cab2 -- REVIEWED 2026-12-18 TESTCONVCF : DUnitX fixture registration: the initialization section reads the runner fixture once to build the expected-result registry, test code linked only by DLTester1
  TDUnitX.RegisterTestFixture(TDLT170cfV166R4RulesTest);

end.
