unit DLT.V200RuleSec2.Rules;

/// <summary>alloc-size-from-data, decompress-without-limit, world-access-dacl, named-pipe-default-security and
/// privileged-action-without-check over the fixtures of tests\fixtures\v200\rulesec2: with the rules on and the authorization
/// block given, the FIRE lines report and nothing else does; without the block, or with an empty one, the authorization rule is
/// silent; the two OFF rules are silent in a run with no configuration.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category v200rulesec2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Checks of the five rules.</summary>
  [TestFixture]
  [Category('v200rulesec2')]
  TDLV200RuleSec2Test = class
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
    procedure T1RuleSec2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4bs6.Rcg;

const
  RULE_ALLOC = 'alloc-size-from-data';
  RULE_ZLIB = 'decompress-without-limit';
  RULE_DACL = 'world-access-dacl';
  RULE_PIPE = 'named-pipe-default-security';
  RULE_AUTH = 'privileged-action-without-check';
  FIX_DIR = 'tests\fixtures\v200\rulesec2';
  FIXTURES: array[0..4] of string = ('AllocSize.pas', 'OpenObjects.pas', 'Handlers.pas', 'HandlerForm.pas', 'HandlerForm.dfm');
  ALL_ON = '"enabled": ["alloc-size-from-data", "decompress-without-limit", "world-access-dacl", "named-pipe-default-security", ' +
    '"privileged-action-without-check"]';
  REFUSAL_MS = 180000; { time limit of a run whose configuration is refused }
  CHECKS = '"checks": ["RequireAdmin", "FIsAdmin", "RequiresRole", "CheckRole"]';
  ACTIONS = '"actions": ["TStore.DeleteAll", "Purge*"]';
  INBOUND = 'PIPE_ACCESS_INBOUND';

type
  TRunFinds = TArray<TTwinFind>;

/// The 1-based lines of pFile that match pPattern.
function MarkedLines(const pFile, pPattern: string): TArray<Integer>;
begin
  Result := nil;
  var N: Integer := 0;
  for var L: string in TFile.ReadAllLines(pFile) do
  begin
    Inc(N);
    if TRegEx.IsMatch(L, pPattern) then Result := Result + [N];
  end;
end;

/// The lines pRule reports in pFile, one entry per finding.
function LinesOfRule(const pFinds: TRunFinds; const pFile, pRule: string): TArray<Integer>;
begin
  Result := nil;
  for var F: TTwinFind in pFinds do
    if (F.Rule = pRule) and SameText(F.FileName, pFile) then Result := Result + [F.Line];
end;

/// The entries of pWant that pGot lacks.
function Missing(const pWant, pGot: TArray<Integer>): TArray<Integer>;
begin
  Result := nil;
  for var L: Integer in pWant do
    if not TT6Rcg.Has(pGot, L) then Result := Result + [L];
end;

// positive-control: alloc-size-from-data
// positive-control: decompress-without-limit
// positive-control: world-access-dacl
// positive-control: named-pipe-default-security
// positive-control: privileged-action-without-check
procedure TDLV200RuleSec2Test.SetupFixture;
const
  RULES: array[0..5] of string = (RULE_ALLOC, RULE_ZLIB, RULE_DACL, RULE_PIPE, RULE_AUTH, RULE_AUTH);
  FILE_OF: array[0..5] of Integer = (0, 0, 1, 1, 2, 3);
begin
  FRec := TC4Rec.Create;
  var Fx: TC4Fx := TC4Fx.Create('v200rulesec2');
  try
    var Src: string := Fx.P('src');
    TDirectory.CreateDirectory(Src);
    for var F: string in FIXTURES do
      TFile.Copy(TDLPaths.Repo(TPath.Combine(FIX_DIR, F)), TPath.Combine(Src, F), True);
    var Db: string := TT4fDb.Guard(Fx.P('sec2.sqlite'));
    var Idx: TDLProcResult := TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('index of the fixtures exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    var Auth: string := TT6Rcg.Cfg(Fx, 'auth.json', '{' + ALL_ON + ', "authorization": {' + CHECKS + ', ' + ACTIONS + '}}');
    var NoAuth: string := TT6Rcg.Cfg(Fx, 'noauth.json', '{' + ALL_ON + '}');
    var NoChecks: string := TT6Rcg.Cfg(Fx, 'nochecks.json', '{' + ALL_ON + ', "authorization": {' + ACTIONS + '}}');
    var Handlers: string := TT6Rcg.Cfg(Fx, 'handlers.json', '{' + ALL_ON + ', "authorization": {' + CHECKS + ', ' + ACTIONS +
      ', "handlers": ["TCommands.cmdOuter*"]}}');
    var Bad: string := TT6Rcg.Cfg(Fx, 'bad.json', '{"authorization": {"checks": "RequireAdmin"}}');

    var All: TRunFinds := TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Auth]);
    for var I: Integer := 0 to High(RULES) do
    begin
      var Name: string := FIXTURES[FILE_OF[I]];
      var Fire: TArray<Integer> := MarkedLines(TPath.Combine(Src, Name), '// FIRE ' + TRegEx.Escape(RULES[I]) + '\b');
      var Got: TArray<Integer> := LinesOfRule(All, Name, RULES[I]);
      FRec.Add(Name + ' ' + RULES[I] + ': every FIRE line reports', (Length(Fire) > 0) and (Length(Missing(Fire, Got)) = 0),
        'missed: ' + TT6Rcg.Show(Missing(Fire, Got)) + ' got: ' + TT6Rcg.Show(Got));
      FRec.Add(Name + ' ' + RULES[I] + ': nothing else reports', (Length(Fire) > 0) and (Length(Got) = Length(Fire)) and (Length(Missing(Got, Fire)) = 0),
        'extra: ' + TT6Rcg.Show(Missing(Got, Fire)));
    end;

    var Pipes: TArray<Integer> := nil;
    var Hints: TArray<Integer> := nil;
    var Path: string := '';
    for var F: TTwinFind in All do
    begin
      if F.Rule = RULE_PIPE then Pipes := Pipes + [F.Line];
      if (F.Rule = RULE_PIPE) and (F.Severity = 'hint') then Hints := Hints + [F.Line];
      if (F.Rule = RULE_AUTH) and F.Msg.Contains('cmdOuterOpen -> InnerOpen -> DeleteAll') then Path := F.Msg;
    end;
    var Inbound: TArray<Integer> := MarkedLines(TPath.Combine(Src, FIXTURES[1]), INBOUND);
    FRec.Add('only the inbound pipe is a hint', (Length(Pipes) > 1) and (Length(Hints) = 1) and (Length(Missing(Hints, Inbound)) = 0),
      TT6Rcg.Show(Hints));
    FRec.Add('the authorization finding names the path from the entry routine', Path <> '');

    FRec.Add('no authorization block: the authorization rule is silent, the others report',
      (Length(LinesOfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', NoAuth]), FIXTURES[2], RULE_AUTH)) = 0) and
      (Length(LinesOfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', NoAuth]), FIXTURES[1], RULE_DACL)) > 0));
    FRec.Add('actions without checks: the authorization rule is silent',
      Length(LinesOfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', NoChecks]), FIXTURES[2], RULE_AUTH)) = 0);
    var Outer: TArray<Integer> := LinesOfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Handlers]), FIXTURES[2], RULE_AUTH);
    FRec.Add('handlers: only the path from a listed entry routine reports', Length(Outer) = 1, TT6Rcg.Show(Outer));
    var BadRun: TDLProcResult := TDLProcess.Run(TT3.Exe, ['lint-all', '--db', Db, '--config', Bad], Fx.Work, REFUSAL_MS, True); { refused on purpose }
    FRec.Add('a checks value that is no list is refused', (BadRun.ExitCode <> 0) and
      (BadRun.StdOut + BadRun.StdErr).Contains('authorization.checks'), 'exit=' + IntToStr(BadRun.ExitCode));

    var Plain: TRunFinds := TT3.Finds(Fx, ['lint-all', '--db', Db]);
    FRec.Add('no configuration: the ON rules report', (Length(LinesOfRule(Plain, FIXTURES[0], RULE_ALLOC)) > 0) and
      (Length(LinesOfRule(Plain, FIXTURES[1], RULE_DACL)) > 0) and (Length(LinesOfRule(Plain, FIXTURES[1], RULE_PIPE)) > 0));
    FRec.Add('no configuration: the OFF rules are silent', (Length(Plain) > 0) and
      (Length(LinesOfRule(Plain, FIXTURES[0], RULE_ZLIB)) = 0) and (Length(LinesOfRule(Plain, FIXTURES[2], RULE_AUTH)) = 0));

    TT6Rcg.Catalog(FRec, Fx, [TT6Rcg.Mk(RULE_ALLOC, '', '', 'security', 'warning', 1, True, [], '', ''),
      TT6Rcg.Mk(RULE_ZLIB, '', '', 'security', 'warning', 1, False, [], '', ''),
      TT6Rcg.Mk(RULE_DACL, '', '', 'security', 'warning', 1, True, [], '', ''),
      TT6Rcg.Mk(RULE_PIPE, '', '', 'security', 'warning', 1, True, [], '', ''),
      TT6Rcg.Mk(RULE_AUTH, '', '', 'security', 'warning', 1, False, [], '', '')], False);
  finally
    Fx.Free;
  end;
end;

procedure TDLV200RuleSec2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV200RuleSec2Test.T1RuleSec2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RuleSec2Check', [
    'index of the fixtures exits 0',
    'AllocSize.pas alloc-size-from-data: every FIRE line reports',
    'AllocSize.pas alloc-size-from-data: nothing else reports',
    'AllocSize.pas decompress-without-limit: every FIRE line reports',
    'AllocSize.pas decompress-without-limit: nothing else reports',
    'OpenObjects.pas world-access-dacl: every FIRE line reports',
    'OpenObjects.pas world-access-dacl: nothing else reports',
    'OpenObjects.pas named-pipe-default-security: every FIRE line reports',
    'OpenObjects.pas named-pipe-default-security: nothing else reports',
    'Handlers.pas privileged-action-without-check: every FIRE line reports',
    'Handlers.pas privileged-action-without-check: nothing else reports',
    'HandlerForm.pas privileged-action-without-check: every FIRE line reports',
    'HandlerForm.pas privileged-action-without-check: nothing else reports',
    'only the inbound pipe is a hint',
    'the authorization finding names the path from the entry routine',
    'no authorization block: the authorization rule is silent, the others report',
    'actions without checks: the authorization rule is silent',
    'handlers: only the path from a listed entry routine reports',
    'a checks value that is no list is refused',
    'no configuration: the ON rules report',
    'no configuration: the OFF rules are silent',
    'rules lists alloc-size-from-data (security, warning, enabled=true)',
    'rules lists decompress-without-limit (security, warning, enabled=false)',
    'rules lists world-access-dacl (security, warning, enabled=true)',
    'rules lists named-pipe-default-security (security, warning, enabled=true)',
    'rules lists privileged-action-without-check (security, warning, enabled=false)']);
  TDUnitX.RegisterTestFixture(TDLV200RuleSec2Test);

end.