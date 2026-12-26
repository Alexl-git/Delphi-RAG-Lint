unit DLT.V280border28.Links;

/// <summary>`query border-links`: which program sends a constant and which one handles it.</summary>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.V280border28.Fixture;

type
  /// <summary>One question, asked over the groups of the fixture.</summary>
  [TestFixture]
  [Category('v280border28')]
  TDLTV280Border28LinksTest = class
  strict private
    FFx: TBorderFx;
    FAnswer: TJSONValue;
    FExit: Integer;
    function Ask(const pMore: array of string): TJSONValue;
    function StateOf(const pName: string): string;
    function PlacesOf(const pName, pSide: string): string;
  public
    /// <summary>Builds the programs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes them.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Frees the last answer.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A call on one side, a case on the other, each with its program, line and the routine the value goes through.</summary>
    [Test] procedure Linked_CallToCase;
    /// <summary>Range, comparison, set, registered routine, anonymous method, attribute and table are handlers too.</summary>
    [Test] procedure Linked_OtherHandlers;
    /// <summary>A value between the ends of a range is handled there.</summary>
    [Test] procedure Linked_InsideRange;
    /// <summary>Stored in a field: said as stored, not as passed.</summary>
    [Test] procedure Linked_Assigned;
    /// <summary>Sent, and only a function that gives it a name tests it: no handler.</summary>
    [Test] procedure NoHandler;
    /// <summary>Handled, and nobody sends it.</summary>
    [Test] procedure NoSender;
    /// <summary>The program that sends it is the only one that tests it: no link.</summary>
    [Test] procedure NoSender_SameProgramOnly;
    /// <summary>A third program that compiles the shared unit changes nothing.</summary>
    [Test] procedure ThirdProgram_ChangesNothing;
    /// <summary>With declared send routines only their calls count.</summary>
    [Test] procedure Send_LimitsTheSenders;
    /// <summary>Constants of a unit by the beginning of their names.</summary>
    [Test] procedure Constants_ByPrefix;
    /// <summary>An enum that is not declared as a protocol, asked by its name; its places are none.</summary>
    [Test] procedure Undeclared_ByName;
    /// <summary>One constant of a unit, asked by its own name: its places, and no other constant.</summary>
    [Test] procedure Undeclared_OneConstant;
    /// <summary>One value of an enum: a range of the enum handles it too, and no other value is listed.</summary>
    [Test] procedure Undeclared_OneEnumValue;
    /// <summary>A name nobody declares: exit 1, and the text says what the name can be.</summary>
    [Test] procedure Undeclared_NoSuchName;
    /// <summary>--only picks the states, --name one value.</summary>
    [Test] procedure Only_AndName;
    /// <summary>A missing index is named and the answer is not complete.</summary>
    [Test] procedure Gap_IsSaid;
    /// <summary>The text has the transport, the headings and what a link means.</summary>
    [Test] procedure Text_SaysTransport;
    /// <summary>The MCP tool is announced and answers the same JSON.</summary>
    [Test] procedure Mcp_AnswersTheSame;
    /// <summary>Unknown state, unknown group and no group: exit 2.</summary>
    [Test] procedure Wrong_ExitsTwo;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

procedure TDLTV280Border28LinksTest.SetupFixture;
begin
  FFx:= TBorderFx.Create;
end;

procedure TDLTV280Border28LinksTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLTV280Border28LinksTest.TearDown;
begin
  FreeAndNil(FAnswer);
end;

function TDLTV280Border28LinksTest.Ask(const pMore: array of string): TJSONValue;
begin
  FreeAndNil(FAnswer);
  var Args: TArray<string>:= ['query', 'border-links', '--config', FFx.Config, '--json'];
  for var Arg in pMore do
    Args:= Args + [Arg];
  FFx.OutOnly:= True;
  var Answer:= FFx.Run(Args);
  FFx.OutOnly:= False;
  FExit:= Answer.Code;
  FAnswer:= TJSONObject.ParseJSONValue(Answer.Out);
  Assert.IsNotNull(FAnswer, 'no JSON: ' + Answer.Out);
  Result:= FAnswer;
end;

function RowOf(pAnswer: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  for var Row in TJSONArray(pAnswer.FindValue('protocols[0].rows')) do
    if Row.GetValue<string>('name') = pName then
      Result:= Row;
end;

function TDLTV280Border28LinksTest.StateOf(const pName: string): string;
begin
  var Row:= RowOf(FAnswer, pName);
  Result:= if Row = nil then '' else Row.GetValue<string>('state');
end;

{ "<routine> <how>[ <through>] in <indexes>;" of each place. }
function TDLTV280Border28LinksTest.PlacesOf(const pName, pSide: string): string;
begin
  Result:= '';
  var Row:= RowOf(FAnswer, pName);
  if Row = nil then
    Exit('no row');
  for var Place in TJSONArray(Row.FindValue(pSide)) do
  begin
    var Names:= '';
    for var Name in TJSONArray(Place.FindValue('indexes')) do
      Names:= Names + (if Names = '' then '' else '+') + Name.Value;
    Result:= Result + Format('%s %s in %s;', [Place.GetValue<string>('routine'), (Place.GetValue<string>('how') + ' ' + Place.GetValue<string>('through')).Trim, Names]);
  end;
end;

procedure TDLTV280Border28LinksTest.Linked_CallToCase;
begin
  var A:= Ask(['--group', 'app', '--qname', 'commands']);
  Assert.AreEqual(0, FExit);
  Assert.IsTrue(A.GetValue<Boolean>('complete'));
  Assert.AreEqual('named pipe', RowOf(A, 'cmdLoad').GetValue<string>('transport'));
  Assert.AreEqual('linked', StateOf('cmdLoad'));
  Assert.AreEqual('uClient.Load argument uProto.TChannel.Send in Client;', PlacesOf('cmdLoad', 'sent'));
  Assert.AreEqual('uServer.TServer.Handle case in Server;', PlacesOf('cmdLoad', 'handled'));
  Assert.AreEqual(TT4s1.LineOf(FFx.Text('client\uClient.pas'), SEND_LOAD), RowOf(A, 'cmdLoad').GetValue<Integer>('sent[0].line'));
  Assert.AreEqual(TT4s1.LineOf(FFx.Text('server\uServer.pas'), CASE_LOAD), RowOf(A, 'cmdLoad').GetValue<Integer>('handled[0].line'));
end;

procedure TDLTV280Border28LinksTest.Linked_OtherHandlers;
begin
  Ask(['--group', 'app', '--qname', 'commands']);
  Assert.AreEqual('uServer.TServer.Handle range in Server;', PlacesOf('cmdSave', 'handled'));
  Assert.AreEqual('uServer.TServer.Handle compared in Server;', PlacesOf('cmdPing', 'handled'));
  Assert.AreEqual('uServer.TServer.Handle compared in Server;', PlacesOf('cmdSet', 'handled'));
  Assert.AreEqual('uServer.Register registered uServer.DoMapped in Server;', PlacesOf('cmdMapped', 'handled'));
  Assert.AreEqual('uServer.Register registered an anonymous method in Server;', PlacesOf('cmdAnon', 'handled'));
  Assert.AreEqual('uServer attribute uServer.TServer.DoAttr in Server;', PlacesOf('cmdAttr', 'handled'));
  Assert.AreEqual('uServer registered uServer.DoTable in Server;', PlacesOf('cmdTable', 'handled'));
  for var Name in ['cmdSave', 'cmdPing', 'cmdSet', 'cmdMapped', 'cmdAnon', 'cmdAttr', 'cmdTable', 'cmdCast'] do
    Assert.AreEqual('linked', StateOf(Name), Name);
end;

procedure TDLTV280Border28LinksTest.Linked_InsideRange;
begin
  Ask(['--group', 'app', '--qname', 'commands']);
  Assert.AreEqual('linked', StateOf('cmdMiddle'));
  Assert.AreEqual('uServer.TServer.Handle range in Server;', PlacesOf('cmdMiddle', 'handled'));
end;

procedure TDLTV280Border28LinksTest.Linked_Assigned;
begin
  Ask(['--group', 'app', '--qname', 'commands']);
  Assert.AreEqual('uClient.Rest assigned uProto.TPacket.Command in Client;', PlacesOf('cmdSave', 'sent'));
end;

procedure TDLTV280Border28LinksTest.NoHandler;
begin
  Ask(['--group', 'app', '--qname', 'commands']);
  Assert.AreEqual('no-handler', StateOf('cmdLost'));
  Assert.AreEqual('', PlacesOf('cmdLost', 'handled'), 'a function that gives the value a name is no handler');
end;

procedure TDLTV280Border28LinksTest.NoSender;
begin
  Ask(['--group', 'app', '--qname', 'commands']);
  Assert.AreEqual('no-sender', StateOf('cmdOrphan'));
  Assert.AreEqual('no-sender', StateOf('cmdDrop'));
  Assert.AreEqual('', StateOf('cmdUnused'), 'a value nobody uses is counted, not listed');
  Assert.AreEqual(1, FAnswer.GetValue<Integer>('protocols[0].counts.unused'));
end;

procedure TDLTV280Border28LinksTest.NoSender_SameProgramOnly;
begin
  Ask(['--group', 'app', '--qname', 'commands']);
  Assert.AreEqual('no-sender', StateOf('cmdNone'));
  Assert.AreEqual('uClient.Rest compared in Client;', PlacesOf('cmdNone', 'handled'));
end;

procedure TDLTV280Border28LinksTest.ThirdProgram_ChangesNothing;
begin
  Ask(['--group', 'app', '--qname', 'commands']);
  var Two:= FAnswer.FindValue('protocols').ToJSON;
  Ask(['--group', 'three', '--qname', 'commands']);
  Assert.AreEqual(Two, FAnswer.FindValue('protocols').ToJSON);
end;

procedure TDLTV280Border28LinksTest.Send_LimitsTheSenders;
begin
  Ask(['--group', 'app', '--qname', 'bytes']);
  Assert.AreEqual('linked', StateOf('cmdCast'));
  Assert.AreEqual('no-sender', StateOf('cmdLoad'));
  Assert.AreEqual('', StateOf('cmdLost'));
end;

procedure TDLTV280Border28LinksTest.Constants_ByPrefix;
begin
  Ask(['--group', 'app', '--qname', 'messages']);
  Assert.AreEqual('linked', StateOf('MSG_HELLO'));
  Assert.AreEqual('uServer.TServer.Handle compared in Server;', PlacesOf('MSG_HELLO', 'handled'));
  Assert.AreEqual(1, FAnswer.GetValue<Integer>('protocols[0].counts.unused'));
end;

procedure TDLTV280Border28LinksTest.Undeclared_ByName;
begin
  Ask(['--group', 'app', '--qname', 'uProto.TOther']);
  Assert.AreEqual(1, FExit);
  Assert.AreEqual(2, FAnswer.GetValue<Integer>('protocols[0].counts.unused'));
end;

procedure TDLTV280Border28LinksTest.Undeclared_OneConstant;
begin
  Ask(['--group', 'app', '--qname', 'uProto.MSG_HELLO']);
  Assert.AreEqual(0, FExit);
  Assert.AreEqual('linked', StateOf('MSG_HELLO'));
  Assert.AreEqual('uClient.Rest argument uProto.TChannel.SendByte in Client;', PlacesOf('MSG_HELLO', 'sent'));
  Assert.AreEqual('uServer.TServer.Handle compared in Server;', PlacesOf('MSG_HELLO', 'handled'));
  Assert.AreEqual(1, TJSONArray(FAnswer.FindValue('protocols[0].rows')).Count);
  Assert.AreEqual(0, FAnswer.GetValue<Integer>('protocols[0].counts.unused'), 'MSG_BYE was not asked for');
end;

procedure TDLTV280Border28LinksTest.Undeclared_OneEnumValue;
begin
  Ask(['--group', 'app', '--qname', 'uProto.TCommand.cmdMiddle']);
  Assert.AreEqual(0, FExit);
  Assert.AreEqual('linked', StateOf('cmdMiddle'));
  Assert.AreEqual('uServer.TServer.Handle range in Server;', PlacesOf('cmdMiddle', 'handled'));
  Assert.AreEqual(1, TJSONArray(FAnswer.FindValue('protocols[0].rows')).Count);
  Assert.AreEqual(0, FAnswer.GetValue<Integer>('protocols[0].counts.unused'), 'cmdUnused was not asked for');
end;

procedure TDLTV280Border28LinksTest.Undeclared_NoSuchName;
begin
  var Answer:= FFx.Run(['query', 'border-links', '--config', FFx.Config, '--group', 'app', '--qname', 'uProto.MSG_HELL']);
  Assert.AreEqual(1, Answer.Code);
  Assert.Contains(Answer.Out, 'no index of the group that answered declares uProto.MSG_HELL');
  Assert.Contains(Answer.Out, 'Unit.CONSTANT');
end;

procedure TDLTV280Border28LinksTest.Only_AndName;
begin
  Ask(['--group', 'app', '--qname', 'commands', '--only', 'no-handler']);
  Assert.AreEqual(1, TJSONArray(FAnswer.FindValue('protocols[0].rows')).Count);
  Ask(['--group', 'app', '--qname', 'commands', '--name', 'cmdload']);
  Assert.AreEqual(1, TJSONArray(FAnswer.FindValue('protocols[0].rows')).Count);
  Ask(['--group', 'app']);
  Assert.AreEqual(3, TJSONArray(FAnswer.FindValue('protocols')).Count, 'without --qname: all declared');
end;

procedure TDLTV280Border28LinksTest.Gap_IsSaid;
begin
  Ask(['--group', 'gap', '--qname', 'commands']);
  Assert.IsFalse(FAnswer.GetValue<Boolean>('complete'));
  Assert.Contains(FAnswer.GetValue<string>('indexes[1].gap'), 'NOT INDEXED');
  Assert.AreEqual('no-handler', StateOf('cmdLoad'));
  Assert.Contains(FFx.Run(['query', 'border-links', '--config', FFx.Config, '--group', 'gap', '--qname', 'commands']).Out, 'INCOMPLETE');
end;

procedure TDLTV280Border28LinksTest.Text_SaysTransport;
begin
  var Text:= FFx.Run(['query', 'border-links', '--config', FFx.Config, '--group', 'app', '--qname', 'commands']).Out;
  Assert.Contains(Text, 'commands = uProto.TCommand, over named pipe');
  Assert.Contains(Text, 'cmdLoad  over named pipe');
  Assert.Contains(Text, '1 sent, no handler in the group:');
  Assert.Contains(Text, 'passed to uProto.TChannel.Send');
  Assert.Contains(Text, 'does not prove that a message arrives');
end;

procedure TDLTV280Border28LinksTest.Mcp_AnswersTheSame;
const
  MANIFEST_VARIABLE = 'DRAGLINT_MANIFEST';
begin
  SetEnvironmentVariable(MANIFEST_VARIABLE, PChar(FFx.Config));
  var Rpc: TT4fRpcResult:= nil;
  try
    Rpc:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, FFx.P('Client.sqlite'), ['{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}',
      '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"border_links","arguments":{"group":"app","qname":"commands","only":"no-handler"}}}'], []);
    Assert.Contains(Rpc.Proc.StdOut, '"name":"border_links"');
    Assert.Contains(Rpc.Proc.StdOut, 'cmdLost');
    Assert.DoesNotContain(Rpc.Proc.StdOut, 'cmdLoad');
  finally
    Rpc.Free;
    SetEnvironmentVariable(MANIFEST_VARIABLE, nil);
  end;
end;

procedure TDLTV280Border28LinksTest.Wrong_ExitsTwo;
begin
  Assert.AreEqual(2, FFx.Run(['query', 'border-links', '--config', FFx.Config, '--group', 'app', '--only', 'nonsense']).Code);
  Assert.AreEqual(2, FFx.Run(['query', 'border-links', '--config', FFx.Config, '--qname', 'commands']).Code, 'no --group');
  Assert.AreEqual(2, FFx.Run(['query', 'border-links', '--config', FFx.Config, '--group', 'nobody', '--qname', 'commands']).Code);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Border28LinksTest);

end.