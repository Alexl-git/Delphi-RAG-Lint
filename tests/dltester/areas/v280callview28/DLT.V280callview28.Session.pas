unit DLT.V280callview28.Session;

/// <summary>When the callers view asks and what it says (DragLint.Plugin.CallView), with an engine and a clock of the test.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V280callview28.FakeEngine,
  DragLint.Plugin.CallView;

type
  /// <summary>The data unit of the view.</summary>
  [TestFixture]
  [Category('v280callview28')]
  TDLTV280CallView28SessionTest = class
  strict private
    FEngine: TFakeEngine;
    FKeep: ICallViewEngine;
    FSession: TCallViewSession;
    FNow: UInt64;
    procedure Pass(pMs: Cardinal);
    procedure ShowMiddle;
    function Section(pSection: TCallViewSection): TCallViewNode;
  public
    /// <summary>A new view.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A moving cursor asks nothing; a resting one asks once, for the last place, 0-based.</summary>
    [Test] procedure Rest_AsksOnceForTheLastPlace;
    /// <summary>A newer place drops the question before it; its late answer changes nothing.</summary>
    [Test] procedure NewPlace_DropsTheOldQuestion;
    /// <summary>A slow answer is announced, a quick one is not.</summary>
    [Test] procedure Slow_SaysLooking;
    /// <summary>Title, branches, rows and what is particular about them.</summary>
    [Test] procedure Found_TreeAndTexts;
    /// <summary>The slower parts are asked one after the other, after the first answer.</summary>
    [Test] procedure Details_OneAfterTheOther;
    /// <summary>Another place in the same routine keeps the tree, and asks for no details again, until the index is built again.</summary>
    [Test] procedure SameSymbol_KeepsTheTree;
    /// <summary>Pinned: the cursor is ignored. Unpinned: the last place is asked for at once.</summary>
    [Test] procedure Pin_StopsFollowing;
    /// <summary>The place a click has opened does not take the tree away; the next one does.</summary>
    [Test] procedure Opened_PlaceIsNotFollowed;
    /// <summary>"none found", "not indexed" and "no symbol here" are three texts.</summary>
    [Test] procedure Texts_NoneIsNotNotIndexed;
    /// <summary>Several symbols: candidates, no callers; the chosen one is asked for by its id.</summary>
    [Test] procedure Ambiguous_Candidates;
    /// <summary>A level is asked for once, when it is opened; a routine above itself has none.</summary>
    [Test] procedure Expand_OneLevel;
    /// <summary>A project in a group: a branch that asks when it is opened, rows with their projects, and what could not answer.</summary>
    [Test] procedure Group_AskedWhenOpened;
    /// <summary>A row the rebuilt index does not know says so.</summary>
    [Test] procedure Expand_Gone;
    /// <summary>Changed file, unsaved text, changed files, a search cut short.</summary>
    [Test] procedure Notice_OldIndex;
    /// <summary>An index without tests says that, not "none found".</summary>
    [Test] procedure Tests_UnknownIsSaid;
    /// <summary>While the engine starts the view says why, and asks when it is ready.</summary>
    [Test] procedure Engine_NotReadyThenAsked;
    /// <summary>A restarted engine is asked again what it had not answered.</summary>
    [Test] procedure Engine_RestartAsksAgain;
    /// <summary>An engine that refuses the question is no "none".</summary>
    [Test] procedure Engine_RefusesIsSaid;
    /// <summary>Refresh asks for the symbol on screen, also when it is the same one.</summary>
    [Test] procedure Refresh_AsksForTheSymbol;
  end;

implementation

uses
  System.SysUtils;

const
  FILE_A = 'C:\w\uCore.pas';
  STEP = 50;

procedure TDLTV280CallView28SessionTest.Setup;
begin
  FEngine:= TFakeEngine.Create;
  FKeep:= FEngine;
  FSession:= TCallViewSession.Create(FKeep);
  FNow:= 1000;
  FSession.Tick(FNow);
end;

procedure TDLTV280CallView28SessionTest.TearDown;
begin
  FSession.Free;
  FKeep:= nil;
end;

procedure TDLTV280CallView28SessionTest.Pass(pMs: Cardinal);
begin
  Inc(FNow, pMs);
  FSession.Tick(FNow);
end;

procedure TDLTV280CallView28SessionTest.ShowMiddle;
begin
  FSession.MoveTo(FILE_A, 32, 1);
  Pass(CALL_VIEW_REST_MS);
  FEngine.Answer('callView', MIDDLE);
end;

function TDLTV280CallView28SessionTest.Section(pSection: TCallViewSection): TCallViewNode;
begin
  for var Node in FSession.Nodes do
  begin
    if (Node.Kind = cnSection) and (Node.Section = pSection) then
      Exit(Node);
  end;
  Result:= nil;
end;

procedure TDLTV280CallView28SessionTest.Rest_AsksOnceForTheLastPlace;
begin
  for var Line:= 1 to 10 do
  begin
    FSession.MoveTo(FILE_A, Line, 5);
    Pass(STEP);
  end;
  Assert.AreEqual(0, Integer(FEngine.Sent.Count), 'moving');
  for var I:= 1 to 10 do
  begin
    FSession.MoveTo(FILE_A, 10, 5);
    Pass(STEP);
  end;
  Assert.AreEqual(1, Integer(FEngine.Sent.Count), 'resting');
  Assert.Contains(FEngine.Sent[0].Params, '"line":9,"character":4');
end;

procedure TDLTV280CallView28SessionTest.NewPlace_DropsTheOldQuestion;
begin
  FSession.MoveTo(FILE_A, 1, 1);
  Pass(CALL_VIEW_REST_MS);
  FSession.MoveTo(FILE_A, 2, 1);
  Pass(CALL_VIEW_REST_MS);
  Assert.AreEqual(2, FEngine.Count('callView'));
  Assert.IsTrue(FEngine.Sent[0].Cancelled, 'the first one');
  Assert.IsFalse(FEngine.Sent[1].Cancelled, 'the newest one');
end;

procedure TDLTV280CallView28SessionTest.Slow_SaysLooking;
begin
  FSession.MoveTo(FILE_A, 32, 1);
  Pass(CALL_VIEW_REST_MS);
  Assert.AreEqual('', FSession.Notice, 'not at once: it would flicker');
  Assert.IsTrue(FSession.IsLoading);
  Pass(CALL_VIEW_SLOW_MS);
  Assert.AreEqual('Looking up uCore.pas:32 ...', FSession.Notice);
  FEngine.Answer('callView', MIDDLE);
  Assert.AreEqual('', FSession.Notice);
  Assert.IsFalse(FSession.IsLoading);
end;

procedure TDLTV280CallView28SessionTest.Found_TreeAndTexts;
begin
  ShowMiddle;
  Assert.AreEqual('uCore.Middle(X: Integer)   procedure, uCore.pas:30', FSession.Title);
  Assert.AreEqual(5, Integer(FSession.Nodes.Count), 'five branches');
  var Callers:= Section(csCallers);
  Assert.AreEqual('Callers (2)', Callers.Text);
  Assert.AreEqual('uForm.TMain.GoClick (3 places)   uForm.pas:14', Callers.Children[0].Text);
  Assert.AreEqual('Main.btnGo.OnClick (form event)   uForm.dfm:4', Callers.Children[1].Text);
  Assert.IsTrue(Callers.Children[0].Load = clClosed, 'a routine can be opened');
  Assert.IsTrue(Callers.Children[1].Load = clLeaf, 'an event cannot');
  Assert.IsTrue(Callers.Children[1].CanOpen, 'but a click opens the form file');
  var Calls:= Section(csCallees);
  Assert.AreEqual('uCore.Low (possible, one of several targets)   uCore.pas:20', Calls.Children[0].Text);
  Assert.AreEqual('2 more are not shown', Calls.Children[1].Text);
  Assert.AreEqual('2 calls could not be tied to a routine', Calls.Children[2].Text);
  Assert.IsFalse(Calls.Children[2].CanOpen);
end;

procedure TDLTV280CallView28SessionTest.Details_OneAfterTheOther;
begin
  ShowMiddle;
  Assert.AreEqual('Used at ...', Section(csUses).Text);
  Assert.AreEqual(1, FEngine.Count('callViewUses'));
  Assert.AreEqual(0, FEngine.Count('callViewReach'), 'a hover can come between');
  FEngine.Answer('callViewUses', NO_ROWS);
  Assert.AreEqual('Used at: nowhere in this index', Section(csUses).Text);
  Assert.AreEqual(1, FEngine.Count('callViewReach'));
  FEngine.Answer('callViewReach', REACHED);
  Assert.AreEqual('Form events that reach it (1)', Section(csEvents).Text);
  Assert.AreEqual('Main.btnGo.OnClick (1 call away)   uForm.dfm:4', Section(csEvents).Children[0].Text);
  Assert.AreEqual('Tests that reach it: none found', Section(csTests).Text);
end;

procedure TDLTV280CallView28SessionTest.SameSymbol_KeepsTheTree;
begin
  ShowMiddle;
  var Version:= FSession.TreeVersion;
  var First:= FSession.Nodes[0];
  FSession.MoveTo(FILE_A, 33, 1);
  Pass(CALL_VIEW_REST_MS);
  Assert.IsFalse(FEngine.Sent[1].Cancelled, 'the details go on');
  FEngine.Answer('callView', MIDDLE);
  Assert.AreEqual(Version, FSession.TreeVersion);
  Assert.IsTrue(First = FSession.Nodes[0], 'the same nodes');
  Assert.AreEqual(1, FEngine.Count('callViewUses'));
  FSession.MoveTo(FILE_A, 34, 1);
  Pass(CALL_VIEW_REST_MS);
  FEngine.Answer('callView', MIDDLE.Replace('"stamp":"1"', '"stamp":"2"'));
  Assert.IsTrue(FSession.TreeVersion > Version, 'the index was built again: new rows');
end;

procedure TDLTV280CallView28SessionTest.Pin_StopsFollowing;
begin
  ShowMiddle;
  FSession.Pinned:= True;
  FSession.MoveTo(FILE_A, 50, 1);
  Pass(10 * CALL_VIEW_REST_MS);
  Assert.AreEqual(1, FEngine.Count('callView'), 'pinned');
  FSession.Pinned:= False;
  Pass(STEP);
  Assert.AreEqual(2, FEngine.Count('callView'), 'unpinned');
  Assert.Contains(FEngine.LastParams('callView'), '"line":49');
end;

procedure TDLTV280CallView28SessionTest.Opened_PlaceIsNotFollowed;
begin
  ShowMiddle;
  FSession.NoteOpened('C:\w\uForm.pas', 14);
  FSession.MoveTo('C:\w\uForm.pas', 14, 1);
  Pass(CALL_VIEW_REST_MS);
  Assert.AreEqual(1, FEngine.Count('callView'), 'the click');
  FSession.MoveTo('C:\w\uForm.pas', 15, 1);
  Pass(CALL_VIEW_REST_MS);
  Assert.AreEqual(2, FEngine.Count('callView'), 'the user moved on');
end;

procedure TDLTV280CallView28SessionTest.Texts_NoneIsNotNotIndexed;
begin
  FSession.MoveTo(FILE_A, 32, 1);
  Pass(CALL_VIEW_REST_MS);
  FEngine.Answer('callView', '{"state":"found","subject":{"name":"uCore.Alone","id":5,"db":"p","kind":"procedure","file":"C:\\w\\uCore.pas","line":3},'
    + '"callers":{"total":0,"unbound":4,"rows":[]},"callees":' + NO_ROWS + '}');
  Assert.AreEqual('Callers: none found in this index', Section(csCallers).Text);
  Assert.AreEqual('4 calls of this name could not be tied to a routine', Section(csCallers).Children[0].Text);
  FSession.MoveTo(FILE_A, 1, 1);
  Pass(CALL_VIEW_REST_MS);
  FEngine.Answer('callView', '{"state":"not-indexed"}');
  Assert.AreEqual('uCore.pas is not indexed', FSession.Title);
  Assert.Contains(FSession.Notice, 'its callers are not known');
  Assert.AreEqual(0, Integer(FSession.Nodes.Count), 'the old tree is gone');
  FSession.MoveTo(FILE_A, 2, 1);
  Pass(CALL_VIEW_REST_MS);
  FEngine.Answer('callView', '{"state":"none"}');
  Assert.AreEqual('No symbol here', FSession.Title);
end;

procedure TDLTV280CallView28SessionTest.Ambiguous_Candidates;
begin
  FSession.ShowName(FILE_A, 'Same');
  Pass(0);
  FEngine.Answer('callView', '{"state":"ambiguous","word":"Same","candidateTotal":2,"candidates":['
    + '{"name":"uCore.TLeft.Same","id":3,"db":"p","file":"C:\\w\\uCore.pas","line":5},{"name":"uCore.TRight.Same","id":4,"db":"p","file":"C:\\w\\uCore.pas","line":9}]}');
  Assert.AreEqual('Same: 2 symbols have this name', FSession.Title);
  Assert.AreEqual(2, Integer(FSession.Nodes.Count));
  Assert.IsTrue(FSession.Nodes[1].Kind = cnCandidate);
  FSession.ShowNode(FSession.Nodes[1]);
  Pass(0);
  Assert.Contains(FEngine.LastParams('callView'), '"id":4');
end;

procedure TDLTV280CallView28SessionTest.Expand_OneLevel;
begin
  ShowMiddle;
  var Node:= Section(csCallers).Children[0];
  FSession.Expand(Node);
  FSession.Expand(Node);
  Assert.AreEqual(1, FEngine.Count('callViewLevel'), 'once');
  Assert.Contains(FEngine.LastParams('callViewLevel'), '"id":9,"name":"uForm.TMain.GoClick","direction":"callers"');
  FEngine.Answer('callViewLevel', '{"total":2,"unbound":0,"rows":[{"name":"uForm.TMain.GoClick","id":9,"db":"p.sqlite","file":"f","line":1,"how":"call"},'
    + '{"name":"uForm.Run","id":11,"db":"p.sqlite","file":"f","line":2,"how":"call"}]}');
  Assert.IsTrue(Node.Load = clLoaded);
  Assert.IsTrue(Node.Children[0].Load = clLeaf, 'itself again: no level below');
  Assert.IsTrue(Node.Children[1].Load = clClosed);
  FSession.Expand(Node.Children[1]);
  FEngine.Answer('callViewLevel', NO_ROWS);
  Assert.AreEqual('Callers: none found in this index', Node.Children[1].Children[0].Text);
end;

procedure TDLTV280CallView28SessionTest.Group_AskedWhenOpened;
begin
  ShowMiddle;
  Assert.IsNull(Section(csGroup), 'the manifest has no group with this project');
  FSession.Refresh;
  Pass(1);
  FEngine.Answer('callView', MIDDLE.Substring(0, MIDDLE.Length - 1) + ',"group":"app"}');
  var Node:= Section(csGroup);
  Assert.AreEqual('Callers in all projects of the group app ...', Node.Text);
  Assert.AreEqual(0, FEngine.Count('callViewGroup'));
  FSession.Expand(Node);
  Assert.Contains(FEngine.LastParams('callViewGroup'), '"id":7,"name":"uCore.Middle","group":"app"');
  FEngine.Answer('callViewGroup', '{"group":"app","total":1,"unbound":0,"notes":["Late [project]: NOT INDEXED"],"rows":[{"name":"uSrv.Run","id":5,'
    + '"db":"s.sqlite","file":"C:\\w\\uSrv.pas","line":4,"how":"call","sure":true,"via":"","sites":1,"indexes":["Server","Tool"]}]}');
  Assert.AreEqual('Callers in all projects of the group (1)', Node.Text);
  Assert.AreEqual('uSrv.Run (in Server, Tool)   uSrv.pas:4', Node.Children[0].Text);
  Assert.AreEqual('Incomplete: Late [project]: NOT INDEXED', Node.Children[1].Text);
  FSession.Expand(Node.Children[0]);
  Assert.Contains(FEngine.LastParams('callViewGroup'), '"db":"s.sqlite","id":5');
end;

procedure TDLTV280CallView28SessionTest.Expand_Gone;
begin
  ShowMiddle;
  var Node:= Section(csCallers).Children[0];
  FSession.Expand(Node);
  FEngine.Answer('callViewLevel', '{"gone":true}');
  Assert.Contains(Node.Children[0].Text, 'does not know this row any more');
end;

procedure TDLTV280CallView28SessionTest.Notice_OldIndex;
begin
  FSession.MoveTo(FILE_A, 32, 1);
  Pass(CALL_VIEW_REST_MS);
  FEngine.Answer('callView', MIDDLE.Replace('"fileChanged":false', '"fileChanged":true'));
  Assert.Contains(FSession.Notice, 'This file changed after the index was built');
  FEngine.Answer('callViewUses', NO_ROWS);
  FEngine.Answer('callViewReach', REACHED.Replace('"filesChanged":0', '"filesChanged":3').Replace('"complete":true', '"complete":false'));
  Assert.Contains(FSession.Notice, '3 files changed after the index was built.');
  Assert.Contains(FSession.Notice, 'cut short');
  FSession.MoveTo(FILE_A, 33, 1);
  Pass(CALL_VIEW_REST_MS);
  FEngine.Answer('callView', MIDDLE.Replace('"unsaved":false', '"unsaved":true'));
  Assert.Contains(FSession.Notice, 'not saved');
  Assert.DoesNotContain(FSession.Notice, 'older drag-lint', 'control');
  FSession.MoveTo(FILE_A, 34, 1);
  Pass(CALL_VIEW_REST_MS);
  FEngine.Answer('callView', MIDDLE.Replace('"unsaved":false', '"unsaved":false,"olderIndex":true'));
  Assert.Contains(FSession.Notice, 'An older drag-lint built this index');
end;

procedure TDLTV280CallView28SessionTest.Tests_UnknownIsSaid;
begin
  ShowMiddle;
  FEngine.Answer('callViewUses', NO_ROWS);
  FEngine.Answer('callViewReach', REACHED.Replace('"testsKnown":true', '"testsKnown":false'));
  Assert.AreEqual('Tests that reach it: this index holds no tests', Section(csTests).Text);
end;

procedure TDLTV280CallView28SessionTest.Engine_NotReadyThenAsked;
begin
  FEngine.IsReady:= False;
  FSession.MoveTo(FILE_A, 32, 1);
  Pass(CALL_VIEW_REST_MS);
  Assert.AreEqual('Starting the engine ...', FSession.Notice);
  Assert.AreEqual(0, Integer(FEngine.Sent.Count));
  FEngine.IsReady:= True;
  Pass(1000);
  Assert.AreEqual(1, Integer(FEngine.Sent.Count));
  Assert.AreEqual('', FSession.Notice);
end;

procedure TDLTV280CallView28SessionTest.Engine_RestartAsksAgain;
begin
  FSession.MoveTo(FILE_A, 32, 1);
  Pass(CALL_VIEW_REST_MS);
  Inc(FEngine.Starts);
  Pass(STEP);
  Pass(STEP);
  Assert.AreEqual(2, FEngine.Count('callView'));
  FEngine.Answer('callView', MIDDLE);
  Inc(FEngine.Starts);
  Pass(STEP);
  Assert.AreEqual(2, FEngine.Count('callViewUses'), 'the details too');
end;

procedure TDLTV280CallView28SessionTest.Engine_RefusesIsSaid;
begin
  FSession.MoveTo(FILE_A, 32, 1);
  Pass(CALL_VIEW_REST_MS);
  FEngine.Answer('callView', '');
  Assert.AreEqual('No answer', FSession.Title);
  Assert.IsTrue(FSession.Notice <> '');
end;

procedure TDLTV280CallView28SessionTest.Refresh_AsksForTheSymbol;
begin
  ShowMiddle;
  var Version:= FSession.TreeVersion;
  FSession.Refresh;
  Pass(0);
  Assert.Contains(FEngine.LastParams('callView'), '"id":7,"name":"uCore.Middle"');
  FEngine.Answer('callView', MIDDLE);
  Assert.IsTrue(FSession.TreeVersion > Version, 'the rows are made anew');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280CallView28SessionTest);

end.