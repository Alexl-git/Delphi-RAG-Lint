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
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`codemap related --kind callers` of an AfterPost handler lists the routine with the Post, wired in the form file or in code; the
    /// routine that only cancels is not listed.</summary>
    [Test]
    [TestCase('FormFile', 'uVisits.TfrmVisits.qryVisitsAfterPost,uVisits.TfrmVisits.btnSaveClick')]
    [TestCase('Code', 'uVisits.TfrmVisits.NotesAfterPost,uVisits.TfrmVisits.SaveNotes')]
    procedure ThePostIsACallerOfItsHandler(const pHandler, pCaller: string);
    /// <summary>The walk up the callers follows a certain edge and leaves an ambiguous one.</summary>
    [Test] procedure AnAmbiguousEdgeProvesNothing;
    /// <summary>`what-it-calls` names the condition of a call, also when an early Exit stands before it.</summary>
    [Test] procedure WhatItCallsNamesTheCondition;
    /// <summary>`who-calls` marks the call sites under a condition and leaves the others alone.</summary>
    [Test] procedure WhoCallsNamesTheCondition;
    /// <summary>`path` names the condition of each call on the way.</summary>
    [Test] procedure ThePathNamesTheCondition;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,  // dl:ok unused-unit-in-uses -- registers FireDAC's definition classes
  FireDAC.Phys.SQLite,  // dl:ok unused-unit-in-uses -- registers the SQLite driver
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

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartCallersTest);

end.
