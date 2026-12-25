unit DLT.V280xproj28.Servers;

/// <summary>`impact --group`, and the group questions of the MCP server and of the callers view.</summary>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4f.Common,
  DLT.V280xproj28.Fixture;

type
  /// <summary>One question over the group, asked in every other way.</summary>
  [TestFixture]
  [Category('v280xproj28')]
  TDLTV280Xproj28ServersTest = class
  strict private
    FFx: TGroupFx;
    FAnswer: TJSONValue;
    FRpc: TT4fRpcResult;
    FExit: Integer;
    function Impact(const pMore: array of string): TJSONValue;
    function Lsp(const pDb, pMethod, pParams: string): TJSONValue;
    function View(const pFile, pLineText, pWord: string): TJSONValue;
    function Mcp(const pTool, pArguments: string): string;
  public
    /// <summary>Builds the programs and names the manifest to the servers.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes both.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Frees the last answer.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The levels of a shared routine over all projects; a caller of two indexes counts once.</summary>
    [Test] procedure Impact_LevelsOfAll;
    /// <summary>The first level of a library routine is who calls it, the next who calls those.</summary>
    [Test] procedure Impact_LibraryRoutine;
    /// <summary>--depth 1 stops at the callers.</summary>
    [Test] procedure Impact_Depth;
    /// <summary>A missing index is said, and the answer is not complete.</summary>
    [Test] procedure Impact_GapsAreSaid;
    /// <summary>Nothing calls it: exit 1. No such group: exit 2.</summary>
    [Test] procedure Impact_ExitCodes;
    /// <summary>find_callers with a group is the answer of the command line; without one it is as before.</summary>
    [Test] procedure Mcp_FindCallers;
    /// <summary>get_impact with a group has the levels of the group.</summary>
    [Test] procedure Mcp_GetImpact;
    /// <summary>An unknown group is an error that names the known ones.</summary>
    [Test] procedure Mcp_UnknownGroup;
    /// <summary>The view names the group of the project, and nothing when no group has it.</summary>
    [Test] procedure View_NamesTheGroup;
    /// <summary>The callers in every project, each with its index, and the ones of a row of another project.</summary>
    [Test] procedure View_GroupCallers;
    /// <summary>From a call into a library: every project's callers of it.</summary>
    [Test] procedure View_LibraryCallers;
    /// <summary>A variable of the library is read and written, not called.</summary>
    [Test] procedure View_LibraryVariable;
    /// <summary>One index: a level with fewer callers than the one before has a minus sign, not a plus and a minus.</summary>
    [Test] procedure Impact_ShrinkingLevel;
    /// <summary>usages over a project group names the project without an index, its repair, and says it in the JSON as well.</summary>
    [Test] procedure Usages_MissingIndexIsSaid;
    /// <summary>The same note in find_usages; a group with every index has none.</summary>
    [Test] procedure Usages_McpSaysIt;
    /// <summary>--scope everywhere names an index nobody has built, with its repair; so do find_usages and the language server.</summary>
    [Test] procedure Everywhere_MissingIndexIsSaid;
    /// <summary>An index that is there and cannot be read is named by find_usages and by the language server.</summary>
    [Test] procedure Everywhere_UnreadableIndexIsSaid;
    /// <summary>A platform without a library section: the group says that library symbols have no answer.</summary>
    [Test] procedure Group_NoLibraryForPlatform;
    /// <summary>A project that two sections name: the answer says which index was asked.</summary>
    [Test] procedure Group_TwoSectionsOfOneProject;
    /// <summary>A row no index knows is gone, and so is a database outside the group.</summary>
    [Test] procedure View_Gone;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4fs1.Common;

const
  MANIFEST_VARIABLE = 'DRAGLINT_MANIFEST';

function RowsOf(const pRows: TJSONValue): string;
begin
  Result:= '';
  for var Row in TJSONArray(pRows) do
  begin
    var Names:= '';
    for var Name in TJSONArray(Row.FindValue('indexes')) do
      Names:= Names + (if Names = '' then '' else '+') + Name.Value;
    Result:= Result + Format('%s in %s;', [Row.GetValue<string>('name'), Names]);
  end;
end;

procedure TDLTV280Xproj28ServersTest.SetupFixture;
begin
  FFx:= TGroupFx.Create;
  SetEnvironmentVariable(MANIFEST_VARIABLE, PChar(FFx.Config));
end;

procedure TDLTV280Xproj28ServersTest.TearDownFixture;
begin
  SetEnvironmentVariable(MANIFEST_VARIABLE, nil);
  FFx.Free;
end;

procedure TDLTV280Xproj28ServersTest.TearDown;
begin
  FreeAndNil(FAnswer);
  FreeAndNil(FRpc);
end;

function TDLTV280Xproj28ServersTest.Impact(const pMore: array of string): TJSONValue;
begin
  FreeAndNil(FAnswer);
  var Args: TArray<string>:= ['impact', '--config', FFx.Config, '--format', 'json'];
  for var Arg in pMore do
    Args:= Args + [Arg];
  FFx.OutOnly:= True;
  var Answer:= FFx.Run(Args);
  FFx.OutOnly:= False;
  FExit:= Answer.Code;
  FAnswer:= TJSONObject.ParseJSONValue(Answer.Out);
  Result:= FAnswer;
end;

function TDLTV280Xproj28ServersTest.Lsp(const pDb, pMethod, pParams: string): TJSONValue;
begin
  FreeAndNil(FRpc);
  FRpc:= TT4fRpc.LspSession(TDLPaths.EngineExe, FFx.Work, FFx.P(pDb), [TT4fLspReq.Req('draglint/' + pMethod, pParams)], ['--db', FFx.P('library-Win64-D13.sqlite')]);
  Result:= FRpc.ResultOf(T4F_LSP_ID_FIRST);
  Assert.IsNotNull(Result, pMethod + ' was not answered');
end;

function TDLTV280Xproj28ServersTest.View(const pFile, pLineText, pWord: string): TJSONValue;
begin
  var Text:= FFx.Text(pFile);
  var Line:= TT4s1.Line0(Text, pLineText);
  Result:= Lsp('Client.sqlite', 'callView', Format('{"file":%s,"line":%d,"character":%d}', [TT4fRpc.JStr(FFx.P(pFile)), Line,
    TT4s1.LineAt(Text, Line).IndexOf(pWord)]));
end;

function TDLTV280Xproj28ServersTest.Mcp(const pTool, pArguments: string): string;
begin
  FreeAndNil(FRpc);
  FRpc:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, FFx.P('Client.sqlite'), ['{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"' +
    pTool + '","arguments":' + pArguments + '}}'], []);
  Result:= FRpc.Proc.StdOut;
end;

procedure TDLTV280Xproj28ServersTest.Impact_LevelsOfAll;
begin
  var A:= Impact(['--qname', 'uShared.Ping', '--group', 'app']);
  Assert.AreEqual(0, FExit);
  Assert.IsTrue(A.GetValue<Boolean>('complete'));
  Assert.AreEqual(2, TJSONArray(A.FindValue('levels')).Count);
  Assert.AreEqual('uMain.Run in Client;uMain.Serve in Server;uShared.Twice in Client+Server;', RowsOf(A.FindValue('levels[0].rows')));
  Assert.AreEqual(3, A.GetValue<Integer>('levels[0].units'));
  Assert.AreEqual('Client in Client;Server in Server;', RowsOf(A.FindValue('levels[1].rows')));
end;

procedure TDLTV280Xproj28ServersTest.Impact_LibraryRoutine;
begin
  var A:= Impact(['--qname', 'uLib.LibBeep', '--group', 'app']);
  Assert.AreEqual('uMain.Run in Client;uTool.Work in Tool;', RowsOf(A.FindValue('levels[0].rows')));
  Assert.AreEqual('Client in Client;Tool in Tool;', RowsOf(A.FindValue('levels[1].rows')));
end;

procedure TDLTV280Xproj28ServersTest.Impact_Depth;
begin
  Assert.AreEqual(1, TJSONArray(Impact(['--qname', 'uShared.Ping', '--group', 'app', '--depth', '1']).FindValue('levels')).Count);
end;

procedure TDLTV280Xproj28ServersTest.Impact_GapsAreSaid;
begin
  var A:= Impact(['--qname', 'uShared.Ping', '--group', 'gaps']);
  Assert.AreEqual(0, FExit);
  Assert.IsFalse(A.GetValue<Boolean>('complete'));
  var Text:= FFx.Run(['impact', '--config', FFx.Config, '--qname', 'uShared.Ping', '--group', 'gaps']).Out;
  Assert.Contains(Text, 'Depth 1:  2 callers in 2 files');
  Assert.Contains(Text, 'Late [project]: NOT INDEXED');
  Assert.Contains(Text, 'INCOMPLETE');
end;

procedure TDLTV280Xproj28ServersTest.Impact_ExitCodes;
begin
  Impact(['--qname', 'uShared.Twice', '--group', 'app']);
  Assert.AreEqual(1, FExit);
  Impact(['--qname', 'uShared.Twice', '--group', 'nobody']);
  Assert.AreEqual(2, FExit);
end;

procedure TDLTV280Xproj28ServersTest.Mcp_FindCallers;
begin
  var Text:= Mcp('find_callers', '{"name":"uShared.Ping","group":"app"}');
  Assert.Contains(Text, 'in Client, Server');
  Assert.Contains(Text, 'uMain.Serve');
  Assert.DoesNotContain(Mcp('find_callers', '{"name":"Ping"}'), 'uMain.Serve');
end;

procedure TDLTV280Xproj28ServersTest.Mcp_GetImpact;
begin
  var Text:= Mcp('get_impact', '{"qname":"uShared.Ping","group":"app"}');
  Assert.Contains(Text, 'uMain.Serve');
  Assert.Contains(Text, 'levels');
end;

procedure TDLTV280Xproj28ServersTest.Mcp_UnknownGroup;
begin
  Assert.Contains(Mcp('get_impact', '{"qname":"uShared.Ping","group":"nobody"}'), 'app, two, unbound, gaps');
end;

procedure TDLTV280Xproj28ServersTest.View_NamesTheGroup;
begin
  Assert.AreEqual('app', View('shared\uShared.pas', 'procedure Ping;', 'Ping').GetValue<string>('group', ''));
  Assert.IsNull(Lsp('library-Win64-D13.sqlite', 'callView', Format('{"file":%s,"line":2,"character":12}', [TT4fRpc.JStr(FFx.P('lib\uLib.pas'))])).FindValue('group'));
end;

procedure TDLTV280Xproj28ServersTest.View_GroupCallers;
begin
  var Subject:= View('shared\uShared.pas', 'procedure Ping;', 'Ping').FindValue('subject');
  var Params:= Format('{"file":%s,"db":%s,"id":%s,"name":"uShared.Ping","group":"app"}', [TT4fRpc.JStr(FFx.P('shared\uShared.pas')),
    TT4fRpc.JStr(Subject.GetValue<string>('db')), Subject.GetValue<string>('id')]);
  var A:= Lsp('Client.sqlite', 'callViewGroup', Params);
  Assert.AreEqual(3, A.GetValue<Integer>('total'));
  Assert.AreEqual(0, TJSONArray(A.FindValue('notes')).Count);
  Assert.AreEqual('uMain.Run in Client;uMain.Serve in Server;uShared.Twice in Client+Server;', RowsOf(A.FindValue('rows')));
  Params:= Format('{"file":%s,"db":%s,"id":%s,"name":"uMain.Serve","group":"app"}', [TT4fRpc.JStr(FFx.P('shared\uShared.pas')),
    TT4fRpc.JStr(A.GetValue<string>('rows[1].db')), A.GetValue<string>('rows[1].id')]);
  Assert.AreEqual('Server in Server;', RowsOf(Lsp('Client.sqlite', 'callViewGroup', Params).FindValue('rows')));
end;

procedure TDLTV280Xproj28ServersTest.View_LibraryCallers;
begin
  var Subject:= View('client\uMain.pas', CLIENT_BEEP, 'LibBeep').FindValue('subject');
  Assert.AreEqual('uLib.LibBeep', Subject.GetValue<string>('name'));
  var A:= Lsp('Client.sqlite', 'callViewGroup', Format('{"file":%s,"db":%s,"id":%s,"name":"uLib.LibBeep","group":"app"}',
    [TT4fRpc.JStr(FFx.P('client\uMain.pas')), TT4fRpc.JStr(Subject.GetValue<string>('db')), Subject.GetValue<string>('id')]));
  Assert.AreEqual('uMain.Run in Client;uTool.Work in Tool;', RowsOf(A.FindValue('rows')));
end;

procedure TDLTV280Xproj28ServersTest.View_LibraryVariable;
begin
  var Rows:= '';
  for var Row in TJSONArray(View('client\uMain.pas', CLIENT_READ, 'LibLevel').FindValue('callers.rows')) do
    Rows:= Rows + Format('%s %s;', [Row.GetValue<string>('name'), Row.GetValue<string>('how')]);
  Assert.AreEqual('uMain.Run read;uMain.Run write;', Rows);
end;

procedure TDLTV280Xproj28ServersTest.Impact_ShrinkingLevel;
begin
  var Text:= FFx.Run(['impact', '--qname', 'uShared.Ping', '--db', FFx.P('Client.sqlite')]).Out;
  Assert.Contains(Text, 'Depth 1:   2 callers in 2 units');
  Assert.Contains(Text, 'Depth 2:   1 callers in 1 units (-1)');
end;

procedure TDLTV280Xproj28ServersTest.Usages_MissingIndexIsSaid;
begin
  var Answer:= FFx.Run(['usages', '--name', 'Ping', '--db', FFx.P('Client.sqlite'), '--scope', 'group', '--group', FFx.P('part.groupproj'), '--format', 'json']).Out;
  Assert.Contains(Answer, 'Late: NOT INDEXED, no answer from it');
  Assert.Contains(Answer, 'drag-lint index --project');
  Assert.Contains(Answer, '"scope_note"');
  Assert.DoesNotContain(FFx.Run(['usages', '--name', 'Ping', '--db', FFx.P('Client.sqlite'), '--scope', 'group', '--group', FFx.P('app.groupproj'), '--format', 'json']).Out,
    'scope_note');
end;

procedure TDLTV280Xproj28ServersTest.Usages_McpSaysIt;
begin
  var Ask:= '{"name":"Ping","scope":"group","group":%s}';
  Assert.Contains(Mcp('find_usages', Format(Ask, [TT4fRpc.JStr(FFx.P('part.groupproj'))])), 'Late: NOT INDEXED, no answer from it');
  Assert.DoesNotContain(Mcp('find_usages', Format(Ask, [TT4fRpc.JStr(FFx.P('app.groupproj'))])), 'NOT INDEXED');
end;

procedure TDLTV280Xproj28ServersTest.Everywhere_MissingIndexIsSaid;
const
  NOTE = 'Late: NOT INDEXED, no answer from it (repair: drag-lint index --all --only Late';
begin
  var Answer:= FFx.Run(['usages', '--name', 'Ping', '--db', FFx.P('Client.sqlite'), '--scope', 'everywhere', '--format', 'json']).Out;
  Assert.Contains(Answer, NOTE);
  Assert.Contains(Answer, '"scope_note"');
  Assert.Contains(Mcp('find_usages', '{"name":"Ping","scope":"everywhere"}'), NOTE);
  Assert.Contains(Lsp('Client.sqlite', 'usages', '{"name":"Ping","scope":"everywhere"}').ToJSON, NOTE);
end;

procedure TDLTV280Xproj28ServersTest.Everywhere_UnreadableIndexIsSaid;
const
  NOTE = 'Late: NOT READ, no answer from it';
begin
  FFx.Put('Late.sqlite', 'this is no database');
  try
    Assert.Contains(Mcp('find_usages', '{"name":"Ping","scope":"everywhere"}'), NOTE);
    Assert.Contains(Lsp('Client.sqlite', 'usages', '{"name":"Ping","scope":"everywhere"}').ToJSON, NOTE);
  finally
    TFile.Delete(FFx.P('Late.sqlite'));
  end;
end;

procedure TDLTV280Xproj28ServersTest.Group_NoLibraryForPlatform;
begin
  var Text:= FFx.Run(['query', 'find-callers', '--config', FFx.Config, '--qname', 'uShared.Ping', '--group', 'app', '--platform', 'Win32']).Out;
  Assert.Contains(Text, 'no library section of the manifest has the platform Win32');
  Assert.Contains(Text, 'uMain.Serve');
  Assert.DoesNotContain(FFx.Run(['query', 'find-callers', '--config', FFx.Config, '--qname', 'uShared.Ping', '--group', 'app']).Out, 'no library section');
end;

procedure TDLTV280Xproj28ServersTest.Group_TwoSectionsOfOneProject;
begin
  FFx.Put('twice.json', FFx.Text('manifest.json').Replace('"name":"Bare","include":["' + FFx.P('Bare\Bare.dpr').Replace('\', '\\'),
    '"name":"Bare","include":["' + FFx.P('Client\Client.dpr').Replace('\', '\\')));
  Assert.Contains(FFx.Run(['query', 'find-callers', '--config', FFx.P('twice.json'), '--qname', 'uShared.Ping', '--group', FFx.P('part.groupproj')]).Out,
    'several sections of the manifest name this project (');
end;

procedure TDLTV280Xproj28ServersTest.View_Gone;
begin
  Assert.IsNotNull(Lsp('Client.sqlite', 'callViewGroup', Format('{"file":%s,"db":%s,"id":999999,"name":"uX.No","group":"app"}',
    [TT4fRpc.JStr(FFx.P('client\uMain.pas')), TT4fRpc.JStr(FFx.P('Client.sqlite'))])).FindValue('gone'));
  Assert.IsNotNull(Lsp('Client.sqlite', 'callViewGroup', Format('{"file":%s,"db":%s,"id":1,"name":"Bare","group":"app"}',
    [TT4fRpc.JStr(FFx.P('client\uMain.pas')), TT4fRpc.JStr(FFx.P('Bare.sqlite'))])).FindValue('gone'), 'a database outside the group is not opened');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Xproj28ServersTest);

end.