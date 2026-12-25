unit DLT.V280borderui28.Server;

/// <summary>What the language server says about the border: `draglint/callView` and `draglint/callViewBorder`.</summary>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4f.Common,
  DLT.V280border28.Fixture;

type
  /// <summary>The real engine over the two programs of the fixture.</summary>
  [TestFixture]
  [Category('v280borderui28')]
  TDLTV280BorderUi28ServerTest = class
  strict private
    FFx: TBorderFx;
    FRpc: TT4fRpcResult;
    function Lsp(const pDb, pMethod, pParams: string): TJSONValue;
    function BranchesOf(const pDb, pFile, pName: string): string;
    function Border(const pDb, pFile, pName: string): TJSONValue;
  public
    /// <summary>Builds the programs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes them.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Frees the last answer.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Which symbols have which branch.</summary>
    [Test] procedure View_NamesTheBranches;
    /// <summary>The cursor on the constant where it is sent.</summary>
    [Test] procedure View_CursorOnTheConstant;
    /// <summary>The constant: its sender in one project, its handler in the other, with lines.</summary>
    [Test] procedure Constant_BothSides;
    /// <summary>The routine that sends: each constant with who handles it, or that nobody does.</summary>
    [Test] procedure Sender_HandledBy;
    /// <summary>The routine that handles: each constant with who sends it, or that nobody does.</summary>
    [Test] procedure Handler_SentBy;
    /// <summary>A routine that a table, a dictionary or an attribute names for a constant is its handler.</summary>
    [Test] procedure Registered_SentBy;
    /// <summary>No protocol in the manifest, or no group with the project: no branches.</summary>
    [Test] procedure Undeclared_NoBranches;
    /// <summary>An index that no run has completed makes the answer incomplete, here and in the other group questions.</summary>
    [Test] procedure Unfinished_IsSaid;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  DLT.Paths,
  DLT.T4fs1.Common,
  DLT.T4fs1.Sqlite;

const
  MANIFEST_VARIABLE = 'DRAGLINT_MANIFEST';
  CLIENT_DB = 'Client.sqlite';
  SERVER_DB = 'Server.sqlite';
  CLIENT_FILE = 'client\uClient.pas';
  SERVER_FILE = 'server\uServer.pas';

procedure TDLTV280BorderUi28ServerTest.SetupFixture;
begin
  FFx:= TBorderFx.Create;
  SetEnvironmentVariable(MANIFEST_VARIABLE, PChar(FFx.Config));
end;

procedure TDLTV280BorderUi28ServerTest.TearDownFixture;
begin
  SetEnvironmentVariable(MANIFEST_VARIABLE, nil);
  FFx.Free;
end;

procedure TDLTV280BorderUi28ServerTest.TearDown;
begin
  FreeAndNil(FRpc);
end;

function TDLTV280BorderUi28ServerTest.Lsp(const pDb, pMethod, pParams: string): TJSONValue;
begin
  FreeAndNil(FRpc);
  FRpc:= TT4fRpc.LspSession(TDLPaths.EngineExe, FFx.Work, FFx.P(pDb), [TT4fLspReq.Req('draglint/' + pMethod, pParams)], []);
  Result:= FRpc.ResultOf(T4F_LSP_ID_FIRST);
  Assert.IsNotNull(Result, pMethod + ' was not answered');
end;

function TDLTV280BorderUi28ServerTest.BranchesOf(const pDb, pFile, pName: string): string;
begin
  var A:= Lsp(pDb, 'callView', Format('{"file":%s,"name":"%s"}', [TT4fRpc.JStr(FFx.P(pFile)), pName]));
  Assert.AreEqual('found', A.GetValue<string>('state'), pName);
  Result:= (if A.GetValue<Boolean>('border.sentBy', False) then 'sent ' else '') + (if A.GetValue<Boolean>('border.handledBy', False) then 'handled' else '');
end;

function TDLTV280BorderUi28ServerTest.Border(const pDb, pFile, pName: string): TJSONValue;
begin
  var Subject:= Lsp(pDb, 'callView', Format('{"file":%s,"name":"%s"}', [TT4fRpc.JStr(FFx.P(pFile)), pName])).FindValue('subject');
  Result:= Lsp(pDb, 'callViewBorder', Format('{"file":%s,"db":%s,"id":%s,"name":"%s","group":"app"}', [TT4fRpc.JStr(FFx.P(pFile)),
    TT4fRpc.JStr(Subject.GetValue<string>('db')), Subject.GetValue<string>('id'), Subject.GetValue<string>('name')]));
end;

// "<name> <how> in <index>;" of places; "<constant>{<places>}" or "<constant>: <none>;" of constants
function TextOf(const pRows: TJSONValue): string;
begin
  Result:= '';
  for var Row in TJSONArray(pRows) do
  begin
    var Name:= Row.GetValue<string>('name');
    if Row.FindValue('rows') <> nil then
      Result:= Result + Name + (if Row.GetValue<Integer>('total') = 0 then ': ' + Row.GetValue<string>('none') + ';' else '{' + TextOf(Row.FindValue('rows')) + '}')
    else
      Result:= Result + Format('%s %s in %s;', [Name, Row.GetValue<string>('how'), Row.GetValue<string>('indexes[0]')]);
  end;
end;

procedure TDLTV280BorderUi28ServerTest.View_NamesTheBranches;
begin
  Assert.AreEqual('sent handled', BranchesOf(CLIENT_DB, CLIENT_FILE, 'uProto.TCommand.cmdLoad'));
  Assert.AreEqual('sent handled', BranchesOf(CLIENT_DB, CLIENT_FILE, 'uProto.MSG_HELLO'));
  Assert.AreEqual('handled', BranchesOf(CLIENT_DB, CLIENT_FILE, 'uClient.Load'));
  Assert.AreEqual('sent ', BranchesOf(SERVER_DB, SERVER_FILE, 'uServer.TServer.Handle'));
  Assert.AreEqual('', BranchesOf(SERVER_DB, SERVER_FILE, 'uServer.Step'), 'it has nothing to do with a protocol');
  Assert.AreEqual('', BranchesOf(CLIENT_DB, CLIENT_FILE, 'uProto.TOther.otLoad'), 'a constant of another enum');
  Assert.AreEqual('', BranchesOf(CLIENT_DB, CLIENT_FILE, 'uProto.CommandName'), 'it only gives a value a name');
end;

procedure TDLTV280BorderUi28ServerTest.View_CursorOnTheConstant;
begin
  var Text:= FFx.Text(CLIENT_FILE);
  var Line:= TT4s1.Line0(Text, SEND_LOAD);
  var A:= Lsp(CLIENT_DB, 'callView', Format('{"file":%s,"line":%d,"character":%d}', [TT4fRpc.JStr(FFx.P(CLIENT_FILE)), Line, TT4s1.LineAt(Text, Line).IndexOf('cmdLoad') + 2]));
  Assert.AreEqual('uProto.TCommand.cmdLoad', A.GetValue<string>('subject.name'));
  Assert.IsTrue(A.GetValue<Boolean>('border.handledBy'));
end;

procedure TDLTV280BorderUi28ServerTest.Constant_BothSides;
begin
  var A:= Border(CLIENT_DB, CLIENT_FILE, 'uProto.TCommand.cmdLoad');
  Assert.AreEqual('uClient.Load passed to uProto.TChannel.Send in Client;', TextOf(A.FindValue('sentBy.rows')));
  Assert.AreEqual('uServer.TServer.Handle case in Server;', TextOf(A.FindValue('handledBy.rows')));
  Assert.AreEqual(TT4s1.LineOf(FFx.Text(SERVER_FILE), CASE_LOAD), A.GetValue<Integer>('handledBy.rows[0].line'));
  Assert.AreEqual(FFx.P(SERVER_FILE).ToLower, A.GetValue<string>('handledBy.rows[0].file').ToLower);
  Assert.AreEqual(0, TJSONArray(A.FindValue('handledBy.notes')).Count);
end;

procedure TDLTV280BorderUi28ServerTest.Sender_HandledBy;
begin
  Assert.AreEqual('cmdLoad{uServer.TServer.Handle case in Server;}cmdLost: no handler in the group;',
    TextOf(Border(CLIENT_DB, CLIENT_FILE, 'uClient.Load').FindValue('handledBy.rows')));
end;

procedure TDLTV280BorderUi28ServerTest.Handler_SentBy;
begin
  var Text:= TextOf(Border(SERVER_DB, SERVER_FILE, 'uServer.TServer.Handle').FindValue('sentBy.rows'));
  Assert.Contains(Text, 'cmdLoad{uClient.Load passed to uProto.TChannel.Send in Client;}');
  Assert.Contains(Text, 'cmdMiddle{uClient.Rest passed to uProto.TChannel.Send in Client;}', 'inside a range');
  Assert.Contains(Text, 'cmdOrphan: nobody in the group sends it;');
  Assert.DoesNotContain(Text, 'cmdLost');
end;

procedure TDLTV280BorderUi28ServerTest.Registered_SentBy;
begin
  Assert.AreEqual('cmdMapped{uClient.Rest passed to uProto.TChannel.Send in Client;}', TextOf(Border(SERVER_DB, SERVER_FILE, 'uServer.DoMapped').FindValue('sentBy.rows')));
  Assert.AreEqual('cmdTable{uClient.Rest passed to uProto.TChannel.Send in Client;}', TextOf(Border(SERVER_DB, SERVER_FILE, 'uServer.DoTable').FindValue('sentBy.rows')));
  Assert.AreEqual('cmdAttr{uClient.Rest passed to uProto.TChannel.Send in Client;}', TextOf(Border(SERVER_DB, SERVER_FILE, 'uServer.TServer.DoAttr').FindValue('sentBy.rows')));
end;

procedure TDLTV280BorderUi28ServerTest.Undeclared_NoBranches;
begin
  var Manifest:= FFx.Text('manifest.json');
  try
    FFx.Put('manifest.json', Manifest.Replace('"protocols"', '"unread"'));
    Assert.AreEqual('', BranchesOf(CLIENT_DB, CLIENT_FILE, 'uProto.TCommand.cmdLoad'), 'no protocol');
    FFx.Put('manifest.json', Manifest.Replace('"groups"', '"unread"'));
    Assert.AreEqual('', BranchesOf(CLIENT_DB, CLIENT_FILE, 'uProto.TCommand.cmdLoad'), 'no group');
  finally
    FFx.Put('manifest.json', Manifest);
  end;
  Assert.AreEqual('sent handled', BranchesOf(CLIENT_DB, CLIENT_FILE, 'uProto.TCommand.cmdLoad'), 'control');
end;

procedure TDLTV280BorderUi28ServerTest.Unfinished_IsSaid;
begin
  FFx.Snapshot([SERVER_DB]);
  try
    TT4fSqlite.Exec(FFx.P(SERVER_DB), 'DELETE FROM schema_meta WHERE key = ''indexer_fingerprint''');
    var A:= Border(CLIENT_DB, CLIENT_FILE, 'uProto.TCommand.cmdLoad');
    Assert.Contains(A.GetValue<string>('handledBy.notes[0]'), 'Server: UNFINISHED: no index run has ever completed it');
    var Links:= FFx.Run(['query', 'border-links', '--config', FFx.Config, '--group', 'app', '--qname', 'commands']).Out;
    Assert.Contains(Links, 'UNFINISHED');
    Assert.Contains(Links, 'INCOMPLETE');
    Assert.Contains(Links, 'repair: drag-lint index');
    var Callers:= FFx.Run(['query', 'find-callers', '--config', FFx.Config, '--group', 'app', '--qname', 'uServer.Step']).Out;
    Assert.Contains(Callers, 'UNFINISHED');
    Assert.Contains(Callers, 'INCOMPLETE');
    TT4fSqlite.Exec(FFx.P(SERVER_DB), 'INSERT INTO schema_meta(key, value) VALUES (''indexer_fingerprint'', ''x'')');
    TT4fSqlite.Exec(FFx.P(SERVER_DB), 'INSERT OR REPLACE INTO schema_meta(key, value) VALUES (''rebuild_in_progress'', ''1'')');
    Assert.Contains(FFx.Run(['impact', '--config', FFx.Config, '--group', 'app', '--qname', 'uServer.Step']).Out, 'a --rebuild of it did not finish');
  finally
    FFx.Restore;
  end;
  Assert.DoesNotContain(FFx.Run(['query', 'find-callers', '--config', FFx.Config, '--group', 'app', '--qname', 'uServer.Step']).Out, 'INCOMPLETE', 'control');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280BorderUi28ServerTest);

end.