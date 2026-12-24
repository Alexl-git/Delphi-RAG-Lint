unit DLT.V240ruleesc25.Escapes;

/// <summary>Tests of RULEESC25: a .scm string keeps only the escapes n, r, t, 0, backslash and double quote; any other `\c`
/// loses its backslash, so a regex written `"\w+"` reaches the regex engine as `w+` and the rule is silently dead. The loader
/// must say so (RULE-LOAD-WARN, rule file and line, the escape), must say so for a predicate regex that does not compile,
/// and must stay silent for a correctly written `\\w`.</summary>
/// <remarks>Pure checks on ScmRuleWarnings, one in-process lint that reads the warnings off stderr, a sweep of every shipped
/// rules\*.scm (zero warnings), and two rules (string-index-base, inherited-bare) that carried the bug. Category v240ruleesc25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The escape and regex warnings of the .scm rules loader.</summary>
  [TestFixture]
  [Category('v240ruleesc25')]
  TDLV240Ruleesc25Test = class
  public
    /// <summary>`\w` in a #match? string: one warning, on the line of the string, naming the escape. RED on 2.3.0 (no check).</summary>
    [Test] procedure SwallowedEscapeIsReportedWithLineAndName;
    /// <summary>Control: the same regex written `\\w` gives no warning.</summary>
    [Test] procedure DoubledBackslashIsSilent;
    /// <summary>Control: n r t 0 backslash and quote are real tree-sitter escapes; a `\w` inside a comment is not read.</summary>
    [Test] procedure ValidEscapesAndCommentsAreSilent;
    /// <summary>A #match? regex that does not compile is reported; the same text in #eq? or as an anonymous node is not.</summary>
    [Test] procedure UncompilableRegexIsReportedOnlyInRegexPredicates;
    /// <summary>An in-process lint with a dead rule and a sound rule: stderr carries RULE-LOAD-WARN for the dead one only.</summary>
    [Test] procedure LoaderPrintsRuleLoadWarnForTheDeadRuleOnly;
    /// <summary>Every shipped rules\*.scm gives zero warnings (and the sweep saw the rules: positive control).</summary>
    [Test] procedure ShippedRulesAreClean;
    /// <summary>string-index-base: Copy/Delete with index 0 on a `string[20]` fires (its `string\[\d+\]` arm was dead).</summary>
    [Test] procedure StringIndexBaseFiresOnShortStringType;
    /// <summary>inherited-bare: a bare `inherited;` fires, `inherited Foo;` does not.</summary>
    [Test] procedure InheritedBareStillFiresOnlyOnTheBareForm;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Parser.Delphi13,
  DRagLint.Lint.QueryRules,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V210ruletext.Common;

const
  HIT = '// HIT';
  MIN_RULES = 100;

function Scm(const pLines: array of string): string;
begin
  Result:= string.Join(#10, pLines) + #10;
end;

// positive-control: this test also asserts the escape name
procedure TDLV240Ruleesc25Test.SwallowedEscapeIsReportedWithLineAndName;
begin
  var W: TArray<TScmWarning>:= ScmRuleWarnings(Scm(['; a rule', '((identifier) @warn', '  (#match? @warn "^a\w+$"))']));
  Assert.AreEqual(1, Integer(Length(W)), 'one warning');
  Assert.AreEqual(3, W[0].Line, 'the line of the string');
  Assert.Contains(W[0].Message, '\w', 'names the escape');
end;

procedure TDLV240Ruleesc25Test.DoubledBackslashIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(ScmRuleWarnings(Scm(['((identifier) @warn', '  (#match? @warn "^a\\w+\\.x$"))'])))), 'no warning');
end;

procedure TDLV240Ruleesc25Test.ValidEscapesAndCommentsAreSilent;
begin
  var Text: string:= Scm(['; the old form "\w+" and \s are in a comment', '((identifier) @warn',
    '  (#not-match? @warn "a\nb\rc\td\0e\\f\"g"))']);
  Assert.AreEqual(0, Integer(Length(ScmRuleWarnings(Text))), 'no warning');
end;

procedure TDLV240Ruleesc25Test.UncompilableRegexIsReportedOnlyInRegexPredicates;
begin
  var W: TArray<TScmWarning>:= ScmRuleWarnings(Scm(['((identifier) @warn', '  (#match? @warn "(abc"))']));
  Assert.AreEqual(1, Integer(Length(W)), 'unbalanced group in #match?');
  Assert.AreEqual(2, W[0].Line, 'line');
  Assert.AreEqual(0, Integer(Length(ScmRuleWarnings(Scm(['((identifier) @warn', '  (#eq? @warn "(abc"))'])))), '#eq? takes a plain string');
  Assert.AreEqual(0, Integer(Length(ScmRuleWarnings(Scm(['((identifier) @warn', '  (#match? @warn "^(abc)$"))'])))), 'a sound regex (control)');
end;

procedure TDLV240Ruleesc25Test.LoaderPrintsRuleLoadWarnForTheDeadRuleOnly;
begin
  var Dir: string:= TDLWorkDir.New('resc');
  try
    TFile.WriteAllText(TPath.Combine(Dir, 'dlt-dead.scm'), '((identifier) @warn (#match? @warn "^Z\w+$"))', TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'dlt-good.scm'), '((identifier) @warn (#match? @warn "^Z\\w+$"))', TEncoding.ASCII);
    TQueryRuleLoader.ClearCompiledCache;
    var R: TDLRunResult:= TDLEngine.RunInProc(['lint', TDLPaths.Repo('tests\lint\assert-call.pas'), '--json', '--rules-dir', Dir]);
    Assert.Contains(R.StdErr, 'RULE-LOAD-WARN', 'warning printed; stderr=' + R.StdErr);
    Assert.Contains(R.StdErr, 'dlt-dead.scm:1', 'names the rule file and line');
    Assert.Contains(R.StdErr, '\w', 'names the escape');
    Assert.IsFalse(R.StdErr.Contains('dlt-good.scm'), 'the correct rule is not mentioned');
  finally
    TQueryRuleLoader.ClearCompiledCache;
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLV240Ruleesc25Test.ShippedRulesAreClean;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('rules'), '*.scm');
  Assert.IsTrue(Length(Files) > MIN_RULES, 'the sweep saw the shipped rules: ' + IntToStr(Length(Files)));
  var Bad: string:= '';
  for var F: string in Files do
  begin
    for var W: TScmWarning in ScmRuleWarnings(TFile.ReadAllText(F)) do
    begin
      Bad:= Bad + ExtractFileName(F) + ':' + IntToStr(W.Line) + ' ' + W.Message + '; ';
    end;
  end;
  Assert.AreEqual('', Bad, 'shipped rules with a swallowed escape or a dead regex');
end;

// positive-control: string-index-base
procedure TDLV240Ruleesc25Test.StringIndexBaseFiresOnShortStringType;
begin
  TRuleTextFixture.Check('string-index-base', HIT, [
    'unit uFx;', 'interface', 'implementation',
    'procedure Short;', 'var', '  lShort: string[20];', 'begin', '  Delete(lShort, 0, 1);  ' + HIT, 'end;',
    'procedure Plain;', 'var', '  lText: string;', 'begin', '  Delete(lText, 0, 1);  ' + HIT, 'end;',
    'procedure Fine;', 'var', '  lText: string;', 'begin', '  Delete(lText, 1, 1);', 'end;',
    'end.']);
end;

// positive-control: inherited-bare
procedure TDLV240Ruleesc25Test.InheritedBareStillFiresOnlyOnTheBareForm;
begin
  TRuleTextFixture.Check('inherited-bare', HIT, [
    'unit uFx;', 'interface', 'implementation',
    'type', '  TA = class', '    procedure Go; virtual;', '    procedure Stop(pN: Integer); virtual;', '  end;',
    '  TB = class(TA)', '    procedure Go; reintroduce;', '    procedure Stop(pN: Integer); override;', '  end;',
    'procedure TA.Go; begin end;', 'procedure TA.Stop(pN: Integer); begin end;',
    'procedure TB.Go;', 'begin', '  inherited;  ' + HIT, 'end;',
    'procedure TB.Stop(pN: Integer);', 'begin', '  inherited Stop(pN);', 'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240Ruleesc25Test);

end.
