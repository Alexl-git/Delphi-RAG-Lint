unit DLT.V171lintspeed.QueryFilter;

/// <summary>The text filter in front of the .scm rules (RegexNeedsOneOf, TSourceTextIndex, TQueryRule.Run's
/// AText): it claims only literals a match must hold, and no shipped rule reports anything else with it.</summary>
/// <remarks>New contract, no PowerShell twin. Category v171lintspeed.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Soundness of the query text filter.</summary>
  [TestFixture]
  [Category('v171lintspeed')]
  TDLTV171lintspeedQueryFilterTest = class
  public
    /// <summary>The literals proven for one predicate regex.</summary>
    /// <param name="pPattern">The regex.</param>
    /// <param name="pNeeds">Expected literals joined by a blank; empty = nothing proven.</param>
    [Test]
    [TestCase('word', '(?i)^GetTickCount$~gettickcount', '~')]
    [TestCase('set', '(?i)^(THashMD5|TIdHashSHA1)$~thashmd5 tidhashsha1', '~')]
    [TestCase('class splits a run', '^NID_sect113r[12]$~nid_sect113r', '~')]
    [TestCase('optional group ignored', '(?i)^(Vcl\.Forms\.)?Application\.ProcessMessages$~application.processmessages', '~')]
    [TestCase('optional letter ignored', '^colou?r$~colo', '~')]
    [TestCase('plus keeps its letter', '^abc+d$~abc', '~')]
    [TestCase('non-capturing group', '^(?:alpha|beta)x$~alpha beta', '~')]
    [TestCase('one open branch', '^(alpha|.*)$~', '~')]
    [TestCase('one short branch', '^(alpha|ab)$~', '~')]
    [TestCase('look-ahead', '^(?!abc)defg$~', '~')]
    [TestCase('back-reference', '^(abc)\1$~', '~')]
    [TestCase('inline flags', '^(?i:abc)$~', '~')]
    [TestCase('POSIX class', '^[[:alpha:]]abc$~', '~')]
    [TestCase('counted atom', '^abcd{0,2}$~abc', '~')]
    procedure RegexNeeds(const pPattern, pNeeds: string);
    /// <summary>The index finds what is there in any ASCII case, at both ends, and nothing else.</summary>
    [Test] procedure TextIndexAnswers;
    /// <summary>Every shipped rule over real units: the same findings, in the same order, alone, with the index
    /// and through the merged queries of TQueryBatch, which holds them all; and the sample does produce
    /// findings (positive control).</summary>
    [Test] procedure ShippedRulesReportTheSame;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  TreeSitter,
  DRagLint.Core.Model,
  DRagLint.Parser.Delphi13,
  DRagLint.Lint.QueryRules,
  DLT.Paths,
  DLT.V171lintspeed.Parsing;

const
  SAMPLE_UNITS: array[0..3] of string = ('src\lint\DRagLint.Lint.QueryRules.pas', 'src\lint\DRagLint.Lint.Linter.pas',
    'src\storage\DRagLint.Storage.SQLite.pas', 'src\diagnostics\DRagLint.Diagnostics.AstChecks.pas');
  MIN_FILTERED_RULES = 30;

procedure TDLTV171lintspeedQueryFilterTest.RegexNeeds(const pPattern, pNeeds: string);
begin
  Assert.AreEqual(pNeeds, string.Join(' ', RegexNeedsOneOf(pPattern)));
end;

procedure TDLTV171lintspeedQueryFilterTest.TextIndexAnswers;
begin
  var Ix: TSourceTextIndex:= TSourceTextIndex.Create(TEncoding.ASCII.GetBytes('Unit Foo; X:= GetTickCount'));
  try
    Assert.IsTrue(Ix.Contains('unit'), 'at the start');
    Assert.IsTrue(Ix.Contains('gettickcount'), 'at the end');
    Assert.IsTrue(Ix.Contains('foo'), 'shortest literal');
    Assert.IsFalse(Ix.Contains('gettickcount64'), 'longer than the text holds');
    Assert.IsFalse(Ix.Contains('bar'), 'absent');
  finally
    Ix.Free;
  end;
  Ix:= TSourceTextIndex.Create(nil);
  try
    Assert.IsFalse(Ix.Contains('foo'), 'empty file');
  finally
    Ix.Free;
  end;
end;

{ The findings of one run as text, one line each. }
function AsText(const pFinds: TArray<TLintFinding>): string;
begin
  Result:= '';
  for var F: TLintFinding in pFinds do
    Result:= Result + Format('%s %d:%d-%d:%d %s'#10, [F.RuleId, F.StartLine, F.StartCol, F.EndLine, F.EndCol, F.Message]);
end;

procedure TDLTV171lintspeedQueryFilterTest.ShippedRulesReportTheSame;
begin
  var Found: Integer:= 0;
  var Batch: TQueryBatch:= nil;
  var Rules: TArray<TQueryRule>:= TQueryRuleLoader.LoadAll(tree_sitter_delphi13, TDLPaths.Repo('rules'));
  try
    Assert.IsTrue(Length(Rules) >= MIN_FILTERED_RULES, 'shipped rules loaded');
    Batch:= TQueryBatch.Create(tree_sitter_delphi13, Rules);
    for var R: TQueryRule in Rules do Assert.IsTrue(Batch.Holds(R), 'the batch holds ' + R.Id);
    for var UnitPath: string in SAMPLE_UNITS do
    begin
      var Source: TBytes:= TFile.ReadAllBytes(TDLPaths.Repo(UnitPath));
      var Parser: TTSParser:= TTSParser.Create;
      var Tree: TTSTree:= nil;
      var Ix: TSourceTextIndex:= TSourceTextIndex.Create(Source);
      try
        Parser.Language:= tree_sitter_delphi13;
        Tree:= ParseUtf8(Parser, Source);
        var Merged: TArray<TArray<TLintFinding>>:= Batch.Run(Tree.RootNode, Source, UnitPath, nil, Ix, Rules);
        for var RuleNo: Integer:= 0 to High(Rules) do
        begin
          var R: TQueryRule:= Rules[RuleNo];
          var Plain: TArray<TLintFinding>:= R.Run(Tree.RootNode, Source, UnitPath);
          Inc(Found, Length(Plain));
          Assert.AreEqual(AsText(Plain), AsText(R.Run(Tree.RootNode, Source, UnitPath, nil, nil, Ix)), R.Id + ' on ' + UnitPath);
          Assert.AreEqual(AsText(Plain), AsText(Merged[RuleNo]), R.Id + ' merged, on ' + UnitPath);
        end;
      finally
        Ix.Free;
        Tree.Free;
        Parser.Free;
      end;
    end;
  finally
    Batch.Free;
    for var R: TQueryRule in Rules do R.Free;
  end;
  Assert.IsTrue(Found > 0, 'positive control: the sample has findings');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV171lintspeedQueryFilterTest);

end.
