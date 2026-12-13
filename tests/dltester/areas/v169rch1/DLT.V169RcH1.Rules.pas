unit DLT.V169RcH1.Rules;

/// <summary>v169 lane RC-H-1: implicit-ansi-string-conversion (#27) and inconsistent-lock-protection (#28). The two fixtures of
/// tests\fixtures\v169\rch1 are copied to a scratch folder and indexed; a lint with --db and both rules enabled reports exactly the
/// FIRE lines (every NEAR-MISS line silent); a plain lint (rules OFF by default) and a lint without --db report nothing; the
/// rules --json catalog lists both as bug-patterns / warning / OFF.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category v169rch1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>RC-H-1 rule checks.</summary>
  [TestFixture]
  [Category('v169rch1')]
  TDLV169RcH1RulesTest = class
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
    procedure T1RcH1Check(const pId: string);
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
  RULE_ANSI = 'implicit-ansi-string-conversion';
  RULE_LOCK = 'inconsistent-lock-protection';
  FIX_DIR = 'tests\fixtures\v169\rch1';
  FIXTURES: array[0..1] of string = ('AnsiConv.pas', 'LockFields.pas');
  CFG_ON = '{ "enabled": ["implicit-ansi-string-conversion", "inconsistent-lock-protection"] }';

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

// positive-control: implicit-ansi-string-conversion
// positive-control: inconsistent-lock-protection
procedure TDLV169RcH1RulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169rch1');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    for var F: string in FIXTURES do
      TFile.Copy(TDLPaths.Repo(TPath.Combine(FIX_DIR, F)), TPath.Combine(Src, F), True);
    var Db: string:= TT4fDb.Guard(Fx.P('rch1.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('index of the fixtures exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    var Cfg: string:= TT6Rcg.Cfg(Fx, 'on.json', CFG_ON);
    var Rules: TArray<string>:= [RULE_ANSI, RULE_LOCK];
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
    TT6Rcg.Catalog(FRec, Fx, [TT6Rcg.Mk(RULE_ANSI, '', '', 'bug-patterns', 'warning', 1, False, [], '', ''),
      TT6Rcg.Mk(RULE_LOCK, '', '', 'bug-patterns', 'warning', 1, False, [], '', '')], False);
  finally
    Fx.Free;
  end;
end;

procedure TDLV169RcH1RulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV169RcH1RulesTest.T1RcH1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RcH1Check', [
    'index of the fixtures exits 0',
    'implicit-ansi-string-conversion: fixture has FIRE and NEAR-MISS lines',
    'implicit-ansi-string-conversion: every FIRE line reports',
    'implicit-ansi-string-conversion: nothing else reports (NEAR-MISS lines silent)',
    'implicit-ansi-string-conversion: OFF by default (lint --db, no config, reports 0)',
    'implicit-ansi-string-conversion: without --db reports 0 (declared types come from the index)',
    'inconsistent-lock-protection: fixture has FIRE and NEAR-MISS lines',
    'inconsistent-lock-protection: every FIRE line reports',
    'inconsistent-lock-protection: nothing else reports (NEAR-MISS lines silent)',
    'inconsistent-lock-protection: OFF by default (lint --db, no config, reports 0)',
    'inconsistent-lock-protection: without --db reports 0 (declared types come from the index)',
    'rules lists implicit-ansi-string-conversion (bug-patterns, warning, enabled=false)',
    'rules lists inconsistent-lock-protection (bug-patterns, warning, enabled=false)']);
  TDUnitX.RegisterTestFixture(TDLV169RcH1RulesTest);

end.
