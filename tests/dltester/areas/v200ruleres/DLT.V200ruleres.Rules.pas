unit DLT.V200ruleres.Rules;

/// <summary>field-object-overwritten, guarded-variable-reassigned and local-time-as-instant. The fixtures of
/// tests\fixtures\v200\ruleres (with stubs of the library classes they use) are copied to a scratch folder and indexed; a lint
/// with --db reports exactly the FIRE lines of each rule, every NEAR-MISS line stays silent, a lint without --db reports nothing,
/// and the config key accepted_time_source silences stored and sent local times only.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category v200ruleres.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Rule checks of the lane.</summary>
  [TestFixture]
  [Category('v200ruleres')]
  TDLTV200ruleresRulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures and runs every engine call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V200RuleResCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4bs6.Rcg;

const
  RULE_FIELD = 'field-object-overwritten';
  RULE_GUARD = 'guarded-variable-reassigned';
  RULE_TIME = 'local-time-as-instant';
  RULES: array[0..2] of string = (RULE_FIELD, RULE_GUARD, RULE_TIME);
  FIXTURES: array[0..2] of string = ('FieldOverwrite.pas', 'GuardedReassign.pas', 'LocalTime.pas');
  FIX_DIR = 'tests\fixtures\v200\ruleres';
  ENABLED = '"enabled": ["field-object-overwritten", "guarded-variable-reassigned", "local-time-as-instant"]';
  NO_LIBRARY = 'none';
  MARK_FIRE = '// FIRE ';
  MARK_NEAR = '// NEAR-MISS';

/// <summary>The 1-based lines of a file that hold a marker.</summary>
/// <param name="pFile">The file.</param>
/// <param name="pMark">Text to look for; case counts.</param>
/// <returns>The line numbers, ascending.</returns>
function MarkedLines(const pFile, pMark: string): TArray<Integer>;
begin
  Result:= nil;
  var LLine: Integer:= 0;
  for var LText: string in TFile.ReadAllLines(pFile) do
  begin
    Inc(LLine);
    if ContainsStr(LText, pMark) then Result:= Result + [LLine];
  end;
end;

/// <summary>Lines of pWant that pGot lacks.</summary>
/// <param name="pWant">Expected lines.</param>
/// <param name="pGot">Lines found.</param>
/// <returns>The missing lines.</returns>
function Missing(const pWant, pGot: TArray<Integer>): TArray<Integer>;
begin
  Result:= nil;
  for var LLine: Integer in pWant do
    if not TT6Rcg.Has(pGot, LLine) then Result:= Result + [LLine];
end;

// positive-control: field-object-overwritten
// positive-control: guarded-variable-reassigned
// positive-control: local-time-as-instant
procedure TDLTV200ruleresRulesTest.SetupFixture;
var
  LFx: TC4Fx;
  LDb: string;

  function Lines(const pFile, pRule: string; const pArgs: array of string): TArray<Integer>;
  begin
    var LCmd: TArray<string>:= ['lint', pFile];
    for var LArg: string in pArgs do LCmd:= LCmd + [LArg];
    var LFound: TArray<string>:= nil;
    for var LFind: TTwinFind in TT3.Finds(LFx, LCmd) do LFound:= LFound + [LFind.Rule + ':' + IntToStr(LFind.Line)];
    Result:= TT6Rcg.LinesOf(LFound, pRule);
  end;

  procedure Exactly(const pId: string; const pWant, pGot: TArray<Integer>);
  begin
    FRec.Add(pId, (Length(pWant) > 0) and (Length(Missing(pWant, pGot)) = 0) and (Length(Missing(pGot, pWant)) = 0),
      'missed: ' + TT6Rcg.Show(Missing(pWant, pGot)) + ' extra: ' + TT6Rcg.Show(Missing(pGot, pWant)));
  end;

begin
  FRec:= TC4Rec.Create;
  LFx:= TC4Fx.Create('v200ruleres');
  try
    var LSrc: string:= LFx.P('src');
    TDirectory.Copy(TDLPaths.Repo(FIX_DIR), LSrc);
    LDb:= TT4fDb.Guard(LFx.P('ruleres.sqlite'));
    var LIndex: TDLProcResult:= TT3.Go(LFx, ['index', LSrc, '--db', LDb, '--library-db', NO_LIBRARY]);
    FRec.Add('index of the fixtures exits 0', LIndex.ExitCode = 0, 'exit=' + IntToStr(LIndex.ExitCode));
    var LAll: string:= TT6Rcg.Cfg(LFx, 'on.json', '{ ' + ENABLED + ' }');
    for var I: Integer:= 0 to High(RULES) do
    begin
      var LFile: string:= TPath.Combine(LSrc, FIXTURES[I]);
      var LFire: TArray<Integer>:= MarkedLines(LFile, MARK_FIRE + RULES[I]);
      FRec.Add(RULES[I] + ': the fixture has near misses', Length(MarkedLines(LFile, MARK_NEAR)) > 0);
      Exactly(RULES[I] + ': reports the FIRE lines and nothing else', LFire,
        Lines(LFile, RULES[I], ['--db', LDb, '--library-db', NO_LIBRARY, '--config', LAll]));
      FRec.Add(RULES[I] + ': silent without --db', Length(Lines(LFile, RULES[I], ['--config', LAll])) = 0);
    end;
    var LKinds: string:= TPath.Combine(LSrc, 'FieldOwnedKinds.pas');
    Exactly(RULE_FIELD + ': a homonym type, an unindexed type and a var parameter', MarkedLines(LKinds, MARK_FIRE + RULE_FIELD),
      Lines(LKinds, RULE_FIELD, ['--db', LDb, '--library-db', NO_LIBRARY, '--config', LAll]));
    { defaults: only the field rule is ON }
    var LNone: string:= TT6Rcg.Cfg(LFx, 'default.json', '{ }');
    for var I: Integer:= 0 to High(RULES) do
    begin
      var LOn: Boolean:= RULES[I] = RULE_FIELD;
      var LGot: TArray<Integer>:= Lines(TPath.Combine(LSrc, FIXTURES[I]), RULES[I], ['--db', LDb, '--library-db', NO_LIBRARY, '--config', LNone]);
      FRec.Add(RULES[I] + ': default state', (Length(LGot) > 0) = LOn, 'got: ' + TT6Rcg.Show(LGot));
    end;
    { accepted_time_source }
    var LTime: string:= TPath.Combine(LSrc, FIXTURES[2]);
    var LKept: TArray<Integer>:= MarkedLines(LTime, MARK_FIRE + RULE_TIME + ' duration') + MarkedLines(LTime, MARK_FIRE + RULE_TIME + ' labelled');
    var LNowOk: string:= TT6Rcg.Cfg(LFx, 'now.json', '{ ' + ENABLED + ', "accepted_time_source": ["Now"] }');
    Exactly('accepted_time_source Now: only elapsed and labelled uses report', LKept,
      Lines(LTime, RULE_TIME, ['--db', LDb, '--library-db', NO_LIBRARY, '--config', LNowOk]));
    var LOwn: string:= TT6Rcg.Cfg(LFx, 'own.json', '{ ' + ENABLED + ', "accepted_time_source": "TServerClock.UtcNow" }');
    var LOut: TDLProcResult:= TT3.Go(LFx, ['lint', LTime, '--db', LDb, '--library-db', NO_LIBRARY, '--config', LOwn, '--rule', RULE_TIME]);
    FRec.Add('accepted_time_source with another name: the message recommends it', ContainsStr(LOut.StdOut, 'Use TServerClock.UtcNow'));
  finally
    LFx.Free;
  end;
end;

procedure TDLTV200ruleresRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV200ruleresRulesTest.V200RuleResCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V200RuleResCheck', [
    'index of the fixtures exits 0',
    'field-object-overwritten: the fixture has near misses',
    'field-object-overwritten: reports the FIRE lines and nothing else',
    'field-object-overwritten: silent without --db',
    'guarded-variable-reassigned: the fixture has near misses',
    'guarded-variable-reassigned: reports the FIRE lines and nothing else',
    'guarded-variable-reassigned: silent without --db',
    'local-time-as-instant: the fixture has near misses',
    'local-time-as-instant: reports the FIRE lines and nothing else',
    'local-time-as-instant: silent without --db',
    'field-object-overwritten: a homonym type, an unindexed type and a var parameter',
    'field-object-overwritten: default state',
    'guarded-variable-reassigned: default state',
    'local-time-as-instant: default state',
    'accepted_time_source Now: only elapsed and labelled uses report',
    'accepted_time_source with another name: the message recommends it']);
  TDUnitX.RegisterTestFixture(TDLTV200ruleresRulesTest);

end.
