unit DLT.V169AliasRule.Rules;

/// <summary>v169 lane READ169-ALIAS: interface-object-mixing-across-routines (G-57, the first reader of the 1.69 alias
/// facts). The fixture tests\fixtures\v169\aliasrule\AliasMix.pas is copied to a scratch folder and indexed; a lint with
/// --db and the rule enabled reports exactly the FIRE lines (every NEAR-MISS line silent); a plain lint (rule OFF by
/// default) and a lint without --db report nothing; the rules --json catalog lists it as bug-patterns / warning /
/// OFF.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category v169aliasrule.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>READ169-ALIAS rule checks.</summary>
  [TestFixture]
  [Category('v169aliasrule')]
  TDLV169AliasRuleTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs every engine call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1AliasRuleCheck(const pId: string);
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
  RULE_MIX = 'interface-object-mixing-across-routines';
  FIX_DIR = 'tests\fixtures\v169\aliasrule';
  FIXTURE = 'AliasMix.pas';
  CFG_ON = '{ "enabled": ["interface-object-mixing-across-routines"] }';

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

// positive-control: interface-object-mixing-across-routines
procedure TDLV169AliasRuleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169aliasrule');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    TFile.Copy(TDLPaths.Repo(TPath.Combine(FIX_DIR, FIXTURE)), TPath.Combine(Src, FIXTURE), True);
    var Db: string:= TT4fDb.Guard(Fx.P('aliasrule.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('index of the fixture exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    var Cfg: string:= TT6Rcg.Cfg(Fx, 'on.json', CFG_ON);
    var Fil: string:= TPath.Combine(Src, FIXTURE);
    var Fire: TArray<Integer>:= MarkedLines(Fil, '// FIRE ' + TRegEx.Escape(RULE_MIX) + '\b');
    var Quiet: TArray<Integer>:= MarkedLines(Fil, '// NEAR-MISS');
    var All: TArray<string>:= LintFinds(Fx, ['lint', Fil, '--db', Db]);
    var Got: TArray<Integer>:= TT6Rcg.LinesOf(LintFinds(Fx, ['lint', Fil, '--db', Db, '--config', Cfg]), RULE_MIX);
    FRec.Add(RULE_MIX + ': fixture has FIRE and NEAR-MISS lines', (Length(Fire) > 0) and (Length(Quiet) > 0));
    FRec.Add(RULE_MIX + ': every FIRE line reports', Length(Missing(Fire, Got)) = 0, 'missed: ' +
      TT6Rcg.Show(Missing(Fire, Got)) + ' got: ' + TT6Rcg.Show(Got));
    FRec.Add(RULE_MIX + ': nothing else reports (NEAR-MISS lines silent)', Length(Missing(Got, Fire)) = 0, 'extra: ' +
      TT6Rcg.Show(Missing(Got, Fire)));
    var SelfEsc: TArray<Integer>:= MarkedLines(Fil, 'lets Self escape');
    FRec.Add(RULE_MIX + ': a Self escape alone does not fire', (Length(SelfEsc) = 1) and not TT6Rcg.Has(Got, SelfEsc[0]),
      'marked: ' + TT6Rcg.Show(SelfEsc) + ' got: ' + TT6Rcg.Show(Got));
    FRec.Add(RULE_MIX + ': OFF by default (lint --db, no config, reports 0)', Length(TT6Rcg.LinesOf(All, RULE_MIX)) = 0);
    var NoDb: TArray<Integer>:= TT6Rcg.LinesOf(TT6Rcg.Findings(Fx, Fil, Cfg), RULE_MIX);
    FRec.Add(RULE_MIX + ': without --db reports 0 (the alias facts come from the index)', Length(NoDb) = 0, 'got: ' +
      TT6Rcg.Show(NoDb));
    TT6Rcg.Catalog(FRec, Fx, [TT6Rcg.Mk(RULE_MIX, '', '', 'bug-patterns', 'warning', 1, False, [], '', '')], False);
  finally
    Fx.Free;
  end;
end;

procedure TDLV169AliasRuleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV169AliasRuleTest.T1AliasRuleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1AliasRuleCheck', [
    'index of the fixture exits 0',
    'interface-object-mixing-across-routines: fixture has FIRE and NEAR-MISS lines',
    'interface-object-mixing-across-routines: every FIRE line reports',
    'interface-object-mixing-across-routines: nothing else reports (NEAR-MISS lines silent)',
    'interface-object-mixing-across-routines: a Self escape alone does not fire',
    'interface-object-mixing-across-routines: OFF by default (lint --db, no config, reports 0)',
    'interface-object-mixing-across-routines: without --db reports 0 (the alias facts come from the index)',
    'rules lists interface-object-mixing-across-routines (bug-patterns, warning, enabled=false)']);
  TDUnitX.RegisterTestFixture(TDLV169AliasRuleTest);

end.
