unit DLT.V280border28.Fixture;

/// <summary>A client and a server that share a unit with an enum of commands, and a manifest that declares it a protocol.</summary>
/// <remarks>Each command stands for one case, see the comments in the sources. Idle compiles the shared unit and does nothing with it;
/// Bare is indexed without a deep scan.</remarks>

interface

uses
  DLT.T2c4.Common;

const
  /// <summary>Lines of the sources that a test looks up.</summary>
  SEND_LOAD = '  Channel.Send(cmdLoad, ''a''); // load';
  SEND_LOST = '  Channel.Send(cmdLost, ''b''); // lost';
  CASE_LOAD = '    cmdLoad: Step; // load';

type
  /// <summary>The fixture on the disk.</summary>
  TBorderFx = class(TC4Fx)
  public
    /// <summary>Writes the sources and the manifest, and indexes the programs.</summary>
    constructor Create;
    /// <summary>Path of the manifest, for --config.</summary>
    /// <returns>Full path.</returns>
    function Config: string;
  end;

implementation

uses
  System.SysUtils,
  DUnitX.TestFramework;

const
  PROTO = '''
    unit uProto;
    interface
    const
      MSG_HELLO = 7;
      MSG_BYE = 8;
    type
      TCommand = (cmdNone, cmdLoad, cmdSave, cmdMiddle, cmdDrop, cmdPing, cmdSet, cmdMapped, cmdAnon, cmdAttr, cmdTable, cmdCast, cmdLost, cmdOrphan, cmdUnused);
      TOther = (otLoad, otSave);
      TPacket = record
        Command: TCommand;
      end;
      TChannel = class
        procedure Send(Command: TCommand; const Text: string);
        procedure SendByte(Command: Byte);
      end;
    function CommandName(Value: TCommand): string;
    implementation
    procedure TChannel.Send(Command: TCommand; const Text: string);
    begin
    end;
    procedure TChannel.SendByte(Command: Byte);
    begin
    end;
    function CommandName(Value: TCommand): string;
    begin
      case Value of
        cmdLost: Result := 'lost';
      else
        Result := '';
      end;
    end;
    end.
    ''';
  CLIENT_TEXT = '''
    unit uClient;
    interface
    procedure Load;
    procedure Rest(Fast: Boolean);
    implementation
    uses uProto;
    var Channel: TChannel;
    procedure Load;
    begin
    %s
    %s
    end;
    procedure Rest(Fast: Boolean);
    var
      Packet: TPacket;
      Last: TCommand;
    begin
      Packet.Command := TCommand.cmdSave;
      Channel.Send(if Fast then cmdPing else cmdMiddle, '');
      Channel.Send((cmdSet), '');
      Channel.SendByte(Ord(cmdCast));
      Channel.Send(cmdMapped, '');
      Channel.Send(cmdAnon, '');
      Channel.Send(cmdAttr, '');
      Channel.Send(cmdTable, '');
      Channel.SendByte(MSG_HELLO);
      Last := Packet.Command;
      if Last = cmdNone then
        Load;
    end;
    end.
    ''';
  SERVER_TEXT = '''
    unit uServer;
    interface
    uses uProto;
    type
      THandler = procedure;
      TAnyHandler = reference to procedure;
      CommandAttribute = class(TCustomAttribute)
        constructor Create(Value: TCommand);
      end;
      TMap = class
        procedure Add(Value: TCommand; Handler: THandler);
        procedure AddAny(Value: TCommand; const Handler: TAnyHandler);
      end;
      TEntry = record
        Command: TCommand;
        Handler: THandler;
      end;
      TServer = class
        [Command(cmdAttr)]
        procedure DoAttr;
        procedure Handle(Value: TCommand);
      end;
    procedure Register(Map: TMap);
    implementation
    procedure Step;
    begin
    end;
    procedure DoMapped;
    begin
    end;
    procedure DoTable;
    begin
    end;
    const
      TABLE: array[0..0] of TEntry = ((Command: cmdTable; Handler: DoTable));
    constructor CommandAttribute.Create(Value: TCommand);
    begin
    end;
    procedure TMap.Add(Value: TCommand; Handler: THandler);
    begin
    end;
    procedure TMap.AddAny(Value: TCommand; const Handler: TAnyHandler);
    begin
    end;
    procedure TServer.DoAttr;
    begin
    end;
    procedure TServer.Handle(Value: TCommand);
    begin
      case Value of
    %s
        cmdSave..cmdDrop: Step;
        cmdOrphan: Step;
      end;
      if Value = cmdPing then
        Step;
      if Value in [cmdSet, cmdCast] then
        Step;
      if Ord(Value) = MSG_HELLO then
        Step;
    end;
    procedure Register(Map: TMap);
    begin
      Map.Add(cmdMapped, DoMapped);
      Map.AddAny(cmdAnon, procedure begin Step; end);
    end;
    end.
    ''';

constructor TBorderFx.Create;
begin
  inherited Create('v280-border');
  Put('shared\uProto.pas', PROTO);
  Put('client\uClient.pas', Format(CLIENT_TEXT, [SEND_LOAD, SEND_LOST]));
  Put('server\uServer.pas', Format(SERVER_TEXT, [CASE_LOAD]));
  Put('client\Client.dpr', 'program Client;'#10'uses uProto in ''..\shared\uProto.pas'', uClient in ''uClient.pas'';'#10'begin'#10'  Load;'#10'end.'#10);
  Put('server\Server.dpr', 'program Server;'#10'uses uProto in ''..\shared\uProto.pas'', uServer in ''uServer.pas'';'#10'begin'#10'end.'#10);
  Put('idle\Idle.dpr', 'program Idle;'#10'uses uProto in ''..\shared\uProto.pas'';'#10'begin'#10'end.'#10);
  var Root:= Work.Replace('\', '\\') + '\\';
  var Sections:= '';
  for var Name in ['Client', 'Server', 'Idle', 'Late'] do
    Sections:= Sections + Format('%s{"name":"%s","include":["%s%s\\%s.dpr"],"db":"%s%s.sqlite"}', [if Sections = '' then '' else ',', Name, Root, Name, Name, Root, Name]);
  Put('manifest.json', '{"settings":{"defaultPlatform":"Win64"},"indexes":{"sections":[' + Sections + '],'#10 +
    '"groups":{"app":["Client","Server"],"three":["Client","Server","Idle"],"gap":["Client","Late"],"client":["Client","Idle"]},'#10 +
    '"protocols":[{"name":"commands","values":"uProto.TCommand","transport":"named pipe"},'#10 +
    '{"name":"messages","values":"uProto.MSG_*","transport":"socket"},'#10 +
    '{"name":"bytes","values":"uProto.TCommand","transport":"named pipe","send":["TChannel.SendByte"]}]}}'#10);
  for var Name in ['Client', 'Server', 'Idle'] do
    Assert.AreEqual(0, Run(['index', '--project', P(Name + '\' + Name + '.dpr'), '--db', P(Name + '.sqlite')]).Code, 'index of ' + Name);
end;

function TBorderFx.Config: string;
begin
  Result:= P('manifest.json');
end;

end.