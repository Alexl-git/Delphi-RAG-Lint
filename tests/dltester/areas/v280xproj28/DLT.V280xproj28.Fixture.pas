unit DLT.V280xproj28.Fixture;

/// <summary>Three small programs that share a unit, a library, and a manifest that groups them.</summary>
/// <remarks>Client and Server compile shared\uShared.pas; Tool has a Ping of its own and calls the library, as Client does. uMain exists
/// in Client and in Server: one name, two units. Bare calls the library as well, but its index was built without it. Late is a
/// section that was never indexed.</remarks>

interface

uses
  DLT.T2c4.Common;

const
  /// <summary>The line of Client that calls the library.</summary>
  CLIENT_BEEP = '  LibBeep(1); // client';
  /// <summary>The line of Client that reads a variable of the library.</summary>
  CLIENT_READ = '  if LibLevel > 0 then Exit; // client';

type
  /// <summary>The fixture on the disk.</summary>
  TGroupFx = class(TC4Fx)
  strict private
    procedure Manifest;
  public
    /// <summary>Writes the sources and the manifest, and indexes all but Late.</summary>
    constructor Create;
    /// <summary>Path of the manifest, for --config.</summary>
    /// <returns>Full path.</returns>
    function Config: string;
    /// <summary>Indexes one program again.</summary>
    /// <param name="pName">Client, Server or Tool.</param>
    procedure IndexProgram(const pName: string);
  end;

implementation

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T4fs1.Common;

const
  LIB = 'unit uLib;'#10'interface'#10'procedure LibBeep(Count: Integer);'#10'function LibText(Value: Integer): string; overload;'#10
    + 'function LibText(const Value: string): string; overload;'#10'var LibLevel: Integer;'#10'implementation'#10'procedure LibBeep(Count: Integer);'#10'begin'#10'end;'#10
    + 'function LibText(Value: Integer): string;'#10'begin'#10'  LibBeep(9); // library'#10'end;'#10
    + 'function LibText(const Value: string): string;'#10'begin'#10'end;'#10'end.'#10;
  SHARED = 'unit uShared;'#10'interface'#10'var Level: Integer;'#10'procedure Ping;'#10'procedure Twice;'#10'procedure Put(Value: Integer); overload;'#10
    + 'procedure Put(const Value: string); overload;'#10'implementation'#10'procedure Ping;'#10'begin'#10'end;'#10
    + 'procedure Twice;'#10'begin'#10'  Ping;'#10'  Ping;'#10'end;'#10
    + 'procedure Put(Value: Integer);'#10'begin'#10'  Level := Value;'#10'end;'#10'procedure Put(const Value: string);'#10'begin'#10'end;'#10'end.'#10;
  CLIENT_MAIN = 'unit uMain;'#10'interface'#10'procedure Run;'#10'implementation'#10'uses uShared, uLib;'#10
    + 'procedure Run;'#10'begin'#10'  Ping;'#10'  Put(1);'#10 + CLIENT_BEEP + #10'  LibText(''a'');'#10 + CLIENT_READ + #10'  LibLevel := 2;'#10'end;'#10'end.'#10;
  SERVER_MAIN = 'unit uMain;'#10'interface'#10'procedure Run;'#10'procedure Serve;'#10'implementation'#10'uses uShared;'#10
    + 'procedure Run;'#10'begin'#10'end;'#10'procedure Serve;'#10'begin'#10'  Ping;'#10'  Put(''x'');'#10'  Run;'#10'end;'#10'end.'#10;
  TOOL_MAIN = 'unit uTool;'#10'interface'#10'procedure Ping;'#10'procedure Work;'#10'implementation'#10'uses uLib;'#10
    + 'procedure Ping;'#10'begin'#10'end;'#10'procedure Work;'#10'begin'#10'  Ping;'#10'  LibBeep(2); // tool'#10'end;'#10'end.'#10;

constructor TGroupFx.Create;
begin
  inherited Create('v280-xproj');
  Put('lib\uLib.pas', LIB);
  Put('shared\uShared.pas', SHARED);
  Put('client\uMain.pas', CLIENT_MAIN);
  Put('server\uMain.pas', SERVER_MAIN);
  Put('tool\uTool.pas', TOOL_MAIN);
  Put('client\Client.dpr', 'program Client;'#10'uses uShared in ''..\shared\uShared.pas'', uMain in ''uMain.pas'';'#10'begin'#10'  Run;'#10'end.'#10);
  Put('server\Server.dpr', 'program Server;'#10'uses uShared in ''..\shared\uShared.pas'', uMain in ''uMain.pas'';'#10'begin'#10'  Serve;'#10'end.'#10);
  Put('tool\Tool.dpr', 'program Tool;'#10'uses uTool in ''uTool.pas'';'#10'begin'#10'  Work;'#10'end.'#10);
  Put('bare\Bare.dpr', 'program Bare;'#10'uses uLib;'#10'procedure Lonely;'#10'begin'#10'  LibBeep(3);'#10'end;'#10'begin'#10'  Lonely;'#10'end.'#10);
  Put('late\Late.dpr', 'program Late;'#10'begin'#10'end.'#10);
  Put('app.groupproj', '<Project><ItemGroup><Projects Include="client\Client.dpr"><Dependencies/></Projects>'#10
    + '<Projects Include="tool\Tool.dpr"/></ItemGroup></Project>'#10);
  Put('part.groupproj', '<Project><ItemGroup><Projects Include="client\Client.dpr"/><Projects Include="late\Late.dpr"/></ItemGroup></Project>'#10);
  Manifest;
  Assert.AreEqual(0, TT4s1.Idx(Self, P('lib'), P('library-Win64-D13.sqlite')), 'library index');
  IndexProgram('Client');
  IndexProgram('Server');
  IndexProgram('Tool');
  Assert.AreEqual(0, Run(['index', '--project', P('bare\Bare.dpr'), '--db', P('Bare.sqlite')]).Code, 'index without the library');
end;

function TGroupFx.Config: string;
begin
  Result:= P('manifest.json');
end;

procedure TGroupFx.IndexProgram(const pName: string);
begin
  Assert.AreEqual(0, Run(['index', '--project', P(pName + '\' + pName + '.dpr'), '--db', P(pName + '.sqlite'), '--library-db',
    P('library-Win64-D13.sqlite')]).Code, 'index of ' + pName);
end;

procedure TGroupFx.Manifest;
begin
  var Root:= Work.Replace('\', '\\') + '\\';
  var Sections:= '';
  for var Name in ['Client', 'Server', 'Tool', 'Bare', 'Late'] do
    Sections:= Sections + Format('{"name":"%s","include":["%s%s\\%s.dpr"],"db":"%s%s.sqlite"},'#10, [Name, Root, Name, Name, Root, Name]);
  Put('manifest.json', '{"settings":{"defaultPlatform":"Win64"},"indexes":{"sections":['#10 + Sections +
    Format('{"name":"Library","source":"registry-libraries","platforms":["Win64"],"include":["%slib"],"db":"%slibrary-Win64-D13.sqlite"}],'#10, [Root, Root]) +
    '"groups":{"app":["Client","Server","Tool"],"two":["client","server"],"unbound":["Client","Bare"],"gaps":["Client","Late","Ghost"]}}}'#10);
end;

end.