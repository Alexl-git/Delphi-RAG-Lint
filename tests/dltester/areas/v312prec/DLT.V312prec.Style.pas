unit DLT.V312prec.Style;

/// <summary>Thirteen more rules of pure style are off by default since 2.12; the built-in profile "style" and `--enable` bring them back.</summary>
/// <remarks>fixtures\style\uOldStyle.pas and uRates.pas hold one finding of each of the thirteen. Every silence here has its control: the same
/// run with the profile or with the rule named reports it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The thirteen rules in a plain run, with the profile, one by one, and with their repairs.</summary>
  [TestFixture]
  [Category('v312prec')]
  TDLTV312StyleTest = class
  strict private
    FWork: string;
    function UnitText: string;
    procedure Reindex;
    function Report(const pVerb: string; const pMore: TArray<string>): string;
    procedure Repair(const pMore: TArray<string>);
  public
    /// <summary>Copies the sample and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`lint` and `lint-all` report none of the thirteen by default, and each of them with `--profile style` or the key "profile".</summary>
    [Test] procedure PlainRunsAreSilentTheProfileReportsAll;
    /// <summary>`--enable` brings back one rule and only that one, in both verbs.</summary>
    [Test] procedure OneRuleComesBack;
    /// <summary>`--fix` without a list changes nothing for them; with the profile it writes every certain repair as before.</summary>
    [Test] procedure TheRepairsFollowTheRules;
    /// <summary>`--fix --fix-rule ID` repairs one rule although it is off.</summary>
    [Test] procedure ANamedRepairWorks;
    /// <summary>The catalogue says OFF with the figures and the way back; the rules that the owner keeps are ON.</summary>
    [Test] procedure TheCatalogueSaysWhy;
    /// <summary>A dl:ok mark of a rule that is off is not called stale or unused; with the rule on, it is.</summary>
    [Test] procedure AMarkOfARuleThatIsOffIsLeftAlone;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DRagLint.Lint.RuleCatalog,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  UNIT_NAME = 'uOldStyle.pas';
  STYLE_RULES: TArray<string> = ['consecutive-declaration-section', 'explicit-default-property-reference', 'explicit-tobject-inheritance',
    'free-then-nil-to-freeandnil', 'index-loop-to-for-in', 'inline-assembly', 'length-zero-compare', 'negated-condition-with-else',
    'pascal-style-result', 'pos-for-contains', 'redundant-parentheses', 'uses-global-census', 'with-statement'];
  { the ones whose repair is certain in the sample: written without being named }
  REPAIRED: TArray<string> = ['consecutive-declaration-section', 'explicit-tobject-inheritance', 'free-then-nil-to-freeandnil',
    'index-loop-to-for-in', 'length-zero-compare', 'pascal-style-result', 'pos-for-contains', 'redundant-parentheses'];
  { true for the same places or next to them, and kept ON by the owner }
  STAY_ON: TArray<string> = ['missing-const-param', 'raise-bare-exception', 'nested-with', 'form-unit-not-marked',
    'with-takes-newer-member', 'with-hides-outer-symbol'];

{ The rules of pIds that a report names, in the order of pIds. }
function Named(const pText: string; const pIds: TArray<string>): string;
begin
  var Found: TArray<string>:= nil;
  var Items: TDLFindings:= TDLJson.Findings(pText);
  Assert.IsTrue(Items.Parsed, 'no JSON: ' + pText);
  for var Id: string in pIds do
    for var Item: TDLFinding in Items.Items do
      if Item.Rule = Id then
      begin
        Found:= Found + [Id];
        Break;
      end;
  Result:= string.Join(',', Found);
end;

procedure TDLTV312StyleTest.Setup;
begin
  TDLProcess.PlainDefaults:= True;  { the subject is a run without --enable }
  FWork:= TDLWorkDir.New('v312precstyle');
  TDirectory.Copy(TDLPaths.Repo('tests\dltester\areas\v312prec\fixtures\style'), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'lint.json'), '{}', TEncoding.ASCII);
  Reindex;
end;

procedure TDLTV312StyleTest.TearDown;
begin
  TDLProcess.PlainDefaults:= False;
  TDLWorkDir.Drop(FWork);
end;

function TDLTV312StyleTest.UnitText: string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(FWork, 'src\' + UNIT_NAME));
end;

procedure TDLTV312StyleTest.Reindex;
begin
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'm.sqlite'), '--library-db', 'none'], FWork);
end;

function TDLTV312StyleTest.Report(const pVerb: string; const pMore: TArray<string>): string;
begin
  var Args: TArray<string>:= [pVerb];
  if pVerb = 'lint' then Args:= Args + [TPath.Combine(FWork, 'src\' + UNIT_NAME)] else Args:= Args + ['--no-reindex'];
  Result:= TDLEngine.Run(Args + ['--db', TPath.Combine(FWork, 'm.sqlite'), '--library-db', 'none', '--json', '--quiet',
    '--config', TPath.Combine(FWork, 'lint.json')] + pMore, FWork).StdOut;
end;

procedure TDLTV312StyleTest.Repair(const pMore: TArray<string>);
begin
  TDLEngine.Run(TArray<string>.Create('lint-all', '--db', TPath.Combine(FWork, 'm.sqlite'), '--library-db', 'none', '--config',
    TPath.Combine(FWork, 'lint.json'), '--fix', '--apply', '--no-compile-gate', '--no-backup') + pMore, FWork);
  Reindex;
end;

procedure TDLTV312StyleTest.PlainRunsAreSilentTheProfileReportsAll;
begin
  var All: string:= string.Join(',', STYLE_RULES);
  for var Verb: string in ['lint', 'lint-all'] do
  begin
    Assert.AreEqual('', Named(Report(Verb, []), STYLE_RULES), Verb);
    Assert.AreEqual(All, Named(Report(Verb, ['--profile', 'style']), STYLE_RULES), Verb + ' --profile style');
  end;
  TFile.WriteAllText(TPath.Combine(FWork, 'lint.json'), '{"profile":"style"}', TEncoding.ASCII);
  for var Verb: string in ['lint', 'lint-all'] do
    Assert.AreEqual(All, Named(Report(Verb, []), STYLE_RULES), Verb + ', the key of the settings file');
end;

procedure TDLTV312StyleTest.OneRuleComesBack;
begin
  for var Id: string in STYLE_RULES do
    for var Verb: string in ['lint', 'lint-all'] do
      Assert.AreEqual(Id, Named(Report(Verb, ['--enable', Id]), STYLE_RULES), Verb);
end;

procedure TDLTV312StyleTest.TheRepairsFollowTheRules;
begin
  var Before: string:= UnitText;
  Repair([]);
  Assert.AreEqual(Before, UnitText, 'a plain --fix repairs none of them');
  Repair(['--profile', 'style']);
  Repair(['--profile', 'style']);  { two of them share a statement: the second run writes the one that had to wait }
  Assert.AreEqual('', Named(Report('lint-all', ['--profile', 'style']), REPAIRED));
  var After: string:= UnitText;
  for var Line: string in ['  TBox = class'#13#10, 'if AName = '''' then', 'AName.Contains(''box'')', 'FreeAndNil(Box);', ' in Names do'] do
    Assert.Contains(After, Line);
end;

procedure TDLTV312StyleTest.ANamedRepairWorks;
begin
  var Whole: string:= UnitText;
  for var Id: string in REPAIRED do
  begin
    TFile.WriteAllText(TPath.Combine(FWork, 'src\' + UNIT_NAME), Whole, TEncoding.ASCII);
    Reindex;
    Repair(['--fix-rule', Id]);
    Assert.AreNotEqual(Whole, UnitText, Id);
    Assert.AreEqual('', Named(Report('lint-all', ['--enable', Id]), [Id]), Id + ' is gone');
  end;
end;

procedure TDLTV312StyleTest.TheCatalogueSaysWhy;
begin
  var Seen: Integer:= 0;
  for var Rule: TRuleInfo in TRuleCatalog.BuildCatalog(TDLPaths.Repo('rules'), '', False) do
    if MatchStr(Rule.Id, STYLE_RULES) then
    begin
      Inc(Seen);
      Assert.IsFalse(Rule.DefaultEnabled, Rule.Id);
      Assert.StartsWith('OFF since 2.12, a matter of style: ', Rule.DefaultReason, Rule.Id);
      Assert.Contains(Rule.DefaultReason, ' were read, ', Rule.Id);
      Assert.EndsWith('--profile style switches the rules of style on again', Rule.DefaultReason, Rule.Id);
    end
    else if MatchStr(Rule.Id, STAY_ON) then
    begin
      Inc(Seen);
      Assert.IsTrue(Rule.DefaultEnabled, Rule.Id + ' stays ON');
    end;
  Assert.AreEqual<Integer>(Length(STYLE_RULES) + Length(STAY_ON), Seen);
  Assert.Contains(TDLEngine.Run(['explain', 'with-statement'], FWork).StdOut, '23,610 findings');
end;

procedure TDLTV312StyleTest.AMarkOfARuleThatIsOffIsLeftAlone;
const
  MARKS: TArray<string> = ['review-marker-stale', 'review-marker-unused'];
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'src\' + UNIT_NAME),
    UnitText.Replace('    Height := 20;', '    Height := 20;  // dl:ok with-statement@1234 -- a mark that covers nothing'), TEncoding.ASCII);
  Reindex;
  Assert.AreEqual('', Named(Report('lint-all', []), MARKS));
  Assert.AreNotEqual('', Named(Report('lint-all', ['--profile', 'style']), MARKS), 'control: with the rule on, the mark is judged');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312StyleTest);

end.
