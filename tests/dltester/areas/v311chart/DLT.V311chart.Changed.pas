unit DLT.V311chart.Changed;

/// <summary>A source that changed after it was indexed: every answer that names the condition of a call says at the call that it was not read, instead of
/// showing the call as one that always runs.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V311chart.Fixture;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartChangedTest = class
  strict private
    FFx: TTripFx;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The call into the changed unit carries the words; a call out of an unchanged one keeps its condition.</summary>
    /// <param name="pCommand">The arguments, separated by ;.</param>
    /// <param name="pText">What the line of the call says.</param>
    [Test]
    [TestCase('CallPath', 'call-path;--from;HandleTableLoad;--to;RefillCache|CONDITION NOT READ uStockCache.AnswerFromCache -> uStockCache.RefillCache @uStockCache.pas:50 -- uStockCache.pas changed after it was indexed', '|')]
    [TestCase('CallPathJson', 'call-path;--from;HandleTableLoad;--to;RefillCache;--json|"condition_not_read": "uStockCache.pas changed after it was indexed"', '|')]
    [TestCase('CallersTree', 'reverse-calltree;--qname;uStockCache.RefillCache|uStockCache.AnswerFromCache [uStockCache.pas:50] CONDITION NOT READ: uStockCache.pas changed', '|')]
    [TestCase('TreePicture', 'reverse-calltree;--qname;uStockCache.RefillCache;--format;mermaid|"condition not read: uStockCache.pas changed', '|')]
    [TestCase('CallersJson', 'reverse-calltree;--qname;uStockCache.RefillCache;--json|"condition_not_read": "uStockCache.pas changed', '|')]
    [TestCase('Butterfly', 'butterfly;--qname;uStockCache.AnswerFromCache;--format;text|RefillCache CONDITION NOT READ: uStockCache.pas changed', '|')]
    [TestCase('CallGraph', 'callgraph;--qname;uStockCache.AnswerFromCache|RefillCache CONDITION NOT READ: uStockCache.pas changed', '|')]
    [TestCase('AskWhoCalls', 'ask;who-calls;--target;RefillCache;--allow-stale;--plain;--out-root;OUT|  uStockCache.AnswerFromCache @uStockCache.pas:50 -- condition not read: uStockCache.pas changed', '|')]
    [TestCase('Unchanged', 'callgraph;--qname;TStockStore.HandleTableLoad;--depth;1|uStockStore.TStockStore.WriteAudit CONDITIONAL only when FVerbose', '|')]
    procedure TheCallSaysItsConditionWasNotRead(const pCommand, pText: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

procedure TDLV311chartChangedTest.SetupFixture;
begin
  FFx:= TTripFx.Bare('v311changed');
  FFx.IndexBranch;
  TFile.AppendAllText(FFx.At('branch\server\uStockCache.pas'), '// a later remark'#13#10, TEncoding.ASCII);
end;

procedure TDLV311chartChangedTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV311chartChangedTest.TheCallSaysItsConditionWasNotRead(const pCommand, pText: string);
begin
  Assert.Contains(FFx.Run(pCommand.Replace('OUT', FFx.At('out')).Split([';']) + ['--db', FFx.At('bserver.sqlite')]), pText);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartChangedTest);

end.