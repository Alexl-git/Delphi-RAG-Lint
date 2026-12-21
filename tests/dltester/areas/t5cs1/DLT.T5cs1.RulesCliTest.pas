unit DLT.T5cs1.RulesCliTest;

/// <summary>Twin of run_rules_cli_test.ps1: the `rules` verb (rules-catalog): `rules --json --rules-dir &lt;repo&gt;\rules` has a rules array of 100+ entries, too-many-parameters is a builtin of category complexity with threshold 7, goto-statement is an scm rule, the summary has total 100+ and 8+ per-category entries; the text mode has a "rules across N categories" header and --category naming lists reserved-word-casing; a sidecar JSON honours its category key (modernize) and falls back to other, and its fix key makes the rule fixable; the four clippy builtins are registered and the policy / modernize categories exist.</summary>
/// <remarks>23 runner checks -> 23 tests, 1:1 (the last three: every category the exe reports is a canonical bucket of RuleCatalogTests.dpr, and negated-condition-with-else is refactoring). Every engine call is a SPAWNED engine with an absolute --rules-dir (the runner runs with the repo as cwd and the relative rules folder); the sidecar folders are scratch folders. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rules_cli_test.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1RulesCliTestTest = class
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
    procedure T1RulesCliTestCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T5cs1.Common;

const
  ID_01 = 'json has rules array';
  ID_02 = 'json rule count >= 100';
  ID_03 = 'too-many-parameters present';
  ID_04 = 'too-many-parameters category complexity';
  ID_05 = 'too-many-parameters source builtin';
  ID_06 = 'too-many-parameters has threshold=7';
  ID_07 = 'goto-statement present + scm';
  ID_08 = 'summary total > 0';
  ID_09 = 'summary has per-category';
  ID_10 = 'text mode has a counts header';
  ID_11 = 'category filter naming mentions reserved-word-casing';
  ID_12 = 'sidecar category key is honoured (modernize)';
  ID_13 = 'sidecar without category falls back to other';
  ID_14 = 'sidecar fix key makes the rule fixable';
  ID_15 = 'sidecar without fix key is not fixable';
  ID_16 = 'clippy builtin loop-condition-invariant registered';
  ID_17 = 'clippy builtin disallowed-method registered';
  ID_18 = 'clippy builtin index-loop-to-for-in registered';
  ID_19 = 'clippy builtin duplicate-unit-on-search-path registered';
  ID_20 = 'policy + modernize categories exist';
  ID_21 = 'canonical bucket list parsed from the dpr';
  ID_22 = 'every rules --json category is canonical (off-list: )';
  ID_23 = 'negated-condition-with-else is refactoring (sibling of use-last-element)';
  MIN_CANON_BUCKETS = 20;

  MIN_RULES = 100;
  MIN_CATEGORIES = 8;
  MIN_POLICY_RULES = 3;

/// <summary>The rule object with id pId; nil when absent.</summary>
function RuleOf(pRules: TJSONArray; const pId: string): TJSONObject;
begin
  Result:= nil;
  if pRules <> nil then
    for var R: TJSONValue in pRules do
      if (R is TJSONObject) and (TT5.JStr(R, 'id') = pId) then
        Exit(TJSONObject(R));
end;

/// <summary>Number of rules whose category equals pCat.</summary>
function InCategory(pRules: TJSONArray; const pCat: string): Integer;
begin
  Result:= (if pRules = nil then 0 else TT5.CountWhere(pRules, 'category', pCat));
end;

/// <summary>The rules array of one `rules --json --rules-dir pDir` run (owned by pKeep).</summary>
function RulesOf(pFx: TC4Fx; const pDir: string; pKeep: TObjectList<TJSONValue>): TJSONArray;
begin
  var J: TJSONValue:= TT5.Parse(TT3.Go(pFx, ['rules', '--json', '--rules-dir', pDir]).StdOut, pKeep);
  var A: TJSONValue:= (if J = nil then nil else J.FindValue('rules'));
  Result:= (if A is TJSONArray then TJSONArray(A) else nil);
end;

procedure TDLT5cs1RulesCliTestTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1rulescli');
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    var RulesDir: string:= TDLPaths.Repo('rules');
    var J: TJSONValue:= TT5.Parse(TT3.Go(Fx, ['rules', '--json', '--rules-dir', RulesDir]).StdOut, Keep);
    var Rules: TJSONArray:= (if (J <> nil) and (J.FindValue('rules') is TJSONArray) then TJSONArray(J.FindValue('rules')) else nil);
    FRec.Add(ID_01, Rules <> nil);
    FRec.Add(ID_02, (Rules <> nil) and (Rules.Count >= MIN_RULES));
    var Tmp: TJSONObject:= RuleOf(Rules, 'too-many-parameters');
    FRec.Add(ID_03, Tmp <> nil);
    FRec.Add(ID_04, (Tmp <> nil) and (TT5.JStr(Tmp, 'category') = 'complexity'));
    FRec.Add(ID_05, (Tmp <> nil) and (TT5.JStr(Tmp, 'source') = 'builtin'));
    var Pr: TJSONValue:= (if Tmp = nil then nil else Tmp.FindValue('params'));
    FRec.Add(ID_06, (Pr is TJSONArray) and (TJSONArray(Pr).Count = 1) and (TT5.JStr(TJSONArray(Pr).Items[0], 'name') = 'threshold')
      and (TT5.JStr(TJSONArray(Pr).Items[0], 'default') = '7'));
    var GotoRule: TJSONObject:= RuleOf(Rules, 'goto-statement');
    FRec.Add(ID_07, (GotoRule <> nil) and (TT5.JStr(GotoRule, 'source') = 'scm'));
    FRec.Add(ID_08, (J <> nil) and (StrToIntDef(TT5.JStr(J, 'summary.total'), 0) >= MIN_RULES));
    var Pc: TJSONValue:= (if J = nil then nil else J.FindValue('summary.per_category'));
    FRec.Add(ID_09, (Pc is TJSONArray) and (TJSONArray(Pc).Count >= MIN_CATEGORIES));
    FRec.Add(ID_10, C4Rx(TT3.Go(Fx, ['rules', '--rules-dir', RulesDir]).StdOut, 'rules across \d+ categories'));
    FRec.Add(ID_11, C4Rx(TT3.Go(Fx, ['rules', '--category', 'naming', '--rules-dir', RulesDir]).StdOut, 'reserved-word-casing'));
    var CatDir: string:= Fx.P('cat');
    TDirectory.CreateDirectory(CatDir);
    TFile.WriteAllText(TPath.Combine(CatDir, 'zz-with-category.json'), '{"id":"zz-with-category","severity":"hint","message":"m","category":"modernize"}', TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(CatDir, 'zz-no-category.json'), '{"id":"zz-no-category","severity":"hint","message":"m"}', TEncoding.ASCII);
    var CatRules: TJSONArray:= RulesOf(Fx, CatDir, Keep);
    var WithCat: TJSONObject:= RuleOf(CatRules, 'zz-with-category');
    var NoCat: TJSONObject:= RuleOf(CatRules, 'zz-no-category');
    FRec.Add(ID_12, (WithCat <> nil) and (TT5.JStr(WithCat, 'category') = 'modernize'));
    FRec.Add(ID_13, (NoCat <> nil) and (TT5.JStr(NoCat, 'category') = 'other'));
    var FixDir: string:= Fx.P('fix');
    TDirectory.CreateDirectory(FixDir);
    TFile.WriteAllText(TPath.Combine(FixDir, 'zz-with-fix.json'), '{"id":"zz-with-fix","severity":"hint","message":"m","fix":{"replace":"{x}"}}', TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(FixDir, 'zz-without-fix.json'), '{"id":"zz-without-fix","severity":"hint","message":"m"}', TEncoding.ASCII);
    var FixRules: TJSONArray:= RulesOf(Fx, FixDir, Keep);
    var WithFix: TJSONObject:= RuleOf(FixRules, 'zz-with-fix');
    var NoFix: TJSONObject:= RuleOf(FixRules, 'zz-without-fix');
    FRec.Add(ID_14, (WithFix <> nil) and (TT5.JStr(WithFix, 'fixable') = 'true'));
    FRec.Add(ID_15, (NoFix <> nil) and (TT5.JStr(NoFix, 'fixable') = 'false'));
    FRec.Add(ID_16, (Rules <> nil) and (TT5.CountWhere(Rules, 'id', 'loop-condition-invariant') = 1));
    FRec.Add(ID_17, (Rules <> nil) and (TT5.CountWhere(Rules, 'id', 'disallowed-method') = 1));
    FRec.Add(ID_18, (Rules <> nil) and (TT5.CountWhere(Rules, 'id', 'index-loop-to-for-in') = 1));
    FRec.Add(ID_19, (Rules <> nil) and (TT5.CountWhere(Rules, 'id', 'duplicate-unit-on-search-path') = 1));
    FRec.Add(ID_20, (InCategory(Rules, 'policy') >= MIN_POLICY_RULES) and (InCategory(Rules, 'modernize') >= 1));
    var DprText: string:= TFile.ReadAllText(TDLPaths.Repo('tests\rules-catalog\RuleCatalogTests.dpr'));
    var Bm: TMatch:= TRegEx.Match(DprText, 'CanonicalBuckets: array\[[^\]]*\] of string = \((.*?)\);', [roSingleLine]);
    var Canon: TStringList:= TStringList.Create;
    try
      for var M: TMatch in TRegEx.Matches(TRegEx.Replace(Bm.Groups[1].Value, '\{[^}]*\}', ''), '''([a-z-]+)''') do
        Canon.Add(M.Groups[1].Value);
      FRec.Add(ID_21, Canon.Count >= MIN_CANON_BUCKETS);
      var OffList: string:= '';
      if Rules <> nil then
        for var R: TJSONValue in Rules do
          if Canon.IndexOf(TT5.JStr(R, 'category')) < 0 then
            OffList:= OffList + (if OffList = '' then '' else ', ') + TT5.JStr(R, 'id') + '=' + TT5.JStr(R, 'category');
      FRec.Add(ID_22, (Rules <> nil) and (OffList = ''));
    finally
      Canon.Free;
    end;
    var Ncwe: TJSONObject:= RuleOf(Rules, 'negated-condition-with-else');
    FRec.Add(ID_23, (Ncwe <> nil) and (TT5.JStr(Ncwe, 'category') = 'refactoring'));  finally
    Keep.Free;
    Fx.Free;
  end;
end;

procedure TDLT5cs1RulesCliTestTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1RulesCliTestTest.T1RulesCliTestCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RulesCliTestCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08, ID_09, ID_10, ID_11, ID_12, ID_13, ID_14, ID_15, ID_16, ID_17, ID_18, ID_19, ID_20, ID_21, ID_22, ID_23]);
  TDUnitX.RegisterTestFixture(TDLT5cs1RulesCliTestTest);

end.
