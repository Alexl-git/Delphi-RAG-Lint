unit DLT.V312tails.RuleNeeds;

/// <summary>A run over one small unit compiles only the queries of the rules that can match in it.</summary>
/// <remarks>What a rule asks of a text is read from the .scm file. Category v312tails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The words a rule needs, read without its compiled query.</summary>
  [TestFixture]
  [Category('v312tails')]
  TDLTV312tailsRuleNeedsTest = class
  public
    /// <summary>For every shipped rule the text gives the same as the compiled query.</summary>
    [Test] procedure ShippedRules_TextAndQueryAgree;
    /// <summary>A bracket or a semicolon in a string or a comment counts nothing, and escapes are resolved.</summary>
    [Test] procedure Text_IsReadLikeTheQuery;
    /// <summary>A text without balance says nothing.</summary>
    /// <param name="pText">The text of the query.</param>
    [Test]
    [TestCase('OpenBracket', '((a) @x (#eq? @x "b")', '|')]
    [TestCase('OpenString', '((a) @x (#eq? @x "b))', '|')]
    [TestCase('WrongBracket', '((a) @x]', '|')]
    procedure Text_NotBalanced(const pText: string);
    /// <summary>The queries of a small unit: fewer than half are compiled, and the finding is there.</summary>
    [Test] procedure SmallUnit_CompilesTheNeeded;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DRagLint.Lint.QueryRules,
  DRagLint.Parser.Delphi13,
  DRagLint.V312.ScmPredicates;

procedure TDLTV312tailsRuleNeedsTest.ShippedRules_TextAndQueryAgree;
begin
  Assert.AreEqual('', string.Join(#10, TQueryRuleLoader.RulesReadDifferently(tree_sitter_delphi13, TDLPaths.Repo('rules'))));
end;

procedure TDLTV312tailsRuleNeedsTest.Text_IsReadLikeTheQuery;
const
  QUERY = '; one ( ; "'#10'((a name: (b) @x) @warn (#match? @x "^\\(ab;c$")'#13#10' (#any-of? @x "d" "e]")) @whole'#10'[(c) "(" @y] @z'#10;
begin
  var Patterns: Integer;
  var Predicates: TArray<TScmPredicate>;
  Assert.IsTrue(ReadScmPredicates(QUERY, Patterns, Predicates));
  Assert.AreEqual(2, Patterns);
  Assert.AreEqual(2, Integer(Length(Predicates)));
  Assert.AreEqual('match?||^\(ab;c$', string.Join('|', Predicates[0].Args));
  Assert.AreEqual('any-of?||d|e]', string.Join('|', Predicates[1].Args));
  Assert.IsTrue(Predicates[1].IsCapture[1]);
  Assert.IsFalse(Predicates[1].IsCapture[2]);
end;

procedure TDLTV312tailsRuleNeedsTest.Text_NotBalanced(const pText: string);
begin
  var Patterns: Integer;
  var Predicates: TArray<TScmPredicate>;
  Assert.IsFalse(ReadScmPredicates(pText, Patterns, Predicates));
end;

procedure TDLTV312tailsRuleNeedsTest.SmallUnit_CompilesTheNeeded;
begin
  var Work:= TDLWorkDir.New('v312tails');
  try
    var Path:= TPath.Combine(Work, 'uSmall.pas');
    TFile.WriteAllText(Path, 'unit uSmall;'#13#10'interface'#13#10'function Ok(I: Integer): Boolean;'#13#10'implementation'#13#10 +
      'function Ok(I: Integer): Boolean;'#13#10'begin'#13#10'  Result:= (I >= 1) and (I <= 9);'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
    SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
    var Said: string;
    try
      Said:= TDLEngine.Run(['lint', Path, '--library-db', 'none'], Work).Both;
    finally
      SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
    end;
    Assert.IsTrue(Said.Contains('uSmall.pas:7:'), Said);
    var Loaded:= TRegEx.Match(Said, '(\d+) rules loaded');
    var Compiled:= TRegEx.Match(Said, '(\d+) rules compiled');
    Assert.IsTrue(Loaded.Success and Compiled.Success, Said);
    Assert.IsTrue(StrToInt(Compiled.Groups[1].Value) * 2 < StrToInt(Loaded.Groups[1].Value), Compiled.Value + ' of ' + Loaded.Value);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312tailsRuleNeedsTest);

end.
