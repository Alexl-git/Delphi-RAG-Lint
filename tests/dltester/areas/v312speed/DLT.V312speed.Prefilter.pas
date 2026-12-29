unit DLT.V312speed.Prefilter;

/// <summary>A one-file lint compiles only the .scm rules that can match in the file (TQueryRuleLoader.NeededFor, 2.12).</summary>
/// <remarks>The proof is a comparison: whatever a compiled rule reports, the rule must have been in the answer.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Soundness of the choice made from the text of a rule.</summary>
  [TestFixture]
  [Category('v312speed')]
  TDLTV312PrefilterTest = class
  public
    /// <summary>Every shipped rule over all example units and three large ones: no rule that reports something was left out. Controls: the
    /// sample has findings, and rules are left out.</summary>
    [Test] procedure NoReportingRuleIsLeftOut;
    /// <summary>A unit of a few lines leaves out most rules; a goto in it brings the goto rule back.</summary>
    [Test] procedure SmallUnitNeedsFewRules;
    /// <summary>One linter that takes a small, a large and again a small file reports what a linter for many files, which compiles every
    /// rule, reports for each. The large one makes the merged queries from the rules compiled so far.</summary>
    [Test] procedure OneLinterFileAfterFile;
    /// <summary>Whether one rule text is needed for a unit with an empty procedure and the comment "alpha".</summary>
    /// <param name="pScm">The rule text.</param>
    /// <param name="pNeeded">True when the rule has to be compiled.</param>
    [Test]
    [TestCase('kind present', '((defProc) @warn)~True', '~')]
    [TestCase('kind absent', '((goto) @warn)~False', '~')]
    [TestCase('child absent', '((defProc (goto)) @warn)~False', '~')]
    [TestCase('optional child', '((defProc (goto)? @x) @warn)~True', '~')]
    [TestCase('repeated child', '((defProc (goto)* @x) @warn)~True', '~')]
    [TestCase('one or more', '((defProc (goto)+ @x) @warn)~False', '~')]
    [TestCase('choice, one present', '([(goto) (defProc)] @warn)~True', '~')]
    [TestCase('choice, none present', '([(goto) (while)] @warn)~False', '~')]
    [TestCase('choice with a wildcard', '([(goto) (_)] @warn)~True', '~')]
    [TestCase('second pattern present', '((goto) @warn) ((defProc) @warn)~True', '~')]
    [TestCase('kind in a comment', '; (goto) here'#10'((defProc) @warn)~True', '~')]
    [TestCase('literal absent', '((comment) @warn (#match? @warn "omega"))~False', '~')]
    [TestCase('literal present', '((comment) @warn (#match? @warn "ALPHA"))~True', '~')]
    [TestCase('literal negated', '((comment) @warn (#not-match? @warn "omega"))~True', '~')]
    [TestCase('unknown kind', '((goto (nosuchkind)) @warn)~True', '~')]
    [TestCase('unknown field', '((goto nosuchfield: (_)) @warn)~True', '~')]
    [TestCase('unknown predicate', '((goto) @warn (#nosuch? @warn "x"))~True', '~')]
    [TestCase('unknown capture', '((goto) @warn (#match? @other "x"))~True', '~')]
    [TestCase('not closed', '((goto) @warn~True', '~')]
    [TestCase('no pattern', '; nothing~False', '~')]
    procedure RuleText(const pScm: string; pNeeded: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  TreeSitter,
  DRagLint.Core.Model,
  DRagLint.Parser.Delphi13,
  DRagLint.Lint.QueryRules,
  DRagLint.Lint.Linter,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V171lintspeed.Parsing;

const
  LARGE_UNITS: array[0..2] of string = ('src\lint\DRagLint.Lint.QueryRules.pas', 'src\lint\DRagLint.Lint.Linter.pas',
    'src\diagnostics\DRagLint.Diagnostics.AstChecks.pas');
  SMALL = 'unit One;'#13#10'interface'#13#10'implementation'#13#10'{ alpha }'#13#10'procedure P;'#13#10'begin'#13#10'%s'#13#10'end;'#13#10'end.'#13#10;
  FEW   = 40; { rules of the 150 a small unit may still need }

type
  { A parsed text with its index. }
  TParsed = class
  strict private
    FParser: TTSParser;
  public
    Source: TBytes;
    Tree  : TTSTree;
    Ix    : TSourceTextIndex;
    constructor Create(const pSource: TBytes);
    destructor Destroy; override;
  end;

constructor TParsed.Create(const pSource: TBytes);
begin
  inherited Create;
  Source:= pSource;
  FParser:= TTSParser.Create;
  FParser.Language:= tree_sitter_delphi13;
  Tree:= ParseUtf8(FParser, Source);
  Ix:= TSourceTextIndex.Create(Source);
end;

destructor TParsed.Destroy;
begin
  Ix.Free;
  Tree.Free;
  FParser.Free;
  inherited Destroy;
end;

function Ids(const pRules: TArray<TQueryRule>): TArray<string>;
begin
  Result:= nil;
  for var R: TQueryRule in pRules do Result:= Result + [R.Id];
end;

function NeededIn(const pRules: TArray<TQueryRule>; const pText: string): TArray<string>;
begin
  var One: TParsed:= TParsed.Create(TEncoding.ASCII.GetBytes(pText));
  try
    Result:= Ids(TQueryRuleLoader.NeededFor(pRules, One.Tree.RootNode, One.Ix));
  finally
    One.Free;
  end;
end;

procedure TDLTV312PrefilterTest.NoReportingRuleIsLeftOut;
begin
  var Found: Integer:= 0;
  var LeftOut: Integer:= 0;
  var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('docs\examples'), '*.pas', TSearchOption.soAllDirectories);
  Assert.IsTrue(Length(Files) > 0, 'control: example units');
  for var Big: string in LARGE_UNITS do Files:= Files + [TDLPaths.Repo(Big)];
  var Ready: TArray<TQueryRule>:= TQueryRuleLoader.LoadAll(tree_sitter_delphi13, TDLPaths.Repo('rules'));
  var Pending: TArray<TQueryRule>:= TQueryRuleLoader.LoadDeferred(tree_sitter_delphi13, TDLPaths.Repo('rules'));
  try
    Assert.AreEqual<Integer>(Length(Ready), Length(Pending), 'both sets hold every shipped rule');
    for var FileName: string in Files do
    begin
      var One: TParsed:= TParsed.Create(TFile.ReadAllBytes(FileName));
      try
        var Needed: TArray<TQueryRule>:= TQueryRuleLoader.NeededFor(Pending, One.Tree.RootNode, One.Ix);
        Inc(LeftOut, Length(Pending) - Length(Needed));
        for var I: Integer:= 0 to High(Ready) do
        begin
          var Finds: Integer:= Length(Ready[I].Run(One.Tree.RootNode, One.Source, FileName));
          Inc(Found, Finds);
          if Finds > 0 then Assert.IsTrue(TArray.Contains<TQueryRule>(Needed, Pending[I]), Ready[I].Id + ' reports in ' + FileName);
        end;
      finally
        One.Free;
      end;
    end;
  finally
    for var R: TQueryRule in Ready do R.Free;
    for var R: TQueryRule in Pending do R.Free;
  end;
  Assert.IsTrue(Found > 0, 'control: findings');
  Assert.IsTrue(LeftOut > 0, 'control: rules left out');
end;

procedure TDLTV312PrefilterTest.SmallUnitNeedsFewRules;
begin
  var Rules: TArray<TQueryRule>:= TQueryRuleLoader.LoadDeferred(tree_sitter_delphi13, TDLPaths.Repo('rules'));
  try
    var Plain: TArray<string>:= NeededIn(Rules, Format(SMALL, ['']));
    Assert.IsTrue(Length(Plain) <= FEW, Format('%d of %d rules: %s', [Length(Plain), Length(Rules), string.Join(',', Plain)]));
    Assert.IsFalse(TArray.Contains<string>(Plain, 'goto-statement'), 'no goto, no goto rule');
    Assert.IsTrue(TArray.Contains<string>(NeededIn(Rules, Format(SMALL, ['  goto X;'])), 'goto-statement'), 'control: with a goto');
    for var R: TQueryRule in Rules do Assert.IsTrue(R.CompileState = qcsPending, R.Id + ' is not compiled by the question');
  finally
    for var R: TQueryRule in Rules do R.Free;
  end;
end;

procedure TDLTV312PrefilterTest.OneLinterFileAfterFile;
const
  FILES: array[0..3] of string = ('src\core\DRagLint.Core.PascalText.pas', 'src\diagnostics\DRagLint.Diagnostics.AstChecks.pas', 'src\query\DRagLint.Query.ScmFind.pas',
    'src\lint\DRagLint.Lint.QueryRules.pas');

  function AsText(const pFinds: TArray<TLintFinding>): string;
  begin
    var Lines: TArray<string>:= nil;
    for var F: TLintFinding in pFinds do Lines:= Lines + [Format('%s %d:%d-%d:%d %s', [F.RuleId, F.StartLine, F.StartCol, F.EndLine, F.EndCol, F.Message])];
    Result:= string.Join(#10, Lines);
  end;

begin
  var Found: Integer:= 0;
  var One: TLinter:= TLinter.Create(TDLPaths.Repo('rules'));
  var Many: TLinter:= TLinter.Create(TDLPaths.Repo('rules'));
  try
    Many.ManyFiles:= True;
    for var Name: string in FILES do
    begin
      var All: TArray<TLintFinding>:= Many.LintFile(TDLPaths.Repo(Name));
      Inc(Found, Length(All));
      Assert.AreEqual(AsText(All), AsText(One.LintFile(TDLPaths.Repo(Name))), Name);
    end;
  finally
    Many.Free;
    One.Free;
  end;
  Assert.IsTrue(Found > 0, 'control: findings');
end;

procedure TDLTV312PrefilterTest.RuleText(const pScm: string; pNeeded: Boolean);
begin
  var Work: string:= TDLWorkDir.New('v312speed-pre');
  try
    TFile.WriteAllText(TPath.Combine(Work, 'x.scm'), pScm, TEncoding.ASCII);
    var Rules: TArray<TQueryRule>:= TQueryRuleLoader.LoadDeferred(tree_sitter_delphi13, Work);
    try
      Assert.AreEqual<Integer>(1, Length(Rules), 'the rule is loaded');
      Assert.AreEqual(pNeeded, Length(NeededIn(Rules, Format(SMALL, ['']))) = 1);
    finally
      for var R: TQueryRule in Rules do R.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312PrefilterTest);

end.
