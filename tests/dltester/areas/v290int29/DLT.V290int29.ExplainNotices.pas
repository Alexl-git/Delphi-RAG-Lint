unit DLT.V290int29.ExplainNotices;

/// <summary>`explain` for a notice of the lint run: it says that it is one, and names no code example and no lint command for it.</summary>
/// <remarks>Category v290int29.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A notice that is in the rule list (rule-skipped-budget) and notices that are not.</summary>
  [TestFixture]
  [Category('v290int29')]
  TDLExplainNoticesTest = class
  public
    /// <summary>Text and JSON say notice; the text does not offer to lint for it.</summary>
    /// <param name="pId">The notice.</param>
    [Test]
    [TestCase('InTheRuleList', 'rule-skipped-budget')]
    [TestCase('Timings', 'lint-timings')]
    [TestCase('StaleIndex', 'stale-index')]
    [TestCase('IndexRuleFailed', 'index-rule-failed')]
    procedure NoticeIsNamedAsOne(const pId: string);
    /// <summary>Control: a rule without an example still gets the command, an unknown id is still refused.</summary>
    [Test] procedure Control_RuleAndUnknownId;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DRagLint.Core.Notices;

const
  LIMIT_MS = 60000;

function Explained(const pArgs: TArray<string>): TDLProcResult;
begin
  var Args: TArray<string>:= ['explain'];
  Args:= Args + pArgs + ['--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLProcess.Run(TDLPaths.EngineExe, Args, TDLWorkDir.New('v290int29x'), LIMIT_MS);
end;

procedure TDLExplainNoticesTest.NoticeIsNamedAsOne(const pId: string);
begin
  Assert.IsTrue(IsNoticeRule(pId), 'the id is a notice of this engine');
  var R:= Explained([pId]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.Contains(R.StdOut, 'notice of the lint run');
  Assert.IsFalse(R.StdOut.Contains('no example recorded'), R.StdOut);
  Assert.IsFalse(R.StdOut.Contains('Bad:'), R.StdOut);
  R:= Explained([pId, '--json']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  var Doc:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(Doc is TJSONObject, 'one JSON object');
    Assert.AreEqual(pId, Doc.GetValue<string>('id'));
    Assert.AreEqual('notice', Doc.GetValue<string>('kind'));
  finally
    Doc.Free;
  end;
end;

procedure TDLExplainNoticesTest.Control_RuleAndUnknownId;
begin
  var R:= Explained(['bare-except', '--json']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsFalse(R.StdOut.Contains('"kind"'), 'a rule is no notice');
  Assert.AreEqual(2, Explained(['stale-indx']).ExitCode, 'an unknown id');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplainNoticesTest);

end.
