unit DLT.V311options.Style;

/// <summary>Ten rules of pure style are off by default since 2.11 and the built-in profile "style" switches them on again.</summary>
/// <remarks>Category v311options. fixtures\uOld.pas and .dfm hold one finding or more of each of the ten.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One form unit with a finding of every rule of style, linted with the defaults, with the profile and with single rules.</summary>
  [TestFixture]
  [Category('v311options')]
  TDLTV311OptionsStyleTest = class
  strict private
    FWork: TC4Fx;
    function Lint(const pMore: TArray<string>): string;
  public
    /// <summary>Copies the sample.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The defaults report none of the ten, --profile style reports each of them (the positive control).</summary>
    [Test] procedure DefaultsAreSilentProfileReportsAll;
    /// <summary>--enable, --rule and the "enabled" list of the settings file each bring one rule back, and only that one.</summary>
    [Test] procedure OneRuleComesBack;
    /// <summary>The profile holds these ten rules and the thirteen of 2.12 (area v312prec); each of the ten is off by default and says why with its figures.</summary>
    [Test] procedure ProfileHoldsTheTenRules;
    /// <summary>A project that switches one of the ten off keeps it off under the profile.</summary>
    [Test] procedure ProjectKeepsItsOwnOff;
    /// <summary>identifier-case-mismatch reports locals and parameters under the profile and under the "enabled" list, as it did when it
    /// was on by default. The names of the index too are reported only when the run names the rule.</summary>
    [Test] procedure CaseRuleKeepsItsUsualForm;
  end;

implementation

uses
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  DLT.Paths,
  DRagLint.Lint.Config;

const
  FIXTURES = 'tests\dltester\areas\v311options\fixtures';
  CASE_FIXTURES = 'tests\lint-project\identifier-case-mismatch';
  CONFIG = 'drag-lint-lint.json';
  UNIT_NAME = 'uOld.pas';
  RULE_CASE = 'identifier-case-mismatch';
  RULE_BLANKS = 'trailing-whitespace';
  PROFILE_STYLE = 'style';
  SINCE_212 = 13;  { DLT.V312prec.Style names them }
  STYLE_RULES: TArray<string> = ['commented-out-code', RULE_BLANKS, 'redundant-begin-end', 'collapsible-if', 'ifthen-to-if-expression',
    'manual-min-max', 'field-name-prefix', RULE_CASE, 'reserved-word-casing', 'dfm-default-component-name'];

procedure TDLTV311OptionsStyleTest.Setup;
begin
  FWork:= TC4Fx.Create('v311optionsstyle');
  FWork.CopyFixture(FIXTURES);
  FWork.Put(CONFIG, '{}');
end;

procedure TDLTV311OptionsStyleTest.TearDown;
begin
  FWork.Free;
end;

function TDLTV311OptionsStyleTest.Lint(const pMore: TArray<string>): string;
begin
  Result:= FWork.Run(TArray<string>.Create('lint', FWork.P(UNIT_NAME)) + pMore).Out;
end;

{ The rules of style that a report names. }
function Named(const pText: string): string;
begin
  var Found: TArray<string>:= nil;
  for var Id: string in STYLE_RULES do
    if pText.Contains(Id) then Found:= Found + [Id];
  Result:= string.Join(',', Found);
end;

procedure TDLTV311OptionsStyleTest.DefaultsAreSilentProfileReportsAll;
begin
  Assert.AreEqual('', Named(Lint([])));
  Assert.AreEqual(string.Join(',', STYLE_RULES), Named(Lint(['--profile', PROFILE_STYLE])));
  FWork.Put(CONFIG, '{"profile":"style"}');
  Assert.AreEqual(string.Join(',', STYLE_RULES), Named(Lint([])), 'the key of the settings file');
end;

procedure TDLTV311OptionsStyleTest.OneRuleComesBack;
begin
  for var Id: string in STYLE_RULES do
  begin
    Assert.AreEqual(Id, Named(Lint(['--enable', Id])), '--enable');
    Assert.AreEqual(Id, Named(Lint(['--rule', Id])), '--rule');
  end;
  FWork.Put(CONFIG, '{"enabled":["' + RULE_BLANKS + '"]}');
  Assert.AreEqual(RULE_BLANKS, Named(Lint([])), '"enabled"');
end;

procedure TDLTV311OptionsStyleTest.ProfileHoldsTheTenRules;
begin
  var Cfg: TLintConfig:= TLintConfig.Load('', '');
  Assert.IsTrue(Cfg.ApplyHouseProfile(TDLPaths.Repo('rules\' + HOUSE_PROFILES_FILE), PROFILE_STYLE));
  Assert.AreEqual<NativeInt>(Length(STYLE_RULES) + SINCE_212, Length(Cfg.EnabledIds), string.Join(',', Cfg.EnabledIds));
  Assert.AreEqual<NativeInt>(0, Length(Cfg.ExplicitlyDisabledIds));
  var Text: string:= FWork.Run(['rules', '--json']).Out;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Text.Substring(Text.IndexOf('{')));
  try
    var Seen: Integer:= 0;
    for var Row: TJSONValue in Root.GetValue<TJSONArray>('rules') do
    begin
      var Id: string:= Row.GetValue<string>('id');
      if not MatchStr(Id, STYLE_RULES) then Continue;
      Inc(Seen);
      Assert.IsTrue(MatchStr(Id, Cfg.EnabledIds), Id + ' is not in the profile');
      Assert.IsFalse(Row.GetValue<Boolean>('default_enabled'), Id);
      var Why: string:= Row.GetValue<string>('default_reason', '');
      Assert.StartsWith('OFF since 2.11, a matter of style: ', Why, Id);
      Assert.Contains(Why, '--profile style', Id);
    end;
    Assert.AreEqual<NativeInt>(Length(STYLE_RULES), Seen);
  finally
    Root.Free;
  end;
  Assert.Contains(FWork.Run(['explain', RULE_BLANKS]).Out, '4,662 findings on four older code bases');
end;

procedure TDLTV311OptionsStyleTest.ProjectKeepsItsOwnOff;
begin
  FWork.Put(CONFIG, '{"disabled":["' + RULE_BLANKS + '"],"profile":"style"}');
  var Text: string:= Named(Lint([]));
  Assert.IsFalse(Text.Contains(RULE_BLANKS), Text);
  Assert.Contains(Text, RULE_CASE);
end;

procedure TDLTV311OptionsStyleTest.CaseRuleKeepsItsUsualForm;
begin
  FWork.CopyFixture(CASE_FIXTURES, 'src');
  FWork.Run(['index', FWork.P('src'), '--db', FWork.Db]);
  var Whole: TArray<string>:= ['lint-all', '--db', FWork.Db, '--library-db', 'none', '--config', FWork.P(CONFIG), '--output', FWork.P('r.txt')];
  Assert.Contains(FWork.Run(Whole + TArray<string>.Create('--enable', RULE_CASE)).Out, RULE_CASE, 'control: the run names the rule');
  Assert.IsFalse(FWork.Run(Whole + TArray<string>.Create('--profile', PROFILE_STYLE)).Out.Contains(RULE_CASE), 'profile');
  FWork.Put(CONFIG, '{"enabled":["' + RULE_CASE + '"]}');
  Assert.IsFalse(FWork.Run(Whole).Out.Contains(RULE_CASE), '"enabled"');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311OptionsStyleTest);

end.
