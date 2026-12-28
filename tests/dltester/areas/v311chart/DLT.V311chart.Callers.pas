unit DLT.V311chart.Callers;

/// <summary>Who calls: a Post is among the callers of the handler it runs, a call that is not certain proves nothing, and the callers and
/// callees that run only under a condition say so.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V311chart.Fixture;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartCallersTest = class
  strict private
    FFx: TTripFx;
    function Callers(const pRoutine: string): string;
    function Tree(const pRoutine: string; const pMore: TArray<string>): string;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`codemap related --kind callers` of an AfterPost handler lists the routine with the Post, wired in the form file or in code; the
    /// routine that only cancels is not listed.</summary>
    [Test]
    [TestCase('FormFile', 'uVisits.TfrmVisits.qryVisitsAfterPost,uVisits.TfrmVisits.btnSaveClick')]
    [TestCase('Code', 'uVisits.TfrmVisits.NotesAfterPost,uVisits.TfrmVisits.SaveNotes')]
    procedure ThePostIsACallerOfItsHandler(const pHandler, pCaller: string);
    /// <summary>A call in a long `else if` chain names three of the places, not thirty.</summary>
    [Test]
    [TestCase('Three', 'A.pas:9;A.pas:8;A.pas:7|and 3 more, at A.pas:9, A.pas:8, A.pas:7', '|')]
    [TestCase('Four', 'A.pas:9;A.pas:8;A.pas:7;A.pas:6|and 4 more, at A.pas:9, A.pas:8, A.pas:7, ...', '|')]
    procedure ALongChainNamesThreePlaces(const pPlaces, pText: string);
    /// <summary>The walk up the callers follows a certain edge and leaves an ambiguous one.</summary>
    [Test] procedure AnAmbiguousEdgeProvesNothing;
    /// <summary>`what-it-calls` names the condition of a call, also when an early Exit stands before it.</summary>
    [Test] procedure WhatItCallsNamesTheCondition;
    /// <summary>`who-calls` marks the call sites under a condition and leaves the others alone.</summary>
    [Test] procedure WhoCallsNamesTheCondition;
    /// <summary>`path` names the condition of each call on the way.</summary>
    [Test] procedure ThePathNamesTheCondition;
    /// <summary>`call-path` names the condition of a call under the path, as text and in the JSON answer, also with `--run-time`; a call that always runs has
    /// no line.</summary>
    [Test]
    [TestCase('Calls', '--db')]
    [TestCase('RunTime', '--run-time;--db')]
    procedure CallPathNamesTheCondition(const pOptions: string);
    /// <summary>`reverse-calltree` marks the calls under a condition, up to the callers and down to the callees.</summary>
    [Test]
    [TestCase('Callers', 'callers|ReadValue|uStockStore.TStockStore.HandleTableLoad [uStockStore.pas:75] (cycle) CONDITIONAL only when not (AnswerFromCache(|uStockCache.AnswerFromCache [uStockCache.pas:49] CONDITIONAL', '|')]
    [TestCase('Callees', 'callees|TStockStore.HandleTableLoad|uStockStore.TStockStore.WriteAudit CONDITIONAL only when FVerbose, and 1 more|uStockCache.AnswerFromCache CONDITIONAL', '|')]
    procedure TheCallTreeNamesTheCondition(const pDirection, pRoutine, pMarked, pUnmarked: string);
    /// <summary>The pictures and the JSON of the call tree carry the condition too.</summary>
    [Test]
    [TestCase('Mermaid', 'mermaid*uPipeServer_DispatchCommand -->|"only when pCommand is cmdTableLoad"', '*')]
    [TestCase('Dot', 'dot*[label="only when pCommand is cmdTableLoad"]', '*')]
    [TestCase('Json', 'json*"only_when": "only when pCommand is cmdTableLoad"', '*')]
    procedure TheCallTreePicturesNameTheCondition(const pFormat, pText: string);
    /// <summary>`butterfly` marks the calls under a condition in both wings, in every format.</summary>
    [Test]
    [TestCase('TextCallers', 'text*uPipeServer.DispatchCommand [uPipeServer.pas:20] CONDITIONAL only when pCommand is cmdTableLoad', '*')]
    [TestCase('TextCallees', 'text*uStockStore.TStockStore.WriteAudit CONDITIONAL only when FVerbose, and 1 more', '*')]
    [TestCase('MermaidCallers', 'mermaid*uPipeServer_DispatchCommand -->|"only when pCommand is cmdTableLoad"', '*')]
    [TestCase('MermaidCallees', 'mermaid*|"only when FVerbose, and 1 more', '*')]
    [TestCase('DotCallers', 'dot*[label="only when pCommand is cmdTableLoad"]', '*')]
    [TestCase('DotCallees', 'dot*[label="only when FVerbose, and 1 more', '*')]
    [TestCase('JsonCallers', 'json*"only_when": "only when pCommand is cmdTableLoad"', '*')]
    [TestCase('JsonCallees', 'json*"only_when": "only when FVerbose, and 1 more', '*')]
    procedure TheButterflyNamesTheCondition(const pFormat, pText: string);
    /// <summary>`callgraph` marks the calls under a condition, down and up, as text and as JSON; a call that always runs has no mark.</summary>
    [Test]
    [TestCase('Callees', 'callees|TStockStore.HandleTableLoad|uStockStore.TStockStore.WriteAudit CONDITIONAL only when FVerbose, and 1 more|uStockCache.AnswerFromCache CONDITIONAL', '|')]
    [TestCase('Callers', 'callers|ReadValue|uStockStore.TStockStore.HandleTableLoad (cycle) CONDITIONAL only when not (AnswerFromCache(|uStockCache.AnswerFromCache CONDITIONAL', '|')]
    [TestCase('CalleesJson', 'callees|TStockStore.HandleTableLoad|"only_when": "only when FVerbose, and 1 more|"only_when": ""|--json', '|')]
    [TestCase('CallersJson', 'callers|ReadValue|"only_when": "only when not (AnswerFromCache(|"only_when": ""|--json', '|')]
    procedure TheCallGraphNamesTheCondition(const pDirection, pRoutine, pMarked, pUnmarked, pFormat: string);
    /// <summary>The MCP tool `shortest_path` gives the list `conditional` of `call-path --json`, with and without `run_time`, and an empty list for a path
    /// that always runs.</summary>
    [Test]
    [TestCase('Calls', '')]
    [TestCase('RunTime', 'run_time')]
    procedure ShortestPathNamesTheCondition(const pOption: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,  // dl:ok unused-unit-in-uses -- registers FireDAC's definition classes
  FireDAC.Phys.SQLite,  // dl:ok unused-unit-in-uses -- registers the SQLite driver
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fs7.Common,
  DRagLint.Charts.CallCond,
  DRagLint.Query.CallerWalk;

const
  CONDITIONAL = '  CONDITIONAL ';

procedure TDLV311chartCallersTest.SetupFixture;
begin
  FFx:= TTripFx.Bare('v311callers');
  FFx.IndexBranch;
  FFx.Run(['index', '--project', FFx.At('post\PostApp.dpr'), '--db', FFx.At('post.sqlite')]);
  FFx.Run(['codemap', 'new', 'visits', '--db', FFx.At('post.sqlite')]);
end;

procedure TDLV311chartCallersTest.TearDownFixture;
begin
  FFx.Drop;
end;

function TDLV311chartCallersTest.Callers(const pRoutine: string): string;
begin
  Result:= FFx.Run(['codemap', 'related', 'visits', pRoutine, '--kind', 'callers', '--db', FFx.At('post.sqlite')]);
end;

procedure TDLV311chartCallersTest.ThePostIsACallerOfItsHandler(const pHandler, pCaller: string);
begin
  var T: string:= Callers(pHandler);
  Assert.Contains(T, pCaller);
  Assert.DoesNotContain(T, 'DropEdits');
end;

procedure TDLV311chartCallersTest.ALongChainNamesThreePlaces(const pPlaces, pText: string);
begin
  Assert.AreEqual(pText, MorePlaces(pPlaces.Split([';'])));
end;

procedure TDLV311chartCallersTest.AnAmbiguousEdgeProvesNothing;
const
  SUBJECT = 1;
  SURE = 2;
  UNSURE = 3;
begin
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  var Hops: TDictionary<Int64, Integer>:= TDictionary<Int64, Integer>.Create;
  try
    Conn.Params.Text:= 'DriverID=SQLite' + sLineBreak + 'Database=:memory:';
    Conn.Open;
    Conn.ExecSQL('CREATE TABLE refs (id INTEGER PRIMARY KEY, enclosing_symbol_id INTEGER)');
    Conn.ExecSQL('CREATE TABLE call_edges (ref_id INTEGER, target_symbol_id INTEGER, confidence TEXT)');
    Conn.ExecSQL('INSERT INTO refs VALUES (10, 2), (11, 3)');
    Conn.ExecSQL('INSERT INTO call_edges VALUES (10, 1, ''certain''), (11, 1, ''ambiguous'')');
    Assert.IsTrue(WalkCallers(Conn, [SUBJECT], CALLER_WALK_DEPTH, 0, nil, Hops));
    Assert.IsTrue(Hops.ContainsKey(SURE), 'the certain caller');
    Assert.IsFalse(Hops.ContainsKey(UNSURE), 'the ambiguous caller');
  finally
    Hops.Free;
    Conn.Free;
  end;
end;

procedure TDLV311chartCallersTest.WhatItCallsNamesTheCondition;
begin
  var T: string:= FFx.Run(['ask', 'what-it-calls', '--target', 'TStockStore.HandleTableLoad', '--db', FFx.At('bserver.sqlite'), '--plain',
    '--out-root', FFx.At('out')]);
  Assert.Contains(T, CONDITIONAL + 'uStockStore.TStockStore.WriteAudit @uStockStore.pas:74 -- only when FVerbose, and 1 more, at uStockStore.pas:68');
  Assert.DoesNotContain(T, CONDITIONAL + 'uStockCache.AnswerFromCache');
end;

procedure TDLV311chartCallersTest.WhoCallsNamesTheCondition;
begin
  var T: string:= FFx.Run(['ask', 'who-calls', '--target', 'ReadValue', '--db', FFx.At('bserver.sqlite'), '--plain', '--out-root', FFx.At('out')]);
  Assert.Contains(T, CONDITIONAL + 'uStockStore.TStockStore.HandleTableLoad @uStockStore.pas:75 -- only when not (AnswerFromCache(');
  Assert.DoesNotContain(T, CONDITIONAL + 'uStockCache.AnswerFromCache');
end;

procedure TDLV311chartCallersTest.ThePathNamesTheCondition;
begin
  var T: string:= FFx.Run(['ask', 'path', '--target', 'uStockStore.TStockStore.HandleTableLoad', '--to', 'uStockCache.RefillCache', '--db',
    FFx.At('bserver.sqlite'), '--plain', '--out-root', FFx.At('out')]);
  Assert.Contains(T, CONDITIONAL + 'uStockCache.AnswerFromCache -> uStockCache.RefillCache @uStockCache.pas:50 -- only when not (');
  Assert.DoesNotContain(T, CONDITIONAL + 'uStockStore.TStockStore.HandleTableLoad -> uStockCache.AnswerFromCache');
end;

function TDLV311chartCallersTest.Tree(const pRoutine: string; const pMore: TArray<string>): string;
begin
  Result:= FFx.Run(['reverse-calltree', '--qname', pRoutine, '--db', FFx.At('bserver.sqlite')] + pMore);
end;

procedure TDLV311chartCallersTest.CallPathNamesTheCondition(const pOptions: string);
begin
  var Args: TArray<string>:= ['call-path', '--from', 'HandleTableLoad', '--to', 'RefillCache'] + pOptions.Split([';']) + [FFx.At('bserver.sqlite')];
  var T: string:= FFx.Run(Args);
  Assert.Contains(T, 'uStockStore.TStockStore.HandleTableLoad -> uStockCache.AnswerFromCache -> uStockCache.RefillCache');
  Assert.Contains(T, CONDITIONAL + 'uStockCache.AnswerFromCache -> uStockCache.RefillCache @uStockCache.pas:50 -- only when not (');
  Assert.DoesNotContain(T, CONDITIONAL + 'uStockStore.TStockStore.HandleTableLoad');
  Assert.Contains(FFx.Run(Args + ['--json']), '"only_when": "only when not (');
end;

procedure TDLV311chartCallersTest.TheCallTreeNamesTheCondition(const pDirection, pRoutine, pMarked, pUnmarked: string);
begin
  var T: string:= Tree(pRoutine, ['--direction', pDirection]);
  Assert.Contains(T, pMarked);
  Assert.DoesNotContain(T, pUnmarked);
  Assert.Contains(T, 'uStockCache.AnswerFromCache');
end;

procedure TDLV311chartCallersTest.TheCallTreePicturesNameTheCondition(const pFormat, pText: string);
begin
  var More: TArray<string>:= ['--format', pFormat];
  if pFormat = 'json' then
    More:= ['--json'];
  Assert.Contains(Tree('ReadValue', More), pText);
end;

procedure TDLV311chartCallersTest.TheButterflyNamesTheCondition(const pFormat, pText: string);
begin
  Assert.Contains(FFx.Run(['butterfly', '--qname', 'TStockStore.HandleTableLoad', '--format', pFormat, '--db', FFx.At('bserver.sqlite')]), pText);
end;

procedure TDLV311chartCallersTest.TheCallGraphNamesTheCondition(const pDirection, pRoutine, pMarked, pUnmarked, pFormat: string);
begin
  var Args: TArray<string>:= ['callgraph', '--qname', pRoutine, '--direction', pDirection, '--depth', '2', '--db', FFx.At('bserver.sqlite')];
  if pFormat <> '' then
    Args:= Args + [pFormat];
  var T: string:= FFx.Run(Args);
  Assert.Contains(T, pMarked);
  Assert.DoesNotContain(T, pUnmarked);
  Assert.Contains(T, 'uStockCache.AnswerFromCache');
end;

procedure TDLV311chartCallersTest.ShortestPathNamesTheCondition(const pOption: string);
const
  FIRST = 2;
  SECOND = 3;
begin
  var More: string:= if pOption = '' then '' else Format(',"%s":true', [pOption]);
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, FFx.At('bserver.sqlite'), [TT4s7.InitLine,
    TT4s7.CallLine(FIRST, 'shortest_path', '{"from":"HandleTableLoad","to":"RefillCache"' + More + '}'),
    TT4s7.CallLine(SECOND, 'shortest_path', '{"from":"HandleTableLoad","to":"AnswerFromCache"' + More + '}')], []);
  try
    Assert.Contains(TT4s7.ToolText(R, FIRST), '"conditional":[{"from":"uStockCache.AnswerFromCache","to":"uStockCache.RefillCache","at":"uStockCache.pas:50","only_when":"only when not (');
    Assert.Contains(TT4s7.ToolText(R, SECOND), '"conditional":[]');
  finally
    R.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartCallersTest);

end.
