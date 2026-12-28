unit DLT.V311chart.Branches;

/// <summary>`ask round-trip` where the server decides by the text of the request: what the request cannot reach is left out with one
/// note, what is not certain stays and is marked, and a branch that comes back is a side branch.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V311chart.Fixture;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartBranchesTest = class
  strict private
    FFx: TTripFx;
    FPlain, FCached, FMore: string;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The request names no SRC: the steps behind the Exit that asks for it are gone, and one step says why.</summary>
    [Test] procedure WhatTheRequestCannotReachIsLeftOut;
    /// <summary>All that the request rules out is told in one step per direction.</summary>
    [Test] procedure OneNoteTellsWhatWasLeftOut;
    /// <summary>The positive control: a request with SRC=CACHE keeps the steps behind that Exit, marked with their condition.</summary>
    [Test] procedure ARequestThatNamesTheKeyKeepsTheBranch;
    /// <summary>A request with a part that a variable gives may name any key: nothing is left out, it is marked.</summary>
    [Test] procedure WhatIsNotCertainIsOnlyMarked;
    /// <summary>An if, a case arm and an early Exit before the step each give "only when".</summary>
    [Test]
    [TestCase('AnIf', 'CALLS TStockStore.WriteAudit;WHEN FVerbose', ';')]
    [TestCase('ACaseArm', 'CALLS TStockStore.WriteMode;ONLY when FMode is amAll', ';')]
    [TestCase('AnEarlyExit', 'RUNS Query.Open;ONLY when not (AnswerFromCache(pPayload, FConnection, pReply))', ';')]
    procedure AStepBehindAConditionSaysSo(const pStep, pMark: string);
    /// <summary>The second step under one condition points to the first instead of repeating it.</summary>
    [Test] procedure TheSameConditionIsSaidOnce;
    /// <summary>The audit runs under a condition and comes back; the statement of the request is not a side branch.</summary>
    [Test] procedure ABranchThatComesBackIsASideBranch;
    /// <summary>The data-flow picture: a side branch has a frame and arrows of its own, with its condition, and a line in the legend.</summary>
    [Test] procedure ThePictureShowsTheSideBranch;
    /// <summary>The JSON names the conditional steps, the side branches and what was left out.</summary>
    [Test] procedure TheJsonNamesThem;
    /// <summary>`'TABLE=' + STOCK_TABLE`: the constant names the table; the literal of another table in the same routine does not.</summary>
    [Test] procedure AConstantNamesTheTable;
    /// <summary>A request written in the call itself is quoted.</summary>
    [Test] procedure ARequestInTheCallIsQuoted;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions;

const
  CACHE_STEP = 'CALLS RefillCache';
  FLAT_STEP = 'CALLS TStockStore.WriteFlat';
  OMITS_STEP = 'that this request cannot reach';

procedure TDLV311chartBranchesTest.SetupFixture;
begin
  FFx:= TTripFx.Bare('v311branch');
  FFx.IndexBranch;
  FCached:= FFx.Branch('frmStock.edtCached');
  FMore:= FFx.Branch('frmStock.edtMore');
  FPlain:= FFx.Branch('frmStock.edtPlain', ['--mode', 'data-flow']);
end;

procedure TDLV311chartBranchesTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV311chartBranchesTest.WhatTheRequestCannotReachIsLeftOut;
begin
  Assert.AreEqual('', StepOf(FPlain, CACHE_STEP), FPlain);
  Assert.AreEqual('', StepOf(FPlain, FLAT_STEP), FPlain);
  Assert.DoesNotContain(FPlain, 'pConnection.Commit');
end;

procedure TDLV311chartBranchesTest.OneNoteTellsWhatWasLeftOut;
begin
  Assert.AreEqual(1, TRegEx.Matches(FPlain, OMITS_STEP).Count, FPlain);
  Assert.Contains(FPlain, 'left out, the request sends no SRC and no FORMAT, which decides UNLESS (GCache = nil) or (ReadValue(pPayload, KEY_SRC) <> SRC_CACHE) @uStockCache.pas:49');
  Assert.Contains(FPlain, 'WHEN ReadValue(pPayload, KEY_FORMAT) = ''FLAT'' @uStockStore.pas:75');
end;

procedure TDLV311chartBranchesTest.ARequestThatNamesTheKeyKeepsTheBranch;
begin
  Assert.Contains(StepOf(FCached, CACHE_STEP), 'ONLY when not ((GCache = nil) or (ReadValue(pPayload, KEY_SRC) <> SRC_CACHE))');
  Assert.Contains(FCached, 'pConnection.Commit');
  Assert.AreEqual('', StepOf(FCached, FLAT_STEP), FCached);
end;

procedure TDLV311chartBranchesTest.WhatIsNotCertainIsOnlyMarked;
begin
  Assert.DoesNotContain(FMore, OMITS_STEP);
  Assert.Contains(StepOf(FMore, CACHE_STEP), 'ONLY when not (');
  Assert.Contains(StepOf(FMore, FLAT_STEP), 'WHEN ReadValue(pPayload, KEY_FORMAT) = ''FLAT''');
end;

procedure TDLV311chartBranchesTest.AStepBehindAConditionSaysSo(const pStep, pMark: string);
begin
  Assert.Contains(StepOf(FPlain, pStep), pMark);
end;

procedure TDLV311chartBranchesTest.TheSameConditionIsSaidOnce;
begin
  var Number: string:= TRegEx.Match(FPlain, '\[(\d+)\] (?:SERVER )?RUNS Query\.Open').Groups[1].Value;
  Assert.Contains(StepOf(FPlain, 'SERIALIZES Query.SaveToStream'), 'ONLY when step ' + IntToStr(StrToInt(Number)) + ' runs');
end;

procedure TDLV311chartBranchesTest.ABranchThatComesBackIsASideBranch;
begin
  Assert.Contains(StepOf(FPlain, 'CALLS TStockStore.WriteAudit'), 'side branch, comes back to TStockStore.HandleTableLoad');
  Assert.DoesNotContain(StepOf(FPlain, 'RUNS Query.Open'), 'ASIDE');
  Assert.DoesNotContain(StepOf(FPlain, 'SENDS rspData'), 'ASIDE');
end;

procedure TDLV311chartBranchesTest.ThePictureShowsTheSideBranch;
begin
  var Dot: string:= FFx.FileOf('graph.dot');
  Assert.Contains(Dot, 'side branch: TStockStore.WriteAudit');
  Assert.Contains(Dot, 'only when FVerbose');
  Assert.Contains(Dot, 'style=dotted');
  Assert.Contains(Dot, 'a side branch: it runs only under the condition named, and comes back');
  Assert.DoesNotContain(Dot, 'side branch: TStockStore.HandleTableLoad');
end;

procedure TDLV311chartBranchesTest.TheJsonNamesThem;

  function Listed(const pJson, pName: string): string;
  begin
    Result:= TRegEx.Match(pJson, '"' + pName + '": \[(.*?)\n\s*\]', [roSingleLine]).Groups[1].Value;
  end;

begin
  var Json: string:= FFx.FileOf('meta.json');
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  Assert.IsNotNull(Root);
  Root.Free;
  Assert.Contains(Listed(Json, 'Conditional'), 'only when FMode is amAll');
  Assert.Contains(Listed(Json, 'SideBranches'), 'comes back to TStockStore.HandleTableLoad');
  Assert.Contains(Listed(Json, 'LeftOut'), 'the request sends no SRC and no FORMAT');
end;

procedure TDLV311chartBranchesTest.AConstantNamesTheTable;
begin
  var T: string:= FFx.Branch('frmStock.edtNamed');
  Assert.Contains(T, 'READS STOCK [inferred] @uStock.pas:');
  Assert.Contains(T, 'the table named in the request that fills mtNamed');
  Assert.Contains(StepOf(T, 'RUNS Query.Open'), 'ONLY when');
end;

procedure TDLV311chartBranchesTest.ARequestInTheCallIsQuoted;
begin
  Assert.Contains(FCached, 'WITH cmdTableLoad ''TABLE='' + pTable + ''|SRC=CACHE''');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartBranchesTest);

end.
