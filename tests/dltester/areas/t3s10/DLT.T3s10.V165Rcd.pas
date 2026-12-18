unit DLT.T3s10.V165Rcd;

/// <summary>Twin of run_v165_RCD.ps1 (1.65 lane RC-D, PLAN-RULES-166 section 5): loop-index-exceeds-static-array (bug-patterns) and setfocus-in-formcreate (ui) on tests\fixtures\v165\rcd -- each fires on every "// FIRE rule" line (FocusBom.pas is FocusForm with a UTF-8 BOM in front of its text DFM, so the BOM must not silence the rule), stays silent elsewhere, fires in a plain lint-all, the catalogue rows of all four RC-D rules (the .scm pair shift-count-out-of-range / sizeof-managed-type included) -- and the setfocus fixer: one risky edit, --apply writes ActiveControl := Edit1;, the rule is then silent and a second --fix applies nothing.</summary>
/// <remarks>Runner Check lines -> tests, 1:1 (ids = the runner Check names; the four catalogue ids are the runner hashtable keys, whose order the runner leaves open). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3 / DLT.T3s9.Common TT9); findings are read from stdout only. The FIRE ids come from the fixture folder (a new FIRE line is a new test), the per-rule block is DLT.T3s10.Common TT10.RuleBlock. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_RCD.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165RcdTest = class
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
    procedure T1RcdCheck(const pId: string);
  end;

implementation
uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s9.Common,
  DLT.T3s10.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\rcd';
  RULES: array[0..1] of string = ('loop-index-exceeds-static-array', 'setfocus-in-formcreate');
  RULE_FOCUS = 'setfocus-in-formcreate';
  CAT_RULES: array[0..3] of string = ('loop-index-exceeds-static-array', 'setfocus-in-formcreate', 'shift-count-out-of-range', 'sizeof-managed-type');
  CAT_KINDS: array[0..3] of string = ('bug-patterns', 'ui', 'bug-patterns', 'bug-patterns');
  FMT_SILENT = '%s is silent elsewhere (the near-miss and good control cases included)';
  BOM_BYTES: array[0..2] of Byte = ($EF, $BB, $BF);
  ID_ONCE = 'rule fires once on FocusForm.pas before the fix';
  ID_DRY_ONE = 'dry run proposes exactly one edit';
  ID_DRY_RISKY = 'dry run flags the fix risky';
  ID_ACTIVE = 'the OnCreate call became ActiveControl := Edit1;';
  ID_UNTOUCHED = 'the FormShow call and the unbound TOther call are untouched';
  ID_SILENT_AFTER = 'the rule is silent after the fix';
  ID_AGAIN = 'second --fix applies nothing';

function IdDefault(pIndex: Integer): string;
begin
  Result:= RULES[pIndex] + ' fires in a plain lint-all (ON by default)';
end;

function IdCatalog(pIndex: Integer): string;
begin
  Result:= 'rules lists ' + CAT_RULES[pIndex] + ' as a ' + CAT_KINDS[pIndex] + ' warning, default_enabled=true';
end;

/// <summary>The FIRE ids of a rule in the fixture folder plus the FocusBom.pas copies of the FocusForm.pas lines.</summary>
function RuleIdsWithBom(const pDir, pRule: string): TArray<string>;
begin
  Result:= TT10.RuleIds(pDir, pRule, False, FMT_SILENT);
  for var W: string in TT9.Fire(pDir, pRule, False, False) do
    if W.StartsWith('FocusForm.pas:') then
      Result:= Result + ['fires FocusBom.pas:' + W.Substring(Length('FocusForm.pas:'))];
end;

function FocusCount(pFx: TC4Fx; const pFile, pDb, pCfg: string): Integer;
begin
  Result:= Length(TT9.Keys(TT3.Finds(pFx, ['lint', pFile, '--db', pDb, '--config', pCfg, '--rule', RULE_FOCUS])));
end;

procedure TDLT3s10V165RcdTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10rcd');
  try
    var Src: string:= Fx.P('src');
    Fx.CopyFixture(FIXTURE_REL, 'src');
    var Pas: string:= TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(FIXTURE_REL), 'FocusForm.pas'), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Src, 'FocusBom.pas'), TRegEx.Replace(TRegEx.Replace(Pas, 'FocusForm', 'FocusBom', [roIgnoreCase]), 'TfrmFocus', 'TfrmBom', [roIgnoreCase]), TEncoding.ASCII);
    var Dfm: string:= TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(FIXTURE_REL), 'FocusForm.dfm'), TEncoding.ASCII);
    var Body: TBytes:= TEncoding.ASCII.GetBytes(TRegEx.Replace(TRegEx.Replace(Dfm, 'frmFocus', 'frmBom', [roIgnoreCase]), 'TfrmFocus', 'TfrmBom', [roIgnoreCase]));
    var Bom: TBytes:= [BOM_BYTES[0], BOM_BYTES[1], BOM_BYTES[2]];
    TFile.WriteAllBytes(TPath.Combine(Src, 'FocusBom.dfm'), Bom + Body);
    var Db: string:= Fx.P('p.sqlite');
    var Cfg: string:= Fx.P('cfg.json');
    Fx.Put('cfg.json', '{}');
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    for var R: string in RULES do
      TT10.RuleBlock(Fx, FRec, Src, Db, Cfg, R, False, False, FMT_SILENT, 1);
    var All: TArray<string>:= TT10.PlainKeys(Fx, Db, Cfg);
    for var I: Integer:= 0 to High(RULES) do
      FRec.Add(IdDefault(I), TT10.CountRule(All, RULES[I]) >= 1);
    for var I: Integer:= 0 to High(CAT_RULES) do
      TT10.CatalogCheck(Fx, FRec, IdCatalog(I), CAT_RULES[I], CAT_KINDS[I], True);
    // the setfocus fixer
    var F: string:= TPath.Combine(Src, 'FocusForm.pas');
    var N: Integer:= FocusCount(Fx, F, Db, Cfg);
    FRec.Add(ID_ONCE, N = 1, 'got ' + IntToStr(N));
    var Dry: TOrmRun:= TT10.Run(Fx, ['lint', F, '--db', Db, '--config', Cfg, '--fix', '--fix-rule', RULE_FOCUS]);
    FRec.Add(ID_DRY_ONE, TT10.CountLines(Dry.Out, '^\s+replace L') = 1, Dry.Out);
    FRec.Add(ID_DRY_RISKY, C4Rx(Dry.Out, 'risky'), Dry.Out);
    TT10.Run(Fx, ['lint', F, '--db', Db, '--config', Cfg, '--fix', '--fix-rule', RULE_FOCUS, '--apply', '--no-compile-gate']);
    var T: string:= TFile.ReadAllText(F, TEncoding.ASCII);
    FRec.Add(ID_ACTIVE, C4Rx(T, '(?m)^\s*ActiveControl := Edit1;'));
    FRec.Add(ID_UNTOUCHED, TRegEx.Matches(T, 'SetFocus').Count = 2);
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    N:= FocusCount(Fx, F, Db, Cfg);
    FRec.Add(ID_SILENT_AFTER, N = 0, 'got ' + IntToStr(N));
    var Again: TOrmRun:= TT10.Run(Fx, ['lint', F, '--db', Db, '--config', Cfg, '--fix', '--fix-rule', RULE_FOCUS, '--apply', '--no-compile-gate']);
    FRec.Add(ID_AGAIN, not C4Rx(Again.Out, 'applied [1-9]'), Again.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165RcdTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165RcdTest.T1RcdCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folder.</summary>
function Ids: TArray<string>;
begin
  var Dir: string:= TDLPaths.Repo(FIXTURE_REL);
  Result:= nil;
  for var R: string in RULES do
    Result:= Result + RuleIdsWithBom(Dir, R);
  for var I: Integer:= 0 to High(RULES) do
    Result:= Result + [IdDefault(I)];
  for var I: Integer:= 0 to High(CAT_RULES) do
    Result:= Result + [IdCatalog(I)];
  Result:= Result + [ID_ONCE, ID_DRY_ONE, ID_DRY_RISKY, ID_ACTIVE, ID_UNTOUCHED, ID_SILENT_AFTER, ID_AGAIN];
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v165_RCD.ps1 was retired (1.70 TESTCONVCD).
// positive-control: loop-index-exceeds-static-array
// positive-control: setfocus-in-formcreate

initialization
  TC4Registry.Add('T1RcdCheck', Ids);  // dl:ok heavy-initialization@9b86 -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as t3s9
  TDUnitX.RegisterTestFixture(TDLT3s10V165RcdTest);

end.