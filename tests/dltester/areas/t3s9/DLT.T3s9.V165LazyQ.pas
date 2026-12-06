unit DLT.T3s9.V165LazyQ;

/// <summary>Twin of run_v165_LAZYQ.ps1 (v165 LAZYQ): the rule-query loading contracts of `lint FILE --rules-dir DIR`. P1 a rule with a KNOWN predicate loads and fires exactly where it should (2 hits); P2 a misspelt predicate (#mathc?) is a RULE-LOAD-FAIL naming the predicate; P3 that rule reports nothing; L1 lazy compile: --rule ID compiles ONE query and reports none of the broken rules it never runs; L2 a broken query is reported once, at first use, beside a good rule that still fires; L3 a broken rule the literal pre-filter skips for the file is never compiled, never reported; P4 audit: every shipped rules\*.scm loads with no RULE-LOAD-FAIL (positive control: at least 100 rules).</summary>
/// <remarks>10 runner checks -> 10 tests, 1:1 (ids = the runner's Check names; P4's id has no counts, they are in the failure detail). The runner's default -Exe is third_party\dll-win64; the twin spawns the lane engine (DLTESTER_ENGINE_EXE) like every runner run with -Exe. The rule folder, the fixture unit and the sidecar are written into a scratch folder under the run root (the runner uses $env:TEMP\v165lazyq-GUID); DRAGLINT_PROFILE is set for the L1 call only (TT3.Profiled). Every call is a SPAWNED engine (stdout and stderr merged as the runner's 2&gt;&amp;1). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_LAZYQ.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165LazyQTest = class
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
    procedure T1LazyQCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common;

const
  ID_P1 = 'P1 control: the known-predicate rule fires on both ZzMarker identifiers';
  ID_P2 = 'P2 a misspelt predicate is a RULE-LOAD-FAIL naming it';
  ID_P3 = 'P3 the misspelt rule reports nothing (it used to match every identifier)';
  ID_L1_CONTROL = 'L1 control: --rule writeln-in-gui-app fires zz-picked twice';
  ID_L1_NONE = 'L1 --rule writeln-in-gui-app never compiles (or reports) the broken rules it does not run';
  ID_L1_PROFILE = 'L1 profile: exactly one query compiled for --rule writeln-in-gui-app';
  ID_L2 = 'L2 the broken rule is reported once, at first use';
  ID_L3 = 'L3 a broken rule the literal pre-filter skips for this file is never compiled, never reported';
  ID_L2_CONTROL = 'L2 control: the good rule still fires beside the broken ones';
  ID_P4 = 'P4 audit: all shipped rules load (at least 100 rules, no RULE-LOAD-FAIL line)';
  MARKER_HITS = 2;
  MIN_SHIPPED_RULES = 100;
  GOOD_SCM = '((identifier) @warn (#match? @warn "(?i)^zzmarker$"))'#10;
  TYPO_SCM = '((identifier) @warn (#mathc? @warn "(?i)^zzmarker$"))'#10;
  BROKEN_SCM = '((exprCall (nosuchnode)) @warn'#10;
  ABSENT_SCM = '((nosuchnode) @warn (#match? @warn "(?i)^zzabsent$"))'#10;
  PICKED_JSON = '{ "id": "writeln-in-gui-app" }';
  FIXTURE_PAS = 'unit Fx;'#10#10'interface'#10#10'procedure ZzMarker;'#10#10'implementation'#10#10'procedure ZzMarker;'#10'var'#10'  A, B: Integer;'#10'begin'#10 +
    '  A:= 1;'#10'  B:= A;'#10'end;'#10#10'end.'#10;

/// <summary>Count of output lines matching a pattern (the runners' `@($o | Where-Object { $_ -match ... }).Count`).</summary>
function Hits(const pOut, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, pPattern) then
      Inc(Result);
end;

procedure TDLT3s9V165LazyQTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9lazyq');
  try
    var Rules: string:= Fx.P('rules');
    var Pas: string:= Fx.P('Fx.pas');
    Fx.Put('rules\zz-good.scm', GOOD_SCM);
    Fx.Put('rules\zz-typo.scm', TYPO_SCM);
    Fx.Put('Fx.pas', FIXTURE_PAS);
    var O: string:= TT3.Go(Fx, ['lint', Pas, '--rules-dir', Rules]).Both;
    FRec.Add(ID_P1, Hits(O, '\] zz-good:') = MARKER_HITS, O);
    FRec.Add(ID_P2, Hits(O, 'RULE-LOAD-FAIL .*zz-typo\.scm: .*unknown predicate "#mathc\?"') = 1, O);
    FRec.Add(ID_P3, Hits(O, '\] zz-typo:') = 0, O);
    // Lazy compile (owner ruling 2026-12-02): a query compiles on first use, so RULE-LOAD-FAIL moves to first use.
    Fx.Put('rules\zz-broken.scm', BROKEN_SCM);
    Fx.Put('rules\zz-absent.scm', ABSENT_SCM);
    // --rule takes a catalogue id only: zz-picked borrows one through its sidecar.
    Fx.Put('rules\zz-picked.scm', GOOD_SCM);
    TFile.WriteAllText(TPath.Combine(Rules, 'zz-picked.json'), PICKED_JSON, TEncoding.ASCII);
    var L1: string:= TT3.Profiled(Fx, ['lint', Pas, '--rules-dir', Rules, '--rule', 'writeln-in-gui-app']);
    FRec.Add(ID_L1_CONTROL, Hits(L1, '\] writeln-in-gui-app:') = MARKER_HITS, L1);
    FRec.Add(ID_L1_NONE, Hits(L1, 'RULE-LOAD-FAIL') = 0, L1);
    FRec.Add(ID_L1_PROFILE, Hits(L1, '^\[rule-load\] 1 rules compiled') = 1, L1);
    var O2: string:= TT3.Go(Fx, ['lint', Pas, '--rules-dir', Rules]).Both;
    FRec.Add(ID_L2, Hits(O2, 'RULE-LOAD-FAIL .*zz-broken\.scm: tree-sitter query compile failed') = 1, O2);
    FRec.Add(ID_L3, Hits(O2, 'RULE-LOAD-FAIL .*zz-absent\.scm') = 0, O2);
    FRec.Add(ID_L2_CONTROL, Hits(O2, '\] zz-good:') = MARKER_HITS, O2);
    var Ship: string:= TDLPaths.Repo('rules');
    var N: Integer:= Length(TDirectory.GetFiles(Ship, '*.scm', TSearchOption.soAllDirectories));
    var O4: string:= TT3.Go(Fx, ['lint', Pas, '--rules-dir', Ship]).Both;
    var Fails: Integer:= Hits(O4, 'RULE-LOAD-FAIL');
    FRec.Add(ID_P4, (N >= MIN_SHIPPED_RULES) and (Fails = 0), Format('%d shipped rules, RULE-LOAD-FAIL lines: %d', [N, Fails]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165LazyQTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165LazyQTest.T1LazyQCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LazyQCheck', [ID_P1, ID_P2, ID_P3, ID_L1_CONTROL, ID_L1_NONE, ID_L1_PROFILE, ID_L2, ID_L3, ID_L2_CONTROL, ID_P4]);
  TDUnitX.RegisterTestFixture(TDLT3s9V165LazyQTest);

end.
