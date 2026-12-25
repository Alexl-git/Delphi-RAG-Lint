unit DLT.V280borderui28.Session;

/// <summary>"Sent by" and "Handled by" in the callers view, with an engine of the test.</summary>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.CallView,
  DLT.V280callview28.FakeEngine;

const
  /// <summary>A constant that one program sends and another one handles.</summary>
  CONSTANT_VIEW = '{"state":"found","word":"cmdLoad","stamp":"1","group":"app","border":{"sentBy":true,"handledBy":true},'
    + '"subject":{"name":"uProto.TCommand.cmdLoad","id":7,"db":"p.sqlite","kind":"enum_value","signature":"1","file":"C:\\w\\uProto.pas","line":8},'
    + '"callers":{"total":0,"unbound":0,"rows":[]}}';
  /// <summary>Its senders and handlers; the handler is in another project.</summary>
  CONSTANT_BORDER = '{"sentBy":{"notes":[],"total":1,"rows":[{"name":"uClient.Load","file":"C:\\w\\client\\uClient.pas","line":10,'
    + '"how":"passed to uProto.TChannel.Send","indexes":["Client"]}]},'
    + '"handledBy":{"notes":[],"total":1,"rows":[{"name":"uServer.TServer.Handle","file":"C:\\w\\server\\uServer.pas","line":51,"how":"case","indexes":["Server"]}]}}';

type
  /// <summary>The session, without a window.</summary>
  [TestFixture]
  [Category('v280borderui28')]
  TDLTV280BorderUi28SessionTest = class
  strict private
    FEngine: TFakeEngine;
    FKeep: ICallViewEngine;
    FSession: TCallViewSession;
    FNow: UInt64;
    procedure Show(const pView: string);
    function Section(pSection: TCallViewSection): TCallViewNode;
  public
    /// <summary>A new view.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A constant: both branches, each place with its project and line, asked before the uses.</summary>
    [Test] procedure Constant_BothBranches;
    /// <summary>While the group is read the branches say so.</summary>
    [Test] procedure Looking_IsSaid;
    /// <summary>A routine that sends has "Handled by" only, one node for each constant, and says when no program handles one.</summary>
    [Test] procedure Routine_OneNodeForEachConstant;
    /// <summary>No handler and nobody sends: the branch says it, with what an index could not answer.</summary>
    [Test] procedure Empty_SaysWhichSide;
    /// <summary>Without "border" in the answer there are no such branches and no such question.</summary>
    [Test] procedure NoProtocol_NoBranches;
    /// <summary>An engine that refuses the question: no answer, and the uses are asked all the same.</summary>
    [Test] procedure Refused_GoesOn;
    /// <summary>A restarted engine is asked for the border again.</summary>
    [Test] procedure Restart_AsksAgain;
    /// <summary>More places than are shown: the text says where to see them.</summary>
    [Test] procedure Nested_MoreIsSaid;
  end;

implementation

uses
  System.SysUtils;

const
  BORDER = 'callViewBorder';
  VIEW = 'callView';
  FILE_A = 'C:\w\uProto.pas';

procedure TDLTV280BorderUi28SessionTest.Setup;
begin
  FEngine:= TFakeEngine.Create;
  FKeep:= FEngine;
  FSession:= TCallViewSession.Create(FKeep);
  FNow:= 1000;
  FSession.Tick(FNow);
end;

procedure TDLTV280BorderUi28SessionTest.TearDown;
begin
  FSession.Free;
  FKeep:= nil;
end;

procedure TDLTV280BorderUi28SessionTest.Show(const pView: string);
begin
  FSession.MoveTo(FILE_A, 8, 1);
  Inc(FNow, CALL_VIEW_REST_MS);
  FSession.Tick(FNow);
  FEngine.Answer(VIEW, pView);
end;

function TDLTV280BorderUi28SessionTest.Section(pSection: TCallViewSection): TCallViewNode;
begin
  for var Node in FSession.Nodes do
    if (Node.Kind = cnSection) and (Node.Section = pSection) then
      Exit(Node);
  Result:= nil;
end;

procedure TDLTV280BorderUi28SessionTest.Constant_BothBranches;
begin
  Show(CONSTANT_VIEW);
  Assert.AreEqual(1, FEngine.Count(BORDER));
  Assert.Contains(FEngine.LastParams(BORDER), '"group":"app"');
  Assert.Contains(FEngine.LastParams(BORDER), '"id":7');
  Assert.AreEqual(0, FEngine.Count('callViewUses'), 'one question at a time');
  FEngine.Answer(BORDER, CONSTANT_BORDER);
  Assert.AreEqual(1, FEngine.Count('callViewUses'));
  Assert.AreEqual('Sent by (1)', Section(csSentBy).Text);
  Assert.AreEqual('uClient.Load (passed to uProto.TChannel.Send, in Client)   uClient.pas:10', Section(csSentBy).Children[0].Text);
  Assert.AreEqual('Handled by (1)', Section(csHandledBy).Text);
  Assert.AreEqual('uServer.TServer.Handle (case, in Server)   uServer.pas:51', Section(csHandledBy).Children[0].Text);
  Assert.IsTrue(Section(csHandledBy).Children[0].CanOpen);
end;

procedure TDLTV280BorderUi28SessionTest.Looking_IsSaid;
begin
  Show(CONSTANT_VIEW);
  Assert.AreEqual('Sent by: looking in the projects of app ...', Section(csSentBy).Text);
  Assert.AreEqual('Handled by: looking in the projects of app ...', Section(csHandledBy).Text);
end;

procedure TDLTV280BorderUi28SessionTest.Routine_OneNodeForEachConstant;
begin
  Show(CONSTANT_VIEW.Replace('"sentBy":true', '"sentBy":false').Replace('enum_value', 'procedure'));
  Assert.IsNull(Section(csSentBy), 'it handles nothing');
  FEngine.Answer(BORDER, '{"sentBy":{"notes":[],"total":0,"rows":[]},"handledBy":{"notes":[],"total":2,"rows":['
    + '{"name":"cmdLoad","file":"C:\\w\\uProto.pas","line":8,"total":1,"rows":[{"name":"uServer.TServer.Handle","file":"C:\\w\\server\\uServer.pas","line":51,'
    + '"how":"case","indexes":["Server"]}]},{"name":"cmdLost","file":"C:\\w\\uProto.pas","line":8,"total":0,"rows":[],"none":"no handler in the group"}]}}');
  var Handled:= Section(csHandledBy);
  Assert.AreEqual('Handled by (2)', Handled.Text);
  Assert.AreEqual('cmdLoad   uProto.pas:8', Handled.Children[0].Text);
  Assert.AreEqual('uServer.TServer.Handle (case, in Server)   uServer.pas:51', Handled.Children[0].Children[0].Text);
  Assert.AreEqual('cmdLost (no handler in the group)   uProto.pas:8', Handled.Children[1].Text);
  Assert.AreEqual(0, Integer(Handled.Children[1].Children.Count));
end;

procedure TDLTV280BorderUi28SessionTest.Empty_SaysWhichSide;
begin
  Show(CONSTANT_VIEW);
  FEngine.Answer(BORDER, '{"sentBy":{"notes":["Late: NOT INDEXED, no answer from it"],"total":0,"rows":[]},"handledBy":{"notes":[],"total":0,"rows":[]}}');
  Assert.AreEqual('Sent by: nobody in the group sends it', Section(csSentBy).Text);
  Assert.AreEqual('Incomplete: Late: NOT INDEXED, no answer from it', Section(csSentBy).Children[0].Text);
  Assert.AreEqual('Handled by: no handler in the group', Section(csHandledBy).Text);
end;

procedure TDLTV280BorderUi28SessionTest.NoProtocol_NoBranches;
begin
  Show(CONSTANT_VIEW.Replace('"border":{"sentBy":true,"handledBy":true},', ''));
  Assert.IsNull(Section(csSentBy));
  Assert.IsNull(Section(csHandledBy));
  Assert.AreEqual(0, FEngine.Count(BORDER));
  Assert.AreEqual(1, FEngine.Count('callViewUses'), 'control: the details are asked');
end;

procedure TDLTV280BorderUi28SessionTest.Refused_GoesOn;
begin
  Show(CONSTANT_VIEW);
  FEngine.Answer(BORDER, '');
  Assert.AreEqual('Sent by: no answer', Section(csSentBy).Text);
  Assert.AreEqual(1, FEngine.Count('callViewUses'));
end;

procedure TDLTV280BorderUi28SessionTest.Restart_AsksAgain;
begin
  Show(CONSTANT_VIEW);
  Inc(FEngine.Starts);
  Inc(FNow, CALL_VIEW_REST_MS);
  FSession.Tick(FNow);
  Assert.AreEqual(2, FEngine.Count(BORDER));
  Assert.AreEqual(0, FEngine.Count('callViewUses'));
end;

procedure TDLTV280BorderUi28SessionTest.Nested_MoreIsSaid;
begin
  Show(CONSTANT_VIEW);
  FEngine.Answer(BORDER, '{"sentBy":{"notes":[],"total":1,"rows":[{"name":"cmdLoad","file":"C:\\w\\uProto.pas","line":8,"total":30,"rows":['
    + '{"name":"uClient.Load","file":"C:\\w\\uClient.pas","line":10,"how":"x","indexes":["Client"]}]}]},"handledBy":{"notes":[],"total":0,"rows":[]}}');
  var Load:= Section(csSentBy).Children[0];
  Assert.AreEqual('cmdLoad (30 places)   uProto.pas:8', Load.Text);
  Assert.AreEqual('29 more are not shown; put the cursor on cmdLoad to see them', Load.Children[1].Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280BorderUi28SessionTest);

end.