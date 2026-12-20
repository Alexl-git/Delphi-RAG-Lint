unit DLT.V210ruletext.Rules;

/// <summary>Tests of the 2.1 text, message and nil-test rules: one fixture per rule with hit lines and silent lines.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210ruletext')]
  TDLV210RuleTextTest = class
  public
    /// <summary>replace-without-effect: an empty pattern and a text replaced by itself are reported; a case-insensitive
    /// replacement, unreadable flags, a global and a receiver that is no string are silent.</summary>
    [Test] procedure ReplaceWithoutEffect;
  end;

implementation

uses
  DLT.V210ruletext.Common;

const
  HIT = '// HIT';

// positive-control: replace-without-effect
procedure TDLV210RuleTextTest.ReplaceWithoutEffect;
begin
  TRuleTextFixture.Check('replace-without-effect', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'uses System.SysUtils, System.StrUtils;',
    'const',
    '  MARK = ''x'';',
    'var',
    '  G: string;',
    'procedure P(S, A, B: string; F: TReplaceFlags; R: TRegEx);',
    'begin',
    '  S:= StringReplace(S, ''a'', ''a'', [rfReplaceAll]);  // HIT',
    '  S:= System.SysUtils.StringReplace(S, '''', B, [rfReplaceAll, rfIgnoreCase]);  // HIT',
    '  S:= StringReplace(S, A, A, []);  // HIT',
    '  S:= StringReplace(S, MARK, MARK, []);  // HIT',
    '  S:= ReplaceStr(S, #13, #13);  // HIT',
    '  S:= ReplaceText(S, '''', ''b'');  // HIT',
    '  S:= S.Replace(''a'', ''a'');  // HIT',
    '  S:= S.Replace('''', ''a'', [rfReplaceAll]);  // HIT',
    '  S:= StringReplace(S, ''a'', ''A'', [rfReplaceAll]);',
    '  S:= StringReplace(S, ''a'', ''a'', [rfReplaceAll, rfIgnoreCase]);',
    '  S:= StringReplace(S, ''a'', ''a'', F);',
    '  S:= ReplaceText(S, ''a'', ''a'');',
    '  S:= StringReplace(S, ''a'', '''', [rfReplaceAll]);',
    '  S:= StringReplace(S, G, G, []);',
    '  S:= R.Replace(''a'', ''a'');',
    '  S:= StringReplace(S, A, B, []);',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RuleTextTest);

end.
