unit DLT.V169RcH2.Rules;

/// <summary>v169 lane RC-H-2: setlength-uninitialized-read (#31) and thread-writes-global-unlocked (#33). The two fixtures of
/// tests\fixtures\v169\rch2 are copied to a scratch folder and indexed; a lint with --db and both rules enabled reports exactly the
/// FIRE lines (every NEAR-MISS line silent); a plain lint (rules OFF by default) and a lint without --db report nothing; the
/// rules --json catalog lists both as bug-patterns / warning / OFF.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category v169rch2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>RC-H-2 rule checks.</summary>
  [TestFixture]
  [Category('v169rch2')]
  TDLV169RcH2RulesTest = class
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
    procedure T1RcH2Check(const pId: string);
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
  RULE_SETLEN = 'setlength-uninitialized-read';
  RULE_THREAD = 'thread-writes-global-unlocked';
  FIX_DIR = 'tests\fixtures\v169\rch2';
  FIXTURES: array[0..1] of string = ('SetLenRead.pas', 'ThreadGlobals.pas');
  CFG_ON = '{ "enabled": ["setlength-uninitialized-read", "thread-writes-global-unlocked"] }';

/// The 1-based lines of pFile whose comment matches pPattern.
function MarkedLines(const pFile, pPattern: string): TArray<Integer>;
begin
  Result:= nil;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pFile) do
  begin
    Inc(N);
    if TRegEx.IsMatch(L, pPattern) then Result:= Result + [N];
  end;
end;

/// The findings of one spawned lint as 'rule:line'.
function LintFinds(pFx: TC4Fx; const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, pArgs) do
    Result:= Result + [F.Rule + ':' + IntToStr(F.Line)];
end;

/// Lines of pWant that pGot lacks.
function Missing(const pWant, pGot: TArray<Integer>): TArray<Integer>;
begin
  Result:= nil;
  for var L: Integer in pWant do
    if not TT6Rcg.Has(pGot, L) then Result:= Result + [L];
end;

// positive-control: setlength-uninitialized-read
// positive-control: thread-writes-global-unlocked
procedure TDLV169RcH2RulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169rch2');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    for var F: string in FIXTURES do
      TFile.Copy(TDLPaths.Repo(TPath.Combine(FIX_DIR, F)), TPath.Combine(Src, F), True);
    var Db: string:= TT4fDb.Guard(Fx.P('rch2.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('index of the fixtures exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    var Cfg: string:= TT6Rcg.Cfg(Fx, 'on.json', CFG_ON);
    var Rules: TArray<string>:= [RULE_SETLEN, RULE_THREAD];
    for var I: Integer:= 0 to High(FIXTURES) do
    begin
      var Fil: string:= TPath.Combine(Src, FIXTURES[I]);
      var Rule: string:= Rules[I];
      var Fire: TArray<Integer>:= MarkedLines(Fil, '// FIRE ' + TRegEx.Escape(Rule) + '\b');
      var Quiet: TArray<Integer>:= MarkedLines(Fil, '// NEAR-MISS');
      var All: TArray<string>:= LintFinds(Fx, ['lint', Fil, '--db', Db]);
      var Got: TArray<Integer>:= TT6Rcg.LinesOf(LintFinds(Fx, ['lint', Fil, '--db', Db, '--config', Cfg]), Rule);
      FRec.Add(Rule + ': fixture has FIRE and NEAR-MISS lines', (Length(Fire) > 0) and (Length(Quiet) > 0));
      FRec.Add(Rule + ': every FIRE line reports', Length(Missing(Fire, Got)) = 0, 'missed: ' + TT6Rcg.Show(Missing(Fire, Got)) + ' got: ' + TT6Rcg.Show(Got));
      FRec.Add(Rule + ': nothing else reports (NEAR-MISS lines silent)', Length(Missing(Got, Fire)) = 0, 'extra: ' + TT6Rcg.Show(Missing(Got, Fire)));
      FRec.Add(Rule + ': OFF by default (lint --db, no config, reports 0)', Length(TT6Rcg.LinesOf(All, Rule)) = 0);
      var NoDb: TArray<Integer>:= TT6Rcg.LinesOf(TT6Rcg.Findings(Fx, Fil, Cfg), Rule);
      FRec.Add(Rule + ': without --db reports 0 (declared types come from the index)', Length(NoDb) = 0, 'got: ' + TT6Rcg.Show(NoDb));
    end;
    TT6Rcg.Catalog(FRec, Fx, [TT6Rcg.Mk(RULE_SETLEN, '', '', 'bug-patterns', 'warning', 1, False, [], '', ''),
      TT6Rcg.Mk(RULE_THREAD, '', '', 'bug-patterns', 'warning', 1, False, [], '', '')], False);
  finally
    Fx.Free;
  end;
end;

procedure TDLV169RcH2RulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV169RcH2RulesTest.T1RcH2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RcH2Check', [
    'index of the fixtures exits 0',
    'setlength-uninitialized-read: fixture has FIRE and NEAR-MISS lines',
    'setlength-uninitialized-read: every FIRE line reports',
    'setlength-uninitialized-read: nothing else reports (NEAR-MISS lines silent)',
    'setlength-uninitialized-read: OFF by default (lint --db, no config, reports 0)',
    'setlength-uninitialized-read: without --db reports 0 (declared types come from the index)',
    'thread-writes-global-unlocked: fixture has FIRE and NEAR-MISS lines',
    'thread-writes-global-unlocked: every FIRE line reports',
    'thread-writes-global-unlocked: nothing else reports (NEAR-MISS lines silent)',
    'thread-writes-global-unlocked: OFF by default (lint --db, no config, reports 0)',
    'thread-writes-global-unlocked: without --db reports 0 (declared types come from the index)',
    'rules lists setlength-uninitialized-read (bug-patterns, warning, enabled=false)',
    'rules lists thread-writes-global-unlocked (bug-patterns, warning, enabled=false)']);
  TDUnitX.RegisterTestFixture(TDLV169RcH2RulesTest);

end.
