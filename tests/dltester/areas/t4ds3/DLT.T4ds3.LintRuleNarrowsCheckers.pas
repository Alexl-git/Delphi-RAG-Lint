unit DLT.T4ds3.LintRuleNarrowsCheckers;

/// <summary>Twin of run_lint_rule_narrows_checkers.ps1 (D3 / D17): `lint &lt;file&gt; --rule X` and `lint-all --rule X` run only the checkers that can emit X. Observed through DRAGLINT_PROFILE (the project pass prints its PROJECT-RULES BREAKDOWN, lint-all its PER-RULE .scm BREAKDOWN) and DRAGLINT_DEBUG (one `[lint-checker] name` line per heavy checker entered); every "did not run" check is paired with a positive control. A review-marker rule is never narrowed (R), ids the inline gates were short of reach their checker (G), and every LINT_GATE_* list of CLI.pas equals, both ways, the ids its checker's source emits (D).</summary>
/// <remarks>All 76 checks (1:1 by name). Fixtures rule_narrows_checkers\uNarrow.pas.txt and uMarked.pas.txt; the manifest-driven `index --all --config --only` and a live dl:ok marker written by the engine's `allow` verb. --library-db is none (1.69.1: a missing file is refused), and lint-all gets a copy of the index as its second --db, so no run touches a real library DB. D reads the tree's sources (DRagLint.CLI.pas and the checker units). Spawned engine; DRAGLINT_PROFILE / DRAGLINT_DEBUG set per call only. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_rule_narrows_checkers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintRuleNarrowsCheckersTest = class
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
    procedure T1LintRuleNarrowsCheckersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds3.Common;

const
  HEAVY: array[0..5] of string = ('with-hiding', 'type-aware', 'flow', 'project-rules', 'used-unit-resolvable', 'class-metrics');
  GATES: array[0..6] of string = ('LINT_GATE_TYPE_AWARE', 'LINT_GATE_FLOW', 'LINT_GATE_PROJECT_RULES', 'LINT_GATE_CLASS_METRICS', 'LINT_GATE_NAMING',
    'LINT_GATE_DEAD_CODE', 'LINT_GATE_TAINT');
  ID_RX = '([a-z0-9]+(?:-[a-z0-9]+)+)';

type
  /// <summary>One --rule case of the T2 group: the rule, the heavy checker it must enter, whether a finding must arrive.</summary>
  TNarrowCase = record
    Rule: string;
    Runs: string;
    Finding: Boolean;
  end;

const
  CASES: array[0..6] of TNarrowCase = (
    (Rule: 'used-before-assignment'; Runs: 'flow'; Finding: True),
    (Rule: 'float-equality-comparison'; Runs: 'type-aware'; Finding: True),
    (Rule: 'string-equality-comparison'; Runs: 'type-aware'; Finding: False),
    (Rule: 'unused-public-symbol'; Runs: 'project-rules'; Finding: True),
    (Rule: 'fan-out'; Runs: 'class-metrics'; Finding: False),
    (Rule: 'used-unit-not-resolvable'; Runs: 'used-unit-resolvable'; Finding: False),
    (Rule: 'with-hides-outer-symbol'; Runs: 'with-hiding'; Finding: False));

/// <summary>The heavy checkers plus the library-store trace name (T1 asserts none of them runs).</summary>
function HeavyLib: TArray<string>;
begin
  Result:= nil;
  for var H: string in HEAVY do
    Result:= Result + [H];
  Result:= Result + ['library-store'];
end;

/// <summary>Whether a trace holds the `[lint-checker] name` line of a checker.</summary>
function Ran(const pOut, pName: string): Boolean;
begin
  Result:= TT43.Rx(pOut, '\[lint-checker\] ' + TRegEx.Escape(pName) + '\r?\n');
end;

/// <summary>Number of rules in the PER-RULE .scm BREAKDOWN header, 0 when absent.</summary>
function ScmRulesRun(const pOut: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pOut, 'PER-RULE \.scm BREAKDOWN \((\d+) rule\(s\)');
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else 0);
end;

/// <summary>Distinct sorted capture-group-1 values of a regex over a text.</summary>
function IdsIn(const pText, pRx: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pText, pRx) do
      if not L.Contains(M.Groups[1].Value) then
        L.Add(M.Groups[1].Value);
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>Source text of a file below the repository root.</summary>
function Src(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRel));
end;

/// <summary>Merges id lists into one distinct sorted list.</summary>
function Union(const pA, pB: TArray<string>): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var S: string in pA + pB do
      if not L.Contains(S) then
        L.Add(S);
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>The ids of a list that are not in the catalog dropped.</summary>
function InCatalog(const pIds, pCatalog: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in pIds do
    if TArray.IndexOf(pCatalog, S) >= 0 then
      Result:= Result + [S];
end;

/// <summary>Ids of a list that another list lacks.</summary>
function Missing(const pWant, pHave: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in pWant do
    if TArray.IndexOf(pHave, S) < 0 then
      Result:= Result + [S];
end;

/// <summary>The ids a checker source emits for one gate, as the runner's $emitted table defines them.</summary>
function EmittedFor(const pGate: string; const pCatalog: TArray<string>): TArray<string>;
begin
  if pGate = 'LINT_GATE_TYPE_AWARE' then  // dl:ok string-if-chain@8cb7 -- REVIEWED 2026-12-06 DTEST4D: seven gate names map to seven different source files; a table would hide the per-gate regex the runner spells out
  begin
    var Span: string:= TRegEx.Match(Src('src\diagnostics\DRagLint.Diagnostics.AstChecks.pas'),
      '(?s)class function TAstChecker\.CheckTypeAware\(.*?(?=\r?\nclass function TAstChecker\.)').Value;
    Result:= InCatalog(IdsIn(Span, '''' + ID_RX + ''''), pCatalog);
  end
  else if pGate = 'LINT_GATE_FLOW' then
  begin
    var Flow: string:= Src('src\diagnostics\DRagLint.Diagnostics.FlowChecks.pas');
    Result:= Union(IdsIn(Flow, '\bEmit\(''([a-z0-9-]+)'''), IdsIn(Flow, '(?m)^\s*RULE_(?:MAYBE_)?(?:UBA|LEAK)\s*=\s*''([a-z0-9-]+)'''));   { the two rules split in 2.9 are emitted by constant }
  end
  else if pGate = 'LINT_GATE_PROJECT_RULES' then
  begin
    var Prj: string:= Src('src\lint\DRagLint.Lint.ProjectRules.pas');
    Result:= IdsIn(Prj, '\b(?:WantRule|Due|DueOpt)\(''([a-z0-9-]+)''\)');
    for var C: string in IdsIn(Prj, '\b(?:WantRule|Due|DueOpt)\(([A-Z][A-Z0-9_]*_RULE)\)') do
      for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src\lint'), '*.pas', TSearchOption.soAllDirectories) do   { rule units also live in src\lint\v<release> }
        Result:= Union(Result, IdsIn(TFile.ReadAllText(F), '\b' + C + '\s*=\s*''([a-z0-9-]+)'''));
  end
  else if pGate = 'LINT_GATE_CLASS_METRICS' then
    Result:= IdsIn(Src('src\lint\DRagLint.Lint.ClassMetrics.pas'), '\bWantRule\(''([a-z0-9-]+)''\)')
  else if pGate = 'LINT_GATE_NAMING' then
    Result:= InCatalog(IdsIn(Src('src\diagnostics\DRagLint.Diagnostics.NamingChecks.pas'), '''' + ID_RX + ''''), pCatalog)
  else if pGate = 'LINT_GATE_DEAD_CODE' then
    Result:= InCatalog(IdsIn(Src('src\diagnostics\DRagLint.Diagnostics.DeadCodeChecks.pas'), '''' + ID_RX + ''''), pCatalog)
  else
    Result:= IdsIn(Src('src\lint\DRagLint.Lint.TaintRules.pas'), 'TAINT_RULE_[A-Z]+\s*=\s*''([a-z0-9-]+)''');
end;

procedure TDLT4ds3LintRuleNarrowsCheckersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3narrows');
  try
    Fx.Put('src\uNarrow.pas', TT43.Fix('rule_narrows_checkers\uNarrow.pas.txt'));
    Fx.Put('src\uMarked.pas', TT43.Fix('rule_narrows_checkers\uMarked.pas.txt'));
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    Fx.Put('manifest.drag-lint.json', '{'#10 +
      '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "out", "sections": [ { "name": "SecNarrow", "db": "narrow.sqlite", "include": ["src"] } ] }'#10 + '}');
    var Db: string:= Fx.P('out\narrow.sqlite');
    var Pas: string:= Fx.P('src\uNarrow.pas');
    var NoLib: string:= 'none';
    var Reindex: TProc:=
      procedure
      begin
        TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecNarrow', '--jobs', '1']);
      end;
    var LintRun: TFunc<string, TArray<string>, string>:=
      function(pEnv: string; pExtra: TArray<string>): string
      begin
        var A: TArray<string>:= ['lint', Pas, '--db', Db, '--library-db', NoLib];
        Result:= TT43.GoEnv(Fx, pEnv, '1', A + pExtra).Both;
      end;
    Reindex();
    if not TFile.Exists(Db) then
      raise EFileNotFoundException.Create('index did not produce ' + Db);
    // P: the pre-existing observable -- the project pass profiles itself
    var PAll: string:= LintRun('DRAGLINT_PROFILE', []);
    FRec.Add('P0 CONTROL: a bare run enters the project pass (breakdown printed)', PAll.Contains('PROJECT-RULES BREAKDOWN'), 'if this fails, P1 below proves nothing');
    var POne: string:= LintRun('DRAGLINT_PROFILE', ['--rule', 'unused-local']);
    FRec.Add('P1 --rule unused-local does NOT enter the whole-store project pass', not POne.Contains('PROJECT-RULES BREAKDOWN'), 'RED means every --rule still pays for the whole store');
    FRec.Add('P2 and still reports its own finding', POne.Contains('unused-local'));
    // T: the trace
    var TAll: string:= LintRun('DRAGLINT_DEBUG', []);
    for var H: string in HEAVY do
      FRec.Add('T0 CONTROL: a bare run enters ' + H, Ran(TAll, H), 'the trace is alive');
    var T1: string:= LintRun('DRAGLINT_DEBUG', ['--rule', 'unused-local']);
    for var H: string in HeavyLib do
      FRec.Add('T1 --rule unused-local skips ' + H, not Ran(T1, H));
    FRec.Add('T1 and still reports unused-local', T1.Contains('unused-local'));
    for var C: TNarrowCase in CASES do
    begin
      var WasPlain: Boolean:= TDLProcess.PlainDefaults;
      TDLProcess.PlainDefaults:= True;   { one id after --rule, not the pair the harness makes of a rule split in 2.9: only one id is narrowed }
      var O: string:= LintRun('DRAGLINT_DEBUG', ['--rule', C.Rule]);
      TDLProcess.PlainDefaults:= WasPlain;
      FRec.Add(Format('T2 --rule %s enters %s', [C.Rule, C.Runs]), Ran(O, C.Runs));
      var Others: string:= '';
      for var H: string in HEAVY do
        if (H <> C.Runs) and Ran(O, H) then
          Others:= Others + ' ' + H;
      FRec.Add(Format('T2 --rule %s enters nothing else', [C.Rule]), Others = '', 'also entered:' + Others);
      if C.Finding then
        FRec.Add(Format('T2 --rule %s still reports its finding', [C.Rule]), O.Contains(C.Rule), 'a gate that drops the checker it needs');
    end;
    // D17: the same narrowing on lint-all
    var Marked: string:= Fx.P('src\uMarked.pas');
    var ExceptLine: Integer:= 0;
    var MLines: TArray<string>:= TFile.ReadAllLines(Marked);
    for var I: Integer:= 0 to High(MLines) do
      if MLines[I].Trim = 'except' then
        ExceptLine:= I + 1;
    TT3.Go(Fx, ['allow', Marked, '--fix-line', IntToStr(ExceptLine), '--fix-rule', 'try-except-swallowed', '--apply']);
    var After: TArray<string>:= TFile.ReadAllLines(Marked);
    FRec.Add('M0 FIXTURE: allow wrote a live marker', (ExceptLine > 0) and TT43.Rx(After[ExceptLine - 1], 'dl:ok try-except-swallowed@[0-9a-f]{4}'));
    Reindex();
    var LibDummy: string:= Fx.P('lib-dummy.sqlite');
    TFile.Copy(Db, LibDummy, True);
    var LintAll: TFunc<string, TArray<string>, string>:=
      function(pEnv: string; pExtra: TArray<string>): string
      begin
        var A: TArray<string>:= ['lint-all', '--db', Db, '--db', LibDummy, '--output', Fx.P('rep.txt')];
        Result:= TT43.GoEnv(Fx, pEnv, '1', A + pExtra).Both;
      end;
    var AAll: string:= LintAll('DRAGLINT_PROFILE', []);
    FRec.Add('L0 CONTROL: a bare lint-all enters the project pass', AAll.Contains('PROJECT-RULES BREAKDOWN'), 'if this fails, L1 proves nothing');
    FRec.Add('L0 CONTROL: a bare lint-all runs many .scm rules', ScmRulesRun(AAll) > 5, Format('(%d rule(s))', [ScmRulesRun(AAll)]));  // dl:ok magic-literal@6294 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var AOne: string:= LintAll('DRAGLINT_PROFILE', ['--rule', 'unused-local']);
    FRec.Add('L1 lint-all --rule unused-local does NOT enter the project pass', not AOne.Contains('PROJECT-RULES BREAKDOWN'), 'RED = every --rule still pays for the whole run');
    FRec.Add('L2 and runs NO .scm query', ScmRulesRun(AOne) = 0, Format('ran %d', [ScmRulesRun(AOne)]));
    FRec.Add('L3 and still reports unused-local', AOne.Contains('unused-local'));
    var AScm: string:= LintAll('DRAGLINT_PROFILE', ['--rule', 'concat-in-loop']);
    FRec.Add('L4 lint-all --rule <an .scm rule> runs exactly that one query', ScmRulesRun(AScm) = 1, Format('ran %d', [ScmRulesRun(AScm)]));
    var APrj: string:= LintAll('DRAGLINT_PROFILE', ['--rule', 'unused-public-symbol']);
    FRec.Add('L5 lint-all --rule unused-public-symbol DOES enter the project pass', APrj.Contains('PROJECT-RULES BREAKDOWN'));
    FRec.Add('L6 and reports its finding', APrj.Contains('unused-public-symbol'));
    // R: a review-marker rule is computed FROM every other rule -- never narrowed
    var RAll: string:= TT3.Go(Fx, ['lint', Marked, '--db', Db, '--library-db', NoLib]).Both;
    FRec.Add('R0 CONTROL: a bare lint is silent about the live marker', not RAll.Contains('review-marker-unused'));
    var ROne: string:= TT3.Go(Fx, ['lint', Marked, '--db', Db, '--library-db', NoLib, '--rule', 'review-marker-unused']).Both;
    FRec.Add('R1 lint --rule review-marker-unused does NOT call the live marker unused', not ROne.Contains('review-marker-unused:'));
    var RaOne: string:= LintAll('DRAGLINT_DEBUG', ['--rule', 'review-marker-unused']);
    FRec.Add('R2 lint-all --rule review-marker-unused does NOT call the live marker unused', not TT43.Rx(RaOne, 'uMarked\.pas:\d+:\d+\s+\[\w+\]\s+review-marker-unused'));
    // G: ids the inline gates were short of
    var G1: string:= TT3.Go(Fx, ['lint', Marked, '--rule', 'local-field-prefix']).Both;
    FRec.Add('G1 lint --rule local-field-prefix reports FCount', G1.Contains('local-field-prefix'), 'was 0: missing from the inline naming gate');
    // D: the gate lists match what each checker emits (both ways)
    var Cli: string:= TDLPaths.CliSource;
    var Catalog: TArray<string>:= TT43.RulesList(TT3.Go(Fx, ['rules', '--json']).StdOut, True);
    FRec.Add('D0 CONTROL: the rule catalogue parsed', Length(Catalog) > 100, Format('(%d rule(s))', [Length(Catalog)]));  // dl:ok magic-literal@a566 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    for var K: string in GATES do
    begin
      var Gate: TArray<string>:= IdsIn(TRegEx.Match(Cli, '(?s)\b' + K + '\s*:\s*array\[[^\]]*\]\s*of\s*string\s*=\s*\((.*?)\);').Groups[1].Value, '''([a-z0-9-]+)''');
      var Emit: TArray<string>:= EmittedFor(K, Catalog);
      FRec.Add('D1 ' + K + ' parsed from CLI.pas', Length(Gate) > 0, Format('(%d id(s))', [Length(Gate)]));
      FRec.Add('D1 ' + K + ' emit sites found', Length(Emit) > 0, Format('(%d id(s))', [Length(Emit)]));
      FRec.Add('D2 ' + K + ' carries every id its checker emits', Length(Missing(Emit, Gate)) = 0, 'missing -> --rule answers 0 for: ' + string.Join(' ', Missing(Emit, Gate)));
      FRec.Add('D3 ' + K + ' names no id its checker never emits', Length(Missing(Gate, Emit)) = 0, 'phantom: ' + string.Join(' ', Missing(Gate, Emit)));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintRuleNarrowsCheckersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintRuleNarrowsCheckersTest.T1LintRuleNarrowsCheckersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>Registers the 76 check ids in the order the runner prints them.</summary>
procedure RegisterIds;
begin
  var Ids: TArray<string>:= ['P0 CONTROL: a bare run enters the project pass (breakdown printed)', 'P1 --rule unused-local does NOT enter the whole-store project pass',
    'P2 and still reports its own finding'];
  for var H: string in HEAVY do
    Ids:= Ids + ['T0 CONTROL: a bare run enters ' + H];
  for var H: string in HeavyLib do
    Ids:= Ids + ['T1 --rule unused-local skips ' + H];
  Ids:= Ids + ['T1 and still reports unused-local'];
  for var C: TNarrowCase in CASES do
  begin
    Ids:= Ids + [Format('T2 --rule %s enters %s', [C.Rule, C.Runs]), Format('T2 --rule %s enters nothing else', [C.Rule])];
    if C.Finding then
      Ids:= Ids + [Format('T2 --rule %s still reports its finding', [C.Rule])];
  end;
  Ids:= Ids + ['M0 FIXTURE: allow wrote a live marker', 'L0 CONTROL: a bare lint-all enters the project pass', 'L0 CONTROL: a bare lint-all runs many .scm rules',
    'L1 lint-all --rule unused-local does NOT enter the project pass', 'L2 and runs NO .scm query', 'L3 and still reports unused-local',
    'L4 lint-all --rule <an .scm rule> runs exactly that one query', 'L5 lint-all --rule unused-public-symbol DOES enter the project pass', 'L6 and reports its finding',
    'R0 CONTROL: a bare lint is silent about the live marker', 'R1 lint --rule review-marker-unused does NOT call the live marker unused',
    'R2 lint-all --rule review-marker-unused does NOT call the live marker unused', 'G1 lint --rule local-field-prefix reports FCount', 'D0 CONTROL: the rule catalogue parsed'];
  for var K: string in GATES do
    Ids:= Ids + ['D1 ' + K + ' parsed from CLI.pas', 'D1 ' + K + ' emit sites found', 'D2 ' + K + ' carries every id its checker emits',
      'D3 ' + K + ' names no id its checker never emits'];
  TC4Registry.Add('T1LintRuleNarrowsCheckersCheck', Ids);
end;

initialization
  RegisterIds;
  TDUnitX.RegisterTestFixture(TDLT4ds3LintRuleNarrowsCheckersTest);

end.
