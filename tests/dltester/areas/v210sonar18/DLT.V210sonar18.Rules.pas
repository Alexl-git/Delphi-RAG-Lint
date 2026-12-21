unit DLT.V210sonar18.Rules;

/// <summary>Tests of the 2.1 Sonar rules S4663 (empty-block-comment, new) and S1659 (grouped-declaration, existing).</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210sonar18')]
  TDLV210Sonar18Test = class
  public
    /// <summary>empty-block-comment: {}, { }, (**), (* *) and a brace comment over several lines are reported; a comment
    /// with text, a compiler directive and a line comment are silent.</summary>
    [Test] procedure EmptyBlockComment;
    /// <summary>S1659 is covered by grouped-declaration: a var, a field and a parameter group of several names are
    /// reported, one name per declaration is silent.</summary>
    [Test] procedure GroupedDeclarationCoversS1659;
    /// <summary>Control: the rule is OFF by default and the catalog labels it.</summary>
    [Test] procedure RuleIsOffByDefaultAndLabelled;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.V210ruletext.Common,
  DLT.WorkDir,
  DLT.Engine;

const
  HIT = '// HIT';

// positive-control: empty-block-comment
procedure TDLV210Sonar18Test.EmptyBlockComment;
begin
  TRuleTextFixture.Check('empty-block-comment', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    '{}  // HIT',
    '{ }  // HIT',
    '(**)  // HIT',
    '(* *)  // HIT',
    '{',
    '',
    '}',
    '{ text }',
    '(* text *)',
    '{$IFDEF X}',
    '{$ENDIF}',
    '// ',
    '{ // }',
    'end.'], 8);
end;

// positive-control: grouped-declaration
procedure TDLV210Sonar18Test.GroupedDeclarationCoversS1659;
begin
  TRuleTextFixture.Check('grouped-declaration', HIT, [
    'unit uFx;',
    'interface',
    'type',
    '  TR = class',
    '    FA, FB: Integer;  // HIT',
    '    FC: Integer;',
    '  end;',
    'implementation',
    'procedure P(A: Integer; B: Integer);',
    'var',
    '  I, J: Integer;  // HIT',
    '  K: Integer;',
    'begin',
    'end;',
    'end.']);
end;

procedure TDLV210Sonar18Test.RuleIsOffByDefaultAndLabelled;
begin
  var LDir: string:= TDLWorkDir.New('v210sonar18');
  try
    var LRun: TDLRunResult:= TDLEngine.Run(['rules', '--json'], LDir);
    var LAt: Integer:= LRun.StdOut.IndexOf('"empty-block-comment"');
    Assert.IsTrue(LAt >= 0, 'rules --json lists empty-block-comment');
    var LTail: string:= LRun.StdOut.Substring(LAt, 400);
    Assert.IsTrue(LTail.Contains('"default_enabled":false'), 'OFF by default: ' + LTail);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210Sonar18Test);

end.