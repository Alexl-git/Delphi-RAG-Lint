unit DLT.V300legacy.Profile;

/// <summary>The built-in profile "legacy" for old programs, and the "profile" key of drag-lint-lint.json that names a profile
/// for every run.</summary>
/// <remarks>Category v300legacy.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One unit with style findings and one with statement, linted with and without the profile.</summary>
  [TestFixture]
  [Category('v300legacy')]
  TDLTV300LegacyProfileTest = class
  strict private
    FWork: TC4Fx;
    function Lint(const pMore: TArray<string>): string;
  public
    /// <summary>Writes the sample.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>--profile legacy drops the style findings and keeps the with statements; --profile style reports both.</summary>
    [Test] procedure ProfileDropsStyleOnly;
    /// <summary>Every rule of the profile exists and is on by default or in the profile style: the list has no dead entry.</summary>
    [Test] procedure ProfileNamesDefaultRules;
    /// <summary>The wiki page decides about every default rule of naming, structure, refactoring and modernize, and says the same as the profile.</summary>
    [Test] procedure WikiDecidesEveryRule;
    /// <summary>"profile" in drag-lint-lint.json applies to lint and to lint-all.</summary>
    [Test] procedure ConfigKeyApplies;
    /// <summary>--profile, and the project setting lint.profile, win over the key.</summary>
    [Test] procedure KeyIsTheLastChoice;
    /// <summary>A key that is no text ends the run with a message, not with a full report.</summary>
    [Test] procedure MalformedKeyIsRefused;
    /// <summary>A name that does not exist ends the run with exit 2, no finding and the list of the known names: from --profile,
    /// from the "profile" key and from the project setting lint.profile, for lint and for lint-all.</summary>
    [Test] procedure UnknownNameIsRefused;
    /// <summary>Counter example: every kind of name that exists is taken, in any letter case.</summary>
    [Test] procedure KnownNamesAreTaken;
    /// <summary>The editor path lints with the plain config and says what is wrong; with a good name it says nothing.</summary>
    [Test] procedure EditorSaysUnknownName;
    /// <summary>The editor path (LoadForIde) reads the key as the command line does.</summary>
    [Test] procedure EditorReadsTheKey;
    /// <summary>The writer of the settings page sets and removes the key, keeps every other key, and a later save keeps the key.</summary>
    [Test] procedure WriterKeepsTheRest;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.RuleCounts,
  DRagLint.Lint.Config,
  DRagLint.Lint.ConfigWriter;

const
  CONFIG = 'drag-lint-lint.json';
  WIKI = 'docs\wiki\house-profiles.md';
  RULES_DIR = 'rules';
  DECIDED: TArray<string> = ['naming', 'structure', 'refactoring', 'modernize'];

procedure TDLTV300LegacyProfileTest.Setup;
begin
  FWork:= TC4Fx.Create('v300legacyprofile');
  FWork.Put('uOld.pas', 'unit uOld;'#10'interface'#10'Procedure Run(A: TObject);'#10'implementation'#10'Procedure Run(A: TObject);'#10'begin'#10 +
    '  with A do Free; '#10'end;'#10'end.'#10);
end;

procedure TDLTV300LegacyProfileTest.TearDown;
begin
  FWork.Free;
end;

function TDLTV300LegacyProfileTest.Lint(const pMore: TArray<string>): string;
begin
  Result:= FWork.Run(TArray<string>.Create('lint', FWork.P('uOld.pas')) + pMore).Out;
end;

procedure CheckText(const pText: string; pStyle: Boolean);
begin
  Assert.Contains(pText, 'with-statement');
  Assert.AreEqual(pStyle, pText.Contains('trailing-whitespace'), pText);
  Assert.AreEqual(pStyle, pText.Contains('reserved-word-casing'), pText);
end;

procedure TDLTV300LegacyProfileTest.ProfileDropsStyleOnly;
begin
  CheckText(Lint(['--profile', 'style']), True);
  CheckText(Lint(['--profile', 'legacy']), False);
end;

{ The default-on rules of `rules --json`: id -> category. The caller frees the dictionary. }
function DefaultRules(pWork: TC4Fx): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  var Text: string:= pWork.Run(['rules', '--json']).Out;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Text.Substring(Text.IndexOfAny(['[', '{'])));
  try
    var Rows: TJSONArray:= if Root is TJSONArray then TJSONArray(Root) else Root.GetValue<TJSONArray>('rules');
    for var Row: TJSONValue in Rows do
      if Row.GetValue<Boolean>('default_enabled', False) then Result.AddOrSetValue(Row.GetValue<string>('id'), Row.GetValue<string>('category'));
  finally
    Root.Free;
  end;
end;

{ The rules of style that profile style switches on; they are off by default since 2.11. }
function StyleRules: TArray<string>;
begin
  var Cfg: TLintConfig:= TLintConfig.Load('', '');
  Assert.IsTrue(Cfg.ApplyHouseProfile(TDLPaths.Repo(RULES_DIR + '\' + HOUSE_PROFILES_FILE), 'style'));
  Result:= Cfg.EnabledIds;
end;

function LegacyRules: TArray<string>;begin
  var Cfg: TLintConfig:= TLintConfig.Load('', '');
  Assert.IsTrue(Cfg.ApplyHouseProfile(TDLPaths.Repo(RULES_DIR + '\' + HOUSE_PROFILES_FILE), 'legacy'));
  Result:= Cfg.ExplicitlyDisabledIds;
end;

procedure TDLTV300LegacyProfileTest.ProfileNamesDefaultRules;
begin
  var Rules: TDictionary<string, string>:= DefaultRules(FWork);
  try
    Assert.IsTrue(Length(LegacyRules) > 30);
    for var Id: string in LegacyRules do
      Assert.IsTrue(Rules.ContainsKey(Id) or MatchStr(Id, StyleRules) or MatchStr(Id, RULES_OFF_SINCE_212)
        or MatchStr(Id, RULES_OFF_SINCE_213), Id + ' is neither on by default nor in the profile style');
  finally
    Rules.Free;
  end;
end;

procedure TDLTV300LegacyProfileTest.WikiDecidesEveryRule;
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo(WIKI));
  var Left, Stays: TArray<string>;
  { rows of the two tables: | `rule` | off | reason | and | `rule` | on | reason | }
  for var Hit: TMatch in TRegEx.Matches(Text, '(?m)^\| `([a-z0-9-]+)` \| (on|off) \| [^|]{10,} \|\r?$') do
    if Hit.Groups[2].Value = 'off' then Left:= Left + [Hit.Groups[1].Value] else Stays:= Stays + [Hit.Groups[1].Value];
  for var Id: string in LegacyRules do Assert.IsTrue(MatchStr(Id, Left), Id + ': the profile leaves it out, the wiki page has no "off" row');
  for var Id: string in Left do Assert.IsTrue(MatchStr(Id, LegacyRules), Id + ': the wiki page says off, the profile does not');
  var Open: TArray<string>:= nil;
  var Rules: TDictionary<string, string>:= DefaultRules(FWork);
  try
    for var Rule: TPair<string, string> in Rules do
      if MatchStr(Rule.Value, DECIDED) and not MatchStr(Rule.Key, Left + Stays) then Open:= Open + [Rule.Key];
  finally
    Rules.Free;
  end;
  Assert.AreEqual('', string.Join(', ', Open), 'default-on rules without a decision: add a row to ' + WIKI + ' (can the finding be an error or hide one?), and an "off" one to profile legacy too');
end;

procedure TDLTV300LegacyProfileTest.ConfigKeyApplies;
begin
  FWork.Put(CONFIG, '{"profile":"legacy"}');
  CheckText(Lint([]), False);
  FWork.Run(['index', FWork.Work, '--db', FWork.Db]);
  CheckText(FWork.Run(['lint-all', '--db', FWork.Db, '--library-db', 'none', '--output', FWork.P('r.txt')]).Out, False);
end;

procedure TDLTV300LegacyProfileTest.KeyIsTheLastChoice;
begin
  FWork.Put(CONFIG, '{"profile":"legacy","profiles":{"mine":{"disabled":["empty-except"],"enabled":["trailing-whitespace","reserved-word-casing"]}}}');
  CheckText(Lint(['--profile', 'mine']), True);
  FWork.Put('_D-RAG\drag-lint-project.json', '{"lint":{"profile":"mine"}}');
  CheckText(Lint([]), True);
end;

procedure TDLTV300LegacyProfileTest.MalformedKeyIsRefused;
begin
  FWork.Put(CONFIG, '{"profile":7}');
  var Run: TDLRunResult:= TDLEngine.Run(['lint', FWork.P('uOld.pas')], FWork.Work, True); { pAllowCrash: a bad config ends the run with FATAL on purpose }
  Assert.Contains(Run.Both, '"profile" must be the name of a profile');
  Assert.IsFalse(Run.Both.Contains('with-statement'), Run.Both);
end;

procedure CheckRefused(const pRun: TC4Res; const pWhere: string);
begin
  Assert.AreEqual(2, pRun.Code, pRun.Out);
  Assert.Contains(pRun.Out, 'unknown profile "legcay" (' + pWhere);
  Assert.Contains(pRun.Out, 'Known profiles: mine, ');
  for var Name: string in ['dl-house', 'legacy', 'cwe-top25'] do Assert.Contains(pRun.Out, Name);
  Assert.IsFalse(pRun.Out.Contains('with-statement'), pRun.Out);
end;

procedure TDLTV300LegacyProfileTest.UnknownNameIsRefused;
const
  MINE = '"profiles":{"mine":{"disabled":["empty-except"]}}';
begin
  FWork.Run(['index', FWork.Work, '--db', FWork.P('_D-RAG\old.sqlite')]); { in _D-RAG: lint-all finds the project settings beside its index }
  var OneFile: TArray<string>:= ['lint', FWork.P('uOld.pas')];
  var Whole: TArray<string>:= ['lint-all', '--db', FWork.P('_D-RAG\old.sqlite'), '--library-db', 'none', '--output', FWork.P('r.txt')];
  for var Args: TArray<string> in TArray<TArray<string>>.Create(OneFile, Whole) do
  begin
    FWork.Put(CONFIG, '{' + MINE + '}');
    CheckRefused(FWork.Run(Args + TArray<string>.Create('--profile', 'legcay')), '--profile)');
    FWork.Put(CONFIG, '{"profile":"legcay",' + MINE + '}');
    CheckRefused(FWork.Run(Args), '"profile" in ');
    FWork.Put(CONFIG, '{' + MINE + '}');
    FWork.Put('_D-RAG\drag-lint-project.json', '{"lint":{"profile":"legcay"}}');
    CheckRefused(FWork.Run(Args), 'the setting lint.profile)');
    FWork.Put('_D-RAG\drag-lint-project.json', '{}');
  end;
end;

procedure TDLTV300LegacyProfileTest.KnownNamesAreTaken;
begin
  FWork.Put(CONFIG, '{"profiles":{"mine":{"disabled":["empty-except"]}}}');
  for var Name: string in ['mine', 'legacy', 'LEGACY', 'cwe', 'CERT', 'dl-house'] do
    Assert.IsFalse(Lint(['--profile', Name]).Contains('unknown profile'), Name);
end;

procedure TDLTV300LegacyProfileTest.EditorSaysUnknownName;
begin
  FWork.Put(CONFIG, '{"profile":"legcay"}');
  var Cfg: TLintConfig:= TLintConfig.LoadForIde(FWork.P(CONFIG), TDLPaths.Repo(RULES_DIR), FWork.P('uOld.pas'));
  Assert.IsTrue(Cfg.IsEnabled('trailing-whitespace'));
  Assert.StartsWith('unknown profile "legcay" ("profile" in ', Cfg.ProfileProblem);
  Assert.Contains(Cfg.ProfileProblem, 'legacy');
  for var Name: string in ['legacy', 'cwe', ''] do
  begin
    FWork.Put(CONFIG, '{"profile":"' + Name + '"}');
    Assert.AreEqual('', TLintConfig.LoadForIde(FWork.P(CONFIG), TDLPaths.Repo(RULES_DIR), FWork.P('uOld.pas')).ProfileProblem, Name);
  end;
end;

procedure TDLTV300LegacyProfileTest.EditorReadsTheKey;
begin
  FWork.Put(CONFIG, '{"profile":"legacy"}');
  var Cfg: TLintConfig:= TLintConfig.LoadForIde(FWork.P(CONFIG), TDLPaths.Repo(RULES_DIR), FWork.P('uOld.pas'));
  Assert.IsFalse(Cfg.IsEnabled('trailing-whitespace'));
  Assert.IsTrue(Cfg.IsEnabled('with-statement'));
  FWork.Put(CONFIG, '{}');
  Cfg:= TLintConfig.LoadForIde(FWork.P(CONFIG), TDLPaths.Repo(RULES_DIR), FWork.P('uOld.pas'));
  Assert.IsTrue(Cfg.IsEnabled('trailing-whitespace'), 'control');
end;

procedure TDLTV300LegacyProfileTest.WriterKeepsTheRest;
begin
  FWork.Put(CONFIG, '{"disabled":["empty-except"],"exclude_paths":["*\\gen\\*"]}');
  TLintConfigWriter.SetActiveProfile(FWork.P(CONFIG), 'legacy');
  var Cfg: TLintConfig:= TLintConfig.Load(FWork.P(CONFIG), '');
  Assert.AreEqual('legacy', Cfg.ActiveProfile);
  Assert.IsFalse(Cfg.IsEnabled('empty-except'));
  Assert.IsTrue(Cfg.IsPathExcluded('C:\a\gen\x.pas'));
  TLintConfigWriter.SaveToFile(FWork.P(CONFIG), Cfg);
  Assert.AreEqual('legacy', TLintConfig.Load(FWork.P(CONFIG), '').ActiveProfile, 'a save of the page keeps the key');
  TLintConfigWriter.SetActiveProfile(FWork.P(CONFIG), '');
  Assert.IsFalse(FWork.Text(CONFIG).Contains('"profile"'), FWork.Text(CONFIG));
  TLintConfigWriter.SetActiveProfile(FWork.P('new.json'), 'legacy');
  Assert.AreEqual('legacy', TLintConfig.Load(FWork.P('new.json'), '').ActiveProfile, 'the file is made');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300LegacyProfileTest);

end.